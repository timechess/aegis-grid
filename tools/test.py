"""Cross-platform Aegis Grid checks using the same suite list as Test-FlightLab.ps1.

    python tools/test.py --list
    python tools/test.py --group AI
    python tools/test.py --suite Power,Value
    python tools/test.py --group Balance --runs 60 --seed 20261222 --report report.json
"""
import argparse
from collections import Counter
from contextlib import contextmanager
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

if __package__:
    from .godot_env import DEFAULT_ENGINE, profile_env, resolve_godot
else:
    from godot_env import DEFAULT_ENGINE, profile_env, resolve_godot

ROOT = Path(__file__).resolve().parents[1]
TESTS = ROOT / "tests"
PLAN = json.loads(Path(__file__).with_name("test_suites.json").read_text("utf-8"))
GROUPS = PLAN["groups"]
GPU_ONLY = set(PLAN["graphics"]["required"])
GRAPHICAL = GPU_ONLY | set(PLAN["graphics"]["optional"])
PROBLEM = re.compile(r"ERROR:|WARNING:|SCRIPT ERROR|^Fail:| failures:? [1-9][0-9]*$")


def available_suites() -> dict:
    """Prefer a check's scene when present, otherwise run its standalone script."""
    if not PLAN["peers"] or not PLAN["traces"]:
        raise SystemExit("Peers and BossTrace need test cases in test_suites.json.")
    files = {name: TESTS / path for name, path in PLAN["special"].items()}
    peers = {TESTS / "coop" / (case["check"] + "Check.gd") for case in PLAN["peers"]}
    for path in sorted(TESTS.rglob("*Check*")):
        if path.suffix not in (".gd", ".tscn") or path in peers or not path.stem.endswith(("Check", "Checks")):
            continue
        if path.suffix == ".gd" and path.with_suffix(".tscn").is_file():
            continue
        name = re.sub(r"Checks?$", "", path.stem)
        if name in files or name == "Peers":
            raise SystemExit(f"Duplicate test suite: {name}")
        files[name] = path
    for path in peers.union(files.values()):
        if not path.is_file():
            raise SystemExit(f"Missing test file: {path}")

    suites = {name: "res://" + path.relative_to(ROOT).as_posix() for name, path in files.items()}
    suites["Peers"] = None
    declared = Counter(name for group in GROUPS.values() for name in group)
    duplicates = sorted(name for name, count in declared.items() if count > 1)
    missing = sorted((declared.keys() | GRAPHICAL) - suites.keys())
    unowned = sorted(suites.keys() - declared.keys())
    if duplicates or missing or unowned:
        raise SystemExit(f"Invalid test_suites.json: duplicates={duplicates} missing={missing} unowned={unowned}")
    return suites


def split_names(value: str) -> set:
    return {part.strip() for part in value.split(",") if part.strip()}


def select(args, suites: dict) -> list:
    curve = args.runs is not None or args.seed is not None or args.curve_csv
    if args.suite:
        selected = split_names(args.suite)
    else:
        if args.group:
            requested = split_names(args.group)
        elif args.list:
            requested = GROUPS
        elif curve or args.damage_log:
            requested = ["Balance"]
        else:
            requested = PLAN["default"]
        unknown = set(requested) - GROUPS.keys()
        if unknown:
            raise SystemExit(f"Unknown groups {sorted(unknown)}. Use --list to see the groups.")
        selected = {name for group in requested for name in GROUPS[group]}
        if not args.list and not args.graphics:
            selected -= GPU_ONLY
    if not selected or selected - suites.keys():
        raise SystemExit(f"Unknown or empty suite selection {sorted(selected - suites.keys())}. Use --list.")
    if not args.list and not args.graphics and selected & GPU_ONLY:
        raise SystemExit(f"Suites {sorted(selected & GPU_ONLY)} need --graphics.")
    if args.damage_log and "Output" not in selected:
        raise SystemExit("--damage-log requires Output in the selection.")
    if curve and "Curve" not in selected:
        raise SystemExit("--runs/--seed/--curve-csv require Curve in the selection (use --group Balance).")
    return sorted(selected)


def check_output_type(path: Path) -> None:
    # Publishing a staged file must never replace a pipe, socket or device.
    if path.exists() and not path.is_file():
        raise OSError(f"expected a regular file: {path}")


def prepare_outputs(args, parser):
    paths = {}
    for name in ("report", "damage_log", "curve_csv"):
        value = getattr(args, name)
        if not value:
            continue
        option = "--" + name.replace("_", "-")
        try:
            path = Path(value).resolve()
            check_output_type(path)
        except OSError as error:
            parser.error(f"{option}: {error}")
        for other, dest in paths.items():
            if (path.is_relative_to(dest) or dest.is_relative_to(path) or
                    path.exists() and dest.exists() and path.samefile(dest)):
                parser.error(f"{option} and {other} require different files.")
        paths[option] = path
        setattr(args, name, path)


@contextmanager
def staged_output(target: Path):
    # A short write, a full disk or a locked destination must leave the
    # last complete output intact. Keep the rename on the same volume.
    with tempfile.TemporaryDirectory(dir=target.parent, prefix=".aegis-") as folder:
        incoming = Path(folder) / target.name
        yield incoming
        check_output_type(target)
        incoming.replace(target)


def prepare_extension_list() -> None:
    extensions = ROOT / ".godot" / "extension_list.cfg"
    if not extensions.exists():
        extensions.parent.mkdir(parents=True, exist_ok=True)
        extensions.write_text("res://addons/webrtc_native/webrtc_native.gdextension\n", "utf-8")


class CheckFailure(RuntimeError):
    def __init__(self, label, problems, lines):
        self.problems = problems[:8]
        self.tail = [line for line in lines if line.strip()][-8:]
        super().__init__(f"{label}: {problems[0]}")

    def result(self):
        return {"status": "fail", "checks": None, "message": str(self),
                "problems": self.problems, "tail": self.tail}


def diagnostics(lines):
    for index, line in enumerate(lines):
        if PROBLEM.search(line):
            yield line
            if index + 1 < len(lines) and lines[index + 1].lstrip().startswith("at:"):
                yield lines[index + 1]


def run_engine(args, work: Path, label: str, flags: list, finish=None) -> tuple:
    profile = work / ("profile-" + label)
    profile.mkdir()
    env = profile_env(profile)
    if label == "Shutdown":
        flags = [*flags, "--", "restored-window"]

    log = work / f"{label}.log"
    stdout = work / f"{label}.stdout"
    command = [args.godot, "--path", str(ROOT), "--log-file", str(log), *flags]
    problems = []
    with stdout.open("wb") as out:
        try:
            code = subprocess.run(command, env=env, stdout=out, stderr=subprocess.STDOUT, timeout=args.timeout).returncode
            if code:
                problems.append(f"exit {code}")
        except subprocess.TimeoutExpired:
            problems.append(f"timed out after {args.timeout:g}s")

    # Godot echoes log rows to stdout. Count summaries and traces once, check both for errors.
    lines = log.read_text("utf-8", errors="replace").splitlines() if log.is_file() else []
    console = stdout.read_text("utf-8", errors="replace").splitlines()
    problems.extend(dict.fromkeys(diagnostics(lines + console)))
    if not lines:
        problems.append("missing Godot log")
    if finish:
        matches = [m for line in lines if (m := re.match(finish, line))]
        if len(matches) != 1:
            problems.append(f"expected one summary matching {finish}, found {len(matches)}")
    if problems:
        raise CheckFailure(label, problems, lines or console)
    return lines, matches[0] if finish else None


def run_suite(args, work: Path, name: str, path) -> dict:
    def invoke(label, flags, finish):
        return run_engine(args, work, label, flags, finish)

    pattern = rf"^{re.escape(name)} checks:? ([1-9][0-9]*) failures:? 0$"
    if name == "Session":
        checkpoint = work / "session"
        checkpoint.mkdir()
        checks = 0
        for part in ("save", "load"):
            flags = ["--headless", "--quit-after", "500", path, "--", f"part={part}", f"folder={checkpoint}"]
            _, summary = invoke(f"Session-{part}", flags, pattern)
            checks += int(summary[1])
        return {"checks": checks, "message": f"Session checks: {checks} failures: 0"}

    if name == "Peers":
        for case in PLAN["peers"]:
            check = case["check"]
            flags = ["--headless", "--max-fps", "120", "--quit-after", "5000",
                     "--script", f"res://tests/coop/{check}Check.gd"]
            if "arg" in case:
                flags += ["--", case["arg"]]
                check += "-" + case["arg"]
            invoke(check, flags, r"^PASS .+")
        return {"checks": None, "message": f"{len(PLAN['peers'])} LAN and WebRTC checks passed."}

    if name == "BossTrace":
        counts = []
        for trace in PLAN["traces"]:
            flags = ["--headless", "--quit-after", "60", path, "--", trace["arg"]]
            lines, _ = invoke("BossTrace-" + trace["arg"], flags, r"^Boss trace failures: 0$")
            marker = trace["marker"]
            rows = sum(line.startswith(marker + ",") for line in lines)
            if rows != trace["rows"]:
                raise CheckFailure(name, [f"expected {trace['rows']} {marker} rows, found {rows}"], lines)
            counts.append(f"{rows} {marker}")
        return {"checks": None, "message": ", ".join(counts)}

    if name == "Curve":
        csv = work / "curve.csv"
        flags = ["--headless", "--script", path, "--", f"runs={args.runs}", f"seed={args.seed}", f"out={csv.as_posix()}"]
        lines, summary = invoke(name, flags, r"^CURVE complete .+")
        rows = 0
        if csv.is_file():
            with csv.open("r", encoding="utf-8") as stream:
                rows = sum(1 for _ in stream)
        expected = 1 + 15 * args.runs
        if rows != expected:
            raise CheckFailure(name, [f"expected {expected} CSV rows, found {rows}"], lines)
        if args.curve_csv:
            with staged_output(args.curve_csv) as output:
                shutil.copyfile(csv, output)
        return {"checks": None, "message": summary[0], "rows": rows}

    flags = list(PLAN["graphics"]["flags"]) if args.graphics and name in GRAPHICAL else ["--headless"]
    if args.graphics and name == "Signal":
        flags += ["--max-fps", "120"]
    flags += ["--quit-after", "9000" if name == "Render" else "3000"]
    if path.endswith(".gd"):
        flags.append("--script")
    lines, summary = invoke(name, [*flags, path], pattern)
    metrics = [line for line in lines if line.startswith(("Pilot range:", "Range ", "Frame ", "Mixer "))]
    return {"checks": int(summary[1]), "message": "\n".join([*metrics, summary[0]])}


@contextmanager
def suite_workspace():
    # Godot creates shader-cache entries beyond MAX_PATH. Let TemporaryDirectory
    # own their extended Windows path, keeping ordinary paths for the engine.
    parent = tempfile.gettempdir()
    prefix = "\\\\?\\"
    if sys.platform == "win32" and not parent.startswith(prefix):
        parent = prefix + ("UNC\\" + parent[2:] if parent.startswith("\\\\") else parent)
    with tempfile.TemporaryDirectory(prefix="Aegis-Check-", dir=parent) as folder:
        if sys.platform == "win32":
            folder = folder.removeprefix(prefix)
            if folder[:4].upper() == "UNC\\":
                folder = "\\\\" + folder[4:]
        yield Path(folder)


def run_selected(args, suites, report, started):
    selected = report["selected"]
    with suite_workspace() as work:
        if not args.skip_import:
            prepare_extension_list()
            try:
                run_engine(args, work, "Import", ["--headless", "--import"])
            except CheckFailure as error:
                print(f"Import failed: {error}", *error.problems[1:], *error.tail, sep="\n")
                report.update(failed=1, skipped=selected)
                report["import"] = error.result()
                return
            print(f"Import ok ({time.monotonic() - started:.1f}s)")
        for name in selected:
            start = time.monotonic()
            try:
                result = run_suite(args, work, name, suites[name])
            except CheckFailure as error:
                result = error.result()
                report["failed"] += 1
                print(f"FAIL {error}", *error.problems[1:], *error.tail, sep="\n")
            else:
                result.update(status="pass", problems=[], tail=[])
                report["total_checks"] += result["checks"] or 0
                label = f"{name} ok  " if result["checks"] is None else ""
                print(f"{label}{result['message']}  ({time.monotonic() - start:.1f}s)", flush=True)
            result.update(name=name, seconds=round(time.monotonic() - start, 1))
            report["suites"].append(result)
            if name == "Output" and args.damage_log and (work / "Output.log").is_file():
                with staged_output(args.damage_log) as output:
                    shutil.copyfile(work / "Output.log", output)


def main() -> int:
    parser = argparse.ArgumentParser(description="Run Aegis Grid checks without PowerShell.")
    parser.add_argument("--godot", default=DEFAULT_ENGINE, help="Godot console executable (overrides $GODOT)")
    parser.add_argument("--group", default="", help="Core, Coop, AI, Balance (comma separated)")
    parser.add_argument("--suite", default="", help="Comma separated suite names; overrides --group")
    parser.add_argument("--graphics", action="store_true", help="Include GPU/audio suites and video flags")
    parser.add_argument("--list", action="store_true", help="Print groups and exit")
    parser.add_argument("--skip-import", action="store_true", help="Skip the --headless --import warm-up")
    parser.add_argument("--runs", type=int, help="CurveStudy sample count (implies Balance)")
    parser.add_argument("--seed", type=int, help="CurveStudy seed (implies Balance)")
    parser.add_argument("--curve-csv", help="Copy CurveStudy data to this path (implies Balance)")
    parser.add_argument("--damage-log", help="Copy Output suite log to this path (implies Balance)")
    parser.add_argument("--report", help="Write a JSON report to this path")
    parser.add_argument("--timeout", type=float, default=600.0, help="Seconds per Godot process (default 600)")
    args = parser.parse_args()
    if args.runs is not None and not 1 <= args.runs <= 100_000:
        parser.error("--runs must be between 1 and 100000.")
    if not 0 < args.timeout < float("inf"):
        parser.error("--timeout must be positive and finite.")

    suites = available_suites()
    selected = select(args, suites)
    for key, members in GROUPS.items():
        chosen = [name for name in members if name in selected]
        if chosen:
            print(f"{key} ({len(chosen)})  {', '.join(chosen)}")
    if args.list:
        print(f"Default: {' + '.join(PLAN['default'])}. Requires --graphics: {', '.join(sorted(GPU_ONLY))}.")
        return 0

    prepare_outputs(args, parser)
    if args.report:
        try:
            args.report.parent.mkdir(parents=True, exist_ok=True)
        except OSError as error:
            print(f"Cannot prepare report {args.report}: {error}", file=sys.stderr)
            return 1
    args.runs = args.runs or 60
    if args.seed is None:
        args.seed = 20261222
    started = time.monotonic()
    report = {"godot": args.godot, "selected": selected, "suites": [], "skipped": [], "total_checks": 0, "failed": 0}
    try:
        args.godot = resolve_godot(args.godot)
        report["godot"] = args.godot
        for path in (args.curve_csv, args.damage_log):
            if path:
                path.parent.mkdir(parents=True, exist_ok=True)
        run_selected(args, suites, report, started)
    except OSError as error:
        # Keep completed suites and replace any stale success report even if
        # the engine could not start or writing a requested output failed.
        report["failed"] += 1
        report["skipped"] = selected[len(report["suites"]):]
        report["launcher"] = CheckFailure("Launcher", [str(error)], []).result()
        print(report["launcher"]["message"], file=sys.stderr)
    report["seconds"] = round(time.monotonic() - started, 1)
    if args.report:
        try:
            with staged_output(args.report) as output:
                output.write_text(json.dumps(report, ensure_ascii=False, indent=2), "utf-8")
        except OSError as error:
            print(f"Cannot write report {args.report}: {error}", file=sys.stderr)
            return 1
    failed = report["failed"]
    passed = sum(item["status"] == "pass" for item in report["suites"])
    suites_passed = f"{passed} suite{'s' if passed != 1 else ''}"
    summary = f"{report['total_checks']} checks passed in {suites_passed}" if report["total_checks"] else f"{suites_passed} passed"
    skipped = f", {len(report['skipped'])} skipped" if report["skipped"] else ""
    print(f"{summary}, {failed} failed{skipped} in {report['seconds']}s.")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())

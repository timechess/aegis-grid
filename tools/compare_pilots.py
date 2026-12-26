"""Collect or compare pilot fixtures. Run this same tool from the referee checkout."""
import argparse
import collections
import json
import math
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import sys
import tempfile

REFEREE = Path(__file__).resolve().parents[1]
GRADES = ("ROOKIE", "REGULAR", "ACE", "MIXED")
TITLES = ("新手", "普通", "王牌", "混合")
SEED = 20261223
RANGE_TICKS = 40 * 60
DECISION_STEP = 6
DEFAULT_ENGINE = os.environ.get("GODOT") or ("Godot_v4.8-stable_win64_console.exe" if os.name == "nt" else "godot")


def run_stage(command, env, log, timeout):
    # Dependency errors can go to the console alone, even on a zero exit.
    try:
        process = subprocess.run(command, env=env, timeout=timeout, stdout=subprocess.PIPE,
                                 stderr=subprocess.STDOUT, encoding="utf-8", errors="replace")
    except subprocess.TimeoutExpired as error:
        message = f"{log.stem} timed out after {timeout:g}s"
        with log.open("a", encoding="utf-8") as out:
            if error.stdout and not out.tell():
                data = error.stdout
                out.write(data.decode("utf-8", errors="replace") if isinstance(data, bytes) else data)
            print(f"\n{message}", file=out)
        raise ValueError(f"{message}. See {log}") from error
    print(process.stdout, end="", flush=True)
    logged = log.read_text("utf-8", errors="replace") if log.is_file() else ""
    if process.returncode or not logged or "ERROR:" in logged or "ERROR:" in process.stdout:
        if process.stdout and "ERROR:" not in logged:
            log.write_text(process.stdout, encoding="utf-8")
        raise ValueError(f"Godot failed at {log.stem} (exit {process.returncode}). See {log}")


def collect(project, folder, engine, timeout=1200):
    """Never open the live game or import resources in a competitor's checkout."""
    project = project.resolve()
    if not (project / "project.godot").is_file():
        raise ValueError(f"Expected a Godot project at {project}")
    folder = folder.resolve()
    folder.mkdir(parents=True, exist_ok=False)
    profile = folder / "profile"
    profile.mkdir()
    env = dict(os.environ, APPDATA=str(profile), XDG_DATA_HOME=str(profile),
               XDG_CONFIG_HOME=str(profile), XDG_CACHE_HOME=str(profile))
    if sys.platform == "darwin":
        env["HOME"] = str(profile)
    bench = "res://tests/flight/AutopilotChecks.tscn"
    trials = "res://tests/flight/PilotTrials.gd"
    commands = {
        "import": ["--import"],
        # Check both script trees before a long range study. An incompatible
        # checkout can fail to initialize, so --quit-after alone cannot help.
        "check-trials": ["--check-only", "--script", trials],
        "check-range": ["--check-only", "--script", bench.removesuffix(".tscn") + ".gd"],
        "range": [bench, "--", f"range-output={folder / 'range.jsonl'}",
                  f"range-timing={folder / 'range-timing.jsonl'}",
                  f"range-seed={SEED}", "range-runs=6"],
        "holdout": [bench, "--", f"range-output={folder / 'holdout.jsonl'}",
                    f"range-timing={folder / 'holdout-timing.jsonl'}",
                    "range-seed=43170", "range-runs=2"],
        "trials": ["--script", trials, "--", f"out={folder / 'trials.jsonl'}",
                   "seed=31001", "runs=2"],
        "voyages": ["--script", trials, "--", f"out={folder / 'voyages.jsonl'}",
                    "voyages", "seed=51000", "runs=6"],
    }
    with tempfile.TemporaryDirectory(prefix="pilot-") as tmp:
        root = Path(tmp)
        for name in ("assets", "addons", "tests"):
            shutil.copytree(REFEREE / name, root / name)
        for name in ("project.godot", "default_bus_layout.tres", "ship_icon.png", "ship_icon.png.import"):
            shutil.copy2(REFEREE / name, root / name)
        shutil.copytree(project / "src", root / "src")
        # Flag changes outside the pilot so a revised weapon, wave or boss
        # cannot silently enter a comparison as a driving improvement.
        changed = source_diff(REFEREE, root)
        (folder / "source-diff.txt").write_text("\n".join(changed), encoding="utf-8")
        if changed:
            print("Review candidate source differences in", folder / "source-diff.txt", flush=True)
        for name, args in commands.items():
            log = folder / (name + ".log")
            command = [engine, "--headless", "--path", str(root), "--log-file", str(log)]
            if name not in ("import", "check-trials", "check-range"):
                command.extend(["--quit-after", "2500"])
            run_stage([*command, *args], env, log, timeout)


def source_diff(a, b):
    def sources(project):
        return {f.relative_to(project).as_posix(): f.read_bytes().replace(b"\r\n", b"\n")
                for f in (project / "src").rglob("*") if f.is_file() and f.suffix != ".uid"}
    left, right = sources(a), sources(b)
    return sorted(p for p in left.keys() | right.keys() if left.get(p) != right.get(p))


def is_count(value):
    # JSON booleans are integers in Python, but never valid counters.
    return type(value) is int and value >= 0


def rows(source):
    for number, line in enumerate(source.read_text(encoding="utf-8-sig").splitlines(), 1):
        try:
            r = json.loads(line)
        except json.JSONDecodeError as error:
            raise ValueError(f"Invalid JSON in {source}:{number}") from error
        if not isinstance(r, dict) or not is_count(r.get("seed")):
            raise ValueError(f"Invalid run in {source}:{number}")
        yield number, r


def indexed(source, field):
    result = {}
    for number, r in rows(source):
        if not isinstance(r.get(field), str) or not r[field] or r.get("grade") not in GRADES:
            raise ValueError(f"Invalid fixture key in {source}:{number}")
        key = (r["seed"], r[field], r["grade"])
        if key in result:
            raise ValueError(f"Duplicate {key} in {source}")
        result[key] = r
    return result


def valid_range(r):
    fields = ("ticks", "controls", "decisions", "shots", "hits", "bullets", "bullet_hits",
              "skills", "skill_hits", "damage", "defeats", "pattern")
    if r.get("control") is not False or not all(is_count(r.get(k)) for k in fields):
        return False
    effects = r.get("effects")
    if not isinstance(effects, dict) or len(effects) != 8 or not isinstance(r.get("tags"), list):
        return False
    for effect in effects.values():
        if (not isinstance(effect, dict) or not isinstance(effect.get("seen"), bool)
                or not all(is_count(effect.get(k)) for k in ("uses", "layers", "decisions"))
                or effect["decisions"] > r["decisions"]):
            return False
    return (r["ticks"] == RANGE_TICKS and r["decisions"] == math.ceil(RANGE_TICKS / DECISION_STEP)
            and (r["controls"] & 7) == 7 and 0 < r["hits"] <= r["shots"]
            and r["bullets"] > 0 and r["bullet_hits"] <= r["bullets"]
            and r["skills"] > 0 and r["skill_hits"] <= r["skills"]
            and isinstance(r.get("sources"), list) and all(map(is_count, r["sources"]))
            and sum(r["sources"]) == r["damage"] > 0)


def valid_trial(r):
    fields = ("ticks", "changes", "taken", "gains", "returns", "casts", "hull", "damage", "remaining")
    return (all(is_count(r.get(k)) for k in fields) and 0 < r["ticks"] <= 3600
            and isinstance(r.get("finished"), bool) and (r["finished"] or r["ticks"] == 3600)
            and (r["grade"] == "MIXED" or r["changes"] == 0)
            and isinstance(r.get("build"), str) and isinstance(r.get("groups"), list)
            and type(r.get("armor")) in (int, float) and math.isfinite(r["armor"]) and r["armor"] >= 0
            and isinstance(r.get("won"), bool) and r["won"] == (r["finished"] and r["armor"] > 0))


def read(folder, kind):
    source = folder / (kind + ".jsonl")
    field = "case" if kind == "trials" else "build"
    result = indexed(source, field)
    valid = valid_trial if kind == "trials" else valid_range
    for key, run in result.items():
        if not valid(run):
            raise ValueError(f"Invalid {kind} run {key} in {source}")
    seeds, grades, count = {
        "range": (range(SEED, SEED + 6), GRADES[:3], 19),
        "holdout": (range(43170, 43172), GRADES[:3], 19),
        "trials": (range(31001, 31003), GRADES, 10),
    }[kind]
    cases = {k[1] for k in result}
    if len(cases) != count or result.keys() != {(s, c, g) for s in seeds for c in cases for g in grades}:
        raise ValueError(f"Incomplete {kind} matrix in {source}")
    if kind == "trials" and not any(r["changes"] for r in result.values()):
        raise ValueError(f"No mixed-mode changes in {source}")
    # Older range reports predate timing. A supplied timing report must match
    # every fight exactly, even if the rows were written in another order.
    timing = folder / (kind + "-timing.jsonl")
    if kind != "trials" and timing.exists():
        measured = indexed(timing, field)
        if measured.keys() != result.keys():
            raise ValueError(f"Unmatched {kind} timings in {timing}")
        for key, r in measured.items():
            if not is_count(r.get("ticks")) or r["ticks"] != result[key]["ticks"]:
                raise ValueError(f"Different tick count for {key} in {timing}")
            result[key]["us"] = r.get("us")
    if kind == "trials" or any("us" in r for r in result.values()):
        for key, r in result.items():
            if not is_count(r.get("us")) or not r["us"]:
                raise ValueError(f"Invalid timing for {key} in {folder}")
    return result


def verify(reference, other, kind):
    fields = (("pattern", "bullets", "skills", "tags") if kind != "trials"
              else ("build", "groups", "hull"))
    if reference.keys() != other.keys():
        raise ValueError(f"Different {kind} cases")
    for key, a in reference.items():
        b = other[key]
        if (any(a[f] != b[f] for f in fields) or
                (kind != "trials" and a["effects"].keys() != b["effects"].keys())):
            raise ValueError(f"Unmatched fixtures for {key}")


def valid_wave(wave, number):
    return (isinstance(wave, dict) and all(is_count(wave.get(k)) for k in ("wave", "ticks", "hits", "defense"))
            and wave["wave"] == min(number, 15) and 0 < wave["ticks"] <= 60 * 240
            and isinstance(wave.get("gear"), list) and len(wave["gear"]) == 8 and all(map(is_count, wave["gear"]))
            and isinstance(wave.get("won"), bool) and isinstance(wave.get("timeout"), bool))


def voyages(folder):
    index = {}
    for _, run in rows(folder / "voyages.jsonl"):
        seed = run["seed"]
        waves = run.get("waves")
        if (seed in index or not isinstance(waves, list) or not 1 <= len(waves) <= 20
                or not isinstance(run.get("route"), str) or not run["route"]
                or not isinstance(run.get("bans"), list) or not all(map(is_count, run["bans"]))
                or not isinstance(run.get("won"), bool) or not is_count(run.get("defense"))
                or not all(valid_wave(w, i) for i, w in enumerate(waves, 1))
                or any(w["defense"] == 0 or (w["wave"] == 15 and w["won"]) for w in waves[:-1])
                or not is_count(run.get("ticks")) or sum(w["ticks"] for w in waves) != run["ticks"]
                or run["defense"] != waves[-1]["defense"]
                or run["won"] != (waves[-1]["wave"] == 15 and waves[-1]["won"])
                or run["won"] != (run["defense"] > 0)):
            raise ValueError(f"Invalid voyage {seed} in {folder}")
        index[seed] = run
    if set(index) != set(range(51000, 51006)) or len({v["route"] for v in index.values()}) != 6:
        raise ValueError(f"Incomplete voyages in {folder}")
    return index


def compare_voyages(folders):
    samples = [(f.name, voyages(f)) for f in folders]
    print("完整自律航程 · 六大阵营各一局 · 普通难度 · 精锐骨干")
    print()
    print("|路线|版本|结局|最后一波|防线|受击|超时|战斗秒数|")
    print("|---|---|---|---|---|---|---|---|")
    for seed, control in sorted(samples[0][1].items()):
        for title, runs in samples:
            r = runs[seed]
            waves = r["waves"]
            if (any(r[k] != control[k] for k in ("bans", "route"))
                    or waves[0]["gear"] != control["waves"][0]["gear"]):
                raise ValueError(f"Different voyage opening for seed {seed}")
            print("|{}|{}|{}|{}|{}|{}|{}|{:.1f}|".format(
                r["route"], title, "通关" if r["won"] else "失守", waves[-1]["wave"], r["defense"],
                sum(w["hits"] for w in waves), sum(w["timeout"] for w in waves), r["ticks"] / 60))


def summarize(folders):
    timings = []
    for kind, label in (("range", "靶场"), ("holdout", "额外种子"), ("trials", "实战")):
        sets = [(f.name, read(f, kind)) for f in folders]
        for _, data in sets[1:]:
            verify(sets[0][1], data, kind)
        if kind != "trials":
            print("40 秒靶场 · 每档 114 场" if kind == "range" else "额外种子复核 · 每档 38 场")
            print()
            print("|档位|版本|实伤|开火|命中|命中率|普通弹受击|技能受击|战斗叠层计次|损毁|")
        else:
            print("实战 · 每档 20 场 · 每场最多 60 秒")
            print()
            print("|档位|版本|胜场|超时|损毁|受击总数|场均叠层|逆拨 / 技能窗口|")
        print("|" + "---|" * (10 if kind != "trials" else 8))
        for grade, title in zip(GRADES, TITLES):
            if kind != "trials" and grade == "MIXED":
                continue
            for name, data in sets:
                runs = [r for r in data.values() if r["grade"] == grade]
                sums = collections.Counter()
                for r in runs:
                    sums.update({k: v for k, v in r.items() if isinstance(v, (float, int))})
                if "us" in runs[0]:
                    costs = [r["us"] / r["ticks"] for r in runs]
                    p95 = statistics.quantiles(costs, n=100, method="inclusive")[94]
                    timings.append((label, title, name, len(costs), sums["us"] / sums["ticks"],
                                    statistics.median(costs), p95))
                if kind != "trials":
                    cells = [f"{sums[k]/len(runs):.1f}" for k in ("damage", "shots", "hits")]
                    for k, n in (("hits", "shots"), ("bullet_hits", "bullets"), ("skill_hits", "skills")):
                        cells.append(f"{sums[k]/sums[n]:.2%}")
                    cells += [sum(v["uses"] for r in runs for v in r["effects"].values()), sums["defeats"]]
                else:
                    cells = [sums["won"], len(runs) - sums["finished"], sums["finished"] - sums["won"],
                             sums["taken"], f"{sums['gains']/len(runs):.1f}", f"{sums['returns']} / {sums['casts']}"]
                print("|" + "|".join(map(str, (title, name, *cells))) + "|")
        print()
    compare_voyages(folders)
    if timings:
        print()
        print("仿真耗时（微秒/物理步） · 加权平均取总耗时除以总步数，分位数按每局均值计算")
        print("|场景|档位|版本|场次|加权平均|中位数|P95|")
        print("|---|---|---|---|---|---|---|")
        for row in timings:
            print("|{}|{}|{}|{}|{:.2f}|{:.2f}|{:.2f}|".format(*row))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--collect", type=Path, metavar="GODOT_PROJECT")
    parser.add_argument("--engine", default=DEFAULT_ENGINE)
    parser.add_argument("--timeout", type=float, default=1200, help="Seconds per Godot process (default 1200)")
    parser.add_argument("folders", nargs="+", type=Path)
    args = parser.parse_args()
    if args.collect:
        if len(args.folders) != 1:
            parser.error("--collect needs one new output directory")
        if not 0 < args.timeout < float("inf"):
            parser.error("--timeout must be positive and finite.")
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    try:
        if args.collect:
            collect(args.collect, args.folders[0], args.engine, args.timeout)
        summarize(args.folders)
    except (OSError, ValueError) as error:
        parser.error(str(error))

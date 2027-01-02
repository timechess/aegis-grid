"""Run the real Godot scenes in isolated processes. No production debug switches."""
import argparse
from contextlib import ExitStack, contextmanager
from pathlib import Path
import socket
import subprocess
import tempfile
import time

if __package__:
    from .godot_env import DEFAULT_ENGINE, profile_env, resolve_godot
else:
    from godot_env import DEFAULT_ENGINE, profile_env, resolve_godot

ROOT = Path(__file__).resolve().parents[1]


def stop(child):
    if child.poll() is not None:
        return
    child.terminate()
    try:
        child.wait(timeout=10)
    except subprocess.TimeoutExpired:
        child.kill()
        child.wait()


@contextmanager
def rendezvous(args, work, service=None):
    """Use the standalone beacon, isolated on loopback, for a short-code run."""
    if not getattr(args, "short_code", False):
        yield None
        return
    with socket.socket() as probe:
        probe.bind(("127.0.0.1", 0))
        port = probe.getsockname()[1]
    user = work / "signal"
    user.mkdir()
    env = profile_env(user)
    if service:
        command = service(user)
    elif getattr(args, "signal_bin", None):
        command = [str(args.signal_bin.resolve())]
    else:
        command = [args.godot, "--path", str(ROOT), "--script", "res://tools/SignalServer.gd"]
    command += ["--headless", "--", str(port)]
    if getattr(args, "autopilot", False):
        command.append("--autopilot")
    log = user / "signal.log"
    with log.open("wb") as output:
        server = subprocess.Popen(command, env=env, stdout=output, stderr=subprocess.STDOUT,
                                  creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        try:
            # Release builds may buffer stdout until exit. Wait for the
            # loopback listener that the players will actually connect to.
            deadline = time.monotonic() + 20
            while server.poll() is None and time.monotonic() < deadline:
                try:
                    with socket.create_connection(("127.0.0.1", port), timeout=0.25):
                        pass
                except OSError:
                    time.sleep(0.1)
                    continue
                yield f"ws://127.0.0.1:{port}"
                # Locked crews can finish over WebRTC after losing their
                # beacon. A short-code test also exercises the service.
                status = server.poll()
                output_log = log.read_text("utf-8", errors="replace")
                if status is not None or "SCRIPT ERROR" in output_log or "ERROR:" in output_log:
                    reason = f"exited with code {status}" if status is not None else "logged an engine error"
                    raise SystemExit(f"Local signaling {reason}\n{output_log[-1600:]}")
                return
            raise SystemExit("Local signaling failed to start\n" + log.read_text("utf-8", errors="replace")[-1600:])
        finally:
            stop(server)


def run(args, work, launcher=None, service=None):
    with rendezvous(args, work, service) as signal:
        run_crew(args, work, launcher, signal)


def wait_for_crew(children, logs, timeout=315):
    deadline = time.monotonic() + timeout
    with ExitStack() as stack:
        readers = [stack.enter_context(open(log.name, "rb")) for log in logs]
        while time.monotonic() < deadline:
            codes = [child.poll() for child in children]
            for seat, (code, stream) in enumerate(zip(codes, readers), 1):
                if code not in (None, 0):
                    return f"Pilot {seat} exited with code {code}"
                # Read new bytes only, allowing for a diagnostic split across writes.
                stream.seek(max(0, stream.tell() - len(b"SCRIPT ERROR")))
                chunk = stream.read()
                if b"SCRIPT ERROR" in chunk or b"ERROR:" in chunk:
                    return f"Pilot {seat} logged an engine error"
            if all(code == 0 for code in codes):
                return None
            time.sleep(0.25)
    return f"Co-op voyage timed out after {timeout}s"


def result_for(seat, lines):
    results = [line for line in lines if line.startswith("RESULT ")]
    if len(results) == 1 and results[0].startswith(f"RESULT {seat} PASS "):
        return results[0]
    return None


def run_crew(args, work, launcher, signal):
    children = []
    logs = []
    try:
        for i in range(1, args.players + 1):
            user = work / f"profile-{i}"
            user.mkdir()
            env = profile_env(user)
            cmd, location = ([args.godot, "--path", str(ROOT)], str(work)) if launcher is None else launcher(i, user, signal)
            cmd += ["--audio-driver", "Dummy", "--max-fps", "90"]
            if args.verbose:
                cmd += ["--verbose"]
            if args.visual:
                cmd += ["--resolution", "1440x810", "--position", "-3600,-1800", "--disable-vsync"]
            else:
                cmd += ["--headless"]
            if launcher is None:
                cmd += ["--script", "res://tests/coop/RunPilot.gd"]
            cmd += ["--", location, str(i), str(args.players)]
            if signal:
                cmd.append("online")
                env["AEGIS_SIGNAL_URL"] = signal
            if args.visual:
                cmd.append("visual")
            if getattr(args, "quick", False):
                cmd.append("quick")
            if getattr(args, "attrition", False):
                cmd.append("attrition")
            if getattr(args, "autopilot", False):
                cmd.append("autopilot")
            if getattr(args, "final_loss", False):
                cmd.append("final-loss")
            log = (work / f"pilot-{i}.log").open("wb")
            logs.append(log)
            children.append(subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, env=env,
                                             creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0)))
        failure = wait_for_crew(children, logs, timeout=60) if getattr(args, "quick", False) else wait_for_crew(children, logs)
        for seat, log in enumerate(logs, 1):
            rows = Path(log.name).read_text(encoding="utf-8", errors="replace").splitlines()
            result = result_for(seat, rows)
            if result and not failure:
                print(result)
            else:
                failure = failure or f"Pilot {seat} did not produce one matching PASS result"
                cursor = next((i for i, line in enumerate(rows) if "ERROR" in line or " FAIL " in line), len(rows))
                print(f"Pilot {seat} log")
                print(*rows[max(0, cursor-9):cursor+12], sep="\n")
        if failure:
            raise SystemExit(failure)
    finally:
        for child in children:
            stop(child)
        for log in logs:
            log.close()
        (work / "room").unlink(missing_ok=True)


def parse_voyage_options(parser):
    """Keep editor runs and native QA builds on the same scenario flags."""
    parser.add_argument("--godot", default=DEFAULT_ENGINE)
    parser.add_argument("--short-code", action="store_true", help="Start the local signaling service and use a short invite")
    parser.add_argument("--signal-bin", type=Path, help="Use an exported service instead of the Godot editor")
    parser.add_argument("--quick", action="store_true",
                        help="Test crew fittings, a reward and bounty draft, sealing and departure without 15 battles")
    parser.add_argument("--attrition", action="store_true",
                        help="Eliminate the captain, spectate, transfer and finish with fewer pilots")
    parser.add_argument("--autopilot", action="store_true", help="Enter co-op through the Autopilot route")
    parser.add_argument("--final-loss", action="store_true", help="Lose all ships before overtime and check terminal standings")
    args = parser.parse_args()
    if args.quick and (args.attrition or args.final_loss):
        parser.error("--attrition and --final-loss need the full voyage")
    if args.signal_bin:
        if not args.signal_bin.is_file():
            parser.error(f"--signal-bin must name an existing service executable: {args.signal_bin}")
        args.short_code = True
    return args


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--players", type=int, choices=[2, 3, 4], default=2)
    parser.add_argument("--out", type=Path)
    parser.add_argument("--visual", action="store_true")
    parser.add_argument("--verbose", action="store_true")
    args = parse_voyage_options(parser)
    try:
        args.godot = resolve_godot(args.godot)
    except OSError as error:
        parser.error(str(error))
    if args.out:
        args.out.mkdir(parents=True, exist_ok=False)
        run(args, args.out.resolve())
    else:
        with tempfile.TemporaryDirectory(prefix="ag-coop-") as tmp:
            run(args, Path(tmp))


if __name__ == "__main__":
    main()

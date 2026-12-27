"""Windows / WSL cross-platform QA. Only disposable builds include the pilot."""
import argparse
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

if __package__:
    from . import export, export_signal, test_coop
else:
    import export
    import export_signal
    import test_coop


def wsl_path(path):
    return "/mnt/" + path.drive[0].lower() + path.as_posix()[2:]


def linux_command(wsl, user, binary, signal=None):
    home = wsl_path(user)
    # wsl.exe may reopen the shared Windows log at two independent offsets.
    # Merge inside Linux so buffered stdout cannot overwrite an engine error.
    cmd = [*wsl, "sh", "-c", 'exec "$@" 2>&1', "aegis-grid", "env",
           "GODOT_SILENCE_ROOT_WARNING=1", "XDG_DATA_HOME=" + home,
           "XDG_CONFIG_HOME=" + home, "XDG_CACHE_HOME=" + home]
    if signal:
        cmd.append("AEGIS_SIGNAL_URL=" + signal)
    return [*cmd, wsl_path(binary)]


def verify(args, tmp):
    stage = tmp / "qa"
    args.platforms = [mode for key, mode in [("W", "windows"), ("L", "linux")] if any(key in seats for seats in args.seats)]
    engine, _ = export.stage_game(args, stage, True)
    # A separate autoload operates the original game scene. The normal export
    # path copies neither tests nor this setting into a player package.
    # Keep the test-only scripts together outside the excluded tests/ tree.
    for path in ("coop/Pilot.gd", "presentation/BridgeDriver.gd"):
        destination = stage / "qa" / path
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(export.ROOT / "tests" / path, destination)
    with (stage / "project.godot").open("a", encoding="utf-8") as f:
        f.write('\n[autoload]\nTestPilot="*res://qa/coop/Pilot.gd"\n')
    export.run("QA import", *engine, "--import")
    binaries = {}
    for mode in args.platforms:
        preset, name, _ = export.TARGETS[mode]
        (tmp / mode).mkdir()
        executable = tmp / mode / name
        export.run(preset, *engine, "--export-release", preset, str(executable), timeout=1200)
        export.check_native(mode, executable)
        if not (executable.parent / export.ROOM_LIBRARY[mode]).is_file():
            raise SystemExit("Desktop extension missing")
        binaries[mode] = executable
    run_desktops(args, tmp, binaries)


def run_desktops(args, tmp, binaries):
    wsl = ["wsl.exe", "--distribution", args.wsl, "--exec"]
    linux_service = None
    if args.signal_bin:
        with args.signal_bin.open("rb") as binary:
            if binary.read(4) == b"\x7fELF":
                linux_service = args.signal_bin.resolve()
    elif args.short_code and "linux" in binaries:
        # Windows forwards localhost to WSL2. In NAT mode the reverse
        # direction does not reach a Windows loopback-only listener.
        service_engine = export_signal.prepare(args.godot, tmp / "signal-src")
        linux_service = export_signal.build_binary(service_engine, "linux", tmp / "signal-linux")

    for attempt, seats in enumerate(args.seats):
        work = tmp / f"{attempt}-{seats}"
        work.mkdir()
        args.players = len(seats)
        if not args.short_code and "W" in seats and "L" in seats:
            # Direct invites use the shared virtual LAN, never the beacon.
            gateway = subprocess.check_output(wsl + ["ip", "-4", "route", "show", "default"], text=True).split()[2]
            guest = subprocess.check_output(wsl + ["hostname", "-I"], text=True).split()[0]
            for index, seat in enumerate(seats, 1):
                if seat != seats[0]:
                    (work / f"route-{index}").write_text(gateway if seats[0] == "W" else guest, "ascii")

        def launcher(index, user, signal):
            if seats[index - 1] == "W":
                return [str(binaries["windows"])], str(work)
            return linux_command(wsl, user, binaries["linux"], signal), wsl_path(work)

        def launch_service(user):
            return linux_command(wsl, user, linux_service)

        print("Seat order", seats, flush=True)
        service = launch_service if linux_service and ("L" in seats or args.signal_bin) else None
        test_coop.run(args, work, launcher, service)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(
        description=__doc__,
        epilog="For Linux seats on WSL2 NAT, use --short-code alone or select a Linux --signal-bin. "
               "A Windows service on 127.0.0.1 cannot be reached from a NAT guest.")
    parser.add_argument("--wsl", default="Ubuntu")
    parser.add_argument("--seats", nargs="+", default=["WL", "LW", "WLLW"])
    parser.set_defaults(visual=False, verbose=False)
    config = test_coop.parse_voyage_options(parser)
    if any(not 2 <= len(s) <= 4 or set(s) - set("WL") for s in config.seats):
        parser.error("Use two to four W or L seats per configuration.")
    with TemporaryDirectory(prefix="Aegis-Desktop-") as folder:
        verify(config, Path(folder))

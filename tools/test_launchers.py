"""Regression checks for the suite and multiplayer launchers."""
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, patch

if __package__:
    from . import compare_pilots, godot_env, test as runner, test_coop, test_desktop
else:
    import compare_pilots
    import godot_env
    import test as runner
    import test_coop
    import test_desktop


class SuiteChecks(unittest.TestCase):
    def test_deep_shader_cache_cleanup_spares_the_callers_other_files(self):
        with TemporaryDirectory() as caller, patch.object(runner.tempfile, "tempdir", caller):
            keep = Path(caller) / "Aegis-Check-existing"
            keep.mkdir()
            marker = keep / "save"
            marker.write_bytes(b"untouched")
            with runner.suite_workspace() as work:
                self.assertTrue(work.parent.samefile(caller))
                self.assertFalse(str(work).startswith("\\\\?\\"))
                cache = work / "profile-Dock" / "Godot" / "app_userdata" / "Aegis Grid" / "shader_cache"
                cache /= "CanvasOcclusionShaderGLES3"
                if sys.platform == "win32":
                    # Simulate Godot's long-path writes even with MAX_PATH enforced.
                    path = str(cache)
                    cache = Path("\\\\?\\UNC\\" + path[2:] if path.startswith("\\\\") else "\\\\?\\" + path)
                for _ in range(3):
                    cache /= "f" * 64
                cache.mkdir(parents=True)
                (cache / "shader.cache").write_bytes(b"shader")
            self.assertEqual(list(Path(caller).iterdir()), [keep])
            self.assertEqual(marker.read_bytes(), b"untouched")

    def test_windows_temp_prefix_stays_out_of_engine_paths(self):
        for plain, extended in ((r"C:\Test Run", r"\\?\C:\Test Run"),
                                (r"\\server\share\run", r"\\?\UNC\server\share\run")):
            for parent in (plain, extended):
                with self.subTest(parent=parent), patch.object(sys, "platform", "win32"), \
                        patch.object(runner.tempfile, "gettempdir", return_value=parent), \
                        patch.object(runner.tempfile, "TemporaryDirectory") as create:
                    create.return_value.__enter__.return_value = extended + r"\Aegis-Check-xyz"
                    with runner.suite_workspace() as work:
                        self.assertEqual(str(work), plain + r"\Aegis-Check-xyz")
                    self.assertEqual(create.call_args.kwargs["dir"], extended)

    def test_entry_points_support_scripts_and_modules(self):
        for tool in ("test", "test_coop", "test_desktop", "compare_pilots", "export", "export_signal"):
            option = "--list" if tool == "test" else "--help"
            for command in ([f"tools/{tool}.py"], ["-m", f"tools.{tool}"]):
                with self.subTest(command=command):
                    result = subprocess.run([sys.executable, *command, option], cwd=runner.ROOT,
                                            capture_output=True, encoding="utf-8", errors="replace", timeout=20)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertIn("Core" if tool == "test" else "--help", result.stdout)

    def test_a_timed_out_wave_cannot_be_a_win(self):
        wave = dict(wave=7, ticks=3600, hits=4, defense=3, gear=[0] * 8, won=True, timeout=False)
        self.assertTrue(compare_pilots.valid_wave(wave, 7))
        wave["timeout"] = True
        self.assertFalse(compare_pilots.valid_wave(wave, 7))
        wave["won"] = False
        self.assertTrue(compare_pilots.valid_wave(wave, 7))

    def test_console_only_compile_errors_stop_a_pilot_collection(self):
        with TemporaryDirectory() as folder:
            log = Path(folder) / "check-trials.log"
            log.write_text("Godot 4.8", "utf-8")
            failure = Mock(returncode=0, stdout="SCRIPT ERROR: Compile Error: dependency")
            with patch.object(compare_pilots.subprocess, "run", return_value=failure), patch("sys.stdout", io.StringIO()):
                with self.assertRaisesRegex(ValueError, "check-trials"):
                    compare_pilots.run_stage(["godot"], {}, log, 10)
            self.assertIn("Compile Error", log.read_text("utf-8"))

    def test_unresponsive_pilot_trial_reports_the_stalled_stage(self):
        timeout = compare_pilots.subprocess.TimeoutExpired(["godot"], 10, output=b"pilot started")
        with TemporaryDirectory() as folder, patch.object(compare_pilots.subprocess, "run", side_effect=timeout):
            log = Path(folder) / "voyages.log"
            with self.assertRaisesRegex(ValueError, "voyages timed out after 10s"):
                compare_pilots.run_stage(["godot"], {}, log, 10)
            self.assertIn("pilot started\nvoyages timed out after 10s", log.read_text("utf-8"))

    def test_output_paths_cannot_overwrite_each_other(self):
        with TemporaryDirectory() as folder:
            dest = Path(folder) / "measurements.csv"
            dest.write_text("previous", "utf-8")
            alias = dest.parent / "sub" / ".." / dest.name
            parent = Path(folder) / "measurements"
            child = parent / "curve.csv"
            for csv, other in ((dest, alias), (parent, child), (child, parent)):
                for option in ("--report", "--damage-log"):
                    command = ["test.py", "--curve-csv", str(csv), option, str(other)]
                    with self.subTest(option=option, csv=csv), patch.object(sys, "argv", command), \
                            patch.object(runner, "resolve_godot", side_effect=AssertionError("started a run")), \
                            patch("sys.stderr", new_callable=io.StringIO) as errors:
                        with self.assertRaises(SystemExit):
                            runner.main()
                        self.assertIn("different files", errors.getvalue())
                        self.assertFalse(parent.exists())
            self.assertEqual(dest.read_text("utf-8"), "previous")

    @unittest.skipUnless(shutil.which("pwsh"), "PowerShell 7 not installed")
    def test_powershell_rejects_overlapping_files_before_running_godot(self):
        with TemporaryDirectory() as folder:
            parent = Path(folder) / "measurements"
            child = parent / "curve.csv"
            launcher = Path(__file__).with_name("Test-FlightLab.ps1")
            for csv, other in ((parent, parent), (parent, child), (child, parent)):
                with self.subTest(csv=csv, log=other):
                    result = subprocess.run(["pwsh", "-NoProfile", "-NonInteractive", "-File", str(launcher),
                                             "-Godot", "unused-engine", "-CurveCsv", str(csv), "-DamageLog", str(other)],
                                            capture_output=True, encoding="utf-8", errors="replace", timeout=30)
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn("different files", result.stderr)
                    self.assertFalse(parent.exists())

    def test_missing_engine_and_io_errors_replace_a_stale_success_report(self):
        with TemporaryDirectory() as folder:
            dest = Path(folder) / "report.json"
            command = ["test.py", "--suite", "Session,Market", "--report", str(dest), "--skip-import"]
            for engine in (None, sys.executable):
                dest.write_text('{"failed":0}', "utf-8")
                with self.subTest(engine=engine), patch.object(sys, "argv", command), \
                        patch.object(godot_env.shutil, "which", return_value=engine), \
                        patch.object(runner, "run_suite", side_effect=PermissionError("access denied")), \
                        patch("sys.stdout", io.StringIO()), patch("sys.stderr", io.StringIO()):
                    self.assertEqual(runner.main(), 1)
                    report = json.loads(dest.read_text("utf-8"))
                    self.assertEqual(report["failed"], 1)
                    self.assertEqual(report["skipped"], ["Market", "Session"])
                    issue = "access denied" if engine else "not found"
                    self.assertIn(issue, report["launcher"]["message"])

    @unittest.skipUnless(hasattr(os, "mkfifo"), "requires POSIX named pipes")
    def test_a_report_cannot_replace_a_named_pipe(self):
        with TemporaryDirectory() as folder:
            pipe = Path(folder) / "output"
            # A destination can change type while the suites run.
            with self.assertRaisesRegex(OSError, "regular file"):
                with runner.staged_output(pipe) as staged:
                    staged.write_bytes(b"result")
                    os.mkfifo(pipe)
            self.assertTrue(pipe.is_fifo())
            command = ["test.py", "--report", str(pipe), "--suite", "Market"]
            with patch.object(sys, "argv", command), patch("sys.stderr", io.StringIO()) as errors, \
                    patch.object(runner, "resolve_godot", side_effect=AssertionError("started a run")):
                with self.assertRaises(SystemExit):
                    runner.main()
                self.assertIn("regular file", errors.getvalue())
            self.assertTrue(pipe.is_fifo())

    def test_unwritable_report_does_not_announce_success_or_truncate_previous_data(self):
        original = Path.write_text
        with TemporaryDirectory() as folder:
            dest = Path(folder) / "report.json"
            dest.write_text("previous", "utf-8")

            def interrupted(path, text, *args, **kwargs):
                original(path, text[:4], *args, **kwargs)
                raise OSError("disk full")

            command = ["test.py", "--suite", "Market", "--report", str(dest),
                       "--skip-import", "--godot", sys.executable]
            with patch.object(sys, "argv", command), patch.object(Path, "write_text", interrupted), \
                    patch.object(runner, "run_suite", return_value={"checks": 1, "message": "OK"}), \
                    patch("sys.stdout", io.StringIO()) as output, patch("sys.stderr", io.StringIO()) as errors:
                self.assertEqual(runner.main(), 1)
            self.assertNotIn("0 failed", output.getvalue())
            self.assertIn("disk full", errors.getvalue())
            self.assertEqual(dest.read_text("utf-8"), "previous")
            self.assertEqual(list(dest.parent.iterdir()), [dest])

    def test_file_in_place_of_report_parent_stops_before_running_checks(self):
        with TemporaryDirectory() as folder:
            blocked = Path(folder) / "file"
            blocked.write_text("previous", "utf-8")
            command = ["test.py", "--suite", "Market", "--report", str(blocked / "report.json"),
                       "--skip-import", "--godot", sys.executable]
            with patch.object(sys, "argv", command), patch.object(runner, "run_suite") as run, \
                    patch("sys.stdout", io.StringIO()) as output, patch("sys.stderr", io.StringIO()):
                self.assertEqual(runner.main(), 1)
                run.assert_not_called()
            self.assertNotIn("0 failed", output.getvalue())
            self.assertEqual(blocked.read_text("utf-8"), "previous")

    def test_an_interrupted_curve_copy_preserves_the_previous_measurements(self):
        with TemporaryDirectory() as folder:
            dest = Path(folder) / "curve.csv"
            report = Path(folder) / "status.json"
            dest.write_bytes(b"previous")

            def generate(args, work, label, flags, finish):
                (work / "curve.csv").write_bytes(b"row\n" * 16)
                return [], ["CURVE complete"]

            def interrupted(src, target):
                target.write_bytes(src.read_bytes()[:4])
                raise OSError("copy interrupted")

            command = ["test.py", "--suite", "Curve", "--runs", "1", "--curve-csv", str(dest),
                       "--report", str(report), "--skip-import", "--godot", sys.executable]
            with patch.object(sys, "argv", command), patch.object(runner, "run_engine", side_effect=generate), \
                    patch.object(runner.shutil, "copyfile", side_effect=interrupted), \
                    patch("sys.stdout", io.StringIO()), patch("sys.stderr", io.StringIO()):
                self.assertEqual(runner.main(), 1)
            self.assertEqual(dest.read_bytes(), b"previous")
            self.assertEqual(json.loads(report.read_text("utf-8"))["failed"], 1)

    def test_import_failure_replaces_a_stale_success_report(self):
        with TemporaryDirectory() as folder:
            dest = Path(folder) / "report.json"
            dest.write_text('{"failed":0}', "utf-8")
            command = ["test.py", "--suite", "Session,Market", "--report", str(dest), "--godot", sys.executable]
            failure = runner.CheckFailure("Import", ["missing asset"], ["diagnostic"])
            with patch.object(sys, "argv", command), patch.object(runner, "prepare_extension_list"), \
                    patch.object(runner, "run_engine", side_effect=failure) as invoke, patch("sys.stdout", io.StringIO()):
                self.assertEqual(runner.main(), 1)
            invoke.assert_called_once()
            report = json.loads(dest.read_text("utf-8"))
            self.assertEqual(report["failed"], 1)
            self.assertEqual(report["import"]["problems"], ["missing asset"])
            self.assertEqual(report["skipped"], ["Market", "Session"])
            self.assertFalse(report["suites"])


class LauncherChecks(unittest.TestCase):
    def test_missing_editor_does_not_claim_an_output_directory(self):
        with TemporaryDirectory() as folder:
            absent = str(Path(folder) / "missing-editor")
            for tool, options in (("test_coop", ["--godot", absent, "--out"]),
                                  ("compare_pilots", ["--collect", ".", "--engine", absent])):
                target = Path(folder) / tool
                with self.subTest(tool=tool):
                    result = subprocess.run([sys.executable, "-m", f"tools.{tool}", *options, str(target)],
                                            cwd=runner.ROOT, capture_output=True, encoding="utf-8",
                                            errors="replace", timeout=20)
                    self.assertEqual(result.returncode, 2, result.stderr)
                    self.assertIn("Godot executable not found", result.stderr)
                    self.assertFalse(target.exists())

    def test_pilot_collection_only_keeps_measurements_and_logs(self):
        with TemporaryDirectory() as folder:
            root = Path(folder)
            for name in ("assets", "addons", "tests", "src"):
                (root / name).mkdir()
            for name in ("project.godot", "default_bus_layout.tres", "ship_icon.png", "ship_icon.png.import"):
                (root / name).touch()

            def stage(command, env, log, timeout):
                profile = Path(env["APPDATA"])
                self.assertTrue(profile.is_dir())
                project = Path(command[command.index("--path") + 1])
                self.assertFalse(profile.is_relative_to(project))
                (profile / "preferences.cfg").touch()
                log.write_text("started", "utf-8")
                if fail:
                    raise ValueError("failed stage")

            for fail in (False, True):
                target = root / ("failed" if fail else "success")
                with self.subTest(fail=fail), patch.object(compare_pilots, "REFEREE", root), \
                        patch.object(compare_pilots, "run_stage", side_effect=stage) as run:
                    if fail:
                        with self.assertRaisesRegex(ValueError, "failed stage"):
                            compare_pilots.collect(root, target, sys.executable)
                    else:
                        compare_pilots.collect(root, target, sys.executable)
                    self.assertTrue((target / "import.log").is_file())
                    self.assertFalse(Path(run.call_args.args[1]["APPDATA"]).exists())

    def test_missing_beacon_stops_before_creating_seats_or_building_the_game(self):
        with TemporaryDirectory() as folder:
            absent = str(Path(folder) / "missing-service")
            for tool in ("test_coop", "test_desktop"):
                with self.subTest(tool=tool):
                    result = subprocess.run([sys.executable, "-m", f"tools.{tool}", "--signal-bin", absent,
                                             "--godot", "unused-editor"], cwd=runner.ROOT, capture_output=True,
                                            encoding="utf-8", errors="replace", timeout=10)
                    self.assertEqual(result.returncode, 2)
                    self.assertIn("--signal-bin must name", result.stderr)

    def test_child_profiles_do_not_use_the_desktop_user_directory(self):
        with patch.object(sys, "platform", "darwin"):
            for key in ("HOME", "APPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
                self.assertEqual(godot_env.profile_env(Path("pilot-1"))[key], "pilot-1")

    def test_a_passing_crew_cannot_hide_a_broken_signal_service(self):
        args = SimpleNamespace(short_code=True, godot="godot")
        for status, message in ((3, ""), (None, "SCRIPT ERROR: signaling failed")):
            with self.subTest(status=status), TemporaryDirectory() as folder:
                work = Path(folder)
                server = Mock()
                server.poll.return_value = None
                with patch.object(test_coop.subprocess, "Popen", return_value=server), \
                        patch.object(test_coop.socket, "create_connection"), \
                        self.assertRaisesRegex(SystemExit, "signaling"):
                    with test_coop.rendezvous(args, work):
                        server.poll.return_value = status
                        (work / "signal" / "signal.log").write_text(message, encoding="utf-8")
                if status is None:
                    server.terminate.assert_called_once()

    def test_only_one_terminal_result_for_the_expected_seat_counts(self):
        partial = "PASS dock purchase, fitting, discovery and switching"
        result = "RESULT 2 PASS full voyage waves=15 drafts=5"
        self.assertEqual(test_coop.result_for(2, [partial, result]), result)
        for lines in ([partial], [result, result], ["RESULT 2 FAIL timeout", result]):
            self.assertIsNone(test_coop.result_for(2, lines))
        self.assertIsNone(test_coop.result_for(1, [result]))

    @unittest.skipUnless(os.name == "posix", "runs the Linux side of the WSL launcher")
    def test_linux_diagnostics_share_one_stream_before_crossing_wsl(self):
        with patch.object(test_desktop, "wsl_path", side_effect=str):
            cmd = test_desktop.linux_command([], "/mnt/e/QA crew", sys.executable)
        probe = ("import os, sys; print('ERROR: bad frame', file=sys.stderr); "
                 "print(os.environ['XDG_DATA_HOME'], sys.argv[1])")
        result = subprocess.run([*cmd, "-c", probe, "seat $2"], check=True, capture_output=True,
                                text=True, timeout=10)
        self.assertEqual(result.stderr, "")
        self.assertEqual(result.stdout.splitlines(), ["ERROR: bad frame", "/mnt/e/QA crew seat $2"])

    def test_zero_exit_does_not_hide_a_split_engine_error(self):
        child = Mock()
        child.poll.side_effect = [None, 0]
        with TemporaryDirectory() as folder:
            with (Path(folder) / "pilot.log").open("wb", buffering=0) as log:
                log.write(b"normal frame\nSCRIPT ER")
                with patch.object(test_coop.time, "sleep", lambda _: log.write(b"ROR: bad frame\n")):
                    issue = test_coop.wait_for_crew([child], [log])
        self.assertIn("Pilot 1", issue)


if __name__ == "__main__":
    unittest.main()

"""Regression checks for the suite and multiplayer launchers."""
import io
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import Mock, patch

import compare_pilots
import test as runner
import test_coop


class SuiteChecks(unittest.TestCase):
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
            for option in ("--report", "--damage-log"):
                command = ["test.py", "--curve-csv", str(dest), option, str(alias)]
                with self.subTest(option=option), patch.object(sys, "argv", command), \
                        patch.object(runner, "resolve_godot", side_effect=AssertionError("started a run")), \
                        patch("sys.stderr", new_callable=io.StringIO) as errors:
                    with self.assertRaises(SystemExit):
                        runner.main()
                    self.assertIn("different files", errors.getvalue())
            self.assertEqual(dest.read_text("utf-8"), "previous")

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
    def test_only_one_terminal_result_for_the_expected_seat_counts(self):
        partial = "PASS dock purchase, fitting, discovery and switching"
        result = "RESULT 2 PASS full voyage waves=15 drafts=5"
        self.assertEqual(test_coop.result_for(2, [partial, result]), result)
        for lines in ([partial], [result, result], ["RESULT 2 FAIL timeout", result]):
            self.assertIsNone(test_coop.result_for(2, lines))
        self.assertIsNone(test_coop.result_for(1, [result]))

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

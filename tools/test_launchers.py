"""Regression checks for the multiplayer test harness."""
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import Mock, patch

import test_coop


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

"""Check the batch runner with compiler reports, without building the SDK."""
import json
from pathlib import Path
import subprocess
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))
import sdk_tests


def report(paths, listing=False, **updates):
    choices = [{"path": p, "name": p + ".test"} for p in paths if not p.startswith("fixture")]
    count = len(choices)
    data = dict(choices=choices, ok=True, listing=listing, picked=count, listed=count if listing else 0,
                executed=0 if listing else count, passed=0 if listing else count,
                cached=0, failed=0, refused=0, skipped=0, omitted=0)
    return subprocess.CompletedProcess([], 0, json.dumps({**data, **updates}).encode())


class BatchTests(unittest.TestCase):
    def test_fixtures_and_oom(self):
        files = ["a", "fixture1", "fixture2", "fixture3", "fixture4", "b", "c", "d", "e"]
        attempts = []

        def blood(exe, paths, listing=False):
            if listing:
                self.assertEqual(files, paths)
            else:
                attempts.append(paths)
                if paths == ["c", "d"]:
                    return subprocess.CompletedProcess([], -9, b"")
            return report(paths, listing)

        with patch.object(sdk_tests, "invoke", blood):
            sdk_tests.run("blood", files, 2)
        self.assertEqual(attempts, [["a", "b"], ["c", "d"], ["c"], ["d"], ["e"]])

    def test_refuse_mismatched_or_incomplete_results(self):
        for response in (report(["b"]), report([], picked=1), report(["a"], refused=1),
                         report(["a"], cached=1), report(["a"], passed=0), report(["a"], omitted=1),
                         subprocess.CompletedProcess([], 137, b"")):
            with self.subTest(response=response), patch.object(sdk_tests, "invoke",
                    side_effect=[report(["a"], True), response]), self.assertRaises(SystemExit):
                sdk_tests.run("blood", ["a"], 1)
        with patch.object(sdk_tests, "invoke", return_value=report(["other"], True)), \
                self.assertRaises(SystemExit):
            sdk_tests.run("blood", ["a"], 1)


if __name__ == "__main__":
    unittest.main()

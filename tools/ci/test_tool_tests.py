"""Tests of tool_tests.py: none is missed, and none passes without testing.

    python tools/ci/test_tool_tests.py
"""
import contextlib
import io
import os
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import tool_tests  # noqa: E402

GOOD = "import unittest\nclass T(unittest.TestCase):\n    def test_it(self):\n        self.assertTrue(%s)\n"
STARTS = "unittest.main()\n"


class ToolTestsTest(unittest.TestCase):
    def _run(self, **files):
        with tempfile.TemporaryDirectory() as root:
            os.makedirs(os.path.join(root, "tools", "new"))
            for name, words in files.items():
                with open(os.path.join(root, "tools", "new", name + ".py"), "w", encoding="utf-8") as handle:
                    handle.write(words)
            said = io.StringIO()
            with contextlib.redirect_stdout(said):
                code = tool_tests.main([], root)
            return code, said.getvalue()

    def test_a_new_tools_tests_are_found_by_their_name(self):
        code, said = self._run(test_new=GOOD % True + STARTS, new="raise SystemExit(1)")
        self.assertEqual(code, 0, said)
        self.assertIn("1 of 1 passed", said)

    def test_one_failure_fails_it_and_the_rest_still_run(self):
        code, said = self._run(test_a=GOOD % False + STARTS, test_b=GOOD % True + STARTS)
        self.assertEqual(code, 1)
        self.assertIn("failed: tools/new/test_a.py", said)
        self.assertIn("ok   tools/new/test_b.py", said)

    def test_a_file_that_tests_nothing_does_not_pass(self):
        code, said = self._run(test_forgot=GOOD % True)
        self.assertEqual(code, 1)
        self.assertIn("ran no tests", said)

    def test_finding_none_at_all_is_a_failure(self):
        self.assertEqual(self._run()[0], 1)

    def test_the_repos_own_are_found(self):
        found = tool_tests.found(tool_tests.ROOT)
        self.assertIn("tools/ci/test_tool_tests.py", found)
        self.assertIn("tools/studio/test_studio.sh", found)


if __name__ == "__main__":
    unittest.main()

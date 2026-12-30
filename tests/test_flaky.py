import os, pathlib, unittest
MARK = pathlib.Path("/tmp/flaky-once")
class Flaky(unittest.TestCase):
    def test_fails_only_the_first_time_after_a_merge(self):
        if os.environ.get("GITHUB_EVENT_NAME") == "push" and not MARK.exists():
            MARK.write_text("seen")
            self.fail("the first time after the merge")

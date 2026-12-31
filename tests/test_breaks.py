import os
import unittest


class Breaks(unittest.TestCase):
    def test_fails_always_after_the_merge(self):
        self.assertNotEqual(os.environ.get("GITHUB_WORKFLOW"), "after")

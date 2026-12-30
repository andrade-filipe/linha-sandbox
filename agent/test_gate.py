"""Each rule is seen blocking the bad case and letting the good one through. Run: python3 -m unittest discover -s agent"""
import copy
import os
import unittest

from gate import decide, owned, owner_patterns
from gh import digest

os.environ.setdefault("NAME", "test")
os.environ.setdefault("WRITES", "")
from watch import stuck  # noqa: E402

RULES = {
    "authors": ["andrade-filipe", "github-actions[bot]"],
    "max_lines": 400,
    "test_globs": ["tests/*", "*/tests/*"],
    "test_decl": r"^\s*def test_|#\[test\]",
    "test_skip": r"@unittest\.skip|#\[ignore",
}
GOOD = {
    "agents_on": True,
    "pr": {"head_sha": "a1", "draft": False, "same_repo": True, "author": "github-actions[bot]"},
    "ci": {"sha": "a1", "conclusion": "success"},
    "verdict": {"sha": "a1", "decision": "approve"},
    "files": [{"path": "src/sum.py", "status": "modified", "changes": 4, "patch": "-    return a\n+    return a + b"}],
    "files_truncated": False,
    "owner_paths": [".github/", "check.sh", "agent/"],
    "owner_approved_sha": None,
}


def case(**changes):
    facts = copy.deepcopy(GOOD)
    for key, value in changes.items():
        if isinstance(value, dict) and isinstance(facts.get(key), dict):
            facts[key].update(value)
        else:
            facts[key] = value
    return decide(facts, RULES)


def touching(path, status="modified", patch="+x", **more):
    return [dict({"path": path, "status": status, "changes": 1, "patch": patch}, **more)]


class Gate(unittest.TestCase):
    def test_good_change_merges(self):
        self.assertEqual(case()["next"], "merge")

    def test_switch_off_stops_everything(self):
        self.assertEqual(case(agents_on=False)["next"], "off")

    def test_red_ci_goes_back_to_the_author(self):
        self.assertEqual(case(ci={"conclusion": "failure"})["next"], "fix")

    def test_ci_of_another_commit_does_not_count(self):
        self.assertNotEqual(case(ci={"sha": "b2"})["state"], "success")

    def test_missing_review_is_not_approval(self):
        self.assertEqual(case(verdict=None)["state"], "failure")

    def test_stale_review_is_not_approval(self):
        self.assertEqual(case(verdict={"sha": "b2"})["state"], "failure")

    def test_invalid_decision_is_not_approval(self):
        self.assertEqual(case(verdict={"decision": "LGTM"})["state"], "failure")

    def test_reject_blocks(self):
        self.assertEqual(case(verdict={"decision": "reject"})["next"], "fix")

    def test_changing_the_judge_waits_for_the_owner(self):
        for path in (".github/workflows/ci.yml", "check.sh", "agent/gate.py"):
            self.assertEqual(case(files=touching(path))["next"], "owner", path)

    def test_moving_a_judge_file_away_waits_for_the_owner(self):
        self.assertEqual(case(files=touching("old.sh", "renamed", previous="check.sh"))["next"], "owner")

    def test_removed_test_waits_for_the_owner(self):
        self.assertEqual(case(files=touching("tests/test_a.py", "removed", None))["next"], "owner")
        self.assertEqual(case(files=touching("tests/test_a.py", patch="-def test_a():\n-    pass"))["next"], "owner")

    def test_silenced_test_waits_for_the_owner(self):
        self.assertEqual(case(files=touching("tests/test_a.py", patch="+@unittest.skip('later')"))["next"], "owner")

    def test_renamed_test_is_fine(self):
        self.assertEqual(case(files=touching("tests/test_a.py", patch="-def test_a():\n+def test_b():"))["next"], "merge")

    def test_big_change_waits_for_the_owner(self):
        big = touching("src/sum.py")
        big[0]["changes"] = 401
        self.assertEqual(case(files=big)["next"], "owner")

    def test_fork_and_unknown_author_wait_for_the_owner(self):
        self.assertEqual(case(pr={"same_repo": False})["next"], "owner")
        self.assertEqual(case(pr={"author": "stranger"})["next"], "owner")

    def test_owner_approval_counts_only_for_the_same_commit(self):
        f = touching("check.sh")
        self.assertEqual(case(files=f, owner_approved_sha="a1")["next"], "merge")
        self.assertEqual(case(files=f, owner_approved_sha="b2")["next"], "owner")

    def test_owner_approval_does_not_replace_ci_or_review(self):
        self.assertEqual(case(owner_approved_sha="a1", ci={"conclusion": "failure"})["state"], "failure")
        self.assertEqual(case(owner_approved_sha="a1", verdict=None)["state"], "failure")

    def test_revert_skips_the_review_but_not_ci(self):
        f = touching("tests/test_a.py", "removed", None)
        self.assertEqual(case(revert=True, verdict=None, files=f)["next"], "merge")
        self.assertEqual(case(revert=True, ci={"conclusion": "failure"})["state"], "failure")

    def test_digest_survives_a_moved_base_but_not_a_changed_line(self):
        f = lambda patch: [{"path": "src/a.py", "status": "modified", "patch": patch}]
        here, moved = f("@@ -1,2 +1,2 @@ def a\n-x\n+y"), f("@@ -91,2 +95,2 @@ def b\n-x\n+y")
        self.assertEqual(digest(here), digest(moved))
        self.assertNotEqual(digest(here), digest(f("@@ -1,2 +1,2 @@ def a\n-x\n+z")))
        binary = lambda blob: [{"path": "a.png", "status": "added", "patch": None, "blob": blob}]
        self.assertNotEqual(digest(binary("1")), digest(binary("2")))

    def test_a_full_quota_waits_and_does_not_call_the_owner(self):
        self.assertEqual(case(verdict=None, temporary=True)["next"], "off")
        self.assertEqual(case(verdict=None)["next"], "owner")

    def test_the_watch_knows_stuck_from_waiting(self):
        self.assertTrue(stuck(None, 30, 20))
        self.assertFalse(stuck(None, 5, 20))
        self.assertTrue(stuck(("pending", "temporary failure of the model", 30), 40, 20))
        self.assertFalse(stuck(("pending", "touches what only the owner changes", 900), 900, 20))
        self.assertFalse(stuck(("failure", "CI: failure", 900), 900, 20))

    def test_codeowners(self):
        pats = owner_patterns("# comment\n/.github/ @me\ncheck.sh @me\nCargo.* @me # deps\n")
        self.assertTrue(owned(".github/workflows/x.yml", pats))
        self.assertTrue(owned("Cargo.lock", pats))
        self.assertFalse(owned("src/github/x.py", pats))


if __name__ == "__main__":
    unittest.main()

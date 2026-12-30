"""Finds what stopped without saying so and starts it again. No model: it only reads states and restarts workflows.

A pull request is stuck when its commit has no decision, or a decision that waits for something that already passed.
An issue is stuck when it is ready for an agent and nobody took it. Three tries in a day, then the owner.
"""
import datetime as dt
import os

import act
import gh

QUIET = int(os.environ.get("QUIET_MINUTES", "20"))
TRIES = 3
NOW = dt.datetime.now(dt.timezone.utc)
CI, REVIEWER, AUTHOR = os.environ.get("CI", "ci.yml"), os.environ.get("REVIEWER", "reviewer.yml"), os.environ.get("AUTHOR", "")


def age(stamp):
    return (NOW - dt.datetime.fromisoformat(stamp.replace("Z", "+00:00"))).total_seconds() / 60


def stuck(gate, commit_age, quiet):
    """gate: (state, description, age in minutes) or None. Waiting for the owner is not stuck: it is on the list."""
    if gate is None:
        return commit_age > quiet
    state, text, minutes = gate
    waits = text.startswith(("temporary", "bringing the branch up to date", "no CI result"))
    return state == "pending" and waits and minutes > quiet


def tries(workflow, title):
    since = (NOW - dt.timedelta(days=1)).strftime("%Y-%m-%dT%H:%M:%SZ")
    runs = gh.api(f"repos/{gh.REPO}/actions/workflows/{workflow}/runs?created=>={since}&per_page=100")["workflow_runs"]
    return sum(r["display_title"] == title and r["conclusion"] != "skipped" for r in runs)


def main():
    if os.environ.get("AGENTS_ON", "true").lower() == "false":
        return print("agents are switched off")
    base, found = gh.api(f"repos/{gh.REPO}")["default_branch"], 0
    for p in gh.api(f"repos/{gh.REPO}/pulls?state=open&base={base}&per_page=100", paginate=True):
        if p["draft"] or not p["head"]["repo"] or p["head"]["repo"]["full_name"] != gh.REPO:
            continue
        n, sha = p["number"], p["head"]["sha"]
        last = next((s for s in gh.api(f"repos/{gh.REPO}/commits/{sha}/statuses?per_page=100") if s["context"] == "gate"), None)
        when = gh.api(f"repos/{gh.REPO}/commits/{sha}")["commit"]["committer"]["date"]
        if not stuck(last and (last["state"], last["description"] or "", age(last["created_at"])), age(when), QUIET):
            continue
        found += 1
        if tries(REVIEWER, f"reviewer #{n} {sha}") >= TRIES:
            act.ask_owner(n, "watch", f"This pull request stopped {TRIES} times in a day without a decision. See the runs of `{REVIEWER}`.")
        elif gh.ci_result(sha, CI):
            act.start(REVIEWER, base, {"pr": str(n), "sha": sha})
        else:
            act.wake(p["head"]["ref"])
        print(f"stuck: pull request {n} at {sha[:7]}")
    ready = gh.api(f"repos/{gh.REPO}/issues?state=open&labels=agent-ready&per_page=100", paginate=True) if AUTHOR else []
    for i in ready:
        if i.get("pull_request") or age(i["updated_at"]) <= QUIET or act.NEEDS_OWNER in [l["name"] for l in i["labels"]]:
            continue
        found += 1
        if tries(AUTHOR, f"author #{i['number']}") >= TRIES:
            act.ask_owner(i["number"], "watch", f"The author agent stopped {TRIES} times in a day on this issue. See the runs of `{AUTHOR}`.")
        else:
            act.start(AUTHOR, base, {"issue": str(i["number"])})
        print(f"stuck: issue {i['number']}")
    print("stuck items:", found)


if __name__ == "__main__":
    main()

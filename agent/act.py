"""The only place that writes. Runs after the model, never runs one, and does only what WRITES allows.

env: NAME, WRITES (gate comment ask issue pr), SUBJECT (number, from the event), SHA (from the event),
     CI (workflow file), KICK (workflow to start when the token cannot trigger CI by itself), AGENTS_ON, DEFAULT_BRANCH
Leaves `wake=<branch>` in GITHUB_OUTPUT when it wrote a branch whose checks still have to start.
"""
import json
import os
import pathlib
import re
import subprocess
import sys

import gate
import gh

OWNER = gh.REPO.split("/")[0]
NAME, WRITES = os.environ["NAME"], os.environ["WRITES"].split()
SUBJECT, SHA = os.environ.get("SUBJECT", ""), os.environ.get("SHA", "")
NEEDS_OWNER = "needs-owner"
TEMPORARY = re.compile(r"usage limit|rate limit|hit your (\w+ )?limit|overloaded|\b(429|503|529)\b", re.I)
TOKENISH = re.compile(r"(gh[pousr]_[A-Za-z0-9]{20,}|github_pat_\w{20,}|sk-ant-[\w-]{10,}|-----BEGIN [A-Z ]*PRIVATE KEY)")


def clean(text, limit=3000):
    """Model text goes public: no secrets, no pings, no links out of this repository."""
    text = str(text or "")
    if TOKENISH.search(text):
        sys.exit("::error::the answer contains something that looks like a credential; nothing was written")
    text = re.sub(r"https?://(?!github\.com/" + re.escape(gh.REPO) + r"[/#?\s]|github\.com/" + re.escape(gh.REPO) + r"$)\S+", "[link removed]", text)
    text = re.sub(r"(?<![\w`])@(?=[A-Za-z0-9])", "@\u200b", text)
    return text[:limit]


def load_answer():
    path = pathlib.Path("answer/answer.json")
    if not path.exists() or not path.stat().st_size or path.stat().st_size > 200_000:
        return None
    try:
        a = json.loads(path.read_text())
    except ValueError:
        return None
    return a if isinstance(a, dict) else None


def temporary():
    """The engine stopped for a reason that passes by itself: a full quota, a busy service."""
    path = pathlib.Path("answer/failed.txt")
    return bool(path.exists() and TEMPORARY.search(path.read_text()[:400]))


def why_line(sha):
    """Every comment says what it is based on: rules or a model, which commit, which run."""
    usage = pathlib.Path("answer/usage.json")
    who = "rules only, no model"
    if usage.exists():
        who = f"rules, and a review by {os.environ.get('MODEL') or 'a model'}"
    run = f"{os.environ.get('GITHUB_SERVER_URL', '')}/{gh.REPO}/actions/runs/{os.environ.get('GITHUB_RUN_ID', '')}"
    return f"<sub>commit {sha[:7]} · decided by {who} · [run]({run})</sub>"


def render(a):
    out = [clean(a.get("summary"), 800)]
    for f in (a.get("findings") or [])[:5]:
        out.append(f"- `{clean(f.get('file'), 200)}:{int(f.get('line') or 0)}` {clean(f.get('problem'), 500)}\n  - Proof: {clean(f.get('proof'), 500)}")
    q = a.get("question") or {}
    if q.get("text"):
        out.append(f"**Question:** {clean(q['text'], 600)}")
        out += [f"- {clean(o, 200)}" for o in (q.get("options") or [])[:4]]
        out.append(f"**Recommended:** {clean(q.get('recommendation'), 400)}")
    return "\n".join(out)


def ask_owner(number, name, text):
    """The owner's single list: open items with this label."""
    gh.sticky(number, name, text)
    gh.label(number, add=[NEEDS_OWNER])
    gh.api(f"repos/{gh.REPO}/issues/{number}/assignees", "POST", {"assignees": [OWNER]})


def do_gate(a):
    facts = gh.pr_facts(SUBJECT)
    pr, sha = facts["pr"], facts["pr"]["head_sha"]
    if pr["state"] != "open" or (SHA and sha != SHA):
        print(f"nothing to do: state={pr['state']}, head is {sha[:7]}, this run is about {SHA[:7]}")
        return
    rules = json.loads(pathlib.Path("base/.github/gate.json").read_text())
    facts["ci"] = gh.ci_result(sha, os.environ["CI"])
    # The review of this exact commit: the answer that just arrived, or the one recorded before (owner said yes later).
    if a:
        mark = f"{a.get('decision')} {gh.digest(facts['files'])}"
        gh.set_status(sha, {"approve": "success", "reject": "failure"}.get(a.get("decision"), "pending"), mark, "review")
        facts["verdict"] = dict(a, sha=sha)
    else:
        before = gh.last_status(sha, "review")
        facts["verdict"] = {"sha": sha, "decision": before.split()[0]} if before else None
    facts["temporary"] = not a and temporary()
    facts["revert"] = pr["author"] == rules["bot"] and pr["head_ref"].startswith("revert-")
    d = gate.decide(facts, rules)
    print(json.dumps(d, indent=1))
    why = "; ".join(d["reasons"])
    gh.set_status(sha, d["state"], why)
    head = {"merge": "Merging.", "owner": f"Waiting for the owner: {why}.\nApprove the review, or comment `/ok {sha[:7]}`.",
            "fix": f"Not merging: {why}.", "off": f"On hold: {why}."}[d["next"]]
    text = f"{head}\n\n{render(a) if a else ''}\n\n{why_line(sha)}"
    if d["next"] == "owner":
        ask_owner(pr["number"], NAME, text)
        return
    if d["next"] == "merge" and gh.api(f"repos/{gh.REPO}/compare/{pr['base_ref']}...{sha}")["behind_by"]:
        # Judged against an older base: bring it up to date and judge the result, so the base never breaks by addition.
        gh.set_status(sha, "pending", "bringing the branch up to date")
        gh.api(f"repos/{gh.REPO}/pulls/{pr['number']}/update-branch", "PUT", {"expected_head_sha": sha})
        wake(pr["head_ref"])
        return
    if d["next"] == "fix" and pr["author"] == rules["bot"] and rules.get("fix"):
        # An agent wrote it, so an agent corrects it: a few rounds, then the owner.
        done, limit = 1 + gh.force_pushes(pr["number"]), rules["max_rounds"]
        if done >= limit:
            ask_owner(pr["number"], NAME, f"Stopped after {done} rounds: {why}.\n\n{text}")
            return
        gh.sticky(pr["number"], NAME, f"Round {done} of {limit}.\n\n{text}")
        start(rules["fix"], pr["base_ref"], {"pr": str(pr["number"]), "issue": (gh.closes(pr["body"]) or [""])[0]})
        return
    gh.sticky(pr["number"], NAME, text)
    gh.label(pr["number"], remove=[NEEDS_OWNER])
    if d["next"] == "merge":
        # The exact commit that was judged, or nothing.
        done = gh.api(f"repos/{gh.REPO}/pulls/{pr['number']}/merge", "PUT", {"sha": sha, "merge_method": "squash"})
        print("merged as", done["sha"])
        for n in gh.closes(pr["body"]):  # GitHub does not close them when a workflow token merges
            gh.api(f"repos/{gh.REPO}/issues/{n}", "PATCH", {"state": "closed", "state_reason": "completed"})
        gh.api(f"repos/{gh.REPO}/git/refs/heads/{pr['head_ref']}", "DELETE", ok404=True)
        if os.environ.get("KICK_AFTER_MERGE"):
            start(os.environ["KICK_AFTER_MERGE"], pr["base_ref"])


def start(workflow, ref, inputs=None):
    gh.api(f"repos/{gh.REPO}/actions/workflows/{workflow}/dispatches", "POST", {"ref": ref, "inputs": inputs or {}})
    print(f"started {workflow} on {ref} {inputs or ''}")


def wake(branch):
    """GITHUB_TOKEN writes start nothing by themselves. Say which branch, and the next step wakes it up."""
    if os.environ.get("HAS_APP") == "true":
        return
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a") as out:
            out.write(f"wake={branch}\n")
    if os.environ.get("KICK"):
        start(os.environ["KICK"], branch)


def do_pr(a):
    """Turn the patch into a branch and a pull request. The patch is data: it is applied, never executed."""
    patch = pathlib.Path("answer/change.patch")
    if a.get("decision") == "ask" or not patch.exists() or not patch.stat().st_size:
        ask_owner(SUBJECT, NAME, render(a) or "The agent stopped without a change.")
        return
    git = lambda *c: subprocess.run(["git", "-C", "base", *c], check=True, capture_output=True, text=True).stdout
    paths = [l.split("\t")[2] for l in git("apply", "--numstat", "../answer/change.patch").splitlines()]
    raw = patch.read_text(errors="replace")
    bad = [p for p in paths if p.startswith(".github/workflows/") or p.startswith("/") or ".." in p.split("/")]
    if bad or re.search(r"^(new file mode|new mode) 120000", raw, re.M) or "GIT binary patch" in raw or len(raw) > 400_000:
        ask_owner(SUBJECT, NAME, f"The change was not published: it touches {bad or 'a link, a binary or too much'}.")
        return
    branch = f"agent/{NAME}-{SUBJECT}"
    git("config", "user.name", "github-actions[bot]")
    git("config", "user.email", "41898282+github-actions[bot]@users.noreply.github.com")
    git("checkout", "-B", branch)
    git("apply", "--index", "../answer/change.patch")
    title = clean(a.get("title"), 100).splitlines()[0] or f"Change for #{SUBJECT}"
    git("commit", "-m", f"{title}\n\nCloses #{SUBJECT}")
    git("push", "--force", "origin", branch)
    base = os.environ["DEFAULT_BRANCH"]
    open_ = gh.api(f"repos/{gh.REPO}/pulls?head={OWNER}:{branch}&state=open")
    body = f"Closes #{SUBJECT}\n\n{render(a)}"
    if open_:
        number = open_[0]["number"]
        gh.api(f"repos/{gh.REPO}/pulls/{number}", "PATCH", {"title": title, "body": body})
    else:
        number = gh.api(f"repos/{gh.REPO}/pulls", "POST", {"title": title, "head": branch, "base": base, "body": body})["number"]
    print("pull request", number)
    gh.label(SUBJECT, add=["agent-wip"], remove=["agent-ready"])
    wake(branch)


def do_issue(a):
    """One open issue per agent, updated in place: a report that never piles up."""
    if a.get("decision") == "nothing":
        print("nothing to report")
        return
    mark, title = f"<!-- agent:{NAME} -->", clean(a.get("title"), 120) or f"Report from {NAME}"
    body = f"{mark}\n{render(a)}\n\n{clean(a.get('body'), 6000)}"
    for i in gh.api(f"repos/{gh.REPO}/issues?state=open&labels=agent-report&per_page=100"):
        if (i["body"] or "").startswith(mark):
            gh.api(f"repos/{gh.REPO}/issues/{i['number']}", "PATCH", {"title": title, "body": body})
            print("updated issue", i["number"])
            return
    n = gh.api(f"repos/{gh.REPO}/issues", "POST", {"title": title, "body": body, "labels": ["agent-report"]})["number"]
    print("opened issue", n)


def main():
    a = load_answer()
    if "gate" in WRITES:
        return do_gate(a)
    if a is None and temporary():
        return print("::warning::the engine stopped for a temporary reason; the watch starts it again")
    if a is None:
        if SUBJECT:
            ask_owner(SUBJECT, NAME, "The agent failed and left no answer. See the run.")
        sys.exit("::error::no answer from the model")
    if "pr" in WRITES:
        return do_pr(a)
    if "ask" in WRITES and a.get("decision") == "ask" and SUBJECT:
        return ask_owner(SUBJECT, NAME, render(a))
    if "issue" in WRITES:
        return do_issue(a)
    if "comment" in WRITES and SUBJECT:
        return gh.sticky(SUBJECT, NAME, render(a))
    print("no write allowed for this answer:", a.get("decision"))


if __name__ == "__main__":
    main()

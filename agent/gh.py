"""Thin access to the GitHub API through the gh CLI, and the facts both jobs work from."""
import hashlib
import json
import os
import pathlib
import re
import subprocess

REPO = os.environ.get("GITHUB_REPOSITORY", "")


def api(path, method="GET", body=None, paginate=False, ok404=False):
    cmd = ["gh", "api", "-X", method, path]
    if paginate:
        cmd += ["--paginate", "--slurp"]
    if body is not None:
        cmd += ["--input", "-"]
    r = subprocess.run(cmd, input=json.dumps(body) if body is not None else None, capture_output=True, text=True)
    if r.returncode:
        if ok404 and "HTTP 404" in r.stderr:
            return None
        raise RuntimeError(f"{method} {path}: {r.stderr.strip()[:300]}")
    if not r.stdout.strip():
        return None
    out = json.loads(r.stdout)
    return [x for page in out for x in page] if paginate else out


def pr_facts(number, base_dir="base"):
    """Everything the gate needs, read from the API now. Never from the model, never from the PR's own files."""
    p = api(f"repos/{REPO}/pulls/{number}")
    sha = p["head"]["sha"]
    files = api(f"repos/{REPO}/pulls/{number}/files?per_page=100", paginate=True)
    codeowners = pathlib.Path(base_dir, ".github/CODEOWNERS")
    from gate import owner_patterns
    owner = REPO.split("/")[0]
    approved = None
    for rv in api(f"repos/{REPO}/pulls/{number}/reviews?per_page=100", paginate=True):
        if rv["user"]["login"] == owner and rv["state"] in ("APPROVED", "CHANGES_REQUESTED", "DISMISSED"):
            approved = rv["commit_id"] if rv["state"] == "APPROVED" else None
    # The owner cannot approve their own pull request, so a comment with the exact commit also counts.
    for c in api(f"repos/{REPO}/issues/{number}/comments?per_page=100", paginate=True):
        if c["user"]["login"] == owner and c["body"].strip().lower() == f"/ok {sha[:7]}":
            approved = sha
    return {
        "agents_on": os.environ.get("AGENTS_ON", "true").lower() != "false",
        "pr": {
            "number": p["number"], "node_id": p["node_id"], "title": p["title"], "body": p["body"] or "",
            "author": p["user"]["login"], "draft": p["draft"], "head_sha": sha, "head_ref": p["head"]["ref"],
            "base_ref": p["base"]["ref"], "state": p["state"],
            "same_repo": bool(p["head"]["repo"]) and p["head"]["repo"]["full_name"] == REPO,
            "labels": [l["name"] for l in p["labels"]],
        },
        "files": [{"path": f["filename"], "previous": f.get("previous_filename"), "status": f["status"],
                   "changes": f["changes"], "patch": f.get("patch"), "blob": f.get("sha")} for f in files],
        "files_truncated": len(files) != p["changed_files"],
        "owner_paths": owner_patterns(codeowners.read_text() if codeowners.exists() else ""),
        "owner_approved_sha": approved,
    }


def digest(files):
    """Identity of a change, without line numbers: it stays the same when only the base moves."""
    body = "\n".join(f"{f['path']} {f['status']} " + (re.sub(r"(?m)^@@.*?@@.*$", "@@", f["patch"]) if f.get("patch") else str(f.get("blob"))) for f in files)
    return hashlib.sha256(body.encode()).hexdigest()[:12]


def reviewed_before(number, mark):
    """The decision this same change already got in this pull request. Asking again until yes is not allowed."""
    for c in reversed(api(f"repos/{REPO}/pulls/{number}/commits?per_page=100", paginate=True)):
        before = (last_status(c["sha"], "review") or "").split()
        if len(before) == 2 and before[1] == mark:
            return before[0], c["sha"]
    return None


def ci_result(sha, workflow):
    """Latest run of the CI workflow for this commit, whoever started it."""
    runs = api(f"repos/{REPO}/actions/workflows/{workflow}/runs?head_sha={sha}&per_page=20")["workflow_runs"]
    runs = [r for r in runs if r["status"] == "completed"]
    if not runs:
        return None
    last = max(runs, key=lambda r: r["run_number"])
    return {"sha": last["head_sha"], "conclusion": last["conclusion"], "url": last["html_url"]}


def set_status(sha, state, text, context="gate"):
    url = f"{os.environ.get('GITHUB_SERVER_URL', 'https://github.com')}/{REPO}/actions/runs/{os.environ.get('GITHUB_RUN_ID', '')}"
    api(f"repos/{REPO}/statuses/{sha}", "POST",
        {"state": state, "context": context, "description": text[:140], "target_url": url})


def last_status(sha, context):
    """What our own workflow recorded for this commit; None if it never did."""
    for s in api(f"repos/{REPO}/commits/{sha}/statuses?per_page=100"):
        if s["context"] == context and s["creator"]["type"] == "Bot":
            return s["description"]
    return None


def sticky(number, name, text):
    """One comment per agent, kept up to date, instead of a new one per run."""
    mark = f"<!-- agent:{name} -->"
    body = f"{mark}\n{text}"
    for c in api(f"repos/{REPO}/issues/{number}/comments?per_page=100", paginate=True):
        if c["body"].startswith(mark) and c["user"]["type"] == "Bot":
            if c["body"] != body:
                api(f"repos/{REPO}/issues/comments/{c['id']}", "PATCH", {"body": body})
            return
    api(f"repos/{REPO}/issues/{number}/comments", "POST", {"body": body})


def force_pushes(number):
    """How many times the branch of this pull request was rewritten: for an agent's PR, its rounds of correction."""
    events = api(f"repos/{REPO}/issues/{number}/timeline?per_page=100", paginate=True)
    return sum(e.get("event") == "head_ref_force_pushed" for e in events)


def closes(body):
    return re.findall(r"(?i)\b(?:closes|fixes|resolves) #(\d+)", body or "")


def label(number, add=(), remove=()):
    if add:
        api(f"repos/{REPO}/issues/{number}/labels", "POST", {"labels": list(add)})
    for name in remove:
        api(f"repos/{REPO}/issues/{number}/labels/{name}", "DELETE", ok404=True)

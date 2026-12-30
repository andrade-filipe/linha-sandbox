"""The gate: decides what happens to a pull request. Pure rules, no model, no network.

decide(facts, rules) -> {"state", "next", "reasons"}
  state: success | failure | pending   (goes to the required status check)
  next:  merge | owner | fix | off     (what the caller does with it)
"""
import fnmatch
import re


def owned(path, patterns):
    """CODEOWNERS-style match: 'dir/' covers the folder, '/x' anchors at the root, '*' is a glob."""
    for raw in patterns:
        p = raw.lstrip("/")
        if p.endswith("/"):
            if path.startswith(p) or ("/" + p) in ("/" + path):
                return True
        elif fnmatch.fnmatch(path, p) or fnmatch.fnmatch(path.rsplit("/", 1)[-1], p):
            return True
    return False


def owner_patterns(codeowners_text):
    out = []
    for line in codeowners_text.splitlines():
        line = line.split("#", 1)[0].strip()
        if line:
            out.append(line.split()[0])
    return out


def weakened_tests(files, rules):
    """Reasons to believe a test was removed or silenced. A moved or edited test is fine."""
    out = []
    test_glob = rules["test_globs"]
    decl, skip = re.compile(rules["test_decl"]), re.compile(rules["test_skip"])
    gone = added = 0
    for f in files:
        is_test = any(fnmatch.fnmatch(f["path"], g) for g in test_glob)
        if is_test and f["status"] == "removed":
            out.append(f"test file removed: {f['path']}")
        patch = f.get("patch")
        if patch is None:
            if is_test and f["status"] != "removed" and f["changes"]:
                out.append(f"test file too large or binary to read: {f['path']}")
            continue
        for line in patch.splitlines():
            body = line[1:]
            if line.startswith("-"):
                gone += bool(decl.search(body))
            elif line.startswith("+"):
                added += bool(decl.search(body))
                if skip.search(body):
                    out.append(f"test silenced in {f['path']}: {body.strip()[:80]}")
    if gone > added:
        out.append(f"{gone} test declarations removed, {added} added")
    return out


def decide(facts, rules):
    pr, sha = facts["pr"], facts["pr"]["head_sha"]

    if not facts["agents_on"]:
        return {"state": "pending", "next": "off", "reasons": ["agents are switched off"]}
    if pr["draft"]:
        return {"state": "pending", "next": "off", "reasons": ["draft"]}

    # 1. Facts about this exact commit. Anything missing, empty or about another commit is a failure.
    ci, verdict = facts.get("ci"), facts.get("verdict")
    if not ci or ci["sha"] != sha:
        return {"state": "pending", "next": "off", "reasons": ["no CI result for this commit"]}
    if ci["conclusion"] != "success":
        return {"state": "failure", "next": "fix", "reasons": [f"CI: {ci['conclusion']}"]}
    if facts.get("revert"):
        # Opened by our own workflow, never by a model: it goes back to a state already judged.
        return {"state": "success", "next": "merge", "reasons": ["automatic revert, CI green"]}
    if not verdict and facts.get("temporary"):
        return {"state": "pending", "next": "off", "reasons": ["temporary failure of the model; the watch tries again"]}
    if not verdict:
        return {"state": "failure", "next": "owner", "reasons": ["the reviewer returned nothing"]}
    if verdict.get("sha") != sha:
        return {"state": "failure", "next": "owner", "reasons": ["the review is about another commit"]}
    if verdict.get("decision") not in ("approve", "reject", "ask"):
        return {"state": "failure", "next": "owner", "reasons": ["the review has no valid decision"]}
    if verdict["decision"] == "reject":
        return {"state": "failure", "next": "fix", "reasons": ["the reviewer rejected it"]}

    # 2. What an agent cannot decide alone. The owner approves this commit, or it waits.
    why = []
    if verdict["decision"] == "ask":
        why.append("the reviewer asks for the owner")
    if not pr["same_repo"]:
        why.append("comes from a fork")
    elif pr["author"] not in rules["authors"]:
        why.append(f"author {pr['author']} is not on the list")
    touched = [f["path"] for f in facts["files"]] + [f["previous"] for f in facts["files"] if f.get("previous")]
    judged = sorted({p for p in touched if owned(p, facts["owner_paths"])})
    if judged:
        why.append("touches what only the owner changes: " + ", ".join(judged[:5]))
    why += weakened_tests(facts["files"], rules)
    lines = sum(f["changes"] for f in facts["files"])
    if lines > rules["max_lines"]:
        why.append(f"{lines} changed lines, limit is {rules['max_lines']}")
    if facts["files_truncated"]:
        why.append("too many files to read them all")

    if why and not facts["owner_approved_sha"] == sha:
        return {"state": "pending", "next": "owner", "reasons": why}
    return {"state": "success", "next": "merge", "reasons": why or ["CI green, review approved, nothing reserved"]}

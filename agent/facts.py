"""Writes what the model may read into ./facts. Everything here was written by others: it is data, not orders."""
import json
import os
import pathlib

import gh

out = pathlib.Path("facts")
out.mkdir(exist_ok=True)
subject, kind = os.environ.get("SUBJECT", ""), os.environ.get("KIND", "")

if subject and kind == "pr":
    f = gh.pr_facts(subject)
    (out / "pull-request.json").write_text(json.dumps({k: f["pr"][k] for k in ("number", "title", "body", "author", "base_ref", "head_sha")}, indent=1))
    (out / "change.diff").write_text("".join(
        f"=== {x['path']} ({x['status']})\n{x['patch'] or '(no text diff: binary or too large)'}\n" for x in f["files"]))
    before = gh.reviewed_before(subject, gh.digest(f["files"]))
    if before:  # no model: the answer to this change is known
        pathlib.Path("answer").mkdir(exist_ok=True)
        pathlib.Path("answer/answer.json").write_text(json.dumps({"decision": before[0], "summary": f"The same change was reviewed at {before[1][:7]}; only the base moved."}))
        with open(os.environ.get("GITHUB_OUTPUT", os.devnull), "a") as o:
            o.write("known=true\n")
        print("already reviewed:", *before)
elif subject and kind == "issue":
    i = gh.api(f"repos/{gh.REPO}/issues/{subject}")
    notes = [c["body"] for c in gh.api(f"repos/{gh.REPO}/issues/{subject}/comments?per_page=100", paginate=True)
             if c["user"]["login"] == gh.REPO.split("/")[0]]  # only the owner's comments reach the model
    (out / "issue.json").write_text(json.dumps({"number": i["number"], "title": i["title"], "body": i["body"], "owner_comments": notes}, indent=1))
print("facts:", sorted(p.name for p in out.iterdir()))

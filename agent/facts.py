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
elif subject and kind == "issue":
    i = gh.api(f"repos/{gh.REPO}/issues/{subject}")
    notes = [c["body"] for c in gh.api(f"repos/{gh.REPO}/issues/{subject}/comments?per_page=100", paginate=True)
             if c["user"]["login"] == gh.REPO.split("/")[0]]  # only the owner's comments reach the model
    (out / "issue.json").write_text(json.dumps({"number": i["number"], "title": i["title"], "body": i["body"], "owner_comments": notes}, indent=1))
print("facts:", sorted(p.name for p in out.iterdir()))

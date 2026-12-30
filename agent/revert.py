"""The default branch broke after a merge: open the revert of that pull request and reopen its issue. No model."""
import os
import sys

import gh

sha, run = os.environ["SHA"], os.environ["RUN_URL"]
merged = [p for p in gh.api(f"repos/{gh.REPO}/commits/{sha}/pulls") if p["merge_commit_sha"] == sha]
if not merged:
    sys.exit(f"::error::{sha[:7]} did not come from a pull request; the owner has to look")
pr = merged[0]
if pr["head"]["ref"].startswith("revert-"):
    # A revert that does not fix it means the cause is elsewhere. Stop here instead of looping.
    gh.label(pr["number"], add=["needs-owner"])
    sys.exit("::error::the revert did not fix the default branch; the owner has to look")

query = "mutation($id: ID!, $body: String!) { revertPullRequest(input: {pullRequestId: $id, body: $body}) { revertPullRequest { number headRefName } } }"
out = gh.api("graphql", "POST", {"query": query, "variables": {
    "id": pr["node_id"], "body": f"Automatic revert of #{pr['number']}: the default branch failed after the merge.\n\nRun: {run}"}})
if out.get("errors"):
    sys.exit(f"::error::{out['errors'][0]['message']}")
new = out["data"]["revertPullRequest"]["revertPullRequest"]
print("revert opened:", new["number"], new["headRefName"])
gh.label(new["number"], add=["revert"])
gh.sticky(pr["number"], "after-merge", f"The default branch failed after this merge. Revert: #{new['number']}. Run: {run}")
for n in gh.closes(pr["body"]):
    gh.api(f"repos/{gh.REPO}/issues/{n}", "PATCH", {"state": "open"})
    gh.sticky(n, "after-merge", f"Reopened: #{pr['number']} was merged and reverted by #{new['number']}. Run: {run}")
if os.environ.get("GITHUB_OUTPUT"):
    with open(os.environ["GITHUB_OUTPUT"], "a") as f:
        f.write(f"wake={new['headRefName']}\n")
if os.environ.get("KICK"):
    gh.api(f"repos/{gh.REPO}/actions/workflows/{os.environ['KICK']}/dispatches", "POST", {"ref": new["headRefName"]})

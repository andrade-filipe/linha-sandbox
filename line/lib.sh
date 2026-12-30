# shellcheck shell=bash
# Shared by the scripts here. Needs GH_TOKEN, GH_REPO and OWNER.
api() { gh api "repos/{owner}/{repo}/$1" "${@:2}"; }

today() { date -u -d '3 hours ago' +%FT00:00:00-03:00; } # midnight in Brasília

call_owner() { # <issue or pull request number>
  api "issues/$1/labels" -f 'labels[]=needs-owner' --silent
  api "issues/$1/assignees" -f "assignees[]=$OWNER" --silent
}

approved() { # the owner's last word on exactly this commit
  api "pulls/$PR/reviews" --paginate --jq ".[] | select(.user.login == \"$OWNER\" and .commit_id == \"$HEAD\" and .state != \"COMMENTED\") | .state" |
    tail -1 | grep -qx APPROVED
}

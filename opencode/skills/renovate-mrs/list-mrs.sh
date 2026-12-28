#!/usr/bin/env bash
# Lists open Renovate MRs for a team: every repo whose CODEOWNERS names the team,
# plus every MR where I'm a reviewer. Archived repos are left out
# and named on stderr. Takes up to 3 minutes.
#
#   bash list-mrs.sh <group> <team-path> [repo-to-skip ...]
#
# Prints TSV: mine|team, project id, iid, reference, draft|-, languages, title
set -euo pipefail

if (($# < 2)); then
  echo "usage: $0 <group> <team-path> [repo-to-skip ...]" >&2
  exit 64
fi
group=$1
team=$2
shift 2
skip=" $* "

me=$(glab api user | jq -er .username)
query=$(jq -rn --arg q "\"$team\" filename:CODEOWNERS" '$q | @uri')

# GitLab's search is fuzzy, so match the exact team path again.
owned=$(glab api "groups/$group/search?scope=blobs&search=$query&per_page=100" --paginate |
  jq -r --arg t "$team" '.[] | select(.data | split("[\\s,]+"; "") | any(. == "@" + $t or endswith("/" + $t))) | .project_id')
reviewing=$(glab api "merge_requests?reviewer_username=$me&state=opened&scope=all&per_page=100" --paginate |
  jq -r '.[] | select(.source_branch | startswith("renovate")) | .project_id')

[[ -n $owned ]] || { echo "no CODEOWNERS in $group names $team: check the path" >&2; exit 1; }

out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

list_repo() {
  local id=$1 project path langs is_owned=false
  project=$(glab api "projects/$id") || return 1
  path=$(jq -er .path_with_namespace <<<"$project") || return 1
  [[ $skip != *" ${path##*/} "* ]] || { echo "skipped on request: $path" >&2; return 0; }
  [[ $(jq -r .archived <<<"$project") == false ]] || { echo "skipped, archived: $path" >&2; return 0; }
  [[ $'\n'$owned$'\n' != *$'\n'$id$'\n'* ]] || is_owned=true
  langs=$(glab api "projects/$id/languages" | jq -r 'keys | join(",")') || return 1
  # In a repo the team doesn't own, only the MRs I review are ours.
  glab api "projects/$id/merge_requests?state=opened&per_page=100" --paginate |
    jq -r --arg me "$me" --arg langs "${langs:--}" --argjson owned "$is_owned" '.[]
      | select(.source_branch | startswith("renovate"))
      | any(.reviewers[]?; .username == $me) as $mine
      | select($mine or $owned)
      | [(if $mine then "mine" else "team" end),
         .project_id, .iid, .references.full, (if .draft then "draft" else "-" end), $langs, .title]
      | @tsv' >"$out/$id"
}
export -f list_repo
export me skip owned out

# A failed repo makes xargs, and so this script, exit non-zero.
printf '%s\n%s\n' "$owned" "$reviewing" | sed '/^$/d' | sort -u |
  xargs -P 6 -I{} bash -c 'set -o pipefail; list_repo "$1" || { echo "failed: project $1" >&2; exit 1; }' _ {}
find "$out" -type f -exec cat {} + | sort

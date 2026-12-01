#!/usr/bin/env bash
set -e
set -o pipefail
set -u
shopt -s inherit_errexit

script_dir="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"

# shellcheck source=branch.shlib
. "${script_dir}/branch.shlib"

if ! git diff --cached --exit-code; then
  echo ERROR: Uncommitted changes. Exiting. >&2
  exit 1
fi

if [[ $# -eq 0 ]]; then
  # graft all child branches onto current branch

  cwb="$(git branch --show-current)"
  mapfile -t child_branches < <(get_children_branches "${cwb}")
  readonly child_branches

  if [[ ${#child_branches[@]} -eq 0 ]]; then
    if [[ ${GIT_GRAFT_DEPTH:-0} -eq 0 ]]; then
      echo "ERROR: No child branches found for '${cwb}'. Use \`git bud\` to create sub-branches." >&2
      exit 1
    else
      echo "WARNING: No child branches found for '${cwb}'. If this is unexpected, use \`git bud\` to create sub-branches." >&2
    fi
  fi
  for child_branch in "${child_branches[@]}"; do
    (
      cwb="$(git branch --show-current)"
      # shellcheck disable=SC2064
      trap "git switch -- '${cwb}'" EXIT

      git graft "${child_branch}"
    )
  done
else
  if [[ "$1" == *..* ]]; then
    # graft explicit range
    range="$1"
    readonly lb="${range%..*}"
    readonly ub="${range#*..}"

    git cherry-pick --allow-empty --empty='keep' "${lb}..${ub}"
  else
    # graft specific branch
    branch="$1"
    union="$(git config "branch.${branch}.union" || true)"
    if [[ -z "${union}" ]]; then
      echo "ERROR: No union found for '${branch}'. Use \`git bud\` to create branches." >&2
      exit 1
    fi

    target_branch="$(get_current_branch)"
    readonly target_branch
    # A branch checked out in another worktree can't be switched to here, so
    # rebase it in place there and continue the cascade from that worktree.
    branch_worktree="$(get_other_branch_worktree "${branch}")"
    readonly branch_worktree
    if [[ -n "${branch_worktree}" ]]; then
      git_in_worktree "${branch_worktree}" rebase --onto "${target_branch}" "${union}"
      git config "branch.${branch}.union" "$(git merge-base "${branch}" "${target_branch}")"

      GIT_GRAFT_DEPTH=$(( ${GIT_GRAFT_DEPTH:-0} + 1 )) git_in_worktree "${branch_worktree}" graft
    else
      git switch "${branch}"
      git rebase --onto "${target_branch}" "${union}"
      git config "branch.${branch}.union" "$(git merge-base HEAD "${target_branch}")"

      GIT_GRAFT_DEPTH=$(( ${GIT_GRAFT_DEPTH:-0} + 1 )) git graft
    fi
  fi
fi

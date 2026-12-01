#!/usr/bin/env bash
set -e
set -o pipefail
set -u
shopt -s inherit_errexit

# git-rm-branch.sh
#
# Synopsis
#   git-rm-branch.sh [--force] «BRANCH_NAME»…
#
# Behavior
# - Deletes each branch with `git branch -D`.
# - A branch checked out in another worktree can't be deleted. Without
#   --force, nothing is deleted and each such worktree's path is reported.
#   With --force, that worktree is removed (`git worktree remove`, which
#   itself refuses a worktree with uncommitted changes) before deleting.

# shellcheck source=branch.shlib
. "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/branch.shlib"

force=false
branches=()
for arg in "$@"; do
  case "${arg}" in
    --force) force=true ;;
    *) branches+=("${arg}") ;;
  esac
done
readonly force

worktrees=()
for branch in "${branches[@]}"; do
  [[ "${branch}" == -* ]] && continue
  branch_worktree="$(get_other_branch_worktree "${branch}")"
  if [[ -n "${branch_worktree}" ]]; then
    worktrees+=("${branch_worktree}")
    if [[ "${force}" == false ]]; then
      echo "ERROR: Branch '${branch}' is checked out in worktree: ${branch_worktree}" >&2
      echo "Use --force to remove that worktree first." >&2
    fi
  fi
done

if [[ ${#worktrees[@]} -gt 0 ]]; then
  if [[ "${force}" == false ]]; then
    exit 1
  fi
  for branch_worktree in "${worktrees[@]}"; do
    git worktree remove "${branch_worktree}"
  done
fi

git branch -D -- "${branches[@]}"

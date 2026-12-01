#!/usr/bin/env bash
set -e
set -o pipefail
set -u
shopt -s inherit_errexit

# shellcheck source=branch.shlib
. "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/branch.shlib"

readonly USAGE_STRING="$0 [«BRANCH_NAME»]"

if [[ $# -gt 0 ]]; then
  BRANCH_NAME="$1"
  shift

  if [[ "${BRANCH_NAME}" == '-' ]]; then
    BRANCH_NAME='@{-1}'
  fi
else
  BRANCH_NAME="$(get_trunk)"
fi

if [[ "${BRANCH_NAME}" == '@{-1}' ]]; then
  resolved_branch="$(git rev-parse --abbrev-ref '@{-1}' 2>/dev/null || true)"
else
  resolved_branch="${BRANCH_NAME}"
fi
readonly resolved_branch

# git can't switch to a branch that another worktree has checked out; point at
# that worktree instead of surfacing git's error.
if [[ -n "${resolved_branch}" ]]; then
  branch_worktree="$(get_other_branch_worktree "${resolved_branch}")"
  if [[ -n "${branch_worktree}" ]]; then
    echo "ERROR: Branch '${resolved_branch}' is checked out in worktree: ${branch_worktree}" >&2
    exit 1
  fi
fi

git switch -- "${BRANCH_NAME}"

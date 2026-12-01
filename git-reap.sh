#!/usr/bin/env bash
set -e
set -o pipefail
set -u
shopt -s inherit_errexit

# shellcheck source=branch.shlib
. "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/branch.shlib"

branch="$(git rev-parse --abbrev-ref HEAD)"
trunk="$(get_trunk)"

# git-reap.sh
#
# Description
# - Updates trunk and rebases the current branch (and its children) onto it.
#
# Behavior
# - When trunk is checked out in another worktree (e.g. the hub of a
#   worktree-based task), trunk can't be switched to here. Instead trunk is
#   pulled in that worktree, and the graft runs from there; git graft rebases
#   this worktree's branch in place.
# - Fails (exit 1, before pulling anything) if that trunk worktree has
#   uncommitted changes to tracked files, staged or unstaged. Untracked files
#   are ignored.
# - Otherwise switches to trunk, pulls, and grafts the branch onto it.

trunk_worktree="$(get_other_branch_worktree "${trunk}")"
readonly trunk_worktree

if [[ -n "${trunk_worktree}" ]]; then
  if [[ -n "$(git_in_worktree "${trunk_worktree}" status --porcelain --untracked-files=no)" ]]; then
    echo "git reap: trunk worktree ${trunk_worktree} has uncommitted changes; commit or stash them first" >&2
    exit 1
  fi
  git_in_worktree "${trunk_worktree}" pwc
  git_in_worktree "${trunk_worktree}" graft "${branch}"
else
  git switch "${trunk}"
  git pwc
  git graft "${branch}"
fi

#!/usr/bin/env bash
set -e
set -o pipefail
set -u
shopt -s inherit_errexit

# git-clone-with-cache.sh
#
# Synopsis
#   git-clone-with-cache.sh [--worktree=«BRANCH» [--start=«START_POINT»] [--track]] «PROJECT»
#
# Description
# - Without options, clones the per-project cache (~/.cache/git/«domain»/«org»/«project»)
#   into ./«project». `origin` fetches from the cache, pushes over SSH, and an
#   `upstream` remote points at the real remote.
# - With --worktree, the cache is treated as a "hub": it is updated, and a linked
#   worktree of it is added at ./«project» instead of a full clone.
#
# Worktree options
# - --worktree=«BRANCH»   Check out «BRANCH» in the new worktree.
# - --start=«START_POINT» Create «BRANCH» from «START_POINT» (a ref in the hub). The
#                         special value TRUNK means origin's default branch. Without
#                         it, «BRANCH» must already exist in the hub. A «BRANCH»
#                         that already exists is reused and fast-forwarded to
#                         «START_POINT»; one that another worktree holds is an error.
# - --track               Make the new branch track «START_POINT» (default: no tracking).

# Git may export these to shell aliases; every repository here is addressed
# explicitly (cd / -C), so they must not redirect git elsewhere.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

# shellcheck source=branch.shlib
. "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/branch.shlib"

# shellcheck source=git-clone-with-cache.shlib
. "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/git-clone-with-cache.shlib"

# shellcheck source=share-claude-memory.shlib
. "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/share-claude-memory.shlib"

worktree_branch=''
start_point=''
track=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --worktree=*) worktree_branch="${1#--worktree=}" ;;
    --start=*) start_point="${1#--start=}" ;;
    --track) track=true ;;
    --) shift; break ;;
    *) break ;;
  esac
  shift
done
readonly worktree_branch
readonly start_point
readonly track

eval "$(get_repo_coordinates "$1")"
readonly git_domain
readonly git_org
readonly project

readonly cache_root="${HOME}/.cache/git/${git_domain}/${git_org}"

readonly remote_fetch_url="${cache_root}/${project}"
readonly remote_push_url="git@${git_domain}:${git_org}/${project}.git"

(
  mkdir -p "${cache_root}"
  cd "${cache_root}"
  git clone-or-pull "${remote_push_url}"
)

if [[ -n "${worktree_branch}" ]]; then
  # The cache is the hub: its origin is already the real remote.
  (
    cd "${remote_fetch_url}"
    git remote set-url --push origin "${remote_push_url}"
    if ! git remote get-url upstream >/dev/null 2>&1; then
      git remote add upstream "${remote_push_url}"
    fi
    git fetch upstream
  )

  add_hub_worktree "${remote_fetch_url}" "${PWD}/${project}" \
    "${worktree_branch}" "${start_point}" "${track}"

  (
    cd "./${project}"
    shared_memory_dir="$(get_shared_claude_memory_dir "${remote_fetch_url}")"
    write_auto_memory_setting "${PWD}" "${shared_memory_dir}"
    ignore_claude_local_settings "${PWD}"
  )
  exit 0
fi

git clone-or-pull "${remote_fetch_url}"

(
  cd "${project}"
  git remote set-url --push origin "${remote_push_url}"
  git remote add upstream "${remote_push_url}"
  git fetch upstream "$(get_trunk)"
  shared_memory_dir="$(get_shared_claude_memory_dir "${cache_root}/${project}")"
  write_auto_memory_setting "${PWD}" "${shared_memory_dir}"
  ignore_claude_local_settings "${PWD}"
)

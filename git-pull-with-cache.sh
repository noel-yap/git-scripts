#!/usr/bin/env bash
# shellcheck disable=SC2155
set -e
set -o pipefail
set -u
shopt -s inherit_errexit

# git-pull-with-cache.sh
#
# Description
# - Brings the current repository up to date with trunk.
#
# Behavior
# - A clone made from the cache by `git cwc` (its origin is a local path)
#   takes two hops: the cache is pulled first, then trunk is pulled from it.
# - Otherwise (a linked worktree of the cache hub, whose origin is the real
#   remote) a single `git pull origin <trunk>` suffices.
# - Prunes stale worktree records, which is a no-op for repositories that
#   have no linked worktrees.

# shellcheck source=branch.shlib
. "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/branch.shlib"

# shellcheck source=cache.shlib
. "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/cache.shlib"

if is_cache_clone; then
  readonly remote_pull_url="$(git remote get-url origin)"

  (
    cd "${remote_pull_url}"
    git pull
  )
fi

git pull origin "$(get_trunk)"

git worktree prune

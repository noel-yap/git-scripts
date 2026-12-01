#!/usr/bin/env bash
# shellcheck disable=SC2155
set -e
set -o pipefail
set -u
shopt -s inherit_errexit

# review pr

readonly GIT_DOMAIN

# shellcheck source=string.shlib
. "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/string.shlib"

readonly PR="$(echo "$1" | sed -E 's|.*/pull/([^/?#]+).*|\1|')"
readonly PR_URL="$(echo "$1" | sed -E 's|(.*/pull/[^/?#]+).*|\1|')"

readonly REPO="$(echo "${PR_URL}" | sed -e "s|^https://${GIT_DOMAIN}/\(.*\)/pull/.*$|\1|")"

readonly PROJECT="$(basename "${REPO}")"
readonly BRANCH="$(gh pr view "${PR}" --repo "${REPO}" --json headRefName --template "{{.headRefName}}")"
readonly BRANCH_DIR="$(unicodify_punctuation "${BRANCH}")"

(
  mkdir -p "${BRANCH_DIR}"
  cd "${BRANCH_DIR}"

  # A linked worktree of the project's cache hub, tracking the PR branch.
  git cwc --worktree="${BRANCH}" --start="upstream/${BRANCH}" --track "$1"
  cd "${PROJECT}"

  pwd
)

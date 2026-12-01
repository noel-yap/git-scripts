#!/usr/bin/env bash
set -e
set -o pipefail
set -u
shopt -s inherit_errexit

readonly USAGE_STRING="$0 [--force] «BRANCH_NAME»"

rb_opts=()
if [[ "$1" == --force ]]; then
  rb_opts+=(--force)
  shift
fi

BRANCH_NAME="$1"
shift

git rb "${rb_opts[@]}" "${BRANCH_NAME}"
git mcb "${BRANCH_NAME}"

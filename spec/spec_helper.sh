# shellcheck shell=sh

# Defining variables and functions here will affect all specfiles.
# Change shell options inside a function may cause different behavior,
# so it is better to set them here.
set -eu

export PROJECT_ROOT_DIR
PROJECT_ROOT_DIR="$(git rev-parse --show-toplevel)"

# Specs create repositories, branches and commits inside in_tempdir temp
# directories. If the temp root is missing, unwritable, or inside a git work
# tree, git commands in a temp dir would fall through to the enclosing
# repository (e.g. this project) and rewrite its branches. Refuse to run in
# that case, and stop git's repository discovery at the temp root.
_spec_tmp_root="$(cd "${TMPDIR:-/tmp}" 2>/dev/null && pwd -P)" || {
  printf 'spec_helper: TMPDIR %s is not accessible; refusing to run specs\n' \
    "'${TMPDIR:-/tmp}'" >&2
  exit 1
}
if [ ! -w "${_spec_tmp_root}" ]; then
  printf 'spec_helper: TMPDIR %s is not writable; refusing to run specs\n' \
    "'${_spec_tmp_root}'" >&2
  exit 1
fi
if git -C "${_spec_tmp_root}" rev-parse --git-dir >/dev/null 2>&1; then
  printf 'spec_helper: TMPDIR %s is inside a git repository; refusing to run specs\n' \
    "'${_spec_tmp_root}'" >&2
  exit 1
fi
export GIT_CEILING_DIRECTORIES="${_spec_tmp_root}"
unset _spec_tmp_root

# Never let specs reach real credential stores (macOS Keychain, 1Password,
# AWS Secrets Manager): a spec that leaves LINEAR_API_KEY/ATLASSIAN_API_TOKEN
# unset would otherwise make sh-keyring query them, and `op` can block on an
# interactive approval. The stubs behave like uninstalled commands. Specs that
# need a specific credential-tool behavior put their own stub earlier on PATH.
PATH="${PROJECT_ROOT_DIR}/test-support/no-credentials:${PATH}"
export PATH

# Don't send git trace2 events to an external collector (e.g. a user-level
# trace2.eventTarget daemon). Such a daemon reacts asynchronously by writing
# into the temp repos, racing in_tempdir's cleanup ("Directory not empty").
# The environment variable takes precedence over the config setting.
export GIT_TRACE2_EVENT=0

# This callback function will be invoked only once before loading specfiles.
spec_helper_precheck() {
  # Available functions: info, warn, error, abort, setenv, unsetenv
  # Available variables: VERSION, SHELL_TYPE, SHELL_VERSION
  : minimum_version "0.28.1"
}

# This callback function will be invoked after a specfile has been loaded.
spec_helper_loaded() {
  :
}

# This callback function will be invoked after core modules has been loaded.
spec_helper_configure() {
  # Available functions: import, before_each, after_each, before_all, after_all
  : import 'support/custom_matcher'
}

# Source library functions under test
# shellcheck source=../external/bash-mock/in-tempdir.shlib
. "${PROJECT_ROOT_DIR}/external/bash-mock/in-tempdir.shlib"

# shellcheck source=../external/bash-mock/mock-first-with-rest.shlib
. "${PROJECT_ROOT_DIR}/external/bash-mock/mock-first-with-rest.shlib"

# shellcheck source=repo.shlib
. "${PROJECT_ROOT_DIR}/spec/repo.shlib"

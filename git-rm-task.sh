#!/usr/bin/env bash
set -e
set -o pipefail
set -u
shopt -s inherit_errexit

# git-rm-task.sh
#
# Description
# - Removes task (or PR review) directories created by `git ct` / `git rpr`:
#   each project worktree in them is detached from its cache hub, then the
#   directory itself is deleted.
#
# Synopsis
#   git-rm-task.sh [--force] [--delete-merged] <TASK_DIR>...
#
# Options
# - --force          Remove worktrees that have uncommitted changes or are
#                    locked, and delete directories holding plain clones made
#                    by older versions of `git ct` (which are otherwise left
#                    alone, since deleting them can discard unpushed work).
# - --delete-merged  Also delete each project's branch (via git-rm-branch.sh)
#                    when it is already merged into the hub's origin trunk.
#
# Behavior
# - Each immediate subdirectory of a TASK_DIR that is a linked worktree is
#   removed with `git worktree remove` from its hub, and the hub's stale
#   worktree records are pruned. Without --force a dirty worktree makes git
#   refuse, and the directory is kept.
# - The TASK_DIR (including its tmp, .envrc and .workspace files) is deleted
#   only after every project in it has been handled.
# - Claude Code's per-path state (~/.claude/projects/<encoded-path>, honoring
#   CLAUDE_CONFIG_DIR) is deleted for each removed project and task directory.
#   The shared memory directory is left alone.

# shellcheck source=branch.shlib
. "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/branch.shlib"
# shellcheck source=share-claude-memory.shlib
. "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/share-claude-memory.shlib"

script_dir="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
readonly script_dir

# As a git alias this runs from the repository's top level; GIT_PREFIX is the
# directory it was invoked from, which relative TASK_DIR arguments refer to.
if [[ -n "${GIT_PREFIX:-}" ]]; then
  cd "${GIT_PREFIX}"
fi

force=false
delete_merged=false
task_dirs=()
for arg in "$@"; do
  case "${arg}" in
    --force) force=true ;;
    --delete-merged) delete_merged=true ;;
    *) task_dirs+=("${arg}") ;;
  esac
done
readonly force
readonly delete_merged

if [[ ${#task_dirs[@]} -eq 0 ]]; then
  echo "Usage: $0 [--force] [--delete-merged] <TASK_DIR>..." >&2
  exit 1
fi

# remove_project_worktree PROJECT_DIR — removes the linked worktree at
# PROJECT_DIR from its hub; with --delete-merged, also its merged branch.
remove_project_worktree() {
  local -r project_dir="$1"
  local hub branch trunk
  local -a remove_opts=()

  hub="$(git_in_worktree "${project_dir}" rev-parse --path-format=absolute --git-common-dir)"
  hub="${hub%/.git}"
  branch="$(git_in_worktree "${project_dir}" branch --show-current)"

  if [[ "${force}" == true ]]; then
    remove_opts+=(--force)
  fi
  git_in_worktree "${hub}" worktree remove ${remove_opts[@]+"${remove_opts[@]}"} "${project_dir}"
  git_in_worktree "${hub}" worktree prune

  if [[ "${delete_merged}" == true && -n "${branch}" ]]; then
    trunk="$(cd "${hub}" && get_trunk)"
    if git_in_worktree "${hub}" merge-base --is-ancestor "${branch}" "origin/${trunk}"; then
      (cd "${hub}" && env -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE "${script_dir}/git-rm-branch.sh" "${branch}")
    else
      echo "Keeping branch '${branch}': not merged into origin/${trunk}." >&2
    fi
  fi
}

for task_dir_arg in "${task_dirs[@]}"; do
  if [[ ! -d "${task_dir_arg}" ]]; then
    echo "ERROR: '${task_dir_arg}' is not a directory." >&2
    exit 1
  fi
  task_dir="$(cd "${task_dir_arg}" && pwd -P)"

  if [[ -e "${task_dir}/.git" ]]; then
    echo "ERROR: '${task_dir}' is itself a repository, not a task directory." >&2
    exit 1
  fi

  for project_dir in "${task_dir}"/*/; do
    project_dir="${project_dir%/}"
    [[ -e "${project_dir}/.git" ]] || continue
    # Resolve while the directory still exists; the state is removed after it
    # has been deleted successfully.
    project_real="$(cd "${project_dir}" && pwd -P)"

    if [[ -f "${project_dir}/.git" ]]; then
      remove_project_worktree "${project_dir}"
    elif [[ "${force}" == true ]]; then
      echo "Deleting plain clone ${project_dir}" >&2
    else
      echo "ERROR: '${project_dir}' is a plain clone, not a worktree; use --force to delete it." >&2
      exit 1
    fi
    remove_claude_project_state "${project_real}"
  done

  remove_claude_project_state "${task_dir}"
  rm -rf "${task_dir}"
done

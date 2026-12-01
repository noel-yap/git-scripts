#!/bin/sh

eval "$(shellspec - -c) exit 1"

Describe 'git-rm-task.sh'

  # Creates ./work/task-dir holding worktrees of the hub for my-repo, on branch
  # "task", as `git ct` would.
  create_task_dir() {
    init_cache_env
    mkdir -p ./work/task-dir
    (
      cd ./work/task-dir
      "${PROJECT_ROOT_DIR}/git-clone-with-cache.sh" \
        --worktree=task --start=TRUNK git@cache.invalid:org/my-repo.git
      touch .workspace
      mkdir tmp
    ) >/dev/null 2>&1
    hub="${HOME}/.cache/git/cache.invalid/org/my-repo"
  }

  It 'removes the project worktrees and the task directory'
    set_up_and_call() {
      create_task_dir

      "${PROJECT_ROOT_DIR}/git-rm-task.sh" ./work/task-dir >/dev/null 2>&1

      test -e ./work/task-dir || echo dir-removed
      git -C "${hub}" worktree list --porcelain | grep -c '^worktree '
      git -C "${hub}" branch --list task
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should equal 'dir-removed'
    The line 2 of stdout should equal '1'
    The line 3 of stdout should include 'task'
  End

  It 'keeps a task directory whose worktree has uncommitted changes'
    set_up_and_call() {
      create_task_dir
      echo dirty > ./work/task-dir/my-repo/file

      "${PROJECT_ROOT_DIR}/git-rm-task.sh" ./work/task-dir >/dev/null 2>&1 || echo failed
      test -d ./work/task-dir/my-repo && echo kept
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should equal 'failed'
    The line 2 of stdout should equal 'kept'
  End

  It 'removes a dirty worktree with --force'
    set_up_and_call() {
      create_task_dir
      echo dirty > ./work/task-dir/my-repo/file

      "${PROJECT_ROOT_DIR}/git-rm-task.sh" --force ./work/task-dir >/dev/null 2>&1

      test -e ./work/task-dir || echo dir-removed
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should equal 'dir-removed'
  End

  It 'deletes the branch with --delete-merged when it is merged into trunk'
    set_up_and_call() {
      create_task_dir

      "${PROJECT_ROOT_DIR}/git-rm-task.sh" --delete-merged ./work/task-dir >/dev/null 2>&1

      git -C "${hub}" branch --list task
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should be blank
  End

  It 'keeps an unmerged branch with --delete-merged'
    set_up_and_call() {
      create_task_dir
      {
        cd ./work/task-dir/my-repo
        echo change > task-file
        git add task-file
        git commit -m 'unmerged commit'
        cd ../../..
      } >/dev/null 2>&1

      "${PROJECT_ROOT_DIR}/git-rm-task.sh" --delete-merged ./work/task-dir 2>&1 >/dev/null
      git -C "${hub}" branch --list task
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should include "Keeping branch 'task'"
    The line 2 of stdout should include 'task'
  End

  It 'refuses to delete a plain clone without --force'
    set_up_and_call() {
      init_cache_env
      mkdir -p ./work/task-dir
      git clone remotes/org/my-repo.git ./work/task-dir/my-repo >/dev/null 2>&1

      "${PROJECT_ROOT_DIR}/git-rm-task.sh" ./work/task-dir 2>&1 >/dev/null
      test -d ./work/task-dir/my-repo && echo kept
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should include 'is a plain clone'
    The line 2 of stdout should equal 'kept'
  End

  It "removes Claude Code's per-path state for the worktrees and task directory"
    set_up_and_call() {
      create_task_dir
      export CLAUDE_CONFIG_DIR="${PWD}/claude-config"
      local task_real project_real task_enc project_enc
      task_real="$(CDPATH= cd ./work/task-dir && pwd -P)"
      project_real="$(CDPATH= cd ./work/task-dir/my-repo && pwd -P)"
      task_enc="${task_real//[^A-Za-z0-9]/-}"
      project_enc="${project_real//[^A-Za-z0-9]/-}"
      mkdir -p "${CLAUDE_CONFIG_DIR}/projects/${task_enc}" \
        "${CLAUDE_CONFIG_DIR}/projects/${project_enc}" \
        "${CLAUDE_CONFIG_DIR}/projects/unrelated"
      mkdir -p "${hub}.claude-memory"

      "${PROJECT_ROOT_DIR}/git-rm-task.sh" ./work/task-dir >/dev/null 2>&1

      test -e "${CLAUDE_CONFIG_DIR}/projects/${task_enc}" || echo task-state-removed
      test -e "${CLAUDE_CONFIG_DIR}/projects/${project_enc}" || echo project-state-removed
      test -d "${CLAUDE_CONFIG_DIR}/projects/unrelated" && echo unrelated-kept
      test -d "${hub}.claude-memory" && echo memory-kept
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should equal 'task-state-removed'
    The line 2 of stdout should equal 'project-state-removed'
    The line 3 of stdout should equal 'unrelated-kept'
    The line 4 of stdout should equal 'memory-kept'
  End

  It 'keeps Claude Code state for a worktree that could not be removed'
    set_up_and_call() {
      create_task_dir
      export CLAUDE_CONFIG_DIR="${PWD}/claude-config"
      local project_real project_enc
      project_real="$(CDPATH= cd ./work/task-dir/my-repo && pwd -P)"
      project_enc="${project_real//[^A-Za-z0-9]/-}"
      mkdir -p "${CLAUDE_CONFIG_DIR}/projects/${project_enc}"
      echo dirty > ./work/task-dir/my-repo/file

      "${PROJECT_ROOT_DIR}/git-rm-task.sh" ./work/task-dir >/dev/null 2>&1 || true
      test -d "${CLAUDE_CONFIG_DIR}/projects/${project_enc}" && echo state-kept
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should equal 'state-kept'
  End

  It 'fails when given no task directory'
    set_up_and_call() {
      "${PROJECT_ROOT_DIR}/git-rm-task.sh"
    }

    When call in_tempdir set_up_and_call
    The status should be failure
    The stderr should include 'Usage:'
  End

End

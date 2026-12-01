#!/bin/sh

eval "$(shellspec - -c) exit 1"

Describe 'git-reap.sh'

  It 'rebases the current branch onto updated trunk when trunk is checked out in the hub worktree'
    set_up_and_call() {
      init_cache_env
      mkdir ./work
      (
        cd ./work
        "${PROJECT_ROOT_DIR}/git-clone-with-cache.sh" \
          --worktree=task --start=TRUNK git@cache.invalid:org/my-repo.git
      ) >/dev/null 2>&1
      cd ./work/my-repo
      {
        git config branch.task.parent main
        git config branch.task.union "$(git rev-parse HEAD)"
        echo task-change > task-file
        git add task-file
        git commit -m 'task commit'
      } >/dev/null 2>&1
      push_to_remote new-file 'second commit'

      "${PROJECT_ROOT_DIR}/git-reap.sh" >/dev/null 2>&1

      echo "branch:$(git branch --show-current)"
      git log --format=%s
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should equal 'branch:task'
    The line 2 of stdout should equal 'task commit'
    The line 3 of stdout should equal 'second commit'
    The line 4 of stdout should equal 'initial'
  End

  It 'fails without pulling when the hub worktree has uncommitted changes to tracked files'
    set_up_and_call() {
      init_cache_env
      mkdir ./work
      (
        cd ./work
        "${PROJECT_ROOT_DIR}/git-clone-with-cache.sh" \
          --worktree=task --start=TRUNK git@cache.invalid:org/my-repo.git
      ) >/dev/null 2>&1
      hub="${HOME}/.cache/git/cache.invalid/org/my-repo"
      echo dirty > "${hub}/file"
      hub_ref_before="$(git -C "${hub}" rev-parse main)"
      cd ./work/my-repo
      {
        git config branch.task.parent main
        git config branch.task.union "$(git rev-parse HEAD)"
      } >/dev/null 2>&1
      push_to_remote new-file 'second commit'

      if err="$("${PROJECT_ROOT_DIR}/git-reap.sh" 2>&1 >/dev/null)"; then
        echo 'reap:succeeded'
      else
        echo 'reap:failed'
      fi
      case "${err}" in
        *"${hub}"*) echo 'stderr:names-hub' ;;
        *) echo "stderr:${err}" ;;
      esac

      if [ "$(git -C "${hub}" rev-parse main)" = "${hub_ref_before}" ]; then
        echo 'ref:unchanged'
      else
        echo 'ref:changed'
      fi
      echo "file:$(cat "${hub}/file")"
    }

    When call in_tempdir set_up_and_call
    The line 1 of stdout should equal 'reap:failed'
    The line 2 of stdout should equal 'stderr:names-hub'
    The line 3 of stdout should equal 'ref:unchanged'
    The line 4 of stdout should equal 'file:dirty'
  End

  It 'still succeeds when the hub worktree has only untracked files'
    set_up_and_call() {
      init_cache_env
      mkdir ./work
      (
        cd ./work
        "${PROJECT_ROOT_DIR}/git-clone-with-cache.sh" \
          --worktree=task --start=TRUNK git@cache.invalid:org/my-repo.git
      ) >/dev/null 2>&1
      echo scratch > "${HOME}/.cache/git/cache.invalid/org/my-repo/untracked-file"
      cd ./work/my-repo
      {
        git config branch.task.parent main
        git config branch.task.union "$(git rev-parse HEAD)"
      } >/dev/null 2>&1
      push_to_remote new-file 'second commit'

      "${PROJECT_ROOT_DIR}/git-reap.sh" >/dev/null 2>&1

      git log --format=%s
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should equal 'second commit'
    The line 2 of stdout should equal 'initial'
  End

  It 'switches to trunk, pulls and grafts in a plain clone'
    set_up_and_call() {
      init_cache_env
      git clone remotes/org/my-repo.git cache >/dev/null 2>&1
      git clone cache clone >/dev/null 2>&1
      cd ./clone
      {
        git switch -c task
        git config branch.task.parent main
        git config branch.task.union "$(git rev-parse HEAD)"
        echo task-change > task-file
        git add task-file
        git commit -m 'task commit'
      } >/dev/null 2>&1
      push_to_remote new-file 'second commit'

      "${PROJECT_ROOT_DIR}/git-reap.sh" >/dev/null 2>&1

      echo "branch:$(git branch --show-current)"
      git log --format=%s
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should equal 'branch:task'
    The line 2 of stdout should equal 'task commit'
    The line 3 of stdout should equal 'second commit'
    The line 4 of stdout should equal 'initial'
  End

End

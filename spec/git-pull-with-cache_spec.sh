#!/bin/sh

eval "$(shellspec - -c) exit 1"

Describe 'git-pull-with-cache.sh'

  It 'pulls trunk in one hop in a worktree of the cache hub'
    set_up_and_call() {
      init_cache_env
      mkdir ./work
      (
        cd ./work
        "${PROJECT_ROOT_DIR}/git-clone-with-cache.sh" \
          --worktree=task --start=TRUNK git@cache.invalid:org/my-repo.git
      ) >/dev/null 2>&1
      push_to_remote new-file 'second commit'

      cd ./work/my-repo
      "${PROJECT_ROOT_DIR}/git-pull-with-cache.sh" >/dev/null 2>&1
      git log --format=%s
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should equal 'second commit'
    The line 2 of stdout should equal 'initial'
  End

  It 'pulls the cache first in a clone made from the cache'
    set_up_and_call() {
      init_cache_env
      # A legacy cache clone: origin is the (local) cache, whose own origin is the remote.
      git clone remotes/org/my-repo.git cache >/dev/null 2>&1
      git clone cache clone >/dev/null 2>&1
      push_to_remote new-file 'second commit'

      cd ./clone
      "${PROJECT_ROOT_DIR}/git-pull-with-cache.sh" >/dev/null 2>&1
      git log --format=%s
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should equal 'second commit'
    The line 2 of stdout should equal 'initial'
  End

  It 'prunes worktree records whose directory is gone'
    set_up_and_call() {
      init_cache_env
      mkdir ./work
      (
        cd ./work
        "${PROJECT_ROOT_DIR}/git-clone-with-cache.sh" \
          --worktree=task --start=TRUNK git@cache.invalid:org/my-repo.git
      ) >/dev/null 2>&1
      hub="${HOME}/.cache/git/cache.invalid/org/my-repo"
      git -C "${hub}" worktree add --detach ../doomed >/dev/null 2>&1
      rm -rf "${HOME}/.cache/git/cache.invalid/org/doomed"

      cd ./work/my-repo
      "${PROJECT_ROOT_DIR}/git-pull-with-cache.sh" >/dev/null 2>&1
      git worktree list --porcelain | grep -c '^worktree '
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should equal '2'
  End

End

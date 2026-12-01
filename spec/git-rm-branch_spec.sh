#!/bin/sh

eval "$(shellspec - -c) exit 1"

Describe 'git-rm-branch.sh'

  It 'deletes a branch that no worktree has checked out'
    set_up_and_call() {
      {
        init_repo
        git branch feature
      } >/dev/null 2>&1

      "${PROJECT_ROOT_DIR}/git-rm-branch.sh" feature >/dev/null 2>&1
      git branch --list feature
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should be blank
  End

  It 'refuses, naming the worktree, when another worktree has the branch checked out'
    set_up_and_call() {
      {
        mkdir hub
        cd hub
        init_repo
        git worktree add ../feature-wt -b feature
      } >/dev/null 2>&1

      "${PROJECT_ROOT_DIR}/git-rm-branch.sh" feature
    }

    When call in_tempdir set_up_and_call
    The status should be failure
    The stderr should include "Branch 'feature' is checked out in worktree:"
    The stderr should include 'feature-wt'
  End

  It 'removes the worktree and the branch with --force'
    set_up_and_call() {
      {
        mkdir hub
        cd hub
        init_repo
        git worktree add ../feature-wt -b feature
      } >/dev/null 2>&1

      "${PROJECT_ROOT_DIR}/git-rm-branch.sh" --force feature >/dev/null 2>&1
      git branch --list feature
      test -d ../feature-wt || echo worktree-removed
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should equal 'worktree-removed'
  End

End

#!/bin/sh

eval "$(shellspec - -c) exit 1"

# shellcheck source=../branch.shlib
. "${PROJECT_ROOT_DIR}/branch.shlib"

Describe 'branch.shlib'

  Describe 'get_trunk'

    It 'returns the default branch name from origin/HEAD'
      set_up_and_call() {
        {
          init_repo
          init_remote
        } >/dev/null 2>&1

        get_trunk
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should equal 'main'
    End

  End

  Describe 'get_branch_worktree'

    It 'prints the path of the worktree that has the branch checked out'
      set_up_and_call() {
        {
          mkdir hub
          cd hub
          init_repo
          git worktree add ../task-wt -b task
        } >/dev/null 2>&1

        [ "$(realpath "$(get_branch_worktree task)")" = "$(realpath ../task-wt)" ] && echo match
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should equal 'match'
    End

    It 'prints nothing for a branch no worktree has checked out'
      set_up_and_call() {
        {
          mkdir hub
          cd hub
          init_repo
          git branch idle
        } >/dev/null 2>&1

        get_branch_worktree idle
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should be blank
    End

  End

  Describe 'get_other_branch_worktree'

    It 'prints nothing when the branch is checked out in the current worktree'
      set_up_and_call() {
        {
          mkdir hub
          cd hub
          init_repo
        } >/dev/null 2>&1

        get_other_branch_worktree main
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should be blank
    End

    It 'prints the other worktree path when the branch is checked out elsewhere'
      set_up_and_call() {
        {
          mkdir hub
          cd hub
          init_repo
          git worktree add ../task-wt -b task
        } >/dev/null 2>&1

        [ "$(realpath "$(get_other_branch_worktree task)")" = "$(realpath ../task-wt)" ] && echo match
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should equal 'match'
    End

  End

  Describe 'set_branch_lineage'

    It 'records the parent and union of the branch in git config'
      set_up_and_call() {
        {
          init_repo
        } >/dev/null 2>&1

        set_branch_lineage feature main abc123
        git config branch.feature.parent
        git config branch.feature.union
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The line 1 of stdout should equal 'main'
      The line 2 of stdout should equal 'abc123'
    End

  End

  Describe 'get_parent_branch'

    It 'returns trunk when branch.parent is not set'
      set_up_and_call() {
        {
          init_repo
          init_remote
          git switch -c feature
        } >/dev/null 2>&1

        get_parent_branch feature
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should equal 'main'
    End

    It 'returns the parent of a branch'
      set_up_and_call() {
        {
          init_repo
          PATH="${PROJECT_ROOT_DIR}:${PATH}" \
            GIT_CONFIG_GLOBAL="${PROJECT_ROOT_DIR}/.gitconfig" \
            git bud feature
        } >/dev/null 2>&1

        get_parent_branch feature
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should equal 'main'
    End

    It 'returns the parent of a branch with a dot in the name'
      set_up_and_call() {
        {
          init_repo
          PATH="${PROJECT_ROOT_DIR}:${PATH}" \
            GIT_CONFIG_GLOBAL="${PROJECT_ROOT_DIR}/.gitconfig" \
            git bud 'feat.ure'
        } >/dev/null 2>&1

        get_parent_branch 'feat.ure'
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should equal 'main'
    End

    It 'returns the parent of a nested branch'
      set_up_and_call() {
        {
          init_repo
          PATH="${PROJECT_ROOT_DIR}:${PATH}" \
            GIT_CONFIG_GLOBAL="${PROJECT_ROOT_DIR}/.gitconfig" \
            git bud feature
          PATH="${PROJECT_ROOT_DIR}:${PATH}" \
            GIT_CONFIG_GLOBAL="${PROJECT_ROOT_DIR}/.gitconfig" \
            git bud subfeature
        } >/dev/null 2>&1

        get_parent_branch subfeature
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should equal 'feature'
    End

  End

  Describe 'get_children_branches'

    It 'returns nothing when branch has no children'
      set_up_and_call() {
        {
          init_repo
        } >/dev/null 2>&1

        get_children_branches main
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should be blank
    End

    It 'returns the single child of a branch'
      set_up_and_call() {
        {
          init_repo
          PATH="${PROJECT_ROOT_DIR}:${PATH}" \
            GIT_CONFIG_GLOBAL="${PROJECT_ROOT_DIR}/.gitconfig" \
            git bud feature
        } >/dev/null 2>&1

        get_children_branches main
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should equal 'feature'
    End

    It 'returns all children of a branch'
      set_up_and_call() {
        {
          init_repo
          PATH="${PROJECT_ROOT_DIR}:${PATH}" \
            GIT_CONFIG_GLOBAL="${PROJECT_ROOT_DIR}/.gitconfig" \
            git bud feature1
          git switch main
          PATH="${PROJECT_ROOT_DIR}:${PATH}" \
            GIT_CONFIG_GLOBAL="${PROJECT_ROOT_DIR}/.gitconfig" \
            git bud feature2
        } >/dev/null 2>&1

        get_children_branches main
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should include 'feature1'
      The stdout should include 'feature2'
    End

    It 'returns a child branch with a dot in the name'
      set_up_and_call() {
        {
          init_repo
          PATH="${PROJECT_ROOT_DIR}:${PATH}" \
            GIT_CONFIG_GLOBAL="${PROJECT_ROOT_DIR}/.gitconfig" \
            git bud 'feat.ure'
        } >/dev/null 2>&1

        get_children_branches main
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should equal 'feat.ure'
    End

    It 'does not return branches whose parent only prefix-matches'
      set_up_and_call() {
        {
          init_repo
          PATH="${PROJECT_ROOT_DIR}:${PATH}" \
            GIT_CONFIG_GLOBAL="${PROJECT_ROOT_DIR}/.gitconfig" \
            git bud feature
          git switch main
          git checkout -b main-extra
          PATH="${PROJECT_ROOT_DIR}:${PATH}" \
            GIT_CONFIG_GLOBAL="${PROJECT_ROOT_DIR}/.gitconfig" \
            git bud other
        } >/dev/null 2>&1

        get_children_branches main
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should equal 'feature'
      The stdout should not include 'other'
    End

    It 'does not return grandchildren'
      set_up_and_call() {
        {
          init_repo
          PATH="${PROJECT_ROOT_DIR}:${PATH}" \
            GIT_CONFIG_GLOBAL="${PROJECT_ROOT_DIR}/.gitconfig" \
            git bud feature
          PATH="${PROJECT_ROOT_DIR}:${PATH}" \
            GIT_CONFIG_GLOBAL="${PROJECT_ROOT_DIR}/.gitconfig" \
            git bud subfeature
        } >/dev/null 2>&1

        get_children_branches main
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should equal 'feature'
      The stdout should not include 'subfeature'
    End

  End

End
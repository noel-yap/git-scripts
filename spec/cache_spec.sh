#!/bin/sh

eval "$(shellspec - -c) exit 1"

# shellcheck source=../cache.shlib
. "${PROJECT_ROOT_DIR}/cache.shlib"

Describe 'cache.shlib'

  Describe 'is_cache_clone'

    It 'succeeds when origin is a local directory'
      set_up_and_call() {
        {
          init_repo
          init_remote
        } >/dev/null 2>&1

        is_cache_clone
      }

      When call in_tempdir set_up_and_call
      The status should be success
    End

    It 'fails when origin is not a local directory'
      set_up_and_call() {
        {
          init_repo
          git remote add origin git@example.com:org/repo.git
        } >/dev/null 2>&1

        is_cache_clone
      }

      When call in_tempdir set_up_and_call
      The status should be failure
    End

  End

End

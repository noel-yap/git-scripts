#!/bin/sh

eval "$(shellspec - -c) exit 1"

Describe 'git-review-pr.sh'

  It 'adds a worktree of the cache hub tracking the PR branch'
    set_up_and_call() {
      init_cache_env
      # The PR's head branch exists on the remote.
      (
        cd ./seed
        git switch -c feature/x
        echo pr-change > pr-file
        git add pr-file
        git commit -m 'pr commit'
        git push "${HOME}/../remotes/org/my-repo.git" feature/x
      ) >/dev/null 2>&1
      printf '%s\n' '#!/bin/sh' 'printf "%s" "feature/x"' > gh
      chmod +x gh
      PATH="${PWD}:${PATH}"
      mkdir ./work
      cd ./work

      dir="$("${PROJECT_ROOT_DIR}/git-review-pr.sh" https://cache.invalid/org/my-repo/pull/7 2>/dev/null | tail -n 1)"

      hub="${HOME}/.cache/git/cache.invalid/org/my-repo"
      echo "dir:${dir##*/work/}"
      echo "branch:$(git -C "${dir}" branch --show-current)"
      echo "remote:$(git -C "${dir}" config branch.feature/x.remote)"
      echo "log:$(git -C "${dir}" log -1 --format=%s)"
      echo "listed:$(git -C "${hub}" worktree list --porcelain | grep -c '/work/.*/my-repo$')"
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should equal 'dir:feature⁄x/my-repo'
    The line 2 of stdout should equal 'branch:feature/x'
    The line 3 of stdout should equal 'remote:upstream'
    The line 4 of stdout should equal 'log:pr commit'
    The line 5 of stdout should equal 'listed:1'
  End

End

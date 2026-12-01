#!/bin/sh

eval "$(shellspec - -c) exit 1"

# shellcheck source=../git-clone-with-cache.shlib
. "${PROJECT_ROOT_DIR}/git-clone-with-cache.shlib"

Describe 'git-clone-with-cache.shlib'

  Describe 'get_repo_coordinates'

    It 'extracts domain, org, and project from a git SSH URL'
      When call get_repo_coordinates 'git@github.com:noel-yap/my-repo.git'
      The status should be success
      The stdout should include 'git_domain=github.com'
      The stdout should include 'git_org=noel-yap'
      The stdout should include 'project=my-repo'
    End

    It 'uses GIT_DOMAIN and GIT_ORG for a plain project name'
      export GIT_DOMAIN=github.com
      export GIT_ORG=noel-yap
      When call get_repo_coordinates 'my-repo'
      The status should be success
      The stdout should include 'git_domain=github.com'
      The stdout should include 'git_org=noel-yap'
      The stdout should include 'project=my-repo'
    End

    It 'uses GIT_DOMAIN and GIT_ORG for a git@ URL without .git suffix'
      export GIT_DOMAIN=example.com
      export GIT_ORG=my-org
      When call get_repo_coordinates 'git@github.com:noel-yap/my-repo'
      The status should be success
      The stdout should include 'git_domain=example.com'
      The stdout should include 'git_org=my-org'
    End

    It 'extracts domain, org, and project from a PR URL'
      When call get_repo_coordinates 'https://github.com/rzsoftware/redzone-webapp/pull/3100'
      The status should be success
      The stdout should include 'git_domain=github.com'
      The stdout should include 'git_org=rzsoftware'
      The stdout should include 'project=redzone-webapp'
    End

    It 'uses GIT_DOMAIN and GIT_ORG for an HTTPS URL without a PR path'
      export GIT_DOMAIN=example.com
      export GIT_ORG=my-org
      When call get_repo_coordinates 'https://github.com/rzsoftware/redzone-webapp'
      The status should be success
      The stdout should include 'git_domain=example.com'
      The stdout should include 'git_org=my-org'
    End

  End

End

Describe 'git-clone-with-cache.sh'

  It 'clones using domain and org from a git SSH URL'
    set_up_and_call() {
      export HOME="$PWD/fakehome"
      mkdir -p "$HOME"

      MOCK_DIR="$(mktemp -d)"
      export PATH="${MOCK_DIR}:${PROJECT_ROOT_DIR}:${PATH}"

      cat > "${MOCK_DIR}/git" <<'EOF'
#!/bin/sh
echo "git $*"
case "$1" in
  clone-or-pull) mkdir -p "${2##*/}" ;;
  rev-parse) echo "origin/main" ;;
esac
EOF
      chmod +x "${MOCK_DIR}/git"

      "${PROJECT_ROOT_DIR}/git-clone-with-cache.sh" git@gitlab.com:other-org/other-repo.git 2>&1
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should include '.cache/git/gitlab.com/other-org/other-repo'
    The stdout should include 'git clone-or-pull git@gitlab.com:other-org/other-repo.git'
  End

  Describe 'worktree mode'

    # The hub is the per-project cache clone; with --worktree it is not
    # cloned from but added to.
    hub_dir() {
      echo "${HOME}/.cache/git/cache.invalid/org/my-repo"
    }

    It 'adds a worktree of the cache hub on a new branch from trunk'
      set_up_and_call() {
        init_cache_env
        mkdir work
        cd ./work
        "${PROJECT_ROOT_DIR}/git-clone-with-cache.sh" \
          --worktree=task --start=TRUNK git@cache.invalid:org/my-repo.git >/dev/null 2>&1

        echo "branch:$(git -C my-repo branch --show-current)"
        echo "tracking:$(git -C my-repo config branch.task.merge || echo none)"
        echo "listed:$(git -C "$(hub_dir)" worktree list --porcelain | grep -c "^worktree .*/work/my-repo$")"
        echo "head-is-trunk:$([ "$(git -C my-repo rev-parse HEAD)" = "$(git -C "$(hub_dir)" rev-parse origin/main)" ] && echo yes)"
        echo "upstream:$(git -C "$(hub_dir)" remote get-url upstream)"
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The line 1 of stdout should equal 'branch:task'
      The line 2 of stdout should equal 'tracking:none'
      The line 3 of stdout should equal 'listed:1'
      The line 4 of stdout should equal 'head-is-trunk:yes'
      The line 5 of stdout should end with 'remotes/org/my-repo.git'
    End

    It 'configures Claude memory sharing inside the worktree'
      set_up_and_call() {
        init_cache_env
        mkdir work
        cd ./work
        "${PROJECT_ROOT_DIR}/git-clone-with-cache.sh" \
          --worktree=task --start=TRUNK git@cache.invalid:org/my-repo.git >/dev/null 2>&1

        jq -r .autoMemoryDirectory my-repo/.claude/settings.local.json
        git -C my-repo check-ignore -q .claude/settings.local.json && echo ignored
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The line 1 of stdout should end with '/.cache/git/cache.invalid/org/my-repo.claude-memory'
      The line 2 of stdout should equal 'ignored'
    End

    It 'tracks the start point with --track'
      set_up_and_call() {
        init_cache_env
        mkdir work
        cd ./work
        "${PROJECT_ROOT_DIR}/git-clone-with-cache.sh" \
          --worktree=task --start=upstream/main --track git@cache.invalid:org/my-repo.git >/dev/null 2>&1

        git -C my-repo config branch.task.remote
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The stdout should equal 'upstream'
    End

    It 'reuses a hub that already exists, picking up new upstream commits'
      set_up_and_call() {
        init_cache_env
        mkdir work1 work2
        (
          cd ./work1
          "${PROJECT_ROOT_DIR}/git-clone-with-cache.sh" \
            --worktree=task1 --start=TRUNK git@cache.invalid:org/my-repo.git
        ) >/dev/null 2>&1
        push_to_remote new-file 'second commit'
        (
          cd ./work2
          "${PROJECT_ROOT_DIR}/git-clone-with-cache.sh" \
            --worktree=task2 --start=TRUNK git@cache.invalid:org/my-repo.git
        ) >/dev/null 2>&1

        git -C work2/my-repo log --format=%s
        git -C "$(hub_dir)" worktree list --porcelain | grep -c '^worktree '
      }

      When call in_tempdir set_up_and_call
      The status should be success
      The line 1 of stdout should equal 'second commit'
      The line 2 of stdout should equal 'initial'
      The line 3 of stdout should equal '3'
    End

    It 'fails, naming the worktree, when another worktree has the branch checked out'
      set_up_and_call() {
        init_cache_env
        mkdir work1 work2
        (
          cd ./work1
          "${PROJECT_ROOT_DIR}/git-clone-with-cache.sh" \
            --worktree=task --start=TRUNK git@cache.invalid:org/my-repo.git
        ) >/dev/null 2>&1
        cd ./work2
        "${PROJECT_ROOT_DIR}/git-clone-with-cache.sh" \
          --worktree=task --start=TRUNK git@cache.invalid:org/my-repo.git >/dev/null
      }

      When call in_tempdir set_up_and_call
      The status should be failure
      The stderr should include "Branch 'task' is checked out in worktree:"
      The stderr should include 'work1/my-repo'
    End

  End

End

#!/bin/sh

eval "$(shellspec - -c) exit 1"

Describe 'git-create-task.sh'

  # Keep `direnv allow` from touching the real allow database.
  BeforeEach 'export XDG_DATA_HOME="$(mktemp -d "${TMPDIR:-/tmp}/xdg.XXXXXXXX")"'
  AfterEach 'rm -rf "${XDG_DATA_HOME}"; unset XDG_DATA_HOME'

  It 'restores directory permissions on exit'
    set_up_and_call() {
      unset ATLASSIAN_API_TOKEN
      local tmpdir
      tmpdir="$(mktemp -d)"
      (
        cd "${tmpdir}"
        mock_first_with_rest git \
          'mkdir -p my-repo' \
          'true' \
          'true' \
          'true' \
          'true' \
          'true' \
          'true'
      )
      chmod 555 "${tmpdir}"
      (
        cd "${tmpdir}"
        PATH="${tmpdir}:${PROJECT_ROOT_DIR}:${PATH}" \
          "${PROJECT_ROOT_DIR}/git-create-task.sh" ABC-123 my-repo
      )
      echo "permissions:$(stat -f %Lp "${tmpdir}")"
      chmod 700 "${tmpdir}"
      rm -rf "${tmpdir}"
    }

    When call set_up_and_call
    The status should be success
    The stdout should include 'permissions:555'
    The stderr should not be blank
  End

  It 'creates a tmp directory and an .envrc exporting TMPDIR in the task directory'
    set_up_and_call() {
      unset ATLASSIAN_API_TOKEN
      mock_first_with_rest git \
        'mkdir -p my-repo' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true'

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" ABC-123 my-repo >/dev/null 2>&1
      test -d ABC-123/tmp && cat ABC-123/.envrc
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should equal 'export TMPDIR="${PWD}/tmp"'
  End

  It 'runs direnv allow after creating the .envrc'
    set_up_and_call() {
      unset ATLASSIAN_API_TOKEN
      mock_first_with_rest git \
        'mkdir -p my-repo' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true'
      printf '#!/bin/bash\necho "direnv $*"\n' > direnv
      chmod +x direnv

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" ABC-123 my-repo 2>&1 | grep '^direnv '
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should equal 'direnv allow'
  End

  It 'creates an empty .workspace file in the task directory'
    set_up_and_call() {
      unset ATLASSIAN_API_TOKEN
      mock_first_with_rest git \
        'mkdir -p my-repo' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true'

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" ABC-123 my-repo >/dev/null 2>&1
      test -f ABC-123/.workspace && test ! -s ABC-123/.workspace && echo empty
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should equal 'empty'
  End

  It 'does not overwrite an existing .envrc'
    set_up_and_call() {
      unset ATLASSIAN_API_TOKEN
      mock_first_with_rest git \
        'mkdir -p my-repo' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true'
      mkdir ABC-123
      echo 'existing' > ABC-123/.envrc

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" ABC-123 my-repo >/dev/null 2>&1
      cat ABC-123/.envrc
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should equal 'existing'
  End

  It 'outputs task_slug/project to stdout'
    set_up_and_call() {
      unset ATLASSIAN_API_TOKEN
      mock_first_with_rest git \
        'mkdir -p my-repo' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true'

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" ABC-123 my-repo
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should end with 'ABC-123/my-repo'
    The stderr should not be blank
  End

  It 'passes the original project argument to git cwc when given a git@ URL'
    set_up_and_call() {
      export ATLASSIAN_API_TOKEN=test LINEAR_API_KEY=test
      # set_key probes the Keychain first; report the item as absent (exit 44)
      # so it falls back to the exported env value without real Keychain access.
      printf '%s\n' '#!/bin/sh' 'exit 44' > security
      chmod +x security
      # get_task_slug makes one Linear call for branchName and title: jq builds
      # the payload, curl returns the GraphQL response, then jq parses it into
      # two lines (an empty branchName, then the title).
      mock_first_with_rest curl 'echo "{}"'
      mock_first_with_rest jq \
        'echo "{}"' \
        'cat > /dev/null; printf "\nDo stuff\n"'
      mock_first_with_rest git \
        'mkdir -p my-repo; echo "git $*"' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true'

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" ABC-123 git@github.com:org/my-repo.git
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should end with '/my-repo'
    The stderr should include 'cwc --worktree='
    The stderr should include '--start=TRUNK git@github.com:org/my-repo.git'
  End

  It 'processes each argument after the task as its own project'
    set_up_and_call() {
      export ATLASSIAN_API_TOKEN=test LINEAR_API_KEY=test
      # set_key probes the Keychain first; report the item as absent (exit 44)
      # so it falls back to the exported env value without real Keychain access.
      printf '%s\n' '#!/bin/sh' 'exit 44' > security
      chmod +x security
      # This test asserts the bare ABC-123 slug, so every lookup must yield
      # nothing: stub curl (Linear) and acli (Jira) to fail.
      mock_first_with_rest curl 'exit 1'
      mock_first_with_rest acli 'exit 1'
      # CWD-independent mock: creates the project dir named after the cwc project
      # argument (the last one).
      printf '%s\n' '#!/bin/sh' 'case "$1" in cwc) for last in "$@"; do :; done; mkdir -p "${last}" ;; esac' > git
      chmod +x git

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" ABC-123 my-repo other-repo
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should equal 'ABC-123/my-repo'
    The line 2 of stdout should equal 'ABC-123/other-repo'
  End

  It 'extracts task key from https Jira browse URL'
    set_up_and_call() {
      export ATLASSIAN_API_TOKEN=test LINEAR_API_KEY=test
      # set_key probes the Keychain first; report the item as absent (exit 44)
      # so it falls back to the exported env value without real Keychain access.
      printf '%s\n' '#!/bin/sh' 'exit 44' > security
      chmod +x security
      # get_task_slug makes one Linear call for branchName and title: jq builds
      # the payload, curl returns the GraphQL response, then jq parses it into
      # two lines (an empty branchName, then the title).
      mock_first_with_rest curl 'echo "{}"'
      mock_first_with_rest jq \
        'echo "{}"' \
        'cat > /dev/null; printf "\nDo stuff\n"'
      mock_first_with_rest git \
        'mkdir -p my-repo' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true'

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" 'https://jira.example.com/browse/ABC-123' my-repo
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should include 'ABC-123'
    The stdout should not include 'https'
    The stderr should not be blank
  End

  It 'extracts task key from selectedIssue query parameter in https URL'
    set_up_and_call() {
      export ATLASSIAN_API_TOKEN=test LINEAR_API_KEY=test
      # set_key probes the Keychain first; report the item as absent (exit 44)
      # so it falls back to the exported env value without real Keychain access.
      printf '%s\n' '#!/bin/sh' 'exit 44' > security
      chmod +x security
      # get_task_slug makes one Linear call for branchName and title: jq builds
      # the payload, curl returns the GraphQL response, then jq parses it into
      # two lines (an empty branchName, then the title).
      mock_first_with_rest curl 'echo "{}"'
      mock_first_with_rest jq \
        'echo "{}"' \
        'cat > /dev/null; printf "\nDo stuff\n"'
      mock_first_with_rest git \
        'mkdir -p my-repo' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true'

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" 'https://jira.example.com/board?selectedIssue=ABC-123' my-repo
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should include 'ABC-123'
    The stdout should not include 'https'
    The stderr should not be blank
  End

  It 'selectedIssue query parameter takes precedence over /browse path'
    set_up_and_call() {
      export ATLASSIAN_API_TOKEN=test LINEAR_API_KEY=test
      # set_key probes the Keychain first; report the item as absent (exit 44)
      # so it falls back to the exported env value without real Keychain access.
      printf '%s\n' '#!/bin/sh' 'exit 44' > security
      chmod +x security
      # get_task_slug makes one Linear call for branchName and title: jq builds
      # the payload, curl returns the GraphQL response, then jq parses it into
      # two lines (an empty branchName, then the title).
      mock_first_with_rest curl 'echo "{}"'
      mock_first_with_rest jq \
        'echo "{}"' \
        'cat > /dev/null; printf "\nDo stuff\n"'
      mock_first_with_rest git \
        'mkdir -p my-repo' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true'

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" 'https://jira.example.com/browse/WRONG-999?selectedIssue=ABC-123' my-repo
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should include 'ABC-123'
    The stdout should not include 'WRONG-999'
    The stdout should not include 'https'
    The stderr should not be blank
  End

  It 'derives the project from the Linear "Repositories" label when no PROJECT_DIR_NAME is given'
    set_up_and_call() {
      export ATLASSIAN_API_TOKEN=test LINEAR_API_KEY=test
      # set_key probes the Keychain first; report the item as absent (exit 44)
      # so it falls back to the exported env value without real Keychain access.
      printf '%s\n' '#!/bin/sh' 'exit 44' > security
      chmod +x security
      # get_task_slug's branchName/title lookup and git-create-task.sh's
      # project-label fallback each build a GraphQL payload with jq, POST it
      # with curl, then parse the response with jq -- in that order, twice
      # over: slug (empty branchName, then title), then label.
      mock_first_with_rest curl 'echo "{}"' 'echo "{}"'
      mock_first_with_rest jq \
        'echo "{}"' \
        'cat > /dev/null; printf "\nDo stuff\n"' \
        'echo "{}"' \
        'cat > /dev/null; echo "my-repo"'
      mock_first_with_rest git \
        'mkdir -p my-repo' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true'

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" ABC-123
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should end with '/my-repo'
    The stderr should not be blank
  End

  It 'clones every "Repositories" label when no PROJECT_DIR_NAME is given'
    set_up_and_call() {
      export ATLASSIAN_API_TOKEN=test LINEAR_API_KEY=test
      printf '%s\n' '#!/bin/sh' 'exit 44' > security
      chmod +x security
      # Same call shape as the single-label spec, but the label-parse jq call
      # emits two repos, one per line.
      mock_first_with_rest curl 'echo "{}"' 'echo "{}"'
      mock_first_with_rest jq \
        'echo "{}"' \
        'cat > /dev/null; printf "\nDo stuff\n"' \
        'echo "{}"' \
        'cat > /dev/null; printf "my-repo\nother-repo\n"'
      # CWD-independent mock: creates the project dir named after the cwc project
      # argument (the last one).
      printf '%s\n' '#!/bin/sh' 'case "$1" in cwc) for last in "$@"; do :; done; mkdir -p "${last}" ;; esac' > git
      chmod +x git

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" ABC-123
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should end with '/my-repo'
    The line 2 of stdout should end with '/other-repo'
  End

  It 'fails when no PROJECT_DIR_NAME is given and the Linear issue has no "Repositories" label'
    set_up_and_call() {
      export ATLASSIAN_API_TOKEN=test LINEAR_API_KEY=test
      # set_key probes the Keychain first; report the item as absent (exit 44)
      # so it falls back to the exported env value without real Keychain access.
      printf '%s\n' '#!/bin/sh' 'exit 44' > security
      chmod +x security
      # Same call shape as above, but the label-parse jq call emits nothing --
      # an issue with no "Repositories" label.
      mock_first_with_rest curl 'echo "{}"' 'echo "{}"'
      mock_first_with_rest jq \
        'echo "{}"' \
        'cat > /dev/null; printf "\nDo stuff\n"' \
        'echo "{}"' \
        'cat > /dev/null; true'

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" ABC-123
    }

    When call in_tempdir set_up_and_call
    The status should be failure
    The stderr should include "No PROJECT_DIR_NAME given"
  End

  It 'uses the Linear branchName, with "/" unicodified, as the task slug'
    set_up_and_call() {
      export ATLASSIAN_API_TOKEN=test LINEAR_API_KEY=test
      # set_key probes the Keychain first; report the item as absent (exit 44)
      # so it falls back to the exported env value without real Keychain access.
      printf '%s\n' '#!/bin/sh' 'exit 44' > security
      chmod +x security
      # get_task_slug's single Linear lookup builds a payload with jq, POSTs it
      # with curl, then parses the response with jq into the branchName line
      # followed by an (empty) title line.
      mock_first_with_rest curl 'echo "{}"'
      mock_first_with_rest jq \
        'echo "{}"' \
        'cat > /dev/null; printf "noel/abc-123-fix-thing\n\n"'
      mock_first_with_rest git \
        'mkdir -p my-repo' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true'

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" ABC-123 my-repo
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should equal 'noel⁄abc-123-fix-thing/my-repo'
    The stderr should not be blank
  End

  It 'creates .claude/settings.local.json in each project granting access to the task directory'
    set_up_and_call() {
      unset ATLASSIAN_API_TOKEN
      mock_first_with_rest git \
        'mkdir -p my-repo' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true' \
        'true'

      PATH="${PWD}:${PROJECT_ROOT_DIR}:${PATH}" \
        "${PROJECT_ROOT_DIR}/git-create-task.sh" ABC-123 my-repo >/dev/null 2>&1
      jq -c . ABC-123/my-repo/.claude/settings.local.json
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should equal '{"permissions":{"additionalDirectories":[".."]}}'
  End

  It 'fails with a clear error when jq is missing'
    set_up_and_call() {
      git init -q repo
      cd repo >/dev/null || return
      . "${PROJECT_ROOT_DIR}/workspace.shlib"
      PATH=/nonexistent setup_project_claude_settings
      echo "status:$?"
      echo "exists:$([[ -e .claude/settings.local.json ]] && echo yes || echo no)"
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should equal 'status:1'
    The line 2 of stdout should equal 'exists:no'
    The stderr should include 'jq is required'
  End

  It 'merges .. into an existing .claude/settings.local.json, preserving other keys'
    set_up_and_call() {
      git init -q repo
      cd repo >/dev/null || return
      . "${PROJECT_ROOT_DIR}/workspace.shlib"
      mkdir .claude
      echo '{"model":"x","permissions":{"allow":["Bash(ls)"],"additionalDirectories":["/other"]}}' \
        > .claude/settings.local.json
      setup_project_claude_settings
      jq -c . .claude/settings.local.json
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should equal '{"model":"x","permissions":{"allow":["Bash(ls)"],"additionalDirectories":["..","/other"]}}'
  End

  It 'leaves .claude/settings.local.json unchanged when it already contains ..'
    set_up_and_call() {
      git init -q repo
      cd repo >/dev/null || return
      . "${PROJECT_ROOT_DIR}/workspace.shlib"
      mkdir .claude
      echo '{"permissions":{"additionalDirectories":[".."]}}' > .claude/settings.local.json
      setup_project_claude_settings
      setup_project_claude_settings
      jq -c . .claude/settings.local.json
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The stdout should equal '{"permissions":{"additionalDirectories":[".."]}}'
  End

  It 'leaves an invalid-JSON .claude/settings.local.json untouched, with a warning'
    set_up_and_call() {
      git init -q repo
      cd repo >/dev/null || return
      . "${PROJECT_ROOT_DIR}/workspace.shlib"
      mkdir .claude
      echo 'not json {' > .claude/settings.local.json
      setup_project_claude_settings
      echo "status:$?"
      cat .claude/settings.local.json
      echo "files:$(find .claude -type f | wc -l | tr -d ' ')"
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should equal 'status:0'
    The line 2 of stdout should equal 'not json {'
    The line 3 of stdout should equal 'files:1'
    The stderr should include 'not valid JSON'
  End

  It 'excludes .claude/settings.local.json from git, adding the entry only once'
    set_up_and_call() {
      git init -q repo
      cd repo >/dev/null || return
      . "${PROJECT_ROOT_DIR}/workspace.shlib"
      setup_project_claude_settings
      setup_project_claude_settings
      echo "excluded:$(git check-ignore .claude/settings.local.json)"
      echo "entries:$(grep -cxF .claude/settings.local.json "$(git rev-parse --git-path info/exclude)")"
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should equal 'excluded:.claude/settings.local.json'
    The line 2 of stdout should equal 'entries:1'
  End

  It 'adds a worktree of the cache hub on a new task branch, recording its stack metadata'
    set_up_and_call() {
      init_cache_env
      export ATLASSIAN_API_TOKEN=test LINEAR_API_KEY=test
      printf '%s\n' '#!/bin/sh' 'exit 44' > security
      chmod +x security
      # Every Linear/Jira lookup yields nothing, so the slug is the bare task.
      mock_first_with_rest curl 'exit 1'
      mock_first_with_rest acli 'exit 1'
      mkdir ./work
      cd ./work

      "${PROJECT_ROOT_DIR}/git-create-task.sh" ABC-123 my-repo 2>/dev/null

      hub="${HOME}/.cache/git/cache.invalid/org/my-repo"
      echo "branch:$(git -C ABC-123/my-repo branch --show-current)"
      echo "parent:$(git -C ABC-123/my-repo config branch.ABC-123.parent)"
      echo "union-is-trunk:$([ "$(git -C ABC-123/my-repo config branch.ABC-123.union)" = "$(git -C "${hub}" rev-parse origin/main)" ] && echo yes)"
      echo "task-id:$(git -C ABC-123/my-repo config branch.ABC-123.task-id)"
      echo "listed:$(git -C "${hub}" worktree list --porcelain | grep -c '^worktree .*/ABC-123/my-repo$')"
      echo "settings-ignored:$(git -C ABC-123/my-repo check-ignore .claude/settings.local.json)"
    }

    When call in_tempdir set_up_and_call
    The status should be success
    The line 1 of stdout should equal 'ABC-123/my-repo'
    The line 2 of stdout should equal 'branch:ABC-123'
    The line 3 of stdout should equal 'parent:main'
    The line 4 of stdout should equal 'union-is-trunk:yes'
    The line 5 of stdout should equal 'task-id:ABC-123'
    The line 6 of stdout should equal 'listed:1'
    The line 7 of stdout should equal 'settings-ignored:.claude/settings.local.json'
  End

End

"""Tests for functions in workspace.shlib.

Each function is invoked in a fresh `bash` subprocess that sources the library.
"""

from __future__ import annotations

import os
from pathlib import Path

import pytest

from test_utils import _run

SHLIB = Path(__file__).parent.parent / "workspace.shlib"


@pytest.fixture
def env(tmp_path: Path) -> dict[str, str]:
    """Environment whose PATH starts with a fake `direnv` that logs its args to
    ${tmp_path}/direnv.log, so tests never touch the real direnv allow database.
    """
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    fake = bin_dir / "direnv"
    fake.write_text(f'#!/bin/bash\necho "$@" >> "{tmp_path}/direnv.log"\n')
    fake.chmod(0o755)
    return {**os.environ, "PATH": f"{bin_dir}:{os.environ['PATH']}"}


class TestSetupWorkspaceEnv:
    """setup_workspace_env creates ./tmp and a direnv .envrc exporting TMPDIR as
    ${PWD}/tmp, leaving any existing .envrc untouched.
    """

    def test_creates_tmp_directory_and_envrc(self, tmp_path: Path, env: dict[str, str]) -> None:
        result = _run(
            f'source "{SHLIB}"; cd "{tmp_path}"; setup_workspace_env', env=env
        )
        assert result.returncode == 0
        assert (tmp_path / "tmp").is_dir()
        assert (tmp_path / ".envrc").read_text() == 'export TMPDIR="${PWD}/tmp"\n'

    def test_does_not_overwrite_existing_envrc(self, tmp_path: Path, env: dict[str, str]) -> None:
        (tmp_path / ".envrc").write_text("existing\n")
        result = _run(
            f'source "{SHLIB}"; cd "{tmp_path}"; setup_workspace_env', env=env
        )
        assert result.returncode == 0
        assert (tmp_path / "tmp").is_dir()
        assert (tmp_path / ".envrc").read_text() == "existing\n"

    def test_runs_direnv_allow_after_creating_envrc(self, tmp_path: Path, env: dict[str, str]) -> None:
        work = tmp_path / "work"
        work.mkdir()
        result = _run(
            f'source "{SHLIB}"; cd "{work}"; setup_workspace_env', env=env
        )
        assert result.returncode == 0
        assert (tmp_path / "direnv.log").read_text() == "allow\n"

    def test_does_not_run_direnv_allow_for_existing_envrc(
        self, tmp_path: Path, env: dict[str, str]
    ) -> None:
        work = tmp_path / "work"
        work.mkdir()
        (work / ".envrc").write_text("existing\n")
        result = _run(
            f'source "{SHLIB}"; cd "{work}"; setup_workspace_env', env=env
        )
        assert result.returncode == 0
        assert not (tmp_path / "direnv.log").exists()

    def test_creates_empty_workspace_file(self, tmp_path: Path, env: dict[str, str]) -> None:
        result = _run(
            f'source "{SHLIB}"; cd "{tmp_path}"; setup_workspace_env', env=env
        )
        assert result.returncode == 0
        assert (tmp_path / ".workspace").read_text() == ""

    def test_does_not_modify_existing_workspace_file(
        self, tmp_path: Path, env: dict[str, str]
    ) -> None:
        (tmp_path / ".workspace").write_text("existing\n")
        result = _run(
            f'source "{SHLIB}"; cd "{tmp_path}"; setup_workspace_env', env=env
        )
        assert result.returncode == 0
        assert (tmp_path / ".workspace").read_text() == "existing\n"

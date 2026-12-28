"""Regression tests for the verification harness itself.

These use real ``assert`` statements: a defect here would otherwise be hidden
by the return-a-CheckResult convention that the hooks in conftest.py now make
authoritative.

Relevant history (2026-12-15): nine checks returned ``FAIL`` while pytest
reported them as passes. Those checks were stale/buggy; the harness now maps
FAIL to a failed test, NOT VERIFIED to an explicit skip, and only PASS counts.
"""

from __future__ import annotations

import pytest

from conftest import check_outcome, dart_defines_dart, has_dart_defines
from weekend_checks import (
    REPO_ROOT,
    CheckResult,
    Evidence,
    Status,
    have_live_config,
    read_text,
)


def _result(status: Status) -> CheckResult:
    return CheckResult(name="sample", status=status, evidence=Evidence.STATIC)


def test_check_outcome_fails_a_failed_check() -> None:
    override, reason = check_outcome(_result(Status.FAIL))
    assert override == "failed"
    assert "sample" in reason


def test_check_outcome_skips_an_unverified_check() -> None:
    override, reason = check_outcome(_result(Status.NOT_VERIFIED))
    assert override == "skipped"
    assert "sample" in reason


def test_check_outcome_leaves_a_pass_alone() -> None:
    override, _ = check_outcome(_result(Status.PASS))
    assert override is None
    assert check_outcome(None) == (None, "")


def test_dart_defines_dart_takes_the_key_as_an_argument() -> None:
    # Before the fix this raised NameError because `key` was undefined.
    assert dart_defines_dart("String.fromEnvironment('SUPABASE_URL')", "SUPABASE_URL")
    assert dart_defines_dart('String.fromEnvironment("SUPABASE_URL")', "SUPABASE_URL")
    assert not dart_defines_dart("String.fromEnvironment('OTHER')", "SUPABASE_URL")
    assert has_dart_defines("String.fromEnvironment('K')", "K")


def test_read_text_strips_a_utf8_bom() -> None:
    text = read_text(REPO_ROOT / "pubspec.yaml")
    assert text.startswith("name:")
    assert "version: 2.10.0+24" in text


def test_live_probes_are_opt_in(monkeypatch: pytest.MonkeyPatch) -> None:
    # The repository has a git-ignored .env. A routine test run must not use it
    # to contact the live project.
    monkeypatch.delenv("WEEKEND_ALLOW_LIVE_PROBES", raising=False)
    assert have_live_config() is False


def test_run_tool_decodes_utf8_output() -> None:
    from weekend_checks import run_tool

    # Flutter's output contains non-Windows-1252 characters. The old run_tool
    # used the locale codec and raised UnicodeDecodeError on this input.
    code, out = run_tool(
        ["python", "-X", "utf8", "-c", "print(chr(0x2713))"], timeout=30
    )
    assert code == 0
    assert chr(0x2713) in out


def test_migration_numbering_allows_documented_held_migration() -> None:
    from test_supabase import test_migration_numbering_sequential

    result = test_migration_numbering_sequential()
    assert result.status is Status.PASS, result.detail
    assert "029" in result.detail


def test_keystore_check_inspects_git_not_the_workspace() -> None:
    from test_release import test_key_properties_not_committed

    result = test_key_properties_not_committed()
    assert result.status is Status.PASS, result.detail


def test_checksum_record_is_the_committed_manifest() -> None:
    from test_release import test_apk_checksum_recorded

    result = test_apk_checksum_recorded()
    assert result.status is Status.PASS, result.detail

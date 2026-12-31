"""Shared helpers for the Weekend verification suite.

Every check is classified as one of:

* ``STATIC``   - repository / configuration inspection (fast, always possible)
* ``RUNTIME``  - executes real logic in-process (pure Dart/Python reimplementation
                 or a live backend call)
* ``DEVICE``   - requires a physical Android handset

The distinction matters: a static pass proves the code is *written*, never
that a phone *ran* it. Reports keep the two apart.
"""

from __future__ import annotations

import inspect
import re
import subprocess
from dataclasses import dataclass
from enum import Enum
from pathlib import Path
from typing import Iterable, Sequence

import pytest

PROJECT_ROOT = Path(__file__).resolve().parents[2]


# ---------------------------------------------------------------------------
# CheckResult status enforcement
# ---------------------------------------------------------------------------
#
# Most checks in this suite return a CheckResult instead of asserting. pytest
# treats a non-None return as a warning and records the test as PASSED even
# when the returned status is FAIL or NOT VERIFIED. That made historical
# "336 passed / 0 failed" claims misleading. The hooks below make the returned
# status authoritative: FAIL genuinely fails the test, NOT VERIFIED is an
# explicit skip with its reason, and only PASS counts as a pass.


def check_outcome(result: object) -> tuple[str | None, str]:
    """Map a returned check result to (pytest outcome override, reason).

    Returns ``(None, "")`` for results that are not check results or that
    genuinely passed, so pytest's normal outcome stands.
    """
    status = getattr(result, "status", None)
    if status is None or not hasattr(result, "name"):
        return None, ""
    value = getattr(status, "value", str(status))
    name = getattr(result, "name", "check")
    detail = getattr(result, "detail", "")
    reason = f"{name}: {detail}".strip()
    if value == "FAIL":
        return "failed", reason
    if value == "NOT VERIFIED":
        return "skipped", reason
    return None, ""


@pytest.hookimpl(trylast=True)
def pytest_collection_modifyitems(items):
    """Capture each check's return value on its item for the report hook."""
    for item in items:
        fn = getattr(item, "obj", None)
        if not inspect.isfunction(fn):
            continue

        def make_wrapper(original, current_item=item):
            def wrapper(*args, **kwargs):
                result = original(*args, **kwargs)
                if hasattr(result, "status") and hasattr(result, "name"):
                    current_item._weekend_checkresult = result
                return result

            return wrapper

        item.obj = make_wrapper(fn)


@pytest.hookimpl(hookwrapper=True)
def pytest_runtest_makereport(item, call):
    """Turn FAIL into a failure and NOT VERIFIED into an explicit skip."""
    outcome = yield
    report = outcome.get_result()
    if call.when != "call":
        return
    result = getattr(item, "_weekend_checkresult", None)
    override, reason = check_outcome(result)
    if override == "failed":
        report.outcome = "failed"
        report.longrepr = f"CheckResult FAIL: {reason}"
    elif override == "skipped":
        report.outcome = "skipped"
        # pytest-terminal's _get_raw_skip_reason asserts longrepr is the
        # (path, lineno, message) tuple produced by pytest.skip(); a plain
        # string here raises an INTERNALERROR when the summary renders.
        report.longrepr = (
            str(item.path),
            item.reportinfo()[1],
            f"NOT VERIFIED: {reason}",
        )


class Status(str, Enum):
    PASS = "PASS"
    FAIL = "FAIL"
    NOT_VERIFIED = "NOT VERIFIED"


class Evidence(str, Enum):
    STATIC = "STATIC"
    RUNTIME = "RUNTIME"
    DEVICE = "DEVICE"


@dataclass
class Check:
    category: str
    name: str
    status: Status
    evidence: Evidence
    detail: str = ""

    @property
    def counts_as_pass(self) -> bool:
        return self.status is Status.PASS


def read(path: Path) -> str:
    """Read a text file, tolerating a UTF-8 BOM and CRLF endings."""
    return path.read_text(encoding="utf-8-sig", errors="replace")


def read_optional(path: Path) -> str | None:
    return read(path) if path.exists() else None


def lib_files(root: Path = PROJECT_ROOT) -> list[Path]:
    """Every tracked Dart file under lib/, ignoring build output."""
    return [
        p
        for p in (root / "lib").rglob("*.dart")
        if ".dart_tool" not in p.parts and "build" not in p.parts
    ]


def migration_files(root: Path = PROJECT_ROOT) -> list[Path]:
    return sorted((root / "supabase" / "migrations").glob("*.sql"))


def latest_migration_text(root: Path = PROJECT_ROOT) -> str:
    """Concatenate every migration, newest last.

    Later migrations redefine earlier functions, so the effective definition
    of an RPC is the one in the highest-numbered file that mentions it.
    """
    return "\n".join(read(p) for p in migration_files(root))


def strip_sql_comments(sql: str) -> str:
    """Remove ``--`` comments so a doc-comment cannot satisfy a code check."""
    return re.sub(r"--[^\n]*", "", sql)


def _body_at(sql: str, start: int) -> str:
    """Body of the function whose ``create ... function`` begins at ``start``."""
    tail = sql[start:]

    # Find the delimiter that actually opens THIS function's body, rather than
    # the first `$$` pair anywhere later in the file.
    #
    # Bodies here use both `$$` and tagged delimiters (`as $fn$ ... $fn$`). A
    # function using `$fn$` has no `$$` near its signature, so probing for `$$`
    # first walked past the real body and returned an unrelated function's
    # block - which then failed every assertion about the correct one. Match the
    # delimiter that follows `as` instead, then return everything up to its twin.
    opener = re.search(
        r"\bas\s+(\$\$|\$[A-Za-z_]\w*\$)",
        tail,
        re.IGNORECASE,
    )
    if opener:
        delim = opener.group(1)
        body_start = opener.end()
        close = tail.find(delim, body_start)
        if close != -1:
            return tail[body_start:close]
    return tail


def function_definitions(sql: str, name: str) -> list[str]:
    """Bodies of EVERY definition of ``name``, oldest first.

    ``function_body`` returns only the last one, which is right when a later
    migration *replaces* a function outright. Migration 035 instead makes the
    legacy 13-argument ``search_profiles`` overload a thin wrapper that
    delegates to the hardened overload, so "the last definition" is a `select
    ... from public.search_profiles(...)` with no rules of its own. Assertions
    about enforcement therefore have to look at the whole chain: the wrapper
    for the delegation, and the hardened overload for ``assert_self`` and the
    filters.
    """
    pattern = re.compile(
        r"create\s+or\s+replace\s+function\s+(?:public\.)?"
        + re.escape(name)
        + r"\s*\(",
        re.IGNORECASE,
    )
    return [_body_at(sql, m.start()) for m in pattern.finditer(sql)]


def function_body(sql: str, name: str) -> str | None:
    """Return the body of the LAST definition of ``name`` in ``sql``.

    Finds ``create or replace function <name>`` and returns everything from
    the opening ``$$``/``$fn$`` delimiter to its match, so the caller sees
    the definition that would actually be in force after all migrations ran.
    """
    pattern = re.compile(
        r"create\s+or\s+replace\s+function\s+(?:public\.)?"
        + re.escape(name)
        + r"\s*\(",
        re.IGNORECASE,
    )
    matches = list(pattern.finditer(sql))
    if not matches:
        return None

    return _body_at(sql, matches[-1].start())


def dart_defines_dart(source: str, key: str) -> bool:
    """True if the Dart source references the given String.fromEnvironment key.

    ``key`` must be an explicit argument. A previous version referenced an
    undefined module-level ``key`` and raised ``NameError`` on every call; the
    regression tests in ``test_helper_integrity.py`` keep that from returning.
    """
    return f"String.fromEnvironment('{key}')" in source or (
        f'String.fromEnvironment("{key}")' in source
    )


def has_dart_defines(source: str, key: str) -> bool:
    return dart_defines_dart(source, key)


def run_command(args: Sequence[str], cwd: Path = PROJECT_ROOT, timeout: int = 600):
    """Run a command, returning (returncode, combined_output). Never raises."""
    try:
        proc = subprocess.run(
            list(args),
            cwd=str(cwd),
            capture_output=True,
            text=True,
            timeout=timeout,
            shell=False,
        )
    except FileNotFoundError:
        return 127, f"command not found: {args[0]}"
    except subprocess.TimeoutExpired:
        return 124, f"timed out after {timeout}s: {' '.join(args)}"
    return proc.returncode, (proc.stdout or "") + (proc.stderr or "")


def adb_path() -> Path | None:
    """Locate adb via the SDK path in android/local.properties, else PATH."""
    local_props = PROJECT_ROOT / "android" / "local.properties"
    if local_props.exists():
        m = re.search(r"sdk\.dir=(.*)", read(local_props))
        if m:
            candidate = Path(m.group(1).strip().replace("\\\\", "\\"))
            adb = candidate / "platform-tools" / "adb.exe"
            if adb.exists():
                return adb
    from shutil import which

    found = which("adb")
    return Path(found) if found else None


def connected_devices() -> list[str]:
    """Serial numbers of attached Android devices ([] when none)."""
    adb = adb_path()
    if adb is None:
        return []
    code, out = run_command([str(adb), "devices"], timeout=60)
    if code != 0:
        return []
    devices = []
    for line in out.splitlines()[1:]:
        line = line.strip()
        if not line or line.startswith("*"):
            continue
        parts = line.split()
        if len(parts) >= 2 and parts[1] == "device":
            devices.append(parts[0])
    return devices


def any_contains(haystack: str, needles: Iterable[str]) -> bool:
    return any(n in haystack for n in needles)

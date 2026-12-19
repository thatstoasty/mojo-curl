#!/usr/bin/env python3
"""Run the tests under AddressSanitizer.

`asan` stops at the first use of freed, stack or out-of-bounds memory it sees. It checks the memory
Mojo code accesses, and what libcurl does through functions the sanitizer intercepts, such as `memcpy`
and `free`; libcurl itself is not instrumented.

`leaks` does the same, and also reports memory from Mojo or libcurl that is still allocated at exit with
nothing pointing to it. The macOS tool of that name is no replacement: it does not see what Mojo allocates.
Known leaks in system libraries are listed in `scripts/lsan.supp`.

Usage:
    pixi run asan [options] [path ...]
    pixi run leak_check [options] [path ...]

With no paths, checks every `test/test_*.mojo`. Exits non-zero if a test fails or a problem is found.
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MACOS = sys.platform == "darwin"
SUPPRESSIONS = ROOT / "scripts" / "lsan.supp"
ASAN_RUNTIME = "libclang_rt.asan_osx_dynamic.dylib"


def asan_flags() -> list[str]:
    """Flags for `mojo build` that turn on AddressSanitizer."""
    flags = ["--sanitize", "address"]
    if MACOS:
        # Mojo's code needs LLVM's runtime. Linking falls back to Xcode's, which is not compatible.
        lib = Path(os.environ.get("CONDA_PREFIX", "")) / "lib"
        if not (lib / ASAN_RUNTIME).is_file():
            raise SystemExit(f"error: {ASAN_RUNTIME} not found in {lib}; run this with `pixi run asan`")
        for arg in (str(lib / ASAN_RUNTIME), "-rpath", str(lib)):
            flags += ["-Xlinker", arg]
    return flags


def run(command: list[str], timeout: int, env: dict[str, str] | None = None) -> tuple[int, str]:
    """Run a command, and return its exit code and everything it printed."""
    try:
        done = subprocess.run(
            command,
            cwd=ROOT,
            env={**os.environ, **(env or {})},
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            errors="replace",
            timeout=timeout,
        )
    except subprocess.TimeoutExpired as e:
        output = e.stdout or b""
        return 1, (output.decode(errors="replace") if isinstance(output, bytes) else output) + f"\ntimed out after {timeout}s"
    return done.returncode, done.stdout


def check(mode: str, path: Path, args: argparse.Namespace, scratch: Path) -> tuple[bool, str, str]:
    """Build and run one test file. Returns whether it is clean, a one-line summary, and the output."""
    binary = scratch / path.stem
    report = scratch / f"{path.stem}.report"
    build = ["mojo", "build", *asan_flags()]
    for define in args.define or ["ASSERT=all"]:
        build += ["-D", define]
    code, output = run([*build, "-I", ".", "-I", "test", str(path), "-o", str(binary)], args.timeout)
    if code != 0:
        return False, "did not build", output

    env = {
        "ASAN_OPTIONS": f"detect_leaks={int(mode == 'leaks')}",
        "LSAN_OPTIONS": f"suppressions={SUPPRESSIONS}:print_suppressions=0",
    }
    code, output = run([str(binary), "--report", str(report)], args.timeout, env)
    binary.unlink()

    outcomes = [line.split("\t")[1] for line in report.read_text().splitlines()[1:]] if report.is_file() else []
    if "Sanitizer" in output and code != 0:
        return False, "has a memory problem", output
    if not outcomes:
        return False, "crashed, or wrote no test report", output
    if "fail" in outcomes:
        # The harness prints nothing when it writes a report.
        return False, f"{outcomes.count('fail')} of {len(outcomes)} tests failed", report.read_text() + output
    if code != 0:
        return False, f"exited with code {code}", output
    return True, f"{outcomes.count('pass')} tests, clean", output


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("mode", choices=["asan", "leaks"])
    parser.add_argument("paths", nargs="*", type=Path, help="test files (default: test/test_*.mojo)")
    parser.add_argument("-j", "--jobs", type=int, default=min(os.cpu_count() or 1, 4), help="files to check at once")
    parser.add_argument("-D", dest="define", action="append", help="define for mojo (default: ASSERT=all)")
    parser.add_argument("--timeout", type=int, default=600, help="seconds each step may take (default: %(default)s)")
    args = parser.parse_args()

    paths = [p.resolve() for p in args.paths] or sorted((ROOT / "test").glob("test_*.mojo"))
    if missing := [str(p) for p in paths if not p.is_file()]:
        parser.error(f"no such file: {', '.join(missing)}")

    failures = 0
    with tempfile.TemporaryDirectory(prefix="mojo-curl-memory-") as tmp:
        with ThreadPoolExecutor(max(1, args.jobs)) as pool:
            jobs = {pool.submit(check, args.mode, path, args, Path(tmp)): path for path in paths}
            for job in as_completed(jobs):
                ok, summary, output = job.result()
                print(f"{'ok  ' if ok else 'FAIL'}  {jobs[job].name}: {summary}", flush=True)
                if not ok:
                    failures += 1
                    print(output.rstrip(), flush=True)
    print(f"{args.mode}: {len(paths) - failures} of {len(paths)} files clean")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Check mojo_curl's C declarations against the real libcurl headers.

Modeled on the C ABI checks in the Mojo standard library
(`Mojo/stdlib/test/cabi_check`): a generated Mojo program prints C code built
from mojo_curl's own declarations, and a C compiler checks it against
`curl/curl.h`. Each check is a `_Static_assert`, so any mismatch fails compilation.

It checks:
- every integer constant in `mojo_curl/curl/*.mojo` (`CURLOPT_*`, `CURLE_*`,
  `CURLINFO_*`, ...) has the same value in the libcurl headers. Most of these are
  enum members in `curl.h`, not macros, so `#ifdef` cannot tell whether one exists.
  Instead a first compile collects the names the headers do not declare, which are
  reported as skipped (e.g. ones removed from or newer than the installed libcurl);
- the size of each mirrored C typedef (`curl_off_t`, `CURLcode`, ...);
- the size and alignment of each mirrored struct, and the offset and size of
  each of its fields, match the C struct.

The stdlib version also compiles runtime reporter functions that the Mojo test
calls, because under Bazel the generator may run on a different OS than the
target. Here the generator and the compiler run on the same host, so Mojo's
values can go straight into the `_Static_assert`s.

Usage:
    pixi run cabi_check
    python scripts/cabi_check.py --mojo "pixi run mojo" --cc clang --include /path/to/include

Exits non-zero if generation or compilation fails.
"""

from __future__ import annotations

import argparse
import os
import re
import shlex
import subprocess
import sys
import tempfile
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CURL_DIR = ROOT / "mojo_curl" / "curl"


@dataclass(frozen=True)
class Struct:
    """A Mojo struct that mirrors a C struct's layout."""

    mojo_name: str
    """The name imported from `mojo_curl.curl`."""
    c_type: str
    """The C type, as written in `sizeof(...)`."""
    mojo_type: str | None = None
    """The concrete Mojo type, if `mojo_name` takes parameters."""
    renames: dict[str, str] = field(default_factory=dict)
    """Mojo field name -> C field name, where mojo_curl uses a different name."""
    module: str | None = None
    """The module to import it from, if mojo_curl reuses a type from elsewhere."""
    bitfields: set[str] = field(default_factory=set)
    """Mojo fields that hold a C bitfield, which `offsetof` and `sizeof` cannot take."""


# Every struct in `mojo_curl/curl/` that mirrors a C struct's layout. Opaque handles
# (`CURL`, `CURLM`, `CURLSH`) are not listed: mojo_curl only uses them behind pointers.
STRUCTS = [
    # C declares this inline in `curl_fileinfo` as `struct { ... } strings`, so it has no name.
    Struct("_fileinfo_strings", "__typeof__(((struct curl_fileinfo *)0)->strings)"),
    Struct("curl_fileinfo", "struct curl_fileinfo", renames={"file_name": "filename"}),
    Struct("curl_blob", "struct curl_blob", mojo_type="curl_blob[origin=MutAnyOrigin]"),
    Struct("curl_slist", "struct curl_slist"),
    Struct("curl_cert_info", "struct curl_certinfo", renames={"cert_info": "certinfo"}),
    Struct("curl_tlssessioninfo", "struct curl_tlssessioninfo"),
    Struct("curl_certinfo", "struct curl_certinfo"),
    Struct(
        "curl_version_info_data",
        "struct curl_version_info_data",
        renames={"ca_info": "cainfo", "ca_path": "capath"},
    ),
    Struct("CURLMsg", "struct CURLMsg"),
    Struct(
        "curl_hstsentry",
        "struct curl_hstsentry",
        renames={"name_len": "namelen"},
        bitfields={"include_sub_domains"},
    ),
    Struct("curl_index", "struct curl_index"),
    Struct("curl_khkey", "struct curl_khkey", renames={"key_type": "keytype"}),
    Struct("curl_waitfd", "struct curl_waitfd"),
    # mojo_curl reuses the standard library's `struct sockaddr`, which `curl_sockaddr` embeds.
    Struct("sockaddr", "struct sockaddr", module="std.net._socket"),
    Struct("curl_sockaddr", "struct curl_sockaddr"),
    Struct("curl_header", "struct curl_header"),
]

# Mojo type alias -> C typedef, for scalar types mojo_curl declares itself.
TYPEDEFS = [
    ("curl_off_t", "curl_off_t"),
    ("curl_socket_t", "curl_socket_t"),
    ("time_t", "time_t"),
    ("CURLcode", "CURLcode"),
    ("CURLoption", "CURLoption"),
    ("CURLINFO", "CURLINFO"),
    ("CURLHcode", "CURLHcode"),
    ("CURLversion", "CURLversion"),
    ("CURLMcode", "CURLMcode"),
    ("CURLMoption", "CURLMoption"),
    ("CURLSHcode", "CURLSHcode"),
    ("CURLSHoption", "CURLSHoption"),
    ("CURLMSG", "CURLMSG"),
    ("curlfiletype", "curlfiletype"),
    ("curl_sslbackend", "curl_sslbackend"),
    ("curl_infotype", "curl_infotype"),
    ("curl_proxytype", "curl_proxytype"),
    ("curlsocktype", "curlsocktype"),
    ("CURLSTScode", "CURLSTScode"),
    ("curl_khtype", "enum curl_khtype"),
    ("curl_khstat", "enum curl_khstat"),
    ("curl_khmatch", "enum curl_khmatch"),
]

# Mojo constant -> C name, where mojo_curl spells a libcurl constant differently.
CONSTANT_RENAMES = {
    "CURLOPT_MAX_LIFETIME_CONN": "CURLOPT_MAXLIFETIME_CONN",
    "CURLOPT_PREREQ_DATA": "CURLOPT_PREREQDATA",
    "CURLOPT_PREREQ_FUNCTION": "CURLOPT_PREREQFUNCTION",
    "CURLOPT_SSH_HOST_KEY_DATA": "CURLOPT_SSH_HOSTKEYDATA",
    "CURLOPT_SSH_HOST_KEY_FUNCTION": "CURLOPT_SSH_HOSTKEYFUNCTION",
}

# "Newest value defined by this libcurl version" sentinels. They grow with each
# release, so comparing them would only check which libcurl happens to be installed.
VERSION_SENTINELS = {
    "CURLVERSION_NOW",
}

# Public `name: Type = value`, plus untyped integer literals such as `CURL_SOCKET_BAD = -1`.
# Untyped aliases of types (`comptime CURLcode = c_int`) do not match.
CONSTANT_PATTERN = re.compile(r"^comptime ([A-Za-z]\w*)\s*(?::\s*[\w\[\]]+\s*=|=\s*-?\d+\s*$)", re.MULTILINE)
STRUCT_PATTERN = re.compile(r"^struct (\w+)\b", re.MULTILINE)
TYPEDEF_PATTERN = re.compile(r"^comptime (\w+)\s*=", re.MULTILINE)
UNDECLARED_PATTERNS = [
    re.compile(r"use of undeclared identifier '(\w+)'"),  # clang
    # gcc quotes with ‘’ in a UTF-8 locale and '' in the C locale.
    re.compile(r"[‘'](\w+)[’'] undeclared"),
]
FIELD_PATTERN = re.compile(r"^CABI_FIELD\((.+), (\w+), (\d+), (\d+)\)$")
CONST_PATTERN = re.compile(r"^CABI_CONST\((\w+), ")

GENERATOR_HEADER = '''\
# Generated by scripts/cabi_check.py. Do not edit.
from std.sys import size_of, align_of
{imports}


def emit_struct[T: AnyType, c_type: StaticString]():
    comptime r = reflect[T]
    print("CABI_STRUCT(", c_type, ", ", size_of[T](), ", ", align_of[T](), ")", sep="")
    comptime names = r.field_names()
    comptime types = r.field_types()
    comptime for i in range(r.field_count()):
        comptime name = names[i]
        print("CABI_FIELD(", c_type, ", ", name, ", ", r.field_offset[index=i](), ", ", size_of[types[i]](), ")", sep="")


def main():
'''

C_PRELUDE = """\
#include <stddef.h>
#include <sys/types.h>
#include <sys/socket.h>
#include <curl/curl.h>
#define CABI_CONST(name, value) _Static_assert((unsigned long long)(long long)(name) == value##ULL, #name " is " #value " in mojo_curl");
#define CABI_TYPEDEF(type, size) _Static_assert(sizeof(type) == size, "sizeof(" #type ") is " #size " in mojo_curl");
#define CABI_STRUCT(type, size, align) \\
    _Static_assert(sizeof(type) == size, "sizeof(" #type ") is " #size " in mojo_curl"); \\
    _Static_assert(_Alignof(type) == align, "_Alignof(" #type ") is " #align " in mojo_curl");
#define CABI_FIELD(type, field, offset, size) \\
    _Static_assert(offsetof(type, field) == offset, "offsetof(" #type ", " #field ") is " #offset " in mojo_curl"); \\
    _Static_assert(sizeof(((type *)0)->field) == size, "sizeof(" #type "." #field ") is " #size " in mojo_curl");
"""


def _modules() -> list[Path]:
    return sorted(p for p in CURL_DIR.glob("*.mojo") if p.stem != "__init__")


def _definitions(pattern: re.Pattern[str]) -> dict[str, str]:
    """Map each name `pattern` matches in `mojo_curl/curl/*.mojo` to the module defining it."""
    found: dict[str, str] = {}
    for path in _modules():
        for name in pattern.findall(path.read_text()):
            if name in found and found[name] != path.stem:
                raise SystemExit(
                    f"error: {name} is defined in both mojo_curl.curl.{found[name]} and mojo_curl.curl.{path.stem}"
                )
            found[name] = path.stem
    return found


def constant_modules() -> dict[str, str]:
    """Map every checked constant to the `mojo_curl.curl` module that defines it."""
    return {n: m for n, m in sorted(_definitions(CONSTANT_PATTERN).items()) if n not in VERSION_SENTINELS}


def _require(pattern: re.Pattern[str], names: list[str], kind: str) -> dict[str, str]:
    defined = _definitions(pattern)
    missing = [n for n in names if n not in defined]
    if missing:
        raise SystemExit(f"error: {kind} not found in {CURL_DIR}: {', '.join(missing)}")
    return {n: defined[n] for n in names}


def struct_modules() -> dict[str, str]:
    """Map every struct in `STRUCTS` to the module to import it from."""
    found = _require(STRUCT_PATTERN, [s.mojo_name for s in STRUCTS if not s.module], "struct(s)")
    return {s.mojo_name: s.module or found[s.mojo_name] for s in STRUCTS}


def typedef_modules() -> dict[str, str]:
    """Map every alias in `TYPEDEFS` to the `mojo_curl.curl` module that defines it."""
    return _require(TYPEDEF_PATTERN, [m for m, _ in TYPEDEFS], "type alias(es)")


def import_lines(names: dict[str, str]) -> str:
    """One explicit import per module. Explicit names also cover `_`-prefixed ones, which `import *` skips."""
    by_module: dict[str, list[str]] = {}
    for name, module in names.items():
        by_module.setdefault(module, []).append(name)
    return "\n".join(
        f"from {m if '.' in m else 'mojo_curl.curl.' + m} import {', '.join(sorted(ns))}" for m, ns in sorted(by_module.items())
    )


def generator_source(constants: dict[str, str], structs: dict[str, str], typedefs: dict[str, str]) -> str:
    header = GENERATOR_HEADER.replace("{imports}", import_lines({**constants, **structs, **typedefs}))
    lines = [header]
    for name in constants:
        # Printed as the unsigned bit pattern, so negative and `unsigned long` values compare alike.
        c_name = CONSTANT_RENAMES.get(name, name)
        lines.append(f'    print("CABI_CONST({c_name}, ", UInt64(Int64({name})), ")", sep="")')
    for mojo_name, c_name in TYPEDEFS:
        lines.append(f'    print("CABI_TYPEDEF({c_name}, ", size_of[{mojo_name}](), ")", sep="")')
    for s in STRUCTS:
        lines.append(f'    emit_struct[{s.mojo_type or s.mojo_name}, "{s.c_type}"]()')
    return "\n".join(lines) + "\n"


def rename_fields(checks: str) -> str:
    """Rewrite Mojo field names to C ones where mojo_curl renamed a field, and drop bitfield checks."""
    renames = {s.c_type: s.renames for s in STRUCTS if s.renames}
    bitfields = {s.c_type: s.bitfields for s in STRUCTS if s.bitfields}
    out = []
    for line in checks.splitlines():
        m = FIELD_PATTERN.match(line)
        if m and m.group(2) in bitfields.get(m.group(1), set()):
            continue  # The struct's size and the next field's offset still pin its layout.
        if m and m.group(2) in renames.get(m.group(1), {}):
            line = f"CABI_FIELD({m.group(1)}, {renames[m.group(1)][m.group(2)]}, {m.group(3)}, {m.group(4)})"
        out.append(line)
    return "\n".join(out) + "\n"


def without_constants(checks: str, names: set[str]) -> str:
    """Drop the `CABI_CONST` checks for `names`."""
    return "".join(
        line + "\n"
        for line in checks.splitlines()
        if not ((m := CONST_PATTERN.match(line)) and m.group(1) in names)
    )


def default_include() -> str | None:
    prefix = os.environ.get("CONDA_PREFIX")
    return str(Path(prefix) / "include") if prefix else None


def compile_checks(cc: str, include: str, path: Path, checks: str) -> subprocess.CompletedProcess[str]:
    path.write_text(C_PRELUDE + checks)
    return subprocess.run(
        [
            cc,
            "-std=c11",
            "-fsyntax-only",
            # Report every error, so one pass finds every undeclared constant.
            "-ferror-limit=0" if "clang" in _cc_version(cc) else "-fmax-errors=0",
            # curl.h marks old options deprecated; mojo_curl still declares them.
            "-Wno-deprecated-declarations",
            "-I",
            include,
            str(path),
        ],
        capture_output=True,
        text=True,
        # Untranslated diagnostics, so the patterns above match.
        env={**os.environ, "LC_ALL": "C"},
    )


def _cc_version(cc: str) -> str:
    return subprocess.run([cc, "--version"], capture_output=True, text=True).stdout.lower()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--mojo", default="mojo", help="Command used to run Mojo (default: %(default)s)")
    parser.add_argument("--cc", default=os.environ.get("CC", "cc"), help="C compiler (default: $CC or cc)")
    parser.add_argument("--include", default=default_include(), help="Directory containing curl/curl.h")
    parser.add_argument("--keep", action="store_true", help="Print the generated files' directory and keep it")
    args = parser.parse_args()

    header = Path(args.include or "") / "curl" / "curl.h"
    if not args.include or not header.is_file():
        print(f"error: curl/curl.h not found in {args.include!r}; pass --include or run through pixi", file=sys.stderr)
        return 2

    constants = constant_modules()
    structs = struct_modules()
    typedefs = typedef_modules()
    tmp = Path(tempfile.mkdtemp(prefix="mojo-curl-cabi-"))
    gen_mojo = tmp / "cabi_gen.mojo"
    gen_c = tmp / "cabi_check.c"
    gen_mojo.write_text(generator_source(constants, structs, typedefs))

    run = subprocess.run(
        [*shlex.split(args.mojo), "run", "-I", str(ROOT), str(gen_mojo)],
        capture_output=True,
        text=True,
    )
    if run.returncode != 0:
        print(run.stdout + run.stderr, file=sys.stderr)
        print(f"error: generating the C checks failed (generator kept at {gen_mojo})", file=sys.stderr)
        return 1
    checks = rename_fields(run.stdout)

    # First pass: find the constants these headers do not declare, then check without them.
    first = compile_checks(args.cc, args.include, gen_c, checks)
    c_names = {CONSTANT_RENAMES.get(n, n): n for n in constants}
    undeclared = {name for p in UNDECLARED_PATTERNS for name in p.findall(first.stderr)} & set(c_names)
    checks = without_constants(checks, undeclared)
    skipped = sorted(c_names[n] for n in undeclared)
    compile_ = compile_checks(args.cc, args.include, gen_c, checks)
    errors = [line for line in compile_.stderr.splitlines() if "error:" in line]

    const_checks = len(constants) - len(skipped)
    struct_checks = 2 * checks.count("CABI_STRUCT(") + 2 * checks.count("CABI_FIELD(")
    print(f"mojo_curl C ABI check against {header}")
    print(
        f"  constants: {const_checks} checked, {len(skipped)} skipped, {len(VERSION_SENTINELS)} version sentinels ignored"
    )
    print(f"  typedefs:  {len(TYPEDEFS)} checked")
    print(f"  structs:   {len(STRUCTS)} checked ({struct_checks} size/alignment/offset assertions)")
    for name in skipped:
        print(f"  skipped: {name} is not declared by these libcurl headers")

    if compile_.returncode != 0:
        for line in errors or compile_.stderr.splitlines():
            print(f"  FAIL: {line.split('error: ', 1)[-1]}")
        print(
            f"error: {len(errors)} mismatch(es) between mojo_curl and the libcurl headers (generated C: {gen_c})",
            file=sys.stderr,
        )
        return 1

    print(f"  ok: {const_checks + len(TYPEDEFS) + struct_checks} static assertions passed")
    if args.keep:
        print(f"  generated files: {tmp}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

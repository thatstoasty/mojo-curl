#!/usr/bin/env python3
"""Report which libcurl options and info codes have an `Easy` method.

It reads `curl/curl.h` for every option (`CURLOPT(...)` and
`CURLOPTDEPRECATED(...)`), every info code (the `CURLINFO` enum) and the
`#define` aliases between them. It maps each `Option.*` and `Info.*` name in
mojo_curl back to its C name, and counts an option or info code as covered when
an `Easy` method names it, other than the generic `set_option`,
`set_callback` and `get_info*` methods.

It reports:
- how many non-deprecated options and info codes are covered;
- how many options and info codes are left out on purpose (`NOT_WRAPPED`,
  `NOT_WRAPPED_INFOS`), and with
  `--missing`, why;
- with `--missing`, the ones that are not covered, grouped by option type;
- options and info codes with no `Option` or `Info` constant at all;
- deprecated options and info codes mojo-curl still declares, in
  `mojo_curl/curl/types.mojo`, `Option` or `Info`, which should not happen;
- `Option.*` and `Info.*` references in `Easy` that `curl.h` does not declare.

Usage:
    pixi run option_coverage
    python scripts/option_coverage.py --include /path/to/include --missing
    python scripts/option_coverage.py --json coverage.json

Exits non-zero if mojo-curl declares a deprecated name or references an unknown one.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACKAGE = ROOT / "mojo_curl"

# `Easy` methods that take any option or info code, so naming one there is not coverage.
GENERIC_METHODS = {
    "set_option",
    "set_callback",
    "_set_list",
    "get_info",
    "get_info_long",
    "get_info_off_t",
    "get_info_float",
    "get_info_ptr",
    "get_info_curl_slist",
}

# Options `Easy` deliberately has no method for, and why. They are not counted as missing.
NOT_WRAPPED = {
    "CURLOPT_CONNECTTIMEOUT": "`connect_timeout` sets CURLOPT_CONNECTTIMEOUT_MS",
    "CURLOPT_TIMEOUT": "`timeout` sets CURLOPT_TIMEOUT_MS",
    "CURLOPT_INFILESIZE": "`read_file_size` sets CURLOPT_INFILESIZE_LARGE",
    "CURLOPT_MAXFILESIZE": "`max_file_size` sets CURLOPT_MAXFILESIZE_LARGE",
    "CURLOPT_RESUME_FROM": "`resume_from` sets CURLOPT_RESUME_FROM_LARGE",
    "CURLOPT_TIMEVALUE": "`time_value` sets CURLOPT_TIMEVALUE_LARGE",
    "CURLOPT_USERPWD": "`username` and `password` set the same thing",
    "CURLOPT_PROXYUSERPWD": "`proxy_username` and `proxy_password` set the same thing",
    "CURLOPT_ERRORBUFFER": "every handle sets it; its text is in `CurlError.detail`",
    "CURLOPT_STDERR": "`debug_function` receives the same output",
    "CURLOPT_PRIVATE": "only useful with the multi interface, which mojo-curl does not wrap yet",
}
# Info codes `Easy` deliberately has no method for, and why.
NOT_WRAPPED_INFOS = {
    "CURLINFO_FILETIME": "`file_time` reads CURLINFO_FILETIME_T",
    "CURLINFO_PRIVATE": "only useful with the multi interface, like CURLOPT_PRIVATE",
}


def default_include() -> str | None:
    prefix = os.environ.get("CONDA_PREFIX")
    return str(Path(prefix) / "include") if prefix else None


def parse_header(header: str) -> tuple[dict[str, dict], dict[str, dict], dict[str, str]]:
    """Return the options, the info codes and the `#define` aliases that `curl.h` declares."""
    options: dict[str, dict] = {}
    for m in re.finditer(r"CURLOPT\(\s*(CURLOPT_\w+)\s*,\s*CURLOPTTYPE_(\w+)\s*,\s*(\d+)\s*\)", header):
        options[m.group(1)] = {"type": m.group(2), "number": int(m.group(3)), "deprecated": None}
    for m in re.finditer(
        r"CURLOPTDEPRECATED\(\s*(CURLOPT_\w+)\s*,\s*CURLOPTTYPE_(\w+)\s*,\s*(\d+)\s*,\s*(\d+\.\d+\.\d+)",
        header,
    ):
        options[m.group(1)] = {"type": m.group(2), "number": int(m.group(3)), "deprecated": m.group(4)}

    infos: dict[str, dict] = {}
    enum = re.search(r"typedef enum \{\s*CURLINFO_NONE.*?\} CURLINFO;", header, re.S)
    if not enum:
        raise SystemExit("error: the CURLINFO enum was not found in curl.h")
    # A deprecated entry puts `= CURLINFO_... + n` on the next line, so match across lines.
    body = re.sub(r"/\*.*?\*/", "", enum.group(0), flags=re.S)
    for entry in re.finditer(
        r"(CURLINFO_\w+)\s+(?:CURL_DEPRECATED\(([\d.]+)[^)]*\)\s*)?=\s*CURLINFO_(\w+)\s*\+\s*(\d+)", body
    ):
        m = entry
        if m and m.group(1) != "CURLINFO_LASTONE":
            infos[m.group(1)] = {"type": m.group(3), "number": int(m.group(4)), "deprecated": m.group(2)}

    aliases = dict(
        re.findall(r"^#define ((?:CURLOPT|CURLINFO)_\w+)\s+((?:CURLOPT|CURLINFO)_\w+)\s*(?:/\*.*)?$", header, re.M)
    )
    return options, infos, aliases


def canonical(name: str, aliases: dict[str, str]) -> str:
    while name in aliases:
        name = aliases[name]
    return name


def easy_references() -> tuple[dict[str, set[str]], dict[str, set[str]]]:
    """Map each `Option.*` and `Info.*` name used in `Easy` to the methods that use it."""
    source = (PACKAGE / "easy.mojo").read_text()
    # Only `Easy`'s own methods count, not helpers such as `_OwnedLists.replace` that name options too.
    start = source.find("\nstruct Easy(")
    if start < 0:
        raise SystemExit("error: struct Easy not found in mojo_curl/easy.mojo")
    end = re.search(r"\n(?:struct|def|@)", source[start + 1 :])
    source = source[start : start + 1 + end.start()] if end else source[start:]
    options: dict[str, set[str]] = {}
    infos: dict[str, set[str]] = {}
    for body in re.split(r"\n    def ", source)[1:]:
        method = re.match(r"\w+", body).group(0)
        for name in re.findall(r"\bOption\.(\w+)", body):
            options.setdefault(name, set()).add(method)
        for name in re.findall(r"\bInfo\.(\w+)", body):
            infos.setdefault(name, set()).add(method)
    return options, infos


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--include", default=default_include(), help="Directory containing curl/curl.h")
    parser.add_argument("--missing", action="store_true", help="List the options and info codes with no method")
    parser.add_argument("--json", metavar="PATH", help="Also write the full report to PATH as JSON")
    args = parser.parse_args()

    header_path = Path(args.include or "") / "curl" / "curl.h"
    if not args.include or not header_path.is_file():
        print(f"error: curl/curl.h not found in {args.include!r}; pass --include or run through pixi", file=sys.stderr)
        return 2
    options, infos, aliases = parse_header(header_path.read_text())

    # `Option.NAME` / `Info.NAME` -> canonical C name.
    option_names = {
        k: canonical(v, aliases)
        for k, v in re.findall(r"comptime (\w+): Self = (CURLOPT_\w+)", (PACKAGE / "option.mojo").read_text())
    }
    info_names = {
        k: canonical(v, aliases)
        for k, v in re.findall(r"comptime (\w+) = Self\((CURLINFO_\w+)\)", (PACKAGE / "info.mojo").read_text())
    }
    used_options, used_infos = easy_references()

    def covered_by(used: dict[str, set[str]], names: dict[str, str]) -> dict[str, set[str]]:
        result: dict[str, set[str]] = {}
        for name, methods in used.items():
            c_name = names.get(name)
            if c_name and methods - GENERIC_METHODS:
                result.setdefault(c_name, set()).update(methods - GENERIC_METHODS)
        return result

    covered_options = covered_by(used_options, option_names)
    covered_infos = covered_by(used_infos, info_names)

    current_options = {k: v for k, v in options.items() if not v["deprecated"]}
    current_infos = {k: v for k, v in infos.items() if not v["deprecated"]}
    not_wrapped = {k: v for k, v in sorted(NOT_WRAPPED.items()) if k in current_options and k not in covered_options}
    missing_options = {
        k: v for k, v in sorted(current_options.items()) if k not in covered_options and k not in not_wrapped
    }
    not_wrapped_infos = {
        k: v for k, v in sorted(NOT_WRAPPED_INFOS.items()) if k in current_infos and k not in covered_infos
    }
    missing_infos = {
        k: v for k, v in sorted(current_infos.items()) if k not in covered_infos and k not in not_wrapped_infos
    }

    declared_c = set(re.findall(r"^comptime ((?:CURLOPT|CURLINFO)_\w+)\b", (PACKAGE / "curl" / "types.mojo").read_text(), re.M))
    deprecated = {k for k, v in {**options, **infos}.items() if v["deprecated"]}
    deprecated_declared = sorted(
        (deprecated & declared_c)
        | {f"Option.{k}" for k, v in option_names.items() if v in deprecated}
        | {f"Info.{k}" for k, v in info_names.items() if v in deprecated}
    )
    unknown = sorted(
        {f"Option.{k}" for k in used_options if k not in option_names}
        | {f"Info.{k}" for k in used_infos if k not in info_names}
    )
    no_option_constant = sorted(set(current_options) - set(option_names.values()))
    no_info_constant = sorted(set(current_infos) - set(info_names.values()))

    version = re.search(r'#define LIBCURL_VERSION "([^"]+)"', (header_path.parent / "curlver.h").read_text())
    print(f"libcurl {version.group(1) if version else '?'} headers: {header_path}")
    print(
        f"  options:    {len(current_options) - len(missing_options) - len(not_wrapped)}/{len(current_options)}"
        f" have an Easy method, {len(not_wrapped)} left out on purpose"
    )
    print(
        f"  info codes: {len(current_infos) - len(missing_infos) - len(not_wrapped_infos)}/{len(current_infos)}"
        f" have an Easy method, {len(not_wrapped_infos)} left out on purpose"
    )
    print(f"  deprecated in curl.h, not counted: {len(options) - len(current_options)} options, "
          f"{len(infos) - len(current_infos)} info codes")

    if args.missing:
        print(f"\nOptions left out on purpose ({len(not_wrapped)}):")
        for name, why in not_wrapped.items():
            print(f"  {name}: {why}")
        by_type: dict[str, list[str]] = {}
        for name, v in missing_options.items():
            by_type.setdefault(v["type"], []).append(name)
        for type_name, names in sorted(by_type.items()):
            print(f"\nOptions with no method, CURLOPTTYPE_{type_name} ({len(names)}):")
            for name in names:
                print(f"  {name}")
        print(f"\nInfo codes left out on purpose ({len(not_wrapped_infos)}):")
        for name, why in not_wrapped_infos.items():
            print(f"  {name}: {why}")
        print(f"\nInfo codes with no method ({len(missing_infos)}):")
        for name, v in missing_infos.items():
            print(f"  {name} ({v['type']})")

    problems = 0
    for title, names in [
        ("Options with no Option constant", no_option_constant),
        ("Info codes with no Info constant", no_info_constant),
    ]:
        if names:
            print(f"\n{title} ({len(names)}):")
            for name in names:
                print(f"  {name}")
    for title, names in [
        ("error: deprecated names mojo-curl still declares", deprecated_declared),
        ("error: names Easy uses that curl.h does not declare", unknown),
    ]:
        if names:
            problems += len(names)
            print(f"\n{title} ({len(names)}):")
            for name in names:
                print(f"  {name}")

    if args.json:
        Path(args.json).write_text(
            json.dumps(
                {
                    "libcurl": version.group(1) if version else None,
                    "missing_options": missing_options,
                    "not_wrapped_options": not_wrapped,
                    "not_wrapped_infos": not_wrapped_infos,
                    "missing_infos": missing_infos,
                    "covered_options": {k: sorted(v) for k, v in sorted(covered_options.items())},
                    "covered_infos": {k: sorted(v) for k, v in sorted(covered_infos.items())},
                    "no_option_constant": no_option_constant,
                    "no_info_constant": no_info_constant,
                    "deprecated_declared": deprecated_declared,
                    "unknown_references": unknown,
                },
                indent=2,
            )
            + "\n"
        )
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())

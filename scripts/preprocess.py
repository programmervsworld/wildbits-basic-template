"""Expand BASIC preprocessing directives and add line numbers."""

import argparse
from pathlib import Path
import re
import sys


class PreprocessError(Exception):
    pass


class Preprocessor:
    def __init__(self):
        self.defines = {}
        self.dependencies = set()
        self.include_stack = []

    def read_file(self, path):
        path = path.resolve()
        if path in self.include_stack:
            chain = " -> ".join(str(p) for p in self.include_stack + [path])
            raise PreprocessError(f"include cycle: {chain}")
        self.include_stack.append(path)
        try:
            with path.open(encoding="utf-8") as source:
                self.dependencies.add(path)
                yield from self.read_lines(source, path.parent, str(path))
        except (OSError, UnicodeError) as error:
            raise PreprocessError(f"cannot read {path}: {error}") from error
        finally:
            self.include_stack.pop()

    def read_lines(self, source, base_dir, source_name):
        for source_line, text in enumerate(source, 1):
            text = text.strip()
            if re.match(r"^#include(?:\s|$)", text, re.IGNORECASE):
                include = re.fullmatch(
                    r'#include\s+(?:<([^<>]+)>|"([^"]+)"|([^<"\s]\S*))',
                    text,
                    re.IGNORECASE,
                )
                location = f"{source_name}:{source_line}"
                if not include:
                    raise PreprocessError(f"{location}: expected #INCLUDE <relativepath>")
                path = Path(next(value for value in include.groups() if value is not None))
                if path.is_absolute():
                    raise PreprocessError(f"{location}: include path must be relative")
                try:
                    yield from self.read_file(base_dir / path)
                except PreprocessError as error:
                    raise PreprocessError(f"{location}: {error}") from error
                continue
            if text.lower().startswith("#define"):
                define = re.match(r"^#define\s+(\S+)\s+(.+)$", text, re.IGNORECASE)
                if define:
                    self.defines[define.group(1)] = define.group(2)
                continue
            for name, value in self.defines.items():
                text = re.sub(
                    r"(?<![A-Za-z0-9_$]){0}(?![A-Za-z0-9_$])".format(re.escape(name)),
                    lambda match: value,
                    text,
                )
            yield text


def make_escape(path):
    return (str(path).replace("\\", "\\\\").replace("$", "$$")
            .replace("#", "\\#").replace(" ", "\\ ").replace("\t", "\\\t")
            .replace(":", "\\:"))


def write_dependencies(path, target, dependencies):
    dependencies = sorted(dependencies)
    prerequisites = " ".join(make_escape(dependency) for dependency in dependencies)
    rules = [f"{make_escape(target)}: {prerequisites}\n"]
    # Empty rules let Make rebuild after an include is removed or renamed.
    rules.extend(f"{make_escape(dependency)}:\n" for dependency in dependencies)
    path.write_text("".join(rules), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", nargs="?", type=Path,
                        help="BASIC source file (default: stdin; includes relative to cwd)")
    parser.add_argument("--depfile", type=Path, help="write include dependencies for Make")
    parser.add_argument("--target", help="Make target to use in --depfile")
    args = parser.parse_args()
    if (args.depfile is None) != (args.target is None):
        parser.error("--depfile and --target must be used together")

    preprocessor = Preprocessor()
    try:
        if args.source is not None:
            lines = list(preprocessor.read_file(args.source))
        else:
            lines = list(preprocessor.read_lines(sys.stdin, Path.cwd(), "<stdin>"))
        if args.depfile is not None:
            write_dependencies(args.depfile, args.target, preprocessor.dependencies)
    except (PreprocessError, OSError, UnicodeError) as error:
        print(f"{parser.prog}: error: {error}", file=sys.stderr)
        return 1

    for number, text in enumerate(lines):
        print(f"{1000 + number * 10} {text}")
    print(chr(255) * 4)
    return 0


if __name__ == "__main__":
    sys.exit(main())

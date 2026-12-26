import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time
import unittest


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "scripts" / "preprocess.py"
TERMINATOR = "ÿÿÿÿ\n"


class PreprocessorTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.directory = Path(self.temporary.name)

    def write(self, name, text):
        path = self.directory / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def run_script(self, *args, stdin=None):
        return subprocess.run(
            [sys.executable, str(SCRIPT), *map(str, args)],
            input=stdin, cwd=self.directory, capture_output=True,
            text=True, encoding="utf-8",
        )

    def assert_output(self, result, expected):
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stderr, "")
        self.assertEqual(result.stdout, expected + TERMINATOR)

    def test_existing_stdin_macros_numbering_and_terminator(self):
        self.assert_output(self.run_script(stdin=(
            '#define SPEED 4\n  print SPEED, SPEEDY, _SPEED, SPEED$, SPEED1\n'
            '\nend\n'
        )), '1000 print 4, SPEEDY, _SPEED, SPEED$, SPEED1\n1010 \n1020 end\n')

    def test_nested_includes_resolve_from_each_source_and_share_macros(self):
        source = self.write("src/game.bas", (
            '#define SPEED 4\nprint SPEED\n#INCLUDE <parts/player.bas>\n'
            'print LIVES\nend\n'
        ))
        self.write("src/parts/player.bas", (
            'print SPEED\n#InClUdE <../common/constants.bas>\nprint LIVES\n'
        ))
        self.write("src/common/constants.bas", '#DEFINE LIVES 3\nprint LIVES')
        self.assert_output(self.run_script(source), (
            '1000 print 4\n1010 print 4\n1020 print 3\n1030 print 3\n'
            '1040 print 3\n1050 end\n'
        ))

    def test_stdin_includes_resolve_from_working_directory(self):
        self.write("part.bas", 'print "included"')
        self.assert_output(self.run_script(stdin='#include <part.bas>\nend'),
                           '1000 print "included"\n1010 end\n')

    def test_bare_and_quoted_paths_and_repeated_includes(self):
        source = self.write("game.bas", (
            '#include part.bas\n#include "with spaces.bas"\n#include <part.bas>\n'
        ))
        self.write("part.bas", 'print 1')
        self.write("with spaces.bas", 'print 2')
        self.assert_output(self.run_script(source),
                           '1000 print 1\n1010 print 2\n1020 print 1\n')

    def test_included_redefinitions_apply_in_source_order(self):
        source = self.write("game.bas", (
            '#define VALUE 1\nprint VALUE\n#include <part.bas>\nprint VALUE\n'
        ))
        self.write("part.bas", '#define VALUE 2\nprint VALUE')
        self.assert_output(self.run_script(source),
                           '1000 print 1\n1010 print 2\n1020 print 2\n')

    def test_empty_includes_do_not_consume_line_numbers(self):
        source = self.write("game.bas", '#include <empty.bas>\nend')
        self.write("empty.bas", "")
        self.assert_output(self.run_script(source), '1000 end\n')

    def test_missing_nested_include_reports_location_without_partial_output(self):
        source = self.write("game.bas", 'print 1\n#include <part.bas>')
        self.write("part.bas", '#include <missing.bas>')
        result = self.run_script(source)
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")
        self.assertIn("game.bas:2", result.stderr)
        self.assertIn("part.bas:1", result.stderr)
        self.assertIn("missing.bas", result.stderr)
        self.assertNotIn("Traceback", result.stderr)

    def test_direct_and_indirect_cycles(self):
        source = self.write("game.bas", '#include <parts/part.bas>')
        part = self.write("parts/part.bas", '#include <../game.bas>')
        for contents in ('#include <part.bas>', '#include <../game.bas>'):
            with self.subTest(contents=contents):
                part.write_text(contents, encoding="utf-8")
                result = self.run_script(source)
                self.assertEqual(result.returncode, 1)
                self.assertEqual(result.stdout, "")
                self.assertIn("include cycle", result.stderr)
                self.assertNotIn("Traceback", result.stderr)

    def test_malformed_include_is_rejected(self):
        for directive in ('#include', '#include <>', '#include ""',
                          '#include <part.bas', '#include "part.bas',
                          '#include <part.bas> trailing'):
            with self.subTest(directive=directive):
                result = self.run_script(stdin=directive)
                self.assertEqual(result.returncode, 1)
                self.assertEqual(result.stdout, "")
                self.assertIn("<stdin>:1: expected #INCLUDE", result.stderr)

    def test_absolute_include_is_rejected(self):
        part = self.write("part.bas", 'print 1')
        result = self.run_script(stdin=f'#include <{part}>')
        self.assertEqual(result.returncode, 1)
        self.assertIn("include path must be relative", result.stderr)

    def test_missing_source_is_rejected(self):
        result = self.run_script("missing.bas")
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")
        self.assertIn("cannot read", result.stderr)

    @unittest.skipUnless(shutil.which("make"), "requires Make")
    def test_make_rebuilds_changed_nested_includes_and_handles_removed_includes(self):
        source = self.write("src/game.bas", '#include <parts/part.bas>\nend')
        part = self.write("src/parts/part.bas", '#include <../name #$:.bas>')
        included = self.write("src/name #$:.bas", 'print 1')
        output = self.directory / "build" / "mybasicgame.bas"

        def make():
            return subprocess.run(
                ["make", "-f", str(ROOT / "Makefile"),
                 f"SRCDIR={self.directory / 'src'}", f"BLDDIR={output.parent}",
                 f"SCRDIR={ROOT / 'scripts'}", "PROJECT=mybasicgame"],
                cwd=self.directory, capture_output=True, text=True,
            )

        result = make()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(output.read_text(), '1000 print 1\n1010 end\n' + TERMINATOR)
        timestamp = output.stat().st_mtime_ns
        result = make()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(output.stat().st_mtime_ns, timestamp)

        included.write_text('print 2', encoding="utf-8")
        os.utime(output, (time.time() - 10, time.time() - 10))
        result = make()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(output.read_text(), '1000 print 2\n1010 end\n' + TERMINATOR)

        source.write_text('end', encoding="utf-8")
        part.unlink()
        included.unlink()
        os.utime(output, (time.time() - 10, time.time() - 10))
        result = make()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(output.read_text(), '1000 end\n' + TERMINATOR)

        source.write_text('#include <missing.bas>', encoding="utf-8")
        os.utime(output, (time.time() - 10, time.time() - 10))
        result = make()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("missing.bas", result.stderr)
        self.assertFalse(output.exists())


if __name__ == "__main__":
    unittest.main()

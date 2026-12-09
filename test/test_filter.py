"""Unit tests for share/filters/mmath_filter (completion logic).

Run: python3 -m unittest discover -s test     (from the repository root)
They need neither rlwrap nor Mathematica.
"""

import importlib.machinery
import importlib.util
import os
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
FILTER = os.path.join(HERE, "..", "share", "filters", "mmath_filter")

loader = importlib.machinery.SourceFileLoader("mmath_filter", FILTER)
spec = importlib.util.spec_from_loader("mmath_filter", loader)
mf = importlib.util.module_from_spec(spec)
loader.exec_module(mf)


class TestScan(unittest.TestCase):
    def test_code(self):
        self.assertEqual(mf.scan("Plot[Sin[x], {x, 0, 1}]"), "code")

    def test_open_string(self):
        self.assertEqual(mf.scan('Import["data/fi'), "string")

    def test_closed_string(self):
        self.assertEqual(mf.scan('f["a", "b"] + Pl'), "code")

    def test_escaped_quote(self):
        self.assertEqual(mf.scan(r'Print["say \"hi'), "string")
        self.assertEqual(mf.scan(r'Print["say \"hi\""] + x'), "code")

    def test_comment(self):
        self.assertEqual(mf.scan("x (* note Pl"), "comment")
        self.assertEqual(mf.scan("x (* note *) Pl"), "code")

    def test_nested_comment(self):
        self.assertEqual(mf.scan("(* a (* b *) c"), "comment")
        self.assertEqual(mf.scan("(* a (* b *) c *) d"), "code")

    def test_comment_marker_in_string(self):
        self.assertEqual(mf.scan('"(*" x'), "code")


class TestTextBeforeCursor(unittest.TestCase):
    def test_cursor_at_end(self):
        self.assertEqual(mf.text_before_cursor("x//Simp", "Simp"), "x//Simp")

    def test_cursor_in_middle(self):
        self.assertEqual(mf.text_before_cursor("Ploxx", "Plo"), "Plo")

    def test_empty_prefix(self):
        self.assertEqual(mf.text_before_cursor("f[", ""), "f[")


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        d = self.tmp.name
        self.data = os.path.join(d, "data")
        os.mkdir(self.data)
        with open(os.path.join(self.data, "symbols.txt"), "w") as f:
            f.write("# header line\nPlot\nPlot3D\nPlotRange\nSimplify\n"
                    "$Version\n$VersionNumber\nDeveloper`ToPackedArray\n"
                    "Developer`PackedArrayQ\n")
        with open(os.path.join(self.data, "named_chars.txt"), "w") as f:
            f.write("# header\nAlpha\nAleph\nCapitalAlpha\nAE\n")
        self.work = os.path.join(d, "work")
        os.makedirs(os.path.join(self.work, "data", "sub"))
        for name in ("data/file1.csv", "data/file2.csv", "data/my-file.txt",
                     "data/.hidden", 'odd"name.m'):
            open(os.path.join(self.work, name), "w").close()
        self.session = os.path.join(d, "names")
        with open(self.session, "w") as f:
            f.write("myVariable\nmyFunction\nPlotHelper\n")

    def tearDown(self):
        self.tmp.cleanup()

    def completer(self, what=("symbols", "files", "session")):
        return mf.Completer(self.data, self.session, list(what),
                            lambda: self.work)


class TestComplete(Base):
    def test_symbols(self):
        c = self.completer()
        self.assertEqual(c.complete("Plot", "Plot"),
                         ["Plot", "Plot3D", "PlotHelper", "PlotRange"])

    def test_after_postfix_operator(self):
        c = self.completer()
        self.assertEqual(c.complete("x//Simp", "Simp"), ["Simplify"])

    def test_dollar_names(self):
        c = self.completer()
        self.assertEqual(c.complete("x = $Vers", "$Vers"),
                         ["$Version", "$VersionNumber"])

    def test_named_characters_not_offered_as_symbols(self):
        c = self.completer()
        self.assertEqual(c.complete("Alph", "Alph"), [])

    def test_named_characters(self):
        c = self.completer()
        self.assertEqual(c.complete(r"x + \[Al", "Al"), ["Aleph", "Alpha"])

    def test_single_named_character_gets_bracket(self):
        c = self.completer()
        self.assertEqual(c.complete(r"\[Alp", "Alp"), ["Alpha]"])

    def test_session_names(self):
        c = self.completer()
        self.assertEqual(c.complete("myF", "myF"), ["myFunction"])

    def test_session_names_reread_when_changed(self):
        c = self.completer()
        self.assertEqual(c.complete("newN", "newN"), [])
        with open(self.session, "a") as f:
            f.write("newName\n")
        self.assertEqual(c.complete("newN", "newN"), ["newName"])

    def test_context_names(self):
        c = self.completer()
        self.assertIn("Developer`", c.complete("Dev", "Dev"))
        self.assertEqual(c.complete("Developer`ToP", "Developer`ToP"),
                         ["Developer`ToPackedArray"])
        self.assertEqual(c.complete("Global`myV", "Global`myV"),
                         ["Global`myVariable"])
        self.assertEqual(c.complete("System`Simp", "System`Simp"),
                         ["System`Simplify"])

    def test_qualified_names_not_offered_unqualified(self):
        c = self.completer()
        self.assertNotIn("Developer`ToPackedArray", c.complete("D", "D"))

    def test_empty_prefix_in_code(self):
        c = self.completer()
        self.assertEqual(c.complete("f[", ""), [])

    def test_comment(self):
        c = self.completer()
        self.assertEqual(c.complete("x (* Plo", "Plo"), [])

    def test_files_in_string(self):
        c = self.completer()
        self.assertEqual(c.complete('Import["data/fi', "data/fi"),
                         ["data/file1.csv", "data/file2.csv"])

    def test_directory_gets_slash(self):
        c = self.completer()
        self.assertEqual(c.complete('Import["da', "da"), ["data/"])
        self.assertEqual(c.complete('Get["data/s', "data/s"), ["data/sub/"])

    def test_file_name_with_break_characters(self):
        c = self.completer()
        self.assertEqual(c.complete('Import["data/my-', "data/my-"),
                         ["data/my-file.txt"])

    def test_hidden_files(self):
        c = self.completer()
        self.assertEqual(c.complete('Import["data/', "data/"),
                         ["data/file1.csv", "data/file2.csv",
                          "data/my-file.txt", "data/sub/"])
        self.assertEqual(c.complete('Import["data/.', "data/."),
                         ["data/.hidden"])

    def test_quote_in_file_name_is_escaped(self):
        c = self.completer()
        self.assertEqual(c.complete('Get["odd', "odd"), ['odd\\"name.m'])

    def test_no_symbols_in_strings(self):
        c = self.completer()
        self.assertEqual(c.complete('Print["Plo', "Plo"), [])

    def test_absolute_path(self):
        c = self.completer()
        prefix = os.path.join(self.work, "data", "file1")
        self.assertEqual(c.complete('Import["' + prefix, prefix),
                         [prefix + ".csv"])

    def test_home_directory(self):
        c = self.completer()
        self.assertEqual(c.complete('Import["~', "~"), ["~/"])


class TestOptions(Base):
    def test_no_files(self):
        c = self.completer(("symbols", "session"))
        self.assertEqual(c.complete('Import["data/fi', "data/fi"), [])
        self.assertEqual(c.complete("Simp", "Simp"), ["Simplify"])

    def test_no_symbols(self):
        c = self.completer(("files", "session"))
        self.assertEqual(c.complete("Plot", "Plot"), ["PlotHelper"])
        self.assertEqual(c.complete(r"\[Alp", "Alp"), [])

    def test_no_session(self):
        c = self.completer(("symbols", "files"))
        self.assertEqual(c.complete("myF", "myF"), [])

    def test_missing_session_file(self):
        os.remove(self.session)
        c = self.completer()
        self.assertEqual(c.complete("Simp", "Simp"), ["Simplify"])

    def test_missing_data_dir(self):
        c = mf.Completer("/nonexistent", None, ["symbols", "files"],
                         lambda: self.work)
        self.assertEqual(c.complete("Plot", "Plot"), [])


if __name__ == "__main__":
    unittest.main()

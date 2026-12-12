"""Unit tests for share/filters/mmath_filter (completion logic).

Run: python3 -m unittest discover -s test     (from the repository root)
They need neither rlwrap nor Mathematica.
"""

import importlib.machinery
import importlib.util
import os
import re
import tempfile
import threading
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


# --- Color -----------------------------------------------------------------

ESC = re.compile(r"\x1b\[[0-9;]*m")


def strip(text):
    return ESC.sub("", text)


def tags(text):
    """Show colors as <sgr>...</>, for readable comparisons."""
    return re.sub(r"\x1b\[([0-9;]*)m",
                  lambda m: "</>" if m.group(1) == "0" else "<%s>" % m.group(1),
                  text)


BUILTINS = {"Plot", "Sin", "Pi", "All", "PlotRange", "Print", "$Version",
            "Sqrt", "ComplexInfinity", "MatrixForm", "System`Plot",
            "Developer`ToPackedArray"}

# Kernel output captured from Mathematica 15.0.1 with -rawterm (after the
# echoed input line).
SAMPLES = {
    "message": '\r\n                                 1\r\n'
               'Power::infy: Infinite expression - encountered.\r\n'
               '                                 0\r\n\r\n'
               'Out[1]= ComplexInfinity\r\n\r\n',
    "print and 2D": 'If All Sin\r\n\r\n         3\r\n        x\r\n'
                    'Out[2]= --\r\n        3\r\n\r\n',
    "matrix": '\r\nOut[8]//MatrixForm= 1   2\r\n\r\n'
              '                    3   4\r\n\r\n',
    "prints": '1\r\n2\r\n\r\n',
    "long": '\r\nOut[1]= {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13}\r\n \r\n'
            '>    14, 15}\r\n\r\n',
}
PROMPT = "In[9]:= "


class TestColorSettings(unittest.TestCase):
    def test_prompt_color(self):
        self.assertEqual(mf.prompt_color_sgr("cyan"), "36")
        self.assertEqual(mf.prompt_color_sgr("Cyan"), "1;36")
        self.assertEqual(mf.prompt_color_sgr("purple"), "35")
        self.assertEqual(mf.prompt_color_sgr("1;31"), "1;31")
        self.assertEqual(mf.prompt_color_sgr("nonsense"), "1;36")

    def test_theme_overrides(self):
        t = mf.parse_theme("builtin=1;33:number=:bogus=1:string=x", "red")
        self.assertEqual(t["builtin"], "1;33")
        self.assertEqual(t["number"], "")
        self.assertEqual(t["string"], mf.DEFAULT_THEME["string"])
        self.assertNotIn("bogus", t)
        self.assertEqual(t["out"], "31")


class TestCodeColorer(unittest.TestCase):
    def setUp(self):
        self.theme = mf.parse_theme("", "Cyan")
        self.c = mf.CodeColorer(BUILTINS, self.theme)

    def test_tokens(self):
        self.assertEqual(
            tags(self.c.color('Plot[Sin[x], {x, 0, 2 Pi}] (* c *); "s"')),
            '<34>Plot</>[<34>Sin</>[x], {x, <35>0</>, <35>2</> <34>Pi</>}] '
            '<90>(* c *)</>; <32>"s"</>')

    def test_patterns_and_slots(self):
        self.assertEqual(tags(self.c.color("f[x_Integer, y__] := #1 + ## &")),
                         "f[<36>x_Integer</>, <36>y__</>] := <36>#1</> + "
                         "<36>##</> <36>&</>")

    def test_numbers(self):
        for n in ("1.5*^-3", "16^^FF", "1.5`20", "123", ".5"):
            self.assertEqual(tags(self.c.color(n)), "<35>%s</>" % n)

    def test_names(self):
        self.assertEqual(tags(self.c.color("$Version")), "<34>$Version</>")
        self.assertEqual(tags(self.c.color("System`Plot")), "<34>System`Plot</>")
        self.assertEqual(tags(self.c.color("Developer`ToPackedArray")),
                         "<34>Developer`ToPackedArray</>")
        self.assertEqual(self.c.color("myPlot"), "myPlot")
        self.assertEqual(self.c.color(r"\[Alpha]x"), r"\[Alpha]x")

    def test_unterminated_string_and_comment(self):
        self.assertEqual(tags(self.c.color('"abc')), '<32>"abc</>')
        self.assertEqual(tags(self.c.color("(* abc")), "<90>(* abc</>")

    def test_escaped_quote(self):
        self.assertEqual(tags(self.c.color(r'"a\"b" + Pi')),
                         r'<32>"a\"b"</> + <34>Pi</>')

    def test_text_unchanged(self):
        text = 'f[x_] := Module[{y = 1.5*^-3}, Print["a, b"]; y^2] (* c *) // N'
        self.assertEqual(strip(self.c.color(text)), text)

    def test_long_line_left_alone(self):
        text = "Pi " * 2000
        self.assertEqual(self.c.color(text), text)

    def test_kind_turned_off(self):
        c = mf.CodeColorer(BUILTINS, mf.parse_theme("builtin=", "Cyan"))
        self.assertEqual(c.color("Pi"), "Pi")


class TestOutputColorer(unittest.TestCase):
    def setUp(self):
        self.theme = mf.parse_theme("", "Cyan")
        self.code = mf.CodeColorer(BUILTINS, self.theme)

    def run_chunks(self, chunks):
        o = mf.OutputColorer(self.code, self.theme)
        out = "".join(o.feed(c) for c in chunks)
        lines, start = o.take_pending()
        return out + lines + start

    def test_text_unchanged_for_any_chunking(self):
        for name, text in SAMPLES.items():
            full = text + PROMPT
            for i in range(len(full) + 1):
                got = self.run_chunks([full[:i], full[i:]])
                self.assertEqual(strip(got), full, "%s, split at %d" % (name, i))

    def test_colors_same_for_most_chunkings(self):
        # Splitting a token in two may change its color; splitting elsewhere
        # must not.
        for name, text in SAMPLES.items():
            whole = self.run_chunks([text + PROMPT])
            for i, ch in enumerate(text):
                if ch == "\n":
                    got = self.run_chunks([text[:i + 1], text[i + 1:] + PROMPT])
                    self.assertEqual(got, whole, "%s, split at %d" % (name, i))

    def test_out_block(self):
        got = tags(self.run_chunks([SAMPLES["print and 2D"] + PROMPT]))
        self.assertIn("If All Sin\r\n", got)  # Print output: not colored
        self.assertIn("<35>3</>\r\n        x", got)  # above the label
        self.assertIn("<1;36>Out[2]=</> --", got)
        self.assertTrue(got.endswith(PROMPT))  # prompt: not colored

    def test_message(self):
        got = tags(self.run_chunks([SAMPLES["message"]]))
        self.assertIn("<1;31>Power::infy:</> Infinite expression", got)
        self.assertIn("<1;36>Out[1]=</> <34>ComplexInfinity</>", got)

    def test_blank_lines_inside_out_block(self):
        got = tags(self.run_chunks([SAMPLES["matrix"]]))
        self.assertIn("<1;36>Out[8]//MatrixForm=</> <35>1</>   <35>2</>", got)
        self.assertIn("<35>3</>   <35>4</>", got)

    def test_label_cut_in_two(self):
        text = SAMPLES["message"]
        i = text.index("Out[1]") + 3
        got = tags(self.run_chunks([text[:i], text[i:]]))
        self.assertIn("<1;36>Out[1]=</> <34>ComplexInfinity</>", got)

    def test_output_streams(self):
        o = mf.OutputColorer(self.code, self.theme)
        self.assertEqual(o.feed("1\r\n"), "1\r\n")
        self.assertEqual(o.feed("..."), "...")  # no newline yet
        self.assertEqual(o.feed(".."), "..")

    def test_prompt_after_held_start(self):
        o = mf.OutputColorer(self.code, self.theme)
        self.assertEqual(o.feed("\r\nName"), "\r\n")  # could be a message
        self.assertEqual(o.take_pending(), ("", "Name"))

    def test_take_pending_has_no_newlines_in_prompt_part(self):
        o = mf.OutputColorer(self.code, self.theme)
        self.assertEqual(o.feed("\r\n   1\r\n   2\r"), "\r\n")
        self.assertEqual(o.take_pending(), ("   1\r\n", "   2"))


class TestReadPatiently(unittest.TestCase):
    """A message bigger than the pipe buffer is read whole (rlwrap 0.47.1's
    own read_patiently reads only part of it, and the filter then hangs)."""

    def test_big_message(self):
        size = 200000  # rlwrap's word list on TAB at an empty prompt: ~170 kB
        data = bytes(range(256)) * (size // 256) + b"x" * (size % 256)
        r, w = os.pipe()

        def writer():
            with os.fdopen(w, "wb") as f:
                f.write(data + b"NEXT")

        t = threading.Thread(target=writer)
        t.start()
        try:
            self.assertEqual(bytes(mf.read_patiently(r, size)), data)
            self.assertEqual(bytes(mf.read_patiently(r, 4)), b"NEXT")
            self.assertEqual(bytes(mf.read_patiently(r, 4)), b"")  # EOF
        finally:
            t.join()
            os.close(r)


if __name__ == "__main__":
    unittest.main()

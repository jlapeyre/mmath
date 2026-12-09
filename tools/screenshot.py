#!/usr/bin/env python3
"""Make docs/screenshot.svg: a real mmath session, rendered as an SVG.

Usage: tools/screenshot.py [OUTPUT.svg]

Runs ./mmath (with the kernel it finds) in a virtual terminal, types the
inputs below, and draws the screen from the first prompt to the last.
Needs the pexpect and pyte packages, for example in a venv:

    python3 -m venv /tmp/venv && /tmp/venv/bin/pip install pexpect pyte
    /tmp/venv/bin/python tools/screenshot.py

HOME is a temporary directory (with a link to ~/.Wolfram, for the license
and init.m), so your history file isn't touched.
"""

import os
import re
import shutil
import sys
import tempfile
import time

import pexpect
import pyte

INPUTS = [
    "f[x_] := Sin[x]^2 + 1/2  (* define f *)",
    "Series[Exp[x], {x, 0, 4}]",
    "Map[#^2 &, Range[5]]",
    '{StringLength["mmath"], 1/0}',
]

COLS, ROWS = 80, 40
FONT_SIZE, CHAR_W, LINE_H, PAD = 14, 8.4, 19, 16

# One Dark-like colors for the 16 ANSI colors pyte reports.
BACKGROUND, FOREGROUND = "#282c34", "#abb2bf"
COLORS = {
    "black": "#3f4451", "red": "#e06c75", "green": "#98c379",
    "brown": "#e5c07b", "blue": "#61afef", "magenta": "#c678dd",
    "cyan": "#56b6c2", "white": "#d7dae0",
    "brightblack": "#7f848e", "brightred": "#ef7b85",
    "brightgreen": "#a5d68a", "brightbrown": "#f0cb8a",
    "brightblue": "#6fbdf7", "brightmagenta": "#d68ae9",
    "brightcyan": "#63c9d6", "brightwhite": "#ffffff",
}
PROMPT_RE = re.compile(r"In\[(\d+)\]:= $")
ANSI_RE = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]|[\x00-\x08\x0e-\x1f]")


def run_session(mmath):
    home = tempfile.mkdtemp(prefix="mmath-shot.")
    try:
        os.symlink(os.path.expanduser("~/.Wolfram"),
                   os.path.join(home, ".Wolfram"))
        env = dict(os.environ, HOME=home, TERM="xterm-256color")
        env.pop("NO_COLOR", None)
        screen = pyte.Screen(COLS, ROWS)
        stream = pyte.Stream(screen)
        child = pexpect.spawn(mmath, ["--color=always"], env=env,
                              encoding="utf-8", dimensions=(ROWS, COLS))
        seen = ""

        def wait_for_prompt(n, timeout=120):
            nonlocal seen
            end = time.time() + timeout
            while time.time() < end:
                try:
                    data = child.read_nonblocking(100000, timeout=0.2)
                except pexpect.TIMEOUT:
                    data = ""
                stream.feed(data)
                seen = (seen + ANSI_RE.sub("", data))[-2000:]
                m = PROMPT_RE.search(seen.rstrip("\r\n ") + " ")
                if m and int(m.group(1)) == n and not data:
                    return
            raise SystemExit("timed out waiting for In[%d]:=" % n)

        wait_for_prompt(1)
        for i, line in enumerate(INPUTS, 2):
            child.send(line + "\r")
            wait_for_prompt(i)
        child.sendline("Quit[]")
        child.expect(pexpect.EOF, timeout=30)
        return screen
    finally:
        shutil.rmtree(home, ignore_errors=True)


def row_text(screen, y):
    return "".join(screen.buffer[y][x].data for x in range(COLS)).rstrip()


def escape(s):
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def to_svg(screen):
    rows = [y for y in range(ROWS) if row_text(screen, y)]
    first = next(y for y in rows if row_text(screen, y).startswith("In[1]"))
    last = max(rows)
    lines = range(first, last + 1)
    width = max(len(row_text(screen, y)) for y in lines)
    w = round(2 * PAD + max(width, 60) * CHAR_W)
    h = round(2 * PAD + len(lines) * LINE_H)
    out = [
        '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" '
        'viewBox="0 0 %d %d">' % (w, h, w, h),
        '<rect width="100%%" height="100%%" rx="8" fill="%s"/>' % BACKGROUND,
        '<g font-family="ui-monospace, SFMono-Regular, Menlo, Consolas, '
        "'DejaVu Sans Mono', 'Liberation Mono', monospace\" "
        'font-size="%d" fill="%s" xml:space="preserve">'
        % (FONT_SIZE, FOREGROUND),
    ]
    for i, y in enumerate(lines):
        text = row_text(screen, y)
        if not text:
            continue
        base = PAD + i * LINE_H + FONT_SIZE
        spans, x = [], 0
        while x < len(text):
            c = screen.buffer[y][x]
            style = (c.fg, c.bold)
            start = x
            while x < len(text) and (screen.buffer[y][x].fg,
                                     screen.buffer[y][x].bold) == style:
                x += 1
            chunk = text[start:x]
            if not chunk.strip():
                continue
            attrs = ' x="%.1f"' % (PAD + start * CHAR_W)
            if style[0] in COLORS:
                attrs += ' fill="%s"' % COLORS[style[0]]
            if style[1]:
                attrs += ' font-weight="bold"'
            spans.append("<tspan%s>%s</tspan>" % (attrs, escape(chunk)))
        out.append('<text y="%d">%s</text>' % (base, "".join(spans)))
    out.append("</g></svg>")
    return "\n".join(out) + "\n"


def main():
    repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    output = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        repo, "docs", "screenshot.svg")
    screen = run_session(os.path.join(repo, "mmath"))
    os.makedirs(os.path.dirname(os.path.abspath(output)), exist_ok=True)
    with open(output, "w") as f:
        f.write(to_svg(screen))
    print("wrote", output)


if __name__ == "__main__":
    main()

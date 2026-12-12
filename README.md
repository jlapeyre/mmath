# mmath

A better terminal for Mathematica's kernel, with syntax highlighting, TAB
completion that knows where you are, and fuzzy history search.

![An mmath session: highlighted input and output, including 2D output and a message](docs/screenshot.svg)

* **Syntax highlighting** of your input and the kernel's output:
  Mathematica's own names, numbers, strings, comments, and patterns and
  slots (`x_`, `#`, `&`). `Out[n]=` labels take the prompt's color, so
  results are easy to find when you scroll back, and message names such as
  `Power::infy:` are red. 2D output (exponents, fractions) keeps its layout.
  Your input is highlighted when you press Enter. You can change the colors.
* **TAB completion** that depends on where the cursor is: Mathematica's
  names, `\[named characters]`, names you have defined, and file names
  inside strings.
* **Fuzzy history search** with [fzf](https://github.com/junegunn/fzf) on
  Ctrl-R.
* **Line editing and history** as in bash: the usual readline keys, your
  `~/.inputrc`, and history kept from one session to the next.

mmath runs the `math` kernel under
[rlwrap](https://github.com/hanslub42/rlwrap).

If Wolfram Language is installed, `math` is probably already on your PATH, and
it is Wolfram's own kernel. This is a different program that runs it, so it is
called `mmath`.

## Quick start

You need:

* Mathematica (or Wolfram Engine), with its `math` kernel
* [rlwrap](https://github.com/hanslub42/rlwrap) (`dnf install rlwrap`,
  `apt install rlwrap`, `brew install rlwrap`)
* bash (3.2 or later; macOS's `/bin/bash` is fine)
* python3, for syntax highlighting, the completion described below and fzf
  search. Without it, TAB completes only from a fixed list of names, and
  only the prompt is colored.
* optional: [fzf](https://github.com/junegunn/fzf), for fuzzy history search

Then:

```sh
./install.sh        # installs ~/.local/bin/mmath and ~/.local/share/mmath/
mmath
```

`install.sh` runs your kernel once to list the names your version of
Mathematica knows (`--no-kernel` skips this and installs the bundled lists).
`PREFIX=/usr/local ./install.sh` installs elsewhere, and
`./install.sh --uninstall` removes it again. You can also run `./mmath`
straight from this directory.

## Using it

| Key       | Does                                                                                                       |
| --------- | ---------------------------------------------------------------------------------------------------------- |
| TAB       | Complete what you are typing (see below). With several matches, the first TAB lists them.                  |
| Shift-Tab | Cycle backward through the matches                                                                         |
| Up, Down  | Previous and next input                                                                                    |
| Ctrl-R    | Search history with fzf: type to narrow, Enter to pick, Esc to cancel. Without fzf, readline's own search. |
| Ctrl-G    | Cancel (a search, or the line)                                                                             |
| Ctrl-D    | Quit (or `Quit[]`)                                                                                         |

All the usual readline (bash-style) editing keys work. When you type `]`,
`)` or `}`, the cursor briefly jumps to the matching bracket.

**What TAB completes** depends on what is before the cursor:

| You typed        | TAB offers                                         | Example                                             |
| ---------------- | -------------------------------------------------- | --------------------------------------------------- |
| a name           | Mathematica's names and the names you have defined | `FullSimp` → `FullSimplify`, `myFun` → `myFunction` |
| a `$` name       | the same                                           | `$Vers` → `$Version`                                |
| `\[`             | named characters                                   | `\[Alph` → `\[Alpha]`                               |
| a context        | names in it                                        | `Developer`ToPack` → `Developer`ToPackedArray`      |
| inside a string  | file names, relative to the kernel's directory     | `Import["data/re` → `Import["data/results.csv"`     |
| inside a comment | nothing                                            |                                                     |

Names you define (`f[x_] := ...`, `data = ...`) can be completed after you
press Enter, as can names from packages you load and names defined in your
`init.m`.

**History** is kept in `~/.mmath_history` (the last 10000 inputs). The first
time you run mmath, it copies your old history from `~/.math_history` (which
it leaves in place).

**Syntax highlighting** is on when mmath runs in a terminal.
`--color=never`, or setting the `NO_COLOR` environment variable, turns it
off, and `MMATH_COLORS` changes the colors (see
[Configuration](#configuration)). The line you type is highlighted when you
press Enter, since readline can't color text while you are typing it.
Output from `Print` is left plain, so that prose isn't colored as code.

## Options

Run `mmath --help` for the full list. In short:

| Option                       | Does                                                                                           |
| ---------------------------- | ---------------------------------------------------------------------------------------------- |
| `-p`, `--prompt-color COLOR` | Prompt color (default `Cyan`; capitalized is bold; or an ANSI code like `'1;31'`)              |
| `--color[=WHEN]`             | Syntax highlighting: `auto` (in a terminal), `always` or `never`; plain `--color` is `always`  |
| `--no-symbol-completion`     | Don't complete Mathematica names or named characters                                           |
| `--no-file-completion`       | Don't complete file names inside strings                                                       |
| `--no-session-completion`    | Don't complete names defined in the session (and don't load the kernel hook that exports them) |
| `--no-fzf`                   | Keep readline's own Ctrl-R search                                                              |
| `--kernel PATH`              | Kernel to run                                                                                  |
| `--history-file FILE`        | History file (default `~/.mmath_history`)                                                      |
| `--dry-run`                  | Print the command mmath would run, and exit                                                    |
| `--rlwrap-opts OPTS`         | Extra rlwrap options (see [How it works](#how-it-works))                                       |
| `--`                         | Pass everything after it to the kernel unchanged                                               |

Kernel options such as `-initfile`, `-noinit` and `-run` are passed through to
the kernel. Batch and info options (`-script`, `-version`, `-licenseinfo`, …)
run the kernel directly, without rlwrap. Examples:

```sh
mmath -p yellow                       # yellow In[n]:= prompt (Yellow = bold)
mmath -initfile foo.m                 # run foo.m at startup
mmath -run 'Print["Hello, world!"]'   # evaluate something at startup
mmath --kernel /path/to/WolframKernel # run a different kernel
mmath -script calc.wl                 # batch mode: runs the kernel directly
```

The old flags `--no-f`, `--no-c` and `--no-z` still work (as
`--no-symbol-completion`, `--no-file-completion` and `--no-fzf`), and `--no-r`
is accepted and ignored. They will be removed in a later release.

## Configuration

**Environment variables**

| Variable         | Meaning                                                                                            |
| ---------------- | -------------------------------------------------------------------------------------------------- |
| `MMATH_KERNEL`   | Kernel to run if `--kernel` isn't given. Otherwise mmath runs `math` from your PATH, or `wolfram`. |
| `MMATH_DATA_DIR` | Where to look first for mmath's data (`symbols.txt` and the rest).                                 |
| `MMATH_COLORS`   | Highlighting colors to use instead of the defaults; see below.                                     |
| `NO_COLOR`       | If set (and not empty), no syntax highlighting, as with `--color=never`.                           |

On macOS the kernel is usually not on your PATH. Set `MMATH_KERNEL` to the
kernel inside the app bundle, for example
`/Applications/Mathematica.app/Contents/MacOS/WolframKernel`.

**Readline settings and keys** go in `~/.inputrc`, as for bash. mmath first
reads its own settings (`share/mmath.inputrc`), then your `~/.inputrc` (so
your settings win), then binds Ctrl-R to fzf. Readline knows mmath by the
name `mmath`, so settings meant only for mmath can go in a `$if mmath` block:

```
$if mmath
set show-all-if-ambiguous off
$endif
```

**Highlighting colors** are set with `MMATH_COLORS`, a list of `kind=code` items
separated by colons, where the code is an ANSI color code (as in `LS_COLORS`;
`1;` makes it bold). An empty code turns that kind off. For example:

```sh
export MMATH_COLORS='builtin=1;34:number=:comment=2'
```

| Kind       | What                                            | Default           |
| ---------- | ----------------------------------------------- | ----------------- |
| `builtin`  | Mathematica's own names                         | `34` (blue)       |
| `number`   | Numbers                                         | `35` (magenta)    |
| `string`   | Strings (in your input)                         | `32` (green)      |
| `comment`  | Comments (in your input)                        | `90` (gray)       |
| `pattern`  | Patterns and slots: `x_`, `_Integer`, `#1`, `&` | `36` (cyan)       |
| `operator` | Operators and brackets                          | none              |
| `message`  | Message names, `Power::infy:`                   | `1;31` (bold red) |
| `out`      | The `Out[n]=` label                             | the prompt color  |

**Faster startup.** The kernel may check online for data updates before it
shows the first prompt, which can take a minute or more. To turn this off, put
this line in `~/.Wolfram/Kernel/init.m`:

```
$AllowDataUpdates = False;
```

**After upgrading Mathematica**, run `./install.sh` again so that the list of
names matches the new version.

## How it works

mmath is a bash script that runs the kernel under rlwrap, adding the kernel's
`-rawterm` option so that rlwrap does the line editing. The rest is installed
in `~/.local/share/mmath/`:

* **`filters/mmath_filter`**, an rlwrap filter in Python. rlwrap hands it
  every TAB press (with the current line) and every Ctrl-R. It decides what to
  complete from the text before the cursor, and runs fzf for Ctrl-R. It also
  sets readline's word boundaries to suit Mathematica, so that `x//Simp`,
  `$Vers` and file names with `/`, `.` or `-` complete as one word. rlwrap
  also passes it the kernel's output, and your input line as the terminal
  echoes it, and the filter highlights them before they are shown.
* **`session.wl`**, which mmath loads into the kernel at startup
  (`-run 'Get[...]'`). After each evaluation it writes the names you have
  defined to a file in a temporary directory for the session, if they
  changed. The filter reads that file when you press TAB, so completion never
  waits for the kernel. It works through `$Post`, after any `$Post` set in
  your `init.m`; `In`/`Out` numbering and `%` are unaffected.
* **`symbols.txt`** and **`named_chars.txt`**, the names to complete (and,
  in `symbols.txt`, to highlight), generated from your kernel by
  `tools/make-wordlists.wls`.
* **`mmath.inputrc`**, readline settings for mmath (see
  [Configuration](#configuration)).

`mmath --dry-run` prints the exact command, one argument per line:

```
$ mmath --dry-run
env
INPUTRC=/run/user/1000/mmath.XXXXXX/inputrc
RLWRAP_FILTERDIR=/home/you/.local/share/mmath/filters
MMATH_RLWRAP_FILTERDIR=/usr/share/rlwrap/filters
MMATH_DATA_DIR=/home/you/.local/share/mmath
MMATH_COMPLETE=symbols,files,session
MMATH_FZF=/usr/bin/fzf
MMATH_COLOR=1
MMATH_PROMPT_COLOR=Cyan
MMATH_SESSION_DIR=/run/user/1000/mmath.XXXXXX
/usr/bin/setpriv
--pdeathsig
HUP
--
rlwrap
-C
mmath
-H
/home/you/.mmath_history
-s
10000
-z
mmath_filter
-f
/home/you/.local/share/mmath/symbols.txt
-pCyan
--extra-char-after-completion=
/usr/bin/setpriv
--pdeathsig
HUP
--
/usr/local/bin/math
-run
'Block[{$ContextPath = {"System`"}}, Get["/home/you/.local/share/mmath/session.wl"]]'
-rawterm
```

The `XXXXXX` is filled in when mmath really runs; the directory holds the
session's readline settings and the exported names, and is removed when mmath
exits.

mmath stays running while rlwrap runs, and ends the session when it ends: on
`kill` (SIGTERM), when the terminal is closed (SIGHUP), or on exit for any
other reason, it sends the kernel SIGHUP (the kernel ignores SIGTERM). Ctrl-C
goes to the kernel, as in `math`.

| Part                                  | Purpose                                                                                     |
| ------------------------------------- | ------------------------------------------------------------------------------------------- |
| `INPUTRC=...`                         | The session's readline settings: `mmath.inputrc`, your `~/.inputrc`, and the Ctrl-R binding |
| `RLWRAP_FILTERDIR`, `-z mmath_filter` | Run mmath's filter                                                                          |
| `MMATH_*`                             | Settings for the filter                                                                     |
| `-C mmath`                            | Readline application name (for `$if mmath`)                                                 |
| `-H FILE`, `-s 10000`                 | History file and size                                                                       |
| `-f FILE`                             | Turns TAB completion on (the filter supplies the matches)                                   |
| `-pCOLOR`                             | Prompt color                                                                                |
| `--extra-char-after-completion=`      | Don't add a space after a completed name                                                    |
| `-run '...session.wl...'`             | Load the hook that exports your names                                                       |
| `setpriv --pdeathsig HUP --`          | Linux only: rlwrap and the kernel get SIGHUP if their parent dies, even of `kill -9`        |

To pass more options to rlwrap, use `--rlwrap-opts`. The options are split at
spaces; quotes inside them aren't supported. For example,
`mmath --rlwrap-opts '-m -M .wl'` lets you press Ctrl-^ to edit the current
input in your editor (`$RLWRAP_EDITOR`, else `$EDITOR`), in a file ending in
`.wl` so that the editor highlights it. The kernel then reads the text line by
line, as if you had typed it: an expression continues onto the next line only
while it is incomplete. With `-m`, typing ` \ ` (space, backslash, space)
also stands for a line break; see `man rlwrap`.

## Troubleshooting and known issues

* **"python3 not found"** or **"rlwrap's rlwrapfilter.py not found"**: mmath
  needs python3 and rlwrap's Python module `rlwrapfilter.py` (which comes
  with rlwrap) to run its filter. Without them, there is no syntax
  highlighting (only the prompt is colored), TAB completes Mathematica names
  from a fixed list (no file names, named characters or your own names), and
  Ctrl-R is readline's search.
* **Your names stop completing** if you set `$Post` yourself during a session,
  since that replaces mmath's hook. Setting it in `init.m` is fine.
* **TAB with the cursor in the middle of a line** may misjudge the context in
  unusual cases: rlwrap tells the filter the line and the word being
  completed, but not where the cursor is.
* **rlwrap 0.47**: the crash with fzf search and file completion
  ([rlwrap issue #211](https://github.com/hanslub42/rlwrap/issues/211)) no
  longer affects mmath, which uses neither rlwrap's `-c` nor its stock
  `handle_hotkeys` filter. Nor does a bug in rlwrap 0.47.1's Python filter
  module, which made mmath 0.3.1 and earlier hang on TAB at an empty prompt
  (and would have on Ctrl-R with a history over 64 KiB): mmath's filter
  replaces the faulty function.
* **A kernel left running**: mmath ends its kernel when it exits, is killed
  with `kill`, or its terminal is closed. After `kill -9`, that needs
  `setpriv` with `--pdeathsig` (util-linux, Linux only); elsewhere, end the
  kernel with `kill -HUP` (it ignores a plain `kill`).
* **Highlighting of output is a best guess.** The kernel prints strings
  without quotes, so a word in a string that is also a Mathematica name is
  colored like one. In 2D output a number or name split across lines may be
  colored in part. For exact highlighting, put `$PrePrint = InputForm;` in
  your `init.m`: each output is then printed on one line, as input.
* **macOS** should work (the script sticks to bash 3.2), but is untested.
* **Slow startup**: see "Faster startup" above.

## License

MIT; see [LICENSE](LICENSE).

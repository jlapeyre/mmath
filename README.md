# mmath

An interactive terminal for Mathematica's kernel: line editing, persistent
history, TAB completion of Mathematica names, fuzzy history search with fzf,
and a colored prompt. It runs the `math` kernel under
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
* optional: [fzf](https://github.com/junegunn/fzf), for fuzzy history search

Then:

```sh
./install.sh        # installs ~/.local/bin/mmath and ~/.local/share/mmath/
mmath
```

`PREFIX=/usr/local ./install.sh` installs elsewhere, and
`./install.sh --uninstall` removes it again. You can also run `./mmath`
straight from this directory.

## Using it

| Key | Does |
|---|---|
| TAB | Complete a Mathematica name or a file name. Press TAB twice to list the choices. |
| Up, Down | Previous and next input |
| Ctrl-R | Search history (readline's incremental search) |
| Ctrl-F | Search history with fzf, once you bind it (see [Configuration](#configuration)) |
| Ctrl-D | Quit (or `Quit[]`) |

All the usual readline (bash-style) editing keys work.

**Completion.** TAB completes names from a list of Mathematica's built-in
symbols and named characters, and file names in the current directory.

**History** is kept in `~/.mmath_history` (the last 10000 inputs). The first
time you run this version, it copies your old history from `~/.math_history`
(which it leaves in place).

## Options

Run `mmath --help` for the full list. Kernel options such as `-initfile`,
`-noinit` and `-run` are passed through to the kernel. Examples:

```sh
mmath -p yellow                       # yellow In[n]:= prompt (Yellow = bold)
mmath -initfile foo.m                 # run foo.m at startup
mmath -run 'Print["Hello, world!"]'   # evaluate something at startup
mmath --kernel /path/to/WolframKernel # run a different kernel
mmath --dry-run                       # show the rlwrap command and exit
```

## Configuration

**Environment variables**

| Variable | Meaning |
|---|---|
| `MMATH_KERNEL` | Kernel to run if `--kernel` isn't given. Otherwise mmath runs `math` from your PATH, or `wolfram`. |
| `MMATH_DATA_DIR` | Where to look first for the word list `mma_words`. |

On macOS the kernel is usually not on your PATH. Set `MMATH_KERNEL` to the
kernel inside the app bundle, for example
`/Applications/Mathematica.app/Contents/MacOS/WolframKernel`.

**Readline settings and keys** go in `~/.inputrc`. mmath runs rlwrap with the
application name `mmath`, so settings meant only for mmath can go in a
`$if mmath` block. For example, this binds Ctrl-F to fzf history search:

```
$if mmath
"\C-f": rlwrap-hotkey
$endif
```

(With rlwrap 0.47, fzf search also needs `--no-c`; see
[Known issues](#troubleshooting-and-known-issues).)

**Faster startup.** The kernel may check online for data updates before it
shows the first prompt, which can take a minute or more. To turn this off, put
this line in `~/.Wolfram/Kernel/init.m`:

```
$AllowDataUpdates = False;
```

## How it works

mmath is a bash script. It finds the kernel and the word list, then runs the
kernel under rlwrap, adding the kernel's `-rawterm` option so that rlwrap does
the line editing. `mmath --dry-run` prints the exact command, one argument per
line:

```
$ mmath --dry-run
rlwrap
-C
mmath
-H
/home/you/.mmath_history
-s
10000
-c
-r
-z
handle_hotkeys
-f
/home/you/.local/share/mmath/mma_words
-pCyan
--extra-char-after-completion=
/usr/local/bin/math
-rawterm
```

What the rlwrap options do (see `man rlwrap`):

| Option | Purpose | mmath option to turn it off |
|---|---|---|
| `-C mmath` | Readline application name (for `$if mmath`) | |
| `-H FILE`, `-s 10000` | History file and size | |
| `-c` | Complete file names | `--no-c` |
| `-r` | Also complete every word seen in input and output | `--no-r` |
| `-z handle_hotkeys` | rlwrap's stock hotkey filter, which provides fzf search. Left out when fzf isn't installed. | `--no-z` |
| `-f FILE` | Complete words from this list | `--no-f` |
| `-pCOLOR` | Prompt color | |
| `--extra-char-after-completion=` | Don't add a space after a completed name | |

mmath looks for the word list `mma_words` in `$MMATH_DATA_DIR`, then next to
the script, then in `../share/mmath` relative to the script, then in
`~/.local/share/mmath` (or `$XDG_DATA_HOME/mmath`), then `~/.Wolfram/`.

## Troubleshooting and known issues

* **fzf search crashes rlwrap 0.47** ("Unmatched [ in regex") when file
  completion (`-c`) is on. This is
  [rlwrap issue #211](https://github.com/hanslub42/rlwrap/issues/211), fixed
  in rlwrap 0.48. On 0.47 (which Fedora 42 ships), run `mmath --no-c` if you
  use fzf search.
* **Completion mixes file names and Mathematica names**, and with `-c` on,
  TAB completes nothing after `//`, `/.` or `/@` (as in `x//Simp`).
  `--no-c` fixes the second problem.
* **The word list is dated.** It lists named characters (such as `Alpha`) as
  if they were symbols, and misses symbols added in recent versions.
* **Slow startup**: see "Faster startup" above.

## License

MIT; see [LICENSE](LICENSE).

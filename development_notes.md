# Development notes

Notes for working on mmath. User documentation is in [README.md](README.md);
the improvement plan and its progress are in [plan.md](plan.md).

## Layout

```
mmath                      the script (bash 3.2+)
install.sh                 installs to $PREFIX/bin and $PREFIX/share/mmath
share/                     mmath's data directory, installed as-is
  symbols.txt              names to complete and color (generated)
  named_chars.txt          named characters (generated)
  mmath.inputrc            readline settings
  session.wl               kernel hook: exports session names via $Post
  filters/mmath_filter     rlwrap filter (Python): completion, fzf, color
tools/make-wordlists.wls   generates the two word lists from a kernel
tools/screenshot.py        makes docs/screenshot.svg from a real session
                           (needs pexpect and pyte; see the file)
docs/screenshot.svg        the screenshot at the top of the README
test/args.sh               command-line tests (mmath --dry-run)
test/test_filter.py        unit tests for the filter's completion and color
```

When run from the repository, mmath uses `share/` next to it; when
installed, `../share/mmath` relative to itself.

## Testing

* `test/args.sh` checks command-line handling through `mmath --dry-run`. It
  puts fake `math`, `rlwrap`, `python3` and `fzf` on a PATH of its own, so it
  needs neither Mathematica nor rlwrap, and its results don't depend on what
  is installed.
* `python3 -m unittest discover -s test` runs the filter's unit tests.
* Run `shellcheck mmath install.sh test/args.sh` and
  `flake8 --max-line-length=100 share/filters/mmath_filter test/test_filter.py`.
* mmath must keep working with bash 3.2 (macOS's `/bin/bash`). To test with
  it: `podman run --rm -v "$PWD":/src:ro,Z docker.io/library/bash:3.2 bash -c
  'cd /tmp && /src/test/args.sh'`. bash 3.2 and 5.2 differ in
  `${var//pattern/replacement}`: quote both the pattern and the replacement
  when they contain backslashes.
* **Never run rlwrap itself with your real HOME in experiments.** Without
  `-H`, rlwrap uses `~/.<command>_history` (e.g. `~/.math_history`) and, on
  exit, writes it back cut to its default size of 300 entries. This happened
  once on 2026-12-08 and `~/.math_history` had to be restored from the copy
  in `~/.mmath_history`. Set `HOME` to a scratch directory, or pass `-H`.
* To try mmath against the real kernel without touching your own history, run
  it with `HOME` set to a scratch directory that has a symlink `.Wolfram` to
  `~/.Wolfram` (the kernel needs its licensing files there), or pass
  `--history-file`. The `pexpect` Python module is handy for scripting such
  sessions: send `\t` and read what comes back.

## rlwrap filter notes

Learned while writing `mmath_filter` (rlwrap 0.47.1):

* rlwrap 0.47 can't run a filter given by absolute path; it prepends its
  filter directory. mmath sets `RLWRAP_FILTERDIR` to `share/filters` and runs
  `-z mmath_filter`. The filter then finds rlwrap's `rlwrapfilter.py` through
  `MMATH_RLWRAP_FILTERDIR`, which mmath finds next to the `rlwrap` binary.
* TAB only reaches the filter if completion is on, which takes `-f FILE`
  (or `-c`). mmath passes `-f symbols.txt` and the filter ignores rlwrap's own
  list.
* The completion handler gets the **whole line**, not the part before the
  cursor, plus the word being completed. The filter assumes the cursor is at
  the end of the line, or after the last occurrence of the word.
* The candidates the handler returns replace the word; they don't need to
  start with it.
* `tweak_readline_oob("rl_completer_word_break_characters", ...)` and
  `tweak_readline_oob("rl_completer_quote_characters", '"')`, sent once at
  startup, change how readline finds the word. With `"` as a quote character,
  the word inside an open string is everything after the quote, so a whole
  path is completed at once, and readline adds the closing `"` after a
  single file match (but not after a directory ending in `/`).
* A filter that raises an exception ends the rlwrap session. Every handler
  catches its errors and reports them with `warn`.
* The Python module's `cwd()` returns the filter's own directory; the filter
  reads `/proc/$RLWRAP_COMMAND_PID/cwd` instead (Linux only).
* fzf runs from the hotkey handler: it reads the candidates from a pipe and
  draws on `/dev/tty`.
* rlwrap 0.47.1's `rlwrapfilter.read_patiently` adds the total read so far,
  not the bytes just read, to its count, so a message bigger than the pipe
  buffer (64 KiB) is read only in part; the rest is then read as the next
  message, with a huge length, and the filter blocks for ever. rlwrap waits
  for the filter on Enter, EOF and signals (Ctrl-C), so the session hangs.
  TAB on an empty word sends rlwrap's whole `-f` list (all of `symbols.txt`,
  ~170 kB) with the completion request, and Ctrl-R sends the whole history.
  The filter replaces the function with a correct one at startup.

## Color notes

* rlwrap's filter sees the first line of output after each input as the
  echo (the input line, as the terminal echoes it); rlwrap shows what the
  echo handler returns in place of the line the user typed. That is how the
  input gets colored after Enter.
* The rest of the output reaches the output handler in chunks of up to 2047
  bytes (measured), which may cut lines in two.
* At startup the first output line (the banner) also goes to the echo
  handler, so the filter only colors an echo after it has seen input.
* A prompt handler's return value must not contain a newline, or the
  filter dies (`rlwrapfilter.py` sends an error).
* What the kernel prints in `-rawterm` mode (Mathematica 15.0.1): an
  `Out[n]=` block starts after a blank line, with 2D lines (exponents,
  numerators) *above* the label; `MatrixForm` output has blank lines inside
  the block; messages are 2D too, with their `Sym::tag:` label at column 0;
  `Print` output comes right after the echo, with no blank line; and a blank
  line comes before every prompt.
* Long OutputForm lines are wrapped with continuation lines that start
  with `>`.
* To check colors on screen without a person, drive mmath with pexpect and
  feed the output to the `pyte` terminal emulator (installed in a throwaway
  venv), then read each cell's color.

## Kernel notes

* Several `-run` options are allowed; they run in order, after `init.m`.
* `$Post` runs after every input, including `;`-terminated ones, `Null`, and
  `:=` definitions.
* `-run` doesn't create an `In[n]`, so the session hook leaves numbering
  alone. A whole `-run` string is parsed before it is evaluated, so symbols
  it mentions are created in the context current at the start.
* With `-script`, `Print` writes plain text; adding `-noprompt` makes it
  print strings in InputForm (with quotes).
* `Names["System`*"]` includes about 170 formal symbols made of private-use
  characters; the word-list generator leaves them out.

## Signals and ending the session

What happens when mmath, rlwrap or the kernel gets a signal (checked
2026-12-11, rlwrap 0.47.1, Mathematica 15.0.1):

* The kernel ignores SIGTERM, idle or busy. SIGHUP ends it, even in the
  middle of a computation. SIGINT brings up its `Interrupt>` menu (at an idle
  prompt, only after the next input line).
* rlwrap passes SIGTERM, SIGHUP and SIGINT on to the kernel, through the
  filter (a signal message, which the filter must answer). On SIGTERM it
  then waits for the kernel, which doesn't die. When the terminal goes away,
  rlwrap and the filter both get SIGHUP; the filter dies, the kernel doesn't
  get the SIGHUP, and rlwrap waits for it for ever.
* bash runs a trap only after the foreground command ends. So mmath runs
  rlwrap in the background and `wait`s for it: the HUP and TERM traps then
  run at once, and `cleanup` (the EXIT trap) sends SIGHUP to rlwrap's
  children (kernel and filter) and kills rlwrap if it is still there 3 s
  later.
* `cleanup` ignores SIGHUP and SIGTERM first: closing the terminal sends
  mmath SIGHUP twice (from the terminal, and from the shell, which passes it
  on to its jobs), and the second would end the cleanup before the session
  directory is removed.
* A background command in a non-interactive shell reads `/dev/null` unless
  its input is redirected, hence `<&0`. It also starts with SIGINT ignored,
  but rlwrap installs its own handler, so Ctrl-C still reaches the kernel.
  mmath ignores SIGINT itself (Ctrl-C goes to the whole foreground process
  group, mmath included).
* On Linux, `setpriv --pdeathsig HUP --` runs rlwrap and the kernel, so
  each gets SIGHUP when its parent dies, even of SIGKILL. The `math` script
  `exec`s `WolframKernel`, so the setting reaches the kernel.
* To test, run mmath from an interactive shell in a pty (e.g. pexpect
  spawning `bash --norc -i`), not directly: with mmath as the session
  leader, the pty's own SIGHUP hides problems that show up in a terminal.

## History file location

Before v0.1.0, history went to `~/.math_history`. rlwrap names the history
file after the wrapped command (`~/.<command>_history`), so it would have
moved if the kernel were run as `wolfram`. mmath now passes `-C mmath -H
~/.mmath_history`, and copies `~/.math_history` once on first run.

## Kernel options

Commandline flags to `math` are found [here](https://reference.wolfram.com/language/ref/program/wolfram.html)

## Modification/configuration of `rlwrap` (historical)

These edits to system files were undone when the rlwrap 0.47.1 package was
installed (2026-01-21). Since v0.2.0 mmath ships its own filter
(`share/filters/mmath_filter`) and uses neither `handle_hotkeys` nor `-c`, so
none of this is needed any more. The old `"\C-g": rlwrap-hotkey` line was
removed from `~/.inputrc` on 2026-12-08 (backup: `~/.inputrc.bak-mmath`).

Edited the perl and python scripts (installed with `rlwrap` package) to use ctrl-g for
fzf search rather than ctrl-f. Otherwise, forward-char would be clobbered.
These files are
```
/usr/share/rlwrap/filters/handle_hotkeys
/usr/share/rlwrap/filters/handle_hotkeys.py
```

From `/usr/share/rlwrap/filters/handle_hotkeys`, near the top.
Here is where I map C-g to fzf_history.
```perl
my $keymap =
{ '\C-y'       => \&yank_clipboard,
  '\C-n'       => \&edit_history,
  '\C-p'       => \&peco_history,
  '\C-g'       => \&fzf_history,
  '\C-t'       => \&date_in_echo_area,
  '\M-\C-m'    => \&date_in_echo_area # test a multi-byte hotkey (ESC-ENTER)
};
```

You also need to change `~/.inputrc`. This is the config file for the readline library.
```
# Use fzf to search history in rlwrap
"\C-g": rlwrap-hotkey
```

### A bug: rlwrap issue #211

If I use fzf_history *and* the flag `-c` at the same time, then handle_hotkeys exits with an error
("Unmatched [ in regex"). This is https://github.com/hanslub42/rlwrap/issues/211, closed on
2025-10-25 and fixed in rlwrap 0.48. Checked again with the stock rlwrap 0.47.1 filter on
2026-12-08: it still crashes with `-c`, and works with `--no-c`.
I fix this bug by making the following edit in handle_hotkeys.
This consists of editing a single line:
`$break_chars = "(){}[],'+-=&^%$#@\";|\/.";`
I also added several comments.
```perl
sub split_off_last_word {
    # split_off_last_word("In the gener") = ["In the ", "gener"]
    my ($string) = @_;
    my $break_chars = $ENV{RLWRAP_BREAK_CHARS};
    # This environment variable RLWRAP_BREAK_CHARS is set by rlwrap
    # itself. If you set it in your shell, it will be overwritten by rlwrap.
    # If I pass the flag `-f` with a filename, it is set to:
    # (){}[],'+-=&^%$#@";|\/.  (the . is part of the string)
    # If I also pass `-c` (for filename completion), then the env var is set to
    # (){}[],'+-=&^%$#@";|\   <-- bad value
    # This value causes this script to terminate with an error in the split command below.
    # So I set it to the value that does not cause this error, in order to use `-c`
    # Note I also have enabled handle_hotkeys, of course, else this script would not be called.
    # Set $break_chars to the value it has when the `-c` flag is *not*
    # passed to rlwrap. This value is: (){}[],'+-=&^%$#@";|\/.
    # Note that the final `.` is part of the string.
    # I have escaped the " below.
    $break_chars = "(){}[],'+-=&^%$#@\";|\/.";
    $break_chars =~ s/([\[\]])/\\$1/g; # escape any [ and ]
    $break_chars ||= ' '; # prevent perl from choking on the regex /[]/ in the next line
    my @words = split /[$break_chars]/, $string;
    my $last_word = $words[-1];
    return [substr($string, 0,  length($string) - length($last_word)), $last_word];
 }
```

## Files installed with Mma

I installed on linux and choose `/usr/local/` as the install path
This indeed installed most things in `/usr/local/Wolfram` and then made symlinks to executables
in `/usr/local/bin`.
However, these files were also installed (!!)
```
/opt/Wolfram/
└── WolframScript
    ├── bin
    │   └── wolframscript
    └── man
        └── man1
            └── wolframscript.1
```

Furthermore, symlinks were made:
```
/usr/bin/wolframscript ⇒ /opt/Wolfram/WolframScript/bin/wolframscript
/usr/share/man/man1/wolframscript.1 ⇒ /opt/Wolfram/WolframScript/man/man1/wolframscript.1
```

There may have been other things installed. Who knows.

Note that a copy of wolframscript was also installed in
`/usr/local/Wolfram/Wolfram/14.2/SystemFiles/Kernel/Binaries/Linux-x86-64/wolframscript`
And this is symlinked to `/usr/local/Wolfram/Wolfram/14.2/Executables`

This is /usr/local/Wolfram/Wolfram/14.2/Executables:
```
2948 Jul 25 16:03 math
2948 Jul 25 16:03 MathKernel
1434 Jul 25 16:03 mcc
2948 Jul 25 16:03 wolfram
2948 Jul 25 16:03 WolframKernel
3915 Jul 25 16:03 wolframnb
3915 Jul 25 16:03 WolframNB
```
These files are identical copies: math MathKernel wolfram WolframKernel
These files are identical copies: wolframnb WolframNB
They are *not* hardlinks.

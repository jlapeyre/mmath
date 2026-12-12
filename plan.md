# mmath improvement plan

Written 2026-12-08 after reviewing the repo (`mmath`, `README.md`,
`development_notes.md`, `mma_words`). The system has rlwrap 0.47.1, readline 8.2,
Mathematica 15.0.1, Python 3.13 with prompt_toolkit 3.0.41, Pygments 2.18 and
pexpect 4.9, and fzf.

## Status and how to resume (read this first)

Updated 2026-12-08. This file is the source of truth for decisions and progress.
A new session should read it, then carry on from the first unchecked phase.

**Scope agreed with the user:** do Phases 1, 2 and 3, then stop. Phase 4 (the
prompt_toolkit front end) is **deferred**; don't start it.

**Working rules (from the user):**

- Follow `~/.claude/CLAUDE.md`: one branch per phase, small commits with clear
  messages, then a `--no-ff` merge into `main`. **Write a good merge commit
  message for each phase**: what changed for the user, what was fixed, and any
  behavior changes. Tag each phase's merge with an annotated tag (`v0.1.0`,
  `v0.2.0`, `v0.3.0`).
- **Keep everything local.** Don't push branches or tags to GitHub, and don't
  create GitHub releases.
- When a decision isn't covered here, pick the sensible default, note it in
  this file, and keep going. Ask only when it's genuinely the user's call.
- The user dictates with speech-to-text, so some words in requests come out
  garbled ("FCF" = fzf, "RL wrap" = rlwrap, "twiddle" = `~`).

**Pre-approved actions outside the repo** (the user granted these on
2026-12-08):

- End of Phase 1: run `install.sh` on this machine (installs to
  `~/.local/bin/mmath` and `~/.local/share/mmath/`), then **delete the old
  `~/bin/mmath`**.
- Phase 2: **back up `~/.inputrc`** (e.g. to `~/.inputrc.bak-mmath`), then
  remove its old rlwrap-hotkey lines: `"\C-g": rlwrap-hotkey` and the
  commented `#"\C-f": rlwrap-hotkey`, plus the comment lines that only explain
  them. Leave everything else (UTF-8 settings, LaTeX macros) untouched.
- Re-run `install.sh` at the end of Phases 2 and 3.
- Running the local kernel (`/usr/local/bin/math -noprompt -run '…; Exit[]'`)
  for tests and word-list generation.

Leave `~/.Wolfram/mma_words` alone; it is only a fallback.

**Progress:**

- [x] Review and plan (merged to `main`)
- [x] Phase 1: cleanup release (`v0.1.0`), branch `cleanup`. Installed with
      `install.sh`; old `~/bin/mmath` deleted.
- [x] Phase 2: completion, flags, Python filter (`v0.2.0`), branch `completion`.
      Installed; `~/.inputrc` cleaned up.
- [x] Phase 3: color within rlwrap (`v0.3.0`), branch `color`. Installed.
- **Phases 1–3 are done (2026-12-08).** At the user's request, `main` and
  the tags `v0.1.0`–`v0.3.0` were then pushed to GitHub, and the merged
  branches deleted.
- [x] `v0.3.1` (2026-12-08): the README features syntax highlighting, with a
      screenshot made by `tools/screenshot.py`; review fixes to the README.
      The first release published on GitHub.
- [x] Fixes (2026-12-11, branch `fix-tab-hang-and-kernel-cleanup`, not yet
      released): TAB at an empty prompt hung mmath (a bug in rlwrap 0.47.1's
      filter module, worked around in the filter); the kernel is ended when
      mmath ends, also on SIGTERM, SIGHUP and (Linux, `setpriv`) SIGKILL.
      See development_notes.md, "Signals and ending the session".
- [ ] (deferred) Phase 4: prompt_toolkit front end

Update this checklist, and the boxes in each phase section, as work lands.

## Summary

1. **Fix real bugs in the script first.** `mmath --help` runs commands. `-run`
   arguments lose their quotes. The fzf hotkey setup was silently undone by a
   package update. These are small fixes (Phase 1).
2. **Rewrite the docs and flags around what the user gets**: completion,
   history search, prompt color. Leave out which rlwrap letter does what. Keep
   one "How it works" section and a `--dry-run` that shows the exact rlwrap
   command, so rlwrap stays easy to see and to tune (Phase 1–2).
3. **Completion can be fixed without leaving rlwrap.** A filter of our own can
   choose candidates from context: symbols in code, file names inside strings,
   named characters after `\[`. I tested this on rlwrap 0.47.1 and it works
   (Phase 2).
4. **Color without leaving rlwrap.** The same filter can color the output
   (`Out[n]=`, messages, numbers, built-in names) and recolor your input line
   after you press Enter (tested, works) (Phase 3).
5. **Highlighting while you type is not possible with readline or rlwrap.** It
   needs a different line editor. The best route is a small Python
   prompt_toolkit front end that drives `math -rawterm` over a pty. Everything
   it needs is already installed here (Phase 4).

**Phases 1–3 stay with bash and rlwrap.** They also need `python3` for the
filter; rlwrap ships the Python filter module, and it uses only the standard
library. Pygments is optional, for nicer colors. Phase 4 is the only one that
leaves rlwrap.

Following the git conventions in `~/.claude/CLAUDE.md`: one branch per phase,
small commits, a `--no-ff` merge to main, and a tagged release after each phase
(`v0.1.0`, `v0.2.0`, …).

### Decisions so far

- **The name stays `mmath`.** README wording: if Wolfram Language is
  installed, `math` is probably already on your PATH, and it is Wolfram's own
  kernel. This is a different program that runs it, so it is called `mmath`.
  (Don't mention fish's builtin `math` in the README.) `mmath` is also used as
  the readline application name and in the history file name, and for the
  `MMATH_*` environment variables.
- **The script moves to bash**, and must still run with macOS's system bash 3.2
  (Phase 1).
- **History moves to `~/.mmath_history`**, copied once from `~/.math_history`,
  and rlwrap runs with `-C mmath` (Phase 1).
- **MIT license** (Phase 1).
- **Install with `install.sh`**: the script goes to `~/.local/bin/mmath`, and
  data and the filter go to `~/.local/share/mmath/`. `PREFIX` can be overridden
  (Phase 1).
- **Drop rlwrap's `-r`** (remember every word seen); it only adds noise
  (Phase 2).
- **Write the filter in Python**, not Perl (Phase 2).
- **Rename the flags by feature**, and keep the old ones as aliases for one
  release (Phase 2).
- **Generate the word lists from the user's own kernel** (Phase 2). They
  replace the repo's `mma_words`. A generated copy is committed as a fallback.
- **Ctrl-R opens fzf history search** (Phase 2). This replaces readline's
  built-in backward search on that key. The binding is only added when `fzf`
  is found, so without fzf Ctrl-R stays the built-in search; `--no-fzf` does
  the same. Ctrl-G keeps its normal job as readline's cancel key.
- **Key bindings come from a bundled `mmath.inputrc`** that mmath points
  `INPUTRC` at. It `$include`s `~/.inputrc` (or `/etc/inputrc` if that is
  missing), then adds mmath's own bindings. No user setup is needed (Phase 2).
- **Completion of names defined in the session uses a kernel hook** (Phase 2;
  see 3.4). It is on by default and turned off with
  `--no-session-completion`.
- **Phase 4 is deferred.** The question of how to package it (`mmath --ui=pt`
  or a separate `mmath-pt`) is deferred with it.
- **Defaults chosen without asking:** releases tagged `v0.1.0` / `v0.2.0` /
  `v0.3.0`; the MIT copyright holder is the name in `git config user.name`.

---

## 1. What I found

### How it works today

`mmath` is a POSIX `sh` script. It parses a few options of its own, passes an
allow-list of kernel options through, and runs:

```
rlwrap -c -r -z handle_hotkeys -f ~/.Wolfram/mma_words -p'Cyan' -s 10000 \
       --extra-char-after-completion= /usr/local/bin/math <kernel opts> -rawterm
```

### Bugs (all checked on this machine)

| #   | Problem                                                                                                                                                                                                      | Evidence                                                                                                                                                                                          | Effect                                                                                                                                                                                                     |
| --- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| B1  | The help text is an unquoted heredoc (`<<EOF`), so the shell expands it. The backticks in `` `mmath` configures `rlwrap` `` are run as commands. `$LicenseID`, `$MachineID` and `$MachineName` become empty. | Run with `mmath` off `PATH`: `mmath: command not found`, then rlwrap's usage text, then `-licenseid  Show your  and exit.`                                                                        | With `~/bin/mmath` on `PATH`, `mmath --help` starts **another mmath** inside a command substitution. The help text is wrong in any case.                                                                   |
| B2  | Kernel arguments are joined into one string and passed through `eval`.                                                                                                                                       | Captured argv: `-run 'Print["Hello"]'` reaches the kernel as `Print[Hello]`. `-run 'x = $Version'` reaches it as `x = `. A backtick (context mark, e.g. `` a`b ``) causes a command substitution. | `-run` only works with the double escaping shown in the help example (`\\"`). Any `$` or backtick is corrupted.                                                                                            |
| B3  | `--no-r` is described as "Do NOT enable write/read input history". In rlwrap, `-r` is `--remember`: *put all words seen on input and output on the completion list*. rlwrap always keeps history.            | `man rlwrap`                                                                                                                                                                                      | Wrong docs. Also, `-r` is one reason completion is noisy (see C3).                                                                                                                                         |
| B4  | The edits to `/usr/share/rlwrap/filters/handle_hotkeys` (C-f→C-g, the `break_chars` fix) are gone.                                                                                                           | `rpm -V rlwrap` is clean, and the file maps `'\C-f' => \&fzf_history` again. rlwrap 0.47.1 was installed 2026-01-21.                                                                              | The C-g fzf search probably no longer works. The `-c` + `handle_hotkeys` crash (rlwrap issue #211, "Unmatched [ in regex") is probably back. **Editing system files is not a sustainable install method.** |
| B5  | The `-c` flag changes word breaking: `/` and `.` stop being word breaks. In WL, `/` and `.` are parts of `//`, `/.`, `/@`, `.`.                                                                              | Tested: with `-c`, `x//Simp<TAB>` completes nothing. Without `-c`, it gives `x//Simplify`.                                                                                                        | Completion fails after the most common postfix and map operators.                                                                                                                                          |
| B6  | History goes to `~/.math_history`. The README says "I don't recall which code determines this". rlwrap names it `~/.<command>_history`, after the basename of the wrapped program.                           | `man rlwrap` (FILES); `~/.math_history` exists.                                                                                                                                                   | If `MATH_EXE` is changed to `wolfram`, history silently moves to `~/.wolfram_history`.                                                                                                                     |
| B7  | Kernel options outside the allow-list are dropped with a warning. Non-interactive options (`-script`, `-version`, `-licenseinfo`, `-wstp`, …) still run under rlwrap, with `-rawterm` added.                 | Code                                                                                                                                                                                              | New or unlisted kernel options can't be used. Wrapping batch modes in rlwrap does nothing useful and can cause trouble.                                                                                    |
| B8  | `MATH_EXE` and the word-list path are hard-coded. A missing word file gives only an rlwrap warning.                                                                                                          | Code; tested `rlwrap -f /nonexistent`                                                                                                                                                             | Installing means editing the script.                                                                                                                                                                       |
| B9  | `~/bin/mmath` (installed) is older than the repo version (the help text differs).                                                                                                                            | `diff ~/bin/mmath mmath`                                                                                                                                                                          | No install step keeps them in sync.                                                                                                                                                                        |

### The completion word list (`mma_words`)

- It holds 1061 **named characters** (`AAcute`, `Alpha`, `FormalScriptCapitalR`, …,
  lines 1–216) mixed with 6982 **symbols**. In Mathematica, named characters are
  only typed as `\[Name]`, yet today `A<TAB>` offers `AAcute ABar ACup …`.
- Compared with `Names["System`*"]` from the installed 15.0.1 kernel (7934 names):
  **1148 current symbols are missing** (e.g. `AllMatch`, `Adjugate`,
  `AlternatingHarmonicNumber`) and **195 entries no longer exist**. One entry has
  a stray comma (`$WolframUUID,`).
- A complete source for named characters ships with Mathematica:
  `SystemFiles/FrontEnd/TextResources/UnicodeCharacters.tr` (1165 `\[...]` entries).

### Why completion mixes files and symbols (the reported problem)

C1. **`-c` adds file names to the same candidate list as the `-f` words.**
    Tested: with a file `Plotdata.csv` in the directory, `Plo<TAB>` beeps. It
    then completes the common prefix `Plot`, and a second TAB lists both `Plot`
    and `Plotdata.csv`. rlwrap does not know about context.

C2. **Without `-c`, strings get symbol completion.** Tested:
    `Import["Plo<TAB>` → `Import["Plot"`.

C3. **`-r` adds every word seen in input and output** (message text, numbers,
    banner words) to the list.

C4. **Named characters are listed alongside symbols** (see above).

C5. **`-c` breaks completion after `//`, `/.`, `/@`** (B5).

rlwrap's own man page names this limit: *"It doesn't know anything about
command's internal state, which makes context-sensitive completion impossible."*
Its filter API still provides enough to get most of the way (section 3).

### Documentation

- The README describes rlwrap's single-letter flags (`--no-c`, `--no-r`, `--no-z`,
  `--no-f`). It does not describe what the user gets.
- It mixes user docs with personal notes ("I think I also edited these files",
  which files Mathematica's installer wrote to `/opt`). It duplicates
  `development_notes.md` almost word for word.
- The "Usage" section is a pasted copy of the help text, and the two have
  already diverged (B1, B9).
- The "Bugs" section sends the reader to `development_notes.md` for the rlwrap
  0.47 bug, but the notes describe the `break_chars` workaround, not the bug.
- Upstream status: rlwrap issue #211 was **closed on 2025-10-25** (fix commit
  `1ce777b`). **rlwrap 0.48** came out in November 2025 and adds
  `--break-chars='precisely:...'` for full control of word breaks. Fedora 42
  still ships **0.47.1**.
- There is no LICENSE file.

### Two rlwrap 0.47.1 quirks found while testing

- `-z /absolute/path/to/filter` fails: rlwrap puts its filter directory in front
  (`Cannot exec filter '/usr/share/rlwrap/filters//tmp/...'`). A filter of our
  own must be run with `RLWRAP_FILTERDIR=<our dir> rlwrap -z <name>`. It then
  needs `use lib "/usr/share/rlwrap/filters"` (Perl) or a `sys.path` entry
  (Python) to find `RlwrapFilter.pm` / `rlwrapfilter.py`.
- A filter's completion handler is only called if completion is turned on. rlwrap
  0.46+ binds TAB to self-insert when no `-f`/`-c` is given. So pass at least one
  `-f` (the symbol list).

---

## 2. Phase 1: Cleanup release (little or no change in behavior)

Branch `cleanup`; then merge and tag `v0.1.0`.

### Script

- [x] Quote the help heredoc (`<<'EOF'`). Fixes B1.
- [x] Switch the shebang to `#!/usr/bin/env bash` (decided). Build the kernel
      argv in an array (`args+=("$1")`; `exec rlwrap "${rl[@]}" "$kernel"
      "${args[@]}"`), without `eval`. Fixes B2. Stay within bash 3.2 features
      (no associative arrays, no `${var,,}`), so macOS's system bash still
      works.
- [x] Add `--dry-run`, which prints the full command (one shell-quoted argument
      per line) and exits. This is useful for docs, debugging and tests.
- [x] Find the kernel in this order: `--kernel PATH`, then `$MMATH_KERNEL`, then
      `math` on `PATH`, then `wolfram`. Give a clear error if none is found.
      Fixes B8.
- [x] Find the word list in this order: `$MMATH_DATA_DIR`, then the script's own
      directory, then `${XDG_DATA_HOME:-~/.local/share}/mmath`, then
      `~/.Wolfram/mma_words` (the old location). Warn once if none is found.
- [x] Run rlwrap with `-C mmath -H ~/.mmath_history` (decided). Fixes B6: the
      history file no longer depends on the kernel's name, and `$if mmath`
      works in `~/.inputrc`. On first run, if `~/.mmath_history` doesn't exist,
      copy `~/.math_history` to it. Copy rather than move, so the old file
      stays as a backup.
- [x] Check for `rlwrap` and `fzf` at startup. If `fzf` is missing, skip the
      hotkey instead of failing.
- [x] Add `--version` and a `VERSION` variable.
- [x] Remove `-rawterm` from `MK_OPTS`, since it is always added.

### Docs

- [x] Correct the `--no-r` description (B3).
- [x] Rewrite the README for users (outline below). Move installer trivia, the
      `/usr/share` edits and the Perl `split_off_last_word` story into
      `development_notes.md`.
- [x] Replace the pasted "Usage" block with "run `mmath --help`" plus a short
      list of examples, so the two can't drift apart again.
- [x] Fix the "Bugs" section: issue #211 is fixed in rlwrap 0.48. State which
      setups are affected.
- [x] Explain the history file location (B6).
- [x] Add an MIT LICENSE (decided).

### Tooling

- [x] Add `install.sh` (or a `Makefile` with `PREFIX ?= ~/.local`). It copies the
      script and data files, and later the filter. Fixes B9.
- [x] Add `test/args.sh`, which runs `mmath --dry-run` with tricky arguments
      (`-run 'Print["a, b"]'`, `$`, backticks, `-initfile=foo.m`) and compares
      the argv. It doesn't need the kernel.
- [x] Run `shellcheck` (now installed).

### Phase 1 notes (done 2026-12-08)

- The word list is also looked up in `../share/mmath` relative to the script
  (after the script's own directory). This makes any `PREFIX` work without
  editing paths.
- `--dry-run` doesn't require rlwrap to be installed and has no side effects
  (no history copy), so `test/args.sh` runs anywhere.
- `-rawterm` given by the user is accepted silently (it's always added).
- `install.sh` warns when another `mmath` comes first on `PATH`, and has
  `--uninstall`.
- ShellCheck 0.10 is now installed; all scripts are clean. `test/args.sh`
  (43 checks) also passes under bash 3.2.57, run with podman's
  `docker.io/library/bash:3.2` image.
- Checked on rlwrap 0.47.1: `$if mmath` blocks in `~/.inputrc` work; the stock
  `handle_hotkeys` fzf search crashes with `-c` (#211) and works with `--no-c`.
  The stock filter also prints `grep: ~/.inputrc: No such file` when there is
  no `~/.inputrc`; Phase 2's own filter removes both problems.
- `old/` (untracked old copies of the script) was left alone.

### Proposed README outline

1. **mmath**: one paragraph. "An interactive terminal for Mathematica's kernel:
   line editing, persistent history, fuzzy history search, TAB completion of
   Mathematica names, colored prompt. It runs the `math` kernel under
   [rlwrap]." Add one line on the name: if Wolfram Language is installed,
   `math` is probably already on your PATH as Wolfram's kernel; this is a
   different program that runs it, hence `mmath`.
2. **Quick start**: dependencies (`rlwrap`, optional `fzf`), `./install.sh`, `mmath`.
3. **Using it**: a table of keys (TAB, Up/Down, Ctrl-R for fzf search, C-^ for the
   editor if enabled). What TAB completes in which context. Where history lives.
4. **Options**: the feature-named flags (section 3).
5. **Configuration**: environment variables (`MMATH_KERNEL`, …), the
   `$if mmath` block in `~/.inputrc`, and the startup tip
   `$AllowDataUpdates = False`.
6. **How it works**: rlwrap, the filter, `mmath --dry-run`, `--rlwrap-opts` for
   passing raw rlwrap options. This is where rlwrap is explained in full, for
   anyone who wants to tune it, without making the rest of the README about
   rlwrap.
7. **Troubleshooting / known issues**: rlwrap version notes and terminal
   quirks.

---

## 3. Phase 2: Better completion and feature-named flags (still rlwrap)

Branch `completion`; then merge and tag `v0.2.0`.

### Phase 2 notes (done 2026-12-08)

What was built, and decisions made along the way (sensible defaults, not
asked):

- **Layout:** data lives in `share/` in the repo (`symbols.txt`,
  `named_chars.txt`, `mmath.inputrc`, `session.wl`, `filters/mmath_filter`)
  and is installed as `$PREFIX/share/mmath/`. mmath looks in
  `$MMATH_DATA_DIR`, `<script dir>/share`, `<script dir>/../share/mmath`, then
  `$XDG_DATA_HOME/mmath`; `~/.Wolfram/mma_words` is the last fallback. The
  repo's `mma_words` is removed.
- **Word breaks and quotes:** instead of rlwrap 0.48's `--break-chars`, the
  filter sends `tweak_readline_oob` at startup (works on 0.47.1): break
  characters are everything except letters, digits, `$` and `` ` ``, and `"`
  is a readline quote character. So `$Vers` is one word, and inside an open
  string the whole path is one word (readline also adds the closing `"`
  after a single file match). No odd fragments.
- **Cursor position:** rlwrap passes the whole line, not the text before the
  cursor; the filter assumes the cursor is at the end or after the last
  occurrence of the word. Documented as a known issue.
- **Contexts:** `symbols.txt` also holds the qualified `Developer`` names.
  `Dev<TAB>` offers the context `Developer``; a word containing `` ` ``
  completes qualified names (`Developer``, `System``, `Global``).
- **Empty word in code** (TAB right after `[`) offers nothing, instead of all
  ~8000 names. After `\[` it offers all named characters.
- **Single named character** gets its closing `]` (`\[Alph` → `\[Alpha]`).
- **The per-session inputrc** is written by mmath into the session directory:
  `$include` of `mmath.inputrc`, then the user's `$INPUTRC`, `~/.inputrc` or
  `/etc/inputrc`, then `"\C-r": rlwrap-hotkey` if fzf is used. The order
  differs from the earlier plan (user file first): mmath's settings come
  first so the user's win, and the Ctrl-R binding comes last so it lands in
  the user's keymap (e.g. after `set editing-mode vi`). INPUTRC is set
  whenever the data directory exists, not only when fzf is found, so the
  3.6 settings always apply.
- **Session directory:** `mktemp -d $XDG_RUNTIME_DIR/mmath.XXXXXX` (falls
  back to `$TMPDIR` or `/tmp`). Because it must be removed on exit, mmath now
  runs rlwrap as a child (with an EXIT trap) instead of `exec`.
- **Session hook (3.4, option 2):** kept; testing found no problems. Several
  `-run` options work, so the hook's `-run` simply comes before the user's.
  It is loaded inside `Block[{$ContextPath = {"System`"}}, Get[...]]` so its
  own names can't resolve to the user's Global` symbols. It leaves out
  Module temporaries (`x$123`).
- **Without python3** (or without rlwrap's `rlwrapfilter.py`), mmath warns
  and falls back to `-f symbols.txt` only: no file, named-character or
  session completion, and readline's Ctrl-R.
- **Flags:** as in 3.5. Unknown `--options` are an error (likely a typo of
  an mmath option); unknown single-dash options and bare words go to the
  kernel with a note. `--rlwrap-opts` is split at whitespace with
  `read -a` (no eval, no quoting).
- **fzf:** history newest first without duplicates, the current line as the
  query, `--scheme=history` (retried without it for old fzf), full screen.
- **Tests:** `test/args.sh` (90 checks, fake programs on its own PATH, passes
  on bash 5.2 and 3.2.57) and `test/test_filter.py` (35 unit tests).
  End-to-end checks with pexpect and the real kernel are described in
  `development_notes.md`.
- **`~/.inputrc`:** backed up to `~/.inputrc.bak-mmath`; the old
  rlwrap-hotkey block (C-g/C-f lines and their comments) removed.

### 3.1 Ship our own rlwrap filter instead of editing `/usr/share`

Add `filters/mmath_filter`, written in Python (decided) on top of the
`rlwrapfilter.py` module that ships with rlwrap. The filter puts
`/usr/share/rlwrap/filters` on `sys.path` to import it. `install.sh` copies the
filter to `~/.local/share/mmath/filters/`. mmath runs it as
`RLWRAP_FILTERDIR=~/.local/share/mmath/filters rlwrap -z mmath_filter …`
(see quirks above). One filter does everything, so there is no `pipeline`
filter, which has its own filter-directory bug before 0.48:

- **Hotkey handler**: fzf history search, with the logic copied from
  `handle_hotkeys`, bound to whatever key the user chooses. This removes both
  `/usr/share` edits (B4) and the #211 crash. Our filter controls its own word
  splitting, so `RLWRAP_BREAK_CHARS` no longer matters.
- **Completion handler**: context-aware (3.2).
- **Echo handler**: recolor the line after Enter (Phase 3, section 4).

Key binding (decided): **Ctrl-R → fzf**, bound with `"\C-r": rlwrap-hotkey`
in a bundled `mmath.inputrc`. mmath sets `INPUTRC` to that file only when fzf
is found. The file `$include`s `~/.inputrc` (or `/etc/inputrc` if that is
missing) and then adds mmath's bindings. The filter's hotkey handler runs fzf
for `\C-r` and returns other keys unchanged. Today `~/.inputrc` binds
`"\C-g": rlwrap-hotkey` globally; remove that line in this phase (approved,
see the top of this file).

Readline defaults, checked with `INPUTRC=/dev/null bash --norc -ic 'bind -p'`:
`\C-g` abort, `\C-r` reverse-search-history, `\C-s` forward-search-history
(usually eaten by terminal flow control), `\er` revert-line, `\es` unbound,
`\C-o` operate-and-get-next (rlwrap uses C-o as accept-line-and-forget).

### 3.2 Context-aware completion: tested and works

Tested on rlwrap 0.47.1: the completion handler receives the whole line plus the
prefix. A filter that counted unclosed `"` returned file candidates inside a
string and symbol candidates outside one. Planned rules:

| Context (from the line up to the cursor) | Candidates                                                                   |
| ---------------------------------------- | ---------------------------------------------------------------------------- |
| Inside an open string `"...`             | File names, relative to the kernel's cwd (`$filter->cwd`, read from `/proc`) |
| Right after `\[`                         | Named characters only, e.g. `\[Alph` → `Alpha]`                              |
| Starts with `$`                          | `$`-symbols only                                                             |
| Contains `` ` ``                         | Context-qualified names                                                      |
| Otherwise                                | System symbols + user symbols (3.3)                                          |
| Inside a comment `(* ...`                | Nothing                                                                      |

Then:

- Drop `-c` (fixes C1 and B5) and `-r` (fixes C3; decided). Keep `-f` only to turn
  completion on, pointing at the symbol list.
- File names inside strings will contain `.`, `-` and `/`, which stay word
  breaks. The filter has to return the right fragments. If the fragments look
  odd in the candidate list, use rlwrap 0.48's
  `--break-chars='precisely:...'`, or `tweak_readline_oob(...)`. This needs a
  short experiment.

### 3.3 Generate the word lists from the user's own kernel

- [x] `tools/make-wordlists.wls` writes `symbols.txt` (from `Names["System`*"]`)
      and `named_chars.txt` (from `UnicodeCharacters.tr`). Run it at install
      time. Commit a generated copy as a fallback and record the kernel version
      in its header.
- [ ] Later: `options.tsv` (from `Options[sym]` for each System symbol), so that
      `Plot[f, {x,0,1}, Plot<TAB>` offers `PlotRange`, `PlotStyle`, … first. The
      filter finds the innermost open `head[`. **Not done in Phase 2:** readline
      sorts the matches itself, so "first" can't be had; the only gain would be
      hiding non-options, which also hides symbols you may want. Option names
      are System symbols, so they already complete.

### 3.4 User-defined symbols (decided: kernel hook, option 2)

The goal is for `myFun<TAB>` to complete names defined in the session.

**Decision:** use option 2, on by default, off with `--no-session-completion`.
If testing shows real problems, fall back to option 1 and write down why.
Design:
- The hook writes the names to a per-session temp file (e.g. under
  `${XDG_RUNTIME_DIR:-/tmp}/mmath-$$/`), which mmath removes on exit.
- The hook only rewrites the file when the names changed.
- The filter only reads that file at TAB time; it never waits on the kernel.

Measured in Mathematica 15.0.1:
- Setting `$Post` costs nothing measurable at startup.
- With 5011 Global` names, `Names["Global`*"]` takes ~9.5 ms, and writing the
  file with `WriteString` takes ~15 ms (`Export[..., "Lines"]` takes ~30 ms).
- A typical session costs well under 1 ms per input.

Things to verify while building it:
- Whether `$Post` runs for `;`-terminated input.
- How to install the hook without clobbering the user's own `-run`: does the
  kernel accept several `-run` options? Otherwise prepend to the user's `-run`
  command, or use `-initfile`, checking whether that skips `init.m`.
- Chaining with a `$Post` the user already has.

Options considered, cheapest first:

1. The filter learns names from input lines that look like definitions
   (`name =`, `name[...] :=`). Pure heuristic; no kernel involvement.
2. **The kernel exports its names itself.** At startup, mmath runs
   `-run 'mmath`Install[file]'`, which sets `$Post` so that after each evaluation
   the kernel writes `Names["Global`*"]` to a temp file. The filter reads that
   file. `In`/`Out` numbering and `%` are untouched. To check: whether `$Post`
   runs for `;`-terminated input, cost with many symbols, and how to chain with
   a user's own `$Post`.
3. `cloak_and_dagger` (a filter method that sends a hidden query to the kernel
   and reads the reply). This creates a hidden `In[n]`, so it needs `$Line--`
   tricks. I would avoid it.

### 3.5 Flags: name them by feature

| Today                  | Proposed                                                | Notes                                            |
| ---------------------- | ------------------------------------------------------- | ------------------------------------------------ |
| `--no-f`               | `--no-symbol-completion`                                |                                                  |
| `--no-c`               | `--no-file-completion`                                  | Now means "no file names inside strings"         |
| `--no-r`               | removed (decided); accepted and ignored for one release | `-r` itself is dropped; 3.4 replaces it          |
| `--no-z`               | `--no-fzf`                                              | Or `--no-history-search`                         |
| `-p`, `--prompt-color` | unchanged; also accept `--prompt-colour`                |                                                  |
| —                      | `--kernel PATH`, `--history-file FILE`                  |                                                  |
| —                      | `--no-session-completion`                               | Turns off the kernel hook in 3.4                 |
| —                      | `--dry-run`, `--version`                                | (from Phase 1)                                   |
| —                      | `--rlwrap-opts 'OPTS'`                                  | Escape hatch for passing raw rlwrap options      |
| —                      | `--`                                                    | Everything after it goes to the kernel unchanged |

- Keep `--no-c/-f/-r/-z` as quiet, deprecated aliases for one release.
- Pass unknown single-dash options to the kernel with a note, instead of
  dropping them. Run "exit right away" and batch options (`-script`, `-version`,
  `-licenseid`, `-licenseinfo`, `-machineid`, `-machineinfo`, `-activate`,
  `-wstp`) directly, without rlwrap or `-rawterm`.

Draft help text, to show the tone:

```
mmath — interactive terminal for the Mathematica kernel

Usage: mmath [options] [kernel options] [-- kernel args]

Line editing and history work as in bash (Up/Down). TAB completes
Mathematica names, \[named characters], names you define, and file names
inside "strings". Ctrl-R searches your history with fzf (or with readline's
own search if fzf isn't installed).

Options:
  -p, --prompt-color COLOR   Color of the In[n]:= prompt (default: Cyan).
                             Capitalized = bold; or an ANSI spec like '1;31'.
      --no-symbol-completion Don't complete Mathematica names.
      --no-file-completion   Don't complete file names inside strings.
      --no-fzf               Keep readline's own Ctrl-R search instead of fzf.
      --no-session-completion
                             Don't complete names defined in this session.
      --kernel PATH          Kernel to run (default: $MMATH_KERNEL, else math).
      --history-file FILE    (default: ~/.mmath_history)
      --dry-run              Print the command mmath would run, and exit.
      --rlwrap-opts OPTS     Extra rlwrap options (advanced; see README).
  -h, --help, --version

Kernel options are passed through unchanged, e.g. -initfile FILE, -noinit,
-run CMD. Batch and info options (-script, -version, -licenseinfo, ...) run
the kernel directly.

Examples:
  mmath -run 'Print["Hello, world!"]'
  mmath -p yellow -initfile foo.m
```

### 3.6 Cheap readline wins (bundled `mmath.inputrc`)

- `set blink-matching-paren on`: the cursor briefly jumps to the matching `[` or
  `(`. Helpful with WL's nested brackets.
- `set show-all-if-ambiguous on`, `set colored-completion-prefix on`,
  `set completion-ignore-case off`, and `"\e[Z": menu-complete-backward`
  (Shift-Tab).

---

## 4. Phase 3: Color within rlwrap (output, and input after Enter)

Branch `color`; then merge and tag `v0.3.0`. This phase still uses only bash,
rlwrap and the Python filter from Phase 2.

### 4.1 What rlwrap can and can't do

| Technique                                                                     | Status                                                                                                                                                                                                                                                          |
| ----------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Recolor the submitted line after Enter**, using the filter's `echo_handler` | **Tested**: rlwrap shows the handler's text in place of the line. The handler can run the line through Pygments (or simple regexes) and return ANSI-colored text. You type in plain text, and the line turns colored once submitted. Scrollback stays readable. |
| **Color the output**, using `output_handler`                                  | Doable: color `Out[n]=` like the prompt and messages (`Power::infy: ...`) in red/yellow. Output arrives in chunks, so this needs care; the API documents how.                                                                                                   |
| **Highlight in an external editor** with `-m -M .wl`                          | rlwrap's multi-line mode: Ctrl-^ opens the current input in `$RLWRAP_EDITOR`, in a temp file named `*.wl`. Vim and Emacs highlight it there. Good for long inputs.                                                                                              |
| Live highlighting while typing                                                | **Not possible.** readline has no hook for coloring the edit buffer (only `rl_redisplay_function`, which rlwrap doesn't expose), and rlwrap has no such feature.                                                                                                |

### 4.2 Output coloring: tasks

- [x] Color `Out[n]=` (and `Out[n]//Form=`) to match the prompt, so outputs are
      easy to find when scrolling back.
- [x] Color messages (`Power::infy: …`) and the `General::stop` line in a
      warning color.
- [x] Color the output expression itself: numbers, operators, brackets,
      built-in names (from `symbols.txt`). Inserting ANSI codes doesn't move
      any characters, so 2D layout (exponents on the line above, fractions)
      stays intact. Limits:
      - The terminal default `OutputForm` prints strings without quotes, so
        strings look like symbols.
      - Tokens split across 2D lines may get odd colors.
      - Users who want exact coloring can set `$PrePrint = InputForm`, which
        prints one line per output.
- [x] Buffer output to whole lines before coloring (output arrives in chunks).
      Don't wait for the next prompt, so long `Print` loops still stream.
- [x] Recolor the input line after Enter (echo handler), with the same colorer.
- [x] ~~Use Pygments when it's installed. Otherwise fall back to a small regex
      colorer.~~ Changed: one small built-in tokenizer only (see the notes
      below).
- [x] Add `--color=auto|always|never` and respect the `NO_COLOR` environment
      variable.
- [x] Optional: `-m -M .wl`, so Ctrl-^ edits long input in `$EDITOR` with
      syntax highlighting. Documented as `--rlwrap-opts '-m -M .wl'`, not on
      by default (see the notes below).

---

### Phase 3 notes (done 2026-12-08)

Decisions made along the way (sensible defaults, not asked):

- **No Pygments.** The plan said to use Pygments when installed, with a
  regex colorer as fallback. Only the small built-in tokenizer is used:
  Pygments' `MathematicaLexer` would need the same fixes anyway (builtins
  from `symbols.txt`, `$Name`, `*^`), two colorers would color differently
  depending on what happens to be installed, and the tokenizer is enough
  for one line of input or output at a time. Users can change colors with
  `MMATH_COLORS` (`kind=SGR` items, as in `LS_COLORS`).
- **Which output is colored:** only `Out[n]=` blocks (as expressions) and
  message names. `Print` output is left alone, so prose isn't colored as
  code. Because 2D lines come *above* the label, lines that start with a
  space after a blank line are held back until it's clear whether a label
  follows. The start of a line that could still become a label is held
  until the rest arrives; anything still held at a prompt is prepended to
  the prompt (prompts can't contain newlines, so held whole lines go out
  out-of-band instead). Output without a newline (`WriteString` progress)
  still streams. A test splits every sample at every position and checks
  that the visible text never changes.
- **Palette:** the 16 basic ANSI colors, so terminal themes apply: names
  blue, numbers magenta, strings green, comments gray, patterns and slots
  cyan, message names bold red, `Out[n]=` in the prompt's color, operators
  plain.
- **`--color`:** `auto` (default) colors when stdout is a terminal, `TERM`
  isn't `dumb` and `NO_COLOR` is unset; `--color` alone means `always`.
  With color off the prompt is plain too, unless `-p` was given.
- **`-m -M .wl` not on by default:** `-m` makes ` \ ` in typed input mean a
  newline, and the kernel reads the edited text line by line (an expression
  continues only while incomplete; checked), so it's better as an opt-in
  through `--rlwrap-opts`.
- **Checked on screen:** pexpect plus the `pyte` terminal emulator (in a
  scratch venv) showed the recolored input line replacing the typed one,
  colored `Out[n]=` blocks including 2D lines above the label, red message
  names, plain `Print` output, and no color at all with `--color=never`.
  `Input["Name? "]` prompts and streamed `WriteString` output still work.
- **Tests:** `test/test_filter.py` 55 tests; `test/args.sh` 105 checks
  (bash 5.2 and 3.2.57).

---

## 5. Phase 4: Highlighting while you type (leaves rlwrap)

**Deferred (2026-12-08): don't start this phase without the user's go-ahead.**
It is kept here as research.

Branch `pt-frontend`. Start with spikes; release only once it handles the
everyday cases.

### 5.1 Live highlighting needs another line editor. Options:

| Option                                                             | Live highlighting                                   | Completion                                         | Kernel I/O                                                                                 | Effort        | Notes                                                                                                                                                   |
| ------------------------------------------------------------------ | --------------------------------------------------- | -------------------------------------------------- | ------------------------------------------------------------------------------------------ | ------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **A. Python prompt_toolkit + pexpect driving `math -rawterm`**     | Yes (Pygments)                                      | Full control, context-aware, menu                  | Native terminal output (2D OutputForm, messages, `In/Out`)                                 | Medium        | **Recommended.** All parts are installed here; Fedora packages: `python3-prompt-toolkit`, `python3-pygments`, `python3-pexpect`.                        |
| B. prompt_toolkit + `wolframclient` (WSTP)                         | Yes                                                 | Full, can query the kernel directly                | Expressions, not terminal text: `In/Out`, `Print` streaming and interrupts must be rebuilt | High          | `wolframclient` 1.4 ships with Mathematica (`SystemFiles/Components/WolframClientForPython`). Better for a future rich client than for a terminal REPL. |
| C. `jupyter console` + WolframLanguageForJupyter kernel            | Probably (Pygments, if the kernel declares a lexer) | Depends on the kernel's `complete_request` support | Jupyter messages; graphics become images or placeholders                                   | Low (no code) | Unverified. Worth a 30-minute try as a baseline. Heavy dependencies.                                                                                    |
| D. Rust (reedline) or Julia (ReplMaker.jl + MathLink.jl) front end | Yes                                                 | Yes                                                | WSTP or pty                                                                                | High          | Julia startup time makes it a poor fit as the default.                                                                                                  |
| E. Emacs comint (`wolfram-mode`, `xah-wolfram-mode`)               | Yes                                                 | Yes                                                | pty                                                                                        | —             | Outside this project's scope; worth a README mention.                                                                                                   |

Prior art:

- **mathicsscript** (Mathics3) is a prompt_toolkit REPL with highlighting
  through *mathics-pygments* and completion that includes `\[Sigma]`-style
  names. It runs Mathics, not Wolfram's kernel, but its lexer and completer
  design can be borrowed. Check its license before copying code.
- **MathLine** (rljacobson) is a C++ command-line front end for the
  Mathematica kernel.
- Pygments' built-in `MathematicaLexer` works but is crude. Tested on 2.18: all
  names get the same color (no difference between builtins and user symbols),
  `$Version` is lexed as an error token plus `Version`, and `1.5*^-3` is split
  apart. A small subclass that marks names from `symbols.txt` as
  `Name.Builtin`, and handles `$Name`, patterns (`x_`, `x__`), slots (`#`, `#1`,
  `##`) and `\[Name]`, would fix this. Alternatively use
  `pygments-mathematica` or `mathics-pygments`.

---

### 5.2 Design sketch (option A)

- Start `math -rawterm` under `pexpect` with pty echo turned off. Read output
  until a `In[n]:= ` prompt appears (or until output stalls without a trailing
  newline; rlwrap uses the same rule).
- At an `In[n]:=` prompt, read input with `PromptSession`:
  - live highlighting through `PygmentsLexer(WLLexer)`
  - matching-bracket highlighting (`HighlightMatchingBracketProcessor`)
  - a context-aware `Completer` with the same rules as 3.2, shown in a popup
  - history in a file; import `~/.math_history` on first run
  - built-in Ctrl-R search, plus a key that runs `fzf` via `run_in_terminal`
  - fish-style suggestions from history (`AutoSuggestFromHistory`), optional
  - **real multi-line editing**: Enter submits if brackets, strings and comments
    are balanced, and inserts a newline otherwise (like IPython)
- At any other prompt (`Input[]`, `InputString[]`, the `Interrupt>` menu after
  Ctrl-C, `Dialog[]`), show a plain line prompt and pass the input through.
- Ctrl-C during evaluation sends SIGINT to the kernel and shows its interrupt
  menu.
- Stream kernel output as it arrives (long `Print` loops), with optional output
  coloring as in Phase 3 (section 4).

### 5.3 Spikes, in order

1. A minimal loop: prompt → kernel → print output. Check `Print`, messages,
   2D output, `Out[n]//Form=`, and `Quit`.
2. Interrupts: Ctrl-C during `Pause[10]`, and the `Interrupt>` choices (abort,
   continue, inspect).
3. Multi-line input: sending a balanced multi-line expression to `-rawterm`.
   Does the kernel read it as one `In[n]`?
4. UTF-8: does typing `α` or pasting `\[Alpha]` round-trip? (`$CharacterEncoding`)
5. User-symbol completion via the `$Post` export (3.4, option 2).
6. Baseline comparison: try option C (`jupyter console`) for 30 minutes.

### 5.4 Nice-to-haves after that

- Notebook-style aliases: `Esc a Esc` → `α`, and `\alpha` → `α`. This would
  replace the LaTeX macros in `~/.inputrc`, which your notes say handle UTF-8
  badly.
- Show `Options[...]` or `::usage` in a toolbar for the symbol under the cursor.
- Theme and colors set in a config file (`~/.config/mmath/config.toml`).
- Keep the rlwrap version as a fallback (`--ui=rlwrap`) for systems without
  Python packages.

---

## 6. Open questions

None for Phases 1–3. Everything asked so far is recorded under "Decisions so
far" and in the status section at the top.

## 7. Implementation notes (things learned while testing)

- **Testing rlwrap without a person at the keyboard:** drive it with `pexpect`
  (installed) and the wrapped command
  `sh -c 'while printf "In> "; read l; do echo "got:$l"; done'`. rlwrap needs
  a command that prints a prompt. Send `\t` and read `child.before`. The
  experiment scripts from the review are in the scratchpad, which may be gone.
- **TAB only completes if a word list is given** (`-f FILE`); a filter alone is
  not enough (rlwrap 0.46+).
- **rlwrap 0.47.1 can't run a filter by absolute path.** Use
  `RLWRAP_FILTERDIR=<dir> rlwrap -z <name>`. The filter then has to find
  `rlwrapfilter.py` itself: search `/usr/share/rlwrap/filters`, Homebrew's
  `$(brew --prefix)/share/rlwrap/filters` and `/usr/local/share/rlwrap/filters`.
- **The echo handler's return value replaces the submitted line on screen**
  (tested), so recoloring after Enter works.
- **Context detection tested:** counting unclosed `"` in the line before the
  cursor correctly switched between file and symbol candidates.
- **Running the kernel from scripts:** `/usr/local/bin/math -noprompt -run
  'expr; Exit[]'` works without a terminal. It was used to export
  `Names["System`*"]` (7934 names in 15.0.1).
- **Named characters source:**
  `/usr/local/Wolfram/Wolfram/15.0/SystemFiles/FrontEnd/TextResources/UnicodeCharacters.tr`
  (1165 `\[...]` entries). Find it relative to `$InstallationDirectory` rather
  than hard-coding the version.
- **ShellCheck isn't installed.** Options: ask the user to run
  `! sudo dnf install ShellCheck`, or use `pip install shellcheck-py` in a
  throwaway venv in the scratchpad. If neither works, skip it and say so.
- **Pygments 2.18's `MathematicaLexer`** doesn't tell builtins apart and
  mis-lexes `$Name` and `*^`. Phase 3 should subclass it (see 5.1, "Prior
  art").

## Sources

- `man rlwrap` and `RlwrapFilter(3pm)` (rlwrap 0.47.1, installed)
- rlwrap issue #211: https://github.com/hanslub42/rlwrap/issues/211
- rlwrap releases: https://github.com/hanslub42/rlwrap/releases
- Kernel command-line options: https://reference.wolfram.com/language/ref/program/wolfram.html
- mathicsscript: https://github.com/Mathics3/mathicsscript/
- MathLine: https://github.com/rljacobson/MathLine
- prompt_toolkit REPL tutorial: https://python-prompt-toolkit.readthedocs.io/en/master/pages/tutorials/repl.html

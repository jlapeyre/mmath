# mmath

A terminal interface to Mathematica for GNU/Linux (and possibly MacOS)

## Installation

Copy the executable `mmath` to a directory on your path.

Copy `mma_words` to `~/.Wolfram/mma_words`. This is a list of words to use for tab completion.

### Readline configuration `~/.inputrc`

The inputrc file is the initialization file for the GNU Readline library, which provides command-line editing capabilities in various programs, most notably shell environments like Bash. This file allows users to customize the behavior of readline-enabled applications by defining key bindings, setting options, and configuring various aspects of the command-line interface.

Change `~/.inputrc` to use `C-g` as the rlwrap hotkey
```shell
# Use fzf to search history in rlwrap
#"\C-f": rlwrap-hotkey
"\C-g": rlwrap-hotkey
```

I think I also edited these files
```
/usr/share/rlwrap/filters/handle_hotkeys
/usr/share/rlwrap/filters/handle_hotkeys.py
```
changing `\C-f` to `\C-g`.

## How to use `mmath`

Run the program like this
```shell
> mmath
```

For help
```shell
> mmath --help
```


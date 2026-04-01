# mmath

A terminal interface to Mathematica for GNU/Linux (and possibly MacOS)

This repo provides `mmath`, a script that configures `rlwrap` to provide a more featureful REPL than Mathematica's native REPL.

## Platforms

Developed on Fedora linux. `mmath` may work on other platforms as well

## Dependencies

* Mathematica, including the native REPL, `math`.
* `rlwrap`
* Unix shell

## Installation

Set the location of your `math` executable at the top of the script `mmath`:
```sh
MATH_EXE=/usr/local/bin/math
```

Copy the executable `mmath` to a directory on your path.

Copy `mma_words` to `~/.Wolfram/mma_words`. This is a list of words to use for tab completion.


The command history is stored in `~/.math_history`. I don't recall which code or configuration determines this location.

## Tips

Put the following line in your `~/.Wolfram/Kernel/init.m` in order to make the start up time faster.
```
$AllowDataUpdates = False;
```

With my installation, upon starting `math`, updates for some databases are checked online before you can give input and get output. These databases are related to the `PacletManager` and are not useful for general use of Mathematica. The delay can be a minute or more.

## Readline configuration `~/.inputrc`

* Note: this is broken for me at the moment. I have not tested the latest version of rlwrap, which should fix the problem. See https://github.com/hanslub42/rlwrap/issues/211.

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

## Bugs

`mmath` doesn't work well with `rlwrap` 0.47, due to a bug in the latter. This is likely fixed
in `rlwrap` 0.48. See [./development_notes.md](./development_notes.md)

See: https://github.com/hanslub42/rlwrap/issues/211

## Usage

```
mmath – REPL features for Mathematica's CLI (math)

Usage:
  mmath [wrapper options] [Mathematica options]

`mmath` configures `rlwrap` for use with Mathematica's native REPL.

Options configuring `rlwrap`:

  -p COLOR, --prompt-color=COLOR
      Set color of the prompt (default: Cyan). If the color is capitalized,
      use bold styling. Available colors: black, red, green, yellow, blue, cyan, purple, white.
      An ANSI color spec may be used, as well.
      Examples: -p blue, -p '1;31' for bold red.

  --no-c
      Do NOT enable filename completion by TAB in prompts.

  --no-r
      Do NOT enable write/read input history.

  --no-z
      Do NOT enable ctrl-g for fzf-based history search. Enabled by default, using
      rlwrap's -z handle_hotkeys.

  --no-f
      Do NOT enable TAB completion of Mathematica reserved words taken from ~/.Wolfram/mma_words.

  -h, --help
      Show this help and exit.

Mathematica (MathKernel) options:

  Licensing:
    -activate ACTKEY       Activate Mathematica with a key and exit.
    -licenseid             Show your $LicenseID and exit.
    -licenseinfo           Show detailed license info and exit.
    -lmverbose             Print info about MathLM communication.
    -pwfile FILE           Use the password file instead of standard activation.

  Startup:
    -initfile FILE         Run commands from the specified initialization file.
    -noinit                Do not load standard initialization files.
    -run CMD               Execute CMD on startup.

  Execution Mode:
    -script FILE           Run Mathematica in script mode (batch; take code from FILE).
    -noprompt              Hide the usual Mathematica prompt and banners.
    -wstp                  Use WSTP (Wolfram Symbolic Transfer Protocol) only.

  Utility:
    -machineid             Print $MachineID and exit.
    -machineinfo           Print $MachineName and $MachineID (tab-separated), then exit.
    -version               Print Mathematica version and exit.

Additional notes:
  - The -rawterm option is always enabled for the best interactive readline support; you do not need to set it.
  - Any unrecognized/math options not listed above are ignored with a warning.
  - Arguments after a recognized MathKernel option that requires a value (e.g., -initfile myfile) are passed as expected.

Examples:
  mmath -p yellow -initfile foo.m
      Starts Mathematica with a yellow prompt and initialization file foo.m

  mmath --no-f -run 'Print[\\"Hello, world!\\"]'
      Disables word completion, runs a command on startup

  mmath -licenseinfo
      Prints licensing information and exits
```

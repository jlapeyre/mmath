Commandline flags to `math` are found [here](https://reference.wolfram.com/language/ref/program/wolfram.html)

### Modification/configuration of `rlwrap`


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

### A bug

If I use fzf_history *and* the flag `-c` at the same time, then handle_hotkeys exits with an error.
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

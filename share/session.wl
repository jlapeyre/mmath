(* mmath: export the names defined in this session, for TAB completion.

   mmath loads this file at startup with -run 'Get["..."]'. After each
   evaluation it writes the names in $Context and in the contexts on
   $ContextPath (except System`) to $MMATH_SESSION_DIR/names, one per line,
   but only when they changed. mmath's rlwrap filter reads that file when
   you press TAB; it never waits for the kernel.

   It runs through $Post, after any $Post you set in init.m. If you set
   $Post later in the session, completion of your own names stops updating.
   In/Out numbering and % are not affected. *)

Begin["MMath`Private`"];

namesFile = With[{dir = Environment["MMATH_SESSION_DIR"]},
    If[StringQ[dir], FileNameJoin[{dir, "names"}], $Failed]];

lastNames = None;

exportNames[] := Quiet @ Check[
    Module[{names, s},
        names = Union @@ (Names[# <> "*"] & /@
            DeleteCases[Union[{$Context}, $ContextPath], "System`"]);
        (* Leave out Module's temporary symbols, such as x$123. *)
        names = Select[names,
            Not @ StringMatchQ[#, RegularExpression[".+\\$[0-9]*"]] &];
        If[names =!= lastNames,
            lastNames = names;
            s = OpenWrite[namesFile, CharacterEncoding -> "UTF-8"];
            WriteString[s, StringRiffle[names, "\n"], "\n"];
            Close[s]
        ];
    ],
    Null];

If[StringQ[namesFile],
    userPost = If[ValueQ[$Post], $Post, Identity];
    $Post = (MMath`Private`exportNames[]; MMath`Private`userPost[#]) &;
    exportNames[];
];

End[];

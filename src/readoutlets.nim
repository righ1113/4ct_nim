{.compile: "readoutlets.c".}

import
   readutil

const
   RULEFILE* = "data/rules.txt"
   MAXOUTLETS* = 110

type
   tp_outlet* {.bycopy.} = object
      number*:  cint
      nolines*: cint
      value*:   cint
      pos*: array[17, cint]
      low*: array[17, cint]
      upp*: array[17, cint]


proc ReadOutlets*(a1: ptr tp_axle; a2: ptr tp_outlet): cint {.importc, cdecl.}
##  bool DoOutlet(tp_axle *, int, int[], int[], int[], int[], tp_outlet*, int);

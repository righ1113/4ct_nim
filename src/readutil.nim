{.compile: "readutil.c".}

const
   MAXVAL*   = 12
   CARTVERT* = 5 * MAXVAL + 2
   # domain of l_A, u_A, where A is an axle [NewLine]
   INFTY*    = 12
# the "12" in the definition of limited part [NewLine] typedef int tp_vertices [ CARTVERT ] ;

type
   tp_vertices* = array[CARTVERT, cint]
   tp_adjmat*   = array[CARTVERT, array[CARTVERT, cint]]
   tp_axle* {.bycopy.} = object
      low*: tp_vertices
      upp*: tp_vertices

proc doFan*(a1: cint; a2: cint; a3: cint; a4: tp_adjmat) {.importc, cdecl.}
proc copyAxle*(a1: ptr tp_axle; a2: ptr tp_axle) {.importc, cdecl.}
proc printAxle*(a1: ptr tp_axle) {.importc, cdecl.}
proc error*(a1: cstring; a2: cint) {.importc, cdecl.}
proc getAdjmat*(a1: ptr tp_axle, a4: tp_adjmat) {.importc, cdecl.}

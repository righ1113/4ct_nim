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


# ポインタを 1要素分 進めるヘルパープロシージャを定義すると便利
proc      `+`*[T](p: ptr T, offset: int): ptr T = cast[ptr T](cast[uint](p) + uint(offset * T.sizeof))
template `+=`*[T](p: ptr T, offset: int) = (p = p + offset)
proc cMalloc*(size: uint): pointer               {.importc: "malloc", header: "<stdlib.h>".}
proc cFree*(p: pointer)                          {.importc: "free",   header: "<stdlib.h>".}
proc cSscanf*(s: cstring, format: cstring): cint {.importc: "sscanf", header: "<stdio.h>", varargs.}
# proc cPrintf(            format: cstring): cint {.importc: "printf", header: "<stdio.h>", varargs.}


proc doFan*(deg: cint, i: cint, k: cint, adjmat: var tp_adjmat) =
   var
      a = if i == 1: 2 * deg else: deg + i - 1
      b = deg + i
      c, d, e: cint

   if k == 5:
      adjmat[i][a] = b
      adjmat[a][b] = i
      adjmat[b][i] = a
      return
   c = 2 * deg + i
   adjmat[i][a] = c
   adjmat[a][c] = i
   adjmat[c][i] = a
   if k == 6:
      adjmat[i][c] = b
      adjmat[c][b] = i
      adjmat[b][i] = c
      return
   d = 3 * deg + i
   adjmat[i][c] = d
   adjmat[c][d] = i
   adjmat[d][i] = c
   if k == 7:
      adjmat[i][d] = b
      adjmat[d][b] = i
      adjmat[b][i] = d
      return
   e = 4 * deg + i
   adjmat[i][d] = e
   adjmat[d][e] = i
   adjmat[e][i] = d
   adjmat[i][e] = b
   adjmat[e][b] = i
   adjmat[b][i] = e

proc getAdjmat*(A: ptr tp_axle, adjmat: var tp_adjmat) =
   let deg = A.low[0]
   var a, h, i: cint

   for a in 0..<CARTVERT:
      for b in 0..<CARTVERT:
         adjmat[a][b] = -1
   i = 1
   while i <= deg:
      h = if i == 1: deg else: i - 1
      adjmat[0][h] = i
      adjmat[i][0] = h
      adjmat[h][i] = 0
      a = deg + h
      adjmat[i][h] = a
      adjmat[a][i] = h
      adjmat[h][a] = i
      if A.upp[i] < 9:
         doFan(deg, i, A.upp[i], adjmat)
      inc(i)

proc copyAxle*(A: ptr tp_axle, B: ptr tp_axle) =
   let deg5 = 5 * B.upp[0]
   for j in 0..deg5:
      A.low[j] = B.low[j]
      A.upp[j] = B.upp[j]

proc printAxle*(A: ptr tp_axle) {.raises: [].} =
   let deg = A.upp[0]
   try:
      for i in 1..(5 * deg):
         if A.low[i] == 5 and A.upp[i] == INFTY:
            continue
         stdout.write(" ", i, ":", A.low[i])
         if A.low[i] != A.upp[i]:
            if A.upp[i] == INFTY:
               stdout.write("+")
            else:
               stdout.write(A.upp[i])
         stdout.write(" ")
      stdout.write("\n")
      flushFile(stdout)
   except IOError:
      discard

proc error*(message: cstring, lineno: cint) {.noreturn, raises: [].} =
   try:
      flushFile(stdout)
      stderr.write($message, " on line ", lineno, "\n")
      flushFile(stderr)
   except IOError:
      discard
   quit(cint(lineno))

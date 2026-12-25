import
   readutil,
   strutils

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


# ポインタを 1要素分 進めるヘルパープロシージャを定義すると便利
proc      `+`[T](p: ptr T, offset: int): ptr T = cast[ptr T](cast[uint](p) + uint(offset * T.sizeof))
template `+=`[T](p: ptr T, offset: int) = (p = p + offset)

## *******************************************************************
##         doOutlet
## Creates one outlet T from input data. The sign of "number" determines
## whether r(T)=1 or r(T)=-1. The order of arguments X, Y determines sense
## (clockwise/counterclockwise).
## *******************************************************************
proc doOutlet*(A: ptr tp_axle; number: cint; X: array[17, cint]; Y: array[17, cint]; z: array[17, cint];
                     b: array[17, cint]; T: ptr tp_outlet; lineno: cint): bool =
   var
      i: cint
      j: cint
      k: cint
      phi: array[17, cint]
      u: cint
      v: cint
      deg: cint
   var adjmat: tp_adjmat
   getAdjmat(A, adjmat)
   deg = A.low[0]
   T.nolines = z[0] - 1
   T.number = number
   i = 0
   while i < 17:
      phi[i] = -1
      inc(i)
   if number > 0:
      phi[0] = 1
      phi[1] = 0
      T.value = 1
      k = 1
   else:
      phi[0] = 0
      phi[1] = 1
      T.value = -1
      k = 0
   T.pos[0] = 1
   ##  compute phi
   (i, j) = (0.cint, 0.cint)
   while j < z[0]:
      T.low[i] = b[j] div 10
      T.upp[i] = b[j] mod 10
      if T.upp[i] == 9:
         T.upp[i] = INFTY
      if T.low[i] == 0:
         T.low[i] = T.upp[i]
      if T.low[i] > T.upp[i]:
         error("Condition (T2) from def of outlet violated", lineno)
      if T.low[i] < 5 or T.low[i] > 9 or T.upp[i] > INFTY or T.upp[i] == 9:
         error("Condition (T3) from def of outlet violated", lineno)
      if j == k:
         if T.low[k] > deg or T.upp[k] < deg:
            return false
         dec(i)
         inc(i)
         inc(j)
         continue
      if j >= 2:
         ##  now computing T->pos[i]
         u = phi[X[z[j]]]
         v = phi[Y[z[j]]]
         if u < 0 or u > 5 * deg or v < 0 or v > 5 * deg:
            error("Rule references illegal vertex", lineno)
         (T.pos[i], phi[z[j]]) = (adjmat[u][v], adjmat[u][v])
      u = T.pos[i]
      if u <= 0 or u > 5 * deg:
         error("Rule uses illegal vertex", lineno)
      if u <= deg and T.low[i] == T.upp[i]:
         doFan(deg, u, T.low[i], adjmat)
      inc(i)
      inc(j)
   ##  Condition (T4) is checked in CheckIso
   return true

## **********************************************************************
##         readOutlets  checkHubcap() から一回呼ばれるだけ
## Assumes that A is the trivial axle of degree deg, where deg=A->low[0].
## Reads rules, computes corresponding axles of degree deg and stores
## them in outlet[0],...,outlet[nouts-1]. Returns nouts (i.e. the number
## of outlets constructed. The array outlet must be already allocated and
## of size >=MAXOUTLET.
## ***********************************************************************
proc readOutlets*(A: ptr tp_axle; outlet: ptr tp_outlet): cint =
   var
      ch: cstring
   var
      lineno: cint
      n: cint
      nouts: cint
      number: cint
      i: cint
      norules: cint
   var
      z: array[17, cint]
      b: array[17, cint]
   ##  input data
   var T: ptr tp_outlet
   var U: array[17, cint] = [0, 0, 0, 1, 0, 3, 2, 1, 4, 3, 8, 3, 0, 0, 5, 6, 15]
   var V: array[17, cint] = [0, 0, 1, 0, 2, 0, 1, 3, 2, 5, 2, 9, 4, 12, 0, 1, 1]
   ##  See the last paragraph of [D, Section 2].
   # F = fopen(RULEFILE, "r")
   # if F == nil:
   #   cast[nil](fflush(stdout))
   #   cast[nil](fprintf(stderr, "Unable to open file %s for reading\n", RULEFILE))
   #   exit(405)
   # cast[nil](printf("Reading rules from file `%s\'.\n", RULEFILE))
   # cast[nil](fflush(stdout))
   n = -1
   ##  size of M(T) or -1 if there is no T
   T = outlet
   norules = 0
   nouts = 0
   lineno = 1
   var file: File
   try:
      file = open(RULEFILE, fmRead)
   except IOError:
      error("Unable to open file " & RULEFILE & " for reading", lineno)

   var line: string
   while file.readLine(line):
      ch = line.cstring
      while ch[0] == ' ' or ch[0] == '\t':
         ## ignored statement
         ch = cast[cstring](cast[uint](ch) + 1)
      if ch[0] == '#' or ch[0] == '\\' or ch[0] == '\n' or ch[0] == '\x00':
         inc(lineno)
         continue
      inc(norules)
      var fields = line.splitWhitespace()
      if fields.len < 2:
         error("Unable to read first line of rule", lineno)
      try:
         number = fields[0].parseInt.cint
      except ValueError:
         error("Unable to read first line of rule", lineno)
      if number == 0:
         error("Rule has number zero", lineno)
      if fields[1] == "invert":
         if n < 0:
            error("Illegal rule reference", lineno)
         if nouts >= MAXOUTLETS - 2:
            error("Too many outlets", lineno)
         if doOutlet(A, number, V, U, z, b, T, lineno):
            inc(nouts)
            T += 1
         if doOutlet(A, -number, V, U, z, b, T, lineno):
            inc(nouts)
            T += 1
      else:
         if fields.len < 3:
            error("Unable to read source or sink", lineno)
         try:
            b[0] = fields[1].parseInt.cint
            b[1] = fields[2].parseInt.cint
         except ValueError:
            error("Unable to read source or sink", lineno)
         if not file.readLine(line):
            error("Unexpected end of rule file", lineno)
         inc(lineno)
         ch = line.cstring
         while ch[0] == ' ' or ch[0] == '\t':
            ## ignored statement
            ch = cast[cstring](cast[uint](ch) + 1)
         n = 2
         var vertices = line.splitWhitespace()
         if vertices.len mod 2 != 0:
            error("Syntax error in rule file", lineno)
         i = 0
         while i < vertices.len:
            if n > 16:
               error("Too many vertices in a rule", lineno)
            try:
               z[n] = vertices[i].parseInt.cint
               b[n] = vertices[i + 1].parseInt.cint
            except ValueError:
               error("Syntax error in rule file", lineno)
            if z[n] < 0 or z[n] > 16:
               error("Illegal entry in rule file", lineno)
            inc(i, 2)
            inc(n)
         z[0] = n
         ##  completed reading rule
         if nouts >= MAXOUTLETS - 2:
            error("Too many outlets", lineno)
         if doOutlet(A, number, U, V, z, b, T, lineno):
            inc(nouts)
            T += 1
         if doOutlet(A, -number, U, V, z, b, T, lineno):
            inc(nouts)
            T += 1
      inc(lineno)
   file.close()
   echo("Total of ", norules, " rules resulted in ", nouts, " outlets of degree ", A.low[0])
   return nouts

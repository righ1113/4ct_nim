import std/[cmdline, strutils], readutil, readreduce, readoutlets

# constants
const
   # MAXSTR = 256
   MAXSYM = 50
   MAXLEV = 12
   TACNAME: array[12, string] = [
      "", "", "", "", "",
      "data/DiTactics05add.txt",
      "",
      "data/present7.txt",
      "data/present8.txt",
      "data/present9.txt",
      "data/present10.txt",
      "data/present11.txt"]

# type definitions
type
   tp_cond   {.bycopy.} = object
      n: cint
      m: cint
   tp_posout {.bycopy.} = object
      T: ptr tp_outlet
      x: cint
   OutletNum = enum
      forced, permitted, refl, bound
   SNum = enum
      zero, forced, permitted, edge

# prototype
func checkBound(A: ptr tp_axle, posout: ptr tp_posout, s: var array[2 * MAXOUTLETS + 1, SNum], maxch: cint, pos: cint, depth: cint, lineno: cint){.gcsafe, raises: [].}
# ポインタを 1要素分 進めるヘルパープロシージャを定義すると便利
proc `+`[T](p: ptr T, offset: int): ptr T = cast[ptr T](cast[uint](p) + uint(offset * sizeof(T)))
template `+=`[T](p: ptr T, offset: int) = (p = p + offset)
proc c_malloc(size: uint): pointer               {.importc: "malloc", header: "<stdlib.h>".}
proc c_free(p: ptr)                              {.importc: "free",   header: "<stdlib.h>".}
proc c_sscanf(s: cstring, format: cstring): cint {.importc: "sscanf", header: "<stdio.h>", varargs.}
# proc c_printf(            format: cstring): cint {.importc: "printf", header: "<stdio.h>", varargs.}
template  ch_eq(ch: cstring) = (while ch[0] == ' ': ch = cast[cstring](cast[uint](ch) + 1))
template ch_neq(ch: cstring) = (while ch[0] != ' ': ch = cast[cstring](cast[uint](ch) + 1))

# **********************************************************************
# **********************************************************************
func outletBase(A: ptr tp_axle, T: ptr tp_outlet, x: cint, num: OutletNum): bool =
   var
      deg:  cint = A.low[0]
      i:    cint = 0
      p, q: cint
   while i < T.nolines:
      p = T.pos[i]
      p = if (x - 1) + (p - 1) mod deg < deg: p + (x - 1) else: p + (x - 1) - deg
      case num
      of forced:
         if T.low[i] > A.low[p] or T.upp[i] < A.upp[p]: return false
      of permitted:
         if T.low[i] > A.upp[p] or T.upp[i] < A.low[p]: return false
      of refl:
         if p < 1 or p > 2 * deg: return false
         elif p <= deg:           q = deg - p + 1
         elif p < 2 * deg:        q = 3 * deg - p
         else:                    q = 2 * deg
         if T.low[i] > A.low[q] or T.upp[i] < A.upp[q]: return false
      of bound:
         if T.low[i] > A.low[p]: A.low[p] = T.low[i]
         if T.upp[i] < A.upp[p]: A.upp[p] = T.upp[i]
         if A.low[p] > A.upp[p]: return false
      i += 1
   return bool(T.value)
# *******************************************************************
#             outletForced
# If (T,x) is enforced by A, then returns the value of T, otherwise 0
# *******************************************************************
func outletForced(A: ptr tp_axle, T: ptr tp_outlet, x: cint): bool    = outletBase(A, T, x, forced)
# *******************************************************************
#             outletPermitted
# If (T,x) is permitted by A, then returns the value of T, otherwise 0  checkBound() から一回呼ばれるだけ
# *******************************************************************
func outletPermitted(A: ptr tp_axle, T: ptr tp_outlet, x: cint): bool = outletBase(A, T, x, permitted)
# **********************************************************************
#             reflForced
# Returns the value of T if M is fan-free and every cartwheel compatible
# with A is compatible with tau^(x-1)sigma M, where M is the axle
# corresponding to T  checkSymmetry() から一回呼ばれるだけ
# **********************************************************************
func reflForced(A: ptr tp_axle, T: ptr tp_outlet, x: cint): bool      = outletBase(A, T, x, refl)

# ***********************************************************************
#          checkSymmetry   Verifies symmetry line as described in [D]
# ***********************************************************************
func checkSymmetry(S: cstring, A: ptr tp_axle, sym: ptr tp_outlet, nosym: cint, lineno: cint) =
   var k, epsilon, level, line, i: cint = 0
   var T: ptr tp_outlet = sym
   if c_sscanf(S, "%*s%d%d%d%d", addr(k), addr(epsilon), addr(level), addr(line)) != 4: error("Syntax error", lineno)
   if k < 0 or k > A.low[0] or epsilon < 0 or epsilon > 1:                              error("Illegal symmetry", lineno)
   while i < nosym:
      if T.number == line: break
      i += 1
      T += 1
   if i >= nosym:                                                                       error("No symmetry as requested", lineno)
   if T.nolines != level + 1:                                                           error("Level mismatch", lineno)
   if epsilon == 0:
      if not outletForced(A, T, k + 1):                                                 error("Invalid symmetry", lineno)
   else:
      if not reflForced(A, T, k + 1):                                                   error("Invalid reflected symmetry", lineno)

# ***********************************************************************
#          checkCondition  Verifies condition line as described in [D]
# ***********************************************************************
func checkCondition(cond: var array[MAXLEV + 1, tp_cond], S: cstring, A: ptr tp_axle, sym: ptr tp_outlet, nosym: var cint, lev: cint, lineno: cint) =
   var n, m, i, j: cint
   let deg:  cint = A.low[0]
   var good: bool = true
   var T: ptr tp_outlet

   if c_sscanf(S, "%*s%d%d", addr(n), addr(m)) != 2:                error("Syntax error", lineno)
   if n < 1 or n > 5 * deg:                                         error("Invalid vertex in condition", lineno)
   if m < -8 or m > 9 or (m > -5 and m < 6):                        error("Invalid condition", lineno)
   j = (n - 1) div deg
   i = (n - 1) mod deg + 1
   if (n > 2 * deg) and (A.low[i] != A.upp[i] or A.low[i] < j + 4): error("Condition not compatible with A", lineno)
   copyAxle(A + 1, A)
   if m > 0: # new lower bound
      if A.low[n] >= m or m > A.upp[n]:                             error("Invalid lower bound in condition", lineno)
      (A.upp[n], (A + 1).low[n]) = (m - 1, m)
   else:     # new upper bound
      if A.low[n] > -m or -m >= A.upp[n]:                           error("Invalid upper bound in condition", lineno)
      (A.low[n], (A + 1).upp[n]) = (1 - m, -m)
   # remember symmetry unless contains a fan vertex
   i = 0
   while i <= lev:
      if cond[i].n > 2 * deg or cond[i].n < 1: good = false
      i += 1
   if good:
      # remember symmetry
      if nosym >= MAXSYM:                                           error("Too many symmetries", lineno)
      T = sym + nosym
      nosym += 1
      (T.number, T.value, T.nolines) = (lineno, cint(1), lev + 1)
      i = 0
      while i <= lev:
         T.pos[i] = cond[i].n
         if cond[i].m > 0: (T.low[i], T.upp[i]) = (cond[i].m, cint(INFTY))
         else:             (T.low[i], T.upp[i]) = (cint(5), -cond[i].m)
         i += 1
   (cond[lev].n, cond[lev].m, cond[lev + 1].n, cond[lev + 1].m) = (n, m, cint(0), cint(0))

# *******************************************************************
# *******************************************************************
func checkBound5Sub(AA: ptr tp_axle, posout: ptr tp_posout, s: var array[2 * MAXOUTLETS + 1, SNum], maxch: cint, pos2: cint, depth: cint, lineno: cint, sprime: var array[2 * MAXOUTLETS + 1, SNum], PO: ptr tp_posout) =
   var
      x:    cint = PO.x
      i:    cint = 0
      good: bool = true

   # accepting positioned outlet PO, computing AA
   if not outletBase(AA, PO.T, x, bound): error("Unexpected error 321", lineno)

   # Check if a previously rejected positioned outlet is forced to apply
   i = 0
   while i < pos2:
      if s[i] == permitted and outletForced(AA, (posout + i).T, (posout + i).x): (good = false; break)
      i += 1
   if good:
      i = 0
      while true:
         sprime[i] = s[i]
         if sprime[i] == edge: break
         i += 1
      sprime[pos2] = forced
      checkBound(AA, posout, sprime, maxch, pos2 + 1, depth + 1, lineno)

# ***********************************************************************
#       checkBound    Verifies (H1)
# ***********************************************************************
func checkBound(A: ptr tp_axle, posout: ptr tp_posout, s: var array[2 * MAXOUTLETS + 1, SNum], maxch: cint, pos: cint, depth: cint, lineno: cint) =
   var i, forcedch, allowedch: cint = 0
   var sprime: array[2 * MAXOUTLETS + 1, SNum]
   var AA: ptr tp_axle
   var PO: ptr tp_posout = posout

   # 1. compute forced and permitted rules, allowedch, forcedch, update s
   while s[i] != edge:
      if s[i] == forced: forcedch += PO.T.value
      if s[i] == zero:
         if          outletForced(A, PO.T, PO.x): (s[i] = forced; forcedch += PO.T.value)
         elif not outletPermitted(A, PO.T, PO.x): s[i] = permitted
         elif PO.T.value > 0:                     allowedch += PO.T.value
      i  += 1
      PO += 1

   # 3.
   if forcedch + allowedch <= maxch: return

   # 4.
   if forcedch > maxch:
      if not reduce(A, lineno, 1): error("Incorrect hubcap upper bound", lineno)
      return

   # 5. このアルゴリズムは「状態空間の深さ優先探索(バックトラック)」です。
   AA = cast[ptr tp_axle](c_malloc((MAXLEV + 1) * sizeof((tp_axle))))
   PO = posout + pos
   var pos2 = pos
   while s[pos2] != edge:
      if bool(s[pos2]) or PO.T.value < 0: (pos2 += 1; PO += 1; continue)

      # sub  この部分を消してもプログラムは成功する ⇒ PO をいじっている訳ではない
      copyAxle(AA, A)
      checkBound5Sub(AA, posout, s, maxch, pos2, depth, lineno, sprime, PO)

      s[pos2] = permitted
      allowedch -= PO.T.value
      if forcedch + allowedch <= maxch:
         c_free(AA)
         return # ★★★ 5. はここから出るしかない ★★★
      pos2 += 1
      PO   += 1

   # 6.
   error("Unexpected error 101", lineno)

# ***********************************************************************
#       checkHubcap
# If str==NULL it assumes that A is the trivial axle of degree deg, where
# deg=A->low[0]. It reads rules and computes the corresponding outlets. It
# writes the outlets into the file specified by OUTLETFILE so they can be
# verified for accuracy.
# If str!=NULL it verifies hubcap line as described in [D]
# ************************************************************************
proc checkHubcap(A: ptr tp_axle, str: cstring, lineno: cint) =
   var ch:      cstring = str
   var x, y, v: array[MAXVAL + 2, cint]
   var i, j:    int
   var s:       array[2 * MAXOUTLETS + 1, SNum]
   var outlet {.global.}: array[MAXOUTLETS, tp_outlet]
   var nouts  {.global.}: cint
   var posout {.global.}: array[2 * MAXOUTLETS, tp_posout]

   if str == nil:
      nouts = ReadOutlets(A, addr(outlet[0]))
      i = 0
      while i < nouts:
         (posout[i].T, posout[i + nouts].T) = (addr(outlet[i]), addr(outlet[i]))
         i += 1
      return

   ch_eq(ch); ch_neq(ch); ch_eq(ch); ch_neq(ch); ch_eq(ch)
   i = 1
   while ch[0] != '\x00' and ch[0] != '\n':
      if i > MAXVAL: error("Too many hubcap elements", lineno)
      if c_sscanf(ch, "(%d,%d,%d)", (addr(x[0]) + i), (addr(y[0]) + i), (addr(v[0]) + i)) != 3:
         error("Syntax error", lineno)
      while ch[0] != ' ' and ch[0] != '\x00' and ch[0] != '\n': ch = cast[cstring](cast[uint](ch) + 1)
      ch_eq(ch)
      i += 1
   x[0] = cint(i - 1)

   i = 1
   while i <= x[0]:
      j = 0
      while j < nouts:
         (posout[j].x, s[j]) = (x[i], zero)
         j += 1
      if x[i] != y[i]:
         while j < 2 * nouts:
            (posout[j].x, s[j]) = (y[i], zero)
            j += 1
      s[j] = edge # to indicate end of list
      checkBound(A, addr(posout[0]), s, v[i], 0, 0, lineno)
      i += 1

# ************************************************************************
#          main
# Intializes, then reads input lines one by one and takes appropriate action
# *************************************************************************
when isMainModule:
   var lev, nosym: cint
   var axles, A:   ptr tp_axle
   var sym:        ptr tp_outlet
   var i, lineno:  cint
   var ch:         cstring
   var cond:       array[MAXLEV + 1, tp_cond]

   echo("start.")
   if paramCount() < 1: (echo("引数を指定してください 5 or 7 or 8 or 9 or 10 or 11"); quit(QuitFailure))
   let deg = parseInt(paramStr(1))

   # to open presentation file
   axles = cast[ptr tp_axle]  (c_malloc((MAXLEV + 1) * sizeof((tp_axle))))
   sym   = cast[ptr tp_outlet](c_malloc((MAXSYM + 1) * sizeof((tp_outlet))))
   if axles == nil or sym == nil: (echo("By far not enough memory"); quit(26))
   (axles.low[0], axles.upp[0]) = (cint(deg), cint(deg))
   i = 1
   while i <= 5 * deg:
      (axles.low[i], axles.upp[i]) = (cint(5), cint(INFTY))
      i += 1
   checkHubcap(axles, nil, 0)
   discard(reduce(nil, 0, 0)) # read rules, compute outlets

   # read unavoidable set
   for line in lines(TACNAME[deg]):
      echo((lineno + 1), ": ", line)
      if line == "Q.E.D.": break
      if lev >= MAXLEV: quit("", lineno)
      A = axles + lev
      lineno += 1

      ch = cstring(line)
      ch_eq(ch); ch_neq(ch); ch_eq(ch)
      case ch[0]
      of 'S':
         checkSymmetry(ch, A, sym, nosym, lineno)
      of 'R':
         if not reduce(A, lineno, 1): error("Reducibility failed", lineno)
      of 'H':
         checkHubcap(A, cstring(line), lineno)
      of 'C':
         checkCondition(cond, ch, A, sym, nosym, lev, lineno)
         lev += 1
         continue
      of '5', '7', '8', '9', '1': continue
      else: error("Invalid instruction", lineno)

      # delete symetries
      while nosym >= 1 and (sym + (nosym - 1)).nolines - 1 >= lev: nosym -= 1
      lev -= 1

   c_free(axles)
   c_free(sym)
   echo("end.")

{.experimental: "codeReordering".}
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
   SNum      = enum
      zero, plus, minus, edge

# ポインタを 1要素分 進めるヘルパープロシージャを定義すると便利
proc `+`[T](p: ptr T, offset: int): ptr T = cast[ptr T](cast[uint](p) + uint(offset * sizeof(T)))
template `+=`[T](p: ptr T, offset: int) = (p = p + offset)
proc cMalloc(size: uint): pointer               {.importc: "malloc", header: "<stdlib.h>".}
proc cFree(p: pointer)                          {.importc: "free",   header: "<stdlib.h>".}
proc cSscanf(s: cstring, format: cstring): cint {.importc: "sscanf", header: "<stdio.h>", varargs.}
# proc cPrintf(            format: cstring): cint {.importc: "printf", header: "<stdio.h>", varargs.}
template  chEq(ch: cstring) = (while ch[0] == ' ': ch = cast[cstring](cast[uint](ch) + 1))
template chNeq(ch: cstring) = (while ch[0] != ' ': ch = cast[cstring](cast[uint](ch) + 1))

# ************************************************************************
#  main() = getDeg() |> init(cMalloc()) |> for(line, (case(SRHC) |> delSym())) |> cFree()
# Intializes, then reads input lines one by one and takes appropriate action
# *************************************************************************
proc main() =
   var
      lev, nosym, lineno: cint
      axles, A:           ptr tp_axle
      sym:                ptr tp_outlet
      cond:               array[MAXLEV + 1, tp_cond]
      ch:                 cstring

   echo("start.")

   # getDeg()
   if paramCount() < 1:   error("引数を指定してください 5 or 7 or 8 or 9 or 10 or 11", -1)
   let deg = cint(parseInt(paramStr(1)))
   case deg
   of 5, 7, 8, 9, 10, 11: discard
   else:                  error("deg error.", -2)

   # init(cMalloc())
   axles = cast[ptr tp_axle]  (cMalloc((MAXLEV + 1) * sizeof((tp_axle))))
   sym   = cast[ptr tp_outlet](cMalloc((MAXSYM + 1) * sizeof((tp_outlet))))
   if axles == nil or sym == nil: (echo("By far not enough memory"); quit(26))
   (axles.low[0], axles.upp[0]) = (deg, deg)
   for i in 1..(5 * deg): (axles.low[i], axles.upp[i]) = (cint(5), cint(INFTY))
   checkHubcap(axles, nil, 0)
   discard(reduce(nil, 0, 0))

   # for(line, (case(SRHC) |> delSym())) read presentation file
   for line in lines(TACNAME[deg]):
      echo((lineno + 1), ": ", line)
      if line == "Q.E.D." and lev == -1: break
      if lev >= MAXLEV: quit("", lineno)
      A = axles + lev
      lineno += 1

      # case(SRHC)
      ch = cstring(line)
      chEq(ch); chNeq(ch); chEq(ch)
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
      else:                       error("Invalid instruction", lineno)

      # delSym() delete symetries
      while nosym >= 1 and (sym + (nosym - 1)).nolines - 1 >= lev: nosym -= 1
      lev -= 1

   # cFree()
   cFree(axles)
   cFree(sym)

   echo("end.")

# ***********************************************************************
#  checkHubcap() = if(str==nil) |> getXYV() |> for(i, checkBound())
# If str==NULL it assumes that A is the trivial axle of degree deg, where
# deg=A->low[0]. It reads rules and computes the corresponding outlets. It
# writes the outlets into the file specified by OUTLETFILE so they can be
# verified for accuracy.
# If str!=NULL it verifies hubcap line as described in [D]
# ************************************************************************
proc checkHubcap(A: ptr tp_axle, str: cstring, lineno: cint) =
   var
      i:                 int     = 1
      ch:                cstring = str
      x, y, v:           array[MAXVAL + 2, cint]
      s:                 array[2 * MAXOUTLETS + 1, SNum]
      outlet {.global.}: array[MAXOUTLETS, tp_outlet]
      nouts  {.global.}: cint
      posout {.global.}: array[2 * MAXOUTLETS, tp_posout]

   # if(str==nil)
   if str == nil:
      nouts = ReadOutlets(A, addr(outlet[0]))
      for i in 0..<nouts: (posout[i].T, posout[i + nouts].T) = (addr(outlet[i]), addr(outlet[i]))
      return

   # getXYV()
   chEq(ch); chNeq(ch); chEq(ch); chNeq(ch); chEq(ch)
   while ch[0] != '\x00' and ch[0] != '\n':
      if i > MAXVAL: error("Too many hubcap elements", lineno)
      if cSscanf(ch, "(%d,%d,%d)", (addr(x[0]) + i), (addr(y[0]) + i), (addr(v[0]) + i)) != 3:
         error("Syntax error", lineno)
      while ch[0] != ' ' and ch[0] != '\x00' and ch[0] != '\n': ch = cast[cstring](cast[uint](ch) + 1)
      chEq(ch)
      i += 1
   x[0] = cint(i - 1)

   # for(i, checkBound())
   for i in 1..x[0]:
      for j in 0..<nouts: (posout[j].x, s[j]) = (x[i], zero)
      if x[i] != y[i]:
         for j in nouts..<(2 * nouts): (posout[j].x, s[j]) = (y[i], zero)
         s[2 * nouts] = edge # to indicate end of list
      else: s[nouts] = edge
      discard(checkBound(A, posout, s, v[i], 0, 0, lineno))

# ***********************************************************************
#  checkBound() = getForceAllow() |> return 3 |> reduce(return 4)
#     |> (cMalloc() |> while(outletBase() |> checkBound(rec) |> cFree() |> return 5)) |> error()
# ***********************************************************************
func checkBound(A: ptr tp_axle, posout: array[2 * MAXOUTLETS, tp_posout], s: var array[2 * MAXOUTLETS + 1, SNum], maxch: cint, pos: cint, depth: cint, lineno: cint): int{.gcsafe, raises: [].} =
   var
      i, forcedch, allowedch: cint
      sPrime:                 array[2 * MAXOUTLETS + 1, SNum]
      AA:                     ptr tp_axle
      PO:                     ptr tp_posout = addr(posout[0])

   # 1. getForceAllow() compute forced and permitted rules, allowedch, forcedch, update s
   while s[i] != edge:
      if s[i] == plus: forcedch += PO.T.value
      if s[i] == zero:
         if          outletForced(A, PO.T, PO.x): (s[i] = plus; forcedch += PO.T.value)
         elif not outletPermitted(A, PO.T, PO.x): s[i] = minus
         elif PO.T.value > 0:                     allowedch += PO.T.value
      i  += 1
      PO += 1

   # 3. return 3
   if forcedch + allowedch <= maxch: return 3

   # 4. reduce(return 4)
   if forcedch > maxch:
      if not reduce(A, lineno, 1): error("Incorrect hubcap upper bound", lineno)
      return 4

   # 5. このアルゴリズムは「状態空間の深さ優先探索(バックトラック)」です。
   # (cMalloc() |> while(outletBase() |> checkBound(rec) |> cFree() |> return 5))
   AA = cast[ptr tp_axle](cMalloc((MAXLEV + 1) * sizeof((tp_axle))))
   PO = addr(posout[0]) + pos
   var pos2 = pos
   while s[pos2] != edge:
      if s[pos2] != zero or PO.T.value < 0: (pos2 += 1; PO += 1; continue)

      copyAxle(AA, A)
      # outletBase() accepting positioned outlet PO, computing AA
      if not outletBase(AA, PO.T, PO.x, bound): error("Unexpected error 321", lineno)

      # checkBound(rec) Check if a previously rejected positioned outlet is forced to apply
      if isGood(AA, posout, s, pos):
         copyS(addr(sPrime[0]), addr(s[0])); sPrime[pos2] = plus
         discard(checkBound(AA, posout, sPrime, maxch, pos2 + 1, depth + 1, lineno))

      # cFree() |> return 5
      if isReturn5(s, forcedch, allowedch, maxch, pos2, PO): (cFree(AA); return 5)

      pos2 += 1
      PO   += 1

   # 6. error()
   error("Unexpected error 101", lineno)

# *******************************************************************
#  isGood() = set(result) |> for(i, if(return))
# *******************************************************************
func isGood(A: ptr tp_axle, posout: array[2 * MAXOUTLETS, tp_posout], s: var array[2 * MAXOUTLETS + 1, SNum], pos: cint): bool =
   result = true

   for i in 0..<pos:
      if s[i] == minus and outletForced(A, posout[i].T, posout[i].x): return false

# *******************************************************************
#  copyS() = for(i, set(sPrime) |> if(return))
# *******************************************************************
func copyS(sPrime: ptr SNum, s: ptr SNum) =
   for i in 0..<(2 * MAXOUTLETS + 1):
      (sPrime + i)[] = (s + i)[]
      if (sPrime + i)[] == edge: return

# *******************************************************************
#  isReturn5() = set(result) |> if(return)
# *******************************************************************
func isReturn5(s: var array[2 * MAXOUTLETS + 1, SNum], forcedch: cint, allowedch: var cint, maxch: cint, pos: cint, PO: ptr tp_posout): bool =
   result = false

   s[pos] = minus
   allowedch -= PO.T.value
   if forcedch + allowedch <= maxch: return true

# ***********************************************************************
#  checkCondition() = set(A, (A+1)) |> set(T) |> set(cond)
# ***********************************************************************
func checkCondition(cond: var array[MAXLEV + 1, tp_cond], S: cstring, A: ptr tp_axle, sym: ptr tp_outlet, nosym: var cint, lev: cint, lineno: cint) =
   let deg: cint = A.low[0]
   var
      n, m, i, j: cint
      good:       bool = true
      T:          ptr tp_outlet

   # set(A, (A+1))
   if cSscanf(S, "%*s%d%d", addr(n), addr(m)) != 2:                 error("Syntax error", lineno)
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

   # set(T) remember symmetry unless contains a fan vertex
   for i in 0..lev:
      if cond[i].n > 2 * deg or cond[i].n < 1: (good = false; break)
   if good:
      # remember symmetry
      if nosym >= MAXSYM:                                           error("Too many symmetries", lineno)
      T = sym + nosym
      nosym += 1
      (T.number, T.value, T.nolines) = (lineno, cint(1), lev + 1)
      for i in 0..lev:
         T.pos[i] = cond[i].n
         if cond[i].m > 0: (T.low[i], T.upp[i]) = (cond[i].m, cint(INFTY))
         else:             (T.low[i], T.upp[i]) = (cint(5), -cond[i].m)

   # set(cond)
   (cond[lev].n, cond[lev].m, cond[lev + 1].n, cond[lev + 1].m) = (n, m, cint(0), cint(0))

# ***********************************************************************
#  checkSymmetry() = if(error())*2 |> (for(i) |> if(error())) |> if(error())*2
# ***********************************************************************
func checkSymmetry(S: cstring, A: ptr tp_axle, sym: ptr tp_outlet, nosym: cint, lineno: cint) =
   var
      k, epsilon, level, line: cint
      ii:                      cint          = nosym
      T:                       ptr tp_outlet = sym

   # if(error())*2
   if cSscanf(S, "%*s%d%d%d%d", addr(k), addr(epsilon), addr(level), addr(line)) != 4: error("Syntax error", lineno)
   if k < 0 or k > A.low[0] or epsilon < 0 or epsilon > 1:                             error("Illegal symmetry", lineno)

   # (for(i) |> if(error()))
   for i in 0..<nosym:
      if T.number == line: (ii = i; break)
      T += 1
   if ii >= nosym:                                                                     error("No symmetry as requested", lineno)

   # if(error())*2
   if T.nolines != level + 1:                                                          error("Level mismatch", lineno)
   if epsilon == 0:
      if not outletForced(A, T, k + 1):                                                error("Invalid symmetry", lineno)
   else:
      if not   reflForced(A, T, k + 1):                                                error("Invalid reflected symmetry", lineno)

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
# corresponding to T                                                 checkSymmetry() から一回呼ばれるだけ
# **********************************************************************
func reflForced(A: ptr tp_axle, T: ptr tp_outlet, x: cint): bool      = outletBase(A, T, x, refl)
# **********************************************************************
#  outletBase() = set(result) |> for(i, case(OutletNum))
# **********************************************************************
func outletBase(A: ptr tp_axle, T: ptr tp_outlet, x: cint, num: OutletNum): bool =
   let deg:  cint = A.low[0]
   var p, q: cint

   # set(result)
   result = bool(T.value)

   # for(i, case(OutletNum))
   for i in 0..<T.nolines:
      p = T.pos[i]
      p = if (x - 1) + (p - 1) mod deg < deg: p + (x - 1) else: p + (x - 1) - deg
      case num
      of forced:
         if T.low[i] > A.low[p] or T.upp[i] < A.upp[p]: return false
      of permitted:
         if T.low[i] > A.upp[p] or T.upp[i] < A.low[p]: return false
      of refl:
         if p < 1 or p > 2 * deg:                       return false
         elif p <= deg:           q = deg - p + 1
         elif p < 2 * deg:        q = 3 * deg - p
         else:                    q = 2 * deg
         if T.low[i] > A.low[q] or T.upp[i] < A.upp[q]: return false
      of bound:
         if T.low[i] > A.low[p]: A.low[p] = T.low[i]
         if T.upp[i] < A.upp[p]: A.upp[p] = T.upp[i]
         if A.low[p] > A.upp[p]:                        return false

when isMainModule:
   main()

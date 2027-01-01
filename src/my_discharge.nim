{.experimental: "codeReordering".}
import std/[cmdline, strutils, strscans], readutil, readreduce, readoutlets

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
   PRINTREDUCE = 1

# type definitions
type
   tp_cond {.bycopy.} = object
      n: cint
      m: cint
   OutletNum = enum
      forced, permitted, refl, bound
   SNum      = enum
      zero, plus, minus, edge


proc skipSpaces(text: string, index: var int) =
   while index < text.len and text[index] in {' ', '\t'}:
      inc index
proc commandText(text: string): string =
   var index = 0
   skipSpaces(text, index)
   while index < text.len and text[index] notin {' ', '\t'}:
      inc index
   skipSpaces(text, index)
   if index < text.len:
      result = text[index..^1]

# ************************************************************************
#  main() = getDeg() |> init() |> for(line, (case(SRHC) |> delSym()))
# Intializes, then reads input lines one by one and takes appropriate action
# *************************************************************************
proc main() =
   var
      lev, nosym, lineno: cint
      axles:              array[MAXLEV + 1, tp_axle]
      sym:                array[MAXSYM + 1, tp_outlet]
      cond:               array[MAXLEV + 1, tp_cond]

   "start.".echo

   # getDeg()
   if paramCount() < 1:   error("引数を指定してください 5 or 7 or 8 or 9 or 10 or 11", -1)
   let deg = paramStr(1).parseInt.cint
   case deg
   of 5, 7, 8, 9, 10, 11: discard
   else:                  error("deg error.", -2)

   # init()
   (axles[0].low[0], axles[0].upp[0]) = (deg, deg)
   for i in 1..(5 * deg): (axles[0].low[i], axles[0].upp[i]) = (5.cint, INFTY.cint)
   checkHubcap(axles[0], "", 0)
   reduceInit()
   defer: reduceFree() # malloc() を解放しているのではなく、いくつかの変数値を 0クリア しているだけ

   # for(line, (case(SRHC) |> delSym())) read presentation file
   for line in lines(TACNAME[deg]):
      echo((lineno + 1), ": ", line)
      if line == "Q.E.D." and lev == -1: break
      if lev >= MAXLEV: quit("", lineno)
      let A = lev
      lineno += 1

      # case(SRHC)
      let ch = commandText(line)
      if ch.len == 0:
         error("Invalid instruction", lineno)
      case ch[0]
      of 'S':
         checkSymmetry(ch, axles[A], sym, nosym, lineno)
      of 'R':
         if not reduce(axles[A], lineno, PRINTREDUCE): error("Reducibility failed", lineno)
      of 'H':
         checkHubcap(axles[A], line, lineno)
      of 'C':
         checkCondition(cond, ch, axles, sym, nosym, lev, lineno)
         lev += 1
         continue
      of '5', '7', '8', '9', '1': continue
      else:                       error("Invalid instruction", lineno)

      # delSym() delete symetries
      while nosym >= 1 and sym[nosym - 1].nolines - 1 >= lev: nosym -= 1
      lev -= 1

   "end.".echo

# ***********************************************************************
#  checkHubcap() = if(str==nil) |> getXYV() |> for(i, checkBound())
# If str==NULL it assumes that A is the trivial axle of degree deg, where
# deg=A->low[0]. It reads rules and computes the corresponding outlets. It
# writes the outlets into the file specified by OUTLETFILE so they can be
# verified for accuracy.
# If str!=NULL it verifies hubcap line as described in [D]
# ************************************************************************
proc checkHubcap(A: var tp_axle, str: string, lineno: cint) =
   var
      i:                 int     = 1
      ch:                string = str
      x, y, v:           array[MAXVAL + 2, cint]
      outlet {.global.}: array[MAXOUTLETS, tp_outlet]
      nouts  {.global.}: cint
      pos:               cint = 0

   # if(str==nil) これ以降 outlet と nouts は変更しない
   if str.len == 0: (nouts = readOutlets(A, outlet); return)

   # getXYV()
   var index = 0
   skipSpaces(ch, index)
   while index < ch.len and ch[index] notin {' ', '\t'}:
      inc index
   skipSpaces(ch, index)
   while index < ch.len and ch[index] notin {' ', '\t'}:
      inc index
   skipSpaces(ch, index)
   while index < ch.len:
      if i > MAXVAL: error("Too many hubcap elements", lineno)
      var xValue, yValue, vValue: int
      if not scanf(ch[index..^1], "($i,$i,$i)", xValue, yValue, vValue):
         error("Syntax error", lineno)
      x[i] = xValue.cint
      y[i] = yValue.cint
      v[i] = vValue.cint
      while index < ch.len and ch[index] notin {' ', '\t'}:
         inc index
      skipSpaces(ch, index)
      i += 1
   x[0] = cint(i - 1)

   # for(i, checkBound())
   for i in 1..x[0]:
      block bkCheckBound:
         var s: array[2 * MAXOUTLETS + 1, SNum] # zero 埋め
         if x[i] != y[i]: s[2 * nouts] = edge else: s[nouts] = edge
         checkBound(A, s, outlet, nouts, x[i], y[i], v[i], pos, 0, lineno); pos = 0

# ***********************************************************************
#  checkBound() = getForceAllow() |> return 3 |> reduce(return 4)
#     |> while(outletBase() |> checkBound(rec) |> return 5) |> error()
# ***********************************************************************
proc checkBound(A: var tp_axle, s: var array[2 * MAXOUTLETS + 1, SNum], T: array[MAXOUTLETS, tp_outlet],
   nouts: cint, x: cint, y: cint, maxch: cint, pos: var cint, depth: cint, lineno: cint): int{.gcsafe, raises: [], discardable.} =
   var
      i, j, z, forcedch, allowedch: cint
      AA:                           tp_axle
      recursive:                    bool = true

   # 1. getForceAllow() compute forced and permitted rules, allowedch, forcedch, update s
   while true:
      {.computedGoto.}
      j = i mod nouts; z = if i < nouts: x else: y
      case s[i]
      of minus:
         if          outletForced(A, T[j], z): recursive = false # 5. で使う
      of zero:
         if          outletForced(A, T[j], z): (s[i] = plus; forcedch += T[j].value)
         elif not outletPermitted(A, T[j], z): s[i]  = minus
         elif T[j].value > 0:                       allowedch += T[j].value
      of plus: forcedch += T[j].value
      of edge: break
      i += 1

   # 3. return 3
   if forcedch + allowedch <= maxch: return 3

   # 4. reduce(return 4)
   if forcedch > maxch:
      if reduce(A, lineno, PRINTREDUCE): return 4
      else:                              error("Incorrect hubcap upper bound", lineno)

   # 5. このアルゴリズムは「状態空間の深さ優先探索(DFS, バックトラック)」です。
   # while(outletBase() |> checkBound(rec) |> return 5)
   while s[pos] != edge:
      j = pos mod nouts; z = if pos < nouts: x else: y
      if s[pos] != zero or T[j].value < 0: (pos += 1; continue)

      copyAxle(AA, A)
      if not outletBase(AA, T[j], z, bound): error("Unexpected error 321", lineno)

      if recursive:
         var
            p₂: cint                            = pos + 1
            s₂: array[2 * MAXOUTLETS + 1, SNum] = s
         s₂[pos] = plus
         checkBound(AA, s₂, T, nouts, x, y, maxch, p₂, depth + 1, lineno)

      s[pos] = minus; allowedch -= T[j].value
      if forcedch + allowedch <= maxch: return 5

      pos += 1

   # 6. error()
   error("Unexpected error 101", lineno)

# ***********************************************************************
#  checkCondition() = set(A, (A+1)) |> set(T) |> set(cond)
# ***********************************************************************
proc checkCondition(cond: var array[MAXLEV + 1, tp_cond], S: string, axles: var openArray[tp_axle],
   sym: var openArray[tp_outlet], nosym: var cint, lev: cint, lineno: cint) =
   let deg: cint = axles[lev].low[0]
   var
      n, m, i, j: cint
      good:       bool = true
      outletIndex: cint

   # set(A, (A+1))
   var nValue, mValue: int
   if not scanf($S, "C$s$i$s$i$s$." , nValue, mValue):              error("Syntax error", lineno)
   n = nValue.cint
   m = mValue.cint
   if n < 1 or n > 5 * deg:                                         error("Invalid vertex in condition", lineno)
   if m < -8 or m > 9 or (m > -5 and m < 6):                        error("Invalid condition", lineno)
   j = (n - 1) div deg
   i = (n - 1) mod deg + 1
   if (n > 2 * deg) and (axles[lev].low[i] != axles[lev].upp[i] or axles[lev].low[i] < j + 4): error("Condition not compatible with A", lineno)
   copyAxle(axles[lev + 1], axles[lev])
   if m > 0: # new lower bound
      if axles[lev].low[n] >= m or m > axles[lev].upp[n]:           error("Invalid lower bound in condition", lineno)
      (axles[lev].upp[n], axles[lev + 1].low[n]) = (m - 1, m)
   else:     # new upper bound
      if axles[lev].low[n] > -m or -m >= axles[lev].upp[n]:         error("Invalid upper bound in condition", lineno)
      (axles[lev].low[n], axles[lev + 1].upp[n]) = (1 - m, -m)

   # set(T) remember symmetry unless contains a fan vertex
   for i in 0..lev:
      if cond[i].n > 2 * deg or cond[i].n < 1: (good = false; break)
   if good:
      # remember symmetry
      if nosym >= MAXSYM:                                           error("Too many symmetries", lineno)
      outletIndex = nosym
      nosym += 1
      (sym[outletIndex].number, sym[outletIndex].value, sym[outletIndex].nolines) = (lineno, 1.cint, lev + 1)
      for i in 0..lev:
         sym[outletIndex].pos[i] = cond[i].n
         if cond[i].m > 0: (sym[outletIndex].low[i], sym[outletIndex].upp[i]) = (cond[i].m, INFTY.cint)
         else:             (sym[outletIndex].low[i], sym[outletIndex].upp[i]) = (5.cint,    -cond[i].m)

   # set(cond)
   (cond[lev].n, cond[lev].m, cond[lev + 1].n, cond[lev + 1].m) = (n, m, 0.cint, 0.cint)

# ***********************************************************************
#  checkSymmetry() = if(error())*2 |> (for(i) |> if(error())) |> if(error())*2
# ***********************************************************************
proc checkSymmetry(S: string, A: var tp_axle, sym: openArray[tp_outlet], nosym: cint, lineno: cint) =
   var
      k, epsilon, level, line: cint
      ii:                      cint          = nosym

   # if(error())*2
   var kValue, epsilonValue, levelValue, lineValue: int
   if not scanf($S, "S$s$i$s$i$s$i$s$i$s$.", kValue, epsilonValue, levelValue, lineValue): error("Syntax error", lineno)
   k       = kValue      .cint
   epsilon = epsilonValue.cint
   level   = levelValue  .cint
   line    = lineValue   .cint
   if k < 0 or k > A.low[0] or epsilon < 0 or epsilon > 1:                                 error("Illegal symmetry", lineno)

   # (for(i) |> if(error()))
   for i in 0..<nosym:
      if sym[i].number == line: (ii = i; break)
   if ii >= nosym:                                                                         error("No symmetry as requested", lineno)

   # if(error())*2
   if sym[ii].nolines != level + 1:                                                        error("Level mismatch", lineno)
   if epsilon == 0:
      if not outletForced(A, sym[ii], k + 1):                                              error("Invalid symmetry", lineno)
   else:
      if not reflForced(A, sym[ii], k + 1):                                                error("Invalid reflected symmetry", lineno)

# *******************************************************************
#             outletForced
# If (T,x) is enforced by A, then returns the value of T, otherwise 0
# *******************************************************************
func outletForced(A: var tp_axle, T: tp_outlet, x: cint): bool    = outletBase(A, T, x, forced)
# *******************************************************************
#             outletPermitted
# If (T,x) is permitted by A, then returns the value of T, otherwise 0  checkBound() から一回呼ばれるだけ
# *******************************************************************
func outletPermitted(A: var tp_axle, T: tp_outlet, x: cint): bool = outletBase(A, T, x, permitted)
# **********************************************************************
#             reflForced
# Returns the value of T if M is fan-free and every cartwheel compatible
# with A is compatible with tau^(x-1)sigma M, where M is the axle
# corresponding to T                                                 checkSymmetry() から一回呼ばれるだけ
# **********************************************************************
func reflForced(A: var tp_axle, T: tp_outlet, x: cint): bool      = outletBase(A, T, x, refl)
# **********************************************************************
#  outletBase() = set(result) |> for(i, case(OutletNum))
# **********************************************************************
func outletBase(A: var tp_axle, T: tp_outlet, x: cint, num: OutletNum): bool =
   let deg:  cint = A.low[0]
   var p, q: cint

   # set(result)
   result = T.value.bool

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

# **********************************************************************
# **********************************************************************
when isMainModule:
   main()

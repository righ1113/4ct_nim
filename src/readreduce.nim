import
   readutil, readconf

proc printf(format: cstring): cint {.importc, cdecl, header: "<stdio.h>", varargs.}
proc fprintf(stream: FILE; format: cstring): cint {.importc, cdecl, header: "<stdio.h>", varargs.}
proc fflush(stream: FILE): cint {.importc, cdecl, header: "<stdio.h>".}
proc fopen(path, mode: cstring): FILE {.importc, cdecl, header: "<stdio.h>".}
proc fclose(stream: FILE): cint {.importc, cdecl, header: "<stdio.h>".}
proc exit(status: cint) {.importc, cdecl, header: "<stdlib.h>", noreturn.}
var stdout {.importc, header: "<stdio.h>".}: FILE
var stderr {.importc, header: "<stdio.h>".}: FILE

template ALLOC(dst, count, typ: untyped) =
   dst = cast[typeof(dst)](cMalloc(uint(count * sizeof(typ))))
   if dst == nil:
      discard fprintf(stderr, "Out of memory\n")
      exit(1)

template INDUCHECK(aa, bb, cc: untyped) =
   if aa and bb and cc != 1:
      error("Isomorphism not induced", lineno)

const
   UNAVSET = "data/unavoidable.txt"
   CONFS = 640
   MAXELIST = 134
   MAXASTACK = 5

type
   tp_query {.bycopy.} = object
      u:  cint
      v:  cint
      z:  cint
      xi: cint
   tp_question = array[VERTS, tp_query]
   tp_question_list = ptr UncheckedArray[tp_question]
   tp_axle_ptr_list = ptr UncheckedArray[ptr tp_axle]
   tp_edgelist = array[12, array[9, array[MAXELIST, cint]]]


## *******************************************************************
##         GetQuestion
## Computes a question Q=(Q[0],Q[1],...,Q[n]) for L. Moreover, sets
## Q[1].u to be the number of vertices of the free completion of L,
## and Q[1].v to be the ring-size of L. Also sets Q[n+1].u=-1 to
## indicate end
## *******************************************************************
proc GetQuestion(L: tp_confmat; Q: var tp_question) =
   var
      nverts: cint
      max: cint
      ring: cint
      found: array[VERTS, bool]
   var
      d: cint
      g: cint
      h: cint
      i: cint
      j: cint
      r: cint
      t: cint
      u: cint
      v: cint
      w: cint
      best: cint
      secondbest: cint
      nfound: cint
      search: cint
   nverts = cint(L[0][0])
   Q[1].u = nverts
   ring = cint(L[0][1])
   Q[1].v = ring
   v = 0
   while v <= nverts:
      found[v] = false
      inc(v)
   max = 0
   v = ring + 1
   while v <= nverts:
      if L[v][0] > max:
         max = cint(L[v][0])
         best = v
      inc(v)
   Q[0].z = best
   Q[0].xi = cint(L[best][0])
   found[best] = true
   max = 0
   i = 1
   while i <= L[best][0]:
      v = cint(L[best][i])
      if v <= ring:
         inc(i)
         continue
      if L[v][0] > max:
         max = cint(L[v][0])
         secondbest = v
      inc(i)
   Q[1].z = secondbest
   Q[1].xi = cint(L[secondbest][0])
   found[secondbest] = true
   nfound = 2
   search = 0
   while search < nfound:
      v = Q[search].z
      if v <= ring:
         inc(search)
         continue
      d = cint(L[v][0])
      i = 1
      while not found[cint(L[v][i])]:
         ## ignored statement
         inc(i)
      h = if (i == 1): d else: i - 1
      while h != i:
         u = cint(L[v][h])
         if u <= ring:
            break
         if found[u]:
            h = if (h == 1): d else: h - 1
            continue
         Q[nfound].z = u
         Q[nfound].xi = if u > ring: cint(L[u][0]) else: 0
         Q[nfound].u = cint(L[v][if (h == d): 1 else: h + 1])
         Q[nfound].v = v
         inc(nfound)
         found[u] = true
         h = if (h == 1): d else: h - 1
      if h == i:
         inc(search)
         continue
      j = if (i == d): 1 else: i + 1
      while true:
         w = cint(L[v][j])
         if w <= ring:
            break
         if found[w]:
            j = if (j == d): 1 else: j + 1
            continue
         Q[nfound].z = w
         Q[nfound].xi = if w > ring: cint(L[w][0]) else: 0
         Q[nfound].u = v
         Q[nfound].v = cint(L[v][if (j == 1): d else: j - 1])
         inc(nfound)
         found[w] = true
         j = if (j == d): 1 else: j + 1
      r = if (h >= j): h - j else: h - j + d
      if r <= 2:
         inc(search)
         continue
      Q[nfound].z = u
      Q[nfound].xi = if u > ring: cint(L[u][0]) else: 0
      Q[nfound].u = cint(L[v][if (h == d): 1 else: h + 1])
      Q[nfound].v = v
      inc(nfound)
      g = if (h == 1): d else: h - 1
      while g != j:
         t = cint(L[v][g])
         if (t <= ring) or (found[t]):
            discard printf("error in getquestions\n")
            exit(1)
         Q[nfound].z = t
         Q[nfound].xi = if t > ring: cint(L[t][0]) else: 0
         Q[nfound].u = Q[nfound - 1].z
         Q[nfound].v = v
         inc(nfound)
         found[t] = true
         g = if (g == 1): d else: g - 1
      inc(search)
   Q[nfound].u = -1
   ##  indicates end

## *********************************************************************
##         Radius  Prints an error message and exits if L does not have radius at most two.
## **********************************************************************
proc Radius(L: tp_confmat) =
   var
      i: cint
      j: cint
      u: cint
      v: cint
      verts: cint
      ring: cint
   var reached: array[CARTVERT, bool]
   verts = cint(L[0][0])
   ring = cint(L[0][1])
   u = ring + 1
   while u <= verts:
      ##  u is a candidate for a center
      v = ring + 1
      while v <= verts:
         reached[v] = false
         inc(v)
      reached[u] = true
      i = 1
      while i <= L[u][0]:
         v = cint(L[u][i])
         reached[v] = true
         if v > ring:
            j = 1
            while j <= L[v][0]:
               reached[cint(L[v][j])] = true
               inc(j)
         inc(i)
      v = ring + 1
      while v <= verts:
         if not reached[v]:
            break
         inc(v)
      if v == verts + 1:
         return
      inc(u)
   discard fflush(stdout)
   discard fprintf(stderr, "A configuration does not have radius at most two\n")
   exit(38)

## *******************************************************************
##         GetConf
## Reads unavoidable set from the file called UNAVSET. For the i-th member
## (i=0,1,...), say L, it verifies that L has radius at most two, computes
## a question for L and stores it in redquestions[i], and if conf!=NULL it
## stores L in conf[i].
## ********************************************************************
proc GetConf(conf: ptr tp_confmat; redquestions: tp_question_list): cint =
   var
      noconf: cint
      nonull: bool
      currentConf: ptr tp_confmat
   ## tp_confmat *A;
   var F: FILE
   noconf = 0
   if conf == nil:
      ALLOC(currentConf, 1, tp_confmat)
      nonull = false
   else:
      currentConf = conf
      nonull = true
   F = fopen(UNAVSET, "r")
   if F == nil:
      discard fflush(stdout)
      discard fprintf(stderr, "Unable to open file %s for reading\n", UNAVSET)
      exit(23)
   discard printf("Reading unavoidable set from file `%s\'.\n", UNAVSET)
   discard fflush(stdout)
   noconf = 0
   while not ReadConf(currentConf[], F, nil):
      if noconf >= CONFS:
         discard fflush(stdout)
         discard fprintf(stderr, "More than %d configurations\n", CONFS)
         exit(24)
      GetQuestion(currentConf[], redquestions[noconf])
      Radius(currentConf[])
      if nonull:
         currentConf = cast[ptr tp_confmat](
            cast[uint](currentConf) + uint(sizeof(tp_confmat)))
      inc(noconf)
   if not nonull:
      cFree(currentConf)
   discard printf("Total of %d configurations.\n", noconf)
   discard fflush(stdout)
   discard fclose(F)
   return noconf

## *******************************************************************
##         CheckIso
## Verifies that image is an isomorphism between L and a well-positioned
## induced subconfiguration K of the skeleton of A
## *******************************************************************
proc CheckIso(L: tp_confmat; A: ptr tp_axle; image: tp_vertices; lineno: cint) =
   var
      i: cint
      u: cint
      v: cint
      w: cint
      x: cint
      y: cint
      fu: cint
      deg: cint
      worried: bool
      verts: cint
      ring: cint
      d: cint
      h: cint
      a: cint
      b: cint
      c: cint
      e: cint
   var used: array[CARTVERT, bool]
   var
      X: tp_adjmat
      adjmat: tp_adjmat
   deg = A.low[0]
   verts = cint(L[0][0])
   ##  no verts of free completion of L
   ring = cint(L[0][1])
   ##  ring-size of L
   getAdjmat(A, adjmat)
   u = 0
   while u <= 5 * deg:
      v = 0
      while v <= 5 * deg:
         X[u][v] = 0
         inc(v)
      inc(u)
   ##  Adjacency matrix of image
   fu = 0
   while fu <= 5 * deg:
      used[fu] = false
      inc(fu)
   ##  to mark vertices that are in the image
   ##  first check that image is a valid 1-1 map
   u = ring + 1
   while u <= verts:
      fu = image[u]
      if fu < 0 or fu > 5 * deg or used[fu]:
         error("Isomorphism error 1", lineno)
      used[fu] = true
      if cint(L[u][0]) != A.upp[fu]:
         error("Isomorphism error 2", lineno)
      if fu > 2 * deg:
         i = (fu - 1) mod deg + 1
         if A.low[i] != A.upp[i] or A.low[i] < (fu - 1) div deg + 4:
            error("Isomorphism error 3", lineno)
      inc(u)
   ##  check that image is well-positioned
   i = 1
   while i <= deg:
      if not used[i] and used[deg + i] and
            used[if (i == 1): 2 * deg else: deg + i - 1]:
         error("Isomorphism error 4", lineno)
      inc(i)
   u = ring + 1
   while u <= verts:
      d = cint(L[u][0])
      worried = L[u][d] <= clong(ring)
      ##  We are only checking edges that belong to triangles
      ##  worried is used to check that every edge belongs to a triangle
      i = 1
      while i <= d:
         ##  worried==1 iff L[u][i-1]<=ring
         v = cint(L[u][i])
         if v <= ring:
            worried = true
            inc(i)
            continue
         if image[0] != 0:
            ##  isomorphism is orientation-preserving
            x = image[u]
            y = image[v]
         else:
            ##  isomorphism is orientation-reversing
            x = image[v]
            y = image[u]
         X[x][y] = 1
         w = cint(L[u][if i < d: i + 1 else: 1])
         if w <= ring:
            if worried:
               error("Isomorphism error 5", lineno)
            inc(i)
            continue
         worried = false
         if adjmat[x][y] != image[w]:
            error("Isomorphism error 6", lineno)
         inc(i)
      inc(u)
   ##  test that the image of L is induced
   i = 1
   while i <= deg:
      INDUCHECK(used[0], used[i], X[0][i])
      h = if i == 1: deg else: i - 1
      INDUCHECK(used[h], used[i], X[h][i])
      a = h + deg
      INDUCHECK(used[h], used[a], X[h][a])
      INDUCHECK(used[i], used[a], X[i][a])
      if A.low[i] != A.upp[i]:
         inc(i)
         continue
      b = deg + i
      if A.low[i] == 5:
         INDUCHECK(used[a], used[b], X[a][b])
         inc(i)
         continue
      c = 2 * deg + i
      INDUCHECK(used[a], used[c], X[a][c])
      INDUCHECK(used[c], used[i], X[c][i])
      if A.low[i] == 6:
         INDUCHECK(used[c], used[b], X[c][b])
         inc(i)
         continue
      d = 3 * deg + i
      INDUCHECK(used[c], used[d], X[c][d])
      INDUCHECK(used[d], used[i], X[d][i])
      if A.low[i] == 7:
         INDUCHECK(used[d], used[b], X[d][b])
         inc(i)
         continue
      e = 4 * deg + i
      if A.low[i] != 8:
         error("Unexpected error in CheckIso", lineno)
      INDUCHECK(used[e], used[d], X[e][d])
      INDUCHECK(used[e], used[i], X[e][i])
      INDUCHECK(used[e], used[b], X[e][b])
      inc(i)

## ********************************************************************
##   rootedSubConf   See "subConf" below.
## *********************************************************************
proc rootedSubConf(degree: tp_vertices; adjmat: tp_adjmat; question: tp_question; image: var tp_vertices; x: cint; y: cint; clockwise: cint): bool =
   var
      deg: cint
      j: cint
      w: cint
   var used: array[CARTVERT, bool]
   var qi: int
   j = 0
   while j < CARTVERT:
      used[j] = false
      image[j] = -1
      inc(j)
   deg = degree[0]
   image[0] = clockwise
   image[question[0].z] = x
   image[question[1].z] = y
   used[x] = true
   used[y] = true
   qi = 2
   while qi < VERTS and question[qi].u >= 0:
      let Q = question[qi]
      if clockwise != 0:
         w = adjmat[image[Q.u]][image[Q.v]]
      else:
         w = adjmat[image[Q.v]][image[Q.u]]
      if w == -1:
         return false
      if Q.xi != 0 and Q.xi != degree[w]:
         return false
      if used[w]:
         return false
      image[Q.z] = w
      used[w] = true
      inc(qi)
   ##  test if image is well-positioned
   j = 1
   while j <= deg:
      if not used[j] and used[deg + j] and
            used[if (j == 1): 2 * deg else: deg + j - 1]:
         return false
      inc(j)
   return true

## ********************************************************************
##   subConf
## Given "adjmat", "degree" and "edgelist" derived from an axle A, and
## "question" for a configuration L it tests using [D, theorem (6.3)]
## if L is a well-positioned induced subconfiguration of the skeleton
## of A. If not returns 0; otherwise returns 1, writes an isomorphism
## into image, and sets image[0] to 1 if the isomorphism is orientation-
## preserving, and 0 if it is orientation-reversing.
## ********************************************************************
proc subConf(adjmat: tp_adjmat; degree: tp_vertices; question: tp_question; edgelist: tp_edgelist; image: var tp_vertices): bool =
   var
      i: cint
      x: cint
      y: cint
      pedge: array[MAXELIST, cint]
   pedge = edgelist[question[0].xi][question[1].xi]
   i = 1
   while i <= pedge[0]:
      x = pedge[i]
      inc(i)
      y = pedge[i]
      inc(i)
      if rootedSubConf(degree, adjmat, question, image, x, y, 1) or
            rootedSubConf(degree, adjmat, question, image, x, y, 0):
         return true
   return false

## ********************************************************************
##   addToList   See "GetEdgeList" above.
## *********************************************************************
##  adds the pair u,v to edgelist
proc addToList(edgelist: var tp_edgelist; u: cint; v: cint; degree: tp_vertices) =
   var
      a: cint
      b: cint
      count: cint
   a = degree[u]
   b = degree[v]
   if (a >= b) and (b <= 8) and (a <= 11) and ((a <= 8) or (u == 0)):
      count = edgelist[a][b][0]
      if count + 2 >= MAXELIST:
         discard fflush(stdout)
         discard fprintf(stderr, "More than %d entries in edgelist needed\n", MAXELIST)
         exit(39)
      inc(count)
      edgelist[a][b][count] = u
      inc(count)
      edgelist[a][b][count] = v
      edgelist[a][b][0] = count
   if (b >= a) and (a <= 8) and (b <= 11) and ((b <= 8) or (v == 0)):
      count = edgelist[b][a][0]
      if count + 2 >= MAXELIST:
         discard fflush(stdout)
         discard fprintf(stderr, "More than %d entries in edgelist needed\n", MAXELIST)
         exit(41)
      inc(count)
      edgelist[b][a][count] = v
      inc(count)
      edgelist[b][a][count] = u
      edgelist[b][a][0] = count

## ********************************************************************
##   getEdgeList
## For (a,b) such that a >= b, b <= 8 and a <= 11 computes X=edgelist[a][b]
## defined as follows: X[2*i+1],X[2*i+2] (i=0,1,...,X[0]-1) are all pairs of
## adjacent vertices u,v of the skeleton of A with degrees a,b, respectively
## such that either a<=8 or u=0.
## *********************************************************************
proc getEdgelist(A: ptr tp_axle; edgelist: var tp_edgelist) =
   var
      a: cint
      b: cint
      c: cint
      d: cint
      e: cint
      h: cint
      i: cint
      deg: cint
   deg = A.upp[0]
   a = 5
   while a <= 11:
      b = 5
      while b <= 8 and b <= a:
         edgelist[a][b][0] = 0
         inc(b)
      inc(a)
   i = 1
   while i <= deg:
      addToList(edgelist, 0, i, A.upp)
      h = if (i == 1): deg else: i - 1
      addToList(edgelist, i, h, A.upp)
      a = deg + h
      b = deg + i
      addToList(edgelist, i, a, A.upp)
      addToList(edgelist, i, b, A.upp)
      if A.low[i] != A.upp[i]:
         inc(i)
         continue
      if A.upp[i] == 5:
         addToList(edgelist, a, b, A.upp)
         inc(i)
         continue
      ## ignored statement
      c = 2 * deg + i
      addToList(edgelist, a, c, A.upp)
      addToList(edgelist, i, c, A.upp)
      if A.upp[i] == 6:
         addToList(edgelist, b, c, A.upp)
         inc(i)
         continue
      ## ignored statement
      d = 3 * deg + i
      addToList(edgelist, c, d, A.upp)
      addToList(edgelist, i, d, A.upp)
      if A.upp[i] == 7:
         addToList(edgelist, b, d, A.upp)
         inc(i)
         continue
      if A.upp[i] != 8:
         discard fflush(stdout)
         discard fprintf(stderr, "Unexpected error in `GetEdgeList\'\n")
         exit(36)
      e = 4 * deg + i
      addToList(edgelist, d, e, A.upp)
      addToList(edgelist, i, e, A.upp)
      addToList(edgelist, b, e, A.upp)
      inc(i)

## *******************************************************************
## *******************************************************************
var
   naxles: cint
   noconf: cint
   conf: ptr tp_confmat
   Astack: tp_axle_ptr_list
   B: ptr tp_axle
   redquestions: tp_question_list

## *******************************************************************
## *******************************************************************
proc reduceFree*() =
   if Astack != nil:
      for i in 0..<MAXASTACK:
         if Astack[i] != nil:
            cFree(Astack[i])
            Astack[i] = nil
      cFree(Astack)
      Astack = nil
   if B != nil:
      cFree(B)
      B = nil
   if redquestions != nil:
      cFree(redquestions)
      redquestions = nil
   if conf != nil:
      cFree(conf)
      conf = nil
   naxles = 0
   noconf = 0

## *******************************************************************
##         reduce
## If A==NULL it initializes by allocating memory and reading reducible
## configurations from the file specified by UNAVSET, and computing
## "redquestions" (i.e. questions corresponding to the unavoidable set)
## If A!=NULL it tests reducibility of A as described in [D]
## *******************************************************************
proc reduce*(A: ptr tp_axle; lineno: cint; print: cint): bool{.discardable.} =
   var
      h: cint
      i: cint
      j: cint
      v: cint
      redring: cint
      redverts: cint
   var edgelist: tp_edgelist
   var adjmat: tp_adjmat
   var image: tp_vertices

   if A == nil:
      ALLOC(Astack, MAXASTACK, ptr tp_axle)
      i = 0
      while i < MAXASTACK:
         ALLOC(Astack[i], 1, tp_axle)
         inc(i)
      ALLOC(B, 1, tp_axle)
      redquestions = cast[tp_question_list](cMalloc(uint(CONFS * sizeof(tp_question))))
      if redquestions == nil:
         discard fflush(stdout)
         discard fprintf(stderr,
                           "Insufficient memory. Additional %ld KBytes needed\n",
                           cast[clong](CONFS * sizeof(tp_question) div 1024))
         exit(27)
      conf = cast[ptr tp_confmat](cMalloc(uint(CONFS * sizeof(tp_confmat))))
      if conf == nil:
         discard printf("Not enough memory to store unavoidable set. Additional %ld KBytes needed.\n",
                        cast[clong](CONFS * sizeof(tp_confmat) div 1024))
         discard printf("Therefore cannot do isomorphism verification.\n")
         discard fflush(stdout)
      noconf = GetConf(conf, redquestions)
      return false

   if print != 0: discard printf("Testing reducibility. Putting input axle on stack.\n")
   copyAxle(Astack[0], A)
   naxles = 1
   while naxles > 0:
      dec(naxles)
      copyAxle(B, Astack[naxles])
      if print != 0:
         discard printf("Axle from stack:")
         printAxle(B)
      getAdjmat(B, adjmat)
      getEdgelist(B, edgelist)
      h = 0
      while h < noconf:
         if subConf(adjmat, B.upp, redquestions[h], edgelist, image): break
         inc(h)
      if h == noconf:
         if print != 0: discard printf("Not reducible %d\n", h)
         return false

      redverts = redquestions[h][1].u
      redring = redquestions[h][1].v
      ##  the above are no vertices and ring-size of free completion of K
      ##  could not use conf[h][0][0], because conf may be NULL
      if print != 0:
         discard printf("Conf(%d,%d,%d): ", h div 70 + 1, (h mod 70) div 7 + 1, h mod 7 + 1)
         j = 1
         while j <= redverts:
            if image[j] != -1: discard printf(" %d(%d)", image[j], j)
            inc(j)
         discard printf("\n")
      if conf != nil:
         let currentConf = cast[ptr tp_confmat](cast[uint](conf) + uint(h) * uint(sizeof(tp_confmat)))
         CheckIso(currentConf[], B, image, lineno)
      i = redring + 1
      while i <= redverts:
         v = image[i]
         if B.low[v] == B.upp[v]:
            inc(i)
            continue
         if print != 0:
            discard printf("Lowering upper bound of vertex ")
            discard printf("%d to %d and adding to stack\n", v, B.upp[v] - 1)
         if naxles >= MAXASTACK:
            discard fflush(stdout)
            discard fprintf(stderr, "More than %d elements in axle stack needed\n", MAXASTACK)
            exit(42)
         copyAxle(Astack[naxles], B)
         Astack[naxles].upp[v] = B.upp[v] - 1
         inc(naxles)
         inc(i)

   if print != 0: discard printf("All possibilities for lower degrees tested\n")
   return true

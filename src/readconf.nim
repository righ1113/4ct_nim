import std/[strutils]

const
   VERTS* = 27
   DEG* = 13

type
   tp_confmat* = array[VERTS, array[DEG, clong]]

proc fgets(s: cstring, n: cint, stream: FILE): cstring
   {.importc, cdecl, header: "<stdio.h>".}
proc printf(format: cstring): cint
   {.importc, cdecl, header: "<stdio.h>", varargs.}
proc exit(status: cint): void
   {.importc, cdecl, header: "<stdlib.h>", noreturn.}

template putA(A: ptr clong, i, j: int, value: clong) =
   (cast[ptr UncheckedArray[clong]](A))[i * DEG + j] = value

template getA(A: ptr clong, i, j: int): clong =
   (cast[ptr UncheckedArray[clong]](A))[i * DEG + j]

proc readLine(F: FILE, s: var array[256, char]): bool =
   let p = fgets(cast[cstring](addr s[0]), cint(s.len), F)
   if p == nil:
      return false
   result = true

proc lineString(s: var array[256, char]): string =
   result = $cast[cstring](addr s[0])

proc integers(s: string): seq[int] =
   for token in s.splitWhitespace():
      try:
         result.add(parseInt(token))
      except ValueError:
         break

proc readErr(n: int, name: string) =
   discard printf("error %d while reading configuration %s\n",
      cint(n), name.cstring)
   exit(cint(57))

proc ReadConf*(A: ptr clong, F: FILE, C: ptr clong): bool =
   var
      S, name: array[256, char]
      nameText = ""
      d, i, k, n, r, a, p: int

   while true:
      if not readLine(F, name):
         return true
      nameText = lineString(name)
      var start = 0
      while start < nameText.len and nameText[start] in {' ', '\t'}:
         inc(start)
      nameText = nameText[start..^1]
      if nameText.len == 0 or nameText[0] == '\n':
         continue
      break

   if not readLine(F, S):
      discard printf("error on line 2 while reading %s\n", nameText.cstring)
      exit(cint(11))
   var vals = integers(lineString(S))
   if vals.len != 4:
      discard printf("error on line 2 while reading %s\n", nameText.cstring)
      exit(cint(11))
   putA(A, 0, 0, clong(vals[0]))
   putA(A, 0, 1, clong(vals[1]))
   putA(A, 0, 2, clong(vals[2]))
   putA(A, 0, 3, clong(vals[3]))
   n = vals[0]
   r = vals[1]
   if n >= VERTS:
      discard printf("%s has more than %d vertices\n",
         nameText.cstring, cint(VERTS - 1))
      exit(cint(17))

   if not readLine(F, S):
      discard printf("error on line 3 while reading %s\n", nameText.cstring)
      exit(cint(13))
   vals = integers(lineString(S))
   if vals.len < 1 or 2 * vals[0] + 1 != vals.len:
      discard printf("error on line 3 while reading %s\n", nameText.cstring)
      exit(cint(13))
   for j in 0..<vals.len:
      putA(A, 0, 4 + j, clong(vals[j]))

   for i in 1..n:
      if not readLine(F, S):
         discard printf("error while reading vertex %ld of %s\n",
            clong(i), nameText.cstring)
         exit(cint(14))
      vals = integers(lineString(S))
      if vals.len < 2 or i != vals[0]:
         discard printf("error while reading vertex %ld of %s\n",
            clong(i), nameText.cstring)
         exit(cint(14))
      putA(A, i, 0, clong(vals[1]))
      if vals[1] >= DEG:
         discard printf("Vertex degree larger than %d in %s\n",
            cint(DEG - 1), nameText.cstring)
         exit(cint(14))
      if vals.len - 2 < vals[1]:
         discard printf("error while reading neighbour %ld of %ld of %s\n",
            clong(vals.len - 1), clong(i), nameText.cstring)
         exit(cint(15))
      for j in 1..vals[1]:
         putA(A, i, j, clong(vals[j + 1]))

   if C != nil:
      (cast[ptr UncheckedArray[clong]](C))[0] = clong(n)
   i = 1
   while i <= n:
      if not readLine(F, S):
         discard printf("error while reading coordinates of %s\n",
            nameText.cstring)
         exit(cint(17))
      vals = integers(lineString(S))
      k = vals.len
      if k == 0:
         discard printf("error while reading coordinates of %s\n",
            nameText.cstring)
         exit(cint(17))
      if k > 8:
         k = 8
      if C != nil:
         for j in 0..<k:
            (cast[ptr UncheckedArray[clong]](C))[i + j] = clong(vals[j])
      i += k

   if not readLine(F, S):
      discard printf("No blank line following configuration %s\n",
         nameText.cstring)
      exit(cint(18))
   var blank = lineString(S)
   var blankStart = 0
   while blankStart < blank.len and blank[blankStart] in {' ', '\t'}:
      inc(blankStart)
   blank = blank[blankStart..^1]
   if blank.len > 0 and blank[0] != '\n':
      discard printf("No blank line following configuration %s\n",
         nameText.cstring)
      exit(cint(18))

   if r < 2 or n <= r:
      readErr(1, nameText)
   for i in 1..r:
      if getA(A, i, 0) < 3 or getA(A, i, 0) >= n:
         readErr(2, nameText)
   for i in r + 1..n:
      if getA(A, i, 0) < 5 or getA(A, i, 0) >= n:
         readErr(2, nameText)

   for i in 1..n:
      for j in 1..getA(A, i, 0).int:
         if getA(A, i, j) < 1 or getA(A, i, j) > n:
            readErr(3, nameText)

   for i in 1..r:
      if getA(A, i, 1) != (if i == r: 1 else: i + 1):
         readErr(4, nameText)
      if getA(A, i, getA(A, i, 0).int) != (if i == 1: r else: i - 1):
         readErr(4, nameText)
      for j in 2..<getA(A, i, 0).int:
         if getA(A, i, j) <= r or getA(A, i, j) > n:
            readErr(4, nameText)

   k = 0
   for i in 1..n:
      k += getA(A, i, 0).int
   if k != 6 * (n - 1) - 2 * r:
      readErr(5, nameText)

   for i in r + 1..n:
      k = 0
      d = getA(A, i, 0).int
      for j in 1..d:
         let nextJ = if j < d: j + 1 else: 1
         if getA(A, i, j) > r and getA(A, i, nextJ) <= r:
            inc(k)
            if getA(A, i, (if j < d - 1: j + 2 else: j + 2 - d)) <= r:
               inc(k)
      if k > 2:
         readErr(6, nameText)

   for i in 1..n:
      for j in 1..getA(A, i, 0).int:
         if j == getA(A, i, 0).int:
            if i <= r:
               continue
            a = getA(A, i, 1).int
         else:
            a = getA(A, i, j + 1).int
         k = getA(A, i, j).int
         p = 1
         while p < getA(A, k, 0).int:
            if a == getA(A, k, p).int and i == getA(A, k, p + 1).int:
               break
            inc(p)
         if p == getA(A, k, 0).int and
            (a != getA(A, k, p).int or i != getA(A, k, 1).int):
            readErr(7, nameText)

   result = false

proc ReadConf*(A: var tp_confmat, F: FILE, C: ptr clong): bool =
   ReadConf(cast[ptr clong](addr A), F, C)

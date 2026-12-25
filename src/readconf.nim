{.compile: "readconf.c".}

const
   VERTS* = 27
   DEG* = 13

type
   tp_confmat* = array[VERTS, array[DEG, clong]]

##  must be long
proc ReadConf*(a1: ptr clong; a2: FILE; a3: ptr clong): bool {.importc, cdecl.}

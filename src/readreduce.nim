{.compile: "readreduce.c".}

import
   readutil, readconf

const
   UNAVSET* = "data/unavoidable.txt"
   CONFS* = 640
   MAXELIST* = 134
   MAXASTACK* = 5

type
   tp_query* {.bycopy.} = object
      u*: cint
      v*: cint
      z*: cint
      xi*: cint
   tp_question* = array[VERTS, tp_query]
   tp_edgelist* = array[12, array[9, array[MAXELIST, cint]]]

##  int  GetConf(tp_confmat *, tp_question *);
##  void GetQuestion(tp_confmat, tp_question);
##  void Radius(tp_confmat);
##  void CheckIso(tp_confmat, tp_axle *, tp_vertices, int);
##  bool rootedSubConf(tp_vertices, tp_adjmat, tp_question, tp_vertices, int, int, int);
##  bool subConf(tp_adjmat, tp_vertices, tp_question, tp_edgelist, tp_vertices);
##  void getEdgelist(tp_axle *, tp_edgelist);
##  void addToList(tp_edgelist, int, int, tp_vertices);
proc reduce*(a1: ptr tp_axle; a2: cint; a3: cint): bool {.importc, cdecl, discardable.}

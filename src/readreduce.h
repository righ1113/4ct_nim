#ifndef READREDUCE_H
#define READREDUCE_H

#include <stdbool.h>
#include "readutil.h"
#include "readconf.h"
#define UNAVSET    "data/unavoidable.txt" /* file containing unav set */
#define CONFS      640               /* max number of configurations */
#define MAXELIST   134               /* length of edgelist[a][b] */
#define MAXASTACK  5                 /* max height of Astack (see "reduce") */
typedef struct {
  int u;
  int v;
  int z;
  int xi;
} tp_query;
typedef tp_query tp_question[VERTS];
typedef int tp_edgelist[12][9][MAXELIST];

// int  GetConf(tp_confmat *, tp_question *);
// void GetQuestion(tp_confmat, tp_question);
// void Radius(tp_confmat);
// void CheckIso(tp_confmat, tp_axle *, tp_vertices, int);
// bool rootedSubConf(tp_vertices, tp_adjmat, tp_question, tp_vertices, int, int, int);
// bool subConf(tp_adjmat, tp_vertices, tp_question, tp_edgelist, tp_vertices);
// void getEdgelist(tp_axle *, tp_edgelist);
// void addToList(tp_edgelist, int, int, tp_vertices);
bool reduce(tp_axle *, int, int);

#endif

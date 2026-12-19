#include <stdlib.h>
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

/*********************************************************************
        GetQuestion
Computes a question Q=(Q[0],Q[1],...,Q[n]) for L. Moreover, sets
Q[1].u to be the number of vertices of the free completion of L,
and Q[1].v to be the ring-size of L. Also sets Q[n+1].u=-1 to
indicate end
*********************************************************************/
void GetQuestion(tp_confmat L, tp_question Q) {
  int nverts, max, ring, found[VERTS];
  int d, g, h, i, j, r, t, u, v, w, best, secondbest, nfound, search;

  nverts = Q[1].u = L[0][0];
  ring = Q[1].v = L[0][1];
  for (v = 0; v <= nverts; v++)
    found[v] = 0;
  for (max = 0, v = ring + 1; v <= nverts; v++) {
    if (L[v][0] > max) {
      max = L[v][0];
      best = v;
    }
  }
  Q[0].z = best;
  Q[0].xi = L[best][0];
  found[best] = 1;
  for (max = 0, i = 1; i <= L[best][0]; i++) {
    v = L[best][i];
    if (v <= ring)
      continue;
    if (L[v][0] > max) {
      max = L[v][0];
      secondbest = v;
    }
  }
  Q[1].z = secondbest;
  Q[1].xi = L[secondbest][0];
  found[secondbest] = 1;
  nfound = 2;
  for (search = 0; search < nfound; search++) {
    v = Q[search].z;
    if (v <= ring)
      continue;
    d = L[v][0];
    for (i = 1; !found[L[v][i]]; i++);
    for (h = (i == 1) ? d : i - 1; h != i; h = (h == 1) ? d : h - 1) {
      u = L[v][h];
      if (u <= ring)
        break;
      if (found[u])
        continue;
      Q[nfound].z = u;
      Q[nfound].xi = u > ring ? L[u][0] : 0;
      Q[nfound].u = L[v][(h == d) ? 1 : h + 1];
      Q[nfound].v = v;
      nfound++;
      found[u] = 1;
    }
    if (h == i)
    continue;
    for (j = (i == d) ? 1 : i + 1;; j = (j == d) ? 1 : j + 1) {
      w = L[v][j];
      if (w <= ring)
        break;
      if (found[w])
        continue;
      Q[nfound].z = w;
      Q[nfound].xi = w > ring ? L[w][0] : 0;
      Q[nfound].u = v;
      Q[nfound].v = L[v][(j == 1) ? d : j - 1];
      nfound++;
      found[w] = 1;
    }
    r = (h >= j) ? h - j : h - j + d;
    if (r <= 2)
      continue;
    Q[nfound].z = u;
    Q[nfound].xi = u > ring ? L[u][0] : 0;
    Q[nfound].u = L[v][(h == d) ? 1 : h + 1];
    Q[nfound].v = v;
    nfound++;
    for (g = (h == 1) ? d : h - 1; g != j; g = (g == 1) ? d : g - 1) {
      t = L[v][g];
      if ((t <= ring) || (found[t])) {
        (void) printf("error in getquestions\n");
        exit(1);
      }
      Q[nfound].z = t;
      Q[nfound].xi = t > ring ? L[t][0] : 0;
      Q[nfound].u = Q[nfound - 1].z;
      Q[nfound].v = v;
      nfound++;
      found[t] = 1;
    }
  }
  Q[nfound].u = -1;	/* indicates end */
}/* GetQuestion */

/***********************************************************************
        Radius  Prints an error message and exits if L does not have radius at most two.
************************************************************************/
void Radius(tp_confmat L) {
  int i, j, u, v, verts, ring;
  static tp_vertices reached;

  verts = L[0][0];
  ring = L[0][1];
  for (u = ring + 1; u <= verts; u++) {
    /* u is a candidate for a center */
    for (v = ring + 1; v <= verts; v++)
      reached[v] = 0;
    reached[u] = 1;
    for (i = 1; i <= L[u][0]; i++) {
      v = L[u][i];
      reached[v] = 1;
      if (v > ring)
        for (j = 1; j <= L[v][0]; j++)
          reached[L[v][j]] = 1;
    }
    for (v = ring + 1; v <= verts; v++)
      if (!reached[v])
        break;
    if (v == verts + 1)
      return;
  }
  fflush(stdout);
  (void) fprintf(stderr, "A configuration does not have radius at most two\n");
  exit(38);
}/* Radius */

/*********************************************************************
        GetConf
Reads unavoidable set from the file called UNAVSET. For the i-th member
(i=0,1,...), say L, it verifies that L has radius at most two, computes
a question for L and stores it in redquestions[i], and if conf!=NULL it
stores L in conf[i].
**********************************************************************/
int GetConf(tp_confmat *conf, tp_question *redquestions) {
  int noconf, nonull;
  //tp_confmat *A;
  FILE *F;

  noconf = 0;
  if (conf == NULL) {
    ALLOC(conf, 1, tp_confmat);
    nonull = 0;
  } else
    nonull = 1;
  F = fopen(UNAVSET, "r");
  if (F == NULL) {
    fflush(stdout);
    (void) fprintf(stderr, "Unable to open file %s for reading\n", UNAVSET);
    exit(23);
  }
  (void) printf("Reading unavoidable set from file `%s'.\n", UNAVSET);
  fflush(stdout);
  for (noconf = 0; !ReadConf(*conf, F, NULL); noconf++) {
    if (noconf >= CONFS) {
      fflush(stdout);
      (void) fprintf(stderr, "More than %d configurations\n", CONFS);
      exit(24);
    }
    GetQuestion(*conf, redquestions[noconf]);
    Radius(*conf);
    if (nonull)
      conf++;
  }
  if (!nonull)
    free(conf);
  (void) printf("Total of %d configurations.\n", noconf);
  fflush(stdout);
  (void) fclose(F);
  return (noconf);
}/* GetConf */

/*********************************************************************
        CheckIso
Verifies that image is an isomorphism between L and a well-positioned
induced subconfiguration K of the skeleton of A
*********************************************************************/
void CheckIso(tp_confmat L, tp_axle *A, tp_vertices image, int lineno) {
  int i, u, v, w, x, y, fu, deg, worried, verts, ring, d, h, a, b, c, e;
  static tp_vertices used;
  static tp_adjmat X, adjmat;

  deg = A->low[0];
  verts = L[0][0];	/* no verts of free completion of L */
  ring = L[0][1];	/* ring-size of L */
  getAdjmat(A, adjmat);
  for (u = 0; u <= 5 * deg; u++)
    for (v = 0; v <= 5 * deg; v++)
      X[u][v] = 0;	/* Adjacency matrix of image */
  for (fu = 0; fu <= 5 * deg; fu++)
    used[fu] = 0;	/* to mark vertices that are in the image */

  /* first check that image is a valid 1-1 map */
  for (u = ring + 1; u <= verts; u++) {
    fu = image[u];
    if (fu < 0 || fu > 5 * deg || used[fu])
      error("Isomorphism error 1", lineno);
    used[fu] = 1;
    if (L[u][0] != A->upp[fu])
      error("Isomorphism error 2", lineno);
    if (fu > 2 * deg) {
      i = (fu - 1) % deg + 1;
    if (A->low[i] != A->upp[i] || A->low[i] < (fu - 1) / deg + 4)
      error("Isomorphism error 3", lineno);
    }
  }

  /* check that image is well-positioned */
  for (i = 1; i <= deg; i++)
    if (!used[i] && used[deg + i] && used[(i == 1) ? 2 * deg : deg + i - 1])
      error("Isomorphism error 4", lineno);

  /* test that image of L is a subconfiguration */
  for (u = ring + 1; u <= verts; u++) {
    d = L[u][0];
    worried = L[u][d] > ring ? 0 : 1;
    /* We are only checking edges that belong to triangles */
    /* worried is used to check that every edge belongs to a triangle */
    for (i = 1; i <= L[u][0]; i++) {
      /* worried==1 iff L[u][i-1]<=ring */
      v = L[u][i];
      if (v <= ring) {
        worried = 1;
        continue;
      }
      if (image[0]) {	/* isomorphism is orientation-preserving */
        x = image[u];
        y = image[v];
      } else {	/* isomorphism is orientation-reversing */
        x = image[v];
        y = image[u];
      }
      X[x][y] = 1;
      w = L[u][i < d ? i + 1 : 1];
      if (w <= ring) {
        if (worried)
          error("Isomorphism error 5", lineno);
        continue;
      }
      worried = 0;
      if (adjmat[x][y] != image[w])
        error("Isomorphism error 6", lineno);
    }
  }

  /* test that the image of L is induced */
  for (i = 1; i <= deg; i++) {
    INDUCHECK(used[0], used[i], X[0][i]);
    h = i == 1 ? deg : i - 1;
    INDUCHECK(used[h], used[i], X[h][i]);
    a = h + deg;
    INDUCHECK(used[h], used[a], X[h][a]);
    INDUCHECK(used[i], used[a], X[i][a]);
    if (A->low[i] != A->upp[i])
      continue;
    b = deg + i;
    if (A->low[i] == 5) {
      INDUCHECK(used[a], used[b], X[a][b]);
      continue;
    }
    c = 2 * deg + i;
    INDUCHECK(used[a], used[c], X[a][c]);
    INDUCHECK(used[c], used[i], X[c][i]);
    if (A->low[i] == 6) {
      INDUCHECK(used[c], used[b], X[c][b]);
      continue;
    }
    d = 3 * deg + i;
    INDUCHECK(used[c], used[d], X[c][d]);
    INDUCHECK(used[d], used[i], X[d][i]);
    if (A->low[i] == 7) {
      INDUCHECK(used[d], used[b], X[d][b]);
      continue;
    }
    e = 4 * deg + i;
    if (A->low[i] != 8)
      error("Unexpected error in CheckIso", lineno);
    INDUCHECK(used[e], used[d], X[e][d]);
    INDUCHECK(used[e], used[i], X[e][i]);
    INDUCHECK(used[e], used[b], X[e][b]);
  }
}/* CheckIso */

/**********************************************************************
  rootedSubConf   See "subConf" below.
***********************************************************************/
bool rootedSubConf(tp_vertices degree, tp_adjmat adjmat, tp_question question, tp_vertices image, int x, int y, int clockwise) {
  int deg, j, w;
  static int used[CARTVERT];
  tp_query *Q;

  for (j = 0; j < CARTVERT; j++) { used[j] = 0; image[j] = -1; }
  deg = degree[0]; image[0] = clockwise;
  MEQUAL4(image[question[0].z], x, image[question[1].z], y, used[x], 1, used[y], 1);
  for (Q = question + 2; Q->u >= 0; Q++) {
    if (clockwise)
      w = adjmat[image[Q->u]][image[Q->v]];
    else
      w = adjmat[image[Q->v]][image[Q->u]];
    if (w == -1)                     return (0);
    if (Q->xi && Q->xi != degree[w]) return (0);
    if (used[w])                     return (0);
    image[Q->z] = w; used[w] = 1;
  }
  /* test if image is well-positioned */
  for (j = 1; j <= deg; j++)
    if (!used[j] && used[deg + j] && used[(j == 1) ? 2 * deg : deg + j - 1])
      return false;
  return true;
}/* rootedSubConf */

/**********************************************************************
  subConf
Given "adjmat", "degree" and "edgelist" derived from an axle A, and
"question" for a configuration L it tests using [D, theorem (6.3)]
if L is a well-positioned induced subconfiguration of the skeleton
of A. If not returns 0; otherwise returns 1, writes an isomorphism
into image, and sets image[0] to 1 if the isomorphism is orientation-
preserving, and 0 if it is orientation-reversing.
***********************************************************************/
bool subConf(tp_adjmat adjmat, tp_vertices degree, tp_question question, tp_edgelist edgelist, tp_vertices image) {
  int i, x, y, *pedge;

  pedge = edgelist[question[0].xi][question[1].xi];
  for (i = 1; i <= pedge[0]; i++) {
    x = pedge[i++]; y = pedge[i];
    if (rootedSubConf(degree, adjmat, question, image, x, y, 1) || rootedSubConf(degree, adjmat, question, image, x, y, 0))
      return true;
  }
  return false;
}

/**********************************************************************
  addToList   See "GetEdgeList" above.
***********************************************************************/
/* adds the pair u,v to edgelist */
void addToList(tp_edgelist edgelist, int u, int v, tp_vertices degree) {
  int a, b, *e;

  a = degree[u]; b = degree[v];
  if ((a >= b) && (b <= 8) && (a <= 11) && ((a <= 8) || (u == 0))) {
    e = edgelist[a][b];
    if (e[0] + 2 >= MAXELIST) {
      (void)fflush(stdout); (void)fprintf(stderr, "More than %d entries in edgelist needed\n", MAXELIST); exit(39);
    }
    e[++e[0]] = u; e[++e[0]] = v;
  }
  if ((b >= a) && (a <= 8) && (b <= 11) && ((b <= 8) || (v == 0))) {
    e = edgelist[b][a];
    if (e[0] + 2 >= MAXELIST) {
      (void)fflush(stdout); (void)fprintf(stderr, "More than %d entries in edgelist needed\n", MAXELIST); exit(41);
    }
    e[++e[0]] = v; e[++e[0]] = u;
  }
}

/**********************************************************************
  GetEdgeList
For (a,b) such that a >= b, b <= 8 and a <= 11 computes X=edgelist[a][b]
defined as follows: X[2*i+1],X[2*i+2] (i=0,1,...,X[0]-1) are all pairs of
adjacent vertices u,v of the skeleton of A with degrees a,b, respectively
such that either a<=8 or u=0.
***********************************************************************/
void getEdgelist(tp_axle *A, tp_edgelist edgelist) {
  int a, b, c, d, e, h, i, deg;

  deg = A->upp[0];
  for (a = 5; a <= 11; a++)
    for (b = 5; b <= 8 && b <= a; b++)
      edgelist[a][b][0] = 0;
  for (i = 1; i <= deg; i++) {
    addToList(edgelist, 0, i, A->upp);
    h = (i == 1) ? deg : i - 1;
    addToList(edgelist, i, h, A->upp);
    a = deg + h; b = deg + i;
    addToList(edgelist, i, a, A->upp);
    addToList(edgelist, i, b, A->upp);
    if (A->low[i] != A->upp[i]) continue;
    /* in this case we are not interested in the fan edges */
    if (A->upp[i] == 5) { addToList(edgelist, a, b, A->upp); continue; }; c = 2 * deg + i;
    addToList(edgelist, a, c, A->upp);
    addToList(edgelist, i, c, A->upp);
    if (A->upp[i] == 6) { addToList(edgelist, b, c, A->upp); continue; }; d = 3 * deg + i;
    addToList(edgelist, c, d, A->upp);
    addToList(edgelist, i, d, A->upp);
    if (A->upp[i] == 7) { addToList(edgelist, b, d, A->upp); continue; }
    if (A->upp[i] != 8) {
      (void) fflush(stdout); (void) fprintf(stderr, "Unexpected error in `GetEdgeList'\n"); exit(36);
    }
    e = 4 * deg + i;
    addToList(edgelist, d, e, A->upp);
    addToList(edgelist, i, e, A->upp);
    addToList(edgelist, b, e, A->upp);
  }
}/* GetEdgeList */

/*********************************************************************
        reduce
If A==NULL it initializes by allocating memory and reading reducible
configurations from the file specified by UNAVSET, and computing
"redquestions" (i.e. questions corresponding to the unavoidable set)
If A!=NULL it tests reducibility of A as described in [D]
*********************************************************************/
bool reduce(tp_axle *A, int lineno, int print) {
  int h, i, j, v, redring, redverts;
  static int naxles, noconf;
  static tp_confmat *conf;
  static tp_edgelist edgelist;
  static tp_adjmat adjmat;
  static tp_vertices image;
  static tp_axle **Astack, *B;
  static tp_question *redquestions;

  if (A == NULL) {
    ALLOC(Astack, MAXASTACK, tp_axle *);
    for (i = 0; i < MAXASTACK; i++) ALLOC(Astack[i], 1, tp_axle);
    ALLOC(B, 1, tp_axle);
    redquestions = (tp_question *) malloc(CONFS * sizeof(tp_question));
    if (redquestions == NULL) {
      fflush(stdout); (void) fprintf(stderr, "Insufficient memory. Additional %ld KBytes needed\n", (int) CONFS * sizeof(tp_question) / 1024); exit(27);
    }
    conf = (tp_confmat *) malloc(CONFS * sizeof(tp_confmat));
    if (conf == NULL) {
      (void) printf("Not enough memory to store unavoidable set. Additional %ld KBytes needed.\n", (int) CONFS * sizeof(tp_confmat) / 1024);
      (void) printf("Therefore cannot do isomorphism verification.\n"); fflush(stdout);
    }
    noconf = GetConf(conf, redquestions);
    return false;
  }

  /* This part is executed when A!=NULL */
  if (print) (void)printf("Testing reducibility. Putting input axle on stack.\n");

  copyAxle(Astack[0], A);
  for (naxles = 1; naxles > 0;) {
    copyAxle(B, Astack[--naxles]);
    if (print) { (void) printf("Axle from stack:"); printAxle(B); }
    getAdjmat(B, adjmat);
    getEdgelist(B, edgelist);
    for (h = 0; h < noconf; ++h)
      if (subConf(adjmat, B->upp, redquestions[h], edgelist, image)) break;
    if (h == noconf) {
      if (print) (void)printf("Not reducible %d\n", h);
      return false;
    }
    /* Semi-reducibility test found h-th configuration, say K, appearing */
    redverts = redquestions[h][1].u;
    redring = redquestions[h][1].v;
    /* the above are no vertices and ring-size of free completion of K */
    /* could not use conf[h][0][0], because conf may be NULL           */

    if (print) {
      (void) printf("Conf(%d,%d,%d): ", h / 70 + 1, (h % 70) / 7 + 1, h % 7 + 1);
      for (j = 1; j <= redverts; j++) {
        if (image[j] != -1)
          (void) printf(" %d(%d)", image[j], j);
      }
      (void) printf("\n");
    }
    if (conf != NULL) CheckIso(conf[h], B, image, lineno);
    /* Double-check isomorphism */

    for (i = redring + 1; i <= redverts; i++) {
      v = image[i];
      if (B->low[v] == B->upp[v])
        continue;
      if (print) {
        (void) printf("Lowering upper bound of vertex ");
        (void) printf("%d to %d and adding to stack\n", v, B->upp[v] - 1);
      }
      if (naxles >= MAXASTACK) {
        fflush(stdout); (void) fprintf(stderr, "More than %d elements in axle stack needed\n", MAXASTACK); exit(42);
      }
      copyAxle(Astack[naxles], B);
      Astack[naxles]->upp[v] = B->upp[v] - 1; naxles++;
    }
  }
  if (print) (void)printf("All possibilities for lower degrees tested\n");
  return true;
}/* reduce */

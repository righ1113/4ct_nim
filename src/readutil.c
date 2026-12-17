#include "readutil.h"
#include <stdlib.h>

/*********************************************************************
  doFan   Does one fan of adjmat
*********************************************************************/
void doFan(int deg, int i, int k, tp_adjmat adjmat) {
  int a = i == 1 ? 2 * deg : deg + i - 1, b = deg + i, c, d, e;

  if (k == 5) {
    MEQUAL3(adjmat[i][a], b, adjmat[a][b], i, adjmat[b][i], a);
    return;
  }
  c = 2 * deg + i;
  MEQUAL3(adjmat[i][a], c, adjmat[a][c], i, adjmat[c][i], a);
  if (k == 6) {
    MEQUAL3(adjmat[i][c], b, adjmat[c][b], i, adjmat[b][i], c);
    return;
  }
  d = 3 * deg + i;
  MEQUAL3(adjmat[i][c], d, adjmat[c][d], i, adjmat[d][i], c);
  if (k == 7) {
    MEQUAL3(adjmat[i][d], b, adjmat[d][b], i, adjmat[b][i], d);
    return;
  }
  e = 4 * deg + i;
  MEQUAL3(adjmat[i][d], e, adjmat[d][e], i, adjmat[e][i], d);
  MEQUAL3(adjmat[i][e], b, adjmat[e][b], i, adjmat[b][i], e);
}/* doFan */

/*********************************************************************
  getAdjmat
Computes adjmat defined as follows. Let G=G(L), where L is the
skeleton of A. Notice that G only depends on u_B(i) for i=0,1,..,deg.
Then adjmat[u][v]=w if u,v,w form a clockwise triangle in G, and
adjmat[u][v]=-1 if w does not exist.
*********************************************************************/
void getAdjmat(tp_axle *A, tp_adjmat adjmat) {
  int deg = A->low[0], a, b, h, i;

  for (a = 0; a < CARTVERT; a++)
    for (b = 0; b < CARTVERT; b++)
      adjmat[a][b] = -1;
  for (i = 1; i <= deg; i++) {
    h = i == 1 ? deg : i - 1;
    MEQUAL4(adjmat[0][h], i, adjmat[i][0], h, adjmat[h][i], 0, a, deg + h);
    MEQUAL3(adjmat[i][h], a, adjmat[a][i], h, adjmat[h][a], i);
    if (A->upp[i] < 9) doFan(deg, i, A->upp[i], adjmat);
  }
}/* getAdjmat */

/*********************************************************************
        copyAxle  Copies B into A.
*********************************************************************/
void copyAxle(tp_axle *A, tp_axle *B) {
  int j, deg5 = 5 * B->upp[0];

  for (j = 0; j <= deg5; j++) { A->low[j] = B->low[j]; A->upp[j] = B->upp[j]; }
  return;
}/* copyAxle */

/*********************************************************************
        printAxle   Prints A on one line of stdout, followed by EOL
*********************************************************************/
void printAxle(tp_axle *A) {
  int i, deg = A->upp[0];

  for (i = 1; i <= 5 * deg; ++i) {
    if (A->low[i] == 5 && A->upp[i] == INFTY) continue;
    (void)printf(" %d:%d", i, A->low[i]);
    if (A->low[i] != A->upp[i]) {
      if (A->upp[i] == INFTY) { (void)printf("+"); }
      else                    { (void)printf("%d", A->upp[i]); }
    }
    (void)printf(" ");
  }
  (void)printf("\n");
  return;
}/* printAxle */

/*************************************************************************
      error   Prints an error message and exits.
*************************************************************************/
void error(const char* message, int lineno) {
  fflush(stdout); (void)fprintf(stderr, "%s on line %d\n", message, lineno); exit(lineno);
}

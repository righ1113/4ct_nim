#include <stdlib.h>
#include <stdbool.h>
#include "readutil.h"
#define RULEFILE   "data/rules.txt" /* file containing rules */
#define MAXOUTLETS 110         /* max number of outlets */
typedef struct {
  int number;  /* +/-n for outlet corresponding to rule n, always !=0 */
  int nolines; /* |M(T)| */
  int value;
  int pos[17];
  int low[17];
  int upp[17];
} tp_outlet;

/*********************************************************************
        DoOutlet
Creates one outlet T from input data. The sign of "number" determines
whether r(T)=1 or r(T)=-1. The order of arguments X, Y determines sense
(clockwise/counterclockwise).
*********************************************************************/
bool DoOutlet(tp_axle *A, int number, int X[], int Y[], int z[], int b[], tp_outlet *T, int lineno)
{
  int i, j, k, phi[17], u, v, deg;
  static tp_adjmat adjmat;

  getAdjmat(A, adjmat);
  deg = A->low[0];
  T->nolines = z[0] - 1;
  T->number = number;
  for (i = 0; i < 17; i++)
    phi[i] = -1;
  if (number > 0) {
    phi[0] = 1;
    phi[1] = 0;
    T->value = 1;
    k = 1;
  } else {
    phi[0] = 0;
    phi[1] = 1;
    T->value = -1;
    k = 0;
  }
  T->pos[0] = 1;

  /* compute phi */
  for (i = j = 0; j < z[0]; i++, j++) {
    T->low[i] = b[j] / 10;
    T->upp[i] = b[j] % 10;
    if (T->upp[i] == 9)
      T->upp[i] = INFTY;
    if (T->low[i] == 0)
      T->low[i] = T->upp[i];
    /* checking (T2) */
    if (T->low[i] > T->upp[i])
      error("Condition (T2) from def of outlet violated", lineno);
    /* checking (T3) */
    if (T->low[i] < 5 || T->low[i] > 9 || T->upp[i] > INFTY || T->upp[i] == 9)
      error("Condition (T3) from def of outlet violated", lineno);
    if (j == k) {
      if (T->low[k] > deg || T->upp[k] < deg)
        return false;
      /* if above true then outlet cannot apply for this degree */
      i--;
      continue;
    }
    if (j >= 2) {	/* now computing T->pos[i] */
      u = phi[X[z[j]]];
      v = phi[Y[z[j]]];
      if (u < 0 || u > 5 * deg || v < 0 || v > 5 * deg)
        error("Rule references illegal vertex", lineno);
      T->pos[i] = phi[z[j]] = adjmat[u][v];
    }
    u = T->pos[i];
    if (u <= 0 || u > 5 * deg)
      error("Rule uses illegal vertex", lineno);
    if (u <= deg && T->low[i] == T->upp[i])
      doFan(deg, u, T->low[i], adjmat);	/* update adjmat */
  }
  /* Condition (T4) is checked in CheckIso */
  return true;
}/* DoOutlet */

/************************************************************************
        ReadOutlets
Assumes that A is the trivial axle of degree deg, where deg=A->low[0].
Reads rules, computes corresponding axles of degree deg and stores
them in outlet[0],...,outlet[nouts-1]. Returns nouts (i.e. the number
of outlets constructed. The array outlet must be already allocated and
of size >=MAXOUTLET.
*************************************************************************/
int ReadOutlets(tp_axle *A, tp_outlet outlet[]) {
  char line[512], *ch, s[64];
  int lineno, n, nouts, number, i, norules;
  int z[17], b[17];	/* input data */
  tp_outlet *T;
  FILE *F;
  static int U[] = {0, 0, 0, 1, 0, 3, 2, 1, 4, 3, 8, 3, 0, 0, 5, 6, 15};
  static int V[] = {0, 0, 1, 0, 2, 0, 1, 3, 2, 5, 2, 9, 4, 12, 0, 1, 1};

  /* See the last paragraph of [D, Section 2]. */
  F = fopen(RULEFILE, "r");
  if (F == NULL) {
    (void) fflush(stdout);
    (void) fprintf(stderr, "Unable to open file %s for reading\n", RULEFILE);
    exit(405);
  }
  (void) printf("Reading rules from file `%s'.\n", RULEFILE);
  (void) fflush(stdout);
  n = -1;	/* size of M(T) or -1 if there is no T */
  T = outlet;
  norules = 0;
  for (nouts = 0, lineno = 1; fgets(line, sizeof(line), F) != NULL; lineno++) {
    for (ch = line; *ch == ' ' || *ch == '\t'; ++ch);
    if (*ch == '#' || *ch == '\\' || *ch == '\n' || *ch == '\0')
      continue;
    /* starting to read a new rule */
    norules++;
    if (sscanf(line, "%d%s", &number, s) != 2)
      error("Unable to read first line of rule", lineno);
    if (number == 0)
      error("Rule has number zero", lineno);

    if (*s == 'i') {
      if (n < 0)
        error("Illegal rule reference", lineno);
      /* invert previous rule */
      if (nouts >= MAXOUTLETS - 2)
        error("Too many outlets", lineno);
      if (DoOutlet(A, number, V, U, z, b, T, lineno)) {
        nouts++;
        T++;
      }
      if (DoOutlet(A, -number, V, U, z, b, T, lineno)) {
        nouts++;
        T++;
      }
    } else {
      if (sscanf(line, "%*d%d%d", &b[0], &b[1]) != 2)
        error("Unable to read source or sink", lineno);
      if (fgets(line, sizeof(line), F) == NULL)
        error("Unexpected end of rule file", lineno);
      ++lineno;
      for (ch = line; *ch == ' ' || *ch == '\t'; ++ch);
      for (n = 2; *ch != '\0' && *ch != '\n'; n++) {
        if (n > 16)
          error("Too many vertices in a rule", lineno);
        if (sscanf(ch, "%d%d", z + n, b + n) != 2)
          error("Syntax error in rule file", lineno);
        if (z[n] < 0 || z[n] > 16)
          error("Illegal entry in rule file", lineno);
        for (i = 0; i < 2; i++) {
          for (; *ch >= '0' && *ch <= '9'; ch++);
          for (; *ch == ' ' || *ch == '\t'; ch++);
        }
      }
      z[0] = n;
      /* completed reading rule */
      if (nouts >= MAXOUTLETS - 2)
        error("Too many outlets", lineno);
      if (DoOutlet(A, number, U, V, z, b, T, lineno)) {
        nouts++;
        T++;
      }
      if (DoOutlet(A, -number, U, V, z, b, T, lineno)) {
        nouts++;
        T++;
      }
    }
  }

  (void) printf("Total of %d rules resulted in %d outlets of degree %d.\n", norules, nouts, A->low[0]);
  (void) fflush(stdout);
  (void) fclose(F);
  return (nouts);
}/* ReadOutlets  checkHubcap() から一回呼ばれるだけ */

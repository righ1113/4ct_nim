#include "readconf.h"
#include <stdlib.h>

/**********************************************************************
  ReadErr   Prints an error message and exits
***********************************************************************/
void ReadErr(int n, char name[]) {
  (void) printf("error %d while reading configuration %s\n", n, name); exit(57);
}
/************************************************************************
        ReadConf
Reads one configuration matrix from file F and stores in A, if C!=NULL
puts coordinates there. If successful returns 0, on end of file returns 1,
if error exits. F must be open for reading. If K is the configuration,
and G its free completion, then A[0][0]=|V(G)|, A[0][1]=ring-size of K,
A[i][0]=d_G(i) for all i, and A[i][0]=d_G(i) =gamma_K(i) for i>ring-size,
A[i][j] (j=1,2,...,L[i][0]) are the neighbors of i in G listed in clockwise
order. See `Reducibility in the Four-Color Theorem' for more details.
*************************************************************************/
bool ReadConf(tp_confmat A, FILE *F, long *C) {
  char S[256], *t, name[256];
  long d, i, j, k, n, r, a, p;

  name[0] = '\0';
  t = name;
  while (*t == '\0' || *t == '\n') {
    if (fgets(name, sizeof(name), F) == NULL)
      return true;
    for (t = name; *t == ' ' || *t == '\t'; t++);
  }
  (void) fgets(S, sizeof(S), F);
  /* No verts, ringsize, no extendable colourings, max cons subset */
  if (sscanf(S, "%ld%ld%ld%ld", &A[0][0], &A[0][1], &A[0][2], &A[0][3]) != 4) {
    (void) printf("error on line 2 while reading %s\n", name);
    exit(11);
  }
  n = A[0][0];
  r = A[0][1];
  if (n >= VERTS) {
    (void) printf("%s has more than %d vertices\n", name, VERTS - 1);
    exit(17);
  }
  (void) fgets(S, sizeof(S), F);	/* Contract */
  i = sscanf(S, "%ld%ld%ld%ld%ld%ld%ld%ld%ld", &A[0][4], &A[0][5], &A[0][6], &A[0][7], &A[0][8], &A[0][9], &A[0][10], &A[0][11], &A[0][12]);
  if (2 * A[0][4] + 1 != i) {
    (void) printf("error on line 3 while reading %s\n", name);
    exit(13);
  }
  /* Reading adjacency list */
  for (i = 1; i <= n; i++) {
    (void) fgets(S, sizeof(S), F);
    if (sscanf(S, "%ld%ld", &j, &A[i][0]) != 2 || i != j) {
      (void) printf("error while reading vertex %ld of %s\n", i, name);
      exit(14);
    }
    if (A[i][0] >= DEG) {
      (void) printf("Vertex degree larger than %d in %s\n", DEG - 1, name);
      exit(14);
    }
    for (t = S; *t < '0' || *t > '9'; t++);
    for (; *t >= '0' && *t <= '9'; t++);
    for (; *t < '0' || *t > '9'; t++);
    for (; *t >= '0' && *t <= '9'; t++);
    for (j = 1; j <= A[i][0]; j++) {
      if (sscanf(t, "%ld", &A[i][j]) != 1) {
        (void) printf("error while reading neighbour %ld of %ld of %s\n", j, i, name);
        exit(15);
      }
      for (; *t < '0' || *t > '9'; t++);
      for (; *t >= '0' && *t <= '9'; t++);
    }	/* j */
  }	/* i */

  /* Reading coordinates */
  if (C != NULL)
    C[0] = n;
  for (i = 1; i <= n;) {
    (void) fgets(S, sizeof(S), F);
    if (C == NULL)
      k = sscanf(S, "%ld%ld%ld%ld%ld%ld%ld%ld", &j, &j, &j, &j, &j, &j, &j, &j);
    else
      k = sscanf(S, "%ld%ld%ld%ld%ld%ld%ld%ld", C + i, C + i + 1, C + i + 2, C + i + 3, C + i + 4, C + i + 5, C + i + 6, C + i + 7);
    if (k == 0) {
      (void) printf("error while reading coordinates of %s\n", name);
      exit(17);
    }
    i += k;
  }	/* for i */
  (void) fgets(S, sizeof(S), F);
  for (t = S; *t == ' ' || *t == '\t'; t++);
  if (*t != '\n' && *t != '\0') {
    (void) printf("No blank line following configuration %s\n", name);
    exit(18);
  }
  /* verifying condition (1) */
  if (r < 2 || n <= r)
    ReadErr(1, name);
  /* condition (2) */
  for (i = 1; i <= r; i++)
    if (A[i][0] < 3 || A[i][0] >= n)
      ReadErr(2, name);
  for (i = r + 1; i <= n; i++)
    if (A[i][0] < 5 || A[i][0] >= n)
      ReadErr(2, name);
  /* condition (3) */
  for (i = 1; i <= n; i++)
    for (j = 1; j <= A[i][0]; j++)
      if (A[i][j] < 1 || A[i][j] > n)
        ReadErr(3, name);
  /* condition (4) */
  for (i = 1; i <= r; i++) {
    if (A[i][1] != (i == r ? 1 : i + 1))
      ReadErr(4, name);
    if (A[i][A[i][0]] != (i == 1 ? r : i - 1))
      ReadErr(4, name);
    for (j = 2; j < A[i][0]; j++)
      if (A[i][j] <= r || A[i][j] > n)
        ReadErr(4, name);
  }
  /* condition (5) */
  for (i = 1, k = 0; i <= n; i++)
    k += A[i][0];
  if (k != 6 * (n - 1) - 2 * r)
    ReadErr(5, name);
  /* condition (6) */
  for (i = r + 1; i <= n; i++) {
    k = 0;
    d = A[i][0];
    for (j = 1; j <= d; j++)
      if (A[i][j] > r && A[i][j < d ? j + 1 : 1] <= r) {
        k++;
        if (A[i][j < d - 1 ? j + 2 : j + 2 - d] <= r)
          k++;
      }
    if (k > 2)
      ReadErr(6, name);
  }
  /* condition (7) */
  for (i = 1; i <= n; i++)
    for (j = 1; j <= A[i][0]; j++) {
      if (j == A[i][0]) {
        if (i <= r)
          continue;
        a = A[i][1];
      } else
        a = A[i][j + 1];
      k = A[i][j];
      for (p = 1; p < A[k][0]; p++)
        if (a == A[k][p] && i == A[k][p + 1])
          break;
      if (p == A[k][0] && (a != A[k][p] || i != A[k][1]))
        ReadErr(7, name);
    }
  return false;
}/* ReadConf */

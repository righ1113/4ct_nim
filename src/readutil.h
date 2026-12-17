#ifndef READUTIL_H
#define READUTIL_H

#include <stdio.h>

#define MAXVAL     12
#define CARTVERT   (5 * MAXVAL + 2)	/* domain of l_A, u_A, where A is an axle */
#define INFTY      12               /* the "12" in the definition of limited part  */
typedef int tp_vertices[CARTVERT];
typedef int tp_adjmat[CARTVERT][CARTVERT];
typedef struct {
  tp_vertices low;
  tp_vertices upp;
} tp_axle;

/* macros */
#define MEQUAL3(a,b,c,d,e,f)     ((a)=(b));((c)=(d));((e)=(f));
#define MEQUAL4(a,b,c,d,e,f,g,h) ((a)=(b));((c)=(d));((e)=(f));((g)=(h));
#define ALLOC(result, count, type) {                                 \
  if (!(result = (type *) malloc ((count) * sizeof (type)))) {       \
        (void) fprintf (stderr, "Out of memory\n");                  \
        exit (1);                                                    \
  }                                                                  \
}
#define INDUCHECK(aa, bb, cc) if(aa && bb && cc!=1)                  \
  error("Isomorphism not induced",lineno);

void getAdjmat(tp_axle *, tp_adjmat);
void doFan(int, int, int, tp_adjmat);
void copyAxle(tp_axle *, tp_axle *);
void printAxle(tp_axle *);
void error(const char*, int);

#endif

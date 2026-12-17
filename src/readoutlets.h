#ifndef READOUTLETS_H
#define READOUTLETS_H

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
int  ReadOutlets(tp_axle *, tp_outlet[]);
// bool DoOutlet(tp_axle *, int, int[], int[], int[], int[], tp_outlet*, int);

#endif

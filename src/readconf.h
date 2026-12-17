#ifndef READCONF_H
#define READCONF_H

#include <stdio.h>
#include <stdbool.h>
#define VERTS      27	/* max number of vertices in a free completion + 1 */
#define DEG        13	/* max degree of a vertex in a free completion + 1, must be at least 13 because of row 0 */
typedef long tp_confmat[VERTS][DEG];	/* must be long */
bool ReadConf(tp_confmat, FILE *, long *);

#endif

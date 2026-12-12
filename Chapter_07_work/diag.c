#include "diag.h"
/* Synthetic threshold, not an OEM diagnostic definition. */
static const unsigned int threshold = 3U;
int diag_classify(unsigned int count)
{
    return count >= threshold ? 1 : 0;
}

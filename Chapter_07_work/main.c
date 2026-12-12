#include <stdio.h>
#include <stdlib.h>
#include "diag.h"
int main(void)
{
    if (diag_classify(2U) != 0 || diag_classify(3U) != 1) {
        return EXIT_FAILURE;
    }
    if (puts("diagnostic threshold: PASS") == EOF) {
        return EXIT_FAILURE;
    }
    return EXIT_SUCCESS;
}

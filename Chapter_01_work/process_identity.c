#define _POSIX_C_SOURCE 200809L
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

int main(void)
{
    const pid_t pid = getpid();
    const pid_t parent = getppid();
    int local_value = 42;

    if (printf("PID=%jd PPID=%jd local=%p value=%d\n",
               (intmax_t)pid, (intmax_t)parent,
               (void *)&local_value, local_value) < 0) {
        return EXIT_FAILURE;
    }
    if (fflush(stdout) == EOF) {
        return EXIT_FAILURE;
    }
    return EXIT_SUCCESS;
}

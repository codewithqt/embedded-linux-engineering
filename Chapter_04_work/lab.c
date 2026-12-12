#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/wait.h>
#include <unistd.h>
#include <string.h>
#include <sys/resource.h>
static void fail(const char *s) { perror(s); exit(EXIT_FAILURE); }
static void require(int ok, const char *s) { if (!ok) { fprintf(stderr,"FAIL: %s\n",s); exit(EXIT_FAILURE); } }
static int reap(pid_t p, int options) { int st; pid_t r; do { r=waitpid(p,&st,options); } while(r<0 && errno==EINTR); if(r<0) fail("waitpid"); return st; }
int main(void) {
    sigset_t set, old; int sig, st; siginfo_t info; struct rlimit lim;
    if (sigemptyset(&set) || sigaddset(&set,SIGTERM) || sigprocmask(SIG_BLOCK,&set,&old)) fail("mask");
    pid_t p=fork(); if(p<0) fail("fork");
    if(p==0) { if(sigwait(&set,&sig)!=0 || sig!=SIGTERM) _exit(2); _exit(0); }
    if(kill(p,SIGSTOP)<0) fail("stop");
    st=reap(p,WUNTRACED); require(WIFSTOPPED(st),"stopped"); puts("PASS: child stopped");
    if(kill(p,SIGCONT)<0 || kill(p,SIGTERM)<0) fail("continue/terminate");
    st=reap(p,0); require(WIFEXITED(st)&&WEXITSTATUS(st)==0,"graceful termination"); puts("PASS: graceful termination and reap");
    if(sigprocmask(SIG_SETMASK,&old,NULL)) fail("restore mask");
    p=fork(); if(p<0) fail("fork"); if(p==0) _exit(42);
    int r; do { r=waitid(P_PID,(id_t)p,&info,WEXITED|WNOWAIT); } while(r<0 && errno==EINTR); if(r<0) fail("waitid");
    /* WNOWAIT retains the exited child until waitpid below. */
    char path[128], line[256]; snprintf(path,sizeof path,"/proc/%ld/status",(long)p);
    FILE *f=fopen(path,"r"); int zombie=0; if(f) { while(fgets(line,sizeof line,f)) { if(strncmp(line,"State:",6)==0 && strchr(line,'Z')) zombie=1; } fclose(f); }
    st=reap(p,0); require(zombie && info.si_code==CLD_EXITED && WIFEXITED(st)&&WEXITSTATUS(st)==42,"zombie and exit code"); puts("PASS: observed zombie, then reaped exit 42");
    if(getrlimit(RLIMIT_NOFILE,&lim)<0) fail("getrlimit");
    printf("RLIMIT_NOFILE soft=%llu hard=%llu\n",(unsigned long long)lim.rlim_cur,(unsigned long long)lim.rlim_max);
    puts("PASS: Chapter 04 laboratory"); return 0;
}

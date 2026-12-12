# Chapter 01 — Supplementary validation

Native rerun of the original chapter's process_identity example, also included in the new guided tutorial.

Environment: Debian 13, x86_64, Linux 6.18.64, GCC 14.2.0.

Command: gcc -std=c11 -Wall -Wextra -Wpedantic -Werror -O2 process_identity.c -o process_identity

Compilation succeeded. Two successful executions:
```text
PID=8718 PPID=8703 local=0x7ffeddd2188c value=42
PID=8719 PPID=8703 local=0x7ffdcbc342dc value=42
```
The read-only system observation commands were also executed. uname reported Linux 6.18.64 x86_64; /etc/os-release reported Debian 13; PID 1 was supervisord, not systemd. In the noninteractive shell, the final head command executed in place of the shell (shell tail-exec optimization); its maps therefore described head. Use an interactive shell or add a subsequent command to prevent this observation artifact. No ARM64/QEMU or Ubuntu 24.04 validation was performed. This is not proof of memory isolation or automotive functional safety. Mermaid rendering and independent learner testing are pending. The visual-edition SVG conversions are not yet fully published to this branch.

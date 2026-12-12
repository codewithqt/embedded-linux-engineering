# Chapter 03 — Users, Permissions, Storage and Linux Administration

**Professional Embedded Linux Engineering | Part 01 — Linux Fundamentals and Development Environment**  
**Curriculum:** V2.0 | **Estimated learning time:** 5 hours (5 non-project + 0 project)  
**Prerequisite:** Chapter 02 | **Project mapping:** P01 — Linux Diagnostic Collection and Automation Toolkit  
**Status:** Ready for review; not yet approved.

## 1. Chapter introduction

An automotive gateway boots successfully, but its diagnostic service cannot write fault records. Running the same executable as root appears to solve the problem. This is not a satisfactory production fix: it changes the security boundary and can conceal the actual failure. The service might lack directory traversal permission, encounter a read-only mount, exceed a storage quota, or be restricted by a mandatory access-control policy. Each requires a different remedy.

Unlike a typical microcontroller application with a single firmware image and a globally accessible address space, Linux must arbitrate access among many independent processes. Administration is therefore part of system design, not merely a collection of maintenance commands. This chapter teaches how to investigate identity, access control, storage and service state using evidence before changing configuration.

## 2. Learning objectives

The exact curriculum objective is **Diagnose access and storage issues without excessive privileges.** You should be able to explain UID/GID, predict file and directory access, apply umask and understand ACLs, distinguish sudo from capabilities, interpret mounts and disk usage, understand repositories and packages, and inspect services and logs. The required practical evidence is to create a restricted lab directory, diagnose permission failures and inspect mounts without changing host partitions.

Suggested allocation: identity and permissions 70 min; ACLs and privilege 45 min; storage 65 min; packages 30 min; services and logs 35 min; labs and assessment 55 min. Total 300 minutes.

## 3. Prerequisites and conceptual foundation

Chapter 02 introduced path resolution, inodes, file descriptors and pseudo-filesystems. Reuse that model: a pathname is a route to an object, not a permission token. A process has credentials, a filesystem has object metadata, and the kernel evaluates the operation using both. An open descriptor can remain usable even if a pathname is renamed or its mode changes; permissions are not universally rechecked on every read or write.

Baseline: Ubuntu 24.04 LTS host, Linux 6.12 LTS reference kernel, ARM64/AArch64 target, QEMU, Buildroot, U-Boot and GCC; C11 where programming is relevant. Commands use Bash and GNU utilities unless noted. A Buildroot target may instead use BusyBox, a read-only root filesystem and a different init system. The main laboratory requires no privilege or host configuration changes.

## 4. Engineering motivation and problem statement

Consider three services: a CAN receive daemon, a diagnostic uploader and an update agent. The receive daemon needs access to its communication interface, the uploader needs read access to diagnostic records and a network connection, and the updater needs narrowly controlled access to its update mechanism. Giving all three unrestricted privileges increases the effect of a memory bug or compromised network input. Conversely, overly restrictive policies can silently prevent useful diagnostics. Correct design starts with a resource inventory and an operation matrix.

| Resource | Receiver | Uploader | Updater |
|---|---|---|---|
| Diagnostic spool | Create/write | Read | None |
| Update staging | None | None | Write |
| System configuration | Read selected files | Read selected files | Controlled update only |
| Raw block devices | None | None | Only if architecture requires it |

This is a conceptual policy, not a deployable OEM specification. Requirements for CAN interfaces depend on socket type, kernel configuration and policy; do not assume that every CAN operation requires root.

## 5. Theoretical fundamentals

### 5.1 Users, groups and process credentials

UID and GID are numeric identifiers. Names such as `root` and `diag` are user-space mappings, commonly supplied through the Name Service Switch (NSS). `/etc/passwd` provides local account metadata, `/etc/group` local group metadata, and `/etc/shadow` normally contains restricted password-related information. Do not collect shadow contents in diagnostic archives. `getent` queries configured NSS sources rather than assuming every account resides in a local file.

A process has real, effective and saved IDs, filesystem IDs on Linux, supplementary groups, and capability sets. Real IDs generally identify the originating account; effective IDs normally determine privileges, with filesystem IDs specifically involved in file permission checks. Saved IDs support controlled identity transitions. Supplementary groups allow access to shared resources. A service started by a manager can have different credentials from the interactive developer even when both run the same executable.

```bash
id
id -u
id -G
getent passwd "$(id -u)"
grep -E '^(Uid|Gid|Groups|CapEff):' /proc/self/status
```

`id` reports identity and group membership; `getent` prints the account record; the last command reports credentials of the process opening `/proc/self/status` (here grep). The four UID/GID columns are real, effective, saved and filesystem IDs. `CapEff` is a hexadecimal bitmask, not a list of account groups. All commands are observational. When investigating another process, use `/proc/PID/status` with the actual PID and appropriate access. Group membership changes generally require new credentials (e.g. a new login or service restart); editing a group database does not retroactively change all running processes.

UID 0 is conventionally root; namespaces, capability sets, mount policy and mandatory security policy can still constrain it. Numeric ownership persists on storage, so host and target account names may resolve differently. Build image ownership using a documented target UID/GID allocation rather than the build engineer's personal account.

### 5.2 Discretionary access control (DAC)

The ordinary mode bits represent owner, group and other permissions. For a regular file, `r` permits reading contents, `w` modifying contents, and `x` executing it subject to format, interpreter and mount/security checks. For a directory, the meanings change:

| Bit | Regular file | Directory |
|---|---|---|
| r (4) | Read contents | List entry names |
| w (2) | Modify contents | Change entries, normally also needs x |
| x (1) | Execute | Search/traverse and resolve known names |

A directory with read but no execute may allow listing names without opening those entries. A directory with execute but no read can permit access to a known filename without allowing a directory listing. To open `/var/lib/diag/report`, the caller needs search permission on every traversed directory and appropriate access to the final object. Deleting a file generally requires write and search permission on its parent directory, not write permission on the file itself; sticky bits and other protections may add restrictions.

`-rw-r-----` is mode 0640: owner read/write, group read, others no access. `drwxr-x---` is mode 0750: owner full access, group list/search, others none. Each class is a separate three-bit field. Ordinary mode evaluation selects owner if the caller matches, otherwise matching group if applicable, otherwise other; it does not fall through to a more permissive class just because the selected class denies access. ACLs extend this algorithm.

```bash
stat -c '%A %a %u:%g %n' /etc/passwd
namei -l /etc/passwd
```

GNU stat shows symbolic and numeric modes and IDs. `namei -l` shows each component and is especially useful for finding an inaccessible ancestor; the command itself may be unable to inspect components beyond a denied directory.

Symbolic changes such as `chmod u+rw,g-rwx,o-rwx file` preserve unrelated bits better than blindly assigning broad modes. `chmod 640 file` explicitly sets ordinary permissions. `chown` changes ownership, while `chgrp` changes group; ordinary users cannot arbitrarily assign files to other owners. Use these only on lab objects or authorized deployment paths. Avoid recursive changes across an unfamiliar tree: files and directories have different execute requirements, and symlinks and mount boundaries complicate scope.

### 5.3 Special mode bits

| Bit | Typical meaning | Example |
|---|---|---|
| setuid (4000) | Executable may gain file owner's effective UID | Privileged helper, subject to kernel restrictions |
| setgid (2000) | Executable may gain file group; directory causes group inheritance | Shared build directory 2770 |
| sticky (1000) | Restricts deletion/rename in writable directory | Shared temporary directory 1777 |

Setuid executables deserve security review; Linux does not honor setuid on interpreted scripts. `nosuid` and `no_new_privs` may prevent privilege gains. A setgid directory helps keep shared files in the team's group but does not automatically grant group write permission. Sticky directories restrict entry removal to appropriate owners or privileged callers; sticky is not a substitute for private file modes.

### 5.4 umask: creation policy, not a permission grant

A process inherits a file creation mask. Without a default ACL, the kernel computes ordinary creation bits as requested mode AND NOT umask. A common regular-file creation request is 0666; a common directory creation request is 0777. The mask cannot add execute permission to a regular file if the application did not request it.

| umask | File request 0666 | Directory request 0777 |
|---|---|---|
| 0022 | 0644 | 0755 |
| 0027 | 0640 | 0750 |
| 0077 | 0600 | 0700 |

`umask 077` affects future creation in the current shell and descendants, not existing files. With a parent default ACL, Linux derives access ACLs from it and limits permissions to the requested mode rather than applying the ordinary umask formula. Applications can additionally change modes after creation. Set an explicit service creation policy and test actual resulting modes.

### 5.5 Access control lists (ACLs)

POSIX-style filesystem ACLs permit named users/groups and a mask beyond the three basic classes. The mask limits effective permissions of named users, the owning group and named groups, but not the owner or other entries. A named user matching the caller is evaluated before group entries; group entries that match are considered together subject to the mask. Default ACLs apply to directories and can be inherited by new children.

Example (optional, only inside a private lab directory with ACL tools and filesystem support):

```bash
# Run as an ordinary user in a Bash subshell.
(
  set -e
  d=$(mktemp -d)
  trap 'rm -rf -- "$d"' EXIT
  touch "$d/report"
  chmod 600 "$d/report"
  # Use the account nobody only if it exists on the system.
  getent passwd nobody >/dev/null
  setfacl -m u:nobody:r-- "$d/report"
  getfacl "$d/report"
  setfacl -m m::--- "$d/report"
  getfacl "$d/report"
)
```

The first ACL grants a named entry and ordinarily recalculates the mask. The second explicitly suppresses its effective access. The private parent directory intentionally prevents nobody from traversing to the file even before the mask change; this exercise demonstrates ACL metadata, not an end-to-end cross-user read. A separate controlled shared directory is necessary to demonstrate that. `chmod` can change the ACL mask and thus alter effective named-user permissions. `getfacl` is the authoritative local inspection tool for this example; an `ls -l` plus sign often signals extended ACL information. ACL tools are optional and were unavailable in the validation environment.

### 5.6 sudo, capabilities and least privilege

`sudo` is a policy-controlled mechanism to run a command under another identity (often root). `sudo -l` lists the caller's permitted commands under local policy; it may prompt for authentication or generate an audit event. It does not automatically elevate shell redirections: `sudo echo x > file` opens the output in the original shell. Do not experiment with privileged writes to system files. Administrative changes should have authorization, a bounded scope and a rollback plan.

Linux capabilities divide traditionally privileged operations into named powers. `CAP_NET_ADMIN` covers many network configuration operations; `CAP_DAC_OVERRIDE` can bypass many DAC checks; `CAP_SYS_ADMIN` is particularly broad and is not a good default solution. Capabilities have permitted, effective, inheritable, bounding and ambient sets. File capabilities can affect sets across exec, subject to security constraints. `getcap /path/to/program` inspects file capabilities when the tool is installed. Do not set capabilities on a general-purpose shell or interpreter to fix one daemon.

Mandatory access control, such as AppArmor or SELinux, is a separate policy layer. DAC success does not imply mandatory policy success. Ubuntu 24.04 commonly uses AppArmor; the actual target may differ. A `Permission denied` result alone does not identify which layer rejected access.

## 6. Internal working

In Linux 6.12 the relevant conceptual path begins with a system call such as `openat()`. The kernel obtains caller credentials and resolves the path using the VFS. Dentries associate names with filesystem objects; inodes represent metadata; mounts connect filesystem trees. Search checks happen while walking directory components. The final requested access is evaluated with inode ownership, modes, applicable ACLs, capabilities, mount state and security hooks. Filesystem-specific checks may apply. If successful, an open file description is associated with a descriptor in the calling process. This is not a promise that every check occurs in one fixed order for every operation.

Source-reading guide for Linux v6.12: `fs/namei.c` (path walking and permission checks, including `inode_permission()`), `fs/open.c` (open interfaces), `include/linux/cred.h` (credentials), `fs/posix_acl.c` (ACL support), and `security/security.c` (security hooks). Start with the VFS reference in the references section rather than attempting to memorize call stacks. Filesystem-specific permissions, caching and RCU path-walk details are beyond this chapter.

When access fails, a system call returns a negative kernel error internally; libc commonly translates it to `-1` and sets `errno`. EACCES suggests denied access, EPERM an operation not permitted, EROFS a read-only filesystem, ENOSPC unavailable allocation space, EDQUOT quota limits. Exact errno depends on the operation and filesystem. A successful `open()` does not ensure a later write or sync will succeed; delayed allocation and I/O failures matter.

## 7. Architecture and execution flow

![Conceptual credential, VFS and storage checks](../Images/Part_01/ch03_access.svg)

*Figure 3.1 — Conceptual access investigation, not an exact kernel call graph.* The caller's credentials and path metadata are separate inputs. Mount policy and mandatory checks can independently prevent an operation. A permitted operation may still fail later due to storage errors.

```mermaid
flowchart TD
    A[Service attempts to open diagnostic file] --> B[Resolve path in mount namespace]
    B --> C{Directory search allowed}
    C -->|No| F[Return access error]
    C -->|Yes| D[Evaluate requested access and policy]
    D --> E{Operation permitted}
    E -->|No| F
    E -->|Yes| G[Open file descriptor]
    G --> H[Write and check result]
    H --> I[Check persistence and storage errors]
```

### 7.1 Storage layers and mount namespaces

A storage device (eMMC, UFS, SSD, SD or virtual disk) may contain partitions. A block filesystem manages allocation, metadata and names on a block device. Mounting attaches a filesystem tree to a location in a process's mount namespace. The path `/data` does not necessarily identify a physical partition, and a mount may hide existing entries underneath it. Bind mounts expose an existing tree at another path; overlayfs combines lower and upper trees. Mount namespaces can give a service a different view from the host. Inspect the actual process context when debugging.

| Filesystem | Typical use and trade-off |
|---|---|
| ext4 | General persistent block storage; journaling does not guarantee application-level durability |
| XFS | Large block storage and parallel workloads; evaluate target constraints |
| F2FS | Flash-oriented block filesystem; benchmark on actual media |
| SquashFS | Compressed read-only image, useful for immutable rootfs |
| tmpfs | Memory-backed storage, may use swap; volatile |
| UBIFS | Raw flash via UBI; not a general replacement for eMMC block filesystems |
| FAT | Interoperable boot or exchange partition; Unix modes often synthesized from mount options |
| overlayfs | Writable upper layer over lower layer; upper capacity and copy-up costs matter |

Mount options such as `ro`, `rw`, `nodev`, `nosuid` and `noexec` express different controls. `noexec` is not a complete sandbox and does not prevent an interpreter from reading a script as data. `/etc/fstab` is a conventional persistent mount configuration file, not the definitive record of current mounts. Avoid changing it in this chapter.

### 7.2 Block and inode accounting

```bash
lsblk -o NAME,TYPE,SIZE,FSTYPE,MOUNTPOINTS
findmnt -T "$HOME" -o TARGET,SOURCE,FSTYPE,OPTIONS
df -h "$HOME"
df -i "$HOME"
du -sh "$HOME"    # potentially expensive; prefer a bounded lab directory
```

`lsblk` enumerates visible block devices; containers may expose incomplete views. `findmnt -T` identifies the mount containing a path. `df` queries filesystem capacity and `df -i` inode accounting where supported. `du` walks visible entries and reports allocated space by default on GNU systems; it can be slow and encounter denied paths. `du -x` stays on one filesystem, which can help bound an investigation, but bind mounts and filesystem-specific accounting complicate interpretation.

If 10 GiB of logs are deleted while a daemon still has them open, `du` can drop while `df` remains high because storage is retained until references are released. `lsof +L1` (if installed and permitted) helps identify unlinked open files. Other differences include reserved blocks, metadata, snapshots, sparse files, overlay layers and inaccessible directories. A filesystem may have free bytes but no free inodes. Some filesystems allocate inodes dynamically; do not assume a fixed inode table everywhere.

For example, 100,000 diagnostic files of 100 bytes each contain about 10 MB of payload, but if each consumes a separate 4 KiB block the data allocation alone could approach 410 MB before metadata. Actual allocation varies by filesystem, inline data, compression and block size. Batching records can reduce inode and allocation overhead but increases the amount of data exposed to a failed batch unless durability is designed carefully.

## 8. Practical embedded Linux use cases

**Gateway fault spool:** provision a dedicated service user and group with a writable data directory, a separate read-only configuration directory and a bounded persistent storage budget. The uploader should not need write permission to the receiver's records unless acknowledgement or lifecycle design requires it. Design rotation, upload acknowledgement and restart recovery together.

**Infotainment root filesystem:** an immutable root image may be read-only intentionally. Persist user settings in a separately mounted writable data partition. If an application writes to the root image during startup, correct its data path rather than remounting the entire root read/write. A mount failure should not silently redirect writes onto an underlying root directory.

**Build host:** a previous privileged build creates root-owned artifacts in a developer workspace. Confirm ownership with `stat` and inspect the build invocation. Recreate affected artifacts under the correct identity or perform a narrowly authorized ownership repair. Do not recursively grant world write access to the whole repository.

**Package management:** Ubuntu development hosts use APT for dependency resolution and repository metadata and dpkg for local Debian package operations. Buildroot normally assembles a complete image at build time; it is not equivalent to an Ubuntu target with APT. Runtime updates in a production ECU must follow its approved update architecture, not arbitrary interactive package installation.

## 9. Complete command examples

### 9.1 Read-only administrative inventory

```bash
cat /etc/os-release
uname -r
id
findmnt -T / -o TARGET,SOURCE,FSTYPE,OPTIONS
df -h /
df -i /
```

These commands identify the distribution, running kernel, identity and root storage context. They require no root for typical installations. A container may report a different user-space distribution from the host kernel; that is normal. Results are machine-dependent.

### 9.2 Ubuntu package and repository workflow

```bash
apt-cache policy acl
apt-cache show acl
dpkg-query -W -f='${Package} ${Version}\n' bash
apt-get -s install acl
```

`apt-cache policy` shows available versions and repository priorities; `show` prints metadata; `dpkg-query` checks installed package metadata; `apt-get -s` simulates installation without changing packages. Local indexes may be stale. Ubuntu 24.04 commonly stores repository definitions in deb822 `.sources` files under `/etc/apt/sources.list.d/`, although other layouts are possible. APT verifies signed repository metadata and package hashes; trust still depends on repository configuration and signing keys. Never disable signature verification to work around a repository error.

On an authorized disposable Ubuntu VM only, `sudo apt update` refreshes metadata and `sudo apt install acl` installs packages and dependencies. These are state-changing commands that may access the network, execute maintainer scripts and consume storage; review the proposed transaction first. Neither is required for the main lab. For reproducible products, record package sources, versions and build provenance. Avoid installing Ubuntu packages on a Buildroot target simply because both systems run Linux.

### 9.3 Service and log observation

```bash
ps -p 1 -o comm=
# Only on a system with systemd running as its service manager:
systemctl list-units --type=service --state=failed
systemctl status systemd-journald --no-pager
systemctl show systemd-journald -p User -p Group -p MainPID -p Result
journalctl -u systemd-journald -b -n 30 --no-pager
journalctl --disk-usage
```

PID 1 identifies the init process in the current PID namespace; the command name is a clue, not proof that a systemd manager is reachable. `systemctl status` reports service state and recent messages, `show` exposes machine-readable properties, and `journalctl` filters logs for the current boot and unit. An empty User property can indicate default identity, not necessarily an unknown error; inspect actual process credentials. Logs can be restricted by group or policy. `systemctl start` changes runtime state, `enable` configures startup links, and `restart` interrupts the running service; none should be used merely to collect evidence. Buildroot with BusyBox init may instead use init scripts and syslog facilities. Inspect the actual image.

A future diagnostic service could use a systemd unit with `User=diag`, `Group=diag`, `UMask=0077`, `NoNewPrivileges=yes`, `ProtectSystem=strict` and `StateDirectory=diag`. This is illustrative configuration, not a complete installed unit. The account must exist and writable paths and device/network requirements must be designed. StateDirectory gives systemd-managed persistent storage under its standard location; sandbox controls must be tested with the actual service. Do not apply directives blindly to a safety-relevant production process.

### 9.4 Integrated laboratory: restricted diagnostic directory

Save the following as `lab.sh` (also supplied in the package). Run as a normal user on a development machine. It creates only temporary files, never modifies host accounts, packages, services, mounts or partitions, and removes its own workspace on exit. GNU coreutils, grep, findmnt and Bash are required.


```bash
#!/usr/bin/env bash
# Run as an ordinary user; root may bypass discretionary permissions.
set -euo pipefail
export LC_ALL=C
if (( EUID == 0 )); then printf 'Run as an unprivileged user\n' >&2; exit 2; fi
umask 077
work=$(mktemp -d)
cleanup() { chmod u+rwx -- "$work/restricted" 2>/dev/null || :; rm -rf -- "$work"; }
trap cleanup EXIT
mkdir "$work/restricted"
printf 'synthetic ECU diagnostic\n' > "$work/restricted/report"
[[ $(stat -c %a "$work/restricted") == 700 ]]
[[ $(stat -c %a "$work/restricted/report") == 600 ]]
printf 'PASS: umask and initial modes\n'
chmod 600 "$work/restricted"
if cat "$work/restricted/report" > /dev/null 2> "$work/error"; then
    printf 'FAIL: traversal unexpectedly allowed\n' >&2; exit 1
fi
grep -q 'Permission denied' "$work/error"
printf 'PASS: missing directory search permission detected\n'
chmod 700 "$work/restricted"
grep -qx 'synthetic ECU diagnostic' "$work/restricted/report"
chmod 400 "$work/restricted/report"
if (printf 'unexpected\n' >> "$work/restricted/report") 2> "$work/error"; then
    printf 'FAIL: write unexpectedly allowed\n' >&2; exit 1
fi
grep -q 'Permission denied' "$work/error"
chmod 600 "$work/restricted/report"
printf 'PASS: file write denied and permissions restored\n'
mkdir "$work/group-inherit"
chmod 2700 "$work/group-inherit"
touch "$work/group-inherit/item"
[[ $(stat -c %g "$work/group-inherit/item") == $(stat -c %g "$work/group-inherit") ]]
[[ $(stat -c %a "$work/group-inherit") == 2700 ]]
printf 'PASS: setgid directory group inheritance\n'
findmnt -T "$work" -o TARGET,SOURCE,FSTYPE,OPTIONS -n > "$work/mount"
df -Pk "$work" > "$work/blocks"
df -Pi "$work" > "$work/inodes"
du -sk "$work" > "$work/usage"
for f in mount blocks inodes usage; do [[ -s "$work/$f" ]]; done
printf 'PASS: mount, block, inode and directory usage inspection\n'
# A sparse file is safe: logical size is not allocated capacity.
truncate -s 1048576 "$work/sparse"
[[ $(stat -c %s "$work/sparse") == 1048576 ]]
printf 'Sparse file: logical bytes=%s allocated 512-byte blocks=%s\n' "$(stat -c %s "$work/sparse")" "$(stat -c %b "$work/sparse")"
printf 'PASS: chapter 03 laboratory\n'
```

Run `bash -n lab.sh` to check syntax, then `bash lab.sh` to execute. Exit status 0 means the assertions passed; 2 means the script refused root execution; other nonzero status indicates a failed command or assertion. Expected PASS lines are documented in section 16. The sparse allocation count is filesystem-dependent and is not asserted to be zero.

## 10. Logical code explanation

`set -euo pipefail` makes many unhandled command failures fatal, rejects unset variables and propagates pipeline failures. It is not a substitute for deliberate error handling: conditions in `if` are intentionally tested without automatic exit. The EUID check prevents misleading permission demonstrations under root. `LC_ALL=C` stabilizes diagnostic strings for the specific grep checks. `umask 077` and `mktemp -d` establish a private workspace; the trap restores directory access before removing only that workspace. Paths are quoted to prevent word splitting and glob expansion.

The mode checks confirm 0700 and 0600 before introducing faults. Removing directory search permission while retaining read/write demonstrates that access to the final file depends on ancestor traversal. The conditional read must fail; the script checks the error message and restores the directory. Removing file write permission tests a different denial at the final object. The subshell around redirection captures Bash's own error output and prevents unexpected failure from terminating the outer shell before the assertion.

The setgid directory check verifies group inheritance metadata without creating accounts or requiring a second group. Because the inherited group may equal the caller's primary group, it does not demonstrate differing group IDs; a controlled multi-user lab would be needed for that. Storage commands write reports into temporary files and verify they are nonempty; no storage quantities are hardcoded. `truncate` creates a logical one-MiB file, which on a sparse-supporting filesystem may allocate no data blocks until written. GNU stat reports logical bytes (`%s`) and allocated 512-byte blocks (`%b`).

## 11. Technical diagrams and illustrations

Figure 3.1 and the Mermaid decision flow in section 7 illustrate the distinction between path traversal, access checks and storage allocation. The following diagram shows the administrative storage model. A mount can be backed by a block filesystem, memory or another filesystem; the arrows are conceptual.

```mermaid
flowchart LR
    A[Application pathname] --> B[VFS mount tree]
    B --> C[Persistent filesystem]
    B --> D[tmpfs or virtual filesystem]
    C --> E[Block device or partition]
    E --> F[Storage controller and media]
```

`df` observes filesystem-wide allocation; `du` observes reachable objects through paths. Neither is a direct measurement of flash wear. This distinction is central to gateway storage investigations.

## 12. Debugging and failure analysis

### Case A: diagnostic service cannot open its spool

Capture the original error, timestamp, path and service identity. Compare service credentials with the expected UID/GID and supplementary groups. Inspect every ancestor with `namei -l`, final metadata with `stat`, ACLs with `getfacl` if available, and current mount options with `findmnt -T`. Inspect the service's security policy and namespace if host observations do not explain the denial. `strace -e trace=openat,write,fsync -o trace.log command` can reveal the failing syscall in an authorized lab; it executes the specified program and may expose sensitive paths or data. Do not run a production service a second time just to trace it. Repair the narrow resource permission or service configuration, then reproduce using the actual service identity and test that an unrelated account remains denied.

### Case B: free space appears available but file creation fails

Check `df -h` and `df -i` against the precise failing path. Check quotas where enabled and mount state. If `df` and `du` disagree, inspect open deleted files, hidden mount content, snapshots and filesystem metadata. If the kernel reports I/O errors or remounts a filesystem read-only, preserve logs and follow the platform recovery procedure; forcing read/write can worsen corruption. Never run filesystem repair on a mounted production filesystem without a supported recovery procedure.

### Case C: installed tool not found

Check `command -v tool`, `PATH`, `dpkg-query` and package metadata. Confirm the actual execution environment: a cross-built target may lack a package installed on the host. Check ELF architecture and interpreter in later chapters. Distinguish missing package, missing executable, missing interpreter and denied execute permission. Do not install arbitrary packages before identifying the environment.

| Symptom | Candidate cause | Evidence | Narrow correction |
|---|---|---|---|
| EACCES | Missing ancestor x | namei, service UID | Restore required search access |
| EPERM | Privileged operation/policy | syscall, capability and policy state | Redesign or delegate narrowly |
| EROFS | Read-only mount | findmnt, kernel log | Use intended writable path or recovery procedure |
| ENOSPC | Blocks or inodes exhausted | df -h, df -i | Bounded cleanup/rotation, capacity planning |
| EDQUOT | Quota limit | quota reports | Adjust approved budget or usage |
| Service restart loop | Startup failure | unit result, boot logs | Fix root cause before restart |

## 13. Performance and resource analysis

Path traversal can involve multiple metadata lookups; dentry and inode caches reduce repeated work. Cold-cache access, filesystem implementation and remote storage change latency. Repeatedly opening and closing a log file per record can cost more than maintaining a bounded descriptor and batching writes; batching trades throughput against loss window and complexity. Successful `write` can mean acceptance into cache rather than persistent media. `fsync` can introduce substantial latency and may fail; the storage device, filesystem, driver and power-loss behavior determine actual persistence. Atomic rename is useful for replacement but does not by itself establish crash durability; robust persistent updates are treated later.

For a synthetic spool producing 100 records/s of 256 bytes, payload rate is 25,600 bytes/s and daily payload is approximately 2.21 GB (decimal). At a 512 MB budget, raw payload fills it in about 5.6 hours, before metadata and rotation overhead. A production budget needs burst rate, offline upload time, retention and reserved emergency space. Measure storage latency under realistic write patterns, not only sequential bandwidth. No performance benchmark or flash endurance claim is made here.

## 14. Security, reliability and production considerations

Use separate identities for unrelated trust boundaries; grant access to specific files, groups and interfaces. Set creation masks and ownership at deployment. Avoid broad sudo rules and capabilities. Prevent untrusted paths from steering privileged file operations through symlinks; secure directory ownership and use appropriate descriptor-relative APIs in later chapters. A permission check followed by a separate open can race with pathname changes; do not use pre-checks as an authorization guarantee.

Design immutable rootfs and persistent partitions explicitly. Bound logs and temporary storage; monitor both free blocks and inode usage. Protect diagnostic data from unauthorized readers and avoid collecting secrets. Package provenance, signed updates and rollback belong to the platform lifecycle; package signing alone does not establish functional safety. Service sandboxing should be accompanied by negative tests and restart/recovery testing. Never weaken safety or security policies merely to make a lab work.

## 15. Common mistakes and engineering best practices

| Mistake | Consequence | Prevention |
|---|---|---|
| Run everything with sudo | Hides credential defects and expands impact | Reproduce with real service identity |
| chmod 777 recursively | Exposes data and makes files executable | Explicit owner/group/modes; scope changes |
| Inspect only final file mode | Misses ancestor search failure | Inspect full path |
| Ignore ACL mask | Named grant may be ineffective | Inspect effective ACL permissions |
| Treat umask as subtraction | Wrong results for arbitrary bit patterns | Use bitwise formula |
| Equate df and du | Misdiagnose deleted-open files | Inspect both and open references |
| Assume host and target package tools match | Non-reproducible target changes | Integrate through image build |
| Restart before collecting logs | Lose evidence and disrupt availability | Capture context first |

## 16. Hands-on exercises and labs

### Lab 1 — Predict access

Given owner alice, group diag, mode 0640, predict read/write for alice, a supplementary diag member and another user. Repeat when a parent directory is 0700 owned by alice. Acceptance: explain both final-file and ancestor checks; do not change system files.

### Lab 2 — Creation modes

Use a private temporary directory and a subshell with masks 022, 027 and 077. Create new regular files and directories for each mask, inspect with stat and compare against section 5.4. Acceptance: all results match on a directory without default ACLs, or deviations are explained by ACL inheritance. Hint: use new names for every mask; existing files are not changed by umask.

### Lab 3 — Integrated diagnostic laboratory

Run section 9.4 as a normal user. Acceptance: every PASS line appears, including traversal denial, write denial, restored permissions, setgid metadata and storage inspection; script exits 0. The actual recorded result is supplied in `Chapter_03_work/validation.log`. Repeat the lab and verify the same assertions. Do not modify the script to run as root.

### Lab 4 — Optional ACL investigation

Use section 5.5 on a supported filesystem. Inspect the named user entry and mask before and after mask restriction. Acceptance: effective permission is removed by the mask, and the private parent is identified as a separate traversal restriction. If ACL tools are missing, record the limitation rather than elevating privileges unnecessarily.

### Lab 5 — Storage and service inventory

Collect `findmnt`, `df`, `df -i`, and bounded `du` output for your development workspace. Identify filesystem type and explain the numbers. On a disposable systemd VM, inspect one existing service and its current-boot logs without starting or stopping it. Acceptance: distinguish mount identity, allocated capacity, reachable files and service credentials. If systemd is unavailable, report PID 1 and the alternative init/log mechanism instead.

### Lab 6 — Architecture challenge (P01 preparation)

Design a diagnostic collection utility that gathers identity, mount state, free space and relevant service logs while running as an ordinary user. Define output permissions, redaction rules, error reporting and maximum archive size. Acceptance: specify what is unavailable without privilege and how the tool reports it, rather than automatically escalating. P01 implementation is not started here.

## 17. Interview and design questions

### Q1. Why does a readable file return EACCES?
The final mode is not sufficient. Search permission on ancestors, ACLs, service credentials and security policy can deny access. Inspect the actual process's path and identity before changing anything.

### Q2. Why can a read-only file be deleted?
Unlink modifies its parent directory entries rather than the file contents. Parent write/search access is normally decisive, with sticky rules, filesystem state and security policy also relevant.

### Q3. What is the result of umask 027 with requests 0666 and 0777?
0640 and 0750 respectively, absent a default ACL. The mask clears bits and does not add permissions.

### Q4. Why does a named ACL user still lack write access?
The ACL mask may exclude write permission. Parent traversal or mandatory policy may independently deny the operation. Inspect effective ACL entries and full path.

### Q5. Why is a capability preferable to root in some designs?
It can grant a narrower kernel-recognized power. It is still privileged, may be broader than the application needs, and must be tested across exec and service sandbox policy.

### Q6. Why do df and du disagree after log deletion?
An unlinked file may remain referenced by an open descriptor, retaining allocation while disappearing from directory traversal. Other accounting differences exist; use evidence rather than assuming deletion failed.

### Q7. Can a full inode table cause ENOSPC with free blocks?
Yes, where the filesystem has exhausted allocatable inodes. File creation requires metadata as well as data capacity. Check inode accounting and file-count patterns.

### Q8. Why can the host write a path while a daemon receives EROFS?
The daemon may run in a distinct mount namespace with a read-only view or a service sandbox. Inspect the process's mount context, not only the host's mount table.

### Q9. Why avoid installing APT packages on a Buildroot ECU?
Buildroot typically constructs an integrated image with its own ABI, dependency and deployment model. Arbitrary runtime changes undermine reproducibility and may be incompatible. Integrate the package into the approved build/update process.

### Q10. How would you design diagnostic service permissions?
Start from required operations, use a dedicated identity and narrowly owned state directory, restrict configuration writes, limit capabilities, bound storage, collect logs, and test both intended access and denied unrelated access. Treat security and recovery as system requirements, not just chmod settings.

## 18. Chapter summary and knowledge assessment

Linux administration is evidence-driven resource management. Credentials identify the caller; mode bits and ACLs regulate objects; directory search controls path traversal; capabilities and mandatory policy add independent constraints. Storage paths are resolved through mounts and namespaces, and allocation accounting differs from visible file sizes. Host package and service tooling must not be confused with embedded image integration.

Before moving on, independently explain a permission denial, demonstrate the laboratory under ordinary credentials, identify the filesystem containing a path, distinguish block and inode exhaustion, and describe how to investigate a failed service without immediately escalating privileges or restarting it. These are the chapter completion criteria.

### References and validation record

- Linux 6.12 VFS documentation: https://docs.kernel.org/6.12/filesystems/vfs.html
- Linux 6.12 filesystem documentation: https://www.kernel.org/doc/html/v6.12/filesystems/index.html
- Linux man-pages path resolution: https://man7.org/linux/man-pages/man7/path_resolution.7.html
- Local manual references: `credentials(7)`, `capabilities(7)`, `acl(5)`, `umask(2)`, `chmod(2)`, `open(2)`, `mount_namespaces(7)`, `proc_pid_mountinfo(5)`, `statvfs(3)`, `sudo(8)`, `findmnt(8)`, `apt-get(8)`, `systemd.exec(5)`.
- Ubuntu 24.04 release notes: https://documentation.ubuntu.com/release-notes/24.04/
- Ubuntu service/logging overview: https://ubuntu.com/os/docs/latest/explanation/system-management/system-services/systemd-overview/ and https://ubuntu.com/os/docs/latest/how-to/system-management/system-services/system-logging/ (living documentation; check installed Ubuntu 24.04 man pages for exact version behavior).

**Verified:** integrated Bash laboratory syntax and execution under the existing `nobody` account in the available Debian 13 x86-64 Linux 6.18.64 environment, using Bash 5.2.37. Root was used only by the validation harness to select the existing unprivileged account, not by the laboratory itself. No users, groups, mounts or partitions were created or changed. Actual output is in the package. **Reasoned, not executed:** ACL example (tools unavailable), package and service commands, all other exercises. Linux 6.12 VFS and path-resolution references were consulted; source call paths are introductory pointers, not a line-by-line source audit. Mermaid syntax reviewed manually, not parser-tested. Ubuntu 24.04, Linux 6.12 runtime, ARM64/QEMU and physical ECU tests remain outstanding. No production qualification or measured timing is claimed.

Chapter 03 is ready for review. Chapter 04 and P01 have not been developed by this delivery.

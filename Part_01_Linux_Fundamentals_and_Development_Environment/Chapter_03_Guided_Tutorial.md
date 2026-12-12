# Chapter 03 — Users, Permissions, Storage and Linux Administration
## Beginner-to-advanced guided tutorial

Read alongside the [professional chapter](Chapter_03.md). The five-hour core allocation, Chapter 02 prerequisite and P01 mapping are unchanged. Supplementary practice is optional. The goal is to diagnose access and storage issues without excessive privileges. Use a dedicated Bash session on a Linux host; no sudo is needed for the core exercises. Ubuntu 24.04 and Linux 6.12 are the curriculum baselines; the commands assume GNU host utilities unless noted.

## 1. Start with the engineering problem

A vehicle gateway's diagnostic service cannot write a fault record. Running it as root appears to fix the issue. But it also expands the damage a software defect could cause. Instead ask: who is requesting access, what object is being accessed, what operation is needed, and which policy denies it?

Think of an office: a person's identity, team membership, door access and storage cabinet permissions are separate. The analogy helps distinguish credentials from permissions but does not describe kernel policy exactly.

![Figure 3.1 — Credentials, objects and access decisions.](../Images/Part_01/ch03_beginner_identity.svg)

*Figure 3.1 — Credentials, objects and access decisions.*


## 2. Users, groups and running processes

A username is a label mapped to a numeric user ID (UID). Groups have numeric GIDs. A process has credentials, including real, effective, saved and filesystem IDs, supplementary groups and capability sets. Linux file permission checks use filesystem credentials and applicable groups. Root conventionally has UID 0, but capabilities, namespaces and security policy can constrain root.

```bash
id
id -u
id -G
getent passwd "$(id -u)"
grep -E '^(Uid|Gid|Groups|CapEff):' /proc/self/status
```

| Expression | Meaning |
|---|---|
| id | Show identity and group membership |
| id -u | Effective UID |
| id -G | Numeric group IDs |
| getent passwd | Look up account metadata using configured NSS |
| /proc/self/status | Status of the process accessing the file (grep here) |
| CapEff | Effective capability bitmask in hexadecimal |

The four Uid/Gid columns are real, effective, saved and filesystem IDs. Do not publish private account records or shadow data. A running service may have different credentials than your terminal. Editing a group membership database does not automatically update running processes.

## 3. Read permissions before changing them

A permission string such as -rw-r----- has a file-type character, then three triplets: owner, group, other. Read=4, write=2, execute=1.

![Figure 3.2 — Decode mode 0640 and compare directory mode 0750.](../Images/Part_01/ch03_beginner_mode.svg)

*Figure 3.2 — Decode mode 0640 and compare directory mode 0750.*


| Bit | File | Directory |
|---|---|---|
| r (4) | Read contents | List entry names |
| w (2) | Modify contents | Change entries, normally with x |
| x (1) | Execute, subject to other checks | Search and traverse |

Worked calculation: rw- = 4+2=6; r-- =4; ---=0. Therefore 0640 grants owner read/write, group read and other no ordinary access. A matching owner does not fall through to group bits if owner bits deny the request. ACLs extend the selection algorithm.

Try only in a disposable directory:
```bash
work=$(mktemp -d)
cd "$work" || exit 1
printf '%s\n' 'DTC=P1234' > report.txt
chmod 640 report.txt
stat -c '%A %a %u:%g %n' report.txt
chmod u-w report.txt
stat -c '%A %a %n' report.txt
chmod u+w report.txt
```
Expected modes: 640, 440, 640. stat -c selects a format; %A symbolic mode, %a numeric mode, %u/%g numeric ownership, %n name. chmod u-w removes owner write without granting other permissions. These observations do not prove ACL or mandatory-policy behavior.

## 4. Directory traversal: the common beginner trap

![Figure 3.3 — Missing directory search permission prevents opening a readable file.](../Images/Part_01/ch03_beginner_traversal.svg)

*Figure 3.3 — Missing directory search permission prevents opening a readable file.*


```bash
mkdir spool
printf '%s\n' 'fault=timeout' > spool/fault.txt
chmod 644 spool/fault.txt
chmod 600 spool
cat spool/fault.txt
chmod 700 spool
cat spool/fault.txt
namei -l "$work/spool/fault.txt"
```

Run as an ordinary user without DAC-bypassing privileges. The first cat is expected to fail despite the file's read bit. The second is expected to print fault=timeout. If the first succeeds, check credentials and environment; do not claim the expected denial occurred. Always restore directory search before cleanup. namei -l displays path components and modes, although it may stop at an inaccessible ancestor.

Deleting a file usually requires write and search on the parent directory, not file write permission. Sticky directories and additional policies may restrict deletion.

## 5. Creation modes and umask

A process inherits a creation mask. In the absence of a default ACL, the kernel clears masked bits from the requested mode. It cannot add a permission the application did not request.

![Figure 3.4 — umask 027 applied to ordinary file and directory requests.](../Images/Part_01/ch03_beginner_umask.svg)

*Figure 3.4 — umask 027 applied to ordinary file and directory requests.*


```bash
(
    umask 027
    touch newfile
    mkdir newdir
    stat -c '%a %n' newfile newdir
)
```

Expected in a fresh workspace with no default ACL: 640 newfile and 750 newdir. Parentheses start a subshell, so the mask does not alter the calling shell. touch normally requests 0666 for a new file, mkdir 0777. Existing files are not reset by umask. A default ACL can alter creation behavior.

Check: with 077, requests 0666 and 0777 ordinarily become 0600 and 0700.

## 6. Shared resources, ACLs and special bits

An ACL can give named users or groups permissions beyond the three basic classes. Its mask limits effective named-user, named-group and owning-group permissions. The file owner and other entries are not restricted by that mask.

Optional observation, if the host has ACL tools and support:
```bash
command -v getfacl
getfacl report.txt
```
Do not install packages or change account membership for the core lab. The professional chapter contains an optional ACL exercise.

| Special mode | Meaning |
|---|---|
| setuid (4000) | Executable may gain file owner's effective UID, subject to restrictions |
| setgid (2000) | Directory can cause new entries to inherit group |
| sticky (1000) | Restricts removal/rename in shared writable directories |

sudo runs an authorized operation as another identity under policy. Capabilities split privileged operations into narrower categories, but a capability may still be powerful. Neither should be granted merely to bypass a failed permission check. Do not create setuid programs for this beginner exercise.

## 7. Storage layers and mount namespaces

![Figure 3.5 — Resolve a path through the visible mount and filesystem layers.](../Images/Part_01/ch03_beginner_storage.svg)

*Figure 3.5 — Resolve a path through the visible mount and filesystem layers.*


A pathname does not specify a physical device by itself. Mounts associate filesystems with locations in a namespace. A service can see a different mount arrangement from the interactive shell, including read-only paths.

```bash
findmnt -T "$work"
df -h "$work"
df -i "$work"
lsblk
```

findmnt -T identifies the filesystem containing a path. df -h reports block capacity in human-readable units. df -i reports inode usage where supported. lsblk lists block devices; it does not fully describe all mounts or virtual filesystems. These are read-only commands. Do not mount, format, repartition or repair real storage as a beginner exercise.

## 8. Why df and du disagree

![Figure 3.6 — Four distinct views of storage usage.](../Images/Part_01/ch03_beginner_capacity.svg)

*Figure 3.6 — Four distinct views of storage usage.*


```bash
truncate -s 1048576 sparse.bin
stat -c 'logical=%s bytes; allocated=%b blocks' sparse.bin
du -h sparse.bin
du --apparent-size -h sparse.bin
```

truncate sets logical length without writing every byte. On a sparse-capable filesystem, allocation may be much smaller than apparent size. GNU stat %b reports allocated blocks in units reported by %B (typically 512 bytes). Actual allocation varies. df accounts at filesystem level; du walks visible names and counts allocation. Deleted-but-open files may consume space without a visible pathname. A filesystem may also exhaust inodes before blocks.

Check: an ENOSPC error despite available blocks can indicate inode exhaustion; quotas, reservations and filesystem-specific constraints also need investigation.

## 9. Packages and embedded images

![Figure 3.7 — Host package installation is not target-image integration.](../Images/Part_01/ch03_beginner_packages.svg)

*Figure 3.7 — Host package installation is not target-image integration.*


Ubuntu uses package metadata and repositories. APT resolves package dependencies; dpkg manages local Debian package state. Read-only discovery:
```bash
apt-cache policy bash
dpkg-query -W bash
command -v bash
```
The exact package and output depend on the host. On Buildroot systems, packages normally enter the image through configuration and a rebuild; do not assume an APT-based workflow on the ECU. Installing GCC on the host does not install it into the target rootfs. Use trusted repositories and record versions.

## 10. Services and logs: investigate before restarting

![Figure 3.8 — Evidence-driven diagnostic service investigation.](../Images/Part_01/ch03_beginner_service.svg)

*Figure 3.8 — Evidence-driven diagnostic service investigation.*


On a systemd-based host, for a known authorized service, inspect status and logs using systemctl status SERVICE and journalctl -u SERVICE --no-pager. Replace SERVICE with the actual unit name. Access may be restricted; do not escalate automatically. On BusyBox or another init system use its service and logging facilities. A container may not run systemd at all.

Worked scenario: a daemon cannot create /var/lib/diag/report. Record the exact error and service identity. Check each parent directory with namei; inspect the service's mount namespace when authorized; inspect block and inode availability; consider ACLs, read-only mounts and mandatory policy. EACCES suggests access denial; EROFS a read-only filesystem; ENOSPC insufficient allocation resources; EDQUOT quota exhaustion. None alone establishes the entire root cause. Apply a targeted, reviewed correction and test both allowed and denied operations.

## 11. Integrated beginner laboratory

Download [beginner_lab.sh](../Chapter_03_work/beginner_lab.sh). Run as an ordinary non-root user: bash beginner_lab.sh. It creates a private temporary directory, checks modes and umask, demonstrates directory search denial and recovery, inspects sparse-file allocation and filesystem capacity, and cleans up its generated files. If ordinary access behavior cannot be demonstrated, it reports failure rather than claiming success. The script does not change user accounts, packages, services, mounts or partitions.

Expected final line: PASS: mode, traversal, umask and storage observations. Actual output is not claimed for the new lab; see [validation record](../Chapter_03_work/BEGINNER_VALIDATION.md).

## 12. Automotive exercise and worked answers

Design a diagnostic receiver, uploader and update agent. Receiver needs write access to a diagnostic spool; uploader needs read access; updater needs controlled access to staging. Give each only the required operations. Specify directory traversal, ownership, rotation and storage limits. Avoid granting raw block-device access unless required by the update architecture.

1. Decode 0750. Owner rwx, group r-x, others none.
2. A 0644 file returns EACCES. Check all ancestor search permissions and additional policies.
3. Why can a read-only file be removed? Directory entry changes depend mainly on parent directory permissions, subject to additional restrictions.
4. Compute umask 027 with file request 0666. Result 0640 without default ACL.
5. A named ACL user has rw but cannot write. Inspect the ACL mask and ancestor access.
6. df reports full, du much smaller. Consider deleted-open files, metadata and mount differences.
7. File creation fails with free blocks. Inspect inode usage and quotas.
8. Why not chmod 777? It grants unnecessary permissions and can conceal the cause.
9. Why not install APT packages on a Buildroot target? Its reproducible image build normally defines target packages.
10. Why might a daemon see EROFS while your shell writes successfully? Its mount namespace or service restrictions may differ.

## 13. Glossary and completion gate

| Term | Meaning |
|---|---|
| UID/GID | Numeric user/group identity |
| DAC | Discretionary access control |
| ACL | Access control list |
| umask | File creation permission mask |
| Capability | Bounded category of privileged operation |
| Inode | Filesystem object metadata and mapping |
| VFS | Common kernel filesystem interface |
| Mount namespace | Process-visible mount arrangement |
| Sparse file | File with logical regions not necessarily allocated |
| NSS | Name Service Switch |
| APT | Debian/Ubuntu package management tooling |
| Least privilege | Grant only authority needed for the task |

Complete the original restricted-directory lab, explain a permission denial, distinguish block and inode exhaustion, and investigate services without unnecessary privilege. The original six labs and ten interview questions remain in the professional chapter. No target or production qualification is implied.

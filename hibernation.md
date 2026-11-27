# Hibernation

## What went wrong (2026-09-02)

The laptop ran out of battery and powered off instead of hibernating, losing a
22-day session. The configs were all correct; hibernation was simply
*unavailable*, and every path degraded silently.

    Sep 02 13:27:46 systemd-logind[685]: The system will power off now!

## Second incident (2026-10-10): a wedged driver vetoes sleep

The battery ran flat with no shutdown at all; the journal just stops at 17:07.
Hibernation itself was available this time. At 11:03 the Intel Bluetooth
driver wedged:

    Bluetooth: hci0: Timeout (200 ms) on alive interrupt for D2 entry, retry count 2

and from then on `btintel_pcie` returned -EBUSY from every suspend/freeze
callback, so **every** sleep failed ("Failed to put system to sleep. System
resumed again: Device or resource busy") -- 669 times, every 30s with the lid
closed. UPower's critical action did fire at 13:48 and failed the same way:

    btintel_pcie 0000:00:14.7: PM: failed to freeze async: error -16

UPower fires `CriticalPowerAction` **once** and never retries, so the machine
ran on until it died.

Fix: `/usr/lib/systemd/system-sleep/btintel-pcie` unloads the module before
any sleep and reloads it after (Bluetooth devices reconnect on resume).
Check for recurrence with:

    journalctl -b0 | grep -E 'failed to (suspend|freeze)'

The same day the UPower thresholds (set for an older laptop with a much worse
battery) were lowered to 15/8/5% (low/critical/action).

## Third incident (2026-10-16): the fix raced itself, hibernation hung

Lid closed overnight; at 01:44 the 60-min suspend phase ended and hibernation
began. The journal stops at `PM: hibernation: hibernation entry`, the next boot
found no image (`PM: Image not found`), and the machine had to be hard reset.
No battery or resume-device problem: the image was simply never written.

suspend-then-hibernate runs the sleep hooks *between* its phases: `post`
(reload `btintel_pcie`) then, 5 s later, `pre` (unload it) before the
hibernate. The unload interrupted the firmware download every time:

    Bluetooth: hci0: Failed to send firmware data (-110)
    Bluetooth: hci0: Failed to enable hardware: -62

7 of 7 suspend->hibernate transitions on boot -1 showed this; all 40 ordinary
wakes loaded firmware cleanly. Six of those hibernations survived with the
controller half-initialised; the seventh hung. The exact hang point is
unrecorded (journald is frozen by then), but this was the only device erroring.

Root cause (upstream, not yet released): the controller can miss the "alive"
interrupt on a D-state change (an Intel-acknowledged hardware bug), and the
driver's fallback check reads a cache only the IRQ handler updates, so it
always fails and returns -EBUSY. 7.2's S4 path also FLRs the device in
`.thaw`, leaving it without firmware before `.poweroff`. Fixed by four
bluetooth-next commits applied 2026-10-14 (12997a385f71, 2926eb396711,
4f6ead67b93b, f2cee6e2aa35; kernel bugzilla 221481). Don't use linux-lts
6.18 as an escape: it returns -EBUSY after a single timeout with no retry.

Fix: within suspend-then-hibernate the hook no longer reloads the module, so
it stays unloaded across both phases; `btintel-pcie-reload.service` (wanted by
`suspend-then-hibernate.target`) reloads it once when the whole operation has
finished. The hook logs each call with tag `btintel-pcie-hook`. Check with:

    journalctl -b0 -t btintel-pcie-hook
    journalctl -b0 -u btintel-pcie-reload
    journalctl -b0 -k | grep -E 'Failed to enable hardware|Firmware loaded in'

Remove the hook and the service once those commits reach the running kernel.

**Recurred 2026-10-21 23:14 and 2026-10-28 19:07** -- identical signature,
BT firmware failure 5.1-5.2 s before `hibernation entry` -- because the fix
was never applied: an `acm save` on 2026-10-22, run before `acm apply`,
copied the old live hook back over the repo copy and wrote `RemoveFile` lines
for the reload service into 99-unsorted.sh. Tally by then: 3 hangs in 19
suspend->hibernate transitions, all preceded by the race; the one plain
`hibernate` without it (2026-10-23) resumed fine. Lesson: after editing
files in the repo, `acm apply` first; `acm save` treats the live system as
the source of truth and silently reverts the repo.

## Mechanism

systemd refuses hibernation unless

    Active(anon) <= (SwapTotal - SwapUsed) * 0.98

and it checks **one** swap area -- the entry in `/proc/swaps` matching
`/sys/power/resume`, which the initramfs sets from the `resume=` kernel
parameter. It does not sum swap areas, and it does not pick the largest.

With 23 GiB RAM and a 24 GiB swap LV there is ~20 GiB of headroom on a fresh
boot, and none after a long session: `Active(anon)` grows while used swap
shrinks the free pool, squeezing the margin from both sides.

Once the check fails, nothing says so plainly:

- `HandleLidSwitch` / `IdleAction=suspend-then-hibernate` -> plain suspend,
  logged as `Requested suspend-then-hibernate operation is not supported`
- UPower `CriticalPowerAction=HybridSleep` -> falls through
  HybridSleep -> Hibernate -> **PowerOff**, logging nothing about the fallback

The machine still *sleeps* normally, so the failure is invisible until the
battery actually runs out. It had been broken for weeks: hibernation last
worked 2026-08-26, with hundreds of refusals after that.

## Diagnosing

    # has it degraded? (silence = healthy; check after days of uptime,
    # a fresh boot always passes)
    journalctl -b0 | grep "operation is not supported"

    # what does systemd actually decide, and against which swap area?
    sudo systemctl service-log-level systemd-logind debug
    busctl call org.freedesktop.login1 /org/freedesktop/login1 \
      org.freedesktop.login1.Manager CanHibernate
    journalctl -b0 -u systemd-logind --since -20s | grep Detected
    sudo systemctl service-log-level systemd-logind info

The `Detected ... swap for hibernation:` line prints `Active(anon)`, and the
`size`/`used` of the area it chose. Confirm `size` is the area you expect.

## Fix on a NEW machine

Size the swap LV at >= 2x RAM at install time. `install.sh` does this (see README step 1).
`resume=/dev/Group/swap` then stays correct and nothing else is needed.

## Remediation on an EXISTING machine

When repartitioning is too expensive -- shrinking a large ext4 root offline can
run for hours -- add a swapfile and point `resume=` at it instead.

    fallocate -l 40G /swapfile && chmod 600 /swapfile
    mkswap /swapfile && swapon /swapfile
    echo '/swapfile none swap defaults 0 0' >> /etc/fstab

    # physical block of the swapfile; fs block size and page size are both 4096
    filefrag -v /swapfile | awk '/^ *0:/{gsub(/\.\./,"",$4); print $4; exit}'

Then repoint `resume=` at the filesystem holding it, keeping the old entry as a
fallback (this machine boots EFISTUB, so the cmdline lives in the UEFI boot
entry, not a bootloader config):

    efibootmgr --create --disk /dev/nvme0n1 --part 2 \
      --label "Arch Linux (swapfile resume)" --loader '\vmlinuz-linux' \
      --unicode 'cryptdevice=UUID=...:root:allow-discards root=/dev/Group/root resume=/dev/Group/root resume_offset=<N> initrd=\intel-ucode.img rw initrd=\initramfs-linux.img'

No `mkinitcpio -P` needed: the `resume` hook defers to
`systemd-hibernate-resume`, which is already in the initramfs and understands
`resume_offset`. The `encrypt` and `lvm2` hooks run before `resume`, so the LV
exists in time, and `resume` runs before root is mounted rw.

**Caveat:** `resume_offset` is a physical block number. If the swapfile is
deleted and recreated, relocated by `e2fsck`, or defragmented, it goes stale.
That fails safe -- no hibernation signature is found and the machine boots
normally -- but hibernation is silently lost again, so re-run `filefrag` and
update the boot entry if that file is ever touched. This fragility is why a
correctly sized swap LV is preferred on a new build.

**Switching the resume device is a two-sided change (2026-09-05 incident).**
The running kernel writes the hibernation image to whatever `/sys/power/resume`
and `/sys/power/resume_offset` say *right now*; the next boot reads from
whatever `resume=` on its cmdline says. `systemd-hibernate-resume` prefers the
cmdline over the `HibernateLocation` EFI variable ("doesn't match with EFI
HibernateLocation device, proceeding anyway with resume="), so the EFI variable
does not rescue a mismatch. If the two disagree, the next boot finds no image,
starts fresh, and `swapon` on the old device then prints "software suspend
data detected. Rewriting the swap signature" -- the session is gone.

This is exactly what happened: the new boot entry was made default while the
running kernel still pointed at the partition; the laptop hibernated overnight
to the partition; the morning boot used the new entry, looked in the swapfile,
and wiped the partition image. After creating the new entry, do ONE of:

    # (a) repoint the running kernel too, so both sides agree immediately
    echo <N>   | sudo tee /sys/power/resume_offset
    echo 253:2 | sudo tee /sys/power/resume     # major:minor of the fs holding /swapfile

    # (b) reboot right away, before any lid-close or idle timeout can fire

And if a boot ever comes up fresh when it should have resumed, pick the OLD
boot entry from the firmware menu *before* the OS starts -- once `swapon`
has run, the image is unrecoverable.

## Verify, don't assume

Hibernation always looks fine right after a boot. Test it for real, with
nothing important open:

    sudo systemctl hibernate

Power back on and confirm the session returned.

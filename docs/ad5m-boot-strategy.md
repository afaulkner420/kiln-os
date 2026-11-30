# AD5M Boot Strategy (Milestone 1)

WORK IN PROGRESS, NOT TESTED ON A PRINTER. Everything marked MEASURED was read from a real AD5M
(stock 5.1.9, zMod running) on 2026-11-17.

---

## 1. Boot Chain Overview

```
Power On
  │
  ▼
Allwinner Boot ROM (hardcoded)
  │ Loads SPL from MMC0 (first MiB of eMMC)
  ▼
U-Boot SPL (Allwinner boot protocol)
  │ Initializes DRAM (128 MB)
  ▼
U-Boot 2018.05
  │ Reads env from p2/p3 (128 KiB each)
  │ bootcmd = run setargs_mmc boot_dsp0 boot_uImage
  │ setargs_mmc: builds kernel cmdline from env vars
  │ boot_dsp0: loads DSP0 firmware from p5
  │ boot_uImage: loads uImage + sunxi.dtb from FAT p1
  ▼
Linux 5.4.61 kernel (uImage header)
  │ root=/dev/mmcblk0p6 init=${init}
  │ ${init} defaults to /init (stock)
  │ ${init} can be /sbin/ad5m-init (Kiln OS hand-over)
  ▼
Stock: BusyBox init → /etc/inittab → /etc/init.d/rcS → /opt/auto_run.sh
Kiln: BusyBox init → /etc/inittab → /etc/init.d/rcS → Kiln services
```

---

## 2. USB Test Mode / Custom Start-Up Hook

### Stock USB Update Path

The stock firmware has a built-in USB update mechanism:

1. `/opt/auto_run.sh` (launched by `/etc/init.d/rcS`) mounts `/dev/mmcblk0p7` (data partition)
2. Loads the 8821cu WiFi driver (`insmod /lib/modules/8821cu.ko`)
3. Scans USB for `Adventurer5M-*.tgz` update files
4. If found, extracts and applies via `/opt/PROGRAM/run.sh`
5. `run.sh` copies kernel files (uImage, sunxi.dtb, 8821cu.ko, rcS, bootlogo.bmp) to `/opt/PROGRAM/`
6. Verifies MD5 checksums on each file copy
7. Restarts the WiFi AP and services

### USB Test Mode (No Slot Writes)

The stock firmware's USB update path can be used to run a custom userspace without writing
any partitions:

1. Create a USB stick with `Adventurer5M-<version>.tgz` containing:
   - `uImage` — custom kernel (same uImage header format)
   - `sunxi.dtb` — custom device tree
   - `8821cu.ko` — WiFi driver (same version as stock)
   - `rcS` — custom init script
   - `bootlogo.bmp` — boot logo (optional)
   - `md5sum.list` — MD5 checksums of all files
2. Place on USB stick at root level
3. Boot printer normally — stock kernel loads, `auto_run.sh` finds the update
4. Custom `rcS` runs instead of stock's — can mount data partition, start services
5. No partitions written — everything runs from the extracted files in `/opt/PROGRAM/`

### Custom Start-Up Hook

The stock firmware checks `MACHINE` and `PID` in `flashforge_init.sh`:
```sh
MACHINE=Adventurer5M
PID=0023
```

If `$1` and `$2` are passed (machine type and PID), they must match. The `screwflag` file
in the firmware directory bypasses this check (factory mode).

---

## 3. Kiln OS Hand-Over Mechanism

### The `init=` Variable

One U-Boot environment variable decides what runs as PID 1:
```
fw_setenv init /sbin/ad5m-init
```

The stock kernel defaults to `init=/init`. Changing it to `/sbin/ad5m-init` makes the kernel
start the hand-over script as PID 1.

### How `ad5m-init` Works

`/sbin/ad5m-init` (installed by `ad5m-install.sh`) is a shell script that:

1. Mounts `/proc`, `/sys`, `devtmpfs` if needed
2. Mounts the data partition (`/dev/mmcblk0p7`) read-write
3. Checks hand-off markers in `/data/ad5x/handoff/`:
   - `enable` — must exist (Kiln OS is enabled)
   - `stock` — if exists, boot stock instead
   - `attempts` — counter of failed Kiln OS boots
4. If enabled and no stock request:
   - Bind-mounts `/data/ad5x/os/root` onto itself
   - Creates mount points (`mnt/orig_root`, `proc`, `sys`, `dev`, `run`, `tmp`, `data`)
   - `pivot_root . mnt/orig_root` — stock root becomes `/mnt/orig_root`
   - Moves `/proc`, `/sys`, `/dev`, `/data` across
   - Executes `/sbin/init` (Kiln OS BusyBox init)
5. If disabled or stock requested:
   - Unmounts what it mounted
   - Executes stock's `/init`

### Safety Mechanisms

- **3-try limit**: After 3 failed Kiln OS boots, `enable` is renamed to `disabled-after-failures`
- **Stock fallback**: `ad5m-init` checks that `/sbin/init` exists and is executable before pivot
- **pivot_root safety**: If pivot_root fails, stock still boots (nothing moved)
- **Data partition safety**: If `/data` can't be mounted, stock boots

### The `ad5m-handoff` Tool

`/data/ad5x/os/root/usr/bin/ad5m-handoff` manages the hand-off state:

- `ad5m-handoff on` — sets `init=/sbin/ad5m-init`, creates `enable` marker
- `ad5m-handoff off` — resets `init=/init`, removes `enable` marker
- `ad5m-handoff stock` — creates `stock` marker (one-time stock boot)
- `ad5m-handoff status` — shows current state (init var, hook installed, kiln root, markers)

---

## 4. USB Stick Userspace (No Slot Writes)

### Strategy

Run a custom userspace from a USB stick on the stock kernel:

1. **Build a test rootfs** — minimal BusyBox + essential tools
2. **Create `Adventurer5M-test.tgz`** with:
   - `uImage` — stock kernel (unchanged)
   - `sunxi.dtb` — stock DTB (unchanged)
   - `8821cu.ko` — stock WiFi driver (unchanged)
   - `rcS` — custom init script that mounts data partition and starts test services
   - `md5sum.list` — checksums matching the files
3. **Place on USB stick** — root level, named `Adventurer5M-test.tgz`
4. **Boot printer** — stock kernel loads, `auto_run.sh` finds and extracts the update
5. **Custom rcS runs** — mounts `/data`, starts test services

### Custom rcS Example

```sh
#!/bin/sh
# Custom rcS for USB test mode
# Runs on stock kernel, no partition writes

# Mount data partition
if [ ! -d /data ]; then
    mkdir -p /data
    mount -t ext4 /dev/mmcblk0p7 /data 2>/dev/null
fi

# Start test services
if [ -x /data/test/run.sh ]; then
    /data/test/run.sh &
fi

# Keep running (don't exit)
while true; do
    sleep 60
done
```

### Verification

- Check that stock kernel still boots: `uname -r` should show `5.4.61`
- Check that custom services are running: `ps` should show test processes
- Check that no partitions were written: `fdisk -l /dev/mmcblk0` should show original layout
- Check WiFi works: `iwconfig` should show wlan0 (if 8821cu.ko loaded correctly)

---

## 5. Chainloading Kiln OS Kernel from Stock Kernel

### Option A: kexec (Not Available)

The stock kernel (Linux 5.4.61) has no kexec support. Cannot chainload a new kernel from
within the running stock kernel.

### Option B: U-Boot Chainload (Current Approach)

The current Kiln OS approach uses U-Boot's `init=` variable:

1. Stock kernel boots from p1 (uImage + sunxi.dtb)
2. `init=/sbin/ad5m-init` makes PID 1 the hand-over script
3. `ad5m-init` pivot_roots into Kiln OS root on data partition
4. Kiln OS runs on the **same kernel** (5.4.61)

This means Kiln OS uses the stock kernel — no need to boot a new kernel. The difference
is entirely in the userspace (rootfs).

### Option C: Boot Kiln's Kernel from U-Boot (Future)

For Milestone 2 (real A/B slots), Kiln's own kernel can be loaded from a dedicated partition:

1. Write Kiln's kernel (mainline 6.6 or 7.3) to a new partition
2. Update U-Boot `bootcmd` to load Kiln's kernel instead of stock's
3. Use boot flag to switch between stock and Kiln kernels

This requires:
- A kernel that works on the AD5M (mainline 6.6 or 7.3 with AD5M device tree)
- Space for the kernel (p1 is ~16 MiB FAT, may be tight)
- U-Boot patches for the new kernel format

---

## 6. Stock Kernel as Fallback

The stock kernel is never overwritten by Kiln OS (Milestone 1):

- p1 (FAT, uImage + sunxi.dtb) — untouched by installer
- p4 (boot partition) — untouched by installer
- U-Boot env (p2/p3) — only `init` variable changed
- Stock root (p6, ext4) — mounted read-only at `/mnt/orig_root` when Kiln runs

### Recovery Paths

| Situation | Recovery |
|-----------|----------|
| Kiln boots but want stock | `ad5m-handoff stock` then reboot |
| Kiln never finishes booting | After 3 tries, stock boots automatically |
| `ad5m-init` or data partition broken | Falls back to `/init` when it can't mount `/data` |
| Kiln's `/sbin/init` missing | `ad5m-init` checks it exists before pivot; stock boots |
| `/sbin/ad5m-init` deleted | Kernel tries `/sbin/init` fallback; boots stock |
| Nothing boots | Serial console: `setenv init /init; saveenv; boot` |
| Last resort | Restore `env-p2.bin` / `env-p3.bin` from backup |

---

## 7. "Try Once" in Start Scripts

### Kiln OS Side

`S99ad5m-booted` (runs at end of Kiln OS boot):
- Removes the `attempts` counter when boot completes successfully
- Without this, the counter increments on each boot and triggers the 3-try limit

### Stock Side

Stock's `rcS` already has implicit "try once" behavior:
- `/opt/auto_run.sh` runs in background
- If USB update found, applies it and reboots
- If no USB update, starts Qt application
- If Qt crashes, `ffstartup-arm` restarts it (configured with `Duration = 30` in `ffstartup.cfg`)

### Hand-Off Side

`ad5m-init` implements the "try once" logic:
- Increments `attempts` counter on each boot
- After 3 failures, renames `enable` to `disabled-after-failures`
- Stock boots automatically after failures

---

## 8. Recovery OS Boot Path

### Triggering Recovery

The recovery OS is triggered when:
1. Main OS kernel fails to boot (U-Boot `bootcmd` tries main OS, falls back to recovery)
2. Recovery button pressed on touch screen
3. `ad5m-handoff recovery` command executed
4. USB stick with recovery image found

### Recovery OS Boot Chain

1. U-Boot loads recovery kernel (Kiln's 6.6 kernel in recovery image)
2. Recovery kernel boots with `root=SWUPDATE` (SWUpdate rootfs)
3. BusyBox init runs recovery init scripts
4. Recovery UI (GuppyScreen or LVGL) starts
5. User can: install update, restore stock, backup partitions, etc.

### Recovery OS Reinstall Main OS

The recovery OS can reinstall the main OS:
1. User selects "Install Update" on recovery screen
2. Recovery OS reads SWU image from USB or network
3. SWUpdate unpacks rootfs to slot A or B
4. Recovery OS reboots into new main OS
5. Main OS boots normally

---

## 9. Milestone 1 Summary

Milestone 1 achieves Kiln OS on AD5M with minimal changes:

- **One file written on stock root**: `/sbin/ad5m-init` (hand-over script)
- **Everything else on data partition**: `/data/ad5x/os/root` (Kiln rootfs)
- **One U-Boot variable changed**: `init=/sbin/ad5m-init`
- **Stock kernel unchanged**: runs on Linux 5.4.61
- **Stock root read-only**: mounted at `/mnt/orig_root` when Kiln runs
- **Three ways back to stock**: `ad5m-handoff stock`, 3-try auto-fallback, serial console

### What's Not in Milestone 1

- Real A/B slots (Milestone 2)
- Kiln's own kernel (Milestone 2)
- Boot logo on Kiln OS (untested)
- Wi-Fi on Kiln OS (untested)
- Board heartbeat (none seen on AD5M)
- GuppyScreen (separate package)
- Mainline MCU firmware (not built yet)
- Load cell and TVOC bridges (not implemented)

---

## Sources

- Measured hardware: AD5M stock 5.1.9 on 2026-11-17
- `docs/ad5m-boot.md` — Kiln OS boot chain and hand-over
- `docs/ad5m-first-test.md` — First test stages (1-6)
- `docs/ad5m-port.md` — AD5M port status and differences
- `tools/install/ad5m-install.sh` — Installer script
- `buildroot/package/ad5m-system/sbin/ad5m-init` — Hand-over script
- `stock/auto_run.sh` — Stock USB update handler
- `stock/rcS` — Stock init script runner
- `stock/inittab` — BusyBox init configuration

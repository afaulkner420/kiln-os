# AD5M Stock Firmware Analysis (Clean-Room Description)

This document describes the stock firmware behavior of the Flashforge Adventurer 5M
in our own words. It is not decompiled code; it is derived from unpacked firmware
packages, measured hardware, and observed boot sequences.

---

## 1. Boot Chain Overview

The AD5M boot chain has four stages:

1. **Allwinner Boot ROM** — hardcoded in the SoC (sun8iw20 / R528 / T113-S3 family).
   Loads the first-stage bootloader (SPL) from MMC0 (eMMC).

2. **U-Boot SPL** — tiny bootloader in the first MiB of eMMC. Initializes DRAM
   (128 MB) and loads the full U-Boot binary.

3. **U-Boot 2018.05** — reads environment from p2/p3 (U-Boot env partitions),
   loads `uImage` and `sunxi.dtb` as files from the FAT partition (p1), and boots
   the Linux kernel. The kernel command line includes `root=/dev/mmcblk0p6` and
   `init=/init`.

4. **Linux 5.4.61** — mounts the ext4 rootfs on p6, runs `/init` (BusyBox init),
   which reads `/etc/inittab` and starts the init script chain.

---

## 2. U-Boot Environment and Slot Selection

The AD5M has **no A/B boot slots**. There is one rootfs partition (p6) and one
data partition (p7). U-Boot environment variables control boot behavior:

- `root` — set to `/dev/mmcblk0p6` (the ext4 rootfs partition)
- `init` — set to `/init` (BusyBox init binary)
- `bootcmd` — runs `setargs_mmc boot_dsp0 boot_uImage`
  - `setargs_mmc` — builds the kernel command line from env vars
  - `boot_dsp0` — loads DSP0 firmware from p5
  - `boot_uImage` — loads `uImage` and `sunxi.dtb` from p1, boots kernel

The U-Boot env is stored in p2 (primary) and p3 (redundant), 128 KiB each.
Stock firmware includes `fw_printenv` / `fw_setenv` for runtime modification.

---

## 3. Linux Init Sequence

After the kernel boots, BusyBox init reads `/etc/inittab`:

1. **sysinit actions** (in order):
   - Run `/etc/preinit`
   - Mount `/proc`
   - Remount root as read-write
   - Create device directories (`/dev/pts`, `/dev/shm`)
   - Mount filesystems from `/etc/fstab`
   - Enable swap
   - Create `/dev/fd`, `/dev/stdin`, `/dev/stdout`, `/dev/stderr` symlinks
   - Set hostname from `/etc/hostname`
   - Run `/etc/init.d/rcS`

2. **getty** — spawns login prompts on `ttyS3` (115200 baud) and `ttyS0` (115200 baud)

3. **Background services** — `/opt/auto_run.sh` runs in background (see below)

### `/etc/init.d/rcS`

This script runs all scripts in `/etc/init.d/S??*` in numerical order:
- Sets Ethernet MAC from `/etc/MAC`
- Configures audio via `tinymix`
- Creates `libcrypto.so.1.0.0` and `libssl.so.1.0.0` symlinks to OpenSSL 1.1
- Launches `/opt/auto_run.sh` in background

---

## 4. Stock Application Startup

### `/opt/auto_run.sh`

This is the stock firmware's auto-update launcher:

1. Mounts `/dev/mmcblk0p7` (data partition) if not already mounted
2. Cleans `/data/update` directory
3. Loads the 8821cu WiFi driver (`8821cu.ko`)
4. Scans USB for `Adventurer5M-*.tgz` update files
5. If found, extracts and applies the update (calls `/opt/PROGRAM/run.sh`)
6. Otherwise, launches the stock Qt application via `ffstartup-arm`

### Qt Application (firmwareExe)

The stock UI is a Qt 4.8.6 application running under `linuxfb` (Linux framebuffer)
with tslib for touch input:

- **Binary**: `/opt/PROGRAM/software/%VERSION%/firmwareExe`
- **Launcher**: `ffstartup-arm` reads `ffstartup.cfg` to configure the app
- **Environment**: `env.cfg` sets QT, TSLIB, FFMPEG, OPENSSL paths
- **Display**: 480x800 framebuffer (rotated 90° for portrait orientation)
- **Touch**: `/dev/input/event0` via tslib calibration
- **Cloud**: connects to VoxelShare (`center.voxelshare.com`) for printing and management
- **Config**: `config/server.json` contains cloud endpoints

### WiFi Access Point

The stock firmware creates a WiFi AP:
- **SSID**: `Adventurer5M`
- **Password**: `12345678`
- Uses `rtl_hostapd_2G.conf` for hostapd configuration
- Provides DHCP via `udhcpd.conf`

---

## 5. MCU Firmware Flashing

The AD5M has two N32G455 MCUs:

### Mainboard MCU (Motion Controller)
- **Chip**: N32G455 (STM32F103-compatible, @144 MHz)
- **Port**: `/dev/ttyS5` (230400 baud)
- **Flashing tool**: `NationsCommand` (from `control-2.2.3/`)
- **Firmware**: `Mainboard-20230831.bin`
- **Method**: `NationsCommand -c -d --fn Mainboard-20230831.bin --v -r`

### Eboard (Toolhead MCU)
- **Chip**: N32G455 (behind 64 KB bootloader)
- **Port**: `/dev/ttyS1` (230400 baud)
- **Flashing tool**: `IAPCommand`
- **Firmware**: `Eboard-20231012.hex`
- **Method**: `IAPCommand Eboard-20231012.hex /dev/ttyS1`

### Flashing Process

The `control-2.2.3/run.sh` script orchestrates MCU flashing:
1. Displays `mcu.img` on framebuffer (visual feedback)
2. Runs `NationsCommand` to flash mainboard firmware
3. Runs `IAPCommand` to flash eboard firmware
4. Syncs and exits

Both MCUs use the Klipper protocol (data dictionary for MCU type, clock, baud, pins).
The stock firmware includes Klipper-compatible dictionaries.

---

## 6. Serial Port Mapping

| Port | Device | Baud | Purpose |
|------|--------|------|---------|
| ttyS0 | Serial console | 115200 | Debug / getty |
| ttyS1 | Eboard (toolhead MCU) | 230400 | Klipper protocol |
| ttyS3 | Serial console | 115200 | Debug / getty |
| ttyS5 | Mainboard (motion MCU) | 230400 | Klipper protocol |

---

## 7. Partition Layout (Measured, Stock 5.1.9)

| Partition | Type | Size | Contents |
|-----------|------|------|----------|
| p1 | FAT | ~16 MiB | uImage (kernel), sunxi.dtb |
| p2 | U-Boot env | 128 KiB | U-Boot environment |
| p3 | U-Boot env-redund | 128 KiB | Redundant U-Boot environment |
| p4 | ? | ? | Boot partition (Kiln OS slot A) |
| p5 | ? | ? | DSP0 firmware |
| p6 | ext4 | 1280 MiB | Root filesystem |
| p7 | ? | ? | /data (user data, configs) |

One root, no A/B slots. The entire rootfs lives on p6.

---

## 8. Stock Firmware Package Structure

The stock update package (`Adventurer5M-5.2.0-2.2.3-20261110.tgz`) contains:

| Component | Version | Contents |
|-----------|---------|----------|
| boot.img | — | Boot image (3 MiB) |
| end.img | — | End image (3 MiB) |
| start.img | — | Start image (3 MiB) |
| kernel-2.1.6.tar.xz | — | uImage, sunxi.dtb, 8821cu.ko, rcS, bootlogo.bmp |
| software-5.2.0.tar.xz | 5.2.0 | Qt app, auto_run.sh, firmwareExe, client/ (web UI) |
| control-2.2.3.tar.xz | 2.2.3 | MCU firmware, NationsCommand, IAPCommand |
| library-2.5.0.tar.xz | 2.5.0 | ffstartup-arm, ffstartup.cfg, env.cfg, nim.tar |

---

## 9. Key Differences from AD5X

| Aspect | AD5X | AD5M |
|--------|------|------|
| SoC | Ingenic X2600 (MIPS) | Allwinner sun8iw20 (ARM Cortex-A7) |
| RAM | 256 MB | 128 MB |
| Kernel | 5.10 | 5.4.61 |
| Kernel features | squashfs, overlayfs, loop, kexec | No squashfs, overlayfs, loop, kexec |
| Boot slots | A/B | Single root (no A/B) |
| MCU mainboard | N32G455 @144 MHz, ttyS2 | N32G455 @144 MHz, ttyS5 |
| MCU eboard | N32G455, ttyS5 | N32G455, ttyS1 |
| IFS | Yes | No |
| Purge box | Yes | No |
| Bed weighing | Board present | Different method |
| AMS | Yes | No |

---

## 10. Summary: How AD5M Boots (In Own Words)

1. Power on → Allwinner Boot ROM loads SPL from eMMC p0
2. SPL initializes DRAM, loads U-Boot from eMMC
3. U-Boot reads env from p2/p3, loads kernel (uImage) and device tree (sunxi.dtb) from FAT partition p1
4. Kernel boots with `root=/dev/mmcblk0p6 init=/init`
5. BusyBox init runs `/etc/init.d/rcS`, which starts system services and launches `/opt/auto_run.sh`
6. `auto_run.sh` mounts data partition, loads WiFi driver, checks for USB updates
7. If no USB update, launches stock Qt application via ffstartup-arm
8. Qt app runs on framebuffer with tslib touch input, connects to VoxelShare cloud
9. MCU firmware on mainboard and eboard runs Klipper protocol, communicates via ttyS5 and ttyS1

---

## Sources

- Measured hardware: AD5M stock 5.1.9 on 2026-11-17
- Unpacked firmware: `Adventurer5M-5.2.0-2.2.3-20261110.tgz` and all sub-components
- Community mod: [xblax/flashforge_ad5m_klipper_mod](https://github.com/xblax/flashforge_ad5m_klipper_mod)
- zMod: [ghzserg/zmod](https://github.com/ghzserg/zmod)
- AD5M port docs: `docs/ad5m-port.md`, `docs/ad5m-boot.md`

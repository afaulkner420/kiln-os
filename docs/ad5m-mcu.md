# AD5M MCU firmware: configs, flashing, way back

Mainline Klipper on the two N32G455 motion MCUs (mainboard, eboard) for the Flashforge Adventurer 5M / 5M Pro.

**Status:** configs written, build script exists, startup script complete. **NOT YET TESTED ON A PRINTER.**

## Quick reference

| | Mainboard (motion MCU) | Eboard (toolhead MCU) |
|---|---|---|
| Chip | N32G455RE (Nations, STM32F103-compatible) | N32G455RE |
| Clock | 144 MHz | 144 MHz |
| Host port | ttyS5 | ttyS1 |
| Baud | 230400 | 230400 |
| Flash start | 0x08000000 | 0x08010000 (behind 64 KiB bootloader) |
| RAM | 0x20000000, 128 KiB (mcu-patches/0003) | 0x20000000, 128 KiB (mcu-patches/0003) |
| Bootloader | ROM ISP (mask ROM, always present) | Flashforge IAP (64 KiB at 0x08000000) |
| Entry method | BOOT0 + NRST GPIOs from SoC | Waits after reset; sends "Ready." at 115200 |
| Flash tool | ad5x-flash-n32 (Nations ISP) | ad5x-flash-iap (IAPCommand derivative) |
| Flash file | mainboard.bin (raw binary) | eboard.hex (Intel hex) |
| Verify | `--v` CRC check, exit 0 | "STM32Write: success", no "HD" |
| Reset after flash | `--r` sends ISP reset command | `boot_eboard` sends `A` |
| Serial bootloader request | N/A (no bootloader) | Klipper `reset` command (mcu-patches/0002) |
| Heater enable | N/A | eboard:PB7 (must be high for extruder to heat) |
| Load cell | Via mainboard MCU UART5 (flashforge_load_cell.c) | Via mainboard MCU (trigger on PB4) |
| TVOC (Pro only) | Via mainboard MCU UART4 (flashforge_tvoc.c) | N/A |

## GPIO lines for mainboard flashing

The ROM ISP bootloader is entered by the SoC driving two GPIOs:

| Pin | SoC GPIO (sysfs) | Function | Notes |
|---|---|---|---|
| BOOT0 | TBD (measure on hardware) | High = boot from flash | Pulled high on stock |
| NRST | TBD (measure on hardware) | Active-low reset | Pulled low for 200 ms to reset |

**How to measure:** With the case open, find the N32G455 on the mainboard. Trace BOOT0 and NRST pins back to the SoC. The GPIO sysfs number = port * 32 + pin (e.g., PB17 = 1 * 32 + 17 = 49). The AD5X uses GPIO 49 (PB17) for NRST and 50 (PB18) for BOOT0; the AD5M may differ.

**Verify:** `ad5m-mcu probe` connects to the ROM bootloader, prints chip info, and resets. Safe to run while Klipper is stopped.

## MCU configs

### Mainboard (`klipper/mcu-configs/ad5m-mainboard.mainline.config`)

- MCU: stm32f103xe (N32G455 compatible)
- Clock: 144 MHz
- Flash: 0x08000000 (no bootloader offset)
- Serial: USART1 at 230400 baud
- USB: VID 0x1d50, PID 0x614e (N32G455 default)
- Load cell: `CONFIG_FLASHFORGE_LOADCELL=y` (UART5, PC12/TX, PD2/RX)
- TVOC: `CONFIG_FLASHFORGE_TVOC=y` (UART4, PC10/TX, PC11/RX)
- Initial pins: `!PB9` (bed heater off on startup)

### Eboard (`klipper/mcu-configs/ad5m-eboard.mainline.config`)

- MCU: stm32f103xe (N32G455 compatible)
- Clock: 144 MHz
- Flash: 0x08010000 (64 KiB bootloader offset)
- Serial: USART1 at 230400 baud
- USB: VID 0x1d50, PID 0x614e
- Initial pins: "" (all pins off on startup)
- Heater enable: eboard:PB7 (set in `klipper/ad5m.cfg`, not in MCU config)

### Differences from AD5X configs

The AD5M MCU configs are nearly identical to the AD5X ones. Key differences:

1. **Mainboard port:** AD5M uses ttyS5 (not ttyS2) — this is a host-side UART mapping, not an MCU config change.
2. **Load cell + TVOC:** AD5M has these bridges (AD5X does not). The configs include `CONFIG_FLASHFORGE_LOADCELL=y` and `CONFIG_FLASHFORGE_TVOC=y`.
3. **Initial pins:** AD5M mainboard sets `!PB9` (bed heater off); AD5X mainboard may differ.
4. **Eboard:** Identical between AD5M and AD5X (same chip, same bootloader, same offset).

## Building MCU firmware

```bash
tools/build_mcu_ad5m.sh [klipper-checkout]
```

This script:
1. Clones/updates the Klipper checkout (defaults to `firmware/builds/klipper-ad5m`)
2. Checks out the same revision as `tools/build_mcu.sh` (read from `build_mcu.sh`'s `KLIPPER_REV`)
3. Applies `klipper/mcu-patches/*.patch` (the two xblax commits: eboard restart + bootloader request)
4. Runs `tools/ad5m_mcu_apply.py` to add the load cell and TVOC bridges
5. Builds both mainboard.bin and eboard.hex
6. Writes output to `klipper/mcu-firmware/<VERSION>/` and `klipper/mcu-dicts/<VERSION>/`
7. Updates `klipper/mcu-dicts/FLASHED_AD5M` with the version string

**Output files:**
- `klipper/mcu-firmware/<VERSION>/mainboard.bin` — mainboard firmware
- `klipper/mcu-firmware/<VERSION>/eboard.hex` — eboard firmware
- `klipper/mcu-firmware/<VERSION>/SHA256SUMS` — checksums
- `klipper/mcu-dicts/<VERSION>/mainboard.dict` — data dictionary
- `klipper/mcu-dicts/<VERSION>/eboard.dict` — data dictionary
- `klipper/mcu-dicts/FLASHED_AD5M` — version marker

**Prerequisites:** arm-none-eabi-gcc, arm-none-eabi-newlib, git, python3.

## Flashing procedure

### Automatic (at startup, `S60ad5m-mcu boot`)

1. Check mainboard via `ad5x-mcu-version` on its port. If not the wanted version: flash via ROM ISP.
2. Check eboard bootloader (listen for "Ready." at 115200). If waiting and version mismatch: flash via IAP.
3. If eboard application runs another version: send serial bootloader request, then flash.
4. If eboard doesn't respond: ask user to power-cycle, then flash at next start.
5. When both match: create `/data/ad5x/klipper.enable` and start Klipper.

### Manual

```bash
# Check connectivity (read-only, safe)
ad5m-mcu probe

# Flash mainboard (stops Klipper first)
ad5m-mcu flash-mainboard

# Flash eboard (power-cycle first if application is running)
ad5m-mcu flash-eboard

# Flash both at startup
ad5m-mcu boot

# Check status
ad5m-mcu status

# Restore stock firmware
ad5m-mcu restore-stock
```

### Way back to stock

`ad5m-mcu restore-stock` runs stock's own `run.sh` (copied by `ad5m-vendor` from the vendor files):

1. Finds the newest stock control directory in `/data/ad5x/vendor/stock/mcu/`
2. Runs its `run.sh` (NationsCommand + IAPCommand, same as stock)
3. Prints "power-cycle the printer" — the eboard must be in its bootloader

**Alternative paths:**
- USB stick: stock `flashforge_init.sh` with `Update`/`UpdateM` flags
- SSH: run stock tools directly from the control directory
- SWD: last resort for eboard bootloader recovery (N32G455 SWD on PA13/SWDIO + PA14/SWCLK)

## Stock against mainline MCUs

After flashing mainline Klipper on both boards:

1. Stock `app_startup.sh`: no `Update`/`UpdateM` flag → no re-flash. Stock never compares MCU versions.
2. Stock `firmwareExe`: eboard handshake works (bootloader untouched), sends `A`, gets ACK.
3. Stock Klipper: data dictionary doesn't match mainline → klippy stops with MCU error. No motion, no heaters.
4. SSH still works. Restore path A or B works from there.
5. **No risk of stock overwriting mainline** — stock only flashes when flag files exist.

## Hotend power enable (eboard PB7)

The eboard has a separate heater-enable output on PB7. Without it high, the extruder heater gets no power even though PA8 (PWM) is correct.

**Fix in config** (`klipper/ad5m.cfg`):
```
[output_pin _extruder_heater]
pin: eboard:PB7
value: 1
shutdown_value: 0
```

This is the same pattern as zMod's klipper13 and xblax's AD5M mod. The leading underscore hides it from UIs.

## Load cell support

The AD5M has a load cell board connected to the mainboard MCU's UART5. The bridge:

- **MCU side:** `flashforge_load_cell.c` (in `klipper/mcu-sources/ad5m/`), compiled via `CONFIG_FLASHFORGE_LOADCELL`
- **Host side:** `flashforge_loadcell.py` (Klipper extra), provides `FLASHFORGE_LOAD_CELL_TARE` command
- **Trigger:** PB4 on the mainboard MCU (load cell board sends trigger signal)
- **Tare:** Called before every probe/mesh via `LOAD_CELL_TARE` in `ad5m-macros.cfg`

Include `klipper/ad5m-loadcell.cfg` in `printer.cfg` once the MCU firmware is built and flashed.

## TVOC sensor (Pro only)

The AD5M Pro has a TVOC sensor connected to the mainboard MCU's UART4:

- **MCU side:** `flashforge_tvoc.c` (in `klipper/mcu-sources/ad5m/`), compiled via `CONFIG_FLASHFORGE_TVOC`
- **Host side:** `flashforge_tvoc.py` (Klipper extra)

Not on the print path; informational only.

## Known gaps

1. **Mainboard BOOT0/NRST GPIO numbers** — need to measure on hardware. Until then, set `MCU_BOOT0_GPIO` and `MCU_NRST_GPIO` in `board_get` output.
2. **Eboard bootloader timeout** — unknown if the bootloader waits forever or times out and starts the app. Observed: it waits after reset, starts when `A` is sent.
3. **Eboard bootloader `C` → 0x07 response** — unknown meaning ("HD" = "Hard"?). Tool exits 0 without flashing.
4. **SWD pads** — not documented for AD5M mainboard or eboard. PA13/SWDIO + PA14/SWCLK on the N32G455.
5. **Option bytes (RDP)** — unknown state. If set to read-protect, the ROM ISP still works but flash erase may be limited.
6. **Build script not tested** — `tools/build_mcu_ad5m.sh` has never been run against Kiln's Klipper revision. The load cell C code may need adjustments.

## Flash log (when tested)

| Date | Board | Image | Result |
|---|---|---|---|
| TBD | Mainboard | TBD | TBD |
| TBD | Eboard | TBD | TBD |

Fill this in when the first flash is done on hardware.

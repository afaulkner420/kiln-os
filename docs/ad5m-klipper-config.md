# AD5M Klipper config: files, differences from AD5X, wizard changes

Mainline Klipper config for the Flashforge Adventurer 5M / 5M Pro.

**Status:** all config files written, macros layer complete, wizard adapted. **NOT YET TESTED ON A PRINTER.**

## File layout

| File | Purpose | Installed as |
|------|---------|-------------|
| `klipper/ad5m.cfg` | Factory defaults: MCUs, kinematics, endstops, heaters, fans, probe, mesh, sensors | `/usr/share/ad5x/config/ad5m.cfg` (read-only) |
| `klipper/ad5m-pro.cfg` | Pro extras: chamber fans, servo | `/usr/share/ad5x/config/ad5m-pro.cfg` (read-only) |
| `klipper/ad5m-macros.cfg` | Print start/end, pause, filament, leveling macros | `/usr/share/ad5x/config/ad5m-macros.cfg` (read-only) |
| `klipper/ad5m-guppy.cfg` | Screen macro mappings (zMod names → Kilper) | `/usr/share/ad5x/config/ad5m-guppy.cfg` (read-only) |
| `klipper/ad5m-setup.cfg` | Setup wizard Klipper side | `/usr/share/ad5x/config/ad5m-setup.cfg` (read-only) |
| `klipper/ad5m-loadcell.cfg` | Load cell module include | `/usr/share/ad5x/config/ad5m-loadcell.cfg` (read-only) |
| `klipper/printer-ad5m.cfg` | Printer template: includes factory + local.cfg | `printer.cfg` (generated at install) |
| `/data/.../local.cfg` | User overrides (editable) | `/home/klipper/printer_data/config/local.cfg` |
| `/data/.../unit.cfg` | Per-printer values (from stock settings) | `/home/klipper/printer_data/config/unit.cfg` |
| `/data/.../ad5m-tuning.cfg` | PID/shaper results from wizard | `/home/klipper/printer_data/config/ad5m-tuning.cfg` |

## Include chain

```
printer.cfg (klipper/printer-ad5m.cfg):
  → /usr/share/ad5x/config/ad5m.cfg
    → [include ifs.cfg]              (AD5M has no IFS module — empty stub)
    → [mcu], [mcu eboard]           (MCU definitions)
    → [printer], [stepper_*], [tmc2209_*] (kinematics)
    → [homing_override], [force_move]
    → [extruder], [heater_bed]      (heaters)
    → [verify_heater *]             (safety)
    → [fan*], [heater_fan*], [controller_fan*] (fans)
    → [probe], [bed_mesh], [input_shaper] (probe/mesh)
    → [skew_correction*]            (skew profiles)
    → [screws_tilt_adjust]
    → [gcode_button*], [filament_switch_sensor], [adxl345], [resonance_tester] (sensors)
    → [output_pin*]                 (power pins, extruder heater enable)
    → [gcode_arcs], [firmware_retraction], [virtual_sdcard], [idle_timeout], [pause_resume], [display_status], [exclude_object], [respond]
    → [include ad5m-macros.cfg]     (print macros)
    → [include ad5m-guppy.cfg]      (screen macros)
    → [include ad5m-setup.cfg]      (wizard Klipper side)
  → [include /usr/share/ad5x/config/ad5m-pro.cfg]  (5M Pro only, enabled by installer)
  → [include /usr/share/ad5x/config/ad5m-loadcell.cfg]  (once MCU bridge exists)
  → [include local.cfg]             (user overrides)
```

## Differences from AD5X config

### Serial ports
- AD5X: mainboard ttyS2, eboard ttyS5
- AD5M: mainboard ttyS5, eboard ttyS1

### Bed coordinates
- AD5X: 0..220 (endstops at +220)
- AD5M: -110..110 (endstops at +110, centred bed)

### Endstop pins
- AD5X X endstop: `!eboard:PA15` (same on AD5M)
- AD5X Y endstop: `!eboard:PB11` (same on AD5M)
- AD5X Z endstop: `PB15` (same on AD5M)
- AD5M stepper pins differ (PC1/PC0/PA1 for X vs PB13/PB12/PB1 for AD5X)

### Stepper pin assignments
| Axis | AD5X | AD5M |
|------|------|------|
| X step/dir/enable | PB13/PB12/!PB1 | PC1/PC0/!PA1 |
| Y step/dir/enable | PB15/PB14/!PB0 | PA3/PA2/!PA6 |
| Z step/dir/enable | PB8/PB7/!PB2 | PC4/PA7/!PB1 |

### TMC UART pins
| Stepper | AD5X | AD5M |
|---------|------|------|
| X | PB6 | PC2 |
| Y | PB9 | PA4 |
| Z | PB10 | PC5 |
| Extruder | eboard:PB10 | eboard:PB10 (same) |

### Initial pins
- AD5M mainboard sets `!PB9` (bed heater off on startup)
- AD5M eboard sets "" (all pins off on startup)

### IFS
- AD5X: has IFS module (`[include ifs.cfg]`, IFS tuning step in wizard)
- AD5M: no IFS (empty stub for `ifs.cfg`, IFS tuning step dropped from wizard)

### Purge box
- AD5X: has purge box check step in wizard
- AD5M: no purge box (step dropped from wizard)

### Load cell
- AD5X: bed weighing board on host UART
- AD5M: load cell on mainboard MCU (UART5 bridge, `flashforge_load_cell.c`)
- Both need tare before probe/mesh

### Chamber fans (Pro only)
- AD5M Pro: `internal_fan` (PB6), `external_fan` (PB8), `my_servo` (PC9)
- AD5X Pro: different pins (documented in ad5x-pro.cfg)

### Hotend power enable
- AD5M: eboard:PB7 (must be high for extruder to heat)
- AD5X: different pin (documented in ad5x.cfg)

### Power pins
- AD5M: PC14 (held high), PG1 (held low) — purpose unknown
- AD5X: different pins

### Filament sensor
- AD5M: `!PB14` (runout_sensor)
- AD5X: different pin

### E1 sensor input
- AD5M: `!PE1` (gcode_button, must be configured as input)
- AD5X: different pin

## Wizard steps: AD5M vs AD5X

| # | Step | AD5X | AD5M |
|---|------|------|------|
| 1 | Touch calibration | Yes | Yes |
| 2 | Language | Yes | Yes |
| 3 | Wi-Fi | Yes | Yes |
| 4 | Connection | Yes | Yes |
| 5 | Time zone | Yes | Yes |
| 6 | Nozzle size | Yes | Yes |
| 7 | Self-check | Yes | Yes |
| 8 | PID tune | Yes | Yes |
| 9 | Bed mesh | Yes | Yes |
| 10 | Vibration (input shaper) | Yes | Yes |
| 11 | Filament | Yes (with IFS) | Yes (no IFS, just material selection) |
| 12 | IFS tuning | Yes | **Dropped** (no IFS) |
| 13 | Purge box check | Yes | **Dropped** (no purge box) |
| 14 | Z offset | Yes | Yes |
| 15 | Bed soak | Yes (optional) | Yes (optional) |
| 16 | Summary | Yes | Yes |
| 17 | Save | Yes | Yes |
| 18 | Preferences | Yes | Yes |

### Filament step differences

On AD5X, the filament step uses the IFS module to find the slot in the toolhead (`IFS_FIND_HEAD_SLOT`), tune unload/load distances, and measure speed. On AD5M:

- Material selection still works (`MATERIAL_1` through `MATERIAL_4`)
- `HEAD=AUTO` uses the toolhead sensor only (no IFS find)
- No `IFS_TUNE` step
- No `IFS_FIND_HEAD_SLOT` (no IFS to tune)
- The step reports which slots have filament at the IFS (if any), but doesn't tune them

### Z offset step differences

On AD5M, the Z offset step:
- Still prints test patches at the bed centre
- Still supports `MATERIAL=`, `BED=`, `HEAD=KEEP` parameters
- Still supports `ACTION=adjust DELTA=-0.02` and `ACTION=accept`
- No `zoffset_estimate` from load cell (the load cell bridge exists but is untested)
- Patch coordinates use centred bed (0,0 is centre, not 107.5,107.5)

## Safety settings

### Heater auto-off
- `verify_heater extruder`: max_error=120, check_gain_time=200, hysteresis=10
- `verify_heater heater_bed`: max_error=120, check_gain_time=200, hysteresis=10
- `idle_timeout`: 600 seconds (10 minutes)

### TMC fault checks
- Mainline Klipper has periodic TMC error checks on by default
- The stock fork disabled them; marginal UART links may shut down with TMC errors that stock silently ignored
- Watch for this on first hardware runs

### Bed heater duty cycle
- AD5M: `max_power: 0.4` (same as AD5X)
- PID values were found at 100% duty; the 0.4 limits the bed heater
- Check the heater and PSU rating before raising max_power

## Factory/user split

### Read-only (image, `/usr/share/ad5x/config/`)
- `ad5m.cfg` — factory defaults
- `ad5m-pro.cfg` — Pro extras
- `ad5m-macros.cfg` — print macros
- `ad5m-guppy.cfg` — screen macros
- `ad5m-setup.cfg` — wizard config
- `ad5m-loadcell.cfg` — load cell include

### Editable (`/home/klipper/printer_data/config/`)
- `local.cfg` — user overrides (PID values, pin changes, custom macros)
- `unit.cfg` — per-printer values (from stock settings)
- `ad5m-tuning.cfg` — wizard results (PID/shaper)
- `macros/quick_actions.cfg` — quick action macros
- `macros/print_start.cfg` — print start customizations

### How to override
1. Copy the setting from `ad5m.cfg` into `local.cfg`
2. Change the value
3. Run `RESTART` or `FIRMWARE_RESTART`

Example — change bed max_power:
```ini
# In local.cfg:
[heater_bed]
max_power: 0.6
```

## TODO: items needing hardware confirmation

1. **Endstop polarity** — confirm `!eboard:PA15` (X), `!eboard:PB11` (Y), `PB15` (Z) are correct
2. **Stepper pin assignments** — confirm PC1/PC0/PA1 etc. match the actual board
3. **TMC UART pins** — confirm PC2/PA4/PC5 match the actual board
4. **Bed coordinates** — confirm -110..110 is correct (centred bed)
5. **Homing destination** — (105,105,210) is for centred coordinates; verify
6. **Rotation distances** — 40 for X/Y, 8 for Z; calibrate on hardware
7. **PID values** — calibrated on one AD5M; re-run on this unit
8. **Input shaper** — calibrated on one AD5M; re-run SHAPER_CALIBRATE on this unit
9. **Z offset** — -0.25 from one unit; set with wizard on this unit
10. **Pressure advance** — 0.035 from one unit; calibrate with ADVANCE_CALIBRATE
11. **Chamber fan pins** — PC6/PC7 on plain 5M? Or Pro only?
12. **Chamber LED** — PA8 (same pin as hotend heater on eboard? Check)
13. **Power pins** — PC14/PG1 purpose unknown; confirm they don't cut power
14. **E1 sensor input** — PE1; confirm it's the unused filament sensor input
15. **Runout sensor** — PB14; confirm polarity and function
16. **Load cell trigger** — PB4; confirm polarity and that tare works
17. **Hotend power enable** — eboard:PB7; confirm it enables heater supply
18. **Pro chamber fans** — PB6/PB8; confirm on Pro unit
19. **Pro servo** — PC9; confirm on Pro unit
20. **AD5M-specific ifs.cfg stub** — needs to be created (empty, no IFS)

## ifs.cfg stub for AD5M

The AD5M has no IFS module, but `ad5m.cfg` includes `[include ifs.cfg]`. Create an empty stub:

```
# AD5M has no IFS module. This stub exists so [include ifs.cfg] in ad5m.cfg
# does not fail. The IFS tuning step is dropped from the AD5M wizard.
```

Install as `/usr/share/ad5x/config/ifs.cfg` (read-only, part of the image).

## Testing checklist

- [ ] Parse test: `klippy/main.py --print-config ad5m.cfg` (no errors)
- [ ] MCU connect: `ad5m-mcu probe` connects to both boards
- [ ] Homing: `G28` homes X, Y, Z correctly
- [ ] Motion: `G1 X100 Y100 Z100 F3000` moves to expected position
- [ ] Extruder: `M104 S200` heats, `G92 E0` then `G1 E10 F100` extrudes
- [ ] Bed: `M140 S60` heats, `M190 S60` waits
- [ ] Probe: `PROBE ACCURACY` returns reasonable spread
- [ ] Mesh: `BED_MESH_CALIBRATE` completes without errors
- [ ] Full print: slice a test file, print from SD card, watch the printer
- [ ] FIRMWARE_RESTART: survives restart, heaters and fans come back on
- [ ] Power cycle: boots, flashes MCUs, starts Klipper, connects to Moonraker
- [ ] Wizard: runs all steps, saves results, prints a test patch
- [ ] restore-stock: flashes stock MCU firmware, stock app runs

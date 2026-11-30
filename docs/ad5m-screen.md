# AD5M Screen: GuppyScreen, display, touch, recovery

GuppyScreen (the zMod fork, ghzserg/guppyscreen_ff5m) runs on the AD5M's
800x480 display. This document covers the display driver, touch, GuppyScreen
package, the wizard panels, and the recovery UI.

**Status:** GuppyScreen package exists and builds; never run on a printer.
**NOT YET TESTED ON A PRINTER.**

## Display

### Hardware
- 800x480 LCD, Allwinner display controller (`disp` driver)
- Backlight controlled through `/dev/disp` (stock) or GPIO (Kiln)
- Framebuffer at `/dev/fb0`

### Kernel driver
- Allwinner sun8i display driver (mainline `drivers/gpu/drm/sun4i/`)
- The AD5M uses the sun8iw20 (R528 / T113-S3 family) SoC
- The stock kernel (5.4.61) has the driver built in
- Kiln's mainline kernel (6.6+) also has it

### Kernel patches
- `kernel-mainline/patches/0060-MIPS-dts-ingenic-ad5x-Add-the-display.patch` — AD5X display DTS
- `kernel-mainline/patches/0072-MIPS-configs-ad5x-Enable-the-display-and-touchscreen.patch` — config enable
- The AD5M uses a different SoC (Allwinner vs Ingenic) but the same display resolution

### Kernel config
- `CONFIG_DRM_SUN4I_DW` — DisplayPort bridge (needed for the display controller)
- `CONFIG_DRM_SUN8I_DW` — Allwinner DisplayPort bridge
- `CONFIG_DRM_SUN8I_MIXER` — Allwinner mixer (compositor)
- `CONFIG_FB` — Framebuffer support
- `CONFIG_FRAMEBUFFER_CONSOLE` — Framebuffer console

### Backlight
- Stock: `/dev/disp` (Allwinner disp API)
- Kiln: GPIO-controlled (same as AD5X) or `/dev/disp`
- TODO: confirm which backlight control the AD5M uses

## Touch

### Hardware
- Resistive touch, connected to the Allwinner SoC's ADC
- 800x480 resolution, same as display

### Kernel driver
- Allwinner ADC touch driver (mainline `drivers/input/touchscreen/sun4i-ts.c`)
- The stock kernel (5.4.61) has the driver built in
- Kiln's mainline kernel (6.6+) also has it

### Kernel patches
- `kernel-mainline/patches/0061-MIPS-dts-ingenic-ad5x-Add-the-touchscreen.patch` — AD5X touchscreen DTS
- `kernel-mainline/patches/0072-MIPS-configs-ad5x-Enable-the-display-and-touchscreen.patch` — config enable

### tslib
- `ts.conf` in the image has no `linear` stage (GuppyScreen uses LVGL's own calibration)
- `TSLIB_TSDEVICE` set to the Allwinner ADC input device
- LVGL's calibration screen runs before the first wizard step
- Calibration coefficients stored in GuppyScreen's config on `/data`

### Touch calibration
- GuppyScreen ships with its own calibration screen (`touch_calibrated: true`)
- Coefficients kept in the config on `/data`
- Long-press (10 s) anywhere opens calibration (same as HelixScreen)
- TODO: confirm the ADC input device name on AD5M

## GuppyScreen package

### Source
- `ghzserg/guppyscreen_ff5m`, pinned to commit `acd92c5`
- The one read from the source; the AD5M framebuffer patch included
- Build: `GUPPY_FF5M_SCREEN=1`, eight submodule patches applied with GNU `patch`
- Dependencies: libhv, spdlog, tslib, LVGL

### Buildroot recipe
- `buildroot/package/guppyscreen/guppyscreen.mk`
- Builds libhv and spdlog as dependencies
- Applies eight submodule patches (AD5M framebuffer included)
- Sets `GUPPY_FF5M_SCREEN=1` for the AD5M build
- Translations through `msgfmt`

### Our patch
- `GUPPY_CONFIG` — lets the config and themes live on `/data` (editable)
- Without this, config changes would be lost on update

### Init script
- `buildroot/package/guppyscreen/files/S80guppyscreen`
- Restarts itself on crash (same as HelixScreen's S70helixscreen)
- Starts after display init (S65ad5x-screen)

### What it does
- 800x480 framebuffer through `fbdev`
- Touch through tslib with LVGL's own calibration
- No Wi-Fi client in the FF5M build (Wi-Fi set up by `S42ad5m-wifi`)
- First start takes stock's saved Wi-Fi networks
- Sends zMod macro names to Klipper

### zMod compatibility
- `klipper/ad5m-guppy.cfg` maps zMod macro names to Klipper equivalents
- `AUTO_FULL_BED_LEVEL`, `PID_TUNE_*`, `_T_HEATER`, `BED_LEVEL_SCREWS_TUNE`,
  `LOAD_CELL_TARE` — mapped
- Shell commands, shaper/belt calibration, power off, cold pull, nozzle clearing — "not available on Kiln OS yet"
- Queries `zmod_color` Klipper object; whether it copes with absence is untested

## Setup wizard panels (GuppyScreen side)

### Status
- Klipper side exists: `klipper/extras/ad5m_setup.py` (+ `ad5m-setup.cfg`)
- Screen side designed in `docs/ad5m-wizard.md` but not written yet
- Needs a patch to `guppyscreen_ff5m` (LVGL panels)

### Panels needed
1. **Step card** — reusable component showing step name, progress, status message
2. **Self-check list** — one line per check (OK/WARN/FAIL)
3. **PID step** — progress bar, current temperature, estimated time
4. **Mesh step** — progress bar, bed/nozzle temperature, abort button
5. **Shaper step** — progress bar, shaper type selection
6. **Z offset step** — test patch view, Closer/Away buttons, Accept, New patch
7. **Summary step** — results display, Save button
8. **Finish step** — "Saving results..." with progress, auto-close on done

### Contract
- Status object: `ad5m_setup` (Moonraker subscription or `printer.objects.query`)
- Actions: JSON-RPC `printer.ad5m_setup.control` with `{step, action[, delta][, keep_bed]}`
- Fallback: G-code `SETUP_WIZARD_STEP STEP=<step> ACTION=<action> [DELTA=<mm>]`
- Rerun: `SETUP_WIZARD` macro writes `/home/klipper/printer_data/comms/run-setup-wizard`

### GuppyScreen rules (from AGENTS.md)
- Minimal diffs
- New comments in Russian
- No changes to submodules or build settings without reason
- Memory measurements (`VmRSS` etc.) for any PR

## Recovery UI

### Hardware
- Same display and touch as GuppyScreen
- Runs before the main OS boots (from the recovery partition)

### LVGL-based
- Uses LVGL for the UI (same library as GuppyScreen)
- Different layout: boot loader notice, slot selection, update options
- English only (no translations in recovery)

### Recovery entry
- Triggered by the boot flag (set by `ad5m-handoff` or `fw_setenv`)
- Recovery OS is a minimal rootfs on the recovery partition
- Carries a newer build of the boot loader than the stock one

### Recovery screens
1. **Boot loader notice** — "A boot loader update is ready" (once per carried build)
2. **Slot selection** — choose which slot to boot from
3. **Update** — install from USB or network
4. **Factory reset** — clear `/data` and reset settings
5. **Console** — serial console access

## Differences from AD5X screen

| | AD5X | AD5M |
|---|---|---|
| Screen | HelixScreen | GuppyScreen (zMod fork) |
| Resolution | 800x480 | 800x480 (same) |
| Touch | Ingenic ADC | Allwinner ADC |
| Display | Ingenic disp | Allwinner disp |
| Wi-Fi | Built into screen | Set up by `S42ad5m-wifi` |
| Config location | `/data/ad5x/helixscreen/` | `/data/guppyscreen/` (via `GUPPY_CONFIG`) |
| Calibration | LVGL's own | LVGL's own (same) |
| Wizard panels | HelixScreen patches | GuppyScreen patch (not written) |
| Recovery UI | LVGL (same) | LVGL (same) |

## TODO: items needing hardware confirmation

1. **Display driver** — confirm the Allwinner disp driver works on the AD5M's display
2. **Touch driver** — confirm the Allwinner ADC touch driver works
3. **Backlight control** — confirm `/dev/disp` vs GPIO
4. **Touch device name** — confirm the ADC input device name (e.g., `/dev/input/eventX`)
5. **ts.conf** — confirm no `linear` stage is needed
6. **Calibration** — confirm LVGL's calibration screen works on hardware
7. **GuppyScreen build** — confirm the build succeeds with the AD5M patches
8. **GuppyScreen run** — confirm it starts and displays on the screen
9. **Wizard panels** — write and test the GuppyScreen wizard panels
10. **Recovery UI** — confirm the recovery UI displays on the AD5M display
11. **fbstream** — `ad5x-fbstream` (screen in the browser) needs an AD5M variant
12. **Time zone step** — Helix has one; GuppyScreen may need it
13. **Wi-Fi setup** — this GuppyScreen build has no Wi-Fi client; needs stock's saved networks

## Testing checklist

- [ ] Kernel boots with display driver, `/dev/fb0` exists
- [ ] Touch driver loads, `/dev/input/eventX` exists
- [ ] tslib calibration works (manual: `ts_calibrate`)
- [ ] GuppyScreen starts and displays on the screen
- [ ] Touch responds in GuppyScreen
- [ ] GuppyScreen connects to Klipper/Moonraker
- [ ] Wizard opens on first boot (or via `SETUP_WIZARD`)
- [ ] All wizard steps display and respond correctly
- [ ] Recovery UI displays on the AD5M display
- [ ] `ad5x-fbstream` (screen in browser) works on AD5M
- [ ] Long-press calibration opens the calibration screen
- [ ] Settings > System > Reset root password works
- [ ] Factory reset resets the root password

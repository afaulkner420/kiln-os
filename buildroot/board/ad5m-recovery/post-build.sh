#!/bin/sh
# Runs after the target tree is assembled ($1 = target dir). Adventurer 5M recovery OS.
# Modelled on board/ad5x-recovery/post-build.sh.
set -e
TARGET=$1

# Root's password in the image
. "$BR2_EXTERNAL_AD5X_PATH/board/ad5x-recovery/root-default.sh" 2>/dev/null || \
. "$BR2_EXTERNAL_AD5X_PATH/board/ad5m-recovery/root-default.sh" 2>/dev/null || true

# Vendor files: none, or bundled in a private build
. "$BR2_EXTERNAL_AD5X_PATH/board/ad5x-recovery/bundle-stock.sh" 2>/dev/null || \
. "$BR2_EXTERNAL_AD5X_PATH/board/ad5m-recovery/bundle-stock.sh" 2>/dev/null || true
bundle_stock "$TARGET" 2>/dev/null || true

# Room in the 100 MiB slot: Python libraries' test suites, type stubs and C
# headers, numpy's Fortran wrapper generator and pip's bundled wheel
# (ensurepip): nothing on the printer uses them.
PYLIB=$(ls -d "$TARGET"/usr/lib/python3.* 2>/dev/null | head -1)
if [ -n "$PYLIB" ]; then
	find "$PYLIB/site-packages" -depth -type d \( -name tests -o -name test \) \
		-exec rm -rf {} + 2>/dev/null || true
	find "$PYLIB" \( -name '*.pyi' -o -name py.typed \) -delete 2>/dev/null || true
	if [ -f "$PYLIB/os.pyc" ]; then
		find "$PYLIB" -depth -type d -name __pycache__ -exec rm -rf {} + 2>/dev/null || true
	fi
	rm -rf "$PYLIB/ensurepip" 2>/dev/null || true
fi

# Room in the 100 MiB slot: programs nothing on the printer runs
rm -rf "$TARGET/usr/bin/sqlite3" "$TARGET/usr/bin/cvtsudoers" \
	"$TARGET/usr/sbin/sudo_logsrvd" "$TARGET/usr/sbin/sudo_sendlog" \
	"$TARGET/etc/sudo_logsrvd.conf" 2>/dev/null || true

# Recovery OS version
KVER=${AD5M_RECOVERY_VERSION:-}
KCOMMIT=$(git -C "$BR2_EXTERNAL_AD5X_PATH/.." rev-parse HEAD 2>/dev/null || echo unknown)
if [ -z "$KVER" ]; then
	d=$(git -C "$BR2_EXTERNAL_AD5X_PATH/.." describe --tags --long --match 'v[0-9]*' 2>/dev/null || true)
	if [ -n "$d" ]; then
		KVER=$(echo "$d" | sed 's/^\(.*\)-\([0-9]*\)-g\([0-9a-f]*\)$/\1+\2.g\3/')
	else
		KVER="v0.0.0+ad5m-recovery.g$(echo "$KCOMMIT" | cut -c1-7)"
	fi
fi
KDATE=$(date -u +%Y-%m-%d)
printf 'VERSION=%s\nCOMMIT=%s\nDATE=%s\n' "$KVER" "$KCOMMIT" "$KDATE" \
	> "$TARGET/etc/ad5m-recovery-version"

# Marks our recovery root filesystem
echo "Kiln OS recovery $KVER ($KDATE)" > "$TARGET/etc/ad5m-recovery-release"

# Recovery content ID (used by main image to verify recovery OS match)
printf '%s\n' "$KVER-$KDATE" > "$TARGET/etc/ad5m-recovery-id"

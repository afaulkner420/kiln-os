#!/bin/sh
# Recovery image, after the root filesystem images are made ($BINARIES_DIR). Adventurer 5M.
# Modelled on board/ad5x-recovery/post-image.sh.
set -e
REPO=$(cd "$BR2_EXTERNAL_AD5X_PATH/.." && pwd)
. "$BR2_EXTERNAL_AD5X_PATH/board/ad5x-recovery/bundle-stock.sh" 2>/dev/null || \
. "$BR2_EXTERNAL_AD5X_PATH/board/ad5m-recovery/bundle-stock.sh" 2>/dev/null || true
K=${AD5M_STOCK_KERNEL_DIR:-$REPO/firmware/stock-5.4.61/unpacked/kernel-2.0.1}
rm -f "$BINARIES_DIR/xImage-stock"
if [ -d "$K" ]; then
	src=$(ls "$K"/ota_kernel/ota_v1/xImage.0000.* 2>/dev/null | head -1)
	if [ -n "$src" ]; then
		cp "$src" "$BINARIES_DIR/xImage-stock"
	fi
fi
rm -f "$BINARIES_DIR/xImage-6.6"
K66=$TARGET_DIR/usr/lib/ad5m/kernel66
if [ -f "$K66/xImage" ]; then
	cp "$K66/xImage" "$BINARIES_DIR/xImage-6.6"
fi
# The content ID next to the image (the main image carries both: post-build.sh)
cp "$TARGET_DIR/etc/ad5m-recovery-id" "$BINARIES_DIR/rootfs.id"
size=$(wc -c < "$BINARIES_DIR/rootfs.squashfs")
[ "$size" -le 104857600 ] || { echo "post-image: rootfs.squashfs $size bytes > 100 MiB slot"; exit 1; }
cat > "$BINARIES_DIR/IMAGES.txt" <<TXT
AD5M recovery OS (slot A: kernel p1, rootfs p2). See docs/recovery-os.md.
rootfs.squashfs   recovery root filesystem (LZO squashfs), $size bytes
rootfs.tar        the same tree, for inspection or qemu tests
Vendor-free build: no Allwinner/Flashforge files.
TXT

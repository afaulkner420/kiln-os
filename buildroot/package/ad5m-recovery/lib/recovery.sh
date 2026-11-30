#!/bin/sh
# AD5M recovery OS: overrides for the AD5X recovery.sh library.
# Sources the AD5X version and overrides the SPL table for AD5M's
# partition layout (measured from stock 5.1.9 on a real AD5M).
#
# AD5M partitions (measured):
#   p1: FAT (uImage, sunxi.dtb) - kernel boot partition
#   p2: U-Boot env (env)
#   p3: U-Boot env (env-redund)
#   p4: boot (kernel+dtb for ad5m-init)
#   p5: dsp0 (DSP firmware)
#   p6: rootfs (ext4, 1280 MiB)
#   p7: /data
#
# Recovery OS uses p1 for kernel, p2 for rootfs (100 MiB slot).
# The SPL table in the AD5M recovery OS covers the recovery partitions
# plus the main OS partitions on p4-p7.

# Source the AD5X recovery library first
. "$BR2_EXTERNAL_AD5X_PATH/package/ad5x-recovery/lib/recovery.sh"

# Override the SPL table for AD5M's partition layout.
# Format: name:start_LBA:sectors (512-byte sectors)
# AD5M recovery: p1=kernel, p2=rootfs (recovery slot A)
#                p3=p4 (main OS boot), p5=rootfs2 (main OS slot B)
# The recovery OS lives in slot A (p1+p2), main OS in slot B.
RC_SPL_TABLE="kernel:2048:16384 rootfs:18432:204800 boot:223232:16384 rootfs2:239616:1310720 dsp0:1550336:65536 data:1615872:12238848"

# Override partition list for backup/restore tools
RC_PARTS="kernel rootfs boot rootfs2 dsp0 data"

# Override the root device path (AD5M uses /dev/mmcblk0p6 for root)
rc_root() {
	# AD5M recovery: root is always /dev/mmcblk0p2 (rootfs partition)
	echo "/dev/mmcblk0p2"
}

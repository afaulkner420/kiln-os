#!/bin/sh
# Shell script inside every main-OS .swu for AD5M, run by SWUpdate on
# the recovery OS (slot A).
. ${AD5M_RECOVERY_LIB:-/usr/lib/ad5m-recovery}/recovery.sh || exit 1
phase=$1; shift
for kv in "$@"; do
	case "$kv" in
	rootfs_size=*|rootfs_sha256=*|kernel_size=*|kernel_sha256=*) eval "${kv%%=*}=\${kv#*=}" ;;
	esac
done
say() { echo "ad5m-slot-b $phase: $*"; }
fail() { echo "ad5m-slot-b $phase: FAILED: $*" >&2; exit 1; }

case "$phase" in
preinst)
	[ "$(rc_slot)" = A ] || fail "not running from slot A (root $(rc_root))"
	for n in rootfs2 kernel2 ota; do
		rc_spl_ok $n || fail "GPT entry $n differs from the SPL table"
	done
	rc_mounted "$(rc_part rootfs2)" && fail "rootfs2 is mounted"
	[ -n "$rootfs_size" ] && [ -n "$rootfs_sha256" ] || fail "no rootfs size/sha256 in sw-description"
	[ "$rootfs_size" -le "$(rc_part_bytes rootfs2)" ] || fail "rootfs $rootfs_size bytes doesn't fit rootfs2"
	if [ "$(rc_flag_slot)" != A ]; then
		rc_set_flag A || fail "can't point the boot flag at slot A"
	fi
	say "writing slot B; boot flag $(rc_read_flag)"
	;;
postinst)
	rc_drop_caches
	got=$(rc_sha "$(rc_part rootfs2)" "$rootfs_size")
	[ "$got" = "$rootfs_sha256" ] || fail "rootfs2 reads back $got, expected $rootfs_sha256"
	if [ -n "$kernel_size" ]; then
		got=$(rc_sha "$(rc_part kernel2)" "$kernel_size")
		[ "$got" = "$kernel_sha256" ] || fail "kernel2 reads back $got, expected $kernel_sha256"
		rc_uimage_len "$(rc_part kernel2)" >/dev/null || fail "kernel2 holds no uImage"
	fi
	m=$AD5M_RUN/swu-check
	mkdir -p "$m"
	mount -t squashfs -o ro "$(rc_part rootfs2)" "$m" || fail "rootfs2 doesn't mount as squashfs"
	ok=; [ -f "$m/etc/ad5m-release" ] && { [ -e "$m/linuxrc" ] || [ -L "$m/linuxrc" ]; } && ok=1
	rel=$(cat "$m/etc/ad5m-release" 2>/dev/null)
	umount "$m"
	[ -n "$ok" ] || fail "rootfs2 lacks /etc/ad5m-release or /linuxrc"
	rc_set_flag B || fail "can't point the boot flag at slot B"
	say "slot B verified ($rel); boot flag $(rc_read_flag)"
	;;
postfailure)
	[ "$(rc_flag_slot)" = A ] || rc_set_flag A
	say "update failed; boot flag $(rc_read_flag)"
	;;
esac
exit 0

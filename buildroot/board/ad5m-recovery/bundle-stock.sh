# Sourced by the post-build and post-image scripts of the recovery image.
#
# ad5m_bundle_vendor: true when this build bundles Flashforge/Allwinner files
# (private builds): BR2_AD5M_BUNDLE_VENDOR=y in the configuration, unless the
# environment says AD5M_VENDOR_FREE=1 (or forces bundling with
# AD5M_VENDOR_FREE=0). The default is a vendor-free image: the printer uses its
# own copies in /data/ad5x/vendor (ad5m-vendor, docs/install.md).
#
# bundle_stock TARGET: in a private build, copies the stock kernel's driver
# modules and stock's board tools from a local stock root filesystem
# (AD5M_STOCK_ROOTFS, default firmware/stock-5.4.61). In a vendor-free build
# it removes them. /usr/lib/ad5x/vendor-mode records which: "bundled" or "none".
#
# AD5M uses the same vendor-mode file path as AD5X for shared tools.
ad5m_bundle_vendor() {
	case "${AD5M_VENDOR_FREE:-}" in
	1|y|yes) return 1 ;;
	0|n|no) return 0 ;;
	esac
	grep -qx 'BR2_AD5M_BUNDLE_VENDOR=y' "${BR2_CONFIG:-/dev/null}" 2>/dev/null
}

bundle_stock() {
	_t=$1
	_repo=$(cd "$BR2_EXTERNAL_AD5X_PATH/.." && pwd)
	_stock=${AD5M_STOCK_ROOTFS:-$_repo/firmware/stock-5.4.61/unpacked/rootfs}
	_st=$_t/usr/lib/ad5x/stock-tools

	rm -rf "$_t/module_driver" "$_st"
	mkdir -p "$_t/usr/lib/ad5x"
	if ! ad5m_bundle_vendor; then
		echo none > "$_t/usr/lib/ad5x/vendor-mode"
		echo "post-build: vendor-free image (drivers and board tools from /data/ad5x/vendor on the printer)"
		return 0
	fi
	echo bundled > "$_t/usr/lib/ad5x/vendor-mode"
	echo "post-build: PRIVATE build, bundling Flashforge/Allwinner files from $_stock (not for release)"
	if [ -d "$_stock/module_driver" ]; then
		cp -a "$_stock/module_driver" "$_t/module_driver"
		echo "post-build: stock drivers from $_stock/module_driver"
	else
		echo "post-build: WARNING no $_stock/module_driver, image has no drivers"
	fi
}

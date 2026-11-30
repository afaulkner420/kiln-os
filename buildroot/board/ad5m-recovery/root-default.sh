# Sourced by post-build.sh (recovery): root's empty password in
# the image's /etc/shadow becomes the default "root", the same fixed hash
# S05ad5m-data binds when there is no Kiln or stock password.
root_default_shadow() {	# TARGET
	local lib=$BR2_EXTERNAL_AD5X_PATH/package/ad5m-system/lib/rootpw.sh h
	h=$(sed -n "s/^ROOTPW_DEFAULT_HASH='\(.*\)'$/\1/p" "$lib")
	case $h in '$6$'*) ;; *) echo "root-default: no ROOTPW_DEFAULT_HASH in $lib" >&2; return 1 ;; esac
	[ -f "$1/etc/shadow" ] || { echo "root-default: no $1/etc/shadow" >&2; return 1; }
	H=$h awk -F: -v OFS=: '$1 == "root" && $2 == "" { $2 = ENVIRON["H"] } 1' \
		"$1/etc/shadow" > "$1/etc/shadow.new"
	chmod 600 "$1/etc/shadow.new"
	mv -f "$1/etc/shadow.new" "$1/etc/shadow"
	grep -q '^root:\$6\$' "$1/etc/shadow" || grep -q '^root:[^:]' "$1/etc/shadow" ||
		{ echo "root-default: root's password still empty" >&2; return 1; }
}

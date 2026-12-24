extract() {
	local f="$1"
    local target_dir="${2:-$MODPATH}"
	unzip -o "$ZIPFILE" "$f" -d "$target_dir" >&2
}

[ -f "$MODPATH/8188eu.ko" ] || abort "! Driver file is missing."
[ -f "$MODPATH/service.sh" ] || abort "! Boot service is missing."

extract '8188eu.ko'
extract 'service.sh'
extract 'module.prop'

set_perm "$MODPATH/8188eu.ko" 0 0 0644
set_perm "$MODPATH/module.prop" 0 0 0644
set_perm "$MODPATH/service.sh" 0 0 0755

ui_print "- Reboot to load the driver."

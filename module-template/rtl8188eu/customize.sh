[ -f "$MODPATH/8188eu.ko" ] || abort "! Driver file is missing."
[ -f "$MODPATH/service.sh" ] || abort "! Boot service is missing."

set_perm "$MODPATH/8188eu.ko" 0 0 0644
set_perm "$MODPATH/module.prop" 0 0 0644
set_perm "$MODPATH/service.sh" 0 0 0755

ui_print "- Reboot to load the driver."

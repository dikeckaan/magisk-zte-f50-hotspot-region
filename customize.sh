#!/system/bin/sh
ui_print " "
ui_print "  Hotspot Region (WiFi Country Code) v1.0.0"
ui_print "  ========================================="
ui_print " "
ui_print "  Changes the WiFi regulatory region at runtime"
ui_print "  via 'cmd wifi force-country-code'."
ui_print "  NO hostapd / vendor / NVRAM edits — reversible,"
ui_print "  zero bootloop risk."
ui_print " "
ui_print "  Default region: TR  (selectable: US/CN/DE/GB/JP/00)"
ui_print " "
ui_print "  Control:"
ui_print "    ADB : hotspot-region set TR | status | list"
ui_print "    Bot : /region | /region us | /region off"
ui_print " "

# Persist default desired region (do not clobber an existing choice).
mkdir -p /data/hotspot-region
chmod 755 /data/hotspot-region
if [ ! -f /data/hotspot-region/region ]; then
    echo "TR" > /data/hotspot-region/region
    chmod 644 /data/hotspot-region/region
fi

set_perm "$MODPATH/region.sh"              0 0 0755
set_perm "$MODPATH/service.sh"             0 0 0755
set_perm "$MODPATH/system/bin/hotspot-region" 0 0 0755

ui_print "  [OK] Installed. Reboot to apply on boot,"
ui_print "       or run 'hotspot-region apply' now."
ui_print " "

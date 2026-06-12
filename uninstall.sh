#!/system/bin/sh
# Drop the runtime override (revert to ro.boot default) and clean up.
cmd wifi force-country-code disabled 2>/dev/null
pkill -f /data/adb/modules/hotspot-region/service.sh 2>/dev/null
rm -rf /data/hotspot-region 2>/dev/null

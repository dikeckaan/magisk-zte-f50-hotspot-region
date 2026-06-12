#!/system/bin/sh
# hotspot-region service — late_start. On boot, wait for the WiFi framework,
# apply the saved region, then (optionally) re-assert it if the driver country
# drifts away. Runtime-only; touches no files outside /data/hotspot-region.

MODDIR=/data/adb/modules/hotspot-region
REGION_SH="$MODDIR/region.sh"
DATADIR=/data/hotspot-region
LOGFILE="$DATADIR/region.log"

# Set HOTSPOT_REGION_WATCH=0 to disable the 120s drift watcher.
WATCH="${HOTSPOT_REGION_WATCH:-1}"
WATCH_INTERVAL="${HOTSPOT_REGION_WATCH_INTERVAL:-120}"

mkdir -p "$DATADIR" 2>/dev/null

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] svc: $*" >> "$LOGFILE" 2>/dev/null; }

# Wait for the WiFi framework to answer (max ~60s).
i=0
while [ "$i" -lt 30 ]; do
    cc=$(cmd wifi get-country-code 2>/dev/null | sed -nE 's/.*= *([A-Z0-9]{2}).*/\1/p')
    [ -n "$cc" ] && break
    i=$((i + 1))
    sleep 2
done
log "wifi framework ready after ${i} polls (active=${cc:-?})"

desired() {
    if [ -r "$DATADIR/region" ]; then
        cat "$DATADIR/region" 2>/dev/null | tr -d ' \r\n'
    else
        echo TR
    fi
}

# Initial apply
sh "$REGION_SH" apply >/dev/null 2>&1
log "boot apply done (desired=$(desired))"

[ "$WATCH" = "0" ] && { log "watcher disabled"; exit 0; }

# Drift watcher: re-apply only when driver country != desired.
(
    while true; do
        sleep "$WATCH_INTERVAL"
        want=$(desired)
        cur=$(dumpsys wifi 2>/dev/null | grep -oE 'mDriverCountryCode:? *[A-Z0-9]{2}' | head -1 | sed -nE 's/.*[: ]([A-Z0-9]{2}) *$/\1/p')
        if [ -n "$want" ] && [ -n "$cur" ] && [ "$cur" != "$want" ]; then
            log "drift detected: driver=$cur want=$want -> re-applying"
            sh "$REGION_SH" apply >/dev/null 2>&1
        fi
    done
) &

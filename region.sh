#!/system/bin/sh
# hotspot-region — change the WiFi regulatory region (country code) at runtime.
#
# SAFETY: This script ONLY calls `cmd wifi force-country-code` (a runtime
# Android framework call). It NEVER edits hostapd.conf, vendor files, NVRAM or
# any system property. Fully reversible, zero bootloop risk.
#
# Usage:
#   region.sh get              -> active WiFi country code
#   region.sh set <CC>         -> set & persist desired region (e.g. TR, US, 00)
#   region.sh apply            -> re-apply the saved desired region (boot/service)
#   region.sh reset | off      -> drop override, revert to ro.boot default
#   region.sh status           -> desired + live driver/softap state + channels
#   region.sh list             -> common presets

DATADIR=/data/hotspot-region
REGION_FILE="$DATADIR/region"
LOGFILE="$DATADIR/region.log"
DEFAULT_REGION=TR

mkdir -p "$DATADIR" 2>/dev/null

log() {
    # rotate at 256 KiB
    if [ -f "$LOGFILE" ]; then
        sz=$(stat -c %s "$LOGFILE" 2>/dev/null || echo 0)
        [ "$sz" -gt 262144 ] && mv "$LOGFILE" "$LOGFILE.1"
    fi
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> "$LOGFILE" 2>/dev/null
}

# validate_cc <input> -> echoes normalized code (UPPER, or "00") & rc 0,
# or nothing & rc 1 if invalid. Pure function, no side effects.
validate_cc() {
    cc=$(printf '%s' "$1" | tr '[:lower:]' '[:upper:]')
    case "$cc" in
        00) printf '%s' "00"; return 0 ;;
        [A-Z][A-Z]) printf '%s' "$cc"; return 0 ;;
        *) return 1 ;;
    esac
}

# Active framework country code (parses "Wifi Country Code = TR")
get_active() {
    cmd wifi get-country-code 2>/dev/null | sed -nE 's/.*= *([A-Z0-9]{2}).*/\1/p'
}

# Pull a single field out of `dumpsys wifi`
dump_field() {
    # $1 = label regex e.g. mDriverCountryCode
    dumpsys wifi 2>/dev/null | grep -oE "$1:? *[A-Z0-9]{2}" | head -1 \
        | sed -nE 's/.*[: ]([A-Z0-9]{2}) *$/\1/p'
}

desired_region() {
    if [ -r "$REGION_FILE" ]; then
        cat "$REGION_FILE" 2>/dev/null | tr -d ' \r\n'
    else
        printf '%s' "$DEFAULT_REGION"
    fi
}

do_apply() {
    # $1 = code (already validated)
    cmd wifi force-country-code enabled "$1" >/dev/null 2>&1
    sleep 2
}

cmd_set() {
    cc=$(validate_cc "$1") || {
        echo "[!] Invalid country code: '$1' (expected 2 letters or 00)"
        return 1
    }
    printf '%s' "$cc" > "$REGION_FILE"
    chmod 644 "$REGION_FILE" 2>/dev/null
    do_apply "$cc"
    new=$(dump_field mDriverCountryCode)
    [ -z "$new" ] && new=$(get_active)
    log "set $cc -> driver=$new"
    if [ "$new" = "$cc" ]; then
        echo "[OK] Region set to $cc (driver country = $new)"
    else
        echo "[!] Requested $cc but driver country is '$new'."
        echo "    The driver may not support this region (falls back to world mode)."
        echo "    Run 'region.sh status' for full state."
    fi
}

cmd_reset() {
    cmd wifi force-country-code disabled >/dev/null 2>&1
    sleep 2
    log "reset (override disabled)"
    ov=$(dump_field mOverrideCountryCode)
    echo "[OK] Override removed. Reverted to default (override=${ov:-null})."
    echo "     Active country: $(get_active)"
}

cmd_status() {
    desired=$(desired_region)
    active=$(get_active)
    over=$(dump_field mOverrideCountryCode)
    driver=$(dump_field mDriverCountryCode)
    softap=$(dump_field mSoftApCountryCode)
    ch24=$(dumpsys wifi 2>/dev/null | grep -oE 'SupportedChannelListIn24g\[[^]]*\]' | head -1)
    ch5=$(dumpsys wifi 2>/dev/null | grep -oE 'SupportedChannelListIn5g\[[^]]*\]' | head -1)
    echo "Hotspot Region status"
    echo "  desired (saved) : ${desired:-TR}"
    echo "  active          : ${active:-?}"
    echo "  override         : ${over:-null}"
    echo "  driver          : ${driver:-?}"
    echo "  softap          : ${softap:-?}"
    [ -n "$ch24" ] && echo "  2.4G channels   : ${ch24#SupportedChannelListIn24g}"
    [ -n "$ch5" ]  && echo "  5G channels     : ${ch5#SupportedChannelListIn5g}"
}

cmd_list() {
    echo "Presets:"
    echo "  TR  Turkey (ETSI)      US  United States (FCC)"
    echo "  CN  China              DE  Germany"
    echo "  GB  United Kingdom     JP  Japan"
    echo "  00  World mode"
    echo "Usage: region.sh set <CC>"
}

case "$1" in
    get)           get_active ;;
    set)           cmd_set "$2" ;;
    apply)         d=$(desired_region); d=$(validate_cc "$d") && { do_apply "$d"; log "apply $d -> driver=$(dump_field mDriverCountryCode)"; echo "[OK] Applied saved region: $d"; } || echo "[!] No valid saved region." ;;
    reset|off)     cmd_reset ;;
    status|"")     cmd_status ;;
    list)          cmd_list ;;
    validate_cc)   validate_cc "$2" ;;   # exposed for testing
    *)             echo "Usage: region.sh {get|set <CC>|apply|reset|off|status|list}" ; exit 1 ;;
esac

# hotspot-region — WiFi Regulatory Region (Country Code) for ZTE F50

Change the WiFi **regulatory region / country code** of the ZTE F50 hotspot at
**runtime** — selectable region, default **TR**. Control it from ADB or from the
Telegram `statusbot` (`/region`).

## Why

The F50 ships with `ro.boot.wificountrycode=CN` (China). That country code is
read-only (set from boot args) and the region is **not exposed in the web UI**.
This module overrides it at runtime so the hotspot reports/operates under your
chosen region (e.g. **TR / ETSI**).

## How it works — and what it does NOT touch

The **only** mechanism used is the runtime Android framework call:

```
cmd wifi force-country-code enabled <CC>     # set
cmd wifi force-country-code disabled         # revert to ro.boot default
```

This module **never** edits `hostapd.conf`, vendor files, NVRAM, or any system
property. It is fully reversible and carries **zero bootloop risk**.
(Verified: `hostapd_wlan0.conf` MD5 is byte-identical before/after a region
change.)

The trade-off: a runtime override does **not** survive a reboot, so `service.sh`
re-applies the saved region on every boot (and re-asserts it if the driver
country drifts).

## Usage

### From ADB

```sh
adb shell su -c 'hotspot-region status'      # desired + live state + channels
adb shell su -c 'hotspot-region set TR'      # set region to Turkey
adb shell su -c 'hotspot-region set US'      # United States
adb shell su -c 'hotspot-region list'        # common presets
adb shell su -c 'hotspot-region reset'       # drop override (back to CN default)
```

(`hotspot-region` is a thin wrapper for `/data/adb/modules/hotspot-region/region.sh`.)

### From Telegram (statusbot v2.22.0+)

```
/region            # status
/region us         # set region
/region list       # presets
/region off        # drop override
```

## Commands

| Command | Action |
|---|---|
| `status` | desired (saved) + `mOverrideCountryCode` / `mDriverCountryCode` / `mSoftApCountryCode` + supported 2.4G/5G channels |
| `get` | active country code only |
| `set <CC>` | validate `[A-Z]{2}` or `00`, persist to `/data/hotspot-region/region`, apply, report new driver country |
| `apply` | re-apply the saved region (used by `service.sh` on boot) |
| `reset` / `off` | drop the override, revert to the `ro.boot` default |
| `list` | presets: TR, US, CN, DE, GB, JP, `00` (world) |

## Boot behaviour

`service.sh` (late_start):
1. Waits up to ~60s for the WiFi framework to respond.
2. Applies the saved region.
3. Re-assert watcher (default ON, 120s): re-applies if the driver country
   drifts away from the desired value. Disable with
   `HOTSPOT_REGION_WATCH=0` (interval via `HOTSPOT_REGION_WATCH_INTERVAL`).

## Verified RF effect (TR)

Changing the region reliably changes the **driver/SoftAP country code**
(`set TR` → `mDriverCountryCode: TR`, `set US` → `US`) — and on the tested F50 it
**actually changed the operating band**, not just the reported label:

- Under the stock **CN** region the hotspot came up on **5 GHz channel 149
  (5745 MHz)** — part of UNII-3, which is **not permitted under TR/ETSI**.
- After `set TR`, the AP restarted onto **channel 36 (5180 MHz)** — a TR/ETSI-legal
  indoor channel.
- The live `mSafeChannelFrequencyList` under TR contains only
  `5180/5200/5220/5240` (ch 36/40/44/48) on 5 GHz — the US-only channels
  149–165 are **removed** from the safe list once country = TR.

Caveats on the same firmware:
- The static `SupportedChannelListIn5g` *capability* still lists 149–165, but the
  regulatory **safe/operating** list correctly excludes them under TR.
- 2.4 GHz stays at **channels 1–11** under TR (a safe subset of TR's legal 1–13);
  channels 12–13 are not enabled in this firmware's channel table. This is an
  over-restriction, not a violation.

If you need a specific channel that a region should permit but the firmware does
not expose, that limit is in the WiFi firmware, not in this module.

## Dependencies

None beyond a rooted Magisk environment (`su` + `cmd`). No bin-utils required.

## Uninstall

`uninstall.sh` drops the override (`force-country-code disabled`), stops the
service, and removes `/data/hotspot-region`.

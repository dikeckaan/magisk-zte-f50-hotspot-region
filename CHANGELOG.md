# Changelog

## v1.0.0 — 2026-06-12
- Initial release.
- Runtime WiFi regulatory region (country code) control via
  `cmd wifi force-country-code` — no hostapd/vendor/NVRAM/prop edits,
  reversible, zero bootloop risk.
- `region.sh` CLI: `get | set <CC> | status | apply | reset/off | list`.
- Selectable region, default **TR**; presets TR/US/CN/DE/GB/JP/00.
- `system/bin/hotspot-region` wrapper for ergonomic ADB use.
- `service.sh` (late_start): re-applies saved region on boot + optional 120s
  drift watcher (`HOTSPOT_REGION_WATCH`).
- Input validation: rejects anything that is not 2 letters or `00`.
- Pairs with statusbot `/region` (statusbot v2.22.0+).

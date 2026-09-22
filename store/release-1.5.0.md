# JoyProxy Extension 1.5.0

## Highlights

- Browser-only proxy test and apply (no local relay required for HTTP auth).
- New TCP session per test/apply via gateway dial-host (nip.io) so rotating exits match curl without rewriting usernames.
- Separate **Test** and **Set proxy** on Address, API, and JoyProxy tabs; **Restore direct** when a proxy is active.
- Set proxy without exit verification; header shows `host:port`.
- JoyProxy/API UI: wide geo dropdowns, session row layout, interval label cleanup.

## Downloads

| File | Use |
|------|-----|
| `joyproxy-extension-1.5.0.zip` | Chrome Web Store upload |
| `joyproxy-extension-1.5.0-unpacked.zip` | Developer mode: unzip and **Load unpacked** |

# Mac-QuickShare Troubleshooting

## Phone doesn't disappear from the list

- The Send window sweeps the device list every 5 seconds. Bonjour only reports changes, so a phone that hasn't been re-announced for ~12 seconds gets a quick TCP reachability probe (4 s timeout): if it answers it stays listed, if not it's dropped. Phones that are still nearby stay in the list for as long as they advertise; a phone that leaves, turns off Quick Share, or switches to **contacts-only** clears within ~20 seconds.
- Tapping **Send** on a stale row fails immediately with "Device is no longer available" instead of hanging. If a transfer hangs longer than 30 seconds with no reply from the phone, it now fails with "Could not reach the phone" rather than sticking on "Connecting…".

## Phone doesn't see the Mac
1. Both devices must be on the **same Wi-Fi / LAN**. Guest networks and client isolation block discovery.
2. macOS: **System Settings → Privacy & Security → Local Network** — Mac-QuickShare must be allowed. Toggle off/on if it was denied.
3. Menu bar: **Receive Mode: ON** (auto-off may have kicked in — check Preferences).
4. Some Android skins need **Quick Share → Phone visibility → Everyone** or contacts mode.
5. **Restart the phone** if one phone sees the Mac and another doesn't on the same Wi-Fi. A Pixel
   can get its mDNS cache stuck: it keeps the Mac's record (with an absurd ~29 h TTL) but Quick Share
   never lists it. A reboot clears it. This was seen in Nov 2026.
6. Check what the Mac advertises: `dns-sd -B _FC9F5ED42C8A._tcp local`, then
   `dns-sd -L <instance> _FC9F5ED42C8A._tcp local`. The Mac's entry shows `n=` (name) and
   `IPv4=` (its LAN address). If that's there and another phone lists the Mac, the Mac side is fine.
7. If Quick Share has **Share with Apple devices**, turn it off. With it on, some phones leave Wi-Fi
   while the share sheet is open and only find Bluetooth LE receivers, which Mac-QuickShare can't be yet.

## Phone sees the Mac but connect fails
- Confirm the **4-digit PIN** matches on both screens.
- Keep both screens awake; doze can drop the TLS-less TCP session.
- VPNs / firewalls on the Mac can block the inbound port. Allow `Mac-QuickShare` in **Firewall** settings.

## Transfer stalls or is slow
- Large single files stream in 512 KB encrypted chunks — progress resumes after the phone accepts.
- Folders are zipped with `ditto` before sending; the staging zip is deleted after delivery.
- Disk-full on the Mac rejects with `notEnoughSpace` before writing.

## Files land in the wrong folder
- Menu bar → **Preferences…** → Download folder. Bookmarks persist across relaunches.

## Share from Finder
QuickShare registers the `quickshare://send?handoff=` URL. The bundled contractor flow:
1. Select files in Finder → right-click → Services / Quick Action **Send via QuickShare** (Automator action writing the handoff JSON to `$TMPDIR` and opening the URL).
2. The Send window opens with the files prefilled.

A native Finder Share appex is tracked as future work; the handoff path above is the supported route.

## Still stuck
Run `./build.sh --test` (protocol self-test incl. full loopback handshake) and include the output in a bug report.

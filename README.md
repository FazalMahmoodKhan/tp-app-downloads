# TicketPakistan — Android app downloads

**These links always serve the latest build.** Each new build re-publishes under the same
filename, so bookmarking/re-clicking a link always gets the newest APK — the URL never changes.

| App | Download (always latest) |
|---|---|
| **Customer** | https://github.com/FazalMahmoodKhan/tp-app-downloads/releases/latest/download/tp-customer.apk |
| **Staff** (POS · chat · receipts · money) | https://github.com/FazalMahmoodKhan/tp-app-downloads/releases/latest/download/tp-staff.apk |
| **Scanner** (QR boarding) | https://github.com/FazalMahmoodKhan/tp-app-downloads/releases/latest/download/tp-scanner.apk |

## Installing

1. **Uninstall any previous version of that app first** (native code changes between builds, so it's a clean install — not an in-app update).
2. Open the link **on the phone**, download, and install. If Android warns about the source, allow "install from this source".
3. All apps point at the production system and require valid TicketPakistan credentials.

_Current versions: Customer 1.0.1 · Staff 1.0.1 · Scanner 1.0.1. The versions they replaced are kept on the
[same release](https://github.com/FazalMahmoodKhan/tp-app-downloads/releases/tag/apps) as `tp-<app>-1.0.0.apk`._

## Releasing a new build

Run **Actions → Release apps** with the build's expo.dev address and its SHA-256. It checks the file, keeps the
current one under its version number, and moves the fixed link to the new build. If a run stops partway, run it
again with the same values.

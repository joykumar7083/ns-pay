# NS-PAY Flutter

Flutter-based Android payment SMS companion app. Version 1.2.0+3.

## API
- Gateway: `https://getway.nstopup.com`
- Device connect: `POST /api/device-connect`
- Payment SMS sync: `POST /api/add-data`

## Implemented
- Premium white iOS 17 style UI: light grouped background, white rounded
  cards, frosted-glass tab bar and hero panel, iOS blue/green/orange accents,
  Cupertino icons and switches, staggered fade/slide-in animations,
  animated counters, iOS floating pill toasts, and Cupertino confirmation
  dialogs (logout / clear records / stop monitoring).
- App logo (NS PAY SMS REDAR) as the Android launcher icon — CI generates
  mipmap icons (mdpi–xxxhdpi) from `assets/parts/logo.*`.
- Full-screen splash video on launch (with sound, tap/Skip to continue,
  auto-continues when the video ends; `assets/parts/splash.*` decoded in CI).
- Developer profile tab: YUTA 複 with photo, looping video header
  (tap speaker for sound), skills, hobbies, Telegram (@yuta_005) and
  yutadev.cv links.
- Device connection using the original Sketchware request fields.
- Native Android SMS permission request and explicit monitoring toggle.
- Payment SMS filter: requires a TrxID/TxnID marker and a payment-related keyword.
- Transaction ID extraction for local record display.
- Local SQLite queue; records remain pending until the gateway returns JSON `status: 1`.
- **24/7 monitoring without a foreground service or persistent
  notification** (Android 8–14, minSdk 26): the manifest SMS receiver wakes
  the app for each payment SMS even when killed, syncs immediately in the
  background, and a 15-minute inexact alarm retries the pending queue.
  Boot receiver re-arms the alarm; opening the app also syncs.
- **Notification only when a payment SMS arrives** — one alert per payment
  showing sender, amount, TrxID and synced/pending state. No ongoing
  "service on" notification.
- Battery-optimization exemption card/button on the dashboard so the phone
  does not put the app to sleep.
- Recent payment SMS list, sync state, refresh, and clear controls.
- Logout stops monitoring and clears locally stored device credentials.
- GitHub Actions release APK workflow.

## Build
Open **Actions** in this repository and download the `ns-pay-release-apk` artifact from a successful run.

## Important verification notes
Verify SMS permissions, background behavior under the phone manufacturer's battery manager (allow battery-optimization exemption + autostart if the OEM asks), gateway response format, and end-to-end sync before production use. Note: if the user force-stops the app from Settings, Android blocks SMS delivery until the app is opened again — that is an Android platform rule for every app.

SMS access is opt-in. Only payment-like messages matching the TrxID/TxnID filter are stored and transmitted while monitoring is enabled.

# NS-PAY Flutter

Flutter-based Android payment SMS companion app.

## API
- Gateway: `https://getway.nstopup.com`
- Device connect: `POST /api/device-connect`
- Payment SMS sync: `POST /api/add-data`

## Implemented
- Premium light-blue Flutter login and dashboard.
- Device connection using the original Sketchware request fields.
- Native Android SMS permission request and explicit monitoring toggle.
- Payment SMS filter: requires a TrxID/TxnID marker and a payment-related keyword.
- Transaction ID extraction for local record display.
- Local SQLite queue; records remain pending until the gateway returns JSON `status: 1`.
- Foreground monitoring notification and periodic retry of queued messages.
- Recent payment SMS list, sync state, refresh, and clear controls.
- Monitoring preference survives app restarts; boot receiver attempts to resume opted-in monitoring.
- Logout stops monitoring and clears locally stored device credentials.
- GitHub Actions release APK workflow.

## Build
Open **Actions** in this repository and download the `ns-pay-release-apk` artifact from a successful run.

## Important verification notes
This project has passed Flutter analysis and widget tests in CI. The native Android APK build and real-device behavior still need successful CI confirmation and on-device testing. Verify SMS permissions, background behavior under the phone manufacturer's battery manager, gateway response format, and end-to-end sync before production use.

SMS access is opt-in. Only payment-like messages matching the TrxID/TxnID filter are stored and transmitted while monitoring is enabled.

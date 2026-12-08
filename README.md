# NS-PAY Flutter

Premium Flutter client for NS-PAY.

## API base
`https://getway.nstopup.com`

Existing API routes retained from the supplied Sketchware project:
- `POST /api/device-connect`
- `POST /api/add-data` (native SMS sync phase)

## Build
GitHub Actions builds a release APK on pushes to `main` or `flutter-migration`, and on manual dispatch. Download the `ns-pay-release-apk` artifact from the workflow run.

## Migration status
- [x] Flutter app scaffold and premium login/dashboard UI
- [x] Device-connect request migrated to the new gateway domain
- [x] GitHub Actions Android build workflow
- [ ] Native Android SMS receiver, foreground service, boot restart and local queue migration
- [ ] Verify add-data API response contract against the live gateway
- [ ] End-to-end device/SMS testing on Android

The original project uses Android SMS_RECEIVED, a foreground service and SQLite queue. Those platform features must be migrated and tested natively; this initial Flutter commit does not claim that background SMS capture is complete.

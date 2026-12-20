# GymNexus v2

Offline-first, multi-location gym management for Android and iOS, built with Flutter. All data is stored on the phone in SQLite. There is no server.

## Features
- **Dashboard**: this month's collections with % change vs last month, tiles for Active / Overdue / Expiring in 7 days / Check-ins today, a 6-month collections chart, birthday wishes and enquiry follow-ups. Can show one location or all locations.
- **Members**: search by name, phone or GNX ID; filter chips (Active, Expiring, Overdue, Part paid, Frozen, No plan); photos; Excel/CSV import.
- **Add / edit member**: editable joining date (back to 2000), DOB, gender, plan, plan start date, discount, admission fee and amount paid now. The **Save button is always enabled** and pinned at the bottom. Missing or invalid fields show red error text and the form scrolls to them.
- **Member profile**: Call, WhatsApp, membership card; plan progress with Renew / Freeze / Unfreeze / Upgrade / Pay; part payments; PDF receipts; weight and BMI progress; visits this month and streak; move location; deactivate; delete.
- **Dues**: Overdue / Expiring (7/15/30 days) / Part paid / Expired tabs. "Remind all" opens WhatsApp for one member at a time. Per-member WhatsApp / SMS / Call. Excel or CSV export.
- **Check-in**: scan a member's QR card (`GNX:<memberId>:<locationId>`) or search by name. Members whose plan has expired are flagged, with "Collect & renew" or "Allow once". A second check-in within 1 hour is blocked. Shows today's peak hours.
- **Digital membership card** with a QR code, shared as a PNG (choose WhatsApp in the share sheet).
- **Enquiries and trials** (convert to a member in one tap), **Expenses and profit** (donut chart by category), **Reports**, **Trainers and PT packages**, **Plans**, **Locations**, **Broadcast** (WhatsApp to all active / expiring / overdue members or today's birthdays).
- **Settings**: light / dark / system theme; app lock with PIN plus fingerprint or Face ID; hide revenue; message templates (`{name} {plan} {gym} {location} {status} {date} {due}`); daily due-alert notification time; backup and restore.

## Install
### Android
Download `GymNexus-v2.apk` from the latest GitHub Release, open it, and allow "Install unknown apps" when asked. The app id is `com.gymnexus.gymnexus`, so v2 installs **alongside** v1 (`com.gymnexus.app`).

### iOS
CI produces `GymNexus-v2-unsigned.ipa`. Apple only installs signed apps, so you have two options:
- **AltStore / Sideloadly** with your Apple ID. On a free account the app must be re-signed every 7 days.
- **TestFlight / App Store** with a paid Apple Developer account. Sign the build in Xcode or with fastlane.

## Moving data from v1 to v2
1. In **v1**: Settings → **Backup**. Save or share the JSON file (for example to Google Drive or Files).
2. Install v2 and complete the short setup (business name, first location).
3. In **v2**: More → Settings → **Backup & restore** → **Restore from file**, and pick the v1 JSON.
4. Confirm the replace dialog. Members, plans, subscriptions, payments, locations and the reminder template are imported. Member codes (GNX-0001…) are generated for you.

v2 also restores its own backups (`"version": 2`).

## Backups and Google Drive
- **Save backup (choose Google Drive)** writes a full JSON backup and opens the system share sheet, where you can pick Google Drive, email, WhatsApp and so on. **Save to a folder…** opens the system "save file" dialog instead.
- The app also keeps an **automatic daily local copy**, the last 7, in its documents folder.
- There is **no automatic cloud sync**. Backups go to Google Drive only when you choose it in the share sheet. Photos and logos are not included in backups.

## Building
- Flutter 3.50.3 (Dart 3.14). Android uses compileSdk 36, minSdk 24, AGP 9.3.1, Gradle 9.5.0, core library desugaring. iOS deployment target is 15.0.
- `flutter pub get && flutter analyze && flutter test`
- `flutter build apk --release` / `flutter build ios --release --no-codesign`

### Release signing (GitHub secrets)
`android/app/build.gradle.kts` signs with your release key when the `KEYSTORE_FILE` environment variable points to an existing file. Otherwise it falls back to the debug key. In CI, add these repository secrets:

| Secret | Value |
| --- | --- |
| `KEYSTORE_BASE64` | `base64 -w0 release.p12` (PKCS12 keystore) |
| `KEYSTORE_PASSWORD` | keystore password |
| `KEY_ALIAS` | key alias |
| `KEY_PASSWORD` | key password |

Create a keystore with:
`keytool -genkeypair -v -storetype PKCS12 -keystore release.p12 -alias gymnexus -keyalg RSA -keysize 2048 -validity 10000`

Keep the same keystore for every future release, otherwise Android refuses to update the installed app. Never commit `*.p12` or `*.jks` files.

## Project layout
```
lib/
  data/      db.dart (SQLite schema), models.dart, repository.dart (AppState), backup.dart (v1/v2 JSON)
  logic/     calc.dart — pure Dart: status, balance, freeze maths, templates, receipt numbers, CSV import
  services/  notifications, app_lock, share_export (WhatsApp/SMS/exports/backups), receipts (PDF)
  ui/        theme.dart, format.dart, messages.dart, widgets/common.dart, screens/*
test/        unit + widget tests
```

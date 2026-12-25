# DSK AGENCY IT & SECURITY SOLUTION — Digital Cash Bill Application

Cross-platform Flutter billing application (**Android**, **iOS**, and **Web/Laptop**) built for **DSK AGENCY IT & SECURITY SOLUTION** to issue clean, traditional pink-and-white A4 portrait **CASH BILLS**.

## Official Business Details

- **Company Name:** `DSK AGENCY IT & SECURITY SOLUTION`
- **Owner:** `Suresh Kumar.D MA,BED...`
- **Designation:** `Dish TV Distributor`
- **Address:** `105/1G,DSK Agency,Aladi road, PVG palace opposite,Viruthachalam pincode:606001, Tamil Nadu.`
- **Website:** https://dskagency.github.io/dskagency/
- **Phone Number:** `7092660026, 8220031400` (editable in **Business Settings**).
- **Android Application ID:** `com.dskagency.billapp`
- **App Name:** `DSK Agency Billing`
- **Bill Type:** Strictly non-GST cash bill (zero tax lines or GST fields anywhere).

## Official Logo Setup (Required)

To preserve your exact unmodified gold-and-black logo without altering or recreating it:

1. Copy your original DSK Agency logo image file to:
   ```
   assets/images/dsk_logo.png
   ```
   (`.jpg` and `.jpeg` named `dsk_logo.jpg` / `dsk_logo.jpeg` are also automatically detected.)
2. Run `flutter pub get` and rebuild the app. The app header and generated A4 pink cash bill PDF will automatically display your exact original logo.

## Key Features

- **Dashboard:** Big, readable controls, **CREATE NEW CASH BILL** button, today's total, total bills, next bill number, and recent bills.
- **Easy Bill Creation:** Customer name/address, auto bill number, date picker, unlimited work rows, automatic `Qty × Rate` calculation **OR** direct manual amount entry without requiring qty/rate, add/remove rows, live grand total and Indian Rupee amount in words.
- **Digital Owner Signature:** Draw with a finger on mobile (or mouse/touchpad on laptop/web), clear/sign again, save default signature in Settings, or override per bill. Placed cleanly above:
  ```
  For DSK AGENCY IT & SECURITY SOLUTION

  Suresh Kumar.D MA,BED...
  Dish TV Distributor
  Owner Signature
  ```
- **Pink-and-White A4 Portrait PDF:** Traditional printed cash bill borders, pink column headers, balanced filler rows, grand total band, amount in words, owner signature, and clickable website footer. Preview, Print, Save/Download PDF, and Share via WhatsApp or any installed app.
- **Saved Bills:** Search by customer name or bill number, filter (All / Final / Drafts / Pending Sync), edit, duplicate (auto-assigns new bill number and today's date), preview PDF, and delete with confirmation.
- **Two-Phone Cloud Sync (Firebase):** Offline-first SQLite database on mobile (plus browser storage on Web), Cloud Firestore sync between iPhone and Android using the same authorized account, automatic background sync when internet returns, transactional duplicate bill number prevention, and secure Firestore rules.
- **Business Settings:** Edit company name, owner name, designation, address, phone number, website, bill prefix/next number/padding, and default signature.

## Project Structure

```
lib/
├── core/               # Defaults, pink-and-gold theme, INR/date/words formatters
├── domain/             # Pure Dart models (Bill, BillItem, BusinessSettings) & contracts
├── data/               # SQLite/Web local DB, Firebase init, Firestore transactions
├── services/           # Logo loader, bill numbering, pink A4 PDF generator, print/share, sync
└── presentation/       # State providers, reusable widgets, and 6 responsive screens
test/                   # Unit tests for calculations, words, serialization, and PDF output
firestore.rules         # Secure UID-scoped Cloud Firestore rules
firestore.indexes.json  # Composite indexes for bill queries
```

## Documentation

- [FIREBASE_SETUP.md](FIREBASE_SETUP.md) — Connect Firebase Auth & Cloud Firestore for two-phone sync.
- [GITHUB_RELEASE_SETUP.md](GITHUB_RELEASE_SETUP.md) — Automatic GitHub Actions APK build, Release publishing & website download button setup.
- [BUILD_AND_DEPLOY.md](BUILD_AND_DEPLOY.md) — Build Android APK, iOS IPA (on macOS), and Web/Laptop version.
- [TESTING_GUIDE.md](TESTING_GUIDE.md) — Automated and manual verification checklist.

## Quick Start

```bash
flutter create . --platforms=android,ios,web   # Generates Gradle/Xcode wrapper files if needed
flutter pub get
flutter test
flutter run
```

> **Note:** On the machine where these source files were created, Flutter SDK and Android SDK were not installed, so please run the commands above after installing Flutter to compile the APK/Web/IPA. The app runs immediately in **Local Offline Mode** even before you add Firebase credentials.

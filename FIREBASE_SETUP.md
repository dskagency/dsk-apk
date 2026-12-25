# Firebase Setup — Two-Phone Cloud Synchronization

The app works **100% offline** right out of the box using Local Offline Mode. Follow these steps when you are ready to sync bills live between your **iPhone** and your **Android phone**.

## 1. Create a Firebase Project

1. Open the [Firebase Console](https://console.firebase.google.com/).
2. Click **Add project** (e.g., `dsk-agency-billing`).
3. Disable Google Analytics if not needed, then click **Create project**.

## 2. Enable Email/Password Authentication

1. Go to **Build → Authentication → Get started**.
2. Open the **Sign-in method** tab.
3. Enable **Email/Password** and click **Save**.
4. Go to **Users → Add user** and create **one** authorized business account (email + strong password).
   - Sign in with this **same email and password** on both the iPhone and Android phone.

## 3. Create Cloud Firestore Database

1. Go to **Build → Firestore Database → Create database**.
2. Choose **Start in production mode** and pick the closest region (e.g., `asia-south1` Mumbai).
3. Publish the included security rules (`firestore.rules`) via Firebase CLI or paste its contents into the **Rules** tab.

### Firestore Database Structure

All records are strictly isolated under the authenticated business account UID (`users/{uid}`):

```
users/{uid}/
├── settings/
│   └── business                 # Company name, owner, designation, address, phone, website, defaultSignatureBase64
├── counters/
│   └── billing                  # { nextSequence: int, updatedAt: timestamp }
├── bill_numbers/
│   └── {NORMALIZED_BILL_NO}     # { billId: string, billNumber: string } — prevents duplicate bill numbers
└── bills/
    └── {billId}                 # Full bill snapshot, items[], grandTotal, signatureBase64, updatedAt
```

## 4. Connect Flutter App to Firebase

Install FlutterFire CLI and run configuration inside this project directory:

```bash
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
flutterfire configure --out=lib/data/remote/firebase_options.dart
```

Select **Android**, **iOS**, and **Web** when prompted.

Deploy Firestore rules and indexes:

```bash
firebase deploy --only firestore:rules,firestore:indexes
```

## 5. Verify Two-Phone Sync

1. Install the app on both the iPhone and Android phone.
2. Open **Account** tab on both phones and sign in with the same authorized email and password.
3. Create a bill on one phone — it appears automatically on the other phone within seconds.
4. Turn on Airplane Mode, save a draft bill, then turn internet back on — it uploads automatically.
5. Attempting to save two different finalized bills with the same bill number is blocked cleanly by the Firestore transaction in `FirestoreBillSource`.

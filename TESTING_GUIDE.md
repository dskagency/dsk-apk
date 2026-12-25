# Testing Guide — DSK Agency Cash Bill Application

## 1. Automated Tests & Static Analysis

Run from the project root after installing Flutter:

```bash
flutter pub get
flutter analyze
flutter test
```

Included automated test suites:
- `test/bill_calculations_test.dart` — Quantity × Rate, manual direct amount without qty/rate, mixed grand total, official DSK defaults, empty default phone, and non-duplicate next bill numbering.
- `test/amount_in_words_test.dart` — Zero, whole rupees, Indian Lakh/Crore grouping, and paise.
- `test/bill_model_test.dart` — Serialization round-trip and strict assertion that zero GST/tax fields exist.
- `test/pdf_generator_test.dart` — Verifies valid `%PDF` A4 cash bill generation.

## 2. Manual Daily-Use Verification Checklist

### Branding & GST-Free Compliance
- [ ] Unmodified gold-and-black DSK Agency logo appears in app header, Settings, and generated A4 PDF (after placing `assets/images/dsk_logo.png`).
- [ ] Company name reads `DSK AGENCY IT & SECURITY SOLUTION`.
- [ ] Owner name reads exactly `Suresh Kumar.D MA,BED...`.
- [ ] Designation reads `Dish TV Distributor`.
- [ ] Website reads `https://dskagency.github.io/dskagency/` in the bill footer.
- [ ] Phone number is blank by default and appears on new bills only after saving it in Settings.
- [ ] **Zero** mentions of GST, CGST, SGST, IGST, GSTIN, tax percentage, or tax breakdown appear anywhere.

### Bill Creation & Calculations
- [ ] Auto-generated bill number increments cleanly (`DSK-001`, `DSK-002`, ...).
- [ ] Adding multiple work rows calculates `Qty × Rate` automatically.
- [ ] Toggling **Enter Amount Directly** accepts an amount without requiring quantity or rate.
- [ ] Removing rows updates the grand total and amount in words immediately.
- [ ] Saving a bill offline succeeds and marks status as Pending Sync / Draft.

### Digital Signature
- [ ] Finger/stylus drawing works smoothly inside the signature pad.
- [ ] **Clear / Re-sign** clears the canvas cleanly.
- [ ] Saved signature appears on PDF right above:
  - `For DSK AGENCY IT & SECURITY SOLUTION`
  - `Suresh Kumar.D MA,BED...`
  - `Dish TV Distributor`
  - `Owner Signature`

### PDF Preview, Print & Share
- [ ] Pink-and-white A4 portrait layout prints cleanly on 1 page without clipping.
- [ ] **Print** opens the native print dialog.
- [ ] **Save PDF** saves/downloads the file.
- [ ] **Share / WhatsApp** opens the share sheet with the attached PDF and summary text.

### Saved Bills & Two-Phone Sync
- [ ] Search filters by customer name and by bill number.
- [ ] Editing a bill updates totals and keeps history intact.
- [ ] Duplicating a bill copies line items onto a new bill number and today's date.
- [ ] Deleting a bill asks for confirmation before removing.
- [ ] With Firebase configured and same account signed in on iPhone + Android, bills sync automatically and duplicate bill numbers are blocked.

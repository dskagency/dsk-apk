/// Official default business information for DSK AGENCY IT & SECURITY SOLUTION.
class AppDefaults {
  AppDefaults._();

  static const String appTitle = 'DSK Agency Billing';
  static const String companyName = 'DSK AGENCY IT & SECURITY SOLUTION';
  static const String companyShortName = 'DSK AGENCY';
  static const String ownerName = 'Suresh Kumar.D MA,BED...';
  static const String designation = 'Dish TV Distributor';
  static const String address =
      '105/1G,DSK Agency,Aladi road, PVG palace opposite,Viruthachalam pincode:606001, Tamil Nadu.';
  static const String website = 'https://dskagency.github.io/dskagency/';
  static const String phone = '7092660026, 8220031400';
  static const String gstin = '33IPZPS9238Q1A0';

  static const String billHeading = 'CASH BILL';
  static const String defaultBillPrefix = 'DSK';
  static const int defaultNextBillNumber = 1;
  static const int defaultBillNumberPadding = 3;

  static const String signatureHeader =
      'For DSK AGENCY IT & SECURITY SOLUTION';
  static const String signatureLabel = 'Owner Signature';

  static const List<String> logoAssetCandidates = <String>[
    'assets/images/dsk_logo.png',
    'assets/images/dsk_logo.jpg',
    'assets/images/dsk_logo.jpeg',
  ];

  static const List<String> ownerPhotoAssetCandidates = <String>[
    'assets/images/owner_photo.jpg',
    'assets/images/owner_photo.png',
    'assets/images/owner_photo.jpeg',
  ];

  static const List<double> standardGstRates = <double>[0, 5, 12, 18, 28];
  static const List<String> gstClassifications = <String>[
    'Taxable',
    'Exempt',
    'Nil Rated',
    'Non-GST',
  ];
}

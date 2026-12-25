import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:dsk_bill_app/app.dart';
import 'package:dsk_bill_app/data/remote/firebase_service.dart';
import 'package:dsk_bill_app/presentation/state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Safely initializes Firebase when credentials exist, or continues cleanly
  // in Local Offline Mode before Firebase is configured.
  await FirebaseService.initialize();

  final appState = AppState();
  await appState.initialize();

  runApp(
    ChangeNotifierProvider<AppState>.value(
      value: appState,
      child: const DskBillApp(),
    ),
  );
}

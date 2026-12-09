import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:agroplan/app.dart';
import 'package:agroplan/data/services/fcm_service.dart';
import 'package:agroplan/firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FirebaseOptions? firebaseOptions;
  try {
    firebaseOptions = DefaultFirebaseOptions.currentPlatform;
  } on UnsupportedError catch (e) {
    debugPrint('ℹ️ Firebase dilewati pada platform ini: $e');
  }

  if (firebaseOptions != null) {
    await FcmService.init(options: firebaseOptions);
  }
  runApp(const AgroPlanApp());
}

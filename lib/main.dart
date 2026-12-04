import 'package:flutter/material.dart';
import 'package:agroplan/app.dart';
import 'package:agroplan/data/services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.init();
  runApp(const AgroPlanApp());
}

import 'package:flutter/material.dart';
import 'package:trading_app/app.dart';
import 'package:trading_app/core/storage/local_storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await LocalStorageService.create();
  runApp(TradingApp(storage: storage));
}

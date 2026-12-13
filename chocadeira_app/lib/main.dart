import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'app/app.dart';
import 'core/services/firebase_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Força orientação portrait
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Configura a status bar para transparente (visual imersivo)
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  // Inicializa formatação de datas em pt_BR
  await initializeDateFormatting('pt_BR', null);

  // Inicializa Firebase Core (requer google-services.json em android/app/)
  try {
    await Firebase.initializeApp();
    // Inicializa o serviço de banco de dados (ativa streams reais)
    await FirebaseService.instance.initialize();
  } catch (e) {
    // Sem Firebase configurado: app funciona com dados mock
    debugPrint('Firebase não configurado, usando dados mock: $e');
  }

  runApp(const ChocadeiraApp());
}

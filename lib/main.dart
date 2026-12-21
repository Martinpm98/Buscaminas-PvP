import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app_services.dart';
import 'app/theme.dart';
import 'ui/screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializa Firebase si ya existe android/app/google-services.json.
  // Si aún no se configura, el juego sigue funcionando en Solitario, IA y Local Offline.
  try {
    await Firebase.initializeApp();
  } catch (_) {}

  final services = AppServices.create();
  await services.init();

  runApp(BuscaminasPvpApp(services: services));
}

class BuscaminasPvpApp extends StatelessWidget {
  final AppServices services;

  const BuscaminasPvpApp({super.key, required this.services});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Buscaminas PvP',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: HomeScreen(services: services),
    );
  }
}

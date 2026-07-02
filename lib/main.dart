import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Importamos solo la pantalla de inicio de sesión
import 'screens/login_screen.dart';

const supabaseUrl = 'https://ssvcfcuauqzcrsderukl.supabase.co';
const supabaseKey = 'sb_publishable_yfnCzkAm-4NrqSxE22uUbg_BcmO6VlL';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializamos Supabase con la llave pública
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);

  runApp(const PortalPTLApp());
}

// Variable global para usar Supabase en cualquier pantalla
final supabase = Supabase.instance.client;

class PortalPTLApp extends StatelessWidget {
  const PortalPTLApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Portal PTL',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0D47A1)),
        useMaterial3: true,
        fontFamily: 'Roboto', // Manteniendo la fuente que tenías en tu diseño original
      ),
      home: const LoginScreen(),
    );
  }
}
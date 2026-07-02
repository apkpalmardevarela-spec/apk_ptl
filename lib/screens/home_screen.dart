import 'package:flutter/material.dart';
import 'dart:math';
import 'login_screen.dart';
import 'inspeccion_ptl_screen.dart';
import 'resultado_ptl_screen.dart';
import 'resultado_5s_screen.dart';
import 'crece_y_aprende_screen.dart'; // <-- NUEVA IMPORTACIÓN DEL JUEGO

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic>? datosEmpleado;

  const HomeScreen({super.key, this.datosEmpleado});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _mensajeMotivacional = "Hoy es un gran día para dar lo mejor de ti.\n¡Vamos con toda!";

  final List<String> _mensajes = [
    "¡El éxito es la suma de pequeños esfuerzos\nrepetidos día tras día!",
    "Tu dedicación y esfuerzo marcan\nla diferencia en nuestra operación hoy.",
    "La calidad de tu trabajo es el reflejo\nde tu excelencia.",
    "Hoy es un gran día para dar lo mejor de ti.\n¡Vamos con toda!",
    "Los grandes logros nacen de\npersonas comprometidas como tú."
  ];

  @override
  void initState() {
    super.initState();
    _mensajeMotivacional = _mensajes[Random().nextInt(_mensajes.length)];
  }

  @override
  Widget build(BuildContext context) {
    final String nombreEmpleado = (widget.datosEmpleado?['nombre'] ?? 'USUARIO').toString().toUpperCase();

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('Panel de Control', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.black87)),
        centerTitle: true,
        backgroundColor: const Color(0xFFF8F9FA),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      drawer: CustomDrawer(nombreEmpleado: nombreEmpleado),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF0D47A1), width: 3.5),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 20, offset: const Offset(0, 10))],
                  ),
                  child: const Icon(Icons.person_rounded, size: 90, color: Color(0xFF0B4A99)),
                ),
                const SizedBox(height: 25),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 14),
                  decoration: BoxDecoration(
                      color: const Color(0xFF333333),
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 5))]
                  ),
                  child: Text(nombreEmpleado, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.8)),
                ),
                const SizedBox(height: 30),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 25),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 25),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 15, offset: const Offset(0, 5))]
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.check_circle, color: Color(0xFF4CAF50), size: 36),
                        const SizedBox(height: 12),
                        Text(
                          _mensajeMotivacional,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 15, fontStyle: FontStyle.italic, color: Color(0xFF37474F), fontWeight: FontWeight.w600, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CustomDrawer extends StatelessWidget {
  final String nombreEmpleado;

  const CustomDrawer({super.key, required this.nombreEmpleado});

  @override
  Widget build(BuildContext context) {
    const Color colorAzulOscuro = Color(0xFF0B4A99);
    final Map<String, dynamic> datosEmpleadoDummy = {'nombre': nombreEmpleado};

    return Drawer(
      backgroundColor: Colors.white,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 70, bottom: 35),
            decoration: const BoxDecoration(color: colorAzulOscuro, borderRadius: BorderRadius.only(bottomRight: Radius.circular(60))),
            child: Column(
              children: [
                Container(
                  width: 90, height: 90,
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                  child: const Icon(Icons.person, size: 55, color: Colors.white),
                ),
                const SizedBox(height: 15),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(nombreEmpleado, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: 15),
              children: [
                _buildMenuSection(
                    context, titulo: 'OPERACIÓN', icono: Icons.factory_outlined, color: colorAzulOscuro,
                    opciones: [
                      _buildSubMenuItem(
                        context,
                        'Inspección PTL',
                        Icons.playlist_add_check_rounded,
                        pantallaDestino: InspeccionPtlScreen(datosEmpleado: datosEmpleadoDummy),
                      ),
                      _buildSubMenuItem(
                        context,
                        'Resultado PTL',
                        Icons.analytics_outlined,
                        pantallaDestino: ResultadoPtlScreen(datosEmpleado: datosEmpleadoDummy),
                      ),
                    ]
                ),
                _buildMenuSection(
                    context, titulo: 'GESTIÓN', icono: Icons.manage_accounts_outlined, color: colorAzulOscuro,
                    opciones: [
                      _buildSubMenuItem(
                        context,
                        'Resultado 5S',
                        Icons.fact_check_outlined,
                        pantallaDestino: Resultado5SScreen(datosEmpleado: datosEmpleadoDummy),
                      ),
                      // ✨ ENLAZADO DE FORMA REAL AL JUEGO CRECE Y APRENDE
                      _buildSubMenuItem(
                        context,
                        'Crece y Aprende',
                        Icons.school_outlined,
                        pantallaDestino: CreceYAprendeScreen(datosEmpleado: datosEmpleadoDummy),
                      ),
                    ]
                ),
                const SizedBox(height: 15),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 25),
                  leading: const Icon(Icons.exit_to_app_rounded, color: Color(0xFFD32F2F), size: 24),
                  title: const Text('Cerrar Sesión', style: TextStyle(color: Color(0xFFD32F2F), fontWeight: FontWeight.bold, fontSize: 14)),
                  onTap: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const LoginScreen())),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuSection(BuildContext context, {required String titulo, required IconData icono, required Color color, required List<Widget> opciones}) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 25),
        leading: Icon(icono, color: color, size: 24),
        title: Text(titulo, style: TextStyle(fontWeight: FontWeight.w900, color: color, fontSize: 14, letterSpacing: 0.5)),
        iconColor: color,
        collapsedIconColor: color,
        children: opciones,
      ),
    );
  }

  Widget _buildSubMenuItem(BuildContext context, String titulo, IconData iconoSecundario, {Widget? pantallaDestino}) {
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 45, right: 20),
      leading: Icon(iconoSecundario, color: const Color(0xFF78909C), size: 20),
      title: Text(titulo, style: const TextStyle(fontSize: 13, color: Color(0xFF455A64), fontWeight: FontWeight.w600)),
      onTap: () {
        Navigator.pop(context);

        if (pantallaDestino != null) {
          Navigator.push(context, MaterialPageRoute(builder: (context) => pantallaDestino));
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('El módulo "$titulo" está en construcción 🚧'), backgroundColor: Colors.orange.shade800),
          );
        }
      },
    );
  }
}
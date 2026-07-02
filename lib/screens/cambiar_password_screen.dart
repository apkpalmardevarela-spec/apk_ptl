import 'package:flutter/material.dart';

class CambiarPasswordScreen extends StatelessWidget {
  final Map<String, dynamic>? datosEmpleado;

  const CambiarPasswordScreen({super.key, this.datosEmpleado});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('Cambiar Contraseña', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white)),
        backgroundColor: const Color(0xFF0D47A1),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.engineering_rounded, size: 120, color: Colors.orange.shade600),
              const SizedBox(height: 25),
              const Text('¡EN CONSTRUCCIÓN!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF333333), letterSpacing: 1.2)),
              const SizedBox(height: 15),
              Text(
                'Estamos trabajando duro en el módulo de\n"Cambiar Contraseña".\n\n¡Pronto estará disponible!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.grey.shade700, height: 1.5, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 40),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Volver al Inicio'),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D47A1), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              )
            ],
          ),
        ),
      ),
    );
  }
}
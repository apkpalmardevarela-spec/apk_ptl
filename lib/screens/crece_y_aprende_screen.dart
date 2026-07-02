import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CreceYAprendeScreen extends StatefulWidget {
  final Map<String, dynamic> datosEmpleado;

  const CreceYAprendeScreen({super.key, required this.datosEmpleado});

  @override
  State<CreceYAprendeScreen> createState() => _CreceYAprendeScreenState();
}

class _CreceYAprendeScreenState extends State<CreceYAprendeScreen> {
  // Base de datos de preguntas
  List<Map<String, dynamic>> _todasLasPreguntas = [];
  Map<int, List<Map<String, dynamic>>> _preguntasPorNivel = {};
  List<Map<String, dynamic>> _caminoJuego = [];

  // Estado del juego
  int _indiceActual = 0;
  bool _isLoading = true;
  bool _mostrarEscalera = false;

  // Comodines
  bool _usado5050 = false;
  bool _usadoCambio = false;
  bool _usadoPublico = false;
  List<String> _opcionesOcultas = [];

  // Animaciones
  String? _letraSeleccionada;
  bool _mostrandoResultado = false;

  // Escalera de premios extendida para soportar 20 o más preguntas
  final List<String> _valoresPremios = [
    '100', '250', '500', '750', '1.000', '1.500', '2.500', '5.000',
    '10.000', '15.000', '20.000', '30.000', '50.000', '100.000', '250.000',
    '500.000', '1.000.000', '2.500.000', '5.000.000', '10.000.000', '50.000.000'
  ];

  @override
  void initState() {
    super.initState();
    _cargarPreguntasDesdeSupabase();
  }

  Future<void> _cargarPreguntasDesdeSupabase() async {
    try {
      final data = await Supabase.instance.client.from('people_juego').select();

      // Limpiamos y agrupamos por nivel
      List<Map<String, dynamic>> validas = List<Map<String, dynamic>>.from(data).where((q) {
        return q['Pregunta'] != null && q['Respuesta Correcta (Letra)'] != null && q['Nivel'] != null;
      }).toList();

      for (var p in validas) {
        int nivel = int.tryParse(p['Nivel'].toString()) ?? 1;
        _preguntasPorNivel.putIfAbsent(nivel, () => []).add(p);
      }

      _todasLasPreguntas = validas;
      _iniciarNuevaPartida();

    } catch (e) {
      debugPrint('Error al cargar preguntas: $e');
      setState(() => _isLoading = false);
    }
  }

  void _iniciarNuevaPartida() {
    if (_preguntasPorNivel.isEmpty) {
      setState(() => _isLoading = false);
      return;
    }

    _caminoJuego = [];
    List<int> nivelesDisponibles = _preguntasPorNivel.keys.toList()..sort();

    // Recorremos cada nivel disponible (1, 2, 3, etc.)
    for (int nivel in nivelesDisponibles) {
      List<Map<String, dynamic>> preguntasDelNivel = List.from(_preguntasPorNivel[nivel]!);
      preguntasDelNivel.shuffle();
      _caminoJuego.addAll(preguntasDelNivel);
    }

    setState(() {
      _indiceActual = 0;
      _usado5050 = false;
      _usadoCambio = false;
      _usadoPublico = false;
      _opcionesOcultas.clear();
      _letraSeleccionada = null;
      _mostrandoResultado = false;
      _mostrarEscalera = false;
      _isLoading = false;
    });
  }

  // ==========================================
  // LÓGICA DE COMODINES
  // ==========================================
  void _usar5050() {
    if (_usado5050 || _mostrandoResultado || _caminoJuego.isEmpty) return;

    final preguntaActual = _caminoJuego[_indiceActual];
    final correcta = preguntaActual['Respuesta Correcta (Letra)'].toString().trim().toUpperCase();

    List<String> letras = ['A', 'B', 'C', 'D'];
    letras.remove(correcta);
    letras.shuffle();

    setState(() {
      _usado5050 = true;
      _opcionesOcultas = [letras[0], letras[1]];
    });
  }

  void _usarCambioPregunta() {
    if (_usadoCambio || _mostrandoResultado || _caminoJuego.isEmpty) return;

    setState(() {
      _usadoCambio = true;
      _opcionesOcultas.clear();

      if (_indiceActual < _caminoJuego.length - 1) {
        int preguntasRestantes = _caminoJuego.length - 1 - _indiceActual;
        int indiceAleatorioFuturo = _indiceActual + 1 + Random().nextInt(preguntasRestantes);

        var temp = _caminoJuego[_indiceActual];
        _caminoJuego[_indiceActual] = _caminoJuego[indiceAleatorioFuturo];
        _caminoJuego[indiceAleatorioFuturo] = temp;
      }
    });
  }

  void _usarAyudaPublico() {
    if (_usadoPublico || _mostrandoResultado || _caminoJuego.isEmpty) return;

    setState(() => _usadoPublico = true);

    final preguntaActual = _caminoJuego[_indiceActual];
    final correcta = preguntaActual['Respuesta Correcta (Letra)'].toString().trim().toUpperCase();

    final random = Random();
    int porcentajeCorrecta = 45 + random.nextInt(35);
    int restante = 100 - porcentajeCorrecta;

    Map<String, int> resultados = {'A': 0, 'B': 0, 'C': 0, 'D': 0};
    resultados[correcta] = porcentajeCorrecta;

    List<String> incorrectas = ['A', 'B', 'C', 'D']..remove(correcta);
    incorrectas.removeWhere((letra) => _opcionesOcultas.contains(letra));

    for (int i = 0; i < incorrectas.length; i++) {
      if (i == incorrectas.length - 1) {
        resultados[incorrectas[i]] = restante;
      } else {
        int porc = random.nextInt(restante);
        resultados[incorrectas[i]] = porc;
        restante -= porc;
      }
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: Color(0xFF38BDF8), width: 1.5)),
        title: const Column(
          children: [
            Icon(Icons.groups_rounded, color: Color(0xFF38BDF8), size: 40),
            SizedBox(height: 10),
            Text('LA AUDIENCIA VOTA', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: ['A', 'B', 'C', 'D'].map((letra) {
            if (_opcionesOcultas.contains(letra)) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 10.0),
              child: Row(
                children: [
                  Text('$letra', style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.w900, fontSize: 20)),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Stack(
                      children: [
                        Container(
                          height: 18,
                          decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(10)),
                        ),
                        FractionallySizedBox(
                          widthFactor: resultados[letra]! / 100,
                          child: Container(
                            height: 18,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFF38BDF8), Color(0xFF2563EB)]),
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [BoxShadow(color: const Color(0xFF38BDF8).withOpacity(0.5), blurRadius: 8)],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 15),
                  SizedBox(
                    width: 45,
                    child: Text('${resultados[letra]}%', textAlign: TextAlign.right, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
        actions: [
          Center(
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('CERRAR', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
            ),
          )
        ],
      ),
    );
  }

  // ==========================================
  // LÓGICA DE RESPUESTAS Y ANIMACIONES (TIEMPOS ACELERADOS 🚀)
  // ==========================================
  void _seleccionarRespuesta(String letra) async {
    if (_mostrandoResultado || _opcionesOcultas.contains(letra)) return;

    setState(() {
      _letraSeleccionada = letra;
      _mostrandoResultado = true;
    });

    // ⚡ Suspenso reducido (1 segundo)
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;

    final preguntaActual = _caminoJuego[_indiceActual];
    final correcta = preguntaActual['Respuesta Correcta (Letra)'].toString().trim().toUpperCase();

    if (letra == correcta) {
      // ⚡ Tiempo mostrando que fue correcta (0.4 segundos)
      await Future.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;

      if (_indiceActual < _caminoJuego.length - 1) {
        setState(() {
          _mostrarEscalera = true;
          _indiceActual++;
        });

        // ⚡ Tiempo mostrando la escalera de puntos (1.2 segundos)
        await Future.delayed(const Duration(milliseconds: 1200));
        if (!mounted) return;

        setState(() {
          _mostrarEscalera = false;
          _letraSeleccionada = null;
          _mostrandoResultado = false;
          _opcionesOcultas.clear();
        });
      } else {
        _mostrarPantallaFinal(victoria: true);
      }
    } else {
      // ⚡ Tiempo mostrando que fue incorrecta antes de la pantalla final (0.8 segundos)
      await Future.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;
      _mostrarPantallaFinal(victoria: false);
    }
  }

  void _mostrarPantallaFinal({bool victoria = false}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: victoria ? Colors.greenAccent : Colors.redAccent, width: 2)
        ),
        title: Text(
          victoria ? '¡MÁXIMO NIVEL!' : '¡RESPUESTA INCORRECTA!',
          textAlign: TextAlign.center,
          style: TextStyle(color: victoria ? Colors.greenAccent : Colors.redAccent, fontWeight: FontWeight.w900, fontSize: 24, letterSpacing: 1.2),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (victoria ? Colors.greenAccent : Colors.redAccent).withOpacity(0.1),
                boxShadow: [BoxShadow(color: (victoria ? Colors.greenAccent : Colors.redAccent).withOpacity(0.2), blurRadius: 20)],
              ),
              child: Icon(victoria ? Icons.emoji_events_rounded : Icons.cancel_rounded, size: 80, color: victoria ? Colors.greenAccent : Colors.redAccent),
            ),
            const SizedBox(height: 25),
            Text(
              victoria
                  ? '¡Felicidades! Has demostrado un conocimiento excepcional y completado todos los niveles.'
                  : 'El aprendizaje es un proceso. Revisa lo que fallaste y vuelve a intentarlo con más fuerza.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 16, height: 1.5),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: victoria ? Colors.greenAccent.shade700 : Colors.amber.shade600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                elevation: 10,
                shadowColor: (victoria ? Colors.greenAccent : Colors.amber).withOpacity(0.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              ),
              onPressed: () {
                Navigator.pop(context);
                if (victoria) {
                  Navigator.pop(context);
                } else {
                  _iniciarNuevaPartida();
                }
              },
              child: Text(victoria ? 'VOLVER AL MENÚ' : 'INTENTAR DE NUEVO', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 1.2)),
            ),
          )
        ],
      ),
    );
  }

  // Helper para limpiar los caracteres extraños ()
  String _limpiarTexto(String texto) {
    return texto.replaceAll('\uFFFD', '').trim();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(backgroundColor: Color(0xFF020617), body: Center(child: CircularProgressIndicator(color: Colors.amber)));
    }

    if (_caminoJuego.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF020617),
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
        body: const Center(child: Text('No hay preguntas disponibles.', style: TextStyle(color: Colors.white, fontSize: 18))),
      );
    }

    if (_mostrarEscalera) {
      return _buildEscaleraDePremios();
    }

    final preguntaActual = _caminoJuego[_indiceActual];
    // Limpiamos de inmediato los textos de las opciones
    final Map<String, String> opciones = {
      'A': _limpiarTexto(preguntaActual['Opcion A']?.toString() ?? ''),
      'B': _limpiarTexto(preguntaActual['Opcion B']?.toString() ?? ''),
      'C': _limpiarTexto(preguntaActual['Opcion C']?.toString() ?? ''),
      'D': _limpiarTexto(preguntaActual['Opcion D']?.toString() ?? ''),
    };

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            colors: [Color(0xFF1E3A8A), Color(0xFF020617)],
            radius: 1.2,
            center: Alignment(0, -0.3),
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // HEADER
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
                        onPressed: () => Navigator.pop(context)
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withOpacity(0.2)),
                      ),
                      child: Text(
                          'PREGUNTA ${_indiceActual + 1} DE ${_caminoJuego.length}',
                          style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 1.5)
                      ),
                    ),
                    const SizedBox(width: 48), // Balance visual
                  ],
                ),
              ),

              // COMODINES
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _ComodinOvalado(icono: Icons.star_half_rounded, texto: '50:50', usado: _usado5050, onTap: _usar5050),
                    _ComodinOvalado(icono: Icons.groups_rounded, texto: 'Público', usado: _usadoPublico, onTap: _usarAyudaPublico),
                    _ComodinOvalado(icono: Icons.sync_rounded, texto: 'Cambio', usado: _usadoCambio, onTap: _usarCambioPregunta),
                  ],
                ),
              ),

              const Spacer(),

              // CAJA DE PREGUNTA
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 35),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [const Color(0xFF1E293B).withOpacity(0.9), const Color(0xFF0F172A).withOpacity(0.9)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.amber.withOpacity(0.5), width: 1.5),
                    boxShadow: [
                      BoxShadow(color: Colors.amber.withOpacity(0.15), blurRadius: 20, spreadRadius: 2),
                      BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 10, offset: const Offset(0, 10)),
                    ],
                  ),
                  child: Column(
                    children: [
                      Text(
                        'POR ${_valoresPremios[min(_indiceActual, _valoresPremios.length - 1)]} PUNTOS',
                        style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 12),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        _limpiarTexto(preguntaActual['Pregunta'].toString()),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ),

              const Spacer(),

              // OPCIONES DE RESPUESTA
              Padding(
                padding: const EdgeInsets.only(left: 20, right: 20, bottom: 30),
                child: Column(
                  children: opciones.entries.map((entry) {
                    return _OpcionBtn(
                      letra: entry.key,
                      texto: entry.value,
                      oculto: _opcionesOcultas.contains(entry.key),
                      seleccionada: _letraSeleccionada == entry.key,
                      mostrandoResultado: _mostrandoResultado,
                      esCorrecta: preguntaActual['Respuesta Correcta (Letra)'].toString().trim().toUpperCase() == entry.key,
                      onTap: () => _seleccionarRespuesta(entry.key),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // WIDGET: ESCALERA DE PREMIOS ANIMADA
  // ==========================================
  Widget _buildEscaleraDePremios() {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF020617), Color(0xFF1E3A8A), Color(0xFF020617)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('¡CORRECTO!', style: TextStyle(color: Colors.greenAccent, fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 4, shadows: [Shadow(color: Colors.green, blurRadius: 15)])),
              ),

              Expanded(
                child: ListView.builder(
                  reverse: true,
                  physics: const BouncingScrollPhysics(),
                  itemCount: _caminoJuego.length,
                  itemBuilder: (context, index) {
                    int indiceReal = index;
                    int nivelVisual = indiceReal + 1;

                    bool esNivelActual = indiceReal == _indiceActual;
                    bool yaPasado = indiceReal < _indiceActual;

                    String premio = _valoresPremios[min(indiceReal, _valoresPremios.length - 1)];

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: EdgeInsets.symmetric(horizontal: esNivelActual ? 20 : 40, vertical: esNivelActual ? 8 : 4),
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                      decoration: BoxDecoration(
                        gradient: esNivelActual
                            ? const LinearGradient(colors: [Colors.orange, Colors.deepOrange])
                            : SolidColor(Colors.transparent),
                        color: yaPasado ? Colors.white.withOpacity(0.05) : Colors.transparent,
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                            color: esNivelActual ? Colors.white : (yaPasado ? Colors.white24 : Colors.transparent),
                            width: esNivelActual ? 2 : 1
                        ),
                        boxShadow: esNivelActual ? [BoxShadow(color: Colors.orange.withOpacity(0.5), blurRadius: 15, spreadRadius: 2)] : [],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              if (esNivelActual) const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 24),
                              if (esNivelActual) const SizedBox(width: 8),
                              Text(
                                nivelVisual.toString(),
                                style: TextStyle(
                                  color: yaPasado ? Colors.amber.shade700 : (esNivelActual ? Colors.white : Colors.amber),
                                  fontSize: esNivelActual ? 22 : 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '$premio Pts',
                            style: TextStyle(
                                color: yaPasado ? Colors.white54 : Colors.white,
                                fontSize: esNivelActual ? 24 : 18,
                                fontWeight: esNivelActual ? FontWeight.w900 : FontWeight.bold,
                                letterSpacing: 1.2
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// WIDGET: COMODÍN OVALADO (Estilo Neón)
// ==========================================
class _ComodinOvalado extends StatelessWidget {
  final IconData icono;
  final String texto;
  final bool usado;
  final VoidCallback onTap;

  const _ComodinOvalado({required this.icono, required this.texto, required this.usado, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: usado ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: 85,
        height: 55,
        decoration: BoxDecoration(
          gradient: usado ? null : const LinearGradient(colors: [Color(0xFF1E293B), Color(0xFF0F172A)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          color: usado ? Colors.white.withOpacity(0.05) : null,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: usado ? Colors.white24 : const Color(0xFF38BDF8), width: 1.5),
          boxShadow: usado ? [] : [BoxShadow(color: const Color(0xFF38BDF8).withOpacity(0.4), blurRadius: 12, spreadRadius: 1)],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icono, color: usado ? Colors.white30 : Colors.white, size: 22),
            const SizedBox(height: 2),
            Text(texto, style: TextStyle(color: usado ? Colors.white30 : Colors.white, fontWeight: FontWeight.bold, fontSize: 10, letterSpacing: 1)),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// WIDGET: BOTÓN DE OPCIÓN (A, B, C, D) PREMIUM
// ==========================================
class _OpcionBtn extends StatelessWidget {
  final String letra;
  final String texto;
  final bool oculto;
  final bool seleccionada;
  final bool mostrandoResultado;
  final bool esCorrecta;
  final VoidCallback onTap;

  const _OpcionBtn({
    required this.letra, required this.texto, required this.oculto,
    required this.seleccionada, required this.mostrandoResultado,
    required this.esCorrecta, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (oculto) return const SizedBox(height: 70, width: double.infinity);

    // Colores por defecto (Estado Normal)
    List<Color> gradiente = [const Color(0xFF1E293B), const Color(0xFF0F172A)];
    Color borderColor = Colors.amber.withOpacity(0.6);
    Color textColor = Colors.white;
    Color letraColor = Colors.amber;
    List<BoxShadow> sombras = [];

    if (seleccionada) {
      gradiente = [Colors.orange.shade700, Colors.orange.shade900];
      borderColor = Colors.white;
      textColor = Colors.white;
      letraColor = Colors.white;
      sombras = [BoxShadow(color: Colors.orange.withOpacity(0.6), blurRadius: 15, spreadRadius: 1)];
    }

    if (mostrandoResultado) {
      if (esCorrecta) {
        gradiente = [Colors.green.shade600, Colors.green.shade800];
        borderColor = Colors.greenAccent;
        textColor = Colors.white;
        letraColor = Colors.white;
        sombras = [BoxShadow(color: Colors.greenAccent.withOpacity(0.6), blurRadius: 15, spreadRadius: 2)];
      } else if (seleccionada && !esCorrecta) {
        gradiente = [Colors.red.shade700, Colors.red.shade900];
        borderColor = Colors.redAccent;
        textColor = Colors.white;
        letraColor = Colors.white;
        sombras = [BoxShadow(color: Colors.redAccent.withOpacity(0.6), blurRadius: 15, spreadRadius: 1)];
      }
    }

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: gradiente, begin: Alignment.centerLeft, end: Alignment.centerRight),
          borderRadius: BorderRadius.circular(35),
          border: Border.all(color: borderColor, width: 2),
          boxShadow: sombras,
        ),
        child: Row(
          children: [
            Text('$letra:', style: TextStyle(color: letraColor, fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(width: 16),
            Expanded(child: Text(texto, style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600))),
          ],
        ),
      ),
    );
  }
}

// Helper class for Gradient Solid Color fallback
class SolidColor extends LinearGradient {
  SolidColor(Color color) : super(colors: [color, color]);
}
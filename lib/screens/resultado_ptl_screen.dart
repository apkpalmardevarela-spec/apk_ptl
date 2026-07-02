import 'package:flutter/material.dart';
import '../main.dart';

class ResultadoPtlScreen extends StatefulWidget {
  final Map<String, dynamic>? datosEmpleado;

  const ResultadoPtlScreen({super.key, this.datosEmpleado});

  @override
  State<ResultadoPtlScreen> createState() => _ResultadoPtlScreenState();
}

class _ResultadoPtlScreenState extends State<ResultadoPtlScreen> {
  // Filtro Único de Fecha
  DateTime _fechaFiltro = DateTime.now();
  String _selectedArea = 'TODOS';
  String _selectedTipo = 'TODOS';

  bool _isLoading = true;

  // Listas de datos crudos
  List<String> _listaAreas = ['TODOS'];
  List<Map<String, dynamic>> _inspeccionesRaw = [];
  Map<String, String> _moduloAAreaMap = {};

  // Métricas consolidadas
  double _promedioGeneral = 0.0;
  double _promedioWH = 0.0;
  double _promedioMP = 0.0;
  Map<String, double> _cumplimientoPorDia = {};
  Map<String, double> _cumplimientoPorArea = {};
  List<Map<String, dynamic>> _oportunidadesMejora = [];

  final List<String> _itemsKeys = [
    'ausencia_empaque_mojado',
    'ausencia_empaque_alas_abiertas',
    'alineacion_correcta_estibas',
    'ausencia_estiba_recargada',
    'pelicula_integra_sin_danos',
    'pelicula_todo_pallet',
    'ausencia_estiba_danada',
    'modulo_respeta_layout',
    'ausencia_productos_mezclados',
    'area_libre_objects',
    'modulo_rotulado',
  ];

  final Map<String, String> _titulosItems = {
    'ausencia_empaque_mojado': 'Ausencia de empaque mojado (Rotura)',
    'ausencia_empaque_alas_abiertas': 'Ausencia de empaque con alas abiertas',
    'alineacion_correcta_estibas': 'Alineación correcta de filas- Estibas',
    'ausencia_estiba_recargada': 'Ausencia de estiba recargado sobre otra fila',
    'pelicula_integra_sin_danos': 'Película íntegra sin signos de daños.',
    'pelicula_todo_pallet': 'Película colocada a lo largo de todo el pallet',
    'ausencia_estiba_danada': 'Ausencia de estiba dañada',
    'modulo_respeta_layout': 'Módulo de producto respetando Layout',
    'ausencia_productos_mezclados': 'Ausencia de productos mezclados en la misma ubicación',
    'area_libre_objects': 'Área libre de objetos (Plástico, vidrio, madera)',
    'modulo_rotulado': 'El módulo se encuentra rotulado',
  };

  @override
  void initState() {
    super.initState();
    _cargarDatosDashboard();
  }

  Future<void> _cargarDatosDashboard() async {
    setState(() => _isLoading = true);
    try {
      // 1. Cargar áreas disponibles
      final dataPasillos = await supabase.schema('ptl').from('ptl_pasillos').select('area, modulo');
      Map<String, String> tempModuloArea = {};
      List<String> tempAreas = ['TODOS'];

      for (var row in dataPasillos) {
        if (row['area'] != null && row['modulo'] != null) {
          String area = row['area'].toString();
          String modulo = row['modulo'].toString();
          tempModuloArea[modulo] = area;
          if (!tempAreas.contains(area)) tempAreas.add(area);
        }
      }

      // 2. Consulta a BD exactamente para el DÍA seleccionado
      String fStr = "${_fechaFiltro.year}-${_fechaFiltro.month.toString().padLeft(2, '0')}-${_fechaFiltro.day.toString().padLeft(2, '0')}";

      final dataInspecciones = await supabase
          .schema('ptl')
          .from('ptl_inspeccion')
          .select()
          .eq('fecha', fStr); // Filtro estricto de un solo día

      setState(() {
        _moduloAAreaMap = tempModuloArea;
        _listaAreas = tempAreas;
        _inspeccionesRaw = List<Map<String, dynamic>>.from(dataInspecciones);
        _procesarMetricasLocales();
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    }
  }

  void _procesarMetricasLocales() {
    int cumpleGeneral = 0, aplicablesGeneral = 0;
    int cumpleWH = 0, aplicablesWH = 0;
    int cumpleMP = 0, aplicablesMP = 0;

    Map<String, List<int>> acumuladoDia = {};
    Map<String, List<int>> acumuladoArea = {};
    Map<String, List<int>> cumplePorItem = {};

    for (var key in _itemsKeys) {
      cumplePorItem[key] = [0, 0];
    }

    for (var insp in _inspeccionesRaw) {
      String modulo = (insp['modulo'] ?? '').toString();
      String areaDelModulo = _moduloAAreaMap[modulo] ?? 'Sin Área';
      String tipoFila = (insp['tipo'] ?? '').toString().trim().toUpperCase();

      // Cálculos Generales Ignorando Filtros Secundarios
      if (_selectedArea == 'TODOS' || areaDelModulo == _selectedArea) {
        for (var key in _itemsKeys) {
          var valor = insp[key];
          if (valor != null) {
            int numValor = int.tryParse(valor.toString()) ?? 0;

            if (tipoFila == 'WH' || tipoFila == 'MP') {
              if (numValor == 1) cumpleGeneral++;
              aplicablesGeneral++;
            }

            if (tipoFila == 'WH') {
              if (numValor == 1) cumpleWH++;
              aplicablesWH++;
            } else if (tipoFila == 'MP') {
              if (numValor == 1) cumpleMP++;
              aplicablesMP++;
            }
          }
        }
      }

      if (_selectedArea != 'TODOS' && areaDelModulo != _selectedArea) continue;
      if (_selectedTipo != 'TODOS' && tipoFila != _selectedTipo) continue;

      String fechaRaw = (insp['fecha'] ?? '').toString();
      if (fechaRaw.length < 10) continue;

      String diaKey = fechaRaw.substring(0, 10);

      int cumpleFila = 0;
      int aplicablesFila = 0;

      for (var key in _itemsKeys) {
        var valor = insp[key];
        if (valor != null) {
          int numValor = int.tryParse(valor.toString()) ?? 0;
          if (numValor == 1) {
            cumpleFila++;
            cumplePorItem[key]![0]++;
          }
          aplicablesFila++;
          cumplePorItem[key]![1]++;
        }
      }

      if (aplicablesFila > 0) {
        if (!acumuladoDia.containsKey(diaKey)) acumuladoDia[diaKey] = [0, 0];
        acumuladoDia[diaKey]![0] += cumpleFila;
        acumuladoDia[diaKey]![1] += aplicablesFila;
      }

      if (areaDelModulo != 'Sin Área') {
        if (!acumuladoArea.containsKey(areaDelModulo)) acumuladoArea[areaDelModulo] = [0, 0];
        acumuladoArea[areaDelModulo]![0] += cumpleFila;
        acumuladoArea[areaDelModulo]![1] += aplicablesFila;
      }
    }

    _promedioGeneral = aplicablesGeneral > 0 ? (cumpleGeneral / aplicablesGeneral) * 100 : 0.0;
    _promedioWH = aplicablesWH > 0 ? (cumpleWH / aplicablesWH) * 100 : 0.0;
    _promedioMP = aplicablesMP > 0 ? (cumpleMP / aplicablesMP) * 100 : 0.0;

    var diasOrdenados = acumuladoDia.keys.toList()..sort();
    Map<String, double> tempDias = {};
    for (var d in diasOrdenados) {
      DateTime? dt = DateTime.tryParse(d);
      if (dt != null) {
        String lbl = "${dt.day.toString().padLeft(2,'0')}/${dt.month.toString().padLeft(2,'0')}";
        tempDias[lbl] = (acumuladoDia[d]![0] / acumuladoDia[d]![1]) * 100;
      }
    }
    _cumplimientoPorDia = tempDias;

    _cumplimientoPorArea = acumuladoArea.map((key, value) => MapEntry(key, value[1] > 0 ? (value[0] / value[1]) * 100 : 0.0));

    List<Map<String, dynamic>> tempOportunidades = [];
    cumplePorItem.forEach((key, valores) {
      int cumple = valores[0];
      int aplicables = valores[1];
      if (aplicables > 0) {
        double porcentaje = (cumple / aplicables) * 100;
        tempOportunidades.add({
          'criterio': _titulosItems[key] ?? key,
          'porcentaje': porcentaje,
          'evaluados': aplicables
        });
      }
    });

    tempOportunidades.sort((a, b) => a['porcentaje'].compareTo(b['porcentaje']));
    _oportunidadesMejora = tempOportunidades;
  }

  Future<void> _cambiarFechaUnica(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
        context: context,
        initialDate: _fechaFiltro,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100)
    );
    if (picked != null) {
      setState(() {
        _fechaFiltro = picked;
      });
      _cargarDatosDashboard();
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color azulCorporativo = Color(0xFF0D47A1);

    // ✨ LÓGICA DE SEMÁFORO PARA LA TARJETA GENERAL
    Color colorTarjetaGeneral = _promedioGeneral >= 90 ? const Color(0xFF10B981) : const Color(0xFFEF4444);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        title: const Text('Dashboard de Resultados PTL', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
        backgroundColor: azulCorporativo,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: azulCorporativo))
          : ListView(
        padding: const EdgeInsets.all(15),
        children: [
          // --- SECCIÓN DE FILTROS ---
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6)]),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Filtros de Búsqueda', style: TextStyle(fontWeight: FontWeight.bold, color: azulCorporativo, fontSize: 14)),
                const SizedBox(height: 12),
                // Filtro Único de Fecha
                InkWell(
                    onTap: () => _cambiarFechaUnica(context),
                    child: _buildFiltroPill('Fecha de Inspección', "${_fechaFiltro.day}/${_fechaFiltro.month}/${_fechaFiltro.year}")
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _selectedArea,
                        decoration: InputDecoration(labelText: 'Área / Pasillo', filled: true, fillColor: Colors.grey.shade50, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none), contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
                        items: _listaAreas.map((a) => DropdownMenuItem(value: a, child: Text(a, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)))).toList(),
                        onChanged: (val) { if (val != null) { setState(() { _selectedArea = val; _procesarMetricasLocales(); }); } },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _selectedTipo,
                        decoration: InputDecoration(labelText: 'Tipo Módulo', filled: true, fillColor: Colors.grey.shade50, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none), contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
                        items: ['TODOS', 'WH', 'MP'].map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)))).toList(),
                        onChanged: (val) { if (val != null) { setState(() { _selectedTipo = val; _procesarMetricasLocales(); }); } },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),

          // --- ✨ TARJETA GENERAL DE CUMPLIMIENTO CON COLOR DINÁMICO ---
          Container(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 15),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: colorTarjetaGeneral, // Se pinta Verde (Meta) o Rojo (No Meta)
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: colorTarjetaGeneral.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))],
            ),
            child: Column(
              children: [
                const Text('TARJETA GENERAL (TOTAL INTEGRAL WH + MP)', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                const SizedBox(height: 6),
                Text('${_promedioGeneral.toStringAsFixed(1)}%', style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
              ],
            ),
          ),

          // --- TARJETAS DIVIDIDAS ---
          Row(
            children: [
              Expanded(child: _buildKpiCanal(titulo: 'CUMPLIMIENTO WH', porcentaje: _promedioWH, colorBase: const Color(0xFF4F46E5))),
              const SizedBox(width: 12),
              Expanded(child: _buildKpiCanal(titulo: 'CUMPLIMIENTO MP', porcentaje: _promedioMP, colorBase: const Color(0xFF0284C7))),
            ],
          ),
          const SizedBox(height: 15),

          // --- GRÁFICA: TENDENCIA DIARIA ---
          _buildCardGrafica(
            titulo: 'Tendencia de Cumplimiento del Día',
            subtitulo: 'Desempeño general de la fecha consultada',
            child: _cumplimientoPorDia.isEmpty
                ? _buildNoData()
                : Container(
              height: 140,
              width: double.infinity,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: CustomPaint(
                  size: Size(_cumplimientoPorDia.length * 60.0 + 40.0, 140),
                  painter: NativeLineChartPainter(
                    datos: _cumplimientoPorDia,
                    meta: 90.0,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 15),

          // --- GRÁFICA: ÁREAS ---
          _buildCardGrafica(
            titulo: 'Cumplimiento por Área / Pasillo',
            subtitulo: 'Comparativo de desempeño operativo',
            child: _cumplimientoPorArea.isEmpty
                ? _buildNoData()
                : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: _cumplimientoPorArea.entries.map((e) => _buildBarraGrafica(
                    label: e.key,
                    porcentaje: e.value,
                    ancho: 75,
                    hasData: true
                )).toList(),
              ),
            ),
          ),
          const SizedBox(height: 15),

          // --- TABLA DE RESUMEN PORCENTUAL ---
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.analytics_rounded, color: Colors.blueAccent, size: 22),
                    SizedBox(width: 8),
                    Text('Resumen de Oportunidades', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: Color(0xFF1F2937))),
                  ],
                ),
                const Text('Promedio general de cumplimiento por criterio (Ignorando N/A)', style: TextStyle(fontSize: 11, color: Colors.grey)),
                const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Divider()),
                _oportunidadesMejora.isEmpty
                    ? const Center(child: Padding(padding: EdgeInsets.all(10), child: Text('No hay datos registrados.', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))))
                    : Column(
                  children: _oportunidadesMejora.map((op) {
                    double pct = op['porcentaje'];
                    Color colorFondoBadge = pct >= 90 ? const Color(0xFFD1FAE5) : (pct >= 70 ? const Color(0xFFFEF3C7) : const Color(0xFFFEE2E2));
                    Color colorTextoBadge = pct >= 90 ? const Color(0xFF065F46) : (pct >= 70 ? const Color(0xFFB45309) : const Color(0xFFDC2626));

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: Text(op['criterio'], style: const TextStyle(fontSize: 12, color: Color(0xFF4B5563), fontWeight: FontWeight.w600))),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: colorFondoBadge, borderRadius: BorderRadius.circular(8)),
                            child: Text('${pct.toStringAsFixed(1)}%', style: TextStyle(color: colorTextoBadge, fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 25),
        ],
      ),
    );
  }

  Widget _buildFiltroPill(String lbl, String fecha) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.grey.shade200)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(lbl, style: const TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(fecha, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1F2937))),
        ],
      ),
    );
  }

  Widget _buildKpiCanal({required String titulo, required double porcentaje, required Color colorBase}) {
    Color estadoColor = porcentaje >= 90 ? const Color(0xFF10B981) : (porcentaje >= 70 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444));
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: colorBase, letterSpacing: 0.5)),
          const SizedBox(height: 8),
          Text('${porcentaje.toStringAsFixed(1)}%', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: estadoColor, letterSpacing: -0.5)),
        ],
      ),
    );
  }

  Widget _buildCardGrafica({required String titulo, required String subtitulo, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: Color(0xFF1F2937))),
          Text(subtitulo, style: const TextStyle(color: Colors.grey, fontSize: 11)),
          const SizedBox(height: 15),
          child,
        ],
      ),
    );
  }

  Widget _buildBarraGrafica({required String label, required double porcentaje, required double ancho, required bool hasData}) {
    Color colorBarra;
    if (!hasData) {
      colorBarra = Colors.grey.shade300;
    } else {
      colorBarra = porcentaje >= 90 ? const Color(0xFF10B981) : (porcentaje >= 70 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444));
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(hasData ? '${porcentaje.toStringAsFixed(0)}%' : '-', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: hasData ? colorBarra : Colors.grey)),
          const SizedBox(height: 4),
          Container(
            width: ancho,
            height: hasData ? (porcentaje * 0.9) : 10.0,
            decoration: BoxDecoration(
              color: colorBarra.withOpacity(0.15),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
              border: Border(top: BorderSide(color: colorBarra, width: 3)),
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Container(width: double.infinity, height: 6, decoration: BoxDecoration(color: colorBarra, borderRadius: const BorderRadius.vertical(top: Radius.circular(2)))),
            ),
          ),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF6B7280))),
        ],
      ),
    );
  }

  Widget _buildNoData() {
    return const SizedBox(height: 80, child: Center(child: Text('No hay registros en la fecha seleccionada', style: TextStyle(color: Colors.grey, fontSize: 12))));
  }
}

class NativeLineChartPainter extends CustomPainter {
  final Map<String, double> datos;
  final double meta;

  NativeLineChartPainter({required this.datos, required this.meta});

  @override
  void paint(Canvas canvas, Size size) {
    if (datos.isEmpty) return;

    final paintLinea = Paint()
      ..color = const Color(0xFF0D47A1).withOpacity(0.35)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final List<String> keysOrdenadas = datos.keys.toList();
    final List<Offset> puntos = [];

    double spacing = 60.0;
    double paddingLeft = 20.0;
    double altoGrafica = 100.0;
    double baseY = 110.0;

    for (int i = 0; i < keysOrdenadas.length; i++) {
      String diaStr = keysOrdenadas[i];
      double porcentaje = datos[diaStr] ?? 0.0;

      double x = paddingLeft + (i * spacing);
      double y = baseY - (porcentaje / 100.0 * altoGrafica);

      puntos.add(Offset(x, y));
    }

    // Dibuja la línea solo si hay más de 1 punto (para no romper la gráfica de 1 solo día)
    for (int i = 0; i < puntos.length - 1; i++) {
      canvas.drawLine(puntos[i], puntos[i + 1], paintLinea);
    }

    final paintPunto = Paint()..style = PaintingStyle.fill;
    final paintGuia = Paint()
      ..color = Colors.grey.shade100
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < puntos.length; i++) {
      String diaStr = keysOrdenadas[i];
      double porcentaje = datos[diaStr]!;

      canvas.drawLine(Offset(puntos[i].dx, 15), Offset(puntos[i].dx, baseY), paintGuia);

      Color colorDia = porcentaje >= meta ? const Color(0xFF10B981) : const Color(0xFFEF4444);
      paintPunto.color = colorDia;

      canvas.drawCircle(puntos[i], 5.5, paintPunto);
      canvas.drawCircle(puntos[i], 2.0, Paint()..color = Colors.white);

      TextPainter textPct = TextPainter(
        text: TextSpan(text: '${porcentaje.toStringAsFixed(0)}%', style: TextStyle(color: colorDia, fontSize: 10, fontWeight: FontWeight.bold)),
        textDirection: TextDirection.ltr,
      )..layout();
      textPct.paint(canvas, Offset(puntos[i].dx - (textPct.width / 2), puntos[i].dy - textPct.height - 5));

      final RRect fondoDia = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(puntos[i].dx, size.height - 11), width: 34, height: 18),
        const Radius.circular(6),
      );
      canvas.drawRRect(fondoDia, Paint()..color = Colors.grey.shade100..style = PaintingStyle.fill);

      TextPainter textDia = TextPainter(
        text: TextSpan(text: diaStr, style: const TextStyle(color: Color(0xFF4B5563), fontSize: 9, fontWeight: FontWeight.bold)),
        textDirection: TextDirection.ltr,
      )..layout();
      textDia.paint(canvas, Offset(puntos[i].dx - (textDia.width / 2), size.height - 11 - (textDia.height / 2)));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
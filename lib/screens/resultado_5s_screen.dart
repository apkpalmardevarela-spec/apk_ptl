import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart'; // Importación principal

class Resultado5SScreen extends StatefulWidget {
  // Ajuste de compatibilidad: lo dejamos nullable para que no choque con tu HomeScreen
  final Map<String, dynamic>? datosEmpleado;

  const Resultado5SScreen({super.key, this.datosEmpleado});

  @override
  State<Resultado5SScreen> createState() => _Resultado5SScreenState();
}

class _Resultado5SScreenState extends State<Resultado5SScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  bool _isLoading = true;

  // Repositorio de datos nativos de Supabase
  List<Map<String, dynamic>> _allAuditorias = [];
  List<Map<String, dynamic>> _allAreasResponsables = [];

  // Listas y mapas calculados dinámicamente según filtros
  List<Map<String, dynamic>> _auditoriasFiltradas = [];
  List<MapEntry<String, double>> _semanasData = [];
  List<MapEntry<String, double>> _areasData = [];
  List<MapEntry<String, int>> _oportunidadesData = [];
  List<MapEntry<String, int>> _hallazgosData = [];
  Map<String, dynamic>? _duenoActual;

  // Variables de control de selectores
  String _selectedAnio = '2026';
  String _selectedSemana = 'Todas';
  String _selectedMes = 'Todas';
  String _selectedArea = 'Todas';

  final List<String> _anios = ['2026', '2025'];
  List<String> _semanas = ['Todas'];
  final List<String> _meses = [
    'Todas', 'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
    'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'
  ];
  List<String> _areas = ['Todas'];

  final double _metaCumplimiento = 90.0;
  double _promedioGeneral = 0.0;

  @override
  void initState() {
    super.initState();
    _selectedAnio = DateTime.now().year.toString();
    if (!_anios.contains(_selectedAnio)) _anios.add(_selectedAnio);
    _cargarDatosIniciales();
  }

  Future<void> _cargarDatosIniciales() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final resAuditorias = await _supabase
          .from('gestion_5s')
          .select()
          .order('fecha', ascending: false);

      final resAreas = await _supabase
          .from('gestion_areas_5s')
          .select();

      _allAuditorias = List<Map<String, dynamic>>.from(resAuditorias);
      _allAreasResponsables = List<Map<String, dynamic>>.from(resAreas);

      _inicializarListasFiltros();
      _actualizarSemanasDisponibles();
      _aplicarFiltrosYCalculos();

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al conectar Supabase: $e'), backgroundColor: Colors.red.shade800),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // 🛠️ Cálculo exacto de semanas bajo el estándar oficial ISO-8601
  int _getWeekNumber(DateTime date) {
    DateTime thursday = date.add(Duration(days: 4 - date.weekday));
    DateTime firstThursday = DateTime(thursday.year, 1, 4);
    firstThursday = firstThursday.add(Duration(days: 4 - firstThursday.weekday));
    return 1 + thursday.difference(firstThursday).inDays ~/ 7;
  }

  void _inicializarListasFiltros() {
    final setAreas = <String>{'Todas'};

    for (var aud in _allAuditorias) {
      String loc = (aud['location'] ?? '').toString().trim();
      String lug = (aud['lugar_especifico'] ?? '').toString().trim();

      if (loc.isNotEmpty) setAreas.add(loc);
      if (lug.isNotEmpty) setAreas.add(lug);
    }

    _areas = setAreas.toList()..sort();
  }

  void _actualizarSemanasDisponibles() {
    final setSemanas = <String>{'Todas'};

    for (var aud in _allAuditorias) {
      if (aud['fecha'] == null || !aud['fecha'].toString().contains(_selectedAnio)) continue;

      try {
        DateTime f = DateTime.parse(aud['fecha'].toString());
        if (_selectedMes != 'Todas' && _meses[f.month] != _selectedMes) continue;
        setSemanas.add(_getWeekNumber(f).toString());
      } catch (_) {}
    }

    _semanas = setSemanas.toList()..sort((a, b) {
      if (a == 'Todas') return -1;
      if (b == 'Todas') return 1;
      return int.parse(a).compareTo(int.parse(b));
    });

    if (!_semanas.contains(_selectedSemana)) {
      _selectedSemana = 'Todas';
    }
  }

  void _aplicarFiltrosYCalculos() {
    if (!mounted) return;
    setState(() {
      _auditoriasFiltradas = _allAuditorias.where((aud) {
        if (aud['fecha'] == null || !aud['fecha'].toString().contains(_selectedAnio)) return false;

        if (_selectedArea != 'Todas') {
          String loc = (aud['location'] ?? '').toString().toLowerCase();
          String lug = (aud['lugar_especifico'] ?? '').toString().toLowerCase();
          String target = _selectedArea.toLowerCase();
          if (!loc.contains(target) && !lug.contains(target)) return false;
        }

        if (_selectedMes != 'Todas') {
          DateTime f = DateTime.parse(aud['fecha'].toString());
          if (_meses[f.month] != _selectedMes) return false;
        }

        if (_selectedSemana != 'Todas') {
          DateTime f = DateTime.parse(aud['fecha'].toString());
          if (_getWeekNumber(f).toString() != _selectedSemana) return false;
        }
        return true;
      }).toList();

      if (_auditoriasFiltradas.isNotEmpty) {
        double suma = 0.0;
        for (var aud in _auditoriasFiltradas) {
          suma += double.tryParse(aud['compliance_percentage']?.toString() ?? '0') ?? 0.0;
        }
        _promedioGeneral = suma / _auditoriasFiltradas.length;
      } else {
        _promedioGeneral = 0.0;
      }

      Map<String, List<double>> pSemanas = {};
      int mesActualSistema = DateTime.now().month;

      for (var aud in _allAuditorias) {
        if (aud['fecha'] == null || !aud['fecha'].toString().contains(_selectedAnio)) continue;
        DateTime f = DateTime.parse(aud['fecha'].toString());

        if (_selectedMes == 'Todas') {
          if (f.month != mesActualSistema) continue;
        } else {
          if (_meses[f.month] != _selectedMes) continue;
        }

        if (_selectedArea != 'Todas') {
          String loc = (aud['location'] ?? '').toString().toLowerCase();
          String lug = (aud['lugar_especifico'] ?? '').toString().toLowerCase();
          if (!loc.contains(_selectedArea.toLowerCase()) && !lug.contains(_selectedArea.toLowerCase())) continue;
        }

        String wKey = 'Sem ${_getWeekNumber(f)}';
        double pct = double.tryParse(aud['compliance_percentage']?.toString() ?? '0') ?? 0.0;
        pSemanas.putIfAbsent(wKey, () => []).add(pct);
      }
      _semanasData = pSemanas.entries.map((e) => MapEntry(e.key, e.value.reduce((a, b) => a + b) / e.value.length)).toList()..sort((a, b) => a.key.compareTo(b.key));

      Map<String, List<double>> pAreas = {};
      for (var aud in _allAuditorias) {
        if (aud['fecha'] == null || !aud['fecha'].toString().contains(_selectedAnio)) continue;
        if (_selectedMes != 'Todas') {
          DateTime f = DateTime.parse(aud['fecha'].toString());
          if (_meses[f.month] != _selectedMes) continue;
        }
        if (_selectedSemana != 'Todas') {
          DateTime f = DateTime.parse(aud['fecha'].toString());
          if (_getWeekNumber(f).toString() != _selectedSemana) continue;
        }
        String areaName = (aud['lugar_especifico'] ?? aud['location'] ?? 'Planta').toString().trim();
        if (areaName.isEmpty) areaName = 'Planta';
        double pct = double.tryParse(aud['compliance_percentage']?.toString() ?? '0') ?? 0.0;
        pAreas.putIfAbsent(areaName, () => []).add(pct);
      }
      _areasData = pAreas.entries.map((e) => MapEntry(e.key, e.value.reduce((a, b) => a + b) / e.value.length)).toList()..sort((a, b) => b.value.compareTo(a.value));

      Map<String, int> pOportunidades = {};
      for (var aud in _allAuditorias) {
        if (aud['fecha'] == null || !aud['fecha'].toString().contains(_selectedAnio)) continue;
        double pct = double.tryParse(aud['compliance_percentage']?.toString() ?? '0') ?? 0.0;
        if (pct < _metaCumplimiento) {
          String areaName = (aud['lugar_especifico'] ?? aud['location'] ?? 'Planta').toString().trim();
          pOportunidades[areaName] = (pOportunidades[areaName] ?? 0) + 1;
        }
      }
      _oportunidadesData = pOportunidades.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

      Map<String, int> pHallazgos = {
        '¿Exceso de pertenencias personales/EPP en zona?': 0,
        '¿Materiales, repuestos o papeles innecesarios?': 0,
        '¿Archivos, carpetas o armarios sin rotular?': 0,
      };
      for (var aud in _auditoriasFiltradas) {
        if (aud['exceso_pertenencias_epp']?.toString().toLowerCase() == 'no') {
          pHallazgos['¿Exceso de pertenencias personales/EPP en zona?'] = pHallazgos['¿Exceso de pertenencias personales/EPP en zona?']! + 1;
        }
        if (aud['area_libre_materiales_innecesarios']?.toString().toLowerCase() == 'no') {
          pHallazgos['¿Materiales, repuestos o papeles innecesarios?'] = pHallazgos['¿Materiales, repuestos o papeles innecesarios?']! + 1;
        }
        if (aud['archivos_identificados_etiquetados']?.toString().toLowerCase() == 'no') {
          pHallazgos['¿Archivos, carpetas o armarios sin rotular?'] = pHallazgos['¿Archivos, carpetas o armarios sin rotular?']! + 1;
        }
      }
      _hallazgosData = pHallazgos.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

      if (_selectedArea == 'Todas') {
        _duenoActual = _allAreasResponsables.isNotEmpty ? _allAreasResponsables.first : null;
      } else {
        try {
          _duenoActual = _allAreasResponsables.firstWhere((element) =>
              element['area'].toString().toLowerCase().contains(_selectedArea.toLowerCase())
          );
        } catch (_) {
          _duenoActual = _allAreasResponsables.isNotEmpty ? _allAreasResponsables.first : null;
        }
      }
    });
  }

  // --- UI WIDGETS ---

  Widget _buildMarcadorGlobalCard() {
    Color mainColor = _getColorCumplimiento(_promedioGeneral);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _getBgColorCumplimiento(_promedioGeneral),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: mainColor.withOpacity(0.3), width: 1.5),
        boxShadow: [BoxShadow(color: mainColor.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('INDICADOR GENERAL 5S', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.blueGrey.shade800, letterSpacing: 0.5)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text('META ${_metaCumplimiento.toInt()}%', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: mainColor)),
                  const SizedBox(width: 8),
                  Icon(_promedioGeneral >= _metaCumplimiento ? Icons.check_circle_rounded : Icons.warning_rounded, color: mainColor, size: 18),
                ],
              ),
            ],
          ),
          Text(
            '${_promedioGeneral.toStringAsFixed(1)}%',
            style: TextStyle(fontSize: 38, fontWeight: FontWeight.w900, color: mainColor, letterSpacing: -1.0),
          ),
        ],
      ),
    );
  }

  Widget _buildSeccionFiltrosGrid() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.tune_rounded, size: 18, color: Color(0xFF0D47A1))),
              const SizedBox(width: 10),
              const Text('Filtros de Auditoría', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFF1E293B))),
            ],
          ),
          const SizedBox(height: 18),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 15,
            crossAxisSpacing: 15,
            childAspectRatio: 2.2,
            children: [
              _buildComponenteSelector('Año', _selectedAnio, _anios, (v) { _selectedAnio = v!; _actualizarSemanasDisponibles(); _aplicarFiltrosYCalculos(); }),
              _buildComponenteSelector('Semana', _selectedSemana, _semanas, (v) { _selectedSemana = v!; _aplicarFiltrosYCalculos(); }),
              _buildComponenteSelector('Mes', _selectedMes, _meses, (v) { _selectedMes = v!; _actualizarSemanasDisponibles(); _aplicarFiltrosYCalculos(); }),
              _buildComponenteSelector('Área / Zona', _selectedArea, _areas, (v) { _selectedArea = v!; _aplicarFiltrosYCalculos(); }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildComponenteSelector(String label, String value, List<String> items, ValueChanged<String?> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.blueGrey)),
        const SizedBox(height: 6),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: const Color(0xFFF8FAFC), border: Border.all(color: Colors.grey.shade200), borderRadius: BorderRadius.circular(10)),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: items.contains(value) ? value : items.first,
                isExpanded: true,
                icon: const Icon(Icons.expand_more_rounded, color: Colors.blueGrey, size: 20),
                style: const TextStyle(fontSize: 13, color: Color(0xFF334155), fontWeight: FontWeight.w700),
                items: items.map((String op) => DropdownMenuItem(value: op, child: Text(op, overflow: TextOverflow.ellipsis))).toList(),
                onChanged: onChanged,
              ),
            ),
          ),
        )
      ],
    );
  }

  Widget _buildSeccionDuenosFijos() {
    if (_duenoActual == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.grey.shade200)),
        child: const Center(child: Text('Sin dueños asignados para esta selección', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
      );
    }

    String fotoAbi = _formatearUrlDrive(_duenoActual!['foto_abi']);
    String fotoOl = _formatearUrlDrive(_duenoActual!['imagen_ol']);
    String nameAbi = (_duenoActual!['dueno_abi'] ?? 'No Asignado').toString();
    String nameOl = (_duenoActual!['dueno_ol'] ?? 'No Asignado').toString();
    String currentAreaName = (_duenoActual!['area'] ?? 'Área General').toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text('RESPONSABLES DIRECTOS: $currentAreaName', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.blueGrey, letterSpacing: 0.5)),
        ),
        Row(
          children: [
            Expanded(child: _buildTarjetaDuenioIndividual('DUEÑO ÁREA', nameAbi, fotoAbi)),
            const SizedBox(width: 15),
            Expanded(child: _buildTarjetaDuenioIndividual('LÍDER TURNO', nameOl, fotoOl)),
          ],
        )
      ],
    );
  }

  Widget _buildTarjetaDuenioIndividual(String cargo, String nombre, String urlFoto) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(color: const Color(0xFF0D47A1), borderRadius: BorderRadius.circular(6)),
            child: Text(cargo, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
          ),
          const SizedBox(height: 12),
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF0D47A1), width: 2.5),
              boxShadow: [BoxShadow(color: const Color(0xFF0D47A1).withOpacity(0.2), blurRadius: 8, offset: const Offset(0, 4))],
            ),
            child: ClipOval(
              child: urlFoto.isNotEmpty
                  ? Image.network(urlFoto, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.person, size: 40, color: Colors.grey))
                  : const Icon(Icons.person, size: 40, color: Colors.grey),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            nombre.toUpperCase(),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF1E293B)),
          ),
        ],
      ),
    );
  }

  Widget _buildCardGraficaSemanal() {
    String subetiquetaContexto = _selectedMes == 'Todas' ? 'MES ACTUAL' : _selectedMes.toUpperCase();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('EVOLUCIÓN SEMANAL - $subetiquetaContexto', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF1E293B))),
          const SizedBox(height: 25),
          SizedBox(
            height: 140,
            child: _semanasData.isEmpty
                ? const Center(child: Text('No hay auditorías en este período', style: TextStyle(fontSize: 13, color: Colors.grey, fontWeight: FontWeight.bold)))
                : Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: _semanasData.map((entry) {
                double compliance = entry.value;
                Color barColor = _getColorCumplimiento(compliance);
                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text('${compliance.toStringAsFixed(0)}%', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: barColor)),
                      const SizedBox(height: 6),
                      Container(
                        width: 32,
                        height: (compliance * 0.9), // Escala visual
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                          boxShadow: [BoxShadow(color: barColor.withOpacity(0.3), blurRadius: 4, offset: const Offset(0, 2))],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(entry.key, style: const TextStyle(fontSize: 10, color: Colors.blueGrey, fontWeight: FontWeight.bold)),
                    ],
                  ),
                );
              }).toList(),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildCardTablaAreasCompleta() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('RENDIMIENTO POR TERRITORIO', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF1E293B))),
          const SizedBox(height: 18),
          _areasData.isEmpty
              ? const Center(child: Text('Sin datos que procesar', style: TextStyle(fontSize: 13, color: Colors.grey, fontWeight: FontWeight.bold)))
              : ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Table(
              columnWidths: const {
                0: FlexColumnWidth(3.0),
                1: FlexColumnWidth(1.2),
              },
              border: TableBorder(horizontalInside: BorderSide(color: Colors.grey.shade200, width: 1)),
              children: [
                const TableRow(
                  decoration: BoxDecoration(color: Color(0xFFF8FAFC)),
                  children: [
                    Padding(padding: EdgeInsets.all(12.0), child: Text('TERRITORIO / LUGAR', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF64748B)))),
                    Padding(padding: EdgeInsets.all(12.0), child: Text('RESULTADO', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF64748B)))),
                  ],
                ),
                ..._areasData.map((entry) {
                  double valor = entry.value;
                  return TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14.0, horizontal: 12.0),
                        child: Text(entry.key.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF334155))),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 12.0),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: _getBgColorCumplimiento(valor),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${valor.toStringAsFixed(0)}%',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: _getColorCumplimiento(valor)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSeccionDeficienciasYHallazgos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 15, offset: const Offset(0, 5))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('ÁREAS CON MEJORA REQUERIDA', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF1E293B))),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: _oportunidadesData.isEmpty
                    ? [const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Text('Todas las áreas superan la meta', style: TextStyle(fontSize: 13, color: Colors.green, fontWeight: FontWeight.bold)))]
                    : _oportunidadesData.take(4).map((entry) => _buildIndicadorOportunidadVertical(entry.key, entry.value)).toList(),
              )
            ],
          ),
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 15, offset: const Offset(0, 5))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('TOP HALLAZGOS DETECTADOS', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF1E293B))),
              const SizedBox(height: 16),
              ..._hallazgosData.map((entry) => _buildFilaItemHallazgo(entry.key, entry.value)),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildIndicadorOportunidadVertical(String label, int count) {
    return Column(
      children: [
        Text('$count', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFFE53935))),
        const SizedBox(height: 6),
        Container(
          width: 24,
          height: (count * 25.0 > 80.0 ? 80.0 : count * 25.0),
          decoration: BoxDecoration(
            color: const Color(0xFFE53935),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
            boxShadow: [BoxShadow(color: const Color(0xFFE53935).withOpacity(0.3), blurRadius: 4, offset: const Offset(0, 2))],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(width: 65, child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.blueGrey))),
      ],
    );
  }

  Widget _buildFilaItemHallazgo(String descriptor, int alertCount) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Expanded(child: Text(descriptor, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Color(0xFF334155), fontWeight: FontWeight.w600))),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: alertCount > 0 ? const Color(0xFFFFEBEE) : const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(20)),
            child: Text('$alertCount', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: alertCount > 0 ? const Color(0xFFC62828) : const Color(0xFF1B5E20))),
          )
        ],
      ),
    );
  }

  Widget _buildTablaDetalleCompleto() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('HISTÓRICO RECIENTE', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF1E293B))),
          const SizedBox(height: 16),
          _auditoriasFiltradas.isEmpty
              ? const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: Text('No hay datos con los filtros seleccionados', style: TextStyle(fontSize: 13, color: Colors.grey, fontWeight: FontWeight.bold))),
          )
              : ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _auditoriasFiltradas.length > 8 ? 8 : _auditoriasFiltradas.length,
            separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade200),
            itemBuilder: (context, i) {
              final row = _auditoriasFiltradas[i];
              double res = double.tryParse(row['compliance_percentage']?.toString() ?? '0') ?? 0.0;

              int numeroSemanaCalculada = 0;
              if (row['fecha'] != null) {
                try {
                  numeroSemanaCalculada = _getWeekNumber(DateTime.parse(row['fecha'].toString()));
                } catch (_) {}
              }

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12.0),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text((row['lugar_especifico'] ?? row['location'] ?? 'Zona General').toString().toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF334155))),
                          const SizedBox(height: 4),
                          Text('Semana $numeroSemanaCalculada • Auditor: ${row['users'] ?? 'N/A'}', style: const TextStyle(fontSize: 11, color: Colors.blueGrey, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: _getBgColorCumplimiento(res), borderRadius: BorderRadius.circular(8)),
                      child: Text(
                        '${res.toStringAsFixed(0)}%',
                        style: TextStyle(color: _getColorCumplimiento(res), fontSize: 13, fontWeight: FontWeight.w900),
                      ),
                    )
                  ],
                ),
              );
            },
          )
        ],
      ),
    );
  }

  Color _getColorCumplimiento(double valor) {
    return valor >= _metaCumplimiento ? const Color(0xFF047857) : const Color(0xFFB91C1C);
  }

  Color _getBgColorCumplimiento(double valor) {
    return valor >= _metaCumplimiento ? const Color(0xFFD1FAE5) : const Color(0xFFFEE2E2);
  }

  String _formatearUrlDrive(String? url) {
    if (url == null || url.isEmpty) return '';
    if (url.contains('drive.google.com')) {
      final regex = RegExp(r'id=([a-zA-Z0-9_-]+)');
      final match = regex.firstMatch(url);
      if (match != null) {
        return 'https://drive.google.com/uc?export=view&id=${match.group(1)}';
      }
    }
    return url;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9), // Fondo premium
      appBar: AppBar(
        elevation: 10,
        shadowColor: const Color(0xFF0D47A1).withOpacity(0.5),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Dashboard de Gestión 5S', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18, letterSpacing: 0.5)),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)))
          : SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildMarcadorGlobalCard(),
            const SizedBox(height: 20),
            _buildSeccionFiltrosGrid(),
            const SizedBox(height: 20),
            _buildSeccionDuenosFijos(),
            const SizedBox(height: 20),
            _buildCardGraficaSemanal(),
            const SizedBox(height: 20),
            _buildCardTablaAreasCompleta(),
            const SizedBox(height: 20),
            _buildSeccionDeficienciasYHallazgos(),
            const SizedBox(height: 20),
            _buildTablaDetalleCompleto(),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}
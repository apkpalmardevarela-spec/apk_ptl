import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../main.dart';

class InspeccionPtlScreen extends StatefulWidget {
  final Map<String, dynamic>? datosEmpleado;

  const InspeccionPtlScreen({super.key, this.datosEmpleado});

  @override
  State<InspeccionPtlScreen> createState() => _InspeccionPtlScreenState();
}

class _InspeccionPtlScreenState extends State<InspeccionPtlScreen> {
  final _formKey = GlobalKey<FormState>();

  // Controles de encabezado
  DateTime _selectedDate = DateTime.now();
  String _selectedTurno = 'A';
  String? _selectedSupervisor;
  String? _selectedArea;

  bool _isLoadingData = true;
  bool _isSaving = false;

  // Listas de datos desde Supabase
  List<String> _listaAreas = [];
  List<Map<String, dynamic>> _todosLosModulos = [];
  List<String> _modulosFiltrados = [];
  List<String> _listaSupervisores = [];

  // Estado independiente para cada módulo.
  final Map<String, Map<String, dynamic>> _estadoModulos = {};

  // Controladores de expansión individuales para el efecto acordeón
  final Map<String, ExpansionTileController> _tileControllers = {};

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
    'area_libre_objetos': 'El área está libre de objetos (Plastico, vidrio, madera etc.)?',
    'modulo_rotulado': 'El modulo se encuentra rotulado',
  };

  @override
  void initState() {
    super.initState();
    _cargarDatosDesdeSupabase();
  }

  Future<void> _cargarDatosDesdeSupabase() async {
    try {
      final dataPasillos = await supabase
          .schema('ptl')
          .from('ptl_pasillos')
          .select('area, modulo')
          .order('area', ascending: true)
          .order('modulo', ascending: true);

      final dataSupervisores = await supabase
          .schema('public')
          .from('people_supervisor')
          .select('nombre')
          .order('nombre', ascending: true);

      final List<String> areasUnicas = [];
      final List<Map<String, dynamic>> modulosTemp = [];
      final List<String> supervisoresTemp = [];

      for (var row in dataPasillos) {
        if (row['area'] != null && row['modulo'] != null) {
          String area = row['area'].toString();
          String modulo = row['modulo'].toString();
          modulosTemp.add({'area': area, 'modulo': modulo});
          if (!areasUnicas.contains(area)) areasUnicas.add(area);
        }
      }

      for (var row in dataSupervisores) {
        if (row['nombre'] != null) {
          supervisoresTemp.add(row['nombre'].toString().toUpperCase());
        }
      }

      setState(() {
        _todosLosModulos = modulosTemp;
        _listaAreas = areasUnicas;
        _listaSupervisores = supervisoresTemp;
        _isLoadingData = false;
      });
    } catch (e) {
      setState(() => _isLoadingData = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error cargando datos: $e'), backgroundColor: Colors.red));
      }
    }
  }

  void _filtrarModulosPorArea(String areaSeleccionada) {
    setState(() {
      _selectedArea = areaSeleccionada;

      _modulosFiltrados = _todosLosModulos
          .where((elemento) => elemento['area'] == areaSeleccionada)
          .map((elemento) => elemento['modulo'] as String)
          .toList();

      _estadoModulos.clear();
      _tileControllers.clear();

      for (var modulo in _modulosFiltrados) {
        _tileControllers[modulo] = ExpansionTileController();

        Map<String, String> respuestasIniciales = {};
        for (var key in _titulosItems.keys) {
          respuestasIniciales[key] = '0';
        }

        _estadoModulos[modulo] = {
          'tipo': '',
          'isVacio': false,
          'respuestas': respuestasIniciales,
        };
      }
    });
  }

  Future<void> _seleccionarFecha(BuildContext context) async {
    final DateTime? fechaSeleccionada = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (fechaSeleccionada != null && fechaSeleccionada != _selectedDate) {
      setState(() {
        _selectedDate = fechaSeleccionada;
      });
    }
  }

  Future<void> _guardarInspeccion() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedSupervisor == null || _selectedArea == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Falta seleccionar Fecha, Área o Supervisor'), backgroundColor: Colors.orange));
      return;
    }

    for (var modulo in _modulosFiltrados) {
      final estado = _estadoModulos[modulo]!;
      if (!estado['isVacio'] && estado['tipo'] == '') {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('El módulo $modulo requiere seleccionar WH, MP o Vacío.'),
          backgroundColor: Colors.orange,
        ));
        return;
      }
    }

    setState(() => _isSaving = true);

    try {
      final String auditor = (widget.datosEmpleado?['nombre'] ?? 'VIRGILIO CHARRIS').toString().toUpperCase();
      final String fechaFormateada = "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}";

      List<Map<String, dynamic>> registrosAInsertar = [];

      for (var modulo in _modulosFiltrados) {
        final estado = _estadoModulos[modulo]!;
        Map<String, dynamic> registro = {
          'fecha': fechaFormateada,
          'auditor': auditor,
          'turno': _selectedTurno,
          'supervisor': _selectedSupervisor,
          'modulo': modulo,
          'tipo': estado['tipo'],
        };

        // ✨ AQUÍ SOLUCIONAMOS EL ERROR DE POSTGRESQL ✨
        Map<String, String> respuestas = estado['respuestas'] as Map<String, String>;
        respuestas.forEach((key, value) {
          if (value == 'NA') {
            registro[key] = null; // Guardará un valor vacío (NULL) compatible con enteros
          } else {
            registro[key] = int.tryParse(value) ?? 0; // Convierte '1' o '0' a los enteros 1 o 0 reales
          }
        });

        registrosAInsertar.add(registro);
      }

      await supabase.schema('ptl').from('ptl_inspeccion').insert(registrosAInsertar);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('¡Toda el Área guardada con éxito! 🎉'), backgroundColor: Colors.green));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color azulCorporativo = Color(0xFF0D47A1);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        title: const Text('Inspección PTL', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: azulCorporativo,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoadingData
          ? const Center(child: CircularProgressIndicator(color: azulCorporativo))
          : Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(15),
          children: [
            // --- CONTROLES SUPERIORES ---
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5, offset: const Offset(0, 2))]),
              child: Column(
                children: [
                  InkWell(
                    onTap: () => _seleccionarFecha(context),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Fecha de Inspección',
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        prefixIcon: const Icon(Icons.calendar_today, color: azulCorporativo),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      ),
                      child: Text(
                        "${_selectedDate.day.toString().padLeft(2, '0')}/${_selectedDate.month.toString().padLeft(2, '0')}/${_selectedDate.year}",
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _selectedTurno,
                    decoration: InputDecoration(labelText: 'Turno', filled: true, fillColor: Colors.grey.shade50, prefixIcon: const Icon(Icons.schedule, color: azulCorporativo), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none)),
                    items: ['A', 'B', 'C'].map((t) => DropdownMenuItem(value: t, child: Text('Turno $t', style: const TextStyle(fontWeight: FontWeight.bold)))).toList(),
                    onChanged: (val) => setState(() => _selectedTurno = val!),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _selectedSupervisor,
                    decoration: InputDecoration(labelText: 'Supervisor', filled: true, fillColor: Colors.grey.shade50, prefixIcon: const Icon(Icons.person_outline, color: azulCorporativo), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none)),
                    hint: const Text('Seleccione Supervisor...'),
                    items: _listaSupervisores.map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)))).toList(),
                    onChanged: (val) => setState(() => _selectedSupervisor = val),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _selectedArea,
                    decoration: InputDecoration(labelText: 'Área / Pasillo a evaluar', filled: true, fillColor: Colors.grey.shade50, prefixIcon: const Icon(Icons.view_column_rounded, color: azulCorporativo), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none)),
                    hint: const Text('Seleccione Area...'),
                    items: _listaAreas.map((a) => DropdownMenuItem(value: a, child: Text(a, style: const TextStyle(fontWeight: FontWeight.bold)))).toList(),
                    onChanged: (val) {
                      if (val != null) _filtrarModulosPorArea(val);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 15),

            // --- LISTA EN UNA SOLA COLUMNA VERTICAL PARA CELULAR ---
            if (_modulosFiltrados.isNotEmpty) ...[
              Column(
                children: _modulosFiltrados.map((modulo) => _buildTarjetaModulo(modulo)).toList(),
              ),

              // BOTÓN GUARDAR
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 30),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _isSaving ? null : _guardarInspeccion,
                    icon: _isSaving ? const SizedBox.shrink() : const Icon(Icons.save_rounded),
                    label: _isSaving ? const CircularProgressIndicator(color: Colors.white) : const Text('GUARDAR AUDITORÍA COMPLETA', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(backgroundColor: azulCorporativo, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 0),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // --- ACORDEÓN COMPLETO POR MÓDULO ---
  Widget _buildTarjetaModulo(String modulo) {
    final estado = _estadoModulos[modulo]!;
    final bool isVacio = estado['isVacio'];
    final String tipoSeleccionado = estado['tipo'];
    final Map<String, String> respuestas = estado['respuestas'] as Map<String, String>;
    final controller = _tileControllers[modulo]!;

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4)]),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: Key('${_selectedArea}_$modulo'),
          controller: controller,
          initiallyExpanded: true,

          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(modulo, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF1F2937))),
              Flexible(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildPillButton('WH', isActive: tipoSeleccionado == 'WH', isPrimary: true, onTap: () {
                        setState(() { estado['tipo'] = 'WH'; estado['isVacio'] = false; });
                        if (!controller.isExpanded) controller.expand();
                      }),
                      const SizedBox(width: 4),
                      _buildPillButton('MP', isActive: tipoSeleccionado == 'MP', isPrimary: true, onTap: () {
                        setState(() { estado['tipo'] = 'MP'; estado['isVacio'] = false; });
                        if (!controller.isExpanded) controller.expand();
                      }),
                      const SizedBox(width: 4),
                      _buildPillButton('Vacío', isActive: isVacio, isPrimary: false, onTap: () {
                        setState(() {
                          estado['isVacio'] = !isVacio;
                          if (estado['isVacio']) {
                            estado['tipo'] = '';
                            respuestas.updateAll((k, v) => 'NA');
                            controller.collapse();
                          } else {
                            estado['respuestas'].updateAll((k, v) => '0');
                            controller.expand();
                          }
                        });
                      }),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () {
                          setState(() { estado['isVacio'] = false; respuestas.updateAll((k, v) => '1'); });
                          if (!controller.isExpanded) controller.expand();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: const Color(0xFFD1FAE5), borderRadius: BorderRadius.circular(10)),
                          child: const Text('TODO OK', style: TextStyle(color: Color(0xFF065F46), fontSize: 10, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          children: [
            Opacity(
              opacity: isVacio ? 0.5 : 1.0,
              child: Container(
                decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.grey.shade100))),
                child: Column(
                  children: _titulosItems.keys.map((key) {
                    bool isNA = respuestas[key] == 'NA';
                    bool isYes = respuestas[key] == '1';

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.shade100))),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(_titulosItems[key]!, style: const TextStyle(fontSize: 13, color: Color(0xFF4B5563), height: 1.3)),
                          ),
                          const SizedBox(width: 10),
                          GestureDetector(
                            onTap: () {
                              if (isVacio) return;
                              setState(() { respuestas[key] = isNA ? '0' : 'NA'; });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: isNA ? const Color(0xFF9CA3AF) : Colors.transparent,
                                border: Border.all(color: const Color(0xFFE5E7EB)),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text('NA', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: isNA ? Colors.white : const Color(0xFF9CA3AF))),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 24,
                            child: Transform.scale(
                              scale: 0.8,
                              child: CupertinoSwitch(
                                value: isYes,
                                activeColor: const Color(0xFF10B981),
                                trackColor: Colors.grey.shade300,
                                onChanged: (isNA || isVacio) ? null : (val) {
                                  setState(() { respuestas[key] = val ? '1' : '0'; });
                                },
                              ),
                            ),
                          )
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPillButton(String text, {required bool isActive, required bool isPrimary, required VoidCallback onTap}) {
    Color activeBg = isPrimary ? const Color(0xFF4F46E5) : const Color(0xFF6B7280);
    Color activeText = Colors.white;
    Color inactiveBorder = isPrimary ? const Color(0xFF4F46E5) : Colors.grey.shade300;
    Color inactiveText = isPrimary ? const Color(0xFF4F46E5) : const Color(0xFF6B7280);

    return GestureDetector(
      onTap: () {
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: isActive ? activeBg : Colors.transparent,
          border: Border.all(color: isActive ? activeBg : inactiveBorder),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(text, style: TextStyle(color: isActive ? activeText : inactiveText, fontSize: 11, fontWeight: FontWeight.bold)),
      ),
    );
  }
}
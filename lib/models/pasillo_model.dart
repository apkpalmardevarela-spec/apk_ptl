class Pasillo {
  final int id;
  final String area;
  final String modulo;

  Pasillo({required this.id, required this.area, required this.modulo});

  // Convertimos un mapa (JSON de Supabase) a un objeto Dart
  factory Pasillo.fromJson(Map<String, dynamic> json) {
    return Pasillo(
      id: json['id'] as int,
      area: json['area'] as String,
      modulo: json['modulo'] as String,
    );
  }
}
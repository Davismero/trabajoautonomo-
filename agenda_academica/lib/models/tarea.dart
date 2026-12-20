import 'package:cloud_firestore/cloud_firestore.dart';

/// Estado permitido para una tarea académica.
enum EstadoTarea {
  pendiente('pendiente', 'Pendiente'),
  completa('completa', 'Completa');

  const EstadoTarea(this.value, this.label);

  final String value;
  final String label;

  static EstadoTarea fromValue(String? raw) {
    return raw == completa.value ? completa : pendiente;
  }
}

/// Modelo de dominio para una tarea académica.
///
/// Corresponde al documento en `usuarios/{uid}/tareas/{id}`.
class Tarea {
  final String id;
  final String propietario;
  final String titulo;
  final EstadoTarea estado;
  final DateTime fechaLimite;
  final DateTime actualizadoEn;
  final bool tieneCambiosPendientes;

  const Tarea({
    required this.id,
    required this.propietario,
    required this.titulo,
    required this.estado,
    required this.fechaLimite,
    required this.actualizadoEn,
    this.tieneCambiosPendientes = false,
  });

  bool get estaCompleta => estado == EstadoTarea.completa;

  /// Valida el título antes de enviar a la base de datos.
  static String? validarTitulo(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'El título de la tarea es obligatorio.';
    }
    if (trimmed.length > 200) {
      return 'El título no puede superar los 200 caracteres.';
    }
    return null;
  }

  factory Tarea.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return Tarea(
      id: doc.id,
      propietario: data['propietario'] as String? ?? '',
      titulo: data['titulo'] as String? ?? '',
      estado: EstadoTarea.fromValue(data['estado'] as String?),
      fechaLimite: _parseTimestamp(data['fechaLimite']),
      actualizadoEn: _parseTimestamp(data['actualizadoEn']),
      tieneCambiosPendientes: doc.metadata.hasPendingWrites,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'propietario': propietario,
      'titulo': titulo.trim(),
      'estado': estado.value,
      'fechaLimite': Timestamp.fromDate(fechaLimite),
      'actualizadoEn': Timestamp.fromDate(actualizadoEn),
    };
  }

  Tarea copyWith({
    String? id,
    String? propietario,
    String? titulo,
    EstadoTarea? estado,
    DateTime? fechaLimite,
    DateTime? actualizadoEn,
    bool? tieneCambiosPendientes,
  }) {
    return Tarea(
      id: id ?? this.id,
      propietario: propietario ?? this.propietario,
      titulo: titulo ?? this.titulo,
      estado: estado ?? this.estado,
      fechaLimite: fechaLimite ?? this.fechaLimite,
      actualizadoEn: actualizadoEn ?? this.actualizadoEn,
      tieneCambiosPendientes:
          tieneCambiosPendientes ?? this.tieneCambiosPendientes,
    );
  }

  static DateTime _parseTimestamp(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    return DateTime.now();
  }
}

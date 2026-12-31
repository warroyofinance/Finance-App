enum PrioridadApunte {
  alta('Alta'),
  media('Media'),
  baja('Baja');

  const PrioridadApunte(this.nombre);

  final String nombre;
}

/// Nota sobre próximos pagos, movimientos o recordatorios financieros
/// (ej. "El próximo 15 debo pagar el seguro").
class Apunte {
  Apunte({
    required this.id,
    required this.titulo,
    required this.fecha,
    this.descripcion = '',
    this.recordatorio,
    this.completado = false,
    this.prioridad = PrioridadApunte.media,
    this.categoria = '',
  });

  final String id;
  final String titulo;
  final String descripcion;

  /// Cuándo se anotó.
  final DateTime fecha;

  /// Cuándo hay que acordarse (opcional).
  final DateTime? recordatorio;
  final bool completado;
  final PrioridadApunte prioridad;
  final String categoria;

  Apunte copiar({bool? completado}) => Apunte(
    id: id,
    titulo: titulo,
    descripcion: descripcion,
    fecha: fecha,
    recordatorio: recordatorio,
    completado: completado ?? this.completado,
    prioridad: prioridad,
    categoria: categoria,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'titulo': titulo,
    'descripcion': descripcion,
    'fecha': fecha.toIso8601String(),
    'recordatorio': recordatorio?.toIso8601String(),
    'completado': completado,
    'prioridad': prioridad.name,
    'categoria': categoria,
  };

  factory Apunte.fromJson(Map<String, dynamic> j) => Apunte(
    id: j['id'] as String,
    titulo: j['titulo'] as String,
    descripcion: (j['descripcion'] as String?) ?? '',
    fecha: DateTime.parse(j['fecha'] as String),
    recordatorio: j['recordatorio'] == null ? null : DateTime.tryParse(j['recordatorio'] as String),
    completado: (j['completado'] as bool?) ?? false,
    prioridad: PrioridadApunte.values.asNameMap()[j['prioridad']] ?? PrioridadApunte.media,
    categoria: (j['categoria'] as String?) ?? '',
  );
}

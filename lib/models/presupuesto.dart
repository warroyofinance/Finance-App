/// Cada cuánto se repite un monto presupuestado.
enum Periodicidad {
  semanal('Semanal', 'cada semana'),
  quincenal('Quincenal', 'cada quincena'),
  mensual('Mensual', 'cada mes'),
  bimensual('Bimensual', 'cada 2 meses'),
  trimestral('Trimestral', 'cada 3 meses'),
  semestral('Semestral', 'cada 6 meses'),
  anual('Anual', 'cada año');

  const Periodicidad(this.nombre, this.descripcion);

  final String nombre;
  final String descripcion;

  /// Meses entre un cobro y el siguiente (null = varias veces por mes).
  int? get cadaMeses => switch (this) {
    Periodicidad.semanal || Periodicidad.quincenal => null,
    Periodicidad.mensual => 1,
    Periodicidad.bimensual => 2,
    Periodicidad.trimestral => 3,
    Periodicidad.semestral => 6,
    Periodicidad.anual => 12,
  };
}

/// Una línea del presupuesto: un monto fijo que se repite con una periodicidad
/// (ej. "Internet ₡12,000 mensual", "Spotify $2.99 trimestral"). Cada mes se puede ajustar.
class LineaPresupuesto {
  LineaPresupuesto({
    required this.id,
    required this.tipo,
    required this.clave,
    required this.monto,
    required this.periodicidad,
    required this.inicio,
    this.nombre = '',
    this.moneda,
    Map<String, double>? ajustes,
  }) : ajustes = ajustes ?? {};

  final String id;

  /// 'gasto', 'ingreso' o 'ahorro'.
  final String tipo;

  /// Categoría (gasto/ingreso) o id de la subcuenta de ahorro.
  final String clave;

  /// Concepto (ej. "Internet"); vacío = la categoría misma.
  final String nombre;

  /// Monto de cada vez (en [moneda] si está puesta).
  final double monto;
  final Periodicidad periodicidad;

  /// Desde cuándo aplica (el día cuenta para la semanal).
  final DateTime inicio;

  /// 'USD' o 'CRC' si es en una moneda distinta de la principal.
  final String? moneda;

  /// Mes ("2026-09") → monto para ese mes (reemplaza el calculado; 0 = ese mes no).
  final Map<String, double> ajustes;

  static String claveMes(DateTime f) => '${f.year}-${f.month.toString().padLeft(2, '0')}';

  /// Cuánto toca en [mes] según la periodicidad, sin ajustes (en la moneda de la línea).
  double calculadoEn(DateTime mes) {
    final m = DateTime(mes.year, mes.month);
    final desde = DateTime(inicio.year, inicio.month);
    if (m.isBefore(desde)) return 0;
    final meses = (m.year - desde.year) * 12 + m.month - desde.month;
    return switch (periodicidad) {
      Periodicidad.semanal => monto * _semanasEn(m),
      Periodicidad.quincenal => monto * 2,
      _ => meses % periodicidad.cadaMeses! == 0 ? monto : 0,
    };
  }

  /// Veces que cae el mismo día de la semana que [inicio] dentro del mes (desde [inicio]).
  int _semanasEn(DateTime mes) {
    final ultimo = DateTime(mes.year, mes.month + 1, 0).day;
    var n = 0;
    for (var d = 1; d <= ultimo; d++) {
      final f = DateTime(mes.year, mes.month, d);
      if (f.weekday == inicio.weekday &&
          !f.isBefore(DateTime(inicio.year, inicio.month, inicio.day))) {
        n++;
      }
    }
    return n;
  }

  /// Lo que toca en [mes], respetando el ajuste del mes si lo hay (en la moneda de la línea).
  double enMes(DateTime mes) => ajustes[claveMes(mes)] ?? calculadoEn(mes);

  bool ajustadoEn(DateTime mes) => ajustes.containsKey(claveMes(mes));

  LineaPresupuesto copiar({
    String? clave,
    String? nombre,
    double? monto,
    Periodicidad? periodicidad,
    DateTime? inicio,
    String? moneda,
    bool quitarMoneda = false,
    Map<String, double>? ajustes,
  }) => LineaPresupuesto(
    id: id,
    tipo: tipo,
    clave: clave ?? this.clave,
    nombre: nombre ?? this.nombre,
    monto: monto ?? this.monto,
    periodicidad: periodicidad ?? this.periodicidad,
    inicio: inicio ?? this.inicio,
    moneda: quitarMoneda ? null : (moneda ?? this.moneda),
    ajustes: ajustes ?? this.ajustes,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'tipo': tipo,
    'clave': clave,
    'nombre': nombre,
    'monto': monto,
    'periodicidad': periodicidad.name,
    'inicio': inicio.toIso8601String(),
    if (moneda != null) 'moneda': moneda,
    if (ajustes.isNotEmpty) 'ajustes': ajustes,
  };

  factory LineaPresupuesto.fromJson(Map<String, dynamic> j) => LineaPresupuesto(
    id: j['id'] as String,
    tipo: j['tipo'] as String,
    clave: j['clave'] as String,
    nombre: (j['nombre'] as String?) ?? '',
    monto: (j['monto'] as num).toDouble(),
    periodicidad: Periodicidad.values.asNameMap()[j['periodicidad']] ?? Periodicidad.mensual,
    inicio: DateTime.parse(j['inicio'] as String),
    moneda: j['moneda'] as String?,
    ajustes: {
      for (final e in (j['ajustes'] as Map<String, dynamic>? ?? {}).entries)
        e.key: (e.value as num).toDouble(),
    },
  );
}

enum TipoPagoCobro { pago, cobro }

/// Un pago parcial (o total) de un pago pendiente o de un cobro pendiente.
class Abono {
  Abono({
    required this.id,
    required this.monto,
    required this.fecha,
    this.nota = '',
    this.movimientoId,
    this.movAhorroId,
  });

  final String id;
  final double monto;
  final DateTime fecha;
  final String nota;

  /// Gasto (pago) o ingreso (cobro) que se registró con este abono.
  final String? movimientoId;

  /// Si es un reintegro a un ahorro: el aporte que se registró en ese ahorro.
  final String? movAhorroId;

  Map<String, dynamic> toJson() => {
    'id': id,
    'monto': monto,
    'fecha': fecha.toIso8601String(),
    'nota': nota,
    if (movimientoId != null) 'movimientoId': movimientoId,
    if (movAhorroId != null) 'movAhorroId': movAhorroId,
  };

  factory Abono.fromJson(Map<String, dynamic> j) => Abono(
    id: j['id'] as String,
    monto: (j['monto'] as num).toDouble(),
    fecha: DateTime.parse(j['fecha'] as String),
    nota: (j['nota'] as String?) ?? '',
    movimientoId: j['movimientoId'] as String?,
    movAhorroId: j['movAhorroId'] as String?,
  );
}

/// Un pago pendiente (algo que debés pagar una vez) o un cobro pendiente (algo que te deben).
/// Se puede ir abonando; cada abono registra el gasto o ingreso correspondiente.
/// Si [ahorroId] está puesto, es el reintegro de un retiro de ese ahorro: los abonos vuelven
/// al ahorro (quedan retenidos) en vez de ser un gasto.
class PagoCobro {
  PagoCobro({
    required this.id,
    required this.tipo,
    required this.concepto,
    required this.monto,
    required this.vencimiento,
    required this.categoria,
    this.contraparte = '',
    this.ahorroId,
    this.sinVencimiento = false,
    List<Abono>? abonos,
  }) : abonos = abonos ?? [];

  final String id;
  final TipoPagoCobro tipo;
  final String concepto;
  final String contraparte;
  final double monto;
  final DateTime vencimiento;

  /// Indefinido: no tiene fecha límite ([vencimiento] queda solo como referencia).
  final bool sinVencimiento;
  final String categoria;

  /// Subcuenta de ahorro a la que hay que reintegrar (solo pagos por reintegro).
  final String? ahorroId;
  final List<Abono> abonos;

  bool get esPago => tipo == TipoPagoCobro.pago;
  bool get esReintegro => ahorroId != null;

  double get pagado => abonos.fold(0, (s, a) => s + a.monto);
  double get pendiente => (monto - pagado) < 0.005 ? 0 : monto - pagado;
  bool get completado => pendiente == 0;

  /// Fecha del último abono (cuando quedó completado).
  DateTime? get fechaCompletado =>
      abonos.isEmpty ? null : abonos.map((a) => a.fecha).reduce((a, b) => a.isAfter(b) ? a : b);

  PagoCobro copiar({
    String? concepto,
    String? contraparte,
    double? monto,
    DateTime? vencimiento,
    bool? sinVencimiento,
    String? categoria,
  }) => PagoCobro(
    id: id,
    tipo: tipo,
    concepto: concepto ?? this.concepto,
    contraparte: contraparte ?? this.contraparte,
    monto: monto ?? this.monto,
    vencimiento: vencimiento ?? this.vencimiento,
    sinVencimiento: sinVencimiento ?? this.sinVencimiento,
    categoria: categoria ?? this.categoria,
    ahorroId: ahorroId,
    abonos: abonos,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'tipo': tipo.name,
    'concepto': concepto,
    'contraparte': contraparte,
    'monto': monto,
    'vencimiento': vencimiento.toIso8601String(),
    if (sinVencimiento) 'sinVencimiento': true,
    'categoria': categoria,
    if (ahorroId != null) 'ahorroId': ahorroId,
    'abonos': abonos.map((a) => a.toJson()).toList(),
  };

  factory PagoCobro.fromJson(Map<String, dynamic> j) {
    final abonos = [
      for (final a in (j['abonos'] as List<dynamic>? ?? []))
        Abono.fromJson(a as Map<String, dynamic>),
    ];
    // Versión anterior: "completado" con un solo movimiento → un abono por el total.
    if (abonos.isEmpty && j['completado'] == true) {
      abonos.add(
        Abono(
          id: '${j['id']}-a',
          monto: (j['monto'] as num).toDouble(),
          fecha: DateTime.parse((j['fechaCompletado'] ?? j['vencimiento']) as String),
          movimientoId: j['movimientoId'] as String?,
        ),
      );
    }
    return PagoCobro(
      id: j['id'] as String,
      tipo: TipoPagoCobro.values.byName(j['tipo'] as String),
      concepto: j['concepto'] as String,
      contraparte: (j['contraparte'] as String?) ?? '',
      monto: (j['monto'] as num).toDouble(),
      vencimiento: DateTime.parse(j['vencimiento'] as String),
      sinVencimiento: (j['sinVencimiento'] as bool?) ?? false,
      categoria: j['categoria'] as String,
      ahorroId: j['ahorroId'] as String?,
      abonos: abonos,
    );
  }
}

/// Pago que se repite todos los meses (alquiler, internet, cuota). Se marca como pagado mes a mes.
class PagoMensual {
  PagoMensual({
    required this.id,
    required this.concepto,
    required this.monto,
    required this.dia,
    required this.categoria,
    this.contraparte = '',
    this.activo = true,
    this.moneda,
    this.sobreId,
    Map<String, String>? pagos,
  }) : pagos = pagos ?? {};

  final String id;
  final String concepto;
  final String contraparte;

  /// Sobre donde se va apartando el dinero para este pago: al pagarlo sale de ahí (no se
  /// vuelve a restar del disponible).
  final String? sobreId;

  /// En [moneda] si está puesta (ej. 'USD' para Spotify); si no, en la moneda principal.
  final double monto;

  /// Día del mes en que vence (1–31; en meses más cortos se usa el último día).
  final int dia;
  final String categoria;

  /// Pausado = no aparece como pendiente en los meses siguientes, pero conserva su historial.
  final bool activo;

  /// Moneda en que se cobra si es distinta de la principal ('USD' o 'CRC').
  final String? moneda;

  /// Mes ("2026-09") → id del gasto registrado al pagarlo.
  final Map<String, String> pagos;

  static String claveMes(DateTime mes) => '${mes.year}-${mes.month.toString().padLeft(2, '0')}';

  bool pagadoEn(DateTime mes) => pagos.containsKey(claveMes(mes));

  DateTime vencimientoEn(DateTime mes) {
    final ultimoDia = DateTime(mes.year, mes.month + 1, 0).day;
    return DateTime(mes.year, mes.month, dia > ultimoDia ? ultimoDia : dia);
  }

  PagoMensual copiar({
    String? concepto,
    String? contraparte,
    double? monto,
    int? dia,
    String? categoria,
    bool? activo,
    String? moneda,
    bool quitarMoneda = false,
    String? sobreId,
    bool quitarSobre = false,
  }) => PagoMensual(
    id: id,
    concepto: concepto ?? this.concepto,
    contraparte: contraparte ?? this.contraparte,
    monto: monto ?? this.monto,
    dia: dia ?? this.dia,
    categoria: categoria ?? this.categoria,
    activo: activo ?? this.activo,
    moneda: quitarMoneda ? null : (moneda ?? this.moneda),
    sobreId: quitarSobre ? null : (sobreId ?? this.sobreId),
    pagos: pagos,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'concepto': concepto,
    'contraparte': contraparte,
    'monto': monto,
    'dia': dia,
    'categoria': categoria,
    'activo': activo,
    if (moneda != null) 'moneda': moneda,
    if (sobreId != null) 'sobreId': sobreId,
    'pagos': pagos,
  };

  factory PagoMensual.fromJson(Map<String, dynamic> j) => PagoMensual(
    id: j['id'] as String,
    concepto: j['concepto'] as String,
    contraparte: (j['contraparte'] as String?) ?? '',
    monto: (j['monto'] as num).toDouble(),
    dia: j['dia'] as int,
    categoria: j['categoria'] as String,
    activo: (j['activo'] as bool?) ?? true,
    moneda: j['moneda'] as String?,
    sobreId: j['sobreId'] as String?,
    pagos: (j['pagos'] as Map<String, dynamic>? ?? {}).cast<String, String>(),
  );
}

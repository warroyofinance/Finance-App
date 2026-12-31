/// Tipo de un ahorro principal. Las subcuentas heredan el tipo de su principal.
enum TipoCuenta { ahorro, inversion, intereses }

/// aporte: el dinero queda retenido en la cuenta (sale del disponible, no es gasto).
/// retiro: deja de estar retenido y vuelve al disponible.
/// rendimiento: ganancia (+) o pérdida (−) de una inversión; no toca el disponible.
/// saldoInicial: dinero que la cuenta ya tenía al crearla; no toca el disponible.
enum TipoMovAhorro { aporte, retiro, rendimiento, saldoInicial }

/// Movimiento dentro de una subcuenta de ahorro o de un sobre bancario.
class MovAhorro {
  MovAhorro({
    required this.id,
    required this.tipo,
    required this.monto,
    required this.fecha,
    this.nota = '',
    this.movimientoId,
    this.transferenciaId,
    this.pagoCobroId,
  });

  final String id;
  final TipoMovAhorro tipo;

  /// Siempre positivo, salvo en rendimiento (negativo = pérdida).
  final double monto;
  final DateTime fecha;
  final String nota;

  /// Gasto que se pagó con este retiro (solo sobres): el dinero sale del sobre, no del disponible.
  final String? movimientoId;

  /// Mueve dinero entre dos ahorros: el retiro de uno y el aporte al otro comparten este id
  /// y no tocan el disponible.
  final String? transferenciaId;

  /// Retiro pendiente de reintegrar (el pago pendiente que generó) o
  /// aporte que es un abono a ese reintegro.
  final String? pagoCobroId;

  bool get esTransferencia => transferenciaId != null;

  double get efectoEnCuenta => switch (tipo) {
    TipoMovAhorro.aporte => monto,
    TipoMovAhorro.retiro => -monto,
    TipoMovAhorro.rendimiento => monto,
    TipoMovAhorro.saldoInicial => monto,
  };

  double get efectoEnDisponible {
    if (esTransferencia) return 0;
    return switch (tipo) {
      TipoMovAhorro.aporte => -monto,
      TipoMovAhorro.retiro => monto,
      TipoMovAhorro.rendimiento || TipoMovAhorro.saldoInicial => 0,
    };
  }

  /// Aporte neto (aportes − retiros) para comparar contra el presupuesto de ahorro.
  double get aporteNeto => switch (tipo) {
    TipoMovAhorro.aporte => monto,
    TipoMovAhorro.retiro => -monto,
    TipoMovAhorro.rendimiento || TipoMovAhorro.saldoInicial => 0,
  };

  MovAhorro copiar({double? monto, DateTime? fecha, String? nota}) => MovAhorro(
    id: id,
    tipo: tipo,
    monto: monto ?? this.monto,
    fecha: fecha ?? this.fecha,
    nota: nota ?? this.nota,
    movimientoId: movimientoId,
    transferenciaId: transferenciaId,
    pagoCobroId: pagoCobroId,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'tipo': tipo.name,
    'monto': monto,
    'fecha': fecha.toIso8601String(),
    'nota': nota,
    'movimientoId': movimientoId,
    if (transferenciaId != null) 'transferenciaId': transferenciaId,
    if (pagoCobroId != null) 'pagoCobroId': pagoCobroId,
  };

  factory MovAhorro.fromJson(Map<String, dynamic> j) => MovAhorro(
    id: j['id'] as String,
    tipo: TipoMovAhorro.values.byName(j['tipo'] as String),
    monto: (j['monto'] as num).toDouble(),
    fecha: DateTime.parse(j['fecha'] as String),
    nota: (j['nota'] as String?) ?? '',
    movimientoId: j['movimientoId'] as String?,
    transferenciaId: j['transferenciaId'] as String?,
    pagoCobroId: j['pagoCobroId'] as String?,
  );
}

/// Redondeado a céntimos: sumar decimales deja restos (ej. 1342.779999…) que impedían dejar un
/// sobre o ahorro en cero.
double saldoDe(Iterable<MovAhorro> movs) =>
    (movs.fold<double>(0, (s, m) => s + m.efectoEnCuenta) * 100).round() / 100;

/// Intereses de un mes en una cuenta que genera intereses.
/// Mientras el mes está abierto, [monto] es el acumulado a la fecha [actualizado];
/// al cerrar el mes queda el monto final.
class InteresMes {
  InteresMes({
    required this.mes,
    required this.monto,
    required this.actualizado,
    this.cerrado = false,
  });

  /// "2026-09"
  final String mes;
  final double monto;
  final DateTime actualizado;
  final bool cerrado;

  DateTime get fechaMes => DateTime(int.parse(mes.substring(0, 4)), int.parse(mes.substring(5)));

  Map<String, dynamic> toJson() => {
    'mes': mes,
    'monto': monto,
    'actualizado': actualizado.toIso8601String(),
    'cerrado': cerrado,
  };

  factory InteresMes.fromJson(Map<String, dynamic> j) => InteresMes(
    mes: j['mes'] as String,
    monto: (j['monto'] as num).toDouble(),
    actualizado: DateTime.parse(j['actualizado'] as String),
    cerrado: (j['cerrado'] as bool?) ?? false,
  );
}

String claveMes(DateTime f) => '${f.year}-${f.month.toString().padLeft(2, '0')}';

/// Ahorro principal (ej. "Ahorros personales", "Multimoney") que agrupa subcuentas.
class GrupoAhorro {
  GrupoAhorro({
    required this.id,
    required this.nombre,
    required this.tipo,
    this.nota = '',
    this.tasaAnual,
    this.grupoInteresId,
    List<InteresMes>? intereses,
  }) : intereses = intereses ?? [];

  final String id;
  final String nombre;
  final TipoCuenta tipo;
  final String nota;

  /// Solo cuentas con intereses: tasa anual en % (para estimar).
  final double? tasaAnual;

  /// Solo ahorros: la cuenta con intereses donde está guardado este dinero (ej. Multimoney).
  final String? grupoInteresId;

  /// Solo cuentas con intereses: historial por mes (el último puede estar abierto).
  final List<InteresMes> intereses;

  double get interesCerrado => intereses.where((i) => i.cerrado).fold(0, (s, i) => s + i.monto);

  /// El mes que se está acumulando (sin cerrar), si hay.
  InteresMes? get interesAbierto => intereses.where((i) => !i.cerrado).lastOrNull;

  double get interesTotal => interesCerrado + (interesAbierto?.monto ?? 0);

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'tipo': tipo.name,
    'nota': nota,
    if (tasaAnual != null) 'tasaAnual': tasaAnual,
    if (grupoInteresId != null) 'grupoInteresId': grupoInteresId,
    if (intereses.isNotEmpty) 'intereses': intereses.map((i) => i.toJson()).toList(),
  };

  factory GrupoAhorro.fromJson(Map<String, dynamic> j) => GrupoAhorro(
    id: j['id'] as String,
    nombre: j['nombre'] as String,
    tipo: TipoCuenta.values.byName(j['tipo'] as String),
    nota: (j['nota'] as String?) ?? '',
    tasaAnual: (j['tasaAnual'] as num?)?.toDouble(),
    grupoInteresId: j['grupoInteresId'] as String?,
    intereses: [
      for (final i in (j['intereses'] as List<dynamic>? ?? []))
        InteresMes.fromJson(i as Map<String, dynamic>),
    ],
  );
}

/// Subcuenta dentro de un principal (ej. "Motocicleta" dentro de "Ahorros personales").
class CuentaAhorro {
  CuentaAhorro({
    required this.id,
    required this.grupoId,
    required this.nombre,
    this.meta,
    this.tasaAnual,
    this.guardadoEn,
    List<MovAhorro>? movimientos,
  }) : movimientos = movimientos ?? [];

  final String id;
  final String grupoId;
  final String nombre;
  final double? meta;

  /// Dónde está guardado físicamente este dinero (ej. en Multimoney):
  /// null = igual que su principal; '' = en ninguna cuenta con intereses; si no, el id de la
  /// cuenta con intereses.
  final String? guardadoEn;

  /// (Versiones anteriores) tasa anual por subcuenta; ahora la tasa va en la cuenta con intereses.
  final double? tasaAnual;
  final List<MovAhorro> movimientos;

  double get saldo => saldoDe(movimientos);

  CuentaAhorro copiar({String? guardadoEn, bool heredarGuardado = false}) => CuentaAhorro(
    id: id,
    grupoId: grupoId,
    nombre: nombre,
    meta: meta,
    tasaAnual: tasaAnual,
    guardadoEn: heredarGuardado ? null : (guardadoEn ?? this.guardadoEn),
    movimientos: movimientos,
  );

  double get totalAportado => movimientos.fold(
    0,
    (s, m) =>
        s +
        switch (m.tipo) {
          TipoMovAhorro.aporte || TipoMovAhorro.saldoInicial => m.monto,
          TipoMovAhorro.retiro => -m.monto,
          TipoMovAhorro.rendimiento => 0,
        },
  );

  double get rendimientoTotal =>
      movimientos.where((m) => m.tipo == TipoMovAhorro.rendimiento).fold(0, (s, m) => s + m.monto);

  double aporteNetoEnMes(DateTime mes) => movimientos
      .where((m) => m.fecha.year == mes.year && m.fecha.month == mes.month)
      .fold(0, (s, m) => s + m.aporteNeto);

  Map<String, dynamic> toJson() => {
    'id': id,
    'grupoId': grupoId,
    'nombre': nombre,
    'meta': meta,
    'tasaAnual': tasaAnual,
    'guardadoEn': guardadoEn,
    'movimientos': movimientos.map((m) => m.toJson()).toList(),
  };

  factory CuentaAhorro.fromJson(Map<String, dynamic> j, {String? grupoId}) => CuentaAhorro(
    id: j['id'] as String,
    grupoId: (j['grupoId'] as String?) ?? grupoId ?? '',
    nombre: j['nombre'] as String,
    meta: (j['meta'] as num?)?.toDouble(),
    tasaAnual: (j['tasaAnual'] as num?)?.toDouble(),
    guardadoEn: j['guardadoEn'] as String?,
    movimientos: [
      for (final m in (j['movimientos'] as List<dynamic>? ?? []))
        MovAhorro.fromJson(m as Map<String, dynamic>),
    ],
  );
}

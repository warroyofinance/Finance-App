/// Cuentas donde está el dinero: bancos y efectivo.
enum TipoCuentaDinero {
  banco('Cuenta bancaria'),
  efectivo('Efectivo');

  const TipoCuentaDinero(this.nombre);

  final String nombre;
}

/// Con qué se pagó o se recibió un movimiento. Es el nombre de uno de los métodos de pago
/// que se configuran en Configuración → Cuentas (ej. "SINPE Móvil").
typedef MetodoPago = String;

const metodosPagoIniciales = <MetodoPago>[
  'Efectivo',
  'SINPE Móvil',
  'Tarjeta de débito',
  'Tarjeta de crédito',
  'Transferencia',
];

/// Lee un método guardado; los archivos viejos guardaban el nombre del enum (ej. "sinpe").
MetodoPago? metodoDesdeJson(Object? v) => switch (v) {
  null || '' => null,
  'efectivo' => 'Efectivo',
  'sinpe' => 'SINPE Móvil',
  'tarjetaDebito' => 'Tarjeta de débito',
  'tarjetaCredito' => 'Tarjeta de crédito',
  'transferencia' => 'Transferencia',
  final String s => s,
  _ => null,
};

class CuentaDinero {
  CuentaDinero({
    required this.id,
    required this.nombre,
    required this.tipo,
    this.entidad = '',
    this.saldoInicial = 0,
    this.archivada = false,
  });

  final String id;
  final String nombre;
  final TipoCuentaDinero tipo;

  /// Banco o app (ej. "BCR", "BN", "Multimoney").
  final String entidad;

  /// Lo que tenía la cuenta cuando se empezó a usar la app.
  final double saldoInicial;

  /// Ya no se usa, pero se conserva su historial.
  final bool archivada;

  CuentaDinero copiar({bool? archivada}) => CuentaDinero(
    id: id,
    nombre: nombre,
    tipo: tipo,
    entidad: entidad,
    saldoInicial: saldoInicial,
    archivada: archivada ?? this.archivada,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'tipo': tipo.name,
    'entidad': entidad,
    'saldoInicial': saldoInicial,
    'archivada': archivada,
  };

  factory CuentaDinero.fromJson(Map<String, dynamic> j) => CuentaDinero(
    id: j['id'] as String,
    nombre: j['nombre'] as String,
    tipo: j['tipo'] == 'efectivo' ? TipoCuentaDinero.efectivo : TipoCuentaDinero.banco,
    entidad: (j['entidad'] as String?) ?? '',
    saldoInicial: (j['saldoInicial'] as num?)?.toDouble() ?? 0,
    archivada: (j['archivada'] as bool?) ?? false,
  );
}

/// Pasar dinero de una cuenta a otra (ej. sacar efectivo del cajero). No es ingreso ni gasto.
class Traspaso {
  Traspaso({
    required this.id,
    required this.desdeId,
    required this.haciaId,
    required this.monto,
    required this.fecha,
    this.nota = '',
  });

  final String id;
  final String desdeId;
  final String haciaId;
  final double monto;
  final DateTime fecha;
  final String nota;

  Map<String, dynamic> toJson() => {
    'id': id,
    'desdeId': desdeId,
    'haciaId': haciaId,
    'monto': monto,
    'fecha': fecha.toIso8601String(),
    'nota': nota,
  };

  factory Traspaso.fromJson(Map<String, dynamic> j) => Traspaso(
    id: j['id'] as String,
    desdeId: j['desdeId'] as String,
    haciaId: j['haciaId'] as String,
    monto: (j['monto'] as num).toDouble(),
    fecha: DateTime.parse(j['fecha'] as String),
    nota: (j['nota'] as String?) ?? '',
  );
}

import 'cuenta.dart';

enum TipoMovimiento { ingreso, egreso }

/// Por dónde se mandó o llegó una transferencia.
enum MedioTransferencia {
  sinpe('SINPE Móvil'),
  bancaria('Transferencia Bancaria');

  const MedioTransferencia(this.nombre);

  final String nombre;
}

/// Datos de una transferencia (SINPE Móvil o bancaria). El movimiento sigue siendo un gasto
/// (enviada) o un ingreso (recibida), así cuenta igual en el disponible y los presupuestos.
class Transferencia {
  const Transferencia({required this.medio, this.nombre = '', this.telefono = '', this.iban = ''});

  final MedioTransferencia medio;

  /// Contacto (SINPE) o titular de la cuenta (bancaria).
  final String nombre;
  final String telefono;
  final String iban;

  Map<String, dynamic> toJson() => {
    'medio': medio.name,
    if (nombre.isNotEmpty) 'nombre': nombre,
    if (telefono.isNotEmpty) 'telefono': telefono,
    if (iban.isNotEmpty) 'iban': iban,
  };

  static Transferencia? fromJson(Object? j) {
    if (j is! Map) return null;
    return Transferencia(
      medio: MedioTransferencia.values.asNameMap()[j['medio']] ?? MedioTransferencia.sinpe,
      nombre: (j['nombre'] as String?) ?? '',
      telefono: (j['telefono'] as String?) ?? '',
      iban: (j['iban'] as String?) ?? '',
    );
  }
}

class Movimiento {
  Movimiento({
    required this.id,
    required this.tipo,
    required this.monto,
    required this.categoria,
    required this.fecha,
    this.descripcion = '',
    this.cuentaId,
    this.metodo,
    this.montoOriginal,
    this.monedaOriginal,
    this.tipoCambio,
    this.transferencia,
    this.diferencialDe,
  });

  final String id;
  final TipoMovimiento tipo;

  /// Siempre en la moneda principal de la app (lo que cuenta en todos los totales).
  final double monto;
  final String categoria;
  final DateTime fecha;
  final String descripcion;

  /// Cuenta de donde salió o a donde entró el dinero (null = sin cuenta).
  final String? cuentaId;
  final MetodoPago? metodo;

  /// Si se registró en otra moneda (ej. 2.99 USD), el monto y la moneda originales
  /// y el tipo de cambio usado para convertirlo.
  final double? montoOriginal;
  final String? monedaOriginal;
  final double? tipoCambio;

  /// Si fue un SINPE Móvil o una transferencia bancaria (enviada si es gasto, recibida si es
  /// ingreso).
  final Transferencia? transferencia;

  /// Id del pago del que esto es el diferencial cambiario (lo que el banco cobró de más, como
  /// gasto, o de menos, como ingreso).
  final String? diferencialDe;

  bool get esDiferencial => diferencialDe != null;

  bool get esIngreso => tipo == TipoMovimiento.ingreso;

  bool get enOtraMoneda => montoOriginal != null && monedaOriginal != null;

  Movimiento copiar({
    double? monto,
    DateTime? fecha,
    String? categoria,
    String? descripcion,
    MetodoPago? metodo,
  }) => Movimiento(
    id: id,
    tipo: tipo,
    monto: monto ?? this.monto,
    categoria: categoria ?? this.categoria,
    fecha: fecha ?? this.fecha,
    descripcion: descripcion ?? this.descripcion,
    cuentaId: cuentaId,
    metodo: metodo ?? this.metodo,
    montoOriginal: montoOriginal,
    monedaOriginal: monedaOriginal,
    tipoCambio: tipoCambio,
    transferencia: transferencia,
    diferencialDe: diferencialDe,
  );

  /// Copia con otro id (para "Duplicar").
  Movimiento duplicado(String nuevoId, DateTime nuevaFecha) => Movimiento(
    id: nuevoId,
    tipo: tipo,
    monto: monto,
    categoria: categoria,
    fecha: nuevaFecha,
    descripcion: descripcion,
    cuentaId: cuentaId,
    metodo: metodo,
    montoOriginal: montoOriginal,
    monedaOriginal: monedaOriginal,
    tipoCambio: tipoCambio,
    transferencia: transferencia,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'tipo': tipo.name,
    'monto': monto,
    'categoria': categoria,
    'fecha': fecha.toIso8601String(),
    'descripcion': descripcion,
    if (cuentaId != null) 'cuentaId': cuentaId,
    if (metodo != null) 'metodo': metodo,
    if (montoOriginal != null) 'montoOriginal': montoOriginal,
    if (monedaOriginal != null) 'monedaOriginal': monedaOriginal,
    if (tipoCambio != null) 'tipoCambio': tipoCambio,
    if (transferencia != null) 'transferencia': transferencia!.toJson(),
    if (diferencialDe != null) 'diferencialDe': diferencialDe,
  };

  factory Movimiento.fromJson(Map<String, dynamic> json) => Movimiento(
    id: json['id'] as String,
    tipo: TipoMovimiento.values.byName(json['tipo'] as String),
    monto: (json['monto'] as num).toDouble(),
    categoria: json['categoria'] as String,
    fecha: DateTime.parse(json['fecha'] as String),
    descripcion: (json['descripcion'] as String?) ?? '',
    cuentaId: json['cuentaId'] as String?,
    metodo: metodoDesdeJson(json['metodo']),
    montoOriginal: (json['montoOriginal'] as num?)?.toDouble(),
    monedaOriginal: json['monedaOriginal'] as String?,
    tipoCambio: (json['tipoCambio'] as num?)?.toDouble(),
    transferencia: Transferencia.fromJson(json['transferencia']),
    diferencialDe: json['diferencialDe'] as String?,
  );
}

/// Categoría de los diferenciales cambiarios.
const categoriaDiferencial = 'Diferencial Cambiario';

/// Categorías con las que arranca la app; se pueden cambiar en Configuración.
const categoriasIngresoBase = ['Salario', 'Negocio', 'Inversiones', 'Regalo', 'Otros ingresos'];

/// Para qué página es una categoría (Configuración → Categorías).
enum TipoCategoria {
  gasto('Gastos'),
  ingreso('Ingresos'),
  compra('Compras'),
  inventario('Inventario personal');

  const TipoCategoria(this.nombre);

  final String nombre;
}

const categoriasComprasBase = [
  'Tecnología',
  'Hogar',
  'Ropa y accesorios',
  'Vehículo',
  'Salud',
  'Entretenimiento',
  'Educación',
  'Viajes',
  'Regalos',
  'Otros',
];

const categoriasEgresoBase = [
  'Comida',
  'Transporte',
  'Vivienda',
  'Servicios',
  'Salud',
  'Entretenimiento',
  'Educación',
  'Ropa',
  'Deudas',
  'Otros gastos',
];

int _ultimoId = 0;

/// Id único y creciente (instante en microsegundos); sirve también para ordenar por creación.
String nuevoId() {
  final ahora = DateTime.now().microsecondsSinceEpoch;
  _ultimoId = ahora > _ultimoId ? ahora : _ultimoId + 1;
  return '$_ultimoId';
}

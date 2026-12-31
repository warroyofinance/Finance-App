import 'ahorro.dart';

// ───────────────────────────── Compras ─────────────────────────────

enum PrioridadCompra { alta, media, baja }

enum EstadoCompra { porComprar, aFuturo, comprada }

/// Algo que querés comprar. "Ahorrado" es solo un seguimiento de cuánto llevás juntado
/// (no mueve dinero); al marcarla como comprada se registra el gasto real.
class Compra {
  Compra({
    required this.id,
    required this.nombre,
    required this.precio,
    this.categoria = '',
    this.prioridad = PrioridadCompra.media,
    this.ahorrado = 0,
    this.fechaDeseada,
    this.estado = EstadoCompra.porComprar,
    this.precioFinal,
    this.fechaCompra,
    this.movimientoId,
    this.nota = '',
    this.imagen,
    this.link = '',
  });

  /// Dónde se puede comprar (opcional).
  final String link;

  final String id;
  final String nombre;
  final String categoria;
  final PrioridadCompra prioridad;

  /// Nombre del archivo de la foto en la carpeta de imágenes de la app.
  final String? imagen;
  final double precio;
  final double ahorrado;
  final DateTime? fechaDeseada;
  final EstadoCompra estado;
  final double? precioFinal;
  final DateTime? fechaCompra;
  final String? movimientoId;
  final String nota;

  double get faltante => (precio - ahorrado).clamp(0, double.infinity);

  Compra copiar({
    String? nombre,
    String? categoria,
    PrioridadCompra? prioridad,
    double? precio,
    double? ahorrado,
    DateTime? fechaDeseada,
    bool quitarFecha = false,
    EstadoCompra? estado,
    double? precioFinal,
    DateTime? fechaCompra,
    String? movimientoId,
    bool quitarCompra = false,
    String? nota,
    String? imagen,
    bool quitarImagen = false,
  }) => Compra(
    id: id,
    nombre: nombre ?? this.nombre,
    categoria: categoria ?? this.categoria,
    prioridad: prioridad ?? this.prioridad,
    precio: precio ?? this.precio,
    ahorrado: ahorrado ?? this.ahorrado,
    fechaDeseada: quitarFecha ? null : (fechaDeseada ?? this.fechaDeseada),
    estado: estado ?? this.estado,
    precioFinal: quitarCompra ? null : (precioFinal ?? this.precioFinal),
    fechaCompra: quitarCompra ? null : (fechaCompra ?? this.fechaCompra),
    movimientoId: quitarCompra ? null : (movimientoId ?? this.movimientoId),
    nota: nota ?? this.nota,
    imagen: quitarImagen ? null : (imagen ?? this.imagen),
    link: link,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'categoria': categoria,
    'prioridad': prioridad.name,
    'imagen': imagen,
    'precio': precio,
    'ahorrado': ahorrado,
    'fechaDeseada': fechaDeseada?.toIso8601String(),
    'estado': estado.name,
    'precioFinal': precioFinal,
    'fechaCompra': fechaCompra?.toIso8601String(),
    'movimientoId': movimientoId,
    'nota': nota,
    if (link.isNotEmpty) 'link': link,
  };

  factory Compra.fromJson(Map<String, dynamic> j) => Compra(
    id: j['id'] as String,
    nombre: j['nombre'] as String,
    categoria: (j['categoria'] as String?) ?? '',
    prioridad: PrioridadCompra.values.byName(j['prioridad'] as String),
    precio: (j['precio'] as num).toDouble(),
    ahorrado: (j['ahorrado'] as num?)?.toDouble() ?? 0,
    fechaDeseada: j['fechaDeseada'] == null ? null : DateTime.parse(j['fechaDeseada'] as String),
    estado: EstadoCompra.values.byName(j['estado'] as String),
    precioFinal: (j['precioFinal'] as num?)?.toDouble(),
    fechaCompra: j['fechaCompra'] == null ? null : DateTime.parse(j['fechaCompra'] as String),
    movimientoId: j['movimientoId'] as String?,
    nota: (j['nota'] as String?) ?? '',
    imagen: j['imagen'] as String?,
    link: (j['link'] as String?) ?? '',
  );
}

// ───────────────────────────── Salario ─────────────────────────────

class Deduccion {
  const Deduccion(this.nombre, this.porcentaje);

  final String nombre;
  final double porcentaje;

  Map<String, dynamic> toJson() => {'nombre': nombre, 'porcentaje': porcentaje};

  factory Deduccion.fromJson(Map<String, dynamic> j) =>
      Deduccion(j['nombre'] as String, (j['porcentaje'] as num).toDouble());
}

/// Deducciones de ley en Costa Rica (editables en la página de Salario).
const deduccionesBase = [
  Deduccion('Seguro de enfermedad y maternidad (SEM)', 5.5),
  Deduccion('Invalidez, vejez y muerte (IVM)', 4.33),
  Deduccion('Banco Popular', 1.0),
  Deduccion('Asociación Solidarista', 5.0),
];

enum FrecuenciaSalario { quincenal, mensual }

class ConfigSalario {
  const ConfigSalario({
    this.brutoMensual = 0,
    this.frecuencia = FrecuenciaSalario.quincenal,
    this.deducciones = deduccionesBase,
  });

  final double brutoMensual;
  final FrecuenciaSalario frecuencia;
  final List<Deduccion> deducciones;

  double get porcentajeDeducciones => deducciones.fold(0, (s, d) => s + d.porcentaje);

  /// Bruto de cada pago según la frecuencia.
  double get brutoPorPago =>
      frecuencia == FrecuenciaSalario.quincenal ? brutoMensual / 2 : brutoMensual;

  Map<String, dynamic> toJson() => {
    'brutoMensual': brutoMensual,
    'frecuencia': frecuencia.name,
    'deducciones': deducciones.map((d) => d.toJson()).toList(),
  };

  factory ConfigSalario.fromJson(Map<String, dynamic> j) => ConfigSalario(
    brutoMensual: (j['brutoMensual'] as num?)?.toDouble() ?? 0,
    frecuencia: FrecuenciaSalario.values.byName((j['frecuencia'] as String?) ?? 'quincenal'),
    deducciones: j['deducciones'] == null
        ? deduccionesBase
        : [
            for (final d in j['deducciones'] as List<dynamic>)
              Deduccion.fromJson(d as Map<String, dynamic>),
          ],
  );
}

/// Un pago de salario recibido. Se registra como ingreso (neto) en la categoría Salario.
class PagoSalario {
  PagoSalario({
    required this.id,
    required this.fecha,
    required this.bruto,
    required this.porcentajeDeducciones,
    this.bonos = 0,
    this.otros = 0,
    this.movimientoId,
    this.cuentaId,
  });

  final String id;
  final DateTime fecha;
  final double bruto;

  /// Cuenta donde se depositó.
  final String? cuentaId;

  /// Extras que también pagan cargas sociales (horas extra, bonos).
  final double bonos;

  /// Ingresos sin deducciones (viáticos, reintegros).
  final double otros;

  /// % de deducciones vigente cuando se registró (no cambia si luego editás la configuración).
  final double porcentajeDeducciones;
  final String? movimientoId;

  double get deducciones => (bruto + bonos) * porcentajeDeducciones / 100;

  double get neto => bruto + bonos - deducciones + otros;

  PagoSalario conMovimiento(String movimientoId) => PagoSalario(
    id: id,
    fecha: fecha,
    bruto: bruto,
    bonos: bonos,
    otros: otros,
    porcentajeDeducciones: porcentajeDeducciones,
    movimientoId: movimientoId,
    cuentaId: cuentaId,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'fecha': fecha.toIso8601String(),
    'bruto': bruto,
    'bonos': bonos,
    'otros': otros,
    'porcentajeDeducciones': porcentajeDeducciones,
    'movimientoId': movimientoId,
    if (cuentaId != null) 'cuentaId': cuentaId,
  };

  factory PagoSalario.fromJson(Map<String, dynamic> j) => PagoSalario(
    id: j['id'] as String,
    fecha: DateTime.parse(j['fecha'] as String),
    bruto: (j['bruto'] as num).toDouble(),
    bonos: (j['bonos'] as num?)?.toDouble() ?? 0,
    otros: (j['otros'] as num?)?.toDouble() ?? 0,
    porcentajeDeducciones: (j['porcentajeDeducciones'] as num).toDouble(),
    movimientoId: j['movimientoId'] as String?,
    cuentaId: j['cuentaId'] as String?,
  );
}

// ────────────────────────── Sobres bancarios ──────────────────────────

/// Sobre dentro de una cuenta bancaria ([bancoId] = id de la CuentaDinero): dinero apartado
/// para algo. Depositar lo retiene (sale del disponible, no es gasto); retirar lo libera;
/// pagar un gasto con el sobre no toca el disponible.
class Sobre {
  Sobre({
    required this.id,
    required this.bancoId,
    required this.nombre,
    this.meta,
    this.objetivo = '',
    this.fechaObjetivo,
    this.emoji = '',
    List<MovAhorro>? movimientos,
  }) : movimientos = movimientos ?? [];

  final String id;
  final String bancoId;
  final String nombre;

  /// Monto objetivo (cuánto se quiere juntar).
  final double? meta;

  /// Para qué es (ej. "Frenillos de los niños").
  final String objetivo;
  final DateTime? fechaObjetivo;

  /// Ícono corto (ej. 🚍); vacío = el ícono de sobre.
  final String emoji;
  final List<MovAhorro> movimientos;

  double get saldo => saldoDe(movimientos);

  /// 0..1 respecto a la meta (null si no tiene meta).
  double? get progreso => meta == null || meta! <= 0 ? null : (saldo / meta!).clamp(0, 1);

  Sobre copiar({String? nombre, double? meta, bool quitarMeta = false}) => Sobre(
    id: id,
    bancoId: bancoId,
    nombre: nombre ?? this.nombre,
    meta: quitarMeta ? null : (meta ?? this.meta),
    objetivo: objetivo,
    fechaObjetivo: fechaObjetivo,
    emoji: emoji,
    movimientos: movimientos,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'bancoId': bancoId,
    'nombre': nombre,
    'meta': meta,
    'objetivo': objetivo,
    'fechaObjetivo': fechaObjetivo?.toIso8601String(),
    'emoji': emoji,
    'movimientos': movimientos.map((m) => m.toJson()).toList(),
  };

  factory Sobre.fromJson(Map<String, dynamic> j) => Sobre(
    id: j['id'] as String,
    bancoId: j['bancoId'] as String,
    nombre: j['nombre'] as String,
    meta: (j['meta'] as num?)?.toDouble(),
    objetivo: (j['objetivo'] as String?) ?? '',
    fechaObjetivo: j['fechaObjetivo'] == null
        ? null
        : DateTime.tryParse(j['fechaObjetivo'] as String),
    emoji: (j['emoji'] as String?) ?? '',
    movimientos: [
      for (final m in (j['movimientos'] as List<dynamic>? ?? []))
        MovAhorro.fromJson(m as Map<String, dynamic>),
    ],
  );
}

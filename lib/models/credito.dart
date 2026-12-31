import 'dart:math' as math;

/// Préstamo (con intereses) o compra a cuotas (tasa 0, ej. "Tasa 0 a 12 meses").
enum TipoCredito {
  prestamo('Préstamo'),
  cuotas('Compra a cuotas');

  const TipoCredito(this.nombre);

  final String nombre;
}

/// Cómo va una cuota del plan de pagos.
enum EstadoCuota {
  pagada('Pagada'),
  parcial('Parcial'),
  pendiente('Pendiente'),
  vencida('Vencida');

  const EstadoCuota(this.nombre);

  final String nombre;
}

/// Un pago hecho a un crédito: (parte de) una cuota o una amortización extraordinaria
/// (solo capital). Queda ligado al gasto que se registró en Movimientos.
class PagoCredito {
  PagoCredito({
    required this.id,
    required this.fecha,
    required this.capital,
    required this.interes,
    this.seguro = 0,
    this.extra = false,
    this.numeroCuota,
    this.movimientoId,
  });

  final String id;
  final DateTime fecha;

  /// Lo que bajó la deuda.
  final double capital;
  final double interes;

  /// Seguros u otros cargos incluidos en la cuota (no bajan la deuda).
  final double seguro;

  /// Amortización extraordinaria (no es parte de ninguna cuota).
  final bool extra;

  /// Cuota del plan a la que corresponde (1, 2, 3...). Varios pagos pueden completar una.
  final int? numeroCuota;
  final String? movimientoId;

  double get total => capital + interes + seguro;

  PagoCredito copiar({
    double? capital,
    double? interes,
    double? seguro,
    DateTime? fecha,
    int? numeroCuota,
  }) => PagoCredito(
    id: id,
    fecha: fecha ?? this.fecha,
    capital: capital ?? this.capital,
    interes: interes ?? this.interes,
    seguro: seguro ?? this.seguro,
    extra: extra,
    numeroCuota: numeroCuota ?? this.numeroCuota,
    movimientoId: movimientoId,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'fecha': fecha.toIso8601String(),
    'capital': capital,
    'interes': interes,
    if (seguro != 0) 'seguro': seguro,
    'extra': extra,
    if (numeroCuota != null) 'numeroCuota': numeroCuota,
    'movimientoId': movimientoId,
  };

  factory PagoCredito.fromJson(Map<String, dynamic> j) => PagoCredito(
    id: j['id'] as String,
    fecha: DateTime.parse(j['fecha'] as String),
    capital: (j['capital'] as num).toDouble(),
    interes: (j['interes'] as num?)?.toDouble() ?? 0,
    seguro: (j['seguro'] as num?)?.toDouble() ?? 0,
    extra: (j['extra'] as bool?) ?? false,
    numeroCuota: j['numeroCuota'] as int?,
    movimientoId: j['movimientoId'] as String?,
  );
}

/// Fila de la tabla de amortización proyectada.
typedef FilaAmortizacion = ({
  int numero,
  DateTime fecha,
  double cuota,
  double interes,
  double capital,
  double seguro,
  double saldo,
});

/// Fila del plan de pagos: cuotas ya pagadas (con lo pagado), la actual y las que faltan.
/// [numero] es null en las amortizaciones extraordinarias.
typedef FilaPlan = ({
  int? numero,
  DateTime fecha,
  double pago,
  double interes,
  double capital,
  double seguro,
  double saldo,
  double pagado,
  EstadoCuota estado,
});

class Credito {
  Credito({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.monto,
    required this.plazoMeses,
    required this.primerPago,
    required this.cuota,
    this.tasaAnual = 0,
    this.entidad = '',
    this.categoria = 'Deudas',
    this.nota = '',
    this.numero = '',
    this.producto = '',
    this.moneda,
    this.valorBien,
    this.seguroMensual = 0,
    List<PagoCredito>? pagos,
  }) : pagos = pagos ?? [];

  final String id;
  final String nombre;
  final TipoCredito tipo;

  /// Lo que se prestó (monto financiado) o el precio de la compra.
  final double monto;

  /// Tasa de interés anual en % (0 en compras a cuotas sin intereses).
  final double tasaAnual;
  final int plazoMeses;

  /// Fecha de la primera cuota; las demás caen el mismo día cada mes.
  final DateTime primerPago;

  /// Cuota mensual total (incluye [seguroMensual] si el banco lo cobra dentro de la cuota).
  final double cuota;

  /// Banco o tienda.
  final String entidad;

  /// Categoría del gasto al pagar las cuotas.
  final String categoria;
  final String nota;

  /// Número de crédito, operación o cotización.
  final String numero;

  /// Vehículo o producto que se financia.
  final String producto;

  /// 'USD' si el crédito es en dólares (los montos del crédito van en esa moneda).
  final String? moneda;

  /// Valor del bien (ej. precio del carro); el monto financiado puede ser menor (prima).
  final double? valorBien;

  /// Seguros u otros cargos fijos incluidos en cada cuota.
  final double seguroMensual;
  final List<PagoCredito> pagos;

  double get tasaMensual => tasaAnual / 12 / 100;

  /// Parte de la cuota que va a interés + capital.
  double get cuotaAmortizacion => math.max(0, cuota - seguroMensual);

  /// Cuota fija de un préstamo (sistema francés): igual todos los meses.
  static double calcularCuota(double monto, double tasaAnual, int meses) {
    if (meses <= 0) return monto;
    final r = tasaAnual / 12 / 100;
    if (r == 0) return monto / meses;
    return monto * r / (1 - math.pow(1 + r, -meses));
  }

  double get capitalPagado => pagos.fold(0, (s, p) => s + p.capital);

  double get interesPagado => pagos.fold(0, (s, p) => s + p.interes);

  double get seguroPagado => pagos.fold(0, (s, p) => s + p.seguro);

  double get totalPagado => capitalPagado + interesPagado + seguroPagado;

  double get saldo => math.max(0, monto - capitalPagado);

  bool get cancelado => saldo < 0.01;

  List<PagoCredito> get pagosOrdenados => [...pagos]..sort((a, b) => b.fecha.compareTo(a.fecha));

  List<PagoCredito> _pagosDeCuota(int n) =>
      pagos.where((p) => !p.extra && p.numeroCuota == n).toList();

  /// Lo pagado de la cuota [n] (interés + capital + seguro).
  double pagadoEnCuota(int n) => _pagosDeCuota(n).fold(0, (s, p) => s + p.total);

  bool _cuotaCompleta(int n) {
    final pagado = pagadoEnCuota(n);
    if (pagado <= 0) return false;
    return pagado >= cuota - 1 || cancelado;
  }

  /// Número de la cuota que toca pagar (la primera que no está completa).
  int get cuotaActual {
    var n = 1;
    while (_cuotaCompleta(n) && n < 2000) {
      n++;
    }
    return n;
  }

  int get cuotasPagadas {
    var c = 0;
    final hasta = pagos
        .where((p) => !p.extra)
        .fold<int>(0, (m, p) => math.max(m, p.numeroCuota ?? 0));
    for (var n = 1; n <= hasta; n++) {
      if (_cuotaCompleta(n)) c++;
    }
    return c;
  }

  /// Fecha de la cuota número [n] (desde 0), respetando meses cortos.
  DateTime fechaCuota(int n) {
    final mes = DateTime(primerPago.year, primerPago.month + n);
    final ultimo = DateTime(mes.year, mes.month + 1, 0).day;
    return DateTime(mes.year, mes.month, math.min(primerPago.day, ultimo));
  }

  /// Cuándo toca la próxima cuota (null si ya se canceló).
  DateTime? get proximaCuota => cancelado ? null : fechaCuota(cuotaActual - 1);

  /// Interés que falta de la cuota actual (sobre el saldo al empezar esa cuota).
  double get interesProximaCuota {
    final ps = _pagosDeCuota(cuotaActual);
    final capitalYa = ps.fold<double>(0, (s, p) => s + p.capital);
    final interesYa = ps.fold<double>(0, (s, p) => s + p.interes);
    return math.max(0, (saldo + capitalYa) * tasaMensual - interesYa);
  }

  double get _seguroPendienteCuota {
    final ya = _pagosDeCuota(cuotaActual).fold<double>(0, (s, p) => s + p.seguro);
    return math.max(0, seguroMensual - ya);
  }

  /// Cómo se reparte un pago de [monto] de la cuota actual: primero seguros, luego interés y
  /// el resto a capital.
  ({double interes, double capital, double seguro}) repartirCuota(double monto) {
    final seguro = math.min(_seguroPendienteCuota, monto);
    final interes = math.min(interesProximaCuota, monto - seguro);
    return (interes: interes, capital: math.min(monto - seguro - interes, saldo), seguro: seguro);
  }

  /// Lo que falta de la cuota actual (la última puede ser menor).
  double get proximaCuotaMonto {
    if (cancelado) return 0;
    final faltaCuota = cuota - pagadoEnCuota(cuotaActual);
    final paraCancelar = saldo + interesProximaCuota + _seguroPendienteCuota;
    return math.max(0, math.min(faltaCuota, paraCancelar));
  }

  /// Cuotas que faltan desde el saldo actual con la cuota actual. La primera fila es lo que
  /// falta de la cuota actual (puede estar a medio pagar).
  List<FilaAmortizacion> get proyeccion {
    final filas = <FilaAmortizacion>[];
    if (cancelado) return filas;
    var saldo = this.saldo;
    var n = cuotaActual - 1;
    // Cuota actual (lo que falta).
    final primera = repartirCuota(proximaCuotaMonto);
    if (cuotaAmortizacion <= saldo * tasaMensual && primera.capital <= 0) return filas;
    saldo -= primera.capital;
    filas.add((
      numero: n + 1,
      fecha: fechaCuota(n),
      cuota: primera.capital + primera.interes + primera.seguro,
      interes: primera.interes,
      capital: primera.capital,
      seguro: primera.seguro,
      saldo: saldo < 0.01 ? 0 : saldo,
    ));
    n++;
    while (saldo > 0.01 && filas.length < 600) {
      final interes = saldo * tasaMensual;
      // Si la cuota no alcanza ni para el interés, la deuda nunca baja.
      if (cuotaAmortizacion <= interes) break;
      final capital = math.min(cuotaAmortizacion - interes, saldo);
      saldo -= capital;
      filas.add((
        numero: n + 1,
        fecha: fechaCuota(n),
        cuota: capital + interes + seguroMensual,
        interes: interes,
        capital: capital,
        seguro: seguroMensual,
        saldo: saldo < 0.01 ? 0 : saldo,
      ));
      n++;
    }
    return filas;
  }

  int get cuotasRestantes => proyeccion.length;

  /// Intereses que faltan por pagar si se sigue con la misma cuota.
  double get interesPendiente => proyeccion.fold(0, (s, f) => s + f.interes);

  /// Plan de pagos completo: lo pagado (por cuota y abonos extra) y lo que falta.
  List<FilaPlan> planDePagos(DateTime hoy) {
    final dia = DateTime(hoy.year, hoy.month, hoy.day);
    final actual = cancelado ? null : cuotaActual;
    // Pasado: cuotas con pagos (menos la actual) y abonos extra, en orden de fecha.
    final numeros = {
      for (final p in pagos)
        if (!p.extra && p.numeroCuota != null && p.numeroCuota != actual) p.numeroCuota!,
    }.toList()..sort();
    final eventos = <(DateTime, int?, List<PagoCredito>)>[
      for (final n in numeros) (fechaCuota(n - 1), n, _pagosDeCuota(n)),
      for (final p in pagos)
        if (p.extra) (p.fecha, null, [p]),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final filas = <FilaPlan>[];
    var saldo = monto;
    for (final (fecha, n, ps) in eventos) {
      final capital = ps.fold<double>(0, (s, p) => s + p.capital);
      final interes = ps.fold<double>(0, (s, p) => s + p.interes);
      final seguro = ps.fold<double>(0, (s, p) => s + p.seguro);
      final pagado = capital + interes + seguro;
      saldo -= capital;
      final completa = n == null || _cuotaCompleta(n);
      filas.add((
        numero: n,
        fecha: fecha,
        pago: pagado,
        interes: interes,
        capital: capital,
        seguro: seguro,
        saldo: math.max(0, saldo),
        pagado: pagado,
        estado: completa ? EstadoCuota.pagada : EstadoCuota.parcial,
      ));
    }
    // Lo que falta (la cuota actual incluye lo ya abonado a ella).
    for (final (i, f) in proyeccion.indexed) {
      final yaPagado = i == 0 && actual != null ? pagadoEnCuota(actual) : 0.0;
      final ps = i == 0 && actual != null ? _pagosDeCuota(actual) : const <PagoCredito>[];
      final estado = yaPagado > 0
          ? EstadoCuota.parcial
          : (f.fecha.isBefore(dia) ? EstadoCuota.vencida : EstadoCuota.pendiente);
      filas.add((
        numero: f.numero,
        fecha: f.fecha,
        pago: f.cuota + yaPagado,
        interes: f.interes + ps.fold<double>(0, (s, p) => s + p.interes),
        capital: f.capital + ps.fold<double>(0, (s, p) => s + p.capital),
        seguro: f.seguro + ps.fold<double>(0, (s, p) => s + p.seguro),
        saldo: f.saldo,
        pagado: yaPagado,
        estado: estado == EstadoCuota.parcial && f.fecha.isBefore(dia)
            ? EstadoCuota.vencida
            : estado,
      ));
    }
    return filas;
  }

  Credito copiar({
    String? nombre,
    TipoCredito? tipo,
    double? monto,
    double? tasaAnual,
    int? plazoMeses,
    DateTime? primerPago,
    double? cuota,
    String? entidad,
    String? categoria,
    String? nota,
    List<PagoCredito>? pagos,
  }) => Credito(
    id: id,
    nombre: nombre ?? this.nombre,
    tipo: tipo ?? this.tipo,
    monto: monto ?? this.monto,
    tasaAnual: tasaAnual ?? this.tasaAnual,
    plazoMeses: plazoMeses ?? this.plazoMeses,
    primerPago: primerPago ?? this.primerPago,
    cuota: cuota ?? this.cuota,
    entidad: entidad ?? this.entidad,
    categoria: categoria ?? this.categoria,
    nota: nota ?? this.nota,
    numero: numero,
    producto: producto,
    moneda: moneda,
    valorBien: valorBien,
    seguroMensual: seguroMensual,
    pagos: pagos ?? this.pagos,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'tipo': tipo.name,
    'monto': monto,
    'tasaAnual': tasaAnual,
    'plazoMeses': plazoMeses,
    'primerPago': primerPago.toIso8601String(),
    'cuota': cuota,
    'entidad': entidad,
    'categoria': categoria,
    'nota': nota,
    if (numero.isNotEmpty) 'numero': numero,
    if (producto.isNotEmpty) 'producto': producto,
    if (moneda != null) 'moneda': moneda,
    if (valorBien != null) 'valorBien': valorBien,
    if (seguroMensual != 0) 'seguroMensual': seguroMensual,
    'pagos': pagos.map((p) => p.toJson()).toList(),
  };

  factory Credito.fromJson(Map<String, dynamic> j) {
    final pagos = ((j['pagos'] as List<dynamic>?) ?? const [])
        .map((p) => PagoCredito.fromJson(p as Map<String, dynamic>))
        .toList();
    // Versiones anteriores: cada pago que no era extra era una cuota completa, en orden.
    final sinNumero = pagos.where((p) => !p.extra && p.numeroCuota == null).toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
    if (sinNumero.isNotEmpty) {
      var n = pagos.fold<int>(0, (m, p) => math.max(m, p.numeroCuota ?? 0));
      for (final p in sinNumero) {
        pagos[pagos.indexOf(p)] = p.copiar(numeroCuota: ++n);
      }
    }
    return Credito(
      id: j['id'] as String,
      nombre: j['nombre'] as String,
      tipo: TipoCredito.values.asNameMap()[j['tipo']] ?? TipoCredito.prestamo,
      monto: (j['monto'] as num).toDouble(),
      tasaAnual: (j['tasaAnual'] as num?)?.toDouble() ?? 0,
      plazoMeses: j['plazoMeses'] as int,
      primerPago: DateTime.parse(j['primerPago'] as String),
      cuota: (j['cuota'] as num).toDouble(),
      entidad: (j['entidad'] as String?) ?? '',
      categoria: (j['categoria'] as String?) ?? 'Deudas',
      nota: (j['nota'] as String?) ?? '',
      numero: (j['numero'] as String?) ?? '',
      producto: (j['producto'] as String?) ?? '',
      moneda: j['moneda'] as String?,
      valorBien: (j['valorBien'] as num?)?.toDouble(),
      seguroMensual: (j['seguroMensual'] as num?)?.toDouble() ?? 0,
      pagos: pagos,
    );
  }
}

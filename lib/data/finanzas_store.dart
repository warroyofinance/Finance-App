import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/ahorro.dart';
import '../models/apunte.dart';
import '../models/credito.dart';
import '../models/cuenta.dart';
import '../models/financiero.dart';
import '../models/inventario.dart';
import '../models/movimiento.dart';
import '../models/pago_cobro.dart';
import '../models/presupuesto.dart';
import '../util/disco.dart';
import '../util/formato.dart';
import '../util/importar.dart';
import '../util/ortografia.dart';
import '../util/tema.dart';
import '../util/tipo_cambio.dart';

/// Resumen de un mes para gráficos.
typedef ResumenMes = ({DateTime mes, double ingresos, double gastos});

enum TipoPresupuesto { gasto, ingreso, ahorro }

/// Estado de toda la app. Se guarda como un archivo JSON en la carpeta de datos de la app.
///
/// Reglas del dinero:
/// - Solo los movimientos (ingresos/gastos) son dinero ganado o gastado.
/// - Ahorros y sobres son dinero RETENIDO: aportar/depositar lo aparta del disponible pero
///   NO es gasto (sigue siendo tuyo); retirar lo libera. Dinero total = disponible + retenido.
/// - Pagar/cobrar algo (abono a un pago pendiente, pago mensual, compra, salario, gasto con
///   sobre) registra el movimiento real y queda ligado a él: borrar ese movimiento deshace
///   el origen.
/// - Retirar de un ahorro "por reintegrar" crea un pago pendiente; sus abonos vuelven al
///   ahorro (quedan retenidos otra vez), no son gasto.
/// - Los traspasos entre cuentas (ej. sacar efectivo) no son ingreso ni gasto.
/// - Los intereses de una cuenta con intereses se muestran aparte y no cambian el disponible.
class FinanzasStore extends ChangeNotifier {
  final List<Movimiento> _movimientos = [];
  final List<LineaPresupuesto> _lineas = [];
  final List<GrupoAhorro> _grupos = [];
  final List<CuentaAhorro> _cuentas = [];
  final List<PagoCobro> _pagosCobros = [];
  final List<PagoMensual> _pagosMensuales = [];
  final List<Compra> _compras = [];
  ConfigSalario _configSalario = const ConfigSalario();
  final List<PagoSalario> _pagosSalario = [];
  final List<CuentaDinero> _cuentasDinero = [];
  final List<Traspaso> _traspasos = [];
  final List<Sobre> _sobres = [];
  final List<Credito> _creditos = [];
  final List<Articulo> _articulos = [];
  final List<Apunte> _apuntes = [];
  final List<FuenteImportacion> _fuentes = [];
  final List<String> _catIngreso = [...categoriasIngresoBase];
  final List<String> _catEgreso = [...categoriasEgresoBase];
  final List<String> _catCompras = [...categoriasComprasBase];
  final List<String> _catInventario = [...categoriasInventarioBase];
  final List<MetodoPago> _metodosPago = [...metodosPagoIniciales];
  String _nombreUsuario = '';

  /// Foto de perfil como PNG (256 px) en base64, para que viaje junto con los datos.
  String? _fotoPerfil;

  // Ajustes de la app (no se borran con "Borrar todos los datos").
  TemaApp _tema = TemaApp.verde;

  /// Las 3 páginas de la barra de abajo en el teléfono (Inicio y Más quedan fijos).
  List<String> _barraMovil = [...barraMovilInicial];

  /// Ocultar los montos en Inicio (el ojo de la tarjeta del saldo).
  bool _ocultarMontos = false;
  Moneda _moneda = Moneda.colones;
  bool _ortografia = true;
  Set<Diccionario> _diccionarios = {...Diccionario.values};
  TipoCambio? _tipoCambio;

  /// API key de Google AI Studio para el asistente de Carga de datos.
  String _claveGemini = '';
  bool actualizandoTipoCambio = false;

  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);

  /// Archivo de datos (ruta relativa dentro del disco de la app) y su carpeta real en la
  /// computadora (null en la web).
  String? _rutaArchivo;
  String? _carpetaReal;

  /// Dónde se guardan los datos (archivos en la computadora, almacenamiento del navegador en
  /// la web).
  late final Disco disco = Disco(() async => (await carpetaBase()).path);
  bool cargando = true;

  // ═══════════════════════════ Lectura ═══════════════════════════

  DateTime get mes => _mes;
  String get nombreUsuario => _nombreUsuario;
  String? get fotoPerfil => _fotoPerfil;
  TemaApp get tema => _tema;
  Moneda get moneda => _moneda;
  bool get ortografia => _ortografia;
  Set<Diccionario> get diccionarios => Set.unmodifiable(_diccionarios);
  String? get rutaDatos => _carpetaReal;

  // ── Tipo de cambio ──

  TipoCambio? get tipoCambio => _tipoCambio;

  /// Colones por dólar que se usan para convertir (el de venta).
  double? get colonesPorDolar => _tipoCambio?.venta;

  /// Convierte [monto] en la moneda [codigo] ('USD'/'CRC') a la moneda principal.
  /// Si no hay tipo de cambio, devuelve el monto tal cual.
  double aPrincipal(double monto, String? codigo, {double? tipoCambio}) {
    final origen = Moneda.desdeCodigo(codigo);
    if (origen == null || origen == _moneda) return monto;
    final tc = tipoCambio ?? colonesPorDolar;
    if (tc == null || tc <= 0) return monto;
    return origen == Moneda.dolares ? monto * tc : monto / tc;
  }

  bool enMes(DateTime f, [DateTime? mes]) {
    final m = mes ?? _mes;
    return f.year == m.year && f.month == m.month;
  }

  // ── Movimientos ──

  List<Movimiento> get todos => List.unmodifiable(_movimientos);

  Movimiento? movimiento(String id) => _movimientos.where((m) => m.id == id).firstOrNull;

  List<String> categorias(TipoMovimiento tipo) =>
      List.unmodifiable(tipo == TipoMovimiento.ingreso ? _catIngreso : _catEgreso);

  List<Movimiento> get delMes =>
      _movimientos.where((m) => enMes(m.fecha)).toList()
        ..sort((a, b) => b.fecha.compareTo(a.fecha));

  List<Movimiento> delMesTipo(TipoMovimiento tipo) => delMes.where((m) => m.tipo == tipo).toList();

  double totalMes(TipoMovimiento tipo) => delMesTipo(tipo).fold(0, (s, m) => s + m.monto);

  double get ingresosMes => totalMes(TipoMovimiento.ingreso);

  double get egresosMes => totalMes(TipoMovimiento.egreso);

  double get balanceMes => ingresosMes - egresosMes;

  static List<MapEntry<String, double>> agruparPorCategoria(Iterable<Movimiento> lista) {
    final mapa = <String, double>{};
    for (final m in lista) {
      mapa[m.categoria] = (mapa[m.categoria] ?? 0) + m.monto;
    }
    return mapa.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  List<MapEntry<String, double>> porCategoria(TipoMovimiento tipo) =>
      agruparPorCategoria(delMesTipo(tipo));

  /// Los últimos [n] movimientos registrados (por orden de creación, sin importar el mes).
  List<Movimiento> recientes(int n) {
    final lista = [..._movimientos]
      ..sort((a, b) => (int.tryParse(b.id) ?? 0).compareTo(int.tryParse(a.id) ?? 0));
    return lista.take(n).toList();
  }

  /// Ingresos y gastos de los últimos [meses] meses, terminando en el mes actual.
  List<ResumenMes> resumenMensual(int meses) {
    final hoy = DateTime.now();
    return [
      for (var i = meses - 1; i >= 0; i--)
        () {
          final mes = DateTime(hoy.year, hoy.month - i);
          final delMes = _movimientos.where((m) => enMes(m.fecha, mes));
          return (
            mes: mes,
            ingresos: delMes.where((m) => m.esIngreso).fold<double>(0, (s, m) => s + m.monto),
            gastos: delMes.where((m) => !m.esIngreso).fold<double>(0, (s, m) => s + m.monto),
          );
        }(),
    ];
  }

  // ── Cuentas (bancos, efectivo) y traspasos ──

  List<CuentaDinero> get cuentasDinero => List.unmodifiable(_cuentasDinero);

  List<CuentaDinero> get cuentasActivas => _cuentasDinero.where((c) => !c.archivada).toList();

  CuentaDinero? cuentaDinero(String? id) =>
      id == null ? null : _cuentasDinero.where((c) => c.id == id).firstOrNull;

  List<Traspaso> get traspasos => [..._traspasos]..sort((a, b) => b.fecha.compareTo(a.fecha));

  /// Saldo real de la cuenta: saldo inicial + ingresos − gastos ± traspasos.
  double saldoCuenta(String id) {
    final c = cuentaDinero(id);
    var total = c?.saldoInicial ?? 0;
    for (final m in _movimientos) {
      if (m.cuentaId == id) total += m.esIngreso ? m.monto : -m.monto;
    }
    for (final t in _traspasos) {
      if (t.haciaId == id) total += t.monto;
      if (t.desdeId == id) total -= t.monto;
    }
    return total;
  }

  /// Parte del saldo de la cuenta que está apartada en sus sobres.
  double enSobresDeCuenta(String id) => sobresDe(id).fold(0, (s, x) => s + x.saldo);

  // ── Disponible, retenido y total ──

  /// Saldos iniciales de todas las cuentas de dinero.
  double get _saldosInicialesCuentas => _cuentasDinero.fold(0, (s, c) => s + c.saldoInicial);

  /// Dinero libre (fuera de ahorros y sobres) antes de [limite]; null = todo.
  ///
  /// Se recorre en orden de fecha y cada ahorro/sobre lleva cuánto de lo que tiene salió
  /// realmente del disponible ("respaldado"):
  /// - Aportar desde que empezó el registro en la app (el primer movimiento) aparta el monto
  ///   completo, así cualquier cambio en un gasto o ingreso se refleja en el disponible.
  /// - Los aportes anteriores a eso (ahorros viejos) solo apartan lo que había libre; si el
  ///   disponible estaba en 0 no lo dejan negativo (quedan "sin respaldo").
  /// - Retirar desde que empezó el registro devuelve el monto completo al disponible (la plata
  ///   entra a la cuenta aunque se haya ahorrado antes de usar la app). Los retiros anteriores
  ///   a eso solo devuelven lo respaldado (así no mueven los saldos viejos).
  /// - Pagar un gasto con un sobre libera el monto completo (el gasto ya lo restó).
  /// - Pasar entre ahorros mueve también lo respaldado.
  double disponibleHasta(DateTime? limite) => _recorrerDisponible(limite).$1;

  /// Lo que hay en ahorros y sobres que no salió del disponible registrado.
  double get retenidoSinRespaldo => _recorrerDisponible(null).$2;

  (double, double) _recorrerDisponible(DateTime? limite) {
    bool incluye(DateTime f) => limite == null || f.isBefore(limite);
    // (fecha, orden en el día, movimiento de la app o (id del ahorro/sobre, mov)).
    // En el mismo día: primero los ingresos, después los movimientos de ahorros y sobres en el
    // orden en que se registraron, y por último los gastos.
    final eventos =
        <(DateTime, int, Movimiento?, String?, MovAhorro?)>[
          for (final m in _movimientos)
            if (incluye(m.fecha)) (m.fecha, m.esIngreso ? 0 : 2, m, null, null),
          for (final (id, movs) in [
            for (final c in _cuentas) (c.id, c.movimientos),
            for (final s in _sobres) (s.id, s.movimientos),
          ])
            for (final m in movs)
              if (incluye(m.fecha) &&
                  (m.tipo == TipoMovAhorro.aporte || m.tipo == TipoMovAhorro.retiro))
                (m.fecha, 1, null, id, m),
        ]..sort((a, b) {
          final f = a.$1.compareTo(b.$1);
          if (f != 0) return f;
          final o = a.$2.compareTo(b.$2);
          if (o != 0 || a.$5 == null || b.$5 == null) return o;
          // Mismo día: por orden de registro (los id crecen con el tiempo).
          return (int.tryParse(a.$5!.id) ?? 0).compareTo(int.tryParse(b.$5!.id) ?? 0);
        });
    // Inicio del registro en la app: el día del primer movimiento.
    final primero = _movimientos.isEmpty
        ? null
        : _movimientos.map((m) => m.fecha).reduce((a, b) => a.isBefore(b) ? a : b);
    final inicio = primero == null ? null : DateTime(primero.year, primero.month, primero.day);
    var libre = _saldosInicialesCuentas;
    final respaldado = <String, double>{};
    final enTransito = <String, double>{};
    // Aporte de un traspaso que llegó antes que su retiro: a quién acreditar.
    final esperando = <String, String>{};
    for (final (_, _, mov, id, m) in eventos) {
      if (mov != null) {
        libre += mov.esIngreso ? mov.monto : -mov.monto;
        continue;
      }
      final r = respaldado[id!] ?? 0;
      final t = m!.transferenciaId;
      if (m.tipo == TipoMovAhorro.aporte) {
        if (t != null) {
          if (enTransito.containsKey(t)) {
            respaldado[id] = r + enTransito.remove(t)!;
          } else {
            esperando[t] = id;
          }
        } else {
          final viejo = inicio == null || m.fecha.isBefore(inicio);
          final retiene = viejo ? m.monto.clamp(0.0, libre > 0 ? libre : 0.0) : m.monto;
          libre -= retiene;
          respaldado[id] = r + retiene;
        }
      } else {
        final deLoRespaldado = m.monto < r ? m.monto : r;
        respaldado[id] = r - deLoRespaldado;
        if (t != null) {
          final destino = esperando.remove(t);
          if (destino != null) {
            respaldado[destino] = (respaldado[destino] ?? 0) + deLoRespaldado;
          } else {
            enTransito[t] = deLoRespaldado;
          }
        } else {
          // Gasto pagado con un sobre: el gasto ya lo restó del disponible. Retiro desde que
          // empezó el registro: entra completo, aunque parte sea de lo ahorrado antes.
          final viejo = inicio == null || m.fecha.isBefore(inicio);
          libre += m.movimientoId != null || !viejo ? m.monto : deLoRespaldado;
        }
      }
    }
    final totalRespaldado = respaldado.values.fold<double>(0, (a, b) => a + b);
    final sinRespaldo = totalRetenido - totalRespaldado;
    return (libre, sinRespaldo > 0.005 ? sinRespaldo : 0);
  }

  /// Disponible libre de hoy (lo registrado hasta hoy). Es la única fuente para "disponible"
  /// en toda la app: no depende del mes que se esté mirando.
  double get disponible => disponibleActual;

  /// Disponible de HOY (lo registrado hasta hoy, sin importar el mes que se esté mirando).
  double get disponibleActual {
    final h = DateTime.now();
    return disponibleHasta(DateTime(h.year, h.month, h.day + 1));
  }

  /// Disponible al cierre del mes seleccionado.
  double get disponibleAlCierreMes => disponibleHasta(DateTime(_mes.year, _mes.month + 1));

  double get patrimonioNeto =>
      dineroTotal + totalPendiente(TipoPagoCobro.cobro) - totalPendiente(TipoPagoCobro.pago);

  // ── Presupuestos ──

  /// Líneas de presupuesto de un tipo (gasto, ingreso o ahorro).
  List<LineaPresupuesto> lineas(TipoPresupuesto tipo) =>
      _lineas.where((l) => l.tipo == tipo.name).toList();

  /// Lo que toca de una línea en [mes], convertido a la moneda principal.
  double planLinea(LineaPresupuesto l, DateTime mes) => aPrincipal(l.enMes(mes), l.moneda);

  /// Plan por categoría (o subcuenta) para [mes] (por defecto el seleccionado).
  /// Incluye las categorías con líneas aunque ese mes no les toque nada.
  Map<String, double> presupuestos(TipoPresupuesto tipo, [DateTime? mes]) {
    final m = mes ?? _mes;
    final mapa = <String, double>{};
    for (final l in lineas(tipo)) {
      mapa[l.clave] = (mapa[l.clave] ?? 0) + planLinea(l, m);
    }
    return mapa;
  }

  /// Lo real del mes seleccionado para una línea de presupuesto
  /// (gastado, recibido o aportado neto a la subcuenta).
  double realPresupuesto(TipoPresupuesto tipo, String clave) => switch (tipo) {
    TipoPresupuesto.gasto => delMesTipo(
      TipoMovimiento.egreso,
    ).where((m) => m.categoria == clave).fold(0, (s, m) => s + m.monto),
    TipoPresupuesto.ingreso => delMesTipo(
      TipoMovimiento.ingreso,
    ).where((m) => m.categoria == clave).fold(0, (s, m) => s + m.monto),
    TipoPresupuesto.ahorro => cuenta(clave)?.aporteNetoEnMes(_mes) ?? 0,
  };

  /// Lo real de una categoría/subcuenta en cualquier mes (para la vista anual).
  double realPresupuestoEn(TipoPresupuesto tipo, String clave, DateTime mes) => switch (tipo) {
    TipoPresupuesto.gasto || TipoPresupuesto.ingreso =>
      _movimientos
          .where(
            (m) =>
                m.categoria == clave &&
                enMes(m.fecha, mes) &&
                m.esIngreso == (tipo == TipoPresupuesto.ingreso),
          )
          .fold(0, (s, m) => s + m.monto),
    TipoPresupuesto.ahorro => cuenta(clave)?.aporteNetoEnMes(mes) ?? 0,
  };

  ({double plan, double real}) totalPresupuesto(TipoPresupuesto tipo) {
    final p = presupuestos(tipo);
    return (
      plan: p.values.fold(0, (s, v) => s + v),
      real: p.keys.fold(0, (s, k) => s + realPresupuesto(tipo, k)),
    );
  }

  // ── Ahorros ──

  List<GrupoAhorro> get grupos => List.unmodifiable(_grupos);

  GrupoAhorro? grupo(String id) => _grupos.where((g) => g.id == id).firstOrNull;

  List<CuentaAhorro> cuentasDe(String grupoId) =>
      _cuentas.where((c) => c.grupoId == grupoId).toList();

  /// Todas las subcuentas, con el nombre de su principal (para elegir en listas).
  List<(GrupoAhorro, CuentaAhorro)> get todasLasSubcuentas => [
    for (final g in _grupos)
      for (final c in cuentasDe(g.id)) (g, c),
  ];

  CuentaAhorro? cuenta(String id) => _cuentas.where((c) => c.id == id).firstOrNull;

  GrupoAhorro? grupoDeCuenta(String cuentaId) {
    final c = cuenta(cuentaId);
    return c == null ? null : grupo(c.grupoId);
  }

  /// Lo que tienen las subcuentas propias del principal.
  double totalGrupo(String grupoId) => cuentasDe(grupoId).fold(0, (s, c) => s + c.saldo);

  /// Total retenido en subcuentas de un tipo; null = todos los tipos. (Sin intereses.)
  double totalAhorros(TipoCuenta? tipo) =>
      _grupos.where((g) => tipo == null || g.tipo == tipo).fold(0, (s, g) => s + totalGrupo(g.id));

  /// Ahorros guardados dentro de una cuenta con intereses (ej. lo que está en Multimoney).
  List<GrupoAhorro> gruposGuardadosEn(String grupoInteresId) =>
      _grupos.where((g) => g.grupoInteresId == grupoInteresId).toList();

  /// Cuenta con intereses donde está el dinero de la subcuenta (la suya o la de su principal).
  String? guardadoEfectivo(CuentaAhorro c) {
    final g = c.guardadoEn;
    if (g == null) return grupo(c.grupoId)?.grupoInteresId;
    return g.isEmpty ? null : g;
  }

  /// Subcuentas de otros principales cuyo dinero está guardado en esta cuenta con intereses.
  List<CuentaAhorro> subcuentasGuardadasEn(String grupoInteresId) => _cuentas
      .where((c) => c.grupoId != grupoInteresId && guardadoEfectivo(c) == grupoInteresId)
      .toList();

  /// Elige exactamente qué subcuentas están guardadas en la cuenta con intereses.
  Future<void> setGuardadasEn(String grupoInteresId, Set<String> cuentaIds) async {
    for (var i = 0; i < _cuentas.length; i++) {
      final c = _cuentas[i];
      if (c.grupoId == grupoInteresId) continue;
      final esta = guardadoEfectivo(c) == grupoInteresId;
      if (cuentaIds.contains(c.id) && !esta) {
        _cuentas[i] = c.copiar(guardadoEn: grupoInteresId);
      } else if (!cuentaIds.contains(c.id) && esta) {
        _cuentas[i] = c.copiar(guardadoEn: '');
      }
    }
    await _cambio();
  }

  /// Capital de una cuenta con intereses: sus subcuentas + los ahorros guardados en ella.
  double capitalCuentaInteres(String grupoInteresId) =>
      totalGrupo(grupoInteresId) +
      subcuentasGuardadasEn(grupoInteresId).fold(0, (s, c) => s + c.saldo);

  List<GrupoAhorro> get cuentasConInteres =>
      _grupos.where((g) => g.tipo == TipoCuenta.intereses).toList();

  double get interesesCerrados => cuentasConInteres.fold(0, (s, g) => s + g.interesCerrado);

  double get interesesAcumuladosAbiertos =>
      cuentasConInteres.fold(0, (s, g) => s + (g.interesAbierto?.monto ?? 0));

  /// Lo que hay hoy en los ahorros (y en las cuentas con intereses), sin inversiones.
  /// Cada subcuenta cuenta solo lo que tiene (nunca negativo), aunque deba reintegros.
  double get ahorroActual => _grupos
      .where((g) => g.tipo != TipoCuenta.inversion)
      .expand((g) => cuentasDe(g.id))
      .fold(0, (s, c) => s + (c.saldo > 0 ? c.saldo : 0));

  /// Intereses generados (meses cerrados + lo acumulado del mes abierto).
  double get interesesGenerados => interesesCerrados + interesesAcumuladosAbiertos;

  // ── Pagos y cobros ──

  PagoCobro? pagoCobro(String id) => _pagosCobros.where((p) => p.id == id).firstOrNull;

  List<PagoCobro> pagosCobros(TipoPagoCobro tipo, {required bool completados}) {
    final lista = _pagosCobros.where((p) => p.tipo == tipo && p.completado == completados).toList();
    if (completados) {
      lista.sort(
        (a, b) =>
            (b.fechaCompletado ?? b.vencimiento).compareTo(a.fechaCompletado ?? a.vencimiento),
      );
    } else {
      // Los que no tienen fecha límite van al final.
      lista.sort((a, b) {
        if (a.sinVencimiento != b.sinVencimiento) return a.sinVencimiento ? 1 : -1;
        return a.vencimiento.compareTo(b.vencimiento);
      });
    }
    return lista;
  }

  /// Lo que falta pagar/cobrar (descuenta los abonos).
  double totalPendiente(TipoPagoCobro tipo) =>
      pagosCobros(tipo, completados: false).fold(0, (s, p) => s + p.pendiente);

  /// Pagos mensuales ordenados por día; los pausados al final.
  List<PagoMensual> get pagosMensuales => [..._pagosMensuales]
    ..sort((a, b) {
      if (a.activo != b.activo) return a.activo ? -1 : 1;
      return a.dia.compareTo(b.dia);
    });

  /// Pagos mensuales activos que faltan pagar en el mes seleccionado.
  List<PagoMensual> get mensualesPendientesMes =>
      pagosMensuales.where((p) => p.activo && !p.pagadoEn(_mes)).toList();

  /// Monto del pago mensual en la moneda principal (si es en dólares, al tipo de cambio de hoy).
  double montoMensual(PagoMensual p) => aPrincipal(p.monto, p.moneda);

  double get totalMensualesMes => _pagosMensuales
      .where((p) => p.activo || p.pagadoEn(_mes))
      .fold(0, (s, p) => s + montoMensual(p));

  // ── Financiero ──

  List<Compra> get compras => List.unmodifiable(_compras);

  ConfigSalario get configSalario => _configSalario;

  List<PagoSalario> get pagosSalario =>
      [..._pagosSalario]..sort((a, b) => b.fecha.compareTo(a.fecha));

  /// Cuentas bancarias que pueden tener sobres (las activas y las que ya tienen sobres).
  List<CuentaDinero> get cuentasConSobres => _cuentasDinero
      .where(
        (c) =>
            (c.tipo != TipoCuentaDinero.efectivo && !c.archivada) ||
            _sobres.any((s) => s.bancoId == c.id),
      )
      .toList();

  /// Todos los sobres (de todas las cuentas).
  List<Sobre> get sobres => List.unmodifiable(_sobres);

  List<Sobre> sobresDe(String cuentaId) => _sobres.where((s) => s.bancoId == cuentaId).toList();

  double get totalSobres => _sobres.fold(0, (s, x) => s + x.saldo);

  int get cantidadSobres => _sobres.length;

  // ── Créditos y cuotas ──

  /// Activos primero (por próxima cuota); los cancelados al final.
  List<Credito> get creditos => [..._creditos]
    ..sort((a, b) {
      if (a.cancelado != b.cancelado) return a.cancelado ? 1 : -1;
      return (a.proximaCuota ?? DateTime(9999)).compareTo(b.proximaCuota ?? DateTime(9999));
    });

  Credito? credito(String id) => _creditos.where((c) => c.id == id).firstOrNull;

  /// Lo que falta pagar de todos los créditos (solo capital).
  double get deudaCreditos => _creditos.fold(0, (s, c) => s + c.saldo);

  /// Créditos con una cuota que vence en el mes seleccionado y todavía no se pagó.
  List<Credito> get cuotasPendientesMes => _creditos.where((c) {
    final f = c.proximaCuota;
    return f != null && !f.isAfter(DateTime(_mes.year, _mes.month + 1, 0));
  }).toList();

  /// Suma de las cuotas mensuales de los créditos activos.
  double get cuotasMensuales => _creditos.where((c) => !c.cancelado).fold(0, (s, c) => s + c.cuota);

  // ── Agente IA ──

  /// Resumen de los datos para el asistente IA (texto). Usa la fecha real de hoy.
  String resumenParaIA() {
    final hoy = DateTime.now();
    final b = StringBuffer();
    String d(double v) => dinero(v);
    String f(DateTime x) => '${x.day}/${x.month}/${x.year}';
    b.writeln('Hoy: ${f(hoy)}. Moneda principal: ${_moneda.codigo}.');
    b.writeln(
      'Disponible libre: ${d(disponibleActual)}. Reservado en sobres: ${d(totalSobres)}. '
      'Ahorros: ${d(ahorroActual)} (+ intereses ${d(interesesGenerados)}). '
      'Dinero total: ${d(dineroTotal)}.',
    );
    if (_cuentasDinero.isNotEmpty) {
      b.writeln(
        'Cuentas: ${[for (final c in cuentasActivas) '${c.nombre} ${d(saldoCuenta(c.id))}'].join('; ')}.',
      );
    }
    for (final (etiqueta, mes) in [
      ('Este mes', DateTime(hoy.year, hoy.month)),
      ('Mes pasado', DateTime(hoy.year, hoy.month - 1)),
    ]) {
      final movs = _movimientos.where((m) => enMes(m.fecha, mes));
      final ingresos = movs.where((m) => m.esIngreso).fold<double>(0, (x, m) => x + m.monto);
      final porCategoria = <String, double>{};
      for (final m in movs.where((m) => !m.esIngreso)) {
        porCategoria[m.categoria] = (porCategoria[m.categoria] ?? 0) + m.monto;
      }
      final orden = porCategoria.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      b.writeln(
        '$etiqueta: ingresos ${d(ingresos)}, gastos '
        '${d(porCategoria.values.fold(0, (x, v) => x + v))}'
        '${orden.isEmpty ? '' : ' (${[for (final e in orden) '${e.key} ${d(e.value)}'].join(', ')})'}.',
      );
    }
    final linea = [
      for (final l in lineas(TipoPresupuesto.gasto))
        '${l.nombre.isEmpty ? l.clave : l.nombre} ${d(planLinea(l, hoy))}',
    ];
    if (linea.isNotEmpty) {
      b.writeln('Presupuesto de gastos este mes: ${linea.join(', ')}.');
    }
    if (_sobres.isNotEmpty) {
      b.writeln(
        'Sobres: ${[for (final x in _sobres) '${x.nombre} ${d(x.saldo)}${x.meta == null ? '' : ' de ${d(x.meta!)}'}${x.objetivo.isEmpty ? '' : ' (${x.objetivo})'}'].join('; ')}.',
      );
    }
    if (_grupos.isNotEmpty) {
      b.writeln(
        'Ahorros: ${[for (final g in _grupos) '${g.nombre} ${d(g.tipo == TipoCuenta.intereses ? capitalCuentaInteres(g.id) : totalGrupo(g.id))}'].join('; ')}.',
      );
    }
    final mensuales = [
      for (final p in pagosMensuales.where((p) => p.activo))
        '${p.concepto} día ${p.dia} ${d(montoMensual(p))}${p.pagadoEn(hoy) ? ' (pagado este mes)' : ' (pendiente este mes)'}',
    ];
    if (mensuales.isNotEmpty) {
      b.writeln('Pagos mensuales: ${mensuales.join('; ')}.');
    }
    final quincena = pagosDeQuincena(hoy);
    if (quincena.isNotEmpty) {
      b.writeln(
        'Pagos de esta quincena: ${[for (final q in quincena) '${q.concepto} ${f(q.fecha)} ${d(q.monto)} ${q.estado.nombre}'].join('; ')}.',
      );
    }
    final pagos = pagosCobros(TipoPagoCobro.pago, completados: false);
    final cobros = pagosCobros(TipoPagoCobro.cobro, completados: false);
    if (pagos.isNotEmpty) {
      b.writeln(
        'Deudas/pagos pendientes: ${[for (final p in pagos) '${p.concepto} falta ${d(p.pendiente)}${p.sinVencimiento ? '' : ' vence ${f(p.vencimiento)}'}'].join('; ')}.',
      );
    }
    if (cobros.isNotEmpty) {
      b.writeln(
        'Me deben: ${[for (final p in cobros) '${p.concepto} ${d(p.pendiente)}'].join('; ')}.',
      );
    }
    final creditosActivos = _creditos.where((c) => !c.cancelado);
    if (creditosActivos.isNotEmpty) {
      b.writeln(
        'Créditos: ${[for (final c in creditosActivos) '${c.nombre} saldo ${d(aPrincipal(c.saldo, c.moneda))}, cuota ${d(aPrincipal(c.cuota, c.moneda))}, ${c.tasaAnual}% anual, faltan ${c.cuotasRestantes} cuotas${c.proximaCuota == null ? '' : ', próxima ${f(c.proximaCuota!)}'}'].join('; ')}.',
      );
    }
    final compras = _compras.where((c) => c.estado != EstadoCompra.comprada);
    if (compras.isNotEmpty) {
      b.writeln(
        'Compras planeadas: ${[for (final c in compras) '${c.nombre} ${d(c.precio)} (ahorrado ${d(c.ahorrado)})'].join('; ')}.',
      );
    }
    final notas = _apuntes.where((a) => !a.completado);
    if (notas.isNotEmpty) {
      b.writeln(
        'Apuntes pendientes: ${[for (final a in notas) '${a.titulo}${a.recordatorio == null ? '' : ' (${f(a.recordatorio!)})'}'].join('; ')}.',
      );
    }
    final ultimos = recientes(15);
    if (ultimos.isNotEmpty) {
      b.writeln(
        'Últimos movimientos: ${[for (final m in ultimos) '${f(m.fecha)} ${m.esIngreso ? '+' : '-'}${d(m.monto)} ${m.categoria}${m.descripcion.isEmpty ? '' : ' (${m.descripcion})'}'].join('; ')}.',
      );
    }
    return b.toString();
  }

  // ── Quincena ──

  /// Quincena de [hoy]: del 1 al 14, o del 15 al último día del mes.
  static (DateTime, DateTime) quincenaDe(DateTime hoy) => hoy.day <= 14
      ? (DateTime(hoy.year, hoy.month, 1), DateTime(hoy.year, hoy.month, 14))
      : (DateTime(hoy.year, hoy.month, 15), DateTime(hoy.year, hoy.month + 1, 0));

  /// Pagos que vencen en la quincena de [hoy]: pagos mensuales, cuotas de créditos y pagos
  /// pendientes. Los mensuales y las cuotas muestran si ya se pagaron.
  List<PagoQuincena> pagosDeQuincena(DateTime hoy) {
    final (inicio, fin) = quincenaDe(hoy);
    bool enQuincena(DateTime f) => !f.isBefore(inicio) && !f.isAfter(fin);
    final dia = DateTime(hoy.year, hoy.month, hoy.day);
    EstadoPagoQuincena estado(bool pagado, DateTime f) => pagado
        ? EstadoPagoQuincena.pagado
        : (f.isBefore(dia) ? EstadoPagoQuincena.vencido : EstadoPagoQuincena.pendiente);
    final lista = <PagoQuincena>[
      for (final p in _pagosMensuales)
        if ((p.activo || p.pagadoEn(hoy)) && enQuincena(p.vencimientoEn(hoy)))
          PagoQuincena(
            concepto: p.concepto,
            fecha: p.vencimientoEn(hoy),
            monto: montoMensual(p),
            estado: estado(p.pagadoEn(hoy), p.vencimientoEn(hoy)),
            pagoMensualId: p.id,
            sobre: p.sobreId == null ? null : _sobres.where((x) => x.id == p.sobreId).firstOrNull,
          ),
      for (final c in _creditos)
        for (var n = 0; n < c.cuotasPagadas + c.cuotasRestantes; n++)
          if (enQuincena(c.fechaCuota(n)))
            PagoQuincena(
              concepto: 'Cuota ${n + 1} · ${c.nombre}',
              fecha: c.fechaCuota(n),
              monto: aPrincipal(c.cuotaActual == n + 1 ? c.proximaCuotaMonto : c.cuota, c.moneda),
              estado: estado(n + 1 < c.cuotaActual || c.cancelado, c.fechaCuota(n)),
              creditoId: c.id,
            ),
      for (final p in pagosCobros(TipoPagoCobro.pago, completados: false))
        if (!p.sinVencimiento && enQuincena(p.vencimiento))
          PagoQuincena(
            concepto: p.concepto,
            fecha: p.vencimiento,
            monto: p.pendiente,
            estado: estado(false, p.vencimiento),
            pagoCobroId: p.id,
          ),
    ]..sort((a, b) => a.fecha.compareTo(b.fecha));
    return lista;
  }

  // ── Historial de una cuenta ──

  /// De dónde viene un movimiento (sobre, pago, ahorro, crédito...), para mostrarlo en el
  /// historial de la cuenta. Null si es un movimiento suelto.
  String? relacionDe(String movimientoId) {
    for (final s in _sobres) {
      if (s.movimientos.any((m) => m.movimientoId == movimientoId)) return 'Sobre ${s.nombre}';
    }
    for (final p in _pagosMensuales) {
      if (p.pagos.containsValue(movimientoId)) return 'Pago mensual ${p.concepto}';
    }
    for (final p in _pagosCobros) {
      if (p.abonos.any((a) => a.movimientoId == movimientoId)) {
        return '${p.esPago ? 'Pago' : 'Cobro'} ${p.concepto}';
      }
    }
    for (final c in _creditos) {
      final pago = c.pagos.where((p) => p.movimientoId == movimientoId).firstOrNull;
      if (pago != null) {
        return pago.extra
            ? 'Crédito ${c.nombre} · abono extra'
            : 'Crédito ${c.nombre} · cuota ${pago.numeroCuota ?? ''}';
      }
    }
    for (final c in _compras) {
      if (c.movimientoId == movimientoId) return 'Compra ${c.nombre}';
    }
    if (_pagosSalario.any((p) => p.movimientoId == movimientoId)) return 'Salario';
    return null;
  }

  /// Todo lo que pasó en una cuenta, del más viejo al más nuevo, con el saldo después de cada
  /// movimiento: ingresos, gastos y traspasos (cambian el saldo) y lo que se reservó o liberó
  /// en sus sobres (no cambia el saldo de la cuenta, solo cuánto queda libre en ella).
  List<MovimientoCuenta> historialCuenta(String cuentaId) {
    final c = cuentaDinero(cuentaId);
    final filas = <MovimientoCuenta>[];
    for (final m in _movimientos.where((m) => m.cuentaId == cuentaId)) {
      filas.add(
        MovimientoCuenta(
          fecha: m.fecha,
          orden: m.id,
          concepto: m.descripcion.isEmpty ? m.categoria : '${m.categoria} · ${m.descripcion}',
          tipo: m.esIngreso ? TipoMovCuenta.ingreso : TipoMovCuenta.egreso,
          monto: m.monto,
          metodo: m.metodo,
          relacion: relacionDe(m.id),
          movimientoId: m.id,
        ),
      );
    }
    for (final t in _traspasos) {
      if (t.desdeId != cuentaId && t.haciaId != cuentaId) continue;
      final sale = t.desdeId == cuentaId;
      final otra = cuentaDinero(sale ? t.haciaId : t.desdeId)?.nombre ?? 'otra cuenta';
      filas.add(
        MovimientoCuenta(
          fecha: t.fecha,
          orden: t.id,
          concepto: sale ? 'Traspaso a $otra' : 'Traspaso desde $otra',
          tipo: sale ? TipoMovCuenta.traspasoSalida : TipoMovCuenta.traspasoEntrada,
          monto: t.monto,
          relacion: t.nota.isEmpty ? null : t.nota,
        ),
      );
    }
    for (final sobre in sobresDe(cuentaId)) {
      for (final m in sobre.movimientos) {
        // Los gastos pagados con el sobre ya aparecen como gasto de la cuenta.
        if (m.movimientoId != null) continue;
        if (m.tipo != TipoMovAhorro.aporte && m.tipo != TipoMovAhorro.retiro) continue;
        filas.add(
          MovimientoCuenta(
            fecha: m.fecha,
            orden: m.id,
            concepto: m.tipo == TipoMovAhorro.aporte
                ? 'Reservado en el sobre ${sobre.nombre}'
                : 'Liberado del sobre ${sobre.nombre}',
            tipo: m.tipo == TipoMovAhorro.aporte ? TipoMovCuenta.reserva : TipoMovCuenta.liberacion,
            monto: m.monto,
            relacion: 'Sobre ${sobre.nombre}',
          ),
        );
      }
    }
    filas.sort((a, b) {
      final f = a.fecha.compareTo(b.fecha);
      return f != 0 ? f : (int.tryParse(a.orden) ?? 0).compareTo(int.tryParse(b.orden) ?? 0);
    });
    var saldo = c?.saldoInicial ?? 0;
    return [for (final f in filas) f.conSaldo(saldo += f.efectoEnSaldo)];
  }

  // ── Apuntes ──

  /// Pendientes primero (por fecha de recordatorio), los completados al final.
  List<Apunte> get apuntes => [..._apuntes]
    ..sort((a, b) {
      if (a.completado != b.completado) return a.completado ? 1 : -1;
      final fa = a.recordatorio ?? DateTime(9999);
      final fb = b.recordatorio ?? DateTime(9999);
      final f = fa.compareTo(fb);
      return f != 0 ? f : b.fecha.compareTo(a.fecha);
    });

  /// Pendientes con recordatorio vencido o en los próximos 15 días (o los más recientes sin
  /// fecha), para Inicio.
  List<Apunte> apuntesProximos(DateTime hoy) {
    final limite = DateTime(hoy.year, hoy.month, hoy.day + 15);
    final pendientes = apuntes.where((a) => !a.completado).toList();
    final conFecha = pendientes.where(
      (a) => a.recordatorio != null && !a.recordatorio!.isAfter(limite),
    );
    final sinFecha = pendientes.where((a) => a.recordatorio == null);
    return [...conFecha, ...sinFecha].take(4).toList();
  }

  Future<void> guardarApunte(Apunte a) async {
    final i = _apuntes.indexWhere((x) => x.id == a.id);
    if (i >= 0) {
      _apuntes[i] = a;
    } else {
      _apuntes.add(a);
    }
    await _cambio();
  }

  Future<void> eliminarApunte(String id) async {
    _apuntes.removeWhere((a) => a.id == id);
    await _cambio();
  }

  // ── Inventario personal ──

  List<Articulo> get inventario =>
      [..._articulos]..sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));

  /// Categorías base + las que ya se usan.
  /// Las de Configuración + las que ya usan los artículos.
  List<String> get categoriasInventario =>
      {..._catInventario, ..._articulos.map((a) => a.categoria)}.toList();

  double get valorInventario => _articulos.fold(0, (s, a) => s + a.valor);

  // ── Carga de datos ──

  String get claveGemini => _claveGemini;

  /// Bancos y aplicaciones de donde se cargan archivos.
  List<FuenteImportacion> get fuentesImportacion => List.unmodifiable(_fuentes);

  FuenteImportacion? fuente(String? id) =>
      id == null ? null : _fuentes.where((f) => f.id == id).firstOrNull;

  /// Ya hay un movimiento igual (mismo día, tipo y monto, y la misma cuenta si ambos la tienen).
  bool esDuplicado({
    required DateTime fecha,
    required TipoMovimiento tipo,
    required double monto,
    String? cuentaId,
  }) => _movimientos.any(
    (m) =>
        m.tipo == tipo &&
        (m.monto - monto).abs() < 0.005 &&
        m.fecha.year == fecha.year &&
        m.fecha.month == fecha.month &&
        m.fecha.day == fecha.day &&
        (m.cuentaId == null || cuentaId == null || m.cuentaId == cuentaId),
  );

  static String _normalDescripcion(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[0-9*#/\-]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Categoría usada la última vez con una descripción parecida (ej. "WALMART ESCAZU 123"
  /// → "Comida"), para no tener que elegirla cada vez al importar.
  String? categoriaSugerida(String descripcion, TipoMovimiento tipo) {
    final d = _normalDescripcion(descripcion);
    if (d.isEmpty) return null;
    final primera = d.split(' ').first;
    Movimiento? parecido;
    for (final m in _movimientos) {
      if (m.tipo != tipo || m.descripcion.isEmpty) continue;
      final otra = _normalDescripcion(m.descripcion);
      if (otra == d) return m.categoria;
      if (primera.length >= 4 && otra.split(' ').first == primera) {
        if (parecido == null || m.fecha.isAfter(parecido.fecha)) parecido = m;
      }
    }
    return parecido?.categoria;
  }

  /// Dinero apartado (sobres + ahorros). No es gasto: sigue siendo tuyo, solo está reservado.
  double get totalRetenido => totalSobres + totalAhorros(null);

  /// Todo tu dinero = disponible + retenido.
  double get dineroTotal => disponible + totalRetenido;

  // ═════════════════════════ Persistencia ═════════════════════════

  /// Carga los datos de la carpeta de la app o, con [carpeta], de una subcarpeta
  /// (cada cuenta de la nube tiene la suya: `usuarios/<uid>`).
  /// El archivo de datos estaba vacío o dañado al cargarlo (se siguió sin datos).
  bool archivoDanado = false;

  Future<void> cargar({String? carpeta}) async {
    cargando = true;
    _limpiar();
    final dir = carpeta ?? '';
    final ruta = _rutaArchivo = unir([dir, 'finanzas.json']);
    _carpetaReal = await disco.rutaReal(dir);
    var texto = await disco.leer(ruta);
    if (texto == null && carpeta == null && !kIsWeb) {
      // Antes de llamarse "Wallet" la app guardaba sus datos en ...\finanzas_flutter.
      final sep = Platform.pathSeparator;
      final anterior = File(
        '${Directory(_carpetaReal!).parent.path}${sep}finanzas_flutter${sep}finanzas.json',
      );
      if (await anterior.exists()) {
        texto = await anterior.readAsString();
        await disco.escribir(ruta, texto);
      }
    }
    archivoDanado = false;
    if (texto != null) {
      try {
        _desdeJson(jsonDecode(texto));
      } catch (_) {
        // Vacío o a medias (ej. se cerró la app mientras guardaba): se aparta para no perderlo
        // y se sigue sin datos; con cuenta, la nube los vuelve a bajar.
        archivoDanado = true;
        _limpiar();
        if (texto.trim().isNotEmpty) {
          final ahora = DateTime.now();
          await disco.escribir(
            unir([dir, 'finanzas-danado-${ahora.millisecondsSinceEpoch}.json']),
            texto,
          );
        }
      }
    }
    _aplicarAjustes();
    cargando = false;
    notifyListeners();
    // Tipo de cambio del día (en segundo plano; si no hay internet se queda el último).
    final tc = _tipoCambio;
    final hoy = DateTime.now();
    if (tc == null ||
        (!tc.manual &&
            !(tc.fecha.year == hoy.year &&
                tc.fecha.month == hoy.month &&
                tc.fecha.day == hoy.day))) {
      actualizarTipoCambio();
    }
  }

  /// Consulta el tipo de cambio del BCCR. Devuelve false si no se pudo (sin internet).
  Future<bool> actualizarTipoCambio() async {
    actualizandoTipoCambio = true;
    notifyListeners();
    final tc = await consultarTipoCambioBCCR();
    actualizandoTipoCambio = false;
    if (tc != null) _tipoCambio = tc;
    await _cambio();
    return tc != null;
  }

  /// Tipo de cambio escrito a mano (se mantiene hasta que se actualice desde el BCCR).
  Future<void> setTipoCambioManual(double venta, {double? compra}) async {
    _tipoCambio = TipoCambio(
      compra: compra ?? venta,
      venta: venta,
      fecha: DateTime.now(),
      manual: true,
    );
    await _cambio();
  }

  void _aplicarAjustes() {
    monedaActual = _moneda;
    CorrectorOrtografico.instancia
      ..activo = _ortografia
      ..diccionarios = {..._diccionarios};
  }

  Map<String, dynamic> _ajustesJson() => {
    'tema': _tema.name,
    'barraMovil': _barraMovil,
    if (_ocultarMontos) 'ocultarMontos': true,
    'moneda': _moneda.name,
    'ortografia': _ortografia,
    'diccionarios': [for (final d in _diccionarios) d.name],
    if (_tipoCambio != null) 'tipoCambio': _tipoCambio!.toJson(),
    if (_claveGemini.isNotEmpty) 'claveGemini': _claveGemini,
  };

  void _ajustesDesdeJson(Map<String, dynamic> j) {
    _tema = TemaApp.desde(j['tema'] as String?);
    final barra = (j['barraMovil'] as List<dynamic>?)?.cast<String>();
    _barraMovil = barra != null && barra.length == 3 ? barra : [...barraMovilInicial];
    _ocultarMontos = (j['ocultarMontos'] as bool?) ?? false;
    _moneda = Moneda.values.asNameMap()[j['moneda']] ?? Moneda.colones;
    _ortografia = (j['ortografia'] as bool?) ?? true;
    final dics = (j['diccionarios'] as List<dynamic>?)?.cast<String>();
    _diccionarios = dics == null
        ? {...Diccionario.values}
        : {for (final d in dics) ?Diccionario.values.asNameMap()[d]};
    if (j['tipoCambio'] != null) {
      _tipoCambio = TipoCambio.fromJson(j['tipoCambio'] as Map<String, dynamic>);
    }
    _claveGemini = (j['claveGemini'] as String?) ?? '';
  }

  Map<String, dynamic> _aJson() => {
    'version': 5,
    'ajustes': _ajustesJson(),
    'nombreUsuario': _nombreUsuario,
    'fotoPerfil': _fotoPerfil,
    'categoriasIngreso': _catIngreso,
    'categoriasEgreso': _catEgreso,
    'categoriasCompras': _catCompras,
    'categoriasInventario': _catInventario,
    'metodosPago': _metodosPago,
    'movimientos': _movimientos.map((m) => m.toJson()).toList(),
    'lineasPresupuesto': _lineas.map((l) => l.toJson()).toList(),
    'grupos': _grupos.map((g) => g.toJson()).toList(),
    'cuentas': _cuentas.map((c) => c.toJson()).toList(),
    'pagosCobros': _pagosCobros.map((p) => p.toJson()).toList(),
    'pagosMensuales': _pagosMensuales.map((p) => p.toJson()).toList(),
    'compras': _compras.map((c) => c.toJson()).toList(),
    'configSalario': _configSalario.toJson(),
    'pagosSalario': _pagosSalario.map((p) => p.toJson()).toList(),
    'cuentasDinero': _cuentasDinero.map((c) => c.toJson()).toList(),
    'traspasos': _traspasos.map((t) => t.toJson()).toList(),
    'sobres': _sobres.map((s) => s.toJson()).toList(),
    'creditos': _creditos.map((c) => c.toJson()).toList(),
    'inventario': _articulos.map((a) => a.toJson()).toList(),
    'apuntes': _apuntes.map((a) => a.toJson()).toList(),
    'fuentesImportacion': _fuentes.map((f) => f.toJson()).toList(),
  };

  /// Acepta el formato actual y los anteriores
  /// (v1: lista de movimientos; v2: sin principales; v3: bancos separados de las cuentas).
  void _desdeJson(Object? data) {
    _limpiar();
    if (data is List) {
      _movimientos.addAll(data.map((e) => Movimiento.fromJson(e as Map<String, dynamic>)));
      return;
    }
    if (data is! Map<String, dynamic>) throw const FormatException('Archivo no válido');
    List<Map<String, dynamic>> lista(String k) =>
        ((data[k] as List<dynamic>?) ?? const []).cast<Map<String, dynamic>>();
    final version = (data['version'] as int?) ?? 2;

    if (data['ajustes'] != null) _ajustesDesdeJson(data['ajustes'] as Map<String, dynamic>);
    _nombreUsuario = (data['nombreUsuario'] as String?) ?? '';
    _fotoPerfil = data['fotoPerfil'] as String?;
    if (data['metodosPago'] != null) {
      _metodosPago
        ..clear()
        ..addAll((data['metodosPago'] as List<dynamic>).cast<String>());
    }
    if (data['categoriasIngreso'] != null) {
      _catIngreso
        ..clear()
        ..addAll((data['categoriasIngreso'] as List<dynamic>).cast<String>());
    }
    if (data['categoriasEgreso'] != null) {
      _catEgreso
        ..clear()
        ..addAll((data['categoriasEgreso'] as List<dynamic>).cast<String>());
    }
    _movimientos.addAll(lista('movimientos').map(Movimiento.fromJson));

    _lineas.addAll(lista('lineasPresupuesto').map(LineaPresupuesto.fromJson));
    // v2–v4: un monto mensual por categoría → línea mensual desde enero de este año.
    final pres = (data['presupuestos'] as Map<String, dynamic>?) ?? {};
    void migrar(TipoPresupuesto t, String clave, Object? monto) => _lineas.add(
      LineaPresupuesto(
        id: nuevoId(),
        tipo: t.name,
        clave: clave,
        monto: (monto as num).toDouble(),
        periodicidad: Periodicidad.mensual,
        inicio: DateTime(DateTime.now().year),
      ),
    );
    if (version < 3) {
      pres.forEach((k, v) => migrar(TipoPresupuesto.gasto, k, v));
    } else if (version < 5) {
      for (final t in TipoPresupuesto.values) {
        (pres[t.name] as Map<String, dynamic>? ?? {}).forEach((k, v) => migrar(t, k, v));
      }
    }

    _grupos.addAll(lista('grupos').map(GrupoAhorro.fromJson));
    for (final j in lista('cuentas')) {
      if (j['grupoId'] != null) {
        _cuentas.add(CuentaAhorro.fromJson(j));
        continue;
      }
      // v2: cuentas sueltas con tipo → van a un principal "Ahorros" o "Inversiones".
      final tipo = j['tipo'] == 'inversion' ? TipoCuenta.inversion : TipoCuenta.ahorro;
      var g = _grupos.where((g) => g.tipo == tipo).firstOrNull;
      if (g == null) {
        g = GrupoAhorro(
          id: nuevoId(),
          nombre: tipo == TipoCuenta.ahorro ? 'Ahorros' : 'Inversiones',
          tipo: tipo,
        );
        _grupos.add(g);
      }
      _cuentas.add(CuentaAhorro.fromJson(j, grupoId: g.id));
    }

    for (final j in lista('pagosCobros')) {
      final p = PagoCobro.fromJson(j);
      if (version < 3 && j['recurrente'] == true && p.esPago) {
        // v2: los pagos "recurrentes" pasan a ser pagos mensuales (solo los que seguían pendientes).
        if (!p.completado) {
          _pagosMensuales.add(
            PagoMensual(
              id: p.id,
              concepto: p.concepto,
              contraparte: p.contraparte,
              monto: p.monto,
              dia: p.vencimiento.day,
              categoria: p.categoria,
            ),
          );
        }
        continue;
      }
      _pagosCobros.add(p);
    }
    _pagosMensuales.addAll(lista('pagosMensuales').map(PagoMensual.fromJson));
    _compras.addAll(lista('compras').map(Compra.fromJson));
    if (data['configSalario'] != null) {
      _configSalario = ConfigSalario.fromJson(data['configSalario'] as Map<String, dynamic>);
    }
    _pagosSalario.addAll(lista('pagosSalario').map(PagoSalario.fromJson));
    _cuentasDinero.addAll(lista('cuentasDinero').map(CuentaDinero.fromJson));
    _creditos.addAll(lista('creditos').map(Credito.fromJson));
    _articulos.addAll(lista('inventario').map(Articulo.fromJson));
    _apuntes.addAll(lista('apuntes').map(Apunte.fromJson));
    _fuentes.addAll(lista('fuentesImportacion').map(FuenteImportacion.fromJson));
    // Antes eran "perfiles" sueltos: pasan a ser bancos con sus columnas ya configuradas.
    for (final p in lista('perfilesImportacion').map(PerfilImportacion.fromJson)) {
      if (_fuentes.any((f) => f.nombre.toLowerCase() == p.nombre.toLowerCase())) continue;
      _fuentes.add(
        FuenteImportacion(
          id: 'perfil-${p.nombre}',
          nombre: p.nombre,
          tipo: TipoFuente.banco,
          formato: FormatoArchivo.csv,
          cuentaId: p.cuentaId,
          columnas: p,
        ),
      );
    }
    void cargarCategorias(List<String> destino, String clave, Iterable<String> enUso) {
      if (data[clave] != null) {
        destino
          ..clear()
          ..addAll((data[clave] as List<dynamic>).cast<String>());
      }
      // Las que ya se usaban (ej. escritas a mano en una compra) quedan en la lista.
      for (final c in enUso) {
        if (c.trim().isNotEmpty && !destino.contains(c)) destino.add(c);
      }
    }

    cargarCategorias(_catCompras, 'categoriasCompras', _compras.map((c) => c.categoria));
    cargarCategorias(_catInventario, 'categoriasInventario', _articulos.map((a) => a.categoria));
    // v3: los "bancos" de los sobres pasan a ser cuentas bancarias (mismo id).
    for (final b in lista('bancos')) {
      if (_cuentasDinero.any((c) => c.id == b['id'])) continue;
      _cuentasDinero.add(
        CuentaDinero(
          id: b['id'] as String,
          nombre: b['nombre'] as String,
          tipo: TipoCuentaDinero.banco,
          entidad: b['nombre'] as String,
        ),
      );
    }
    _traspasos.addAll(lista('traspasos').map(Traspaso.fromJson));
    _sobres.addAll(lista('sobres').map(Sobre.fromJson));
  }

  void _limpiar() {
    _movimientos.clear();
    _lineas.clear();
    _grupos.clear();
    _cuentas.clear();
    _pagosCobros.clear();
    _pagosMensuales.clear();
    _compras.clear();
    _configSalario = const ConfigSalario();
    _pagosSalario.clear();
    _cuentasDinero.clear();
    _traspasos.clear();
    _sobres.clear();
    _creditos.clear();
    _articulos.clear();
    _apuntes.clear();
    _fuentes.clear();
    _catIngreso
      ..clear()
      ..addAll(categoriasIngresoBase);
    _catEgreso
      ..clear()
      ..addAll(categoriasEgresoBase);
    _metodosPago
      ..clear()
      ..addAll(metodosPagoIniciales);
    _catCompras
      ..clear()
      ..addAll(categoriasComprasBase);
    _catInventario
      ..clear()
      ..addAll(categoriasInventarioBase);
    _nombreUsuario = '';
    _fotoPerfil = null;
  }

  /// Carpeta de datos de la app (en pruebas, una temporal).
  Future<Directory> Function() carpetaBase = carpetaDeDatos;

  /// Se llama después de guardar cada cambio (la nube lo usa para subir los datos).
  VoidCallback? alGuardar;

  Future<void> _cambio() async {
    notifyListeners();
    final ruta = _rutaArchivo;
    if (ruta == null) return;
    await disco.escribir(ruta, jsonEncode(_aJson()));
    alGuardar?.call();
  }

  /// Todos los datos como texto (lo que se sube a la nube).
  String get datosTexto => jsonEncode(_aJson());

  /// Carpeta de los datos actuales dentro del disco de la app (null si no hay archivo).
  String? get carpetaDatos {
    final r = _rutaArchivo;
    if (r == null) return null;
    final i = r.lastIndexOf('/');
    return i < 0 ? '' : r.substring(0, i);
  }

  /// Reemplaza todos los datos por los que vienen de la nube.
  Future<void> reemplazarDatos(String texto) async {
    _desdeJson(jsonDecode(texto));
    _aplicarAjustes();
    await _cambio();
  }

  /// Al cerrar sesión: saca los datos de la memoria (el archivo queda en su carpeta).
  void cerrarDatos() {
    alGuardar = null;
    _limpiar();
    _rutaArchivo = null;
    _carpetaReal = null;
    cargando = true;
    notifyListeners();
  }

  /// Todos los datos como respaldo legible.
  String get respaldoTexto => const JsonEncoder.withIndent('  ').convert(_aJson());

  /// Reemplaza todos los datos por los del respaldo. Si el texto no es válido, no cambia nada.
  Future<void> importar(String texto) async {
    final data = jsonDecode(texto);
    final respaldo = _aJson();
    try {
      _desdeJson(data);
    } catch (_) {
      _desdeJson(respaldo);
      rethrow;
    }
    _aplicarAjustes();
    await _cambio();
  }

  Future<void> borrarTodo() async {
    _limpiar();
    await _cambio();
  }

  // ═══════════════════════════ Cambios ═══════════════════════════

  void irAMes(DateTime mes) => cambiarMes((mes.year - _mes.year) * 12 + mes.month - _mes.month);

  void cambiarMes(int delta) {
    _mes = DateTime(_mes.year, _mes.month + delta);
    notifyListeners();
  }

  // ── Movimientos ──

  /// Guarda un movimiento nuevo o editado. Si estaba ligado a un abono o a un gasto pagado
  /// con un sobre, el monto y la fecha de ese origen se actualizan también.
  Future<void> guardarMovimiento(Movimiento m) async {
    final i = _movimientos.indexWhere((x) => x.id == m.id);
    if (i >= 0) {
      // Lo que cobró el banco no cambia al corregir el pago: se ajusta su diferencial.
      final cobrado = diferencialDe(m.id) == null ? null : cobradoPorBanco(_movimientos[i]);
      _movimientos[i] = m;
      _sincronizarOrigen(m);
      if (cobrado != null) _ponerDiferencial(m, cobrado);
    } else {
      _movimientos.add(m);
    }
    await _cambio();
  }

  // ── Diferencial cambiario ──

  /// El diferencial registrado de un pago (null si no tiene).
  Movimiento? diferencialDe(String pagoId) =>
      _movimientos.where((m) => m.diferencialDe == pagoId).firstOrNull;

  /// Lo que cobró el banco por un pago: lo registrado más (o menos) su diferencial.
  double cobradoPorBanco(Movimiento pago) {
    final d = diferencialDe(pago.id);
    if (d == null) return pago.monto;
    return ((pago.monto + (d.esIngreso ? -d.monto : d.monto)) * 100).round() / 100;
  }

  /// Registra (o corrige) el diferencial de un pago según lo que cobró el banco. Si es igual a
  /// lo registrado, el pago queda sin diferencial.
  Future<void> guardarDiferencial(Movimiento pago, double cobrado) async {
    _ponerDiferencial(pago, cobrado);
    await _cambio();
  }

  void _ponerDiferencial(Movimiento pago, double cobrado) {
    final anterior = diferencialDe(pago.id);
    _movimientos.removeWhere((m) => m.diferencialDe == pago.id);
    final centavos = ((cobrado - pago.monto) * 100).round();
    if (centavos == 0 || pago.esIngreso) return;
    final nombre = pago.descripcion.isNotEmpty ? pago.descripcion : pago.categoria;
    _movimientos.add(
      Movimiento(
        id: anterior?.id ?? nuevoId(),
        tipo: centavos > 0 ? TipoMovimiento.egreso : TipoMovimiento.ingreso,
        monto: centavos.abs() / 100,
        categoria: categoriaDiferencial,
        fecha: pago.fecha,
        descripcion: 'Diferencial · $nombre',
        cuentaId: pago.cuentaId,
        metodo: pago.metodo,
        diferencialDe: pago.id,
      ),
    );
  }

  void _sincronizarOrigen(Movimiento m) {
    for (final p in _pagosCobros) {
      final i = p.abonos.indexWhere((a) => a.movimientoId == m.id);
      if (i >= 0) {
        final a = p.abonos[i];
        p.abonos[i] = Abono(
          id: a.id,
          monto: m.monto,
          fecha: m.fecha,
          nota: a.nota,
          movimientoId: a.movimientoId,
        );
      }
    }
    for (final s in _sobres) {
      final i = s.movimientos.indexWhere((x) => x.movimientoId == m.id);
      if (i >= 0) s.movimientos[i] = s.movimientos[i].copiar(monto: m.monto, fecha: m.fecha);
    }
    for (final c in _creditos) {
      final i = c.pagos.indexWhere((p) => p.movimientoId == m.id);
      if (i >= 0) {
        final p = c.pagos[i];
        final total = m.montoOriginal ?? m.monto;
        final seguro = p.seguro > total ? total : p.seguro;
        final interes = p.interes > total - seguro ? total - seguro : p.interes;
        c.pagos[i] = p.copiar(
          capital: total - seguro - interes,
          interes: interes,
          seguro: seguro,
          fecha: m.fecha,
        );
      }
    }
  }

  /// Borra el movimiento y deshace lo que lo originó (abono, pago mensual, compra, salario,
  /// gasto con sobre).
  Future<void> eliminar(String id) => eliminarVarios({id});

  Future<void> eliminarVarios(Set<String> ids) async {
    // El diferencial de un pago se va con él.
    _movimientos.removeWhere((m) => ids.contains(m.id) || ids.contains(m.diferencialDe));
    ids.forEach(_desvincular);
    await _cambio();
  }

  void _desvincular(String movId) {
    for (final p in _pagosCobros) {
      p.abonos.removeWhere((a) => a.movimientoId == movId);
    }
    for (final p in _pagosMensuales) {
      p.pagos.removeWhere((_, v) => v == movId);
    }
    for (var i = 0; i < _compras.length; i++) {
      if (_compras[i].movimientoId == movId) {
        _compras[i] = _compras[i].copiar(estado: EstadoCompra.porComprar, quitarCompra: true);
      }
    }
    _pagosSalario.removeWhere((p) => p.movimientoId == movId);
    for (final s in _sobres) {
      s.movimientos.removeWhere((m) => m.movimientoId == movId);
    }
    for (final c in _creditos) {
      c.pagos.removeWhere((p) => p.movimientoId == movId);
    }
  }

  Movimiento _registrar({
    required TipoMovimiento tipo,
    required double monto,
    required String categoria,
    required DateTime fecha,
    String descripcion = '',
    String? cuentaId,
    MetodoPago? metodo,
    double? montoOriginal,
    String? monedaOriginal,
    double? tipoCambio,
  }) {
    final m = Movimiento(
      id: nuevoId(),
      tipo: tipo,
      monto: monto,
      categoria: categoria,
      fecha: fecha,
      descripcion: descripcion,
      cuentaId: cuentaId,
      metodo: metodo,
      montoOriginal: montoOriginal,
      monedaOriginal: monedaOriginal,
      tipoCambio: tipoCambio,
    );
    _movimientos.add(m);
    return m;
  }

  // ── Configuración ──

  List<String> get barraMovil => List.unmodifiable(_barraMovil);

  Future<void> setBarraMovil(List<String> paginas) async {
    if (paginas.length != 3) return;
    _barraMovil = [...paginas];
    await _cambio();
  }

  bool get ocultarMontos => _ocultarMontos;

  Future<void> setOcultarMontos(bool v) async {
    _ocultarMontos = v;
    await _cambio();
  }

  // ── Inicio ──

  /// Movimientos de [tipo] en el mes de [mes] (sin importar el mes elegido en otras páginas).
  Iterable<Movimiento> delMesDe(DateTime mes, TipoMovimiento tipo) =>
      _movimientos.where((m) => m.tipo == tipo && enMes(m.fecha, mes));

  double totalDelMes(DateTime mes, TipoMovimiento tipo) =>
      delMesDe(mes, tipo).fold(0, (s, m) => s + m.monto);

  /// Gastos del mes por categoría, de mayor a menor.
  List<MapEntry<String, double>> gastosPorCategoria(DateTime mes) =>
      agruparPorCategoria(delMesDe(mes, TipoMovimiento.egreso));

  /// Presupuesto total de gastos del mes (0 si no hay).
  double presupuestoGastosDe(DateTime mes) =>
      presupuestos(TipoPresupuesto.gasto, mes).values.fold(0, (s, v) => s + v);

  /// Los próximos pagos sin hacer (de esta quincena y la siguiente), los vencidos primero.
  List<PagoQuincena> proximosPagos(DateTime hoy, {int cuantos = 4}) {
    final (_, fin) = quincenaDe(hoy);
    final siguiente = fin.add(const Duration(days: 1));
    final vistos = <String>{};
    final lista = <PagoQuincena>[
      for (final q in [...pagosDeQuincena(hoy), ...pagosDeQuincena(siguiente)])
        if (q.estado != EstadoPagoQuincena.pagado &&
            vistos.add('${q.concepto}|${q.fecha.toIso8601String()}'))
          q,
    ]..sort((a, b) => a.fecha.compareTo(b.fecha));
    return lista.take(cuantos).toList();
  }

  Future<void> setTema(TemaApp tema) async {
    _tema = tema;
    await _cambio();
  }

  Future<void> setMoneda(Moneda moneda) async {
    _moneda = moneda;
    _aplicarAjustes();
    await _cambio();
  }

  Future<void> setOrtografia(bool activa) async {
    _ortografia = activa;
    _aplicarAjustes();
    await _cambio();
  }

  Future<void> setDiccionario(Diccionario d, bool activo) async {
    if (activo) {
      _diccionarios.add(d);
    } else {
      _diccionarios.remove(d);
    }
    _aplicarAjustes();
    await _cambio();
  }

  Future<void> setFotoPerfil(String? pngBase64) async {
    _fotoPerfil = pngBase64;
    await _cambio();
  }

  Future<void> setNombreUsuario(String nombre) async {
    _nombreUsuario = nombre.trim();
    await _cambio();
  }

  Future<bool> agregarCategoria(TipoMovimiento tipo, String nombre) async {
    final lista = tipo == TipoMovimiento.ingreso ? _catIngreso : _catEgreso;
    final limpio = nombre.trim();
    if (limpio.isEmpty || lista.any((c) => c.toLowerCase() == limpio.toLowerCase())) {
      return false;
    }
    lista.add(limpio);
    await _cambio();
    return true;
  }

  /// Los movimientos que ya usan la categoría la conservan.
  Future<void> eliminarCategoria(TipoMovimiento tipo, String nombre) async {
    final lista = tipo == TipoMovimiento.ingreso ? _catIngreso : _catEgreso;
    if (lista.length <= 1) return;
    lista.remove(nombre);
    await _cambio();
  }

  List<String> _listaCategorias(TipoCategoria t) => switch (t) {
    TipoCategoria.gasto => _catEgreso,
    TipoCategoria.ingreso => _catIngreso,
    TipoCategoria.compra => _catCompras,
    TipoCategoria.inventario => _catInventario,
  };

  /// Categorías de una página (gastos, ingresos, compras o inventario).
  List<String> categoriasDe(TipoCategoria t) => List.unmodifiable(_listaCategorias(t));

  Future<bool> agregarCategoriaEn(TipoCategoria t, String nombre) async {
    final lista = _listaCategorias(t);
    final limpio = nombre.trim();
    if (limpio.isEmpty || lista.any((c) => c.toLowerCase() == limpio.toLowerCase())) {
      return false;
    }
    lista.add(limpio);
    await _cambio();
    return true;
  }

  /// Lo que ya la usa la conserva. Gastos e ingresos necesitan al menos una.
  Future<void> eliminarCategoriaEn(TipoCategoria t, String nombre) async {
    final lista = _listaCategorias(t);
    if ((t == TipoCategoria.gasto || t == TipoCategoria.ingreso) && lista.length <= 1) return;
    lista.remove(nombre);
    await _cambio();
  }

  // ── Cuentas de dinero y traspasos ──

  /// Métodos de pago que se ofrecen al registrar (editables en Configuración → Cuentas).
  List<MetodoPago> get metodosPago => List.unmodifiable(_metodosPago);

  /// Cuántos movimientos usan el método.
  int usosMetodo(MetodoPago m) => _movimientos.where((x) => x.metodo == m).length;

  /// Agrega un método o, si se indica [anterior], lo renombra (también en los movimientos).
  /// Devuelve false si ya existe otro con ese nombre.
  Future<bool> guardarMetodoPago(String nombre, {MetodoPago? anterior}) async {
    final n = nombre.trim();
    if (n.isEmpty) return false;
    if (_metodosPago.any((m) => m.toLowerCase() == n.toLowerCase() && m != anterior)) {
      return false;
    }
    if (anterior == null) {
      _metodosPago.add(n);
    } else {
      _metodosPago[_metodosPago.indexOf(anterior)] = n;
      for (var i = 0; i < _movimientos.length; i++) {
        if (_movimientos[i].metodo == anterior) _movimientos[i] = _movimientos[i].copiar(metodo: n);
      }
    }
    await _cambio();
    return true;
  }

  /// Quita el método de la lista; los movimientos que lo usaban lo conservan.
  Future<void> eliminarMetodoPago(MetodoPago m) async {
    _metodosPago.remove(m);
    await _cambio();
  }

  /// [hasta] ya es la posición final (sin contar el que se mueve).
  Future<void> moverMetodoPago(int desde, int hasta) async {
    final m = _metodosPago.removeAt(desde);
    _metodosPago.insert(hasta, m);
    await _cambio();
  }

  Future<void> guardarCuentaDinero(CuentaDinero c) async {
    final i = _cuentasDinero.indexWhere((x) => x.id == c.id);
    if (i >= 0) {
      _cuentasDinero[i] = c;
    } else {
      _cuentasDinero.add(c);
    }
    await _cambio();
  }

  /// Si la cuenta ya tiene movimientos, traspasos o sobres, se archiva (conserva el historial);
  /// si no, se borra. Devuelve true si se archivó.
  Future<bool> eliminarCuentaDinero(String id) async {
    final enUso =
        _movimientos.any((m) => m.cuentaId == id) ||
        _traspasos.any((t) => t.desdeId == id || t.haciaId == id) ||
        _sobres.any((s) => s.bancoId == id);
    final i = _cuentasDinero.indexWhere((c) => c.id == id);
    if (enUso) {
      _cuentasDinero[i] = _cuentasDinero[i].copiar(archivada: true);
    } else {
      _cuentasDinero.removeAt(i);
    }
    await _cambio();
    return enUso;
  }

  Future<void> guardarTraspaso(Traspaso t) async {
    final i = _traspasos.indexWhere((x) => x.id == t.id);
    if (i >= 0) {
      _traspasos[i] = t;
    } else {
      _traspasos.add(t);
    }
    await _cambio();
  }

  Future<void> eliminarTraspaso(String id) async {
    _traspasos.removeWhere((t) => t.id == id);
    await _cambio();
  }

  // ── Presupuestos ──

  /// Atajo: un monto mensual fijo para la categoría/subcuenta desde este mes
  /// (si ya tiene una sola línea, le cambia el monto; null o 0 quita sus líneas).
  Future<void> setPresupuesto(TipoPresupuesto tipo, String clave, double? monto) async {
    final existentes = _lineas.where((l) => l.tipo == tipo.name && l.clave == clave).toList();
    if (monto == null || monto <= 0) {
      _lineas.removeWhere((l) => l.tipo == tipo.name && l.clave == clave);
    } else if (existentes.length == 1) {
      _lineas[_lineas.indexOf(existentes.single)] = existentes.single.copiar(monto: monto);
    } else {
      _lineas.add(
        LineaPresupuesto(
          id: nuevoId(),
          tipo: tipo.name,
          clave: clave,
          monto: monto,
          periodicidad: Periodicidad.mensual,
          inicio: _mes,
        ),
      );
    }
    await _cambio();
  }

  Future<void> guardarLinea(LineaPresupuesto l) async {
    final i = _lineas.indexWhere((x) => x.id == l.id);
    if (i >= 0) {
      _lineas[i] = l;
    } else {
      _lineas.add(l);
    }
    await _cambio();
  }

  Future<void> eliminarLinea(String id) async {
    _lineas.removeWhere((l) => l.id == id);
    await _cambio();
  }

  /// Cambia el monto de una línea solo para [mes] (null = volver al monto calculado).
  Future<void> ajustarLineaMes(String id, DateTime mes, double? monto) async {
    final l = _lineas.firstWhere((x) => x.id == id);
    final clave = LineaPresupuesto.claveMes(mes);
    if (monto == null) {
      l.ajustes.remove(clave);
    } else {
      l.ajustes[clave] = monto;
    }
    await _cambio();
  }

  // ── Ahorros ──

  Future<void> guardarGrupo(GrupoAhorro g) async {
    final i = _grupos.indexWhere((x) => x.id == g.id);
    if (i >= 0) {
      _grupos[i] = g;
    } else {
      _grupos.add(g);
    }
    await _cambio();
  }

  /// Borra el principal con todas sus subcuentas (y sus presupuestos de ahorro).
  /// Los ahorros que estaban guardados en él (si era una cuenta con intereses) quedan sueltos.
  Future<void> eliminarGrupo(String id) async {
    for (final c in cuentasDe(id)) {
      _lineas.removeWhere((l) => l.tipo == TipoPresupuesto.ahorro.name && l.clave == c.id);
    }
    _cuentas.removeWhere((c) => c.grupoId == id);
    _grupos.removeWhere((g) => g.id == id);
    for (var i = 0; i < _cuentas.length; i++) {
      if (_cuentas[i].guardadoEn == id) _cuentas[i] = _cuentas[i].copiar(guardadoEn: '');
    }
    for (var i = 0; i < _grupos.length; i++) {
      final g = _grupos[i];
      if (g.grupoInteresId == id) {
        _grupos[i] = GrupoAhorro(
          id: g.id,
          nombre: g.nombre,
          tipo: g.tipo,
          nota: g.nota,
          tasaAnual: g.tasaAnual,
          intereses: g.intereses,
        );
      }
    }
    await _cambio();
  }

  Future<void> guardarCuenta(CuentaAhorro c) async {
    final i = _cuentas.indexWhere((x) => x.id == c.id);
    if (i >= 0) {
      _cuentas[i] = c;
    } else {
      _cuentas.add(c);
    }
    await _cambio();
  }

  Future<void> eliminarCuenta(String id) async {
    _cuentas.removeWhere((c) => c.id == id);
    _lineas.removeWhere((l) => l.tipo == TipoPresupuesto.ahorro.name && l.clave == id);
    await _cambio();
  }

  Future<void> agregarMovAhorro(String cuentaId, MovAhorro m) async {
    _cuentas.firstWhere((c) => c.id == cuentaId).movimientos.add(m);
    await _cambio();
  }

  /// Pasa dinero de un ahorro a otro: no toca el disponible (sigue retenido).
  Future<void> transferirEntreAhorros({
    required String desdeId,
    required String haciaId,
    required double monto,
    required DateTime fecha,
    String nota = '',
  }) async {
    final t = nuevoId();
    final desde = cuenta(desdeId)!;
    final hacia = cuenta(haciaId)!;
    desde.movimientos.add(
      MovAhorro(
        id: nuevoId(),
        tipo: TipoMovAhorro.retiro,
        monto: monto,
        fecha: fecha,
        nota: nota.isEmpty ? 'Hacia ${hacia.nombre}' : nota,
        transferenciaId: t,
      ),
    );
    hacia.movimientos.add(
      MovAhorro(
        id: nuevoId(),
        tipo: TipoMovAhorro.aporte,
        monto: monto,
        fecha: fecha,
        nota: nota.isEmpty ? 'Desde ${desde.nombre}' : nota,
        transferenciaId: t,
      ),
    );
    await _cambio();
  }

  /// Retira de un ahorro dinero que hay que devolver: queda un pago pendiente
  /// ("Reintegro a …") cuyos abonos vuelven al ahorro.
  Future<void> retirarConReintegro(
    String cuentaId, {
    required double monto,
    required DateTime fecha,
    required DateTime vencimiento,
    bool sinVencimiento = false,
    String nota = '',
  }) async {
    final c = cuenta(cuentaId)!;
    final pagoId = nuevoId();
    c.movimientos.add(
      MovAhorro(
        id: nuevoId(),
        tipo: TipoMovAhorro.retiro,
        monto: monto,
        fecha: fecha,
        nota: nota.isEmpty ? 'Pendiente de reintegrar' : nota,
        pagoCobroId: pagoId,
      ),
    );
    _pagosCobros.add(
      PagoCobro(
        id: pagoId,
        tipo: TipoPagoCobro.pago,
        concepto: 'Reintegro a ${c.nombre}',
        contraparte: nota,
        monto: monto,
        vencimiento: vencimiento,
        sinVencimiento: sinVencimiento,
        categoria: 'Reintegro de ahorro',
        ahorroId: cuentaId,
      ),
    );
    await _cambio();
  }

  /// Editar un movimiento de ahorro. En una transferencia se actualizan los dos lados;
  /// si es el retiro de un reintegro, el pago pendiente cambia de monto; si es un abono
  /// de reintegro, el abono también.
  Future<void> actualizarMovAhorro(String cuentaId, MovAhorro m) async {
    final movs = _cuentas.firstWhere((c) => c.id == cuentaId).movimientos;
    movs[movs.indexWhere((x) => x.id == m.id)] = m;
    if (m.transferenciaId != null) {
      for (final c in _cuentas) {
        for (var i = 0; i < c.movimientos.length; i++) {
          final x = c.movimientos[i];
          if (x.transferenciaId == m.transferenciaId && x.id != m.id) {
            c.movimientos[i] = x.copiar(monto: m.monto, fecha: m.fecha);
          }
        }
      }
    }
    if (m.pagoCobroId != null) {
      final i = _pagosCobros.indexWhere((p) => p.id == m.pagoCobroId);
      if (i >= 0) {
        final p = _pagosCobros[i];
        if (m.tipo == TipoMovAhorro.retiro) {
          _pagosCobros[i] = p.copiar(monto: m.monto);
        } else {
          final j = p.abonos.indexWhere((a) => a.movAhorroId == m.id);
          if (j >= 0) {
            final a = p.abonos[j];
            p.abonos[j] = Abono(
              id: a.id,
              monto: m.monto,
              fecha: m.fecha,
              nota: a.nota,
              movAhorroId: m.id,
            );
          }
        }
      }
    }
    await _cambio();
  }

  /// Borrar un movimiento de ahorro. Una transferencia se borra de los dos lados; el retiro
  /// de un reintegro borra también su pago pendiente (y los abonos que se hicieron);
  /// un abono de reintegro se quita del pago pendiente.
  Future<void> eliminarMovAhorro(String cuentaId, String movId) async {
    final movs = _cuentas.firstWhere((c) => c.id == cuentaId).movimientos;
    final m = movs.firstWhere((x) => x.id == movId);
    movs.remove(m);
    if (m.transferenciaId != null) {
      for (final c in _cuentas) {
        c.movimientos.removeWhere((x) => x.transferenciaId == m.transferenciaId);
      }
    }
    if (m.pagoCobroId != null) {
      final p = pagoCobro(m.pagoCobroId!);
      if (p != null && m.tipo == TipoMovAhorro.retiro) {
        for (final a in p.abonos) {
          for (final c in _cuentas) {
            c.movimientos.removeWhere((x) => x.id == a.movAhorroId);
          }
        }
        _pagosCobros.remove(p);
      } else if (p != null) {
        p.abonos.removeWhere((a) => a.movAhorroId == m.id);
      }
    }
    await _cambio();
  }

  // ── Intereses (cuentas con intereses, ej. Multimoney) ──

  /// Actualiza cuánto va acumulado de intereses en el mes abierto (lo crea si no hay).
  Future<void> actualizarInteresAcumulado(
    String grupoId, {
    required double monto,
    required DateTime fecha,
  }) async {
    final g = grupo(grupoId)!;
    final abierto = g.interesAbierto;
    final mes = abierto?.mes ?? claveMes(fecha);
    g.intereses.removeWhere((i) => i.mes == mes && !i.cerrado);
    g.intereses.add(InteresMes(mes: mes, monto: monto, actualizado: fecha));
    g.intereses.sort((a, b) => a.mes.compareTo(b.mes));
    await _cambio();
  }

  /// Cierra el mes con el monto final. El siguiente mes empieza a acumular desde cero.
  Future<void> cerrarMesInteres(
    String grupoId, {
    required String mes,
    required double monto,
    required DateTime fecha,
  }) async {
    final g = grupo(grupoId)!;
    g.intereses.removeWhere((i) => i.mes == mes);
    g.intereses.add(InteresMes(mes: mes, monto: monto, actualizado: fecha, cerrado: true));
    g.intereses.sort((a, b) => a.mes.compareTo(b.mes));
    await _cambio();
  }

  Future<void> eliminarInteresMes(String grupoId, String mes) async {
    grupo(grupoId)!.intereses.removeWhere((i) => i.mes == mes);
    await _cambio();
  }

  // ── Pagos pendientes y cobros ──

  Future<void> guardarPagoCobro(PagoCobro p) async {
    final i = _pagosCobros.indexWhere((x) => x.id == p.id);
    if (i >= 0) {
      // Editar no borra los abonos ni el vínculo con el ahorro (reintegros).
      _pagosCobros[i] = _pagosCobros[i].copiar(
        concepto: p.concepto,
        contraparte: p.contraparte,
        monto: p.monto,
        vencimiento: p.vencimiento,
        sinVencimiento: p.sinVencimiento,
        categoria: p.categoria,
      );
    } else {
      _pagosCobros.add(p);
    }
    await _cambio();
  }

  /// Borra el pago/cobro. Los gastos, ingresos o reintegros ya registrados se conservan.
  Future<void> eliminarPagoCobro(String id) async {
    _pagosCobros.removeWhere((p) => p.id == id);
    for (final c in _cuentas) {
      for (var i = 0; i < c.movimientos.length; i++) {
        final x = c.movimientos[i];
        if (x.pagoCobroId == id) {
          c.movimientos[i] = MovAhorro(
            id: x.id,
            tipo: x.tipo,
            monto: x.monto,
            fecha: x.fecha,
            nota: x.nota,
            movimientoId: x.movimientoId,
            transferenciaId: x.transferenciaId,
          );
        }
      }
    }
    await _cambio();
  }

  /// Abona (paga una parte o todo). Un pago normal registra un gasto; un cobro, un ingreso;
  /// un reintegro de ahorro devuelve el dinero al ahorro (queda retenido otra vez).
  Future<void> abonarPagoCobro(
    String id, {
    required double monto,
    required DateTime fecha,
    String nota = '',
    String? cuentaId,
    MetodoPago? metodo,
  }) async {
    final p = pagoCobro(id)!;
    if (p.esReintegro) {
      final movAhorro = MovAhorro(
        id: nuevoId(),
        tipo: TipoMovAhorro.aporte,
        monto: monto,
        fecha: fecha,
        nota: nota.isEmpty ? 'Reintegro' : nota,
        pagoCobroId: p.id,
      );
      cuenta(p.ahorroId!)?.movimientos.add(movAhorro);
      p.abonos.add(
        Abono(id: nuevoId(), monto: monto, fecha: fecha, nota: nota, movAhorroId: movAhorro.id),
      );
    } else {
      final mov = _registrar(
        tipo: p.esPago ? TipoMovimiento.egreso : TipoMovimiento.ingreso,
        monto: monto,
        categoria: p.categoria,
        fecha: fecha,
        descripcion: [
          p.concepto,
          if (p.contraparte.isNotEmpty) p.contraparte,
          if (monto < p.pendiente - 0.005) 'abono',
        ].join(' · '),
        cuentaId: cuentaId,
        metodo: metodo,
      );
      p.abonos.add(
        Abono(id: nuevoId(), monto: monto, fecha: fecha, nota: nota, movimientoId: mov.id),
      );
    }
    await _cambio();
  }

  /// Quita un abono y lo que registró (gasto, ingreso o reintegro al ahorro).
  Future<void> eliminarAbono(String pagoId, String abonoId) async {
    final p = pagoCobro(pagoId)!;
    final a = p.abonos.firstWhere((x) => x.id == abonoId);
    p.abonos.remove(a);
    if (a.movimientoId != null) _movimientos.removeWhere((m) => m.id == a.movimientoId);
    if (a.movAhorroId != null) {
      for (final c in _cuentas) {
        c.movimientos.removeWhere((m) => m.id == a.movAhorroId);
      }
    }
    await _cambio();
  }

  /// Cambia monto/fecha de un abono y de lo que registró.
  Future<void> actualizarAbono(
    String pagoId,
    String abonoId, {
    required double monto,
    required DateTime fecha,
  }) async {
    final p = pagoCobro(pagoId)!;
    final i = p.abonos.indexWhere((x) => x.id == abonoId);
    final a = p.abonos[i];
    p.abonos[i] = Abono(
      id: a.id,
      monto: monto,
      fecha: fecha,
      nota: a.nota,
      movimientoId: a.movimientoId,
      movAhorroId: a.movAhorroId,
    );
    final j = a.movimientoId == null ? -1 : _movimientos.indexWhere((m) => m.id == a.movimientoId);
    if (j >= 0) _movimientos[j] = _movimientos[j].copiar(monto: monto, fecha: fecha);
    if (a.movAhorroId != null) {
      for (final c in _cuentas) {
        final k = c.movimientos.indexWhere((m) => m.id == a.movAhorroId);
        if (k >= 0) c.movimientos[k] = c.movimientos[k].copiar(monto: monto, fecha: fecha);
      }
    }
    await _cambio();
  }

  /// Vuelve a dejarlo pendiente: quita todos los abonos y lo que registraron.
  Future<void> deshacerPagoCobro(String id) async {
    final p = pagoCobro(id)!;
    for (final a in [...p.abonos]) {
      await eliminarAbono(id, a.id);
    }
  }

  // ── Pagos mensuales ──

  Future<void> guardarPagoMensual(PagoMensual p) async {
    final i = _pagosMensuales.indexWhere((x) => x.id == p.id);
    if (i >= 0) {
      _pagosMensuales[i] = p;
    } else {
      _pagosMensuales.add(p);
    }
    await _cambio();
  }

  /// Los gastos ya registrados de meses anteriores se conservan.
  Future<void> eliminarPagoMensual(String id) async {
    _pagosMensuales.removeWhere((p) => p.id == id);
    await _cambio();
  }

  /// Registra el pago del mes seleccionado.
  Future<void> pagarMensual(
    String id, {
    required DateTime fecha,
    required double monto,
    String? cuentaId,
    MetodoPago? metodo,
    double? montoOriginal,
    String? monedaOriginal,
    double? tipoCambio,
    String? sobreId,
    DateTime? mes,
  }) async {
    final p = _pagosMensuales.firstWhere((p) => p.id == id);
    final sobre = sobreId == null ? null : _sobres.where((x) => x.id == sobreId).firstOrNull;
    final mov = _registrar(
      tipo: TipoMovimiento.egreso,
      monto: monto,
      categoria: p.categoria,
      fecha: fecha,
      descripcion: [
        p.concepto,
        if (p.contraparte.isNotEmpty) p.contraparte,
        if (sobre != null) 'Sobre ${sobre.nombre}',
      ].join(' · '),
      cuentaId: cuentaId ?? (sobre == null ? null : cuentaDinero(sobre.bancoId)?.id),
      metodo: metodo,
      montoOriginal: montoOriginal,
      monedaOriginal: monedaOriginal,
      tipoCambio: tipoCambio,
    );
    // Pagado con el dinero apartado en el sobre: sale de ahí (no se resta otra vez del libre).
    sobre?.movimientos.add(
      MovAhorro(
        id: nuevoId(),
        tipo: TipoMovAhorro.retiro,
        monto: monto,
        fecha: fecha,
        nota: 'Pago: ${p.concepto}',
        movimientoId: mov.id,
      ),
    );
    p.pagos[PagoMensual.claveMes(mes ?? _mes)] = mov.id;
    await _cambio();
  }

  Future<void> deshacerMensual(String id) async {
    final p = _pagosMensuales.firstWhere((p) => p.id == id);
    final movId = p.pagos[PagoMensual.claveMes(_mes)];
    if (movId != null) await eliminar(movId);
  }

  // ── Compras ──

  Future<void> guardarCompra(Compra c) async {
    final i = _compras.indexWhere((x) => x.id == c.id);
    if (i >= 0) {
      if (_compras[i].imagen != c.imagen) await borrarImagen(_compras[i].imagen);
      _compras[i] = c;
    } else {
      _compras.add(c);
    }
    await _cambio();
  }

  /// Si ya estaba comprada, el gasto registrado se conserva.
  Future<void> eliminarCompra(String id) async {
    final c = _compras.where((c) => c.id == id).firstOrNull;
    _compras.removeWhere((c) => c.id == id);
    await borrarImagen(c?.imagen);
    await _cambio();
  }

  // ── Imágenes (compras e inventario) ──

  /// Carpeta donde se guardan las fotos tal cual se eligieron (sin reducirlas, para que se
  /// vean nítidas).
  Directory get _carpetaImagenes {
    final base = _carpetaReal ?? '${Directory.systemTemp.path}${Platform.pathSeparator}wallet';
    return Directory('$base${Platform.pathSeparator}imagenes');
  }

  /// En la web las fotos van en el almacenamiento del navegador.
  String _rutaImagenWeb(String nombre) => unir([carpetaDatos ?? '', 'imagenes', nombre]);

  /// Fotos que usan las compras y el inventario.
  Set<String> get fotosEnUso => {
    for (final c in _compras) ?c.imagen,
    for (final a in _articulos) ?a.imagen,
  };

  /// Redibuja la app (ej. cuando llegan fotos de la nube).
  void avisarCambio() => notifyListeners();

  /// Archivo de la foto en la computadora (no se usa en la web).
  File archivoImagen(String nombre) =>
      File('${_carpetaImagenes.path}${Platform.pathSeparator}$nombre');

  Future<bool> existeImagen(String nombre) =>
      kIsWeb ? disco.existe(_rutaImagenWeb(nombre)) : archivoImagen(nombre).exists();

  Future<Uint8List?> leerImagen(String nombre) async {
    if (kIsWeb) return disco.leerBytes(_rutaImagenWeb(nombre));
    final f = archivoImagen(nombre);
    return await f.exists() ? f.readAsBytes() : null;
  }

  Future<void> escribirImagen(String nombre, Uint8List bytes) async {
    if (kIsWeb) return disco.escribirBytes(_rutaImagenWeb(nombre), bytes);
    final f = archivoImagen(nombre);
    await f.parent.create(recursive: true);
    await f.writeAsBytes(bytes);
  }

  /// Guarda la imagen y devuelve el nombre del archivo (para guardar en la compra/artículo).
  Future<String> guardarImagen(Uint8List bytes, String extension) async {
    final nombre = '${nuevoId()}.${extension.toLowerCase()}';
    await escribirImagen(nombre, bytes);
    return nombre;
  }

  Future<void> borrarImagen(String? nombre) async {
    if (nombre == null) return;
    if (kIsWeb) return disco.borrar(_rutaImagenWeb(nombre));
    final f = archivoImagen(nombre);
    if (await f.exists()) await f.delete();
  }

  // ── Créditos y cuotas ──

  /// Crea o edita un crédito. Con [cuotasPrevias] (al crearlo) se anotan las cuotas que ya
  /// se habían pagado antes de usar la app, sin registrar gastos.
  Future<void> guardarCredito(Credito c, {int cuotasPrevias = 0}) async {
    final i = _creditos.indexWhere((x) => x.id == c.id);
    if (i >= 0) {
      _creditos[i] = c.copiar(pagos: _creditos[i].pagos);
    } else {
      _creditos.add(c);
      for (var n = 0; n < cuotasPrevias && !c.cancelado; n++) {
        final numero = c.cuotaActual;
        final reparto = c.repartirCuota(c.proximaCuotaMonto);
        c.pagos.add(
          PagoCredito(
            id: nuevoId(),
            fecha: c.fechaCuota(numero - 1),
            capital: reparto.capital,
            interes: reparto.interes,
            seguro: reparto.seguro,
            numeroCuota: numero,
          ),
        );
      }
    }
    await _cambio();
  }

  /// Borra el crédito; los gastos de las cuotas ya pagadas se quedan en Movimientos.
  Future<void> eliminarCredito(String id) async {
    _creditos.removeWhere((c) => c.id == id);
    await _cambio();
  }

  /// Registra el gasto de un pago a un crédito (en colones aunque el crédito sea en dólares).
  Movimiento _gastoCredito(
    Credito c,
    double monto,
    DateTime fecha,
    String descripcion,
    String? cuentaId,
    MetodoPago? metodo,
  ) {
    final enOtra = c.moneda != null && Moneda.desdeCodigo(c.moneda) != _moneda;
    return _registrar(
      tipo: TipoMovimiento.egreso,
      monto: aPrincipal(monto, c.moneda),
      categoria: c.categoria,
      fecha: fecha,
      descripcion: descripcion,
      cuentaId: cuentaId,
      metodo: metodo,
      montoOriginal: enOtra ? monto : null,
      monedaOriginal: enOtra ? c.moneda : null,
      tipoCambio: enOtra ? colonesPorDolar : null,
    );
  }

  /// Paga (toda o parte de) la cuota que toca: registra el gasto y lo reparte entre seguros,
  /// interés y capital. Varios pagos parciales completan la misma cuota.
  Future<void> pagarCuota(
    String creditoId, {
    required double monto,
    required DateTime fecha,
    String? cuentaId,
    MetodoPago? metodo,
  }) async {
    final c = credito(creditoId)!;
    final numero = c.cuotaActual;
    final reparto = c.repartirCuota(monto);
    final mov = _gastoCredito(
      c,
      monto,
      fecha,
      'Cuota $numero de ${c.plazoMeses} · ${c.nombre}',
      cuentaId,
      metodo,
    );
    c.pagos.add(
      PagoCredito(
        id: nuevoId(),
        fecha: fecha,
        capital: reparto.capital,
        interes: reparto.interes,
        seguro: reparto.seguro,
        numeroCuota: numero,
        movimientoId: mov.id,
      ),
    );
    await _cambio();
  }

  /// Amortización extraordinaria: todo va a capital. Con [reducirCuota] se recalcula la cuota
  /// para terminar en el mismo plazo; si no, se mantiene la cuota y se termina antes.
  Future<void> amortizarCredito(
    String creditoId, {
    required double monto,
    required DateTime fecha,
    bool reducirCuota = false,
    String? cuentaId,
    MetodoPago? metodo,
  }) async {
    final c = credito(creditoId)!;
    final restantes = c.cuotasRestantes;
    final capital = monto > c.saldo ? c.saldo : monto;
    final mov = _gastoCredito(
      c,
      capital,
      fecha,
      'Amortización extraordinaria · ${c.nombre}',
      cuentaId,
      metodo,
    );
    c.pagos.add(
      PagoCredito(
        id: nuevoId(),
        fecha: fecha,
        capital: capital,
        interes: 0,
        extra: true,
        movimientoId: mov.id,
      ),
    );
    if (reducirCuota && restantes > 0 && !c.cancelado) {
      final i = _creditos.indexWhere((x) => x.id == creditoId);
      _creditos[i] = c.copiar(cuota: Credito.calcularCuota(c.saldo, c.tasaAnual, restantes));
    }
    await _cambio();
  }

  /// Borra un pago del crédito y su gasto en Movimientos.
  Future<void> eliminarPagoCredito(String creditoId, String pagoId) async {
    final c = credito(creditoId)!;
    final p = c.pagos.firstWhere((p) => p.id == pagoId);
    c.pagos.remove(p);
    if (p.movimientoId != null) _movimientos.removeWhere((m) => m.id == p.movimientoId);
    await _cambio();
  }

  // ── Carga de datos ──

  /// Registra varios movimientos juntos (importación o asistente).
  Future<void> registrarVarios(List<Movimiento> lista) async {
    _movimientos.addAll(lista);
    await _cambio();
  }

  Future<void> setClaveGemini(String clave) async {
    _claveGemini = clave.trim();
    await _cambio();
  }

  Future<void> guardarFuente(FuenteImportacion f) async {
    final i = _fuentes.indexWhere((x) => x.id == f.id);
    if (i >= 0) {
      _fuentes[i] = f;
    } else {
      _fuentes.add(f);
    }
    await _cambio();
  }

  Future<void> eliminarFuente(String id) async {
    _fuentes.removeWhere((f) => f.id == id);
    await _cambio();
  }

  // ── Inventario personal ──

  Future<void> guardarArticulo(Articulo a) async {
    final i = _articulos.indexWhere((x) => x.id == a.id);
    if (i >= 0) {
      if (_articulos[i].imagen != a.imagen) await borrarImagen(_articulos[i].imagen);
      _articulos[i] = a;
    } else {
      _articulos.add(a);
    }
    await _cambio();
  }

  Future<void> eliminarArticulo(String id) async {
    final a = _articulos.where((a) => a.id == id).firstOrNull;
    _articulos.removeWhere((a) => a.id == id);
    await borrarImagen(a?.imagen);
    await _cambio();
  }

  Future<void> marcarComprada(
    String id, {
    required double precio,
    required DateTime fecha,
    required String categoria,
    String? cuentaId,
    MetodoPago? metodo,
  }) async {
    final i = _compras.indexWhere((c) => c.id == id);
    final c = _compras[i];
    final mov = _registrar(
      tipo: TipoMovimiento.egreso,
      monto: precio,
      categoria: categoria,
      fecha: fecha,
      descripcion: 'Compra: ${c.nombre}',
      cuentaId: cuentaId,
      metodo: metodo,
    );
    _compras[i] = c.copiar(
      estado: EstadoCompra.comprada,
      precioFinal: precio,
      fechaCompra: fecha,
      movimientoId: mov.id,
    );
    await _cambio();
  }

  Future<void> deshacerCompra(String id) async {
    final c = _compras.firstWhere((c) => c.id == id);
    if (c.movimientoId != null) {
      await eliminar(c.movimientoId!);
    } else {
      await guardarCompra(c.copiar(estado: EstadoCompra.porComprar, quitarCompra: true));
    }
  }

  // ── Salario ──

  Future<void> setConfigSalario(ConfigSalario c) async {
    _configSalario = c;
    await _cambio();
  }

  /// Registra (o actualiza) un pago de salario y su ingreso neto en la categoría Salario.
  Future<void> guardarPagoSalario(PagoSalario p) async {
    final i = _pagosSalario.indexWhere((x) => x.id == p.id);
    final movId = i >= 0 ? _pagosSalario[i].movimientoId : null;
    final categoria = _catIngreso.firstWhere(
      (c) => c.toLowerCase() == 'salario',
      orElse: () => 'Salario',
    );
    final descripcion = 'Salario${p.bonos > 0 ? ' + extras' : ''}';
    final j = movId == null ? -1 : _movimientos.indexWhere((m) => m.id == movId);
    final Movimiento mov;
    if (j >= 0) {
      final anterior = _movimientos[j];
      mov = Movimiento(
        id: movId!,
        tipo: TipoMovimiento.ingreso,
        monto: p.neto,
        categoria: anterior.categoria,
        fecha: p.fecha,
        descripcion: anterior.descripcion,
        cuentaId: p.cuentaId,
        metodo: anterior.metodo ?? 'Transferencia',
      );
      _movimientos[j] = mov;
    } else {
      mov = _registrar(
        tipo: TipoMovimiento.ingreso,
        monto: p.neto,
        categoria: categoria,
        fecha: p.fecha,
        descripcion: descripcion,
        cuentaId: p.cuentaId,
        metodo: 'Transferencia',
      );
    }
    final guardado = p.conMovimiento(mov.id);
    if (i >= 0) {
      _pagosSalario[i] = guardado;
    } else {
      _pagosSalario.add(guardado);
    }
    await _cambio();
  }

  Future<void> eliminarPagoSalario(String id) async {
    final p = _pagosSalario.firstWhere((p) => p.id == id);
    if (p.movimientoId != null && _movimientos.any((m) => m.id == p.movimientoId)) {
      await eliminar(p.movimientoId!);
    } else {
      _pagosSalario.removeWhere((x) => x.id == id);
      await _cambio();
    }
  }

  // ── Sobres bancarios ──

  Future<void> guardarSobre(Sobre s) async {
    final i = _sobres.indexWhere((x) => x.id == s.id);
    if (i >= 0) {
      _sobres[i] = s;
    } else {
      _sobres.add(s);
    }
    await _cambio();
  }

  Future<void> eliminarSobre(String id) async {
    _sobres.removeWhere((s) => s.id == id);
    await _cambio();
  }

  Future<void> agregarMovSobre(String sobreId, MovAhorro m) async {
    _sobres.firstWhere((s) => s.id == sobreId).movimientos.add(m);
    await _cambio();
  }

  /// Si el movimiento pagó un gasto, el gasto se actualiza con el mismo monto y fecha.
  Future<void> actualizarMovSobre(String sobreId, MovAhorro m) async {
    final movs = _sobres.firstWhere((s) => s.id == sobreId).movimientos;
    movs[movs.indexWhere((x) => x.id == m.id)] = m;
    final j = m.movimientoId == null ? -1 : _movimientos.indexWhere((x) => x.id == m.movimientoId);
    if (j >= 0) _movimientos[j] = _movimientos[j].copiar(monto: m.monto, fecha: m.fecha);
    await _cambio();
  }

  /// Borra un movimiento del sobre; si pagó un gasto, borra también ese gasto.
  Future<void> eliminarMovSobre(String sobreId, String movId) async {
    final s = _sobres.firstWhere((s) => s.id == sobreId);
    final m = s.movimientos.firstWhere((m) => m.id == movId);
    s.movimientos.remove(m);
    if (m.movimientoId != null) _movimientos.removeWhere((x) => x.id == m.movimientoId);
    await _cambio();
  }

  /// Paga un gasto con el dinero del sobre: se registra el gasto (en la cuenta del sobre)
  /// y sale del sobre, sin tocar el disponible.
  Future<void> gastarDeSobre(
    String sobreId, {
    required double monto,
    required DateTime fecha,
    required String categoria,
    String descripcion = '',
    MetodoPago? metodo,
    double? montoOriginal,
    String? monedaOriginal,
    double? tipoCambio,
  }) async {
    final s = _sobres.firstWhere((s) => s.id == sobreId);
    final mov = _registrar(
      tipo: TipoMovimiento.egreso,
      monto: monto,
      categoria: categoria,
      fecha: fecha,
      descripcion: [if (descripcion.isNotEmpty) descripcion, 'Sobre ${s.nombre}'].join(' · '),
      cuentaId: cuentaDinero(s.bancoId) == null ? null : s.bancoId,
      metodo: metodo,
      montoOriginal: montoOriginal,
      monedaOriginal: monedaOriginal,
      tipoCambio: tipoCambio,
    );
    s.movimientos.add(
      MovAhorro(
        id: nuevoId(),
        tipo: TipoMovAhorro.retiro,
        monto: monto,
        fecha: fecha,
        nota: descripcion.isEmpty ? 'Gasto: $categoria' : descripcion,
        movimientoId: mov.id,
      ),
    );
    await _cambio();
  }
}

/// Barra de abajo del teléfono al empezar (la persona la puede cambiar en "Más").
const barraMovilInicial = ['movimientos', 'presupuestos', 'ahorros'];

/// La app se llamó "Wallet" y luego "Finance 2.0": la primera vez que abre como "Finance" copia
/// todo (datos, cuentas de la nube, fotos y sesión) de la carpeta anterior más reciente a la
/// nueva. La carpeta vieja queda igual, como respaldo.
Future<void> migrarCarpetaAnterior() async {
  if (kIsWeb) return;
  final sep = Platform.pathSeparator;
  final nueva = await getApplicationSupportDirectory();
  if (await File('${nueva.path}${sep}finanzas.json').exists() ||
      await Directory('${nueva.path}${sep}usuarios').exists()) {
    return;
  }
  Directory? vieja;
  for (final nombre in const ['Finance 2.0', 'Wallet']) {
    final d = Directory('${nueva.parent.path}$sep$nombre');
    if (d.path != nueva.path && await d.exists()) {
      vieja = d;
      break;
    }
  }
  if (vieja == null) return;
  await _copiarCarpeta(vieja, nueva);
}

/// Carpeta del proyecto en la computadora principal: si existe, los datos se guardan ahí
/// (en "Datos") en vez de la carpeta normal de Windows.
const carpetaProyecto = r'D:\Way\Claude\Proyectos\Finance';

/// Dónde viven los datos: en la carpeta del proyecto si esta computadora la tiene; si no, en la
/// carpeta normal de la app (%APPDATA%\com.wayner\Finance).
Future<Directory> carpetaDeDatos() async {
  if (!kIsWeb && Platform.isWindows && await Directory(carpetaProyecto).exists()) {
    return Directory('$carpetaProyecto${Platform.pathSeparator}Datos');
  }
  return getApplicationSupportDirectory();
}

/// La primera vez que los datos van a la carpeta del proyecto, se copia todo (datos, cuentas
/// de la nube, fotos y sesión) desde la carpeta normal. La carpeta normal queda igual, como
/// respaldo.
Future<void> moverDatosAlProyecto() async {
  if (kIsWeb) return;
  final sep = Platform.pathSeparator;
  final destino = await carpetaDeDatos();
  final normal = await getApplicationSupportDirectory();
  if (destino.path == normal.path) return;
  if (await File('${destino.path}${sep}finanzas.json').exists() ||
      await Directory('${destino.path}${sep}usuarios').exists()) {
    return;
  }
  if (!await normal.exists()) return;
  await _copiarCarpeta(normal, destino);
}

Future<void> _copiarCarpeta(Directory desde, Directory hacia) async {
  final sep = Platform.pathSeparator;
  await hacia.create(recursive: true);
  await for (final e in desde.list()) {
    final nombre = e.uri.pathSegments.where((p) => p.isNotEmpty).last;
    if (e is File) {
      await e.copy('${hacia.path}$sep$nombre');
    } else if (e is Directory) {
      await _copiarCarpeta(e, Directory('${hacia.path}$sep$nombre'));
    }
  }
}

enum EstadoPagoQuincena {
  pagado('Pagado'),
  pendiente('Pendiente'),
  vencido('Vencido');

  const EstadoPagoQuincena(this.nombre);

  final String nombre;
}

/// Un pago de la quincena (pago mensual, cuota de crédito o pago pendiente).
class PagoQuincena {
  const PagoQuincena({
    required this.concepto,
    required this.fecha,
    required this.monto,
    required this.estado,
    this.pagoMensualId,
    this.creditoId,
    this.pagoCobroId,
    this.sobre,
  });

  final String concepto;
  final DateTime fecha;
  final double monto;
  final EstadoPagoQuincena estado;
  final String? pagoMensualId;
  final String? creditoId;
  final String? pagoCobroId;

  /// Sobre donde ya está apartado el dinero para este pago.
  final Sobre? sobre;
}

enum TipoMovCuenta {
  ingreso('Ingreso'),
  egreso('Egreso'),
  traspasoEntrada('Transferencia (entra)'),
  traspasoSalida('Transferencia (sale)'),
  reserva('Reserva en sobre'),
  liberacion('Liberación de sobre');

  const TipoMovCuenta(this.nombre);

  final String nombre;
}

/// Una fila del historial de una cuenta de dinero.
class MovimientoCuenta {
  const MovimientoCuenta({
    required this.fecha,
    required this.orden,
    required this.concepto,
    required this.tipo,
    required this.monto,
    this.metodo,
    this.relacion,
    this.movimientoId,
    this.saldo = 0,
  });

  final DateTime fecha;

  /// Para ordenar los del mismo día (id, crece con el tiempo).
  final String orden;
  final String concepto;
  final TipoMovCuenta tipo;
  final double monto;
  final MetodoPago? metodo;

  /// Sobre, pago, ahorro o crédito relacionado.
  final String? relacion;
  final String? movimientoId;

  /// Saldo de la cuenta después de este movimiento.
  final double saldo;

  /// Cuánto cambia el saldo de la cuenta (las reservas en sobres no lo cambian).
  double get efectoEnSaldo => switch (tipo) {
    TipoMovCuenta.ingreso || TipoMovCuenta.traspasoEntrada => monto,
    TipoMovCuenta.egreso || TipoMovCuenta.traspasoSalida => -monto,
    TipoMovCuenta.reserva || TipoMovCuenta.liberacion => 0,
  };

  MovimientoCuenta conSaldo(double s) => MovimientoCuenta(
    fecha: fecha,
    orden: orden,
    concepto: concepto,
    tipo: tipo,
    monto: monto,
    metodo: metodo,
    relacion: relacion,
    movimientoId: movimientoId,
    saldo: s,
  );
}

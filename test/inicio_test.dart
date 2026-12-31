import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:finanzas_flutter/data/finanzas_store.dart';
import 'package:finanzas_flutter/main.dart';
import 'package:finanzas_flutter/models/ahorro.dart';
import 'package:finanzas_flutter/models/credito.dart';
import 'package:finanzas_flutter/models/cuenta.dart';
import 'package:finanzas_flutter/models/financiero.dart';
import 'package:finanzas_flutter/models/inventario.dart';
import 'package:finanzas_flutter/models/movimiento.dart';
import 'package:finanzas_flutter/models/pago_cobro.dart';
import 'package:finanzas_flutter/models/presupuesto.dart';
import 'package:finanzas_flutter/screens/ahorros_page.dart' show AhorrosPage;
import 'package:finanzas_flutter/screens/carga_datos_page.dart';
import 'package:finanzas_flutter/screens/escritorio/menu_lateral.dart';
import 'package:finanzas_flutter/screens/movil/barra_movil.dart';
import 'package:finanzas_flutter/util/formato.dart';
import 'package:finanzas_flutter/util/importar.dart';
import 'package:finanzas_flutter/util/ortografia.dart';
import 'package:finanzas_flutter/util/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'desbordes.dart';

const paginas = [
  'Inicio',
  'Movimientos',
  'Carga de Datos',
  'Presupuestos',
  'Ahorros',
  'Pagos y Cobros',
  'Financiero',
  'Inventario Personal',
  'Apuntes',
  'Configuración',
];

/// Store en memoria (sin archivo) con datos de ejemplo en todas las secciones.
Future<FinanzasStore> storeDeEjemplo() async {
  final s = FinanzasStore()..cargando = false;
  final hoy = DateTime.now();
  await s.guardarMovimiento(
    Movimiento(
      id: nuevoId(),
      tipo: TipoMovimiento.ingreso,
      monto: 500000,
      categoria: 'Salario',
      fecha: hoy,
    ),
  );
  await s.guardarMovimiento(
    Movimiento(
      id: nuevoId(),
      tipo: TipoMovimiento.egreso,
      monto: 45000,
      categoria: 'Transporte',
      fecha: hoy,
      descripcion: 'Gasolina',
    ),
  );

  // Los ahorros personales están guardados en Multimoney (cuenta con intereses).
  await s.guardarGrupo(
    GrupoAhorro(
      id: 'g1',
      nombre: 'Ahorros personales',
      tipo: TipoCuenta.ahorro,
      grupoInteresId: 'g2',
    ),
  );
  await s.guardarCuenta(
    CuentaAhorro(
      id: 'moto',
      grupoId: 'g1',
      nombre: 'Motocicleta',
      meta: 1000000,
      movimientos: [
        MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.aporte, monto: 100000, fecha: hoy),
      ],
    ),
  );
  await s.guardarCuenta(CuentaAhorro(id: 'emerg', grupoId: 'g1', nombre: 'Emergencia'));
  await s.guardarGrupo(
    GrupoAhorro(id: 'g2', nombre: 'Multimoney', tipo: TipoCuenta.intereses, tasaAnual: 6),
  );
  await s.actualizarInteresAcumulado('g2', monto: 1500, fecha: hoy);
  await s.guardarCuenta(
    CuentaAhorro(
      id: 'mm',
      grupoId: 'g2',
      nombre: 'Cuenta principal',
      tasaAnual: 6,
      movimientos: [
        MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.saldoInicial, monto: 200000, fecha: hoy),
      ],
    ),
  );

  await s.setPresupuesto(TipoPresupuesto.gasto, 'Transporte', 40000);
  await s.setPresupuesto(TipoPresupuesto.ingreso, 'Salario', 800000);
  await s.setPresupuesto(TipoPresupuesto.ahorro, 'moto', 150000);

  await s.guardarPagoMensual(
    PagoMensual(id: 'internet', concepto: 'Internet', monto: 25000, dia: 5, categoria: 'Servicios'),
  );
  await s.guardarPagoCobro(
    PagoCobro(
      id: 'p1',
      tipo: TipoPagoCobro.pago,
      concepto: 'Marchamo',
      monto: 120000,
      vencimiento: hoy.subtract(const Duration(days: 2)),
      categoria: 'Transporte',
    ),
  );
  await s.guardarPagoCobro(
    PagoCobro(
      id: 'c1',
      tipo: TipoPagoCobro.cobro,
      concepto: 'Préstamo',
      contraparte: 'Juan',
      monto: 30000,
      vencimiento: hoy.add(const Duration(days: 10)),
      categoria: 'Otros ingresos',
    ),
  );

  await s.guardarCompra(Compra(id: 'cel', nombre: 'Celular', precio: 300000, ahorrado: 50000));
  await s.setConfigSalario(const ConfigSalario(brutoMensual: 1000000));
  await s.guardarCuentaDinero(
    CuentaDinero(id: 'bcr', nombre: 'Cuenta salario', tipo: TipoCuentaDinero.banco, entidad: 'BCR'),
  );
  await s.guardarCuentaDinero(
    CuentaDinero(id: 'efe', nombre: 'Efectivo', tipo: TipoCuentaDinero.efectivo),
  );
  await s.guardarSobre(
    Sobre(
      id: 'vac',
      bancoId: 'bcr',
      nombre: 'Vacaciones',
      movimientos: [MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.aporte, monto: 60000, fecha: hoy)],
    ),
  );
  await s.guardarCredito(
    Credito(
      id: 'carro',
      nombre: 'Préstamo del carro',
      tipo: TipoCredito.prestamo,
      monto: 1200000,
      tasaAnual: 12,
      plazoMeses: 12,
      primerPago: DateTime(hoy.year, hoy.month - 2, 15),
      cuota: Credito.calcularCuota(1200000, 12, 12),
      entidad: 'BCR',
    ),
    cuotasPrevias: 2,
  );
  await s.guardarArticulo(
    Articulo(
      id: 'lap',
      nombre: 'Laptop',
      categoria: 'Electrónica',
      marca: 'Lenovo IdeaPad 3',
      serie: 'PF3X9',
      valor: 450000,
      ubicacion: 'Escritorio',
    ),
  );
  await s.guardarArticulo(
    Articulo(
      id: 'bici',
      nombre: 'Bicicleta',
      categoria: 'Deporte',
      estado: EstadoArticulo.prestado,
      prestadoA: 'Juan',
      valor: 150000,
    ),
  );
  return s;
}

/// Un destino del menú lateral (el mismo texto puede aparecer también dentro de la página).
Finder enPanel(String nombre) =>
    find.descendant(of: find.byType(MenuLateral), matching: find.text(nombre));

/// Navega a una página como lo haría la persona según el ancho de la ventana.
Future<void> irA(WidgetTester tester, String pagina, Size tamano) async {
  final esConfig = pagina == 'Configuración';
  if (tamano.width < 720) {
    // Teléfono: Configuración desde la foto de Inicio; las páginas en la barra o en "Más".
    if (esConfig) {
      await tester.tap(
        find.descendant(of: find.byType(BarraMovil), matching: find.byTooltip('Inicio')),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byTooltip('Perfil y configuración'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Perfil y configuración'));
    } else {
      final enBarra = find.descendant(
        of: find.byType(BarraMovil),
        matching: find.byTooltip(pagina),
      );
      if (enBarra.evaluate().isNotEmpty) {
        await tester.tap(enBarra);
      } else {
        await tester.tap(find.byTooltip('Más'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(of: find.byType(BottomSheet), matching: find.text(pagina)),
        );
      }
    }
  } else if (tamano.width < 1100) {
    // Menú lateral angosto: solo íconos con su nombre al pasar el mouse.
    await tester.tap(
      find.descendant(of: find.byType(MenuLateral), matching: find.byTooltip(pagina)),
    );
  } else if (esConfig) {
    await tester.tap(
      find.descendant(of: find.byType(MenuLateral), matching: find.byIcon(Icons.settings_outlined)),
    );
  } else {
    await tester.tap(enPanel(pagina));
  }
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  group('Formato de montos', () {
    tearDown(() => monedaActual = Moneda.colones);

    test('miles con coma y decimales con punto', () {
      expect(dinero(1234567.5), '₡1,234,567.50');
      expect(dinero(-45000), '-₡45,000.00');
      expect(dinero(0.5), '₡0.50');
      monedaActual = Moneda.dolares;
      expect(dinero(1999.99), r'$1,999.99');
    });

    test('al escribir se agregan las comas y se limitan los decimales', () {
      const f = FormateadorMiles();
      TextEditingValue escribir(String texto) => f.formatEditUpdate(
        TextEditingValue.empty,
        TextEditingValue(
          text: texto,
          selection: TextSelection.collapsed(offset: texto.length),
        ),
      );
      expect(escribir('1234567').text, '1,234,567');
      expect(escribir('1234567.891').text, '1,234,567.89');
      expect(escribir('0012').text, '12');
      expect(escribir('1,2a3').text, '123');
      expect(escribir('1234').selection.baseOffset, 5, reason: 'cursor al final');
      expect(leerMonto('1,234,567.89'), 1234567.89);
    });

    test('la moneda elegida se guarda en los ajustes', () async {
      final s = await storeDeEjemplo();
      await s.setMoneda(Moneda.dolares);
      expect(dinero(10), r'$10.00');
      await s.setMoneda(Moneda.colones);
      expect(dinero(10), '₡10.00');
    });
  });

  group('Corrector ortográfico (diccionarios de Windows)', () {
    final c = CorrectorOrtografico.instancia;
    final hayEspanol = Platform.isWindows && c.instalado(Diccionario.espanol);

    test('marca palabras mal escritas y sugiere correcciones', () async {
      c
        ..activo = true
        ..diccionarios = {Diccionario.espanol, Diccionario.ingles};
      const texto = 'Pague el recivo de la luz';
      final spans = await c.fetchSpellCheckSuggestions(const Locale('es'), texto);
      final marcadas = [for (final s in spans!) texto.substring(s.range.start, s.range.end)];
      expect(marcadas, contains('recivo'));
      final recivo = spans.firstWhere(
        (s) => texto.substring(s.range.start, s.range.end) == 'recivo',
      );
      expect(recivo.suggestions, contains('recibo'));
    }, skip: hayEspanol ? false : 'Diccionario de español no instalado en Windows');

    test('con español e inglés activos, las palabras de ambos idiomas son válidas', () async {
      c.diccionarios = {Diccionario.espanol, Diccionario.ingles};
      final spans = await c.fetchSpellCheckSuggestions(const Locale('es'), 'Pago del gym mensual');
      expect(spans, isEmpty);
    }, skip: hayEspanol && c.instalado(Diccionario.ingles) ? false : 'Faltan diccionarios');

    test('desactivado no marca nada', () async {
      c.activo = false;
      addTearDown(() => c.activo = true);
      expect(await c.fetchSpellCheckSuggestions(const Locale('es'), 'recivo'), isEmpty);
    });
  });

  group('Reglas del dinero', () {
    test('ahorros y sobres bajan el disponible pero no son gasto', () async {
      final s = await storeDeEjemplo();
      expect(s.egresosMes, 45000);
      // 500k − 45k − 100k (aporte moto) − 60k (sobre); el saldo inicial de Multimoney no cuenta.
      expect(s.disponible, 295000);
      expect(s.totalGrupo('g1'), 100000);
      expect(s.totalAhorros(TipoCuenta.intereses), 200000);
      expect(s.totalSobres, 60000);
    });

    test(
      'pagar un gasto con un sobre no toca el disponible; borrar el gasto lo devuelve',
      () async {
        final s = await storeDeEjemplo();
        final antes = s.disponible;
        await s.gastarDeSobre(
          'vac',
          monto: 20000,
          fecha: DateTime.now(),
          categoria: 'Entretenimiento',
        );
        expect(s.egresosMes, 45000 + 20000);
        expect(s.disponible, antes);
        expect(s.totalSobres, 40000);

        final gasto = s.todos.firstWhere((m) => m.categoria == 'Entretenimiento');
        await s.eliminar(gasto.id);
        expect(s.totalSobres, 60000);
        expect(s.egresosMes, 45000);
      },
    );

    test('pago mensual: se paga por mes y borrar el gasto lo vuelve pendiente', () async {
      final s = await storeDeEjemplo();
      expect(s.mensualesPendientesMes, hasLength(1));
      await s.pagarMensual('internet', fecha: DateTime.now(), monto: 26000);
      expect(s.mensualesPendientesMes, isEmpty);
      expect(s.egresosMes, 45000 + 26000);

      s.cambiarMes(1);
      expect(s.mensualesPendientesMes, hasLength(1), reason: 'el mes siguiente sigue pendiente');
      s.cambiarMes(-1);

      final gasto = s.todos.firstWhere((m) => m.monto == 26000);
      await s.eliminar(gasto.id);
      expect(s.mensualesPendientesMes, hasLength(1));
    });

    test('pago pendiente: abonos parciales, pagar todo, deshacer', () async {
      final s = await storeDeEjemplo();
      final hoy = DateTime.now();
      await s.abonarPagoCobro('p1', monto: 50000, fecha: hoy, cuentaId: 'bcr');
      expect(s.egresosMes, 45000 + 50000);
      expect(s.pagoCobro('p1')!.pendiente, 70000);
      expect(s.pagoCobro('p1')!.completado, isFalse);
      expect(s.totalPendiente(TipoPagoCobro.pago), 70000);

      await s.abonarPagoCobro('p1', monto: 70000, fecha: hoy);
      expect(s.pagoCobro('p1')!.completado, isTrue);
      expect(s.egresosMes, 45000 + 120000);

      // Editar el gasto desde Movimientos actualiza el abono.
      final gasto = s.todos.firstWhere((m) => m.monto == 70000);
      await s.guardarMovimiento(gasto.copiar(monto: 60000));
      expect(s.pagoCobro('p1')!.pendiente, 10000);

      await s.deshacerPagoCobro('p1');
      expect(s.egresosMes, 45000);
      expect(s.totalPendiente(TipoPagoCobro.pago), 120000);
    });

    test('cobro pendiente: cada abono entra como ingreso', () async {
      final s = await storeDeEjemplo();
      await s.abonarPagoCobro('c1', monto: 10000, fecha: DateTime.now());
      expect(s.ingresosMes, 500000 + 10000);
      expect(s.totalPendiente(TipoPagoCobro.cobro), 20000);
    });

    test('retiro por reintegrar: crea pago pendiente y sus abonos vuelven al ahorro', () async {
      final s = await storeDeEjemplo();
      final hoy = DateTime.now();
      final disponibleAntes = s.disponible;
      await s.retirarConReintegro(
        'moto',
        monto: 30000,
        fecha: hoy,
        vencimiento: hoy.add(const Duration(days: 30)),
      );
      expect(s.cuenta('moto')!.saldo, 70000);
      expect(s.disponible, disponibleAntes + 30000, reason: 'el retiro vuelve al disponible');
      final reintegro = s
          .pagosCobros(TipoPagoCobro.pago, completados: false)
          .firstWhere((p) => p.esReintegro);
      expect(reintegro.monto, 30000);

      await s.abonarPagoCobro(reintegro.id, monto: 10000, fecha: hoy);
      expect(s.cuenta('moto')!.saldo, 80000, reason: 'el abono vuelve al ahorro');
      expect(s.egresosMes, 45000, reason: 'un reintegro no es gasto');
      expect(s.pagoCobro(reintegro.id)!.pendiente, 20000);

      // Borrar el retiro borra el pago pendiente y sus reintegros.
      final retiro = s.cuenta('moto')!.movimientos.firstWhere((m) => m.pagoCobroId != null);
      await s.eliminarMovAhorro('moto', retiro.id);
      expect(s.pagoCobro(reintegro.id), isNull);
      expect(s.cuenta('moto')!.saldo, 100000);
      expect(s.disponible, disponibleAntes);
    });

    test('aportar desde otro ahorro no toca el disponible', () async {
      final s = await storeDeEjemplo();
      final antes = s.disponible;
      await s.transferirEntreAhorros(
        desdeId: 'moto',
        haciaId: 'emerg',
        monto: 20000,
        fecha: DateTime.now(),
      );
      expect(s.cuenta('moto')!.saldo, 80000);
      expect(s.cuenta('emerg')!.saldo, 20000);
      expect(s.disponible, antes);

      final lado = s.cuenta('emerg')!.movimientos.single;
      await s.actualizarMovAhorro('emerg', lado.copiar(monto: 25000));
      expect(s.cuenta('moto')!.saldo, 75000, reason: 'se actualizan los dos lados');
      await s.eliminarMovAhorro('emerg', lado.id);
      expect(s.cuenta('moto')!.saldo, 100000, reason: 'se borran los dos lados');
    });

    test('cuentas y traspasos: saldo por cuenta, el traspaso no es ingreso ni gasto', () async {
      final s = await storeDeEjemplo();
      await s.guardarCuentaDinero(
        CuentaDinero(
          id: 'bcr',
          nombre: 'Cuenta salario',
          tipo: TipoCuentaDinero.banco,
          saldoInicial: 100000,
        ),
      );
      final disponibleAntes = s.disponible;
      await s.guardarTraspaso(
        Traspaso(id: 't1', desdeId: 'bcr', haciaId: 'efe', monto: 20000, fecha: DateTime.now()),
      );
      await s.guardarMovimiento(
        Movimiento(
          id: nuevoId(),
          tipo: TipoMovimiento.egreso,
          monto: 5000,
          categoria: 'Comida',
          fecha: DateTime.now(),
          cuentaId: 'efe',
          metodo: 'Efectivo',
        ),
      );
      expect(s.saldoCuenta('bcr'), 80000);
      expect(s.saldoCuenta('efe'), 15000);
      expect(s.disponible, disponibleAntes - 5000, reason: 'solo el gasto cambia el disponible');
      expect(await s.eliminarCuentaDinero('efe'), isTrue, reason: 'con movimientos se archiva');
      expect(s.cuentasActivas.map((c) => c.id), isNot(contains('efe')));
    });

    test('cuenta con intereses: acumulado del mes, cierre y capital de los ahorros', () async {
      final s = await storeDeEjemplo();
      final hoy = DateTime.now();
      final mm = s.grupo('g2')!;
      expect(mm.interesAbierto!.monto, 1500);
      expect(
        s.capitalCuentaInteres('g2'),
        200000 + 100000,
        reason: 'subcuenta + ahorros guardados',
      );

      await s.actualizarInteresAcumulado('g2', monto: 1800, fecha: hoy);
      expect(s.grupo('g2')!.intereses, hasLength(1), reason: 'se actualiza, no se duplica');
      await s.cerrarMesInteres('g2', mes: claveMes(hoy), monto: 1900, fecha: hoy);
      expect(s.grupo('g2')!.interesAbierto, isNull);
      expect(s.interesesCerrados, 1900);

      final disponible = s.disponible;
      await s.actualizarInteresAcumulado(
        'g2',
        monto: 60,
        fecha: DateTime(hoy.year, hoy.month + 1, 2),
      );
      expect(s.interesesAcumuladosAbiertos, 60);
      expect(s.disponible, disponible, reason: 'los intereses no cambian el disponible');
    });

    test('con disponible en 0, aportar a un ahorro no lo deja negativo', () async {
      final s = FinanzasStore()..cargando = false;
      final hace = DateTime(2025, 1, 10);
      await s.guardarGrupo(GrupoAhorro(id: 'g', nombre: 'Ahorros', tipo: TipoCuenta.ahorro));
      await s.guardarCuenta(CuentaAhorro(id: 'viejo', grupoId: 'g', nombre: 'Viejo'));
      await s.agregarMovAhorro(
        'viejo',
        MovAhorro(id: 'a1', tipo: TipoMovAhorro.aporte, monto: 50000, fecha: hace),
      );
      expect(s.disponible, 0, reason: 'sin ingresos registrados no queda en negativo');
      expect(s.retenidoSinRespaldo, 50000);
      expect(s.dineroTotal, 50000);

      // Llega un ingreso: el aporte viejo ya no lo toca (se hizo antes).
      await s.guardarMovimiento(
        Movimiento(
          id: 'sal',
          tipo: TipoMovimiento.ingreso,
          monto: 100000,
          categoria: 'Salario',
          fecha: DateTime(2025, 2, 1),
        ),
      );
      expect(s.disponible, 100000);
      // Un aporte nuevo sí sale del disponible.
      await s.agregarMovAhorro(
        'viejo',
        MovAhorro(id: 'a2', tipo: TipoMovAhorro.aporte, monto: 30000, fecha: DateTime(2025, 2, 2)),
      );
      expect(s.disponible, 70000);
      // Retirar libera, aunque sea sin reintegro o con reintegro.
      await s.agregarMovAhorro(
        'viejo',
        MovAhorro(id: 'r1', tipo: TipoMovAhorro.retiro, monto: 10000, fecha: DateTime(2025, 2, 3)),
      );
      expect(s.disponible, 80000);
      await s.retirarConReintegro(
        'viejo',
        monto: 5000,
        fecha: DateTime(2025, 2, 4),
        vencimiento: DateTime(2025, 3, 1),
      );
      expect(s.disponible, 85000, reason: 'el retiro por reintegrar también se libera');
      expect(s.totalPendiente(TipoPagoCobro.pago), 5000);
    });

    test(
      'retirar más de lo apartado en la app (con ahorro viejo) devuelve el monto completo',
      () async {
        final s = FinanzasStore()..cargando = false;
        await s.guardarGrupo(GrupoAhorro(id: 'g', nombre: 'Ahorros', tipo: TipoCuenta.ahorro));
        await s.guardarCuenta(CuentaAhorro(id: 'honda', grupoId: 'g', nombre: 'Honda'));
        // Ahorrado antes de usar la app.
        await s.agregarMovAhorro(
          'honda',
          MovAhorro(
            id: 'a0',
            tipo: TipoMovAhorro.aporte,
            monto: 75500,
            fecha: DateTime(2026, 6, 29),
          ),
        );
        await s.guardarMovimiento(
          Movimiento(
            id: 'sal',
            tipo: TipoMovimiento.ingreso,
            monto: 300000,
            categoria: 'Salario',
            fecha: DateTime(2026, 9, 28),
          ),
        );
        await s.agregarMovAhorro(
          'honda',
          MovAhorro(
            id: 'a1',
            tipo: TipoMovAhorro.aporte,
            monto: 146500,
            fecha: DateTime(2026, 9, 28),
          ),
        );
        expect(s.disponible, 153500);
        // Se sacan ₡150,000 al banco: entran completos, no solo los ₡146,500 apartados acá.
        await s.agregarMovAhorro(
          'honda',
          MovAhorro(
            id: 'r1',
            tipo: TipoMovAhorro.retiro,
            monto: 150000,
            fecha: DateTime(2026, 10, 22),
          ),
        );
        expect(s.disponible, 303500);
        expect(s.cuenta('honda')!.saldo, 72000);
        // Un retiro de antes de usar la app no mueve el disponible de hoy.
        await s.agregarMovAhorro(
          'honda',
          MovAhorro(id: 'r0', tipo: TipoMovAhorro.retiro, monto: 5000, fecha: DateTime(2026, 7, 1)),
        );
        expect(s.disponible, 303500);
      },
    );

    test('tarjeta de Ahorros: lo que hay hoy (sin negativos) + intereses', () async {
      final s = await storeDeEjemplo();
      // moto 100k + Multimoney 200k; intereses del mes 1,500.
      expect(s.ahorroActual, 300000);
      expect(s.interesesGenerados, 1500);
      // Un retiro por reintegrar mayor que el saldo no resta de más.
      await s.retirarConReintegro(
        'emerg',
        monto: 40000,
        fecha: DateTime.now(),
        vencimiento: DateTime.now().add(const Duration(days: 30)),
      );
      expect(s.cuenta('emerg')!.saldo, -40000);
      expect(s.ahorroActual, 300000, reason: 'la subcuenta en negativo cuenta como 0');
    });

    test('métodos de pago editables; los datos viejos se leen', () async {
      final s = await storeDeEjemplo();
      await s.guardarMovimiento(
        Movimiento(
          id: 'm',
          tipo: TipoMovimiento.egreso,
          monto: 1000,
          categoria: 'Comida',
          fecha: DateTime.now(),
          metodo: 'SINPE Móvil',
        ),
      );
      expect(await s.guardarMetodoPago('Sinpe móvil'), isFalse, reason: 'ya existe');
      expect(await s.guardarMetodoPago('SINPE', anterior: 'SINPE Móvil'), isTrue);
      expect(s.todos.firstWhere((m) => m.id == 'm').metodo, 'SINPE');
      await s.guardarMetodoPago('PayPal');
      expect(s.metodosPago.last, 'PayPal');
      await s.moverMetodoPago(s.metodosPago.length - 1, 0);
      expect(s.metodosPago.first, 'PayPal');
      await s.eliminarMetodoPago('SINPE');
      expect(s.metodosPago, isNot(contains('SINPE')));
      expect(s.todos.firstWhere((m) => m.id == 'm').metodo, 'SINPE', reason: 'lo conserva');

      final viejo = Movimiento.fromJson({
        'id': 'x',
        'tipo': 'egreso',
        'monto': 5,
        'categoria': 'Comida',
        'fecha': DateTime(2026).toIso8601String(),
        'metodo': 'tarjetaCredito',
      });
      expect(viejo.metodo, 'Tarjeta de crédito');
      expect(
        CuentaDinero.fromJson({'id': 'w', 'nombre': 'PayPal', 'tipo': 'billetera'}).tipo,
        TipoCuentaDinero.banco,
        reason: 'las billeteras pasan a cuentas',
      );
    });

    test('presupuesto por periodicidad y ajuste de un mes', () async {
      final s = FinanzasStore()..cargando = false;
      final linea = LineaPresupuesto(
        id: 'l',
        tipo: 'gasto',
        clave: 'Servicios',
        monto: 30000,
        periodicidad: Periodicidad.trimestral,
        inicio: DateTime(2026, 1, 1),
      );
      expect(linea.calculadoEn(DateTime(2026, 1)), 30000);
      expect(linea.calculadoEn(DateTime(2026, 2)), 0);
      expect(linea.calculadoEn(DateTime(2026, 4)), 30000);
      expect(linea.calculadoEn(DateTime(2025, 12)), 0, reason: 'antes del inicio');
      final quincenal = linea.copiar(periodicidad: Periodicidad.quincenal);
      expect(quincenal.calculadoEn(DateTime(2026, 3)), 60000);
      final semanal = linea.copiar(periodicidad: Periodicidad.semanal);
      // Enero 2026 empieza en jueves: jueves 1, 8, 15, 22, 29.
      expect(semanal.calculadoEn(DateTime(2026, 1)), 5 * 30000);

      await s.guardarLinea(linea);
      await s.ajustarLineaMes('l', DateTime(2026, 4), 45000);
      final guardada = s.lineas(TipoPresupuesto.gasto).single;
      expect(guardada.enMes(DateTime(2026, 4)), 45000);
      expect(guardada.ajustadoEn(DateTime(2026, 4)), isTrue);
      expect(guardada.enMes(DateTime(2026, 7)), 30000, reason: 'los demás meses no cambian');
      await s.ajustarLineaMes('l', DateTime(2026, 4), null);
      expect(s.lineas(TipoPresupuesto.gasto).single.ajustadoEn(DateTime(2026, 4)), isFalse);
    });

    test('dólares: pago mensual y movimiento se convierten con el tipo de cambio', () async {
      final s = await storeDeEjemplo();
      await s.setTipoCambioManual(500);
      expect(s.aPrincipal(2.99, 'USD'), closeTo(1495, 0.001));
      expect(s.aPrincipal(1000, null), 1000);
      await s.guardarPagoMensual(
        PagoMensual(
          id: 'spotify',
          concepto: 'Spotify',
          monto: 2.99,
          dia: 1,
          categoria: 'Entretenimiento',
          moneda: 'USD',
        ),
      );
      final spotify = s.pagosMensuales.firstWhere((p) => p.id == 'spotify');
      expect(s.montoMensual(spotify), closeTo(1495, 0.001));
      await s.pagarMensual(
        'spotify',
        fecha: DateTime.now(),
        monto: 2.99 * 460,
        montoOriginal: 2.99,
        monedaOriginal: 'USD',
        tipoCambio: 460,
      );
      final gasto = s.todos.firstWhere((m) => m.descripcion.startsWith('Spotify'));
      expect(gasto.monto, closeTo(1375.4, 0.001), reason: 'al tipo de cambio del pago');
      expect(gasto.enOtraMoneda, isTrue);
    });

    test('crédito: cuota fija, interés sobre el saldo, amortización y borrar el gasto', () async {
      final s = await storeDeEjemplo();
      final cuota = Credito.calcularCuota(1200000, 12, 12);
      expect(cuota, closeTo(106618.55, 0.01), reason: 'sistema francés');
      expect(Credito.calcularCuota(120000, 0, 12), 10000, reason: 'a cuotas sin interés');

      var c = s.credito('carro')!;
      expect(c.cuotasPagadas, 2, reason: 'cuotas previas');
      expect(c.cuotasRestantes, 10);
      final saldoAntes = c.saldo;
      final egresos = s.egresosMes;
      final disponible = s.disponible;

      await s.pagarCuota('carro', monto: cuota, fecha: DateTime.now());
      c = s.credito('carro')!;
      final pago = c.pagos.last;
      expect(pago.interes, closeTo(saldoAntes * 0.01, 0.01), reason: '1% mensual del saldo');
      expect(c.saldo, closeTo(saldoAntes - (cuota - pago.interes), 0.01));
      expect(s.egresosMes, closeTo(egresos + cuota, 0.01), reason: 'la cuota es un gasto');
      expect(s.disponible, closeTo(disponible - cuota, 0.01));

      // Amortización extraordinaria reduciendo cuotas.
      final restantes = c.cuotasRestantes;
      await s.amortizarCredito('carro', monto: 300000, fecha: DateTime.now());
      c = s.credito('carro')!;
      expect(c.cuotasRestantes, lessThan(restantes));
      expect(c.cuota, closeTo(cuota, 0.01), reason: 'la cuota no cambia');
      // ... o reduciendo la cuota (mismo plazo).
      final r2 = c.cuotasRestantes;
      await s.amortizarCredito('carro', monto: 100000, fecha: DateTime.now(), reducirCuota: true);
      c = s.credito('carro')!;
      expect(c.cuota, lessThan(cuota));
      expect(c.cuotasRestantes, r2);

      // Borrar el gasto de la cuota la quita del crédito.
      final movCuota = s.todos.firstWhere((m) => m.id == pago.movimientoId);
      await s.eliminar(movCuota.id);
      expect(s.credito('carro')!.pagos.any((p) => p.id == pago.id), isFalse);

      // Pagar el saldo completo lo cancela.
      c = s.credito('carro')!;
      await s.amortizarCredito('carro', monto: c.saldo, fecha: DateTime.now());
      expect(s.credito('carro')!.cancelado, isTrue);
      expect(s.credito('carro')!.proximaCuota, isNull);
    });

    test('inventario: guardar, imagen y borrar', () async {
      final s = await storeDeEjemplo();
      expect(s.valorInventario, 600000);
      final nombre = await s.guardarImagen(Uint8List.fromList([1, 2, 3]), 'png');
      expect(s.archivoImagen(nombre).existsSync(), isTrue);
      final lap = s.inventario.firstWhere((a) => a.id == 'lap');
      await s.guardarArticulo(lap.copiar(imagen: nombre));
      await s.eliminarArticulo('lap');
      expect(s.archivoImagen(nombre).existsSync(), isFalse, reason: 'se borra la foto');
      expect(s.inventario.map((a) => a.id), ['bici']);
      expect(s.categoriasInventario, contains('Deporte'));
    });

    test(
      'ahorros sin respaldo: los de antes de la app no mueven el disponible; retirar después sí',
      () async {
        final s = FinanzasStore()..cargando = false;
        final dia = DateTime(2026, 9, 1);
        await s.guardarGrupo(
          GrupoAhorro(id: 'mm', nombre: 'Multimoney', tipo: TipoCuenta.intereses),
        );
        await s.guardarCuenta(
          CuentaAhorro(
            id: 'm',
            grupoId: 'mm',
            nombre: 'Multimoney',
            movimientos: [
              MovAhorro(id: '1', tipo: TipoMovAhorro.saldoInicial, monto: 200000, fecha: dia),
            ],
          ),
        );
        // Disponible en 0: aportar y retirar lo viejo no deja nada negativo ni suma.
        await s.agregarMovAhorro(
          'm',
          MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.aporte, monto: 50000, fecha: dia),
        );
        expect(s.disponible, 0);
        await s.agregarMovAhorro(
          'm',
          MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.retiro, monto: 80000, fecha: dia),
        );
        expect(s.disponible, 0, reason: 'lo que nunca salió del disponible no vuelve a él');
        expect(s.retenidoSinRespaldo, 170000);

        // Ya con dinero: aportar lo aparta y retirarlo lo devuelve.
        final dia2 = DateTime(2026, 9, 15);
        await s.guardarMovimiento(
          Movimiento(
            id: nuevoId(),
            tipo: TipoMovimiento.ingreso,
            monto: 100000,
            categoria: 'Salario',
            fecha: dia2,
          ),
        );
        await s.agregarMovAhorro(
          'm',
          MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.aporte, monto: 30000, fecha: dia2),
        );
        expect(s.disponible, 70000);
        // Retirar desde que empezó el registro devuelve el monto completo (la plata entra a la
        // cuenta), aunque solo 30,000 hayan salido del disponible.
        await s.agregarMovAhorro(
          'm',
          MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.retiro, monto: 50000, fecha: dia2),
        );
        expect(s.disponible, 120000);
        expect(s.disponible >= 0, isTrue);
      },
    );

    test('categorías por página: gastos, ingresos, compras e inventario', () async {
      final s = await storeDeEjemplo();
      expect(s.categoriasDe(TipoCategoria.compra), contains('Tecnología'));
      expect(await s.agregarCategoriaEn(TipoCategoria.compra, 'Electrodomésticos'), isTrue);
      expect(await s.agregarCategoriaEn(TipoCategoria.compra, 'electrodomésticos'), isFalse);
      expect(await s.agregarCategoriaEn(TipoCategoria.inventario, 'Cocina'), isTrue);
      expect(s.categoriasInventario, contains('Cocina'));
      expect(await s.agregarCategoriaEn(TipoCategoria.gasto, 'Mascotas'), isTrue);
      expect(s.categorias(TipoMovimiento.egreso), contains('Mascotas'));
      await s.eliminarCategoriaEn(TipoCategoria.compra, 'Electrodomésticos');
      expect(s.categoriasDe(TipoCategoria.compra), isNot(contains('Electrodomésticos')));
      // Una compra vieja con categoría escrita a mano la conserva en la lista al cargar.
      final copia = FinanzasStore()..cargando = false;
      await s.guardarCompra(Compra(id: 'x', nombre: 'Tele', precio: 1, categoria: 'Pantallas'));
      await copia.importar(s.respaldoTexto);
      expect(copia.categoriasDe(TipoCategoria.compra), contains('Pantallas'));
    });

    test('Multimoney suma las subcuentas guardadas en él (elegidas una por una)', () async {
      final s = await storeDeEjemplo();
      // En el ejemplo el principal g1 (moto 100k + emerg 0) está guardado en g2.
      expect(s.capitalCuentaInteres('g2'), 300000);
      // Elegir solo "emerg": moto deja de contar aunque su principal diga Multimoney.
      await s.setGuardadasEn('g2', {'emerg'});
      expect(s.subcuentasGuardadasEn('g2').map((c) => c.id), ['emerg']);
      expect(s.capitalCuentaInteres('g2'), 200000);
      await s.setGuardadasEn('g2', {'moto', 'emerg'});
      expect(s.capitalCuentaInteres('g2'), 300000);
      // Se guarda en los datos.
      final copia = CuentaAhorro.fromJson(
        jsonDecode(jsonEncode(s.cuenta('moto')!.toJson())) as Map<String, dynamic>,
      );
      expect(copia.guardadoEn, 'g2');
    });

    test('reintegro indefinido y editar un pago pendiente conserva sus abonos', () async {
      final s = await storeDeEjemplo();
      final hoy = DateTime.now();
      await s.retirarConReintegro(
        'moto',
        monto: 30000,
        fecha: hoy,
        vencimiento: hoy,
        sinVencimiento: true,
      );
      final r = s
          .pagosCobros(TipoPagoCobro.pago, completados: false)
          .firstWhere((p) => p.esReintegro);
      expect(r.sinVencimiento, isTrue);
      expect(
        s.pagosCobros(TipoPagoCobro.pago, completados: false).last.id,
        r.id,
        reason: 'los indefinidos van al final',
      );
      await s.abonarPagoCobro(r.id, monto: 10000, fecha: hoy);
      await s.guardarPagoCobro(r.copiar(concepto: 'Devolver a la moto', sinVencimiento: false));
      final editado = s.pagoCobro(r.id)!;
      expect(editado.concepto, 'Devolver a la moto');
      expect(editado.pagado, 10000, reason: 'no se pierden los abonos');
      expect(editado.esReintegro, isTrue);
      expect(editado.sinVencimiento, isFalse);
    });

    test('carga datos v3: los bancos de los sobres pasan a ser cuentas', () async {
      final v3 = {
        'version': 3,
        'bancos': [
          {'id': 'b1', 'nombre': 'BN'},
        ],
        'sobres': [
          {'id': 's1', 'bancoId': 'b1', 'nombre': 'Marchamo', 'movimientos': []},
        ],
        'pagosCobros': [
          {
            'id': 'x',
            'tipo': 'pago',
            'concepto': 'Luz',
            'monto': 20000,
            'vencimiento': DateTime(2026, 9, 12).toIso8601String(),
            'categoria': 'Servicios',
            'completado': true,
            'fechaCompletado': DateTime(2026, 9, 10).toIso8601String(),
            'movimientoId': 'm1',
          },
        ],
      };
      final archivo = File('${Directory.systemTemp.path}/finanzas_v3_test.json')
        ..writeAsStringSync(jsonEncode(v3));
      addTearDown(archivo.deleteSync);
      final s = FinanzasStore()..cargando = false;
      await s.importar(archivo.readAsStringSync());
      expect(s.cuentaDinero('b1')!.tipo, TipoCuentaDinero.banco);
      expect(s.sobresDe('b1').single.nombre, 'Marchamo');
      final luz = s.pagosCobros(TipoPagoCobro.pago, completados: true).single;
      expect(luz.abonos.single.monto, 20000, reason: 'el pago completado pasa a un abono');
    });

    test('salario: registra el neto, editarlo actualiza el mismo ingreso', () async {
      final s = await storeDeEjemplo();
      final pct = s.configSalario.porcentajeDeducciones; // 15.83
      await s.guardarPagoSalario(
        PagoSalario(id: 'q1', fecha: DateTime.now(), bruto: 500000, porcentajeDeducciones: pct),
      );
      final neto = 500000 * (1 - pct / 100);
      expect(s.ingresosMes, closeTo(500000 + neto, 0.01));

      final p = s.pagosSalario.single;
      await s.guardarPagoSalario(
        PagoSalario(
          id: p.id,
          fecha: p.fecha,
          bruto: 500000,
          bonos: 40000,
          porcentajeDeducciones: pct,
          movimientoId: p.movimientoId,
        ),
      );
      expect(s.todos.where((m) => m.categoria == 'Salario'), hasLength(2));
      expect(s.ingresosMes, closeTo(500000 + 540000 * (1 - pct / 100), 0.01));

      await s.eliminarPagoSalario(p.id);
      expect(s.pagosSalario, isEmpty);
      expect(s.ingresosMes, 500000);
    });

    test('compras: comprar registra el gasto y deshacer la devuelve a por comprar', () async {
      final s = await storeDeEjemplo();
      await s.marcarComprada(
        'cel',
        precio: 280000,
        fecha: DateTime.now(),
        categoria: 'Otros gastos',
      );
      expect(s.compras.single.estado, EstadoCompra.comprada);
      expect(s.egresosMes, 45000 + 280000);
      await s.deshacerCompra('cel');
      expect(s.compras.single.estado, EstadoCompra.porComprar);
      expect(s.egresosMes, 45000);
    });

    test('presupuestos de gasto, ingreso y ahorro miden lo real del mes', () async {
      final s = await storeDeEjemplo();
      expect(s.realPresupuesto(TipoPresupuesto.gasto, 'Transporte'), 45000);
      expect(s.realPresupuesto(TipoPresupuesto.ingreso, 'Salario'), 500000);
      expect(s.realPresupuesto(TipoPresupuesto.ahorro, 'moto'), 100000);
      await s.eliminarCuenta('moto');
      expect(s.presupuestos(TipoPresupuesto.ahorro), isEmpty);
    });

    test('patrimonio = disponible + ahorros + sobres + por cobrar − por pagar', () async {
      final s = await storeDeEjemplo();
      expect(s.patrimonioNeto, 295000 + 300000 + 60000 + 30000 - 120000);
    });

    test('pago mensual en meses cortos usa el último día', () {
      final p = PagoMensual(id: 'x', concepto: 'x', monto: 1, dia: 31, categoria: 'x');
      expect(p.vencimientoEn(DateTime(2026, 2)), DateTime(2026, 2, 28));
    });

    test('carga datos del formato anterior (v2)', () async {
      final v2 = {
        'version': 2,
        'movimientos': [],
        'presupuestos': {'Comida': 100000},
        'cuentas': [
          {'id': 'a', 'nombre': 'Viaje', 'tipo': 'ahorro', 'movimientos': []},
          {'id': 'b', 'nombre': 'CDP', 'tipo': 'inversion', 'movimientos': []},
        ],
        'pagosCobros': [
          {
            'id': 'luz',
            'tipo': 'pago',
            'concepto': 'Luz',
            'monto': 20000,
            'vencimiento': DateTime(2026, 9, 12).toIso8601String(),
            'categoria': 'Servicios',
            'recurrente': true,
            'completado': false,
          },
        ],
      };
      final archivo = File('${Directory.systemTemp.path}/finanzas_v2_test.json')
        ..writeAsStringSync(jsonEncode(v2));
      addTearDown(archivo.deleteSync);
      final s = FinanzasStore()..cargando = false;
      await s.importar(archivo.readAsStringSync());
      expect(s.presupuestos(TipoPresupuesto.gasto), {'Comida': 100000});
      expect(s.grupos.map((g) => g.nombre), containsAll(['Ahorros', 'Inversiones']));
      expect(
        s.cuentasDe(s.grupos.firstWhere((g) => g.tipo == TipoCuenta.ahorro).id).single.nombre,
        'Viaje',
      );
      expect(s.pagosMensuales.single.dia, 12);
      expect(s.pagosCobros(TipoPagoCobro.pago, completados: false), isEmpty);
    });
  });

  testWidgets('registra un gasto en Inicio y lo encuentra buscando en Movimientos', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await storeDeEjemplo();
    await tester.pumpWidget(FinanzasApp(store: store));
    await tester.pumpAndSettle();

    // El formulario ya no está en la página: se abre con el botón + de abajo a la derecha.
    expect(find.text('Registrar Movimiento'), findsNothing);
    await tester.tap(find.byTooltip('Registrar movimiento'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Monto'), '12500');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Descripción'),
      'Almuerzo con equipo',
    );
    await tester.tap(find.text('Registrar').last);
    await tester.pumpAndSettle();
    expect(store.egresosMes, 45000 + 12500);
    expect(find.byType(Dialog), findsNothing, reason: 'la tarjeta se cierra al registrar');

    await tester.tap(enPanel('Movimientos'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'almuerzo');
    await tester.pumpAndSettle();
    expect(find.text('Gastos (1)'), findsOneWidget);
    expect(find.textContaining('Almuerzo con equipo'), findsOneWidget);
  });

  testWidgets('menú lateral: con nombres en ventana ancha, solo íconos en angosta', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(FinanzasApp(store: await storeDeEjemplo()));
    await tester.pumpAndSettle();
    expect(enPanel('Movimientos'), findsOneWidget);
    tester.view.physicalSize = const Size(1000, 900);
    await tester.pumpAndSettle();
    expect(enPanel('Movimientos'), findsNothing, reason: 'solo íconos');
    expect(
      find.descendant(of: find.byType(MenuLateral), matching: find.byTooltip('Movimientos')),
      findsOneWidget,
    );
  });

  testWidgets('en Configuración las tarjetas aparecen cerradas y se despliegan', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(FinanzasApp(store: await storeDeEjemplo()));
    await tester.pumpAndSettle();
    await irA(tester, 'Configuración', const Size(1400, 900));

    expect(find.text('Probalo acá'), findsNothing);
    await tester.tap(find.text('Corrector Ortográfico'));
    await tester.pumpAndSettle();
    expect(find.text('Probalo acá'), findsOneWidget);
    await tester.tap(find.text('Corrector Ortográfico'));
    await tester.pumpAndSettle();
    expect(find.text('Probalo acá'), findsNothing);

    // Cuentas (con métodos de pago) y tipo de cambio se abren sin errores.
    await tester.tap(find.text('Cuentas'));
    await tester.pumpAndSettle();
    expect(find.text('Métodos de pago'), findsOneWidget);
    expect(find.text('SINPE Móvil'), findsOneWidget);
    await tester.ensureVisible(find.text('Nuevo método de pago'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuevo método de pago'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'PayPal');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('PayPal'), findsOneWidget);
    await tester.ensureVisible(find.text('Nueva cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nueva cuenta'));
    await tester.pumpAndSettle();
    expect(find.text('Billetera'), findsNothing);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tipo de Cambio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tipo de Cambio'));
    await tester.pumpAndSettle();
    expect(find.text('Escribir a mano'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('créditos: detalle con tabla de cuotas, pagar cuota; inventario: nuevo artículo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await storeDeEjemplo();
    await tester.pumpWidget(FinanzasApp(store: store));
    await tester.pumpAndSettle();
    await irA(tester, 'Financiero', const Size(1400, 900));
    await tester.tap(find.text('Créditos'));
    await tester.pumpAndSettle();
    expect(find.text('Préstamo del carro'), findsOneWidget);

    await tester.tap(find.text('Ver detalle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plan de Pagos'));
    await tester.pumpAndSettle();
    expect(find.byType(DataTable), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pagar cuota'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pagar'));
    await tester.pumpAndSettle();
    expect(store.credito('carro')!.cuotasPagadas, 3);

    await irA(tester, 'Inventario Personal', const Size(1400, 900));
    await tester.tap(find.byTooltip('Nuevo artículo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Televisor');
    await tester.tap(find.text('Prestado'));
    await tester.pumpAndSettle();
    expect(find.text('Prestado a'), findsOneWidget);
    await tester.ensureVisible(find.text('Guardar'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(store.inventario.map((a) => a.nombre), contains('Televisor'));
    expect(tester.takeException(), isNull);
  });

  for (final ancho in [1400.0, 400.0]) {
    testWidgets('carga de datos: columnas detectadas, revisión y registrar (${ancho.toInt()}px)', (
      tester,
    ) async {
      tester.view.physicalSize = Size(ancho, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = await storeDeEjemplo();
      final hoy = DateTime.now();
      await store.guardarFuente(
        FuenteImportacion(
          id: 'bcr',
          nombre: 'BCR',
          tipo: TipoFuente.banco,
          formato: FormatoArchivo.csv,
        ),
      );
      final f = '${hoy.day}/${hoy.month}/${hoy.year}';
      final csv =
          'Estado de cuenta\n\nFecha;Descripción;Débito;Crédito\n'
          '$f;WALMART ESCAZU;25.000,00;\n'
          '$f;SALARIO SETIEMBRE;;500.000,00\n'
          '$f;SUPER;45.000,00;\n';
      await tester.pumpWidget(
        MaterialApp(
          theme: temaDe(TemaApp.verde),
          home: Scaffold(
            body: CargaDatosPage(
              store: store,
              archivoDePrueba: ('estado.csv', Uint8List.fromList(utf8.encode(csv))),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('¿Qué columna es cada cosa?'), findsOneWidget);
      await tester.ensureVisible(find.text('Ver movimientos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver movimientos'));
      await tester.pumpAndSettle();
      expect(find.text('Revisá antes de registrar'), findsOneWidget);
      // El salario de 500k y los 45k de hoy ya existen en el ejemplo: quedan desmarcados.
      expect(find.textContaining('parecen repetidos'), findsOneWidget);
      final antes = store.todos.length;
      await tester.ensureVisible(find.text('Registrar 1 movimiento'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar 1 movimiento'));
      await tester.pumpAndSettle();
      expect(store.todos.length, antes + 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('un principal se abre y muestra sus subcuentas', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(FinanzasApp(store: await storeDeEjemplo()));
    await tester.pumpAndSettle();

    await tester.tap(enPanel('Ahorros'));
    await tester.pumpAndSettle();
    // Aparece como principal y también dentro de la tarjeta de Multimoney (está guardado ahí).
    await tester.tap(find.text('Ahorros personales').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Nueva subcuenta'), findsOneWidget);
    expect(find.text('Motocicleta'), findsOneWidget);
    expect(find.text('Emergencia'), findsOneWidget);
    expect(find.text('Cuenta principal'), findsNothing);

    await tester.tap(find.byTooltip('Volver'));
    await tester.pumpAndSettle();
    expect(find.text('Multimoney'), findsOneWidget);
  });

  testWidgets('Aportar: las opciones largas se ven completas (pantalla angosta)', (tester) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await storeDeEjemplo();
    await store.guardarCuenta(
      CuentaAhorro(id: 'largo', grupoId: 'g1', nombre: 'Ajuste de préstamos del trabajo y otros'),
    );
    await tester.pumpWidget(FinanzasApp(store: store));
    await tester.pumpAndSettle();
    await irA(tester, 'Ahorros', const Size(400, 860));
    await tester.tap(find.text('Ahorros personales').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aportar').first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Del disponible').first);
    await tester.pumpAndSettle();
    const largo =
        'De otro ahorro: Ahorros personales › Ajuste de préstamos del trabajo y otros (₡0.00)';
    expect(find.text(largo), findsWidgets, reason: 'el texto completo, sin "…"');
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(largo).last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'la opción elegida también se ve completa');
  });

  for (final ancho in [1400.0, 400.0]) {
    testWidgets('Inicio (rediseño): saldo, gastos, recientes, asistente y detalle de cuenta '
        '(${ancho.toInt()}px)', (tester) async {
      tester.view.physicalSize = Size(ancho, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = await storeDeEjemplo();
      await tester.pumpWidget(FinanzasApp(store: store));
      await tester.pumpAndSettle();
      // Rediseño: saldo, gastos del mes y movimientos recientes (y en la computadora,
      // próximos pagos y ahorros).
      expect(find.text('Saldo Disponible'), findsOneWidget);
      expect(find.text(dinero(store.disponibleActual)), findsOneWidget);
      expect(find.textContaining('Gastos de '), findsOneWidget);
      expect(find.text('Movimientos Recientes'), findsOneWidget);
      if (ancho >= 720) {
        expect(find.text('Próximos Pagos'), findsOneWidget);
        expect(find.textContaining('Ahorros'), findsWidgets);
      }
      expect(tester.takeException(), isNull, reason: '${desbordes(tester)}');

      // Asistente IA (sin clave: pide la clave).
      await tester.ensureVisible(find.text('IA'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('IA'));
      await tester.pumpAndSettle();
      expect(find.text('API Key de Gemini'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      // Registrar un gasto pagado con un sobre desde el acceso rápido.
      await tester.ensureVisible(find.byTooltip('Registrar movimiento'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Registrar movimiento'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '10000');
      await tester.tap(
        find.textContaining(ancho >= 720 ? 'Disponible (' : 'No, del disponible').last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Vacaciones (').last);
      await tester.pumpAndSettle();
      final disponible = store.disponible;
      await tester.ensureVisible(find.text('Registrar').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar').last);
      await tester.pumpAndSettle();
      expect(store.totalSobres, 50000, reason: 'salió del sobre');
      expect(store.disponible, disponible, reason: 'el libre no cambia');

      // Historial de una cuenta.
      await irA(tester, 'Configuración', Size(ancho, 900));
      await tester.tap(find.text('Cuentas'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Cuenta salario · BCR'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cuenta salario · BCR'));
      await tester.pumpAndSettle();
      expect(find.text('Cómo cambió el saldo'), findsOneWidget);
      expect(find.textContaining('Sobre Vacaciones'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  for (final tema in TemaApp.values) {
    for (final tamano in const [Size(1400, 900), Size(900, 700), Size(400, 860)]) {
      testWidgets('todas las páginas y pestañas se muestran sin errores '
          '(tema ${tema.nombre}, ${tamano.width.toInt()}px)', (tester) async {
        tester.view.physicalSize = tamano;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final store = await storeDeEjemplo();
        await store.setTema(tema);
        await tester.pumpWidget(FinanzasApp(store: store));
        await tester.pumpAndSettle();

        for (final pagina in paginas) {
          await irA(tester, pagina, tamano);
          expect(tester.takeException(), isNull, reason: 'Página $pagina ${desbordes(tester)}');

          if (pagina == 'Ahorros') {
            // Detalle de la cuenta con intereses y de un principal de ahorro.
            for (final principal in ['Multimoney', 'Ahorros personales']) {
              // La lista solo construye lo visible: bajar hasta que aparezca.
              final lista = find
                  .descendant(of: find.byType(AhorrosPage), matching: find.byType(Scrollable))
                  .first;
              for (var i = 0; i < 20 && find.text(principal).evaluate().isEmpty; i++) {
                await tester.drag(lista, const Offset(0, -200));
                await tester.pumpAndSettle();
              }
              await tester.ensureVisible(find.text(principal).first);
              await tester.pumpAndSettle();
              await tester.tap(find.text(principal).first);
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull, reason: 'Detalle $principal');
              await tester.tap(find.byTooltip('Volver'));
              await tester.pumpAndSettle();
            }
          }

          final pestanas = find.descendant(of: find.byType(TabBar), matching: find.byType(Tab));
          for (var i = 0; i < pestanas.evaluate().length; i++) {
            final texto = find.descendant(of: pestanas.at(i), matching: find.byType(Text));
            await tester.ensureVisible(texto);
            await tester.pumpAndSettle();
            await tester.tap(texto);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'Página $pagina, pestaña $i');
          }
        }
      });
    }
  }
}

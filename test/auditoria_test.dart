import 'package:finanzas_flutter/data/finanzas_store.dart';
import 'package:finanzas_flutter/models/ahorro.dart';
import 'package:finanzas_flutter/models/apunte.dart';
import 'package:finanzas_flutter/models/credito.dart';
import 'package:finanzas_flutter/models/cuenta.dart';
import 'package:finanzas_flutter/models/financiero.dart';
import 'package:finanzas_flutter/models/movimiento.dart';
import 'package:finanzas_flutter/models/pago_cobro.dart';
import 'package:finanzas_flutter/util/gemini.dart';
import 'package:flutter_test/flutter_test.dart';

/// Escenarios de dinero: cada acción tiene que mover la cuenta, el sobre y el disponible una
/// sola vez, y las relaciones (cuenta = libre + sobres) tienen que cuadrar siempre.
void main() {
  late FinanzasStore s;
  final ahora = DateTime.now();
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);

  Future<void> ingreso(double monto) => s.guardarMovimiento(
    Movimiento(
      id: nuevoId(),
      tipo: TipoMovimiento.ingreso,
      monto: monto,
      categoria: 'Salario',
      fecha: hoy,
      cuentaId: 'bn',
    ),
  );

  Future<void> gasto(double monto, {String categoria = 'Transporte'}) => s.guardarMovimiento(
    Movimiento(
      id: nuevoId(),
      tipo: TipoMovimiento.egreso,
      monto: monto,
      categoria: categoria,
      fecha: hoy,
      cuentaId: 'bn',
    ),
  );

  /// Cuenta = libre + sobres (sin ahorros ni dinero sin respaldo de por medio).
  void cuadra() {
    expect(s.saldoCuenta('bn'), closeTo(s.disponible + s.totalSobres, 0.001));
    expect(s.dineroTotal, closeTo(s.disponible + s.totalSobres, 0.001));
  }

  setUp(() async {
    s = FinanzasStore()..cargando = false;
    await s.guardarCuentaDinero(
      CuentaDinero(id: 'bn', nombre: 'Banco Nacional', tipo: TipoCuentaDinero.banco),
    );
  });

  test('Caso 1: ingreso → cuenta → disponible', () async {
    await ingreso(100000);
    expect(s.saldoCuenta('bn'), 100000);
    expect(s.disponible, 100000);
    cuadra();
  });

  test('Caso 2: reservar en un sobre → libre 80k, reservado 20k, cuenta 100k', () async {
    await ingreso(100000);
    await s.guardarSobre(Sobre(id: 'tr', bancoId: 'bn', nombre: 'Transporte', meta: 30000));
    await s.agregarMovSobre(
      'tr',
      MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.aporte, monto: 20000, fecha: hoy),
    );
    expect(s.disponible, 80000);
    expect(s.totalSobres, 20000);
    expect(s.saldoCuenta('bn'), 100000);
    expect(s.sobres.single.progreso, closeTo(2 / 3, 0.001));
    cuadra();
  });

  test('Cambiar el monto de un gasto siempre mueve el disponible, aunque después se haya '
      'apartado más de lo libre (los ahorros viejos siguen sin dejarlo negativo)', () async {
    final ayer = hoy.subtract(const Duration(days: 1));
    // Ahorro viejo, de antes de empezar a registrar en la app: no resta nada.
    await s.guardarSobre(Sobre(id: 'disp', bancoId: 'bn', nombre: 'Disponible'));
    await s.agregarMovSobre(
      'disp',
      MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.aporte, monto: 50000, fecha: DateTime(2020)),
    );
    await s.guardarMovimiento(
      Movimiento(
        id: 'sal',
        tipo: TipoMovimiento.ingreso,
        monto: 10000,
        categoria: 'Salario',
        fecha: ayer,
        cuentaId: 'bn',
      ),
    );
    final cancha = Movimiento(
      id: 'cancha',
      tipo: TipoMovimiento.egreso,
      monto: 1200,
      categoria: 'Otros gastos',
      fecha: ayer,
      cuentaId: 'bn',
    );
    await s.guardarMovimiento(cancha);
    expect(s.disponible, 8800, reason: 'el ahorro viejo no dejó el disponible negativo');
    // Se aparta más de lo que había libre.
    await s.agregarMovSobre(
      'disp',
      MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.aporte, monto: 9000, fecha: hoy),
    );
    expect(s.disponible, -200);
    await s.guardarMovimiento(cancha.copiar(monto: 1400));
    expect(s.disponible, -400, reason: 'los ₡200 de más se reflejan');
    await s.guardarMovimiento(cancha.copiar(monto: 1000));
    expect(s.disponible, 0);
  });

  test('Caso 3: gasto normal → baja la cuenta y el libre', () async {
    await ingreso(100000);
    await gasto(5000);
    expect(s.saldoCuenta('bn'), 95000);
    expect(s.disponible, 95000);
    cuadra();
  });

  test(
    'Caso 4: gasto con el sobre → baja el sobre y la cuenta, el libre no (una sola vez)',
    () async {
      await ingreso(100000);
      await s.guardarSobre(Sobre(id: 'tr', bancoId: 'bn', nombre: 'Transporte'));
      await s.agregarMovSobre(
        'tr',
        MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.aporte, monto: 20000, fecha: hoy),
      );
      await s.gastarDeSobre('tr', monto: 5000, fecha: hoy, categoria: 'Transporte');
      expect(s.totalSobres, 15000);
      expect(s.disponible, 80000);
      expect(s.saldoCuenta('bn'), 95000);
      expect(s.todos.where((m) => !m.esIngreso), hasLength(1), reason: 'un solo movimiento');
      cuadra();
      // Borrar el gasto lo devuelve todo.
      await s.eliminar(s.todos.firstWhere((m) => !m.esIngreso).id);
      expect(s.totalSobres, 20000);
      expect(s.saldoCuenta('bn'), 100000);
      cuadra();
    },
  );

  test('Caso 5: liberar dinero de un sobre → vuelve al libre', () async {
    await ingreso(100000);
    await s.guardarSobre(Sobre(id: 'tr', bancoId: 'bn', nombre: 'Transporte'));
    await s.agregarMovSobre(
      'tr',
      MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.aporte, monto: 20000, fecha: hoy),
    );
    await s.agregarMovSobre(
      'tr',
      MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.retiro, monto: 8000, fecha: hoy),
    );
    expect(s.totalSobres, 12000);
    expect(s.disponible, 88000);
    expect(s.saldoCuenta('bn'), 100000);
    cuadra();
  });

  test('Caso 6: pago mensual con dinero apartado en un sobre → no se resta dos veces', () async {
    await ingreso(200000);
    await s.guardarSobre(Sobre(id: 'alq', bancoId: 'bn', nombre: 'Alquiler'));
    await s.agregarMovSobre(
      'alq',
      MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.aporte, monto: 150000, fecha: hoy),
    );
    await s.guardarPagoMensual(
      PagoMensual(
        id: 'p',
        concepto: 'Alquiler',
        monto: 150000,
        dia: hoy.day,
        categoria: 'Vivienda',
        sobreId: 'alq',
      ),
    );
    expect(s.disponible, 50000, reason: 'ya está apartado');
    final q = s.pagosDeQuincena(hoy).single;
    expect(q.estado, EstadoPagoQuincena.pendiente);
    expect(q.sobre?.id, 'alq');
    await s.pagarMensual('p', fecha: hoy, monto: 150000, sobreId: 'alq', mes: hoy);
    expect(s.disponible, 50000, reason: 'pagar desde el sobre no vuelve a restar');
    expect(s.totalSobres, 0);
    expect(s.saldoCuenta('bn'), 50000);
    expect(s.pagosDeQuincena(hoy).single.estado, EstadoPagoQuincena.pagado);
    cuadra();
    // Deshacer el pago lo devuelve al sobre.
    await s.eliminar(s.todos.firstWhere((m) => m.categoria == 'Vivienda').id);
    expect(s.totalSobres, 150000);
    expect(s.saldoCuenta('bn'), 200000);
  });

  test('Casos 7 y 8: cuota de crédito desde una cuenta, parcial y completa', () async {
    await ingreso(500000);
    final c = Credito(
      id: 'cr',
      nombre: 'Carro',
      tipo: TipoCredito.prestamo,
      monto: 1200000,
      tasaAnual: 12,
      plazoMeses: 12,
      primerPago: hoy,
      cuota: Credito.calcularCuota(1200000, 12, 12) + 5000,
      seguroMensual: 5000,
    );
    await s.guardarCredito(c);
    final cuota = s.credito('cr')!.proximaCuotaMonto;
    expect(cuota, closeTo(Credito.calcularCuota(1200000, 12, 12) + 5000, 0.01));

    // Pago parcial: la cuota 1 queda Parcial, no cuenta como pagada.
    await s.pagarCuota('cr', monto: 50000, fecha: hoy, cuentaId: 'bn');
    var cr = s.credito('cr')!;
    expect(cr.cuotaActual, 1);
    expect(cr.cuotasPagadas, 0);
    expect(cr.pagos.single.seguro, 5000, reason: 'primero los seguros');
    expect(cr.pagos.single.interes, closeTo(12000, 0.01), reason: '1% del saldo');
    expect(cr.planDePagos(hoy).first.estado, EstadoCuota.parcial);

    // Completar la cuota: pasa a la 2.
    await s.pagarCuota('cr', monto: cr.proximaCuotaMonto, fecha: hoy, cuentaId: 'bn');
    cr = s.credito('cr')!;
    expect(cr.cuotasPagadas, 1);
    expect(cr.cuotaActual, 2);
    expect(
      cr.pagos.fold<double>(0, (x, p) => x + p.interes),
      closeTo(12000, 0.01),
      reason: 'el interés de la cuota se cobra una sola vez',
    );
    expect(cr.planDePagos(hoy).first.estado, EstadoCuota.pagada);
    expect(s.saldoCuenta('bn'), closeTo(500000 - cuota, 0.01), reason: 'Crédito → cuota → cuenta');
    expect(s.relacionDe(cr.pagos.last.movimientoId!), contains('cuota 1'));
    cuadra();
  });

  test('Caso 9: datos de un crédito leídos de un documento (lo que falta queda vacío)', () {
    final d = CreditoDetectado.fromJson({
      'entidad': 'BAC',
      'numero': 'COT-123',
      'tipo': 'prestamo',
      'producto': 'Toyota Yaris 2024',
      'moneda': 'USD',
      'valorBien': '21,500.00',
      'montoFinanciado': 17200,
      'plazoMeses': 84,
      'tasaAnual': 9.75,
      'cuota': null,
      'primerPago': '2026-11-15',
    });
    expect(d.entidad, 'BAC');
    expect(d.moneda, 'USD');
    expect(d.valorBien, 21500);
    expect(d.plazoMeses, 84);
    expect(d.cuota, isNull, reason: 'no venía: se completa a mano');
    expect(d.primerPago, DateTime(2026, 11, 15));
  });

  test('Disponible actual: no depende del mes que se esté mirando', () async {
    await ingreso(80000);
    s.cambiarMes(-1);
    expect(s.disponible, 80000);
    s.cambiarMes(2);
    expect(s.disponible, 80000);
  });

  test('Historial de la cuenta: saldo después de cada movimiento y relaciones', () async {
    await s.guardarCuentaDinero(
      CuentaDinero(id: 'ef', nombre: 'Efectivo', tipo: TipoCuentaDinero.efectivo),
    );
    await ingreso(100000);
    await s.guardarSobre(Sobre(id: 'tr', bancoId: 'bn', nombre: 'Transporte'));
    await s.agregarMovSobre(
      'tr',
      MovAhorro(id: nuevoId(), tipo: TipoMovAhorro.aporte, monto: 20000, fecha: hoy),
    );
    await s.gastarDeSobre('tr', monto: 5000, fecha: hoy, categoria: 'Transporte');
    await s.guardarTraspaso(
      Traspaso(id: nuevoId(), desdeId: 'bn', haciaId: 'ef', monto: 10000, fecha: hoy),
    );
    final h = s.historialCuenta('bn');
    expect(h.map((m) => m.tipo), [
      TipoMovCuenta.ingreso,
      TipoMovCuenta.reserva,
      TipoMovCuenta.egreso,
      TipoMovCuenta.traspasoSalida,
    ]);
    expect(h.map((m) => m.saldo), [100000, 100000, 95000, 85000]);
    expect(h[2].relacion, 'Sobre Transporte');
    expect(h.last.saldo, s.saldoCuenta('bn'));
  });

  test('Quincena: del 1 al 14 y del 15 al fin de mes', () {
    expect(FinanzasStore.quincenaDe(DateTime(2026, 10, 3)), (
      DateTime(2026, 10, 1),
      DateTime(2026, 10, 14),
    ));
    expect(FinanzasStore.quincenaDe(DateTime(2026, 2, 20)), (
      DateTime(2026, 2, 15),
      DateTime(2026, 2, 28),
    ));
  });

  test('Pagos de la quincena: solo los de esta quincena', () async {
    final dia = DateTime(2026, 10, 3);
    for (final (id, d) in [('a', 5), ('b', 14), ('c', 20)]) {
      await s.guardarPagoMensual(
        PagoMensual(id: id, concepto: id, monto: 1000, dia: d, categoria: 'Servicios'),
      );
    }
    expect(s.pagosDeQuincena(dia).map((q) => q.concepto), ['a', 'b']);
    expect(s.pagosDeQuincena(DateTime(2026, 10, 16)).map((q) => q.concepto), ['c']);
  });

  test('Apuntes: próximos para Inicio y completados al final', () async {
    await s.guardarApunte(
      Apunte(
        id: '1',
        titulo: 'Pagar seguro',
        fecha: hoy,
        recordatorio: hoy.add(const Duration(days: 3)),
      ),
    );
    await s.guardarApunte(
      Apunte(
        id: '2',
        titulo: 'Renovar X',
        fecha: hoy,
        recordatorio: hoy.add(const Duration(days: 60)),
      ),
    );
    await s.guardarApunte(Apunte(id: '3', titulo: 'Preguntar préstamo', fecha: hoy));
    await s.guardarApunte(Apunte(id: '4', titulo: 'Hecho', fecha: hoy, completado: true));
    expect(s.apuntesProximos(hoy).map((a) => a.id), ['1', '3']);
    expect(s.apuntes.last.id, '4');
  });

  test('Datos viejos de créditos: los pagos se numeran como cuotas', () {
    final c = Credito.fromJson({
      'id': 'x',
      'nombre': 'Viejo',
      'tipo': 'prestamo',
      'monto': 1000,
      'plazoMeses': 10,
      'primerPago': DateTime(2026).toIso8601String(),
      'cuota': 100,
      'pagos': [
        {'id': 'a', 'fecha': DateTime(2026, 2).toIso8601String(), 'capital': 100, 'interes': 0},
        {'id': 'b', 'fecha': DateTime(2026).toIso8601String(), 'capital': 100, 'interes': 0},
      ],
    });
    expect(c.pagos.map((p) => (p.id, p.numeroCuota)), [('a', 2), ('b', 1)]);
    expect(c.cuotasPagadas, 2);
    expect(c.cuotaActual, 3);
  });
}

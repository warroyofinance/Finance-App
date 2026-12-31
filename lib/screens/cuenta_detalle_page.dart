import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/finanzas_store.dart';
import '../util/colores.dart';
import '../util/formato.dart';
import '../widgets/cuentas.dart';
import '../widgets/tarjeta_dato.dart';
import 'financiero/sobres_view.dart' show colorSobre;
import '../widgets/movimiento_detalle.dart';
import '../widgets/tarjeta.dart';

/// Detalle de una cuenta de dinero: saldo, cómo cambió con el tiempo y todos sus movimientos
/// (salen solos de lo registrado en la app: ingresos, gastos, traspasos y sobres).
class CuentaDetallePage extends StatelessWidget {
  const CuentaDetallePage({super.key, required this.store, required this.cuentaId});

  final FinanzasStore store;
  final String cuentaId;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final c = store.cuentaDinero(cuentaId);
        if (c == null) return const Scaffold(body: Center(child: Text('La cuenta ya no existe.')));
        final historial = store.historialCuenta(cuentaId);
        final saldo = store.saldoCuenta(cuentaId);
        final enSobres = store.enSobresDeCuenta(cuentaId);
        final tema = Theme.of(context);
        return Scaffold(
          appBar: AppBar(
            title: Text(nombreCuentaDinero(c)),
            backgroundColor: cs.surface,
            surfaceTintColor: Colors.transparent,
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              FilaTarjetas(
                anchoMinimo: 170,
                children: [
                  TarjetaDato(
                    titulo: 'Saldo Actual',
                    valor: dinero(saldo),
                    icono: iconoCuentaDinero(c.tipo),
                    color: cs.primary,
                  ),
                  TarjetaDato(
                    titulo: 'Reservado en Sobres',
                    valor: dinero(enSobres),
                    icono: Icons.mail_outline,
                    color: colorSobre,
                  ),
                  TarjetaDato(
                    titulo: 'Libre en la Cuenta',
                    valor: dinero(saldo - enSobres),
                    icono: Icons.account_balance_wallet_outlined,
                    color: colorIngreso,
                  ),
                  TarjetaDato(
                    titulo: 'Tipo de Cuenta',
                    valor: c.tipo.nombre,
                    icono: Icons.label_outline,
                    color: const Color(0xFF64748B),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Tarjeta(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Cómo cambió el saldo',
                        style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 180,
                        child: historial.isEmpty
                            ? const Center(child: Text('Todavía no hay movimientos.'))
                            : CustomPaint(
                                painter: _GraficoSaldo(
                                  inicial: c.saldoInicial,
                                  saldos: [for (final m in historial) m.saldo],
                                  color: cs.primary,
                                  ejes: cs.outlineVariant,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const TituloSeccion('Movimientos'),
              if (historial.isEmpty)
                const Vacio(icono: Icons.receipt_long_outlined, titulo: 'Sin Movimientos')
              else
                for (final m in historial.reversed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _FilaMovimientoCuenta(store: store, mov: m),
                  ),
              if (c.saldoInicial != 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Saldo inicial: ${dinero(c.saldoInicial)}',
                    style: tema.textTheme.bodyMedium,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FilaMovimientoCuenta extends StatelessWidget {
  const _FilaMovimientoCuenta({required this.store, required this.mov});

  final FinanzasStore store;
  final MovimientoCuenta mov;

  @override
  Widget build(BuildContext context) {
    final m = mov;
    final tema = Theme.of(context);
    final (color, icono, signo) = switch (m.tipo) {
      TipoMovCuenta.ingreso => (colorIngreso, Icons.arrow_downward, '+'),
      TipoMovCuenta.egreso => (colorEgreso, Icons.arrow_upward, '−'),
      TipoMovCuenta.traspasoEntrada => (tema.colorScheme.primary, Icons.swap_horiz, '+'),
      TipoMovCuenta.traspasoSalida => (tema.colorScheme.primary, Icons.swap_horiz, '−'),
      TipoMovCuenta.reserva => (colorSobre, Icons.mail_outline, ''),
      TipoMovCuenta.liberacion => (colorSobre, Icons.drafts_outlined, ''),
    };
    final mid = m.movimientoId;
    final original = mid == null ? null : store.todos.where((x) => x.id == mid).firstOrNull;
    return Tarjeta(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: original == null ? null : () => verMovimiento(context, store, original),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: color.withValues(alpha: 0.1),
                child: Icon(icono, color: color, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${fechaCorta(m.fecha)} · ${m.concepto}',
                      style: tema.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$signo${dinero(m.monto)}',
                    style: tema.textTheme.titleSmall?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text('Saldo ${dinero(m.saldo)}', style: tema.textTheme.bodySmall),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Línea simple del saldo después de cada movimiento.
class _GraficoSaldo extends CustomPainter {
  _GraficoSaldo({
    required this.inicial,
    required this.saldos,
    required this.color,
    required this.ejes,
  });

  final double inicial;
  final List<double> saldos;
  final Color color;
  final Color ejes;

  @override
  void paint(Canvas canvas, Size size) {
    final puntos = [inicial, ...saldos];
    var minimo = puntos.reduce(math.min);
    var maximo = puntos.reduce(math.max);
    if (maximo == minimo) {
      maximo += 1;
      minimo -= 1;
    }
    double y(double v) => size.height - (v - minimo) / (maximo - minimo) * size.height;
    final paso = puntos.length == 1 ? 0.0 : size.width / (puntos.length - 1);
    final eje = Paint()
      ..color = ejes
      ..strokeWidth = 1;
    if (minimo < 0 && maximo > 0) canvas.drawLine(Offset(0, y(0)), Offset(size.width, y(0)), eje);
    canvas.drawLine(Offset(0, size.height), Offset(size.width, size.height), eje);
    final linea = Path()..moveTo(0, y(puntos.first));
    for (var i = 1; i < puntos.length; i++) {
      linea.lineTo(i * paso, y(puntos[i]));
    }
    final relleno = Path.from(linea)
      ..lineTo((puntos.length - 1) * paso, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(relleno, Paint()..color = color.withValues(alpha: 0.12));
    canvas.drawPath(
      linea,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_GraficoSaldo old) =>
      old.saldos != saldos || old.inicial != inicial || old.color != color;
}

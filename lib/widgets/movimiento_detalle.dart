import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../cashew/ventanas.dart';
import '../data/finanzas_store.dart';
import '../models/movimiento.dart';
import '../screens/inicio/inicio_comun.dart';
import '../util/formato.dart';
import '../util/tema.dart';
import 'campos.dart';
import 'diferencial.dart';
import 'movimiento_dialog.dart';

/// Comprobante de un movimiento: encabezado de color según el tipo, lo que tiene de especial
/// (presupuesto, contacto de SINPE, destinatario), la información y Editar/Duplicar/Eliminar.
/// En la computadora sale como ventana; en el teléfono, a pantalla completa.
Future<void> verMovimiento(BuildContext context, FinanzasStore store, Movimiento m) {
  if (MediaQuery.sizeOf(context).width < 720) {
    return Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => pantallaMovimiento(store, m)));
  }
  return abrirVentana<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Paleta.tarjeta,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: _Comprobante(store: store, id: m.id),
      ),
    ),
  );
}

/// El comprobante a pantalla completa (teléfono).
Widget pantallaMovimiento(FinanzasStore store, Movimiento m) => Scaffold(
  backgroundColor: Paleta.fondo,
  body: SafeArea(
    child: _Comprobante(store: store, id: m.id, pantalla: true),
  ),
);

class _Comprobante extends StatelessWidget {
  const _Comprobante({required this.store, required this.id, this.pantalla = false});

  final FinanzasStore store;
  final String id;
  final bool pantalla;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final m = store.todos.where((x) => x.id == id).firstOrNull;
        if (m == null) return const SizedBox.shrink();
        final c = Paleta.actual;
        final v = TipoVisual.de(m);
        final (monto, colorMonto) = montoMovimiento(store, m);
        final t = m.transferencia;
        final tipo = t != null
            ? '${t.medio.nombre} · ${m.esIngreso ? 'Recibido' : 'Enviado'}'
            : (m.esIngreso ? 'Ingreso' : 'Gasto');
        final fecha = DateFormat("EEEE d 'de' MMMM 'de' y", 'es').format(m.fecha);
        final cuenta = store.cuentaDinero(m.cuentaId);
        final filas = <(String, String)>[
          ('Categoría', m.categoria),
          if (cuenta != null) (m.esIngreso ? 'Entró a' : 'Salió de', cuenta.nombre),
          if (t == null && m.metodo != null) ('Método de Pago', m.metodo!),
          if (m.enOtraMoneda)
            (
              'Monto Original',
              '${dineroEn(m.montoOriginal!, Moneda.desdeCodigo(m.monedaOriginal) ?? Moneda.dolares)}'
                  ' a ${montoEditable(m.tipoCambio ?? 0)}',
            ),
        ];
        final diferencial = store.diferencialDe(m.id);
        if (diferencial != null) {
          filas.addAll([
            (
              categoriaDiferencial,
              '${diferencial.esIngreso ? '+' : '−'}${dinero(diferencial.monto)}',
            ),
            ('Cobrado por el Banco', dinero(store.cobradoPorBanco(m))),
          ]);
        }
        final nota = t != null ? m.descripcion : '';

        final encabezado = Container(
          color: v.fondo,
          padding: EdgeInsets.fromLTRB(16, pantalla ? 8 : 12, 16, 24),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: pantalla ? 'Volver' : 'Cerrar',
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(pantalla ? Icons.arrow_back_ios_new : Icons.close, size: 20),
                  ),
                  const Expanded(
                    child: Text(
                      'Detalle del Movimiento',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: c.tarjeta,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const [
                    BoxShadow(color: Color(0x1A14211C), blurRadius: 14, offset: Offset(0, 4)),
                  ],
                ),
                child: Icon(v.icono, size: 26, color: v.color),
              ),
              const SizedBox(height: 10),
              Text(
                tituloMovimiento(m),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                monto,
                textAlign: TextAlign.center,
                style: estiloMonto(36, color: colorMonto),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  _Pastilla(texto: tipo, fondo: c.tarjeta, color: v.color),
                  _Pastilla(
                    texto: 'Registrado',
                    icono: Icons.check,
                    fondo: c.tarjeta.withValues(alpha: 0.6),
                    color: Paleta.positivo,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                fecha[0].toUpperCase() + fecha.substring(1),
                style: TextStyle(fontSize: 13, color: c.textoSuave),
              ),
            ],
          ),
        );

        final cuerpo = Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (t?.medio == MedioTransferencia.sinpe) ...[
                _Contacto(store: store, m: m),
                const SizedBox(height: 14),
              ],
              if (t?.medio == MedioTransferencia.bancaria) ...[
                _Destinatario(m: m),
                const SizedBox(height: 14),
              ],
              if (!m.esIngreso) ?_presupuesto(m),
              Text(
                'Información',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.texto),
              ),
              const SizedBox(height: 4),
              for (var i = 0; i < filas.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    border: i < filas.length - 1
                        ? Border(bottom: BorderSide(color: c.suave))
                        : null,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(filas[i].$1, style: TextStyle(fontSize: 14, color: c.textoSuave)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          filas[i].$2,
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
              if (nota.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: c.aviso.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nota',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.aviso),
                      ),
                      const SizedBox(height: 2),
                      Text(nota, style: const TextStyle(fontSize: 14)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              if (!m.esIngreso && !m.esDiferencial) ...[
                _Accion(
                  texto: categoriaDiferencial,
                  icono: Icons.currency_exchange,
                  onTap: () => abrirDiferencial(context, store, m),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: _Accion(
                      texto: 'Editar',
                      icono: Icons.edit_outlined,
                      onTap: () {
                        Navigator.pop(context);
                        editarMovimiento(context, store, m);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Accion(
                      texto: 'Duplicar',
                      icono: Icons.copy_outlined,
                      onTap: () async {
                        final mensajes = ScaffoldMessenger.maybeOf(context);
                        Navigator.pop(context);
                        await store.guardarMovimiento(m.duplicado(nuevoId(), hoySinHora()));
                        mensajes?.showSnackBar(
                          const SnackBar(content: Text('Movimiento duplicado con la fecha de hoy')),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Accion(
                      texto: 'Eliminar',
                      icono: Icons.delete_outline,
                      color: c.aviso,
                      onTap: () async {
                        if (!await confirmar(
                          context,
                          titulo: 'Eliminar Movimiento',
                          mensaje: '¿Eliminar "${tituloMovimiento(m)}" por ${dinero(m.monto)}?',
                        )) {
                          return;
                        }
                        if (context.mounted) Navigator.pop(context);
                        await store.eliminar(m.id);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [encabezado, cuerpo],
          ),
        );
      },
    );
  }

  /// Cuánto lleva la categoría del gasto en su presupuesto del mes (si tiene uno).
  Widget? _presupuesto(Movimiento m) {
    final mes = DateTime(m.fecha.year, m.fecha.month);
    final plan = store.presupuestos(TipoPresupuesto.gasto, mes)[m.categoria] ?? 0;
    if (plan <= 0) return null;
    final real = store.realPresupuestoEn(TipoPresupuesto.gasto, m.categoria, mes);
    final c = Paleta.actual;
    final avance = real / plan;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: c.fondo, borderRadius: BorderRadius.circular(18)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Presupuesto de ${m.categoria}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${(avance * 100).round()} %',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: avance > 1 ? c.aviso : c.acento,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: avance.clamp(0, 1).toDouble(),
                minHeight: 7,
                backgroundColor: c.suave,
                color: avance > 1 ? c.aviso : c.acento,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              visible(
                store,
                'Este gasto suma ${dinero(m.monto)} · llevás ${dinero(real)} de ${dinero(plan)}',
              ),
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// SINPE: el contacto y cuántas veces se le ha enviado (o te ha enviado) este año.
class _Contacto extends StatelessWidget {
  const _Contacto({required this.store, required this.m});

  final FinanzasStore store;
  final Movimiento m;

  @override
  Widget build(BuildContext context) {
    final c = Paleta.actual;
    final t = m.transferencia!;
    final nombre = t.nombre.isEmpty ? 'Sin nombre' : t.nombre;
    final iniciales = nombre
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    final mismos = store.todos.where(
      (x) =>
          x.esIngreso == m.esIngreso &&
          x.fecha.year == m.fecha.year &&
          x.transferencia?.medio == MedioTransferencia.sinpe &&
          x.transferencia!.nombre.toLowerCase() == t.nombre.toLowerCase() &&
          x.transferencia!.telefono == t.telefono,
    );
    final total = mismos.fold<double>(0, (s, x) => s + x.monto);
    final veces = mismos.length;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.tarjeta2,
        border: Border.all(color: c.borde),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: Paleta.actual.azul.$1,
                child: Text(iniciales, style: estiloMonto(15, color: Paleta.actual.azul.$2)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(nombre, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    if (t.telefono.isNotEmpty)
                      Text(t.telefono, style: estiloMonto(13, color: c.textoSuave)),
                  ],
                ),
              ),
            ],
          ),
          if (t.nombre.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              visible(
                store,
                '${m.esIngreso ? 'Te ha enviado' : 'Le has enviado'} $veces '
                '${veces == 1 ? 'vez' : 'veces'} este año · ${dinero(total)} en total',
              ),
              style: TextStyle(fontSize: 13, color: c.textoSuave),
            ),
          ],
        ],
      ),
    );
  }
}

/// Transferencia bancaria: titular, IBAN y moneda.
class _Destinatario extends StatelessWidget {
  const _Destinatario({required this.m});

  final Movimiento m;

  @override
  Widget build(BuildContext context) {
    final c = Paleta.actual;
    final t = m.transferencia!;
    final moneda = Moneda.desdeCodigo(m.monedaOriginal) ?? monedaActual;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.tarjeta2,
        border: Border.all(color: c.borde),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  m.esIngreso ? 'Remitente' : 'Destinatario',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: c.textoSuave,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Icon(Icons.account_balance_outlined, size: 20, color: c.textoSuave),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            t.nombre.isEmpty ? 'Sin nombre' : t.nombre,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          if (t.iban.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(t.iban, style: estiloMonto(14, color: c.textoSuave)),
          ],
          const SizedBox(height: 8),
          Text(moneda.nombre, style: TextStyle(fontSize: 13, color: c.textoSuave)),
        ],
      ),
    );
  }
}

class _Pastilla extends StatelessWidget {
  const _Pastilla({required this.texto, required this.fondo, required this.color, this.icono});

  final String texto;
  final Color fondo;
  final Color color;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[Icon(icono, size: 13, color: color), const SizedBox(width: 4)],
          Text(
            texto,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }
}

class _Accion extends StatelessWidget {
  const _Accion({required this.texto, required this.icono, required this.onTap, this.color});

  final String texto;
  final IconData icono;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: color ?? Paleta.texto,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      onPressed: onTap,
      icon: Icon(icono, size: 17),
      label: Text(texto),
    );
  }
}

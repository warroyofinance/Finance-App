import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../cashew/ventanas.dart';
import '../../data/finanzas_store.dart';
import '../../models/movimiento.dart';
import '../../util/colores.dart';
import '../../util/formato.dart';
import '../../util/tema.dart';
import '../financiero/creditos_view.dart' show dialogoPagarCuota;
import '../pagos_cobros_page.dart' show dialogoPagarMensual;
import '../paginas.dart';

/// Lo que comparten el Inicio del teléfono y el de la computadora (los datos y las acciones;
/// cada uno tiene su propio diseño).

const mascara = '₡ •••••';

String saludo(DateTime ahora) => ahora.hour < 12
    ? 'Buenos días'
    : ahora.hour < 19
    ? 'Buenas tardes'
    : 'Buenas noches';

/// "Lunes 6 de octubre de 2026".
String fechaDeHoy(DateTime hoy) {
  final t = DateFormat("EEEE d 'de' MMMM 'de' y", 'es').format(hoy);
  return t[0].toUpperCase() + t.substring(1);
}

/// Nombre del mes en minúscula ("octubre").
String mesEnPalabras(DateTime mes) => DateFormat('MMMM', 'es').format(mes);

/// Monto o "₡ •••••" si se ocultaron los montos.
String visible(FinanzasStore store, String texto, {String oculto = mascara}) =>
    store.ocultarMontos ? oculto : texto;

/// "+₡85,200.00 este mes" (ingresos − gastos del mes actual).
String cambioDelMes(FinanzasStore store, DateTime hoy) {
  final b =
      store.totalDelMes(hoy, TipoMovimiento.ingreso) -
      store.totalDelMes(hoy, TipoMovimiento.egreso);
  return '${b >= 0 ? '+' : '−'}${dinero(b.abs())} este mes';
}

/// Colores de las categorías en la barra de gastos y de los sobres (según el tema).
List<Color> get coloresCategorias => Paleta.actual.categorias;

/// Cómo se ve un movimiento en las listas de Inicio (ícono y colores según el tipo y el tema).
enum TipoVisual {
  gasto(Icons.north_east),
  ingreso(Icons.south_west),
  sinpe(Icons.smartphone),
  transferencia(Icons.account_balance_outlined);

  const TipoVisual(this.icono);

  final IconData icono;

  (Color, Color) get _colores => switch (this) {
    gasto => Paleta.actual.gasto,
    ingreso => Paleta.actual.ingreso,
    sinpe || transferencia => Paleta.actual.azul,
  };

  Color get fondo => _colores.$1;
  Color get color => _colores.$2;

  static TipoVisual de(Movimiento m) {
    switch (m.transferencia?.medio) {
      case MedioTransferencia.sinpe:
        return sinpe;
      case MedioTransferencia.bancaria:
        return transferencia;
      case null:
    }
    if (m.esIngreso) return ingreso;
    final metodo = (m.metodo ?? '').toLowerCase();
    if (metodo.contains('sinpe')) return sinpe;
    if (metodo.contains('transfer')) return transferencia;
    return gasto;
  }
}

/// Título de un movimiento en las listas: "SINPE a María" en las transferencias; si no, la
/// descripción, o la categoría si no tiene.
String tituloMovimiento(Movimiento m) {
  final t = m.transferencia;
  if (t != null) {
    final base = t.medio == MedioTransferencia.sinpe ? 'SINPE' : 'Transferencia';
    if (t.nombre.isNotEmpty) return '$base ${m.esIngreso ? 'de' : 'a'} ${t.nombre}';
    return '${t.medio.nombre} ${m.esIngreso ? 'recibido' : 'enviado'}';
  }
  return m.descripcion.isEmpty ? m.categoria : m.descripcion;
}

/// Descripción breve de un movimiento (una sola cosa, sin especificaciones): la categoría, o
/// el método de pago si el título ya es la categoría.
String descripcionBreve(Movimiento m) {
  if (tituloMovimiento(m) != m.categoria) return m.categoria;
  return m.metodo ?? '';
}

/// "Hoy", "Ayer" o "5 oct".
String diaCorto(DateTime f, DateTime hoy) {
  final d = DateTime(f.year, f.month, f.day);
  final h = DateTime(hoy.year, hoy.month, hoy.day);
  final dias = h.difference(d).inDays;
  if (dias == 0) return 'Hoy';
  if (dias == 1) return 'Ayer';
  return DateFormat('d MMM', 'es').format(f).replaceAll('.', '');
}

/// "+₡425,000.00" / "−₡18,450.00" y su color (los gastos en tinta, los ingresos en verde).
(String, Color) montoMovimiento(FinanzasStore store, Movimiento m) {
  if (store.ocultarMontos) return ('•••••', Paleta.texto);
  return m.esIngreso
      ? ('+${dinero(m.monto)}', colorIngreso)
      : ('−${dinero(m.monto)}', Paleta.texto);
}

/// "Vence en 2 días", "Vence hoy", "Venció hace 3 días".
(String, Color) vencimientoTexto(DateTime fecha, DateTime hoy) {
  final d = DateTime(fecha.year, fecha.month, fecha.day);
  final h = DateTime(hoy.year, hoy.month, hoy.day);
  final dias = d.difference(h).inDays;
  if (dias < 0) {
    return ('Venció hace ${-dias} ${-dias == 1 ? 'día' : 'días'}', colorEgreso);
  }
  if (dias == 0) return ('Vence hoy', Paleta.aviso);
  return (
    'Vence en $dias ${dias == 1 ? 'día' : 'días'}',
    dias <= 3 ? Paleta.aviso : Paleta.textoSuave,
  );
}

/// Pagar un pago de la lista de próximos pagos (mensual o cuota); los demás van a su página.
Future<void> pagarProximo(
  BuildContext context,
  FinanzasStore store,
  PagoQuincena q, {
  ValueChanged<Pagina>? alIr,
}) async {
  if (q.pagoMensualId != null) {
    final p = store.pagosMensuales.firstWhere((x) => x.id == q.pagoMensualId);
    await dialogoPagarMensual(context, store, p, mes: DateTime(q.fecha.year, q.fecha.month));
  } else if (q.creditoId != null) {
    final c = store.credito(q.creditoId!);
    if (c != null) await dialogoPagarCuota(context, store, c);
  } else {
    alIr?.call(Pagina.pagosCobros);
  }
}

/// Avisos de la campana: pagos vencidos o que vencen en 3 días y apuntes para hoy o vencidos.
List<({String titulo, String detalle, Color color, VoidCallback? accion})> avisosDe(
  BuildContext context,
  FinanzasStore store,
  DateTime hoy, {
  ValueChanged<Pagina>? alIr,
}) {
  final h = DateTime(hoy.year, hoy.month, hoy.day);
  final limite = h.add(const Duration(days: 3));
  return [
    for (final q in store.proximosPagos(hoy, cuantos: 50))
      if (!q.fecha.isAfter(limite))
        (
          titulo: q.concepto,
          detalle: '${vencimientoTexto(q.fecha, hoy).$1} · ${visible(store, dinero(q.monto))}',
          color: vencimientoTexto(q.fecha, hoy).$2,
          accion: () => pagarProximo(context, store, q, alIr: alIr),
        ),
    for (final a in store.apuntesProximos(hoy))
      if (a.recordatorio != null && !a.recordatorio!.isAfter(h.add(const Duration(days: 1))))
        (
          titulo: a.titulo,
          detalle: 'Apunte · ${diaCorto(a.recordatorio!, hoy)}',
          color: Paleta.textoSuave,
          accion: alIr == null ? null : () => alIr(Pagina.apuntes),
        ),
  ];
}

/// Campana de avisos (con un punto si hay algo pendiente).
class BotonAvisos extends StatelessWidget {
  const BotonAvisos({super.key, required this.store, this.alIr, this.redondo = true});

  final FinanzasStore store;
  final ValueChanged<Pagina>? alIr;

  /// Teléfono: círculo; computadora: cuadrado redondeado.
  final bool redondo;

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    final avisos = avisosDe(context, store, hoy, alIr: alIr);
    return Tooltip(
      message: 'Avisos',
      child: Material(
        color: Paleta.tarjeta,
        shape: redondo
            ? CircleBorder(side: BorderSide(color: Paleta.borde))
            : RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radioControl),
                side: BorderSide(color: Paleta.borde),
              ),
        child: InkWell(
          customBorder: redondo ? const CircleBorder() : null,
          borderRadius: redondo ? null : BorderRadius.circular(radioControl),
          onTap: () => _abrir(context, avisos),
          child: SizedBox.square(
            dimension: redondo ? 44 : 42,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(Icons.notifications_none_rounded, size: 21, color: Paleta.texto),
                if (avisos.isNotEmpty)
                  Positioned(
                    top: 10,
                    right: 11,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: Paleta.aviso,
                        shape: BoxShape.circle,
                        border: Border.all(color: Paleta.tarjeta, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _abrir(
    BuildContext context,
    List<({String titulo, String detalle, Color color, VoidCallback? accion})> avisos,
  ) {
    abrirVentana<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Avisos'),
        contentPadding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
        content: SizedBox(
          width: 420,
          child: avisos.isEmpty
              ? const Padding(padding: EdgeInsets.all(12), child: Text('No tenés nada pendiente.'))
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final a in avisos)
                      ListTile(
                        leading: Icon(Icons.circle, size: 10, color: a.color),
                        minLeadingWidth: 10,
                        title: Text(a.titulo),
                        onTap: a.accion == null
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                a.accion!();
                              },
                      ),
                  ],
                ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
      ),
    );
  }
}

/// Barra de gastos por categoría sobre el presupuesto (o sobre el total si no hay).
class BarraCategorias extends StatelessWidget {
  const BarraCategorias({super.key, required this.partes, required this.base});

  final List<double> partes;
  final double base;

  @override
  Widget build(BuildContext context) {
    final total = base <= 0 ? 1.0 : base;
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: SizedBox(
        height: 10,
        child: LayoutBuilder(
          builder: (context, c) {
            var usado = 0.0;
            final segmentos = <Widget>[];
            // Los 3 px entre colores se descuentan del ancho (si no, al llegar al 100 % se sale).
            final huecos = 3.0 * (partes.where((p) => p > 0).length - 1).clamp(0, partes.length);
            final ancho = (c.maxWidth - huecos).clamp(0.0, c.maxWidth);
            for (var i = 0; i < partes.length; i++) {
              final w = ancho <= 0 ? 0.0 : (partes[i] / total).clamp(0.0, 1.0 - usado) * ancho;
              if (ancho > 0) usado += w / ancho;
              if (w <= 0) continue;
              if (segmentos.isNotEmpty) segmentos.add(const SizedBox(width: 3));
              segmentos.add(
                Container(width: w, color: coloresCategorias[i % coloresCategorias.length]),
              );
            }
            return Container(
              color: Paleta.suave,
              child: Row(children: segmentos),
            );
          },
        ),
      ),
    );
  }
}

/// Fecha en un cuadrito (día y mes) teñida con el color del estado: así el estado se ve sin
/// escribirlo (rojo vencido, naranja por vencer, verde pagado).
class FechaEstado extends StatelessWidget {
  const FechaEstado({super.key, required this.fecha, required this.color});

  final DateTime fecha;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('${fecha.day}', style: estiloMonto(15, color: color)),
          Text(
            mesEnPalabras(fecha).substring(0, 3).toUpperCase(),
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}

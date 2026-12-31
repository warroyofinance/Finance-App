import 'package:flutter/material.dart';

import '../cashew/ventanas.dart';
import '../util/ortografia.dart';
import '../data/finanzas_store.dart';
import '../models/cuenta.dart';
import '../models/movimiento.dart';
import '../models/pago_cobro.dart';
import '../util/colores.dart';
import '../util/formato.dart';
import '../widgets/campos.dart';
import '../widgets/encabezado_pagina.dart';
import '../widgets/cuentas.dart';
import '../widgets/fila_adaptable.dart';
import '../widgets/monto_moneda.dart';
import '../widgets/retenido.dart';
import '../widgets/tarjeta_dato.dart';
import 'ahorros_page.dart' show colorAhorro;
import 'presupuestos_page.dart' show colorAlerta;
import '../widgets/boton_mas.dart';
import '../widgets/tarjeta.dart';
import '../widgets/reparto.dart';
import 'inicio/inicio_comun.dart' show FechaEstado, visible;

/// Pagos y Cobros en tres pestañas: pagos mensuales (se repiten cada mes), pagos pendientes
/// (una sola vez) y cobros pendientes. Al completarlos se registra el gasto o ingreso.
class PagosCobrosPage extends StatelessWidget {
  const PagosCobrosPage({super.key, required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    final mensualesPend = store.mensualesPendientesMes;
    return DefaultTabController(
      length: 3,
      child: Builder(
        builder: (context) {
          return ConBotonMas(
            tooltip: 'Nuevo',
            onPressed: () {
              final pestana = DefaultTabController.of(context).index;
              abrirFormulario<void>(
                context: context,
                builder: (_) => pestana == 0
                    ? _PagoMensualDialog(store: store)
                    : _PagoCobroDialog(
                        store: store,
                        tipo: pestana == 1 ? TipoPagoCobro.pago : TipoPagoCobro.cobro,
                      ),
              );
            },
            child: Column(
              children: [
                EncabezadoPagina(
                  titulo: 'Pagos y Cobros',
                  subtitulo: 'Lo que tenés que pagar y lo que te deben',
                  store: store,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                  child: FilaTarjetas(
                    anchoMinimo: 180,
                    children: [
                      TarjetaDato(
                        titulo: 'Mensuales por Pagar',
                        valor: dinero(mensualesPend.fold(0, (s, p) => s + store.montoMensual(p))),
                        icono: Icons.repeat,
                        color: colorAlerta,
                        detalle:
                            '${mensualesPend.length} de ${store.pagosMensuales.where((p) => p.activo || p.pagadoEn(store.mes)).length} '
                            'en ${nombreMes(store.mes).toLowerCase()}',
                      ),
                      TarjetaDato(
                        titulo: 'Pagos Pendientes',
                        valor: dinero(store.totalPendiente(TipoPagoCobro.pago)),
                        icono: Icons.call_made,
                        color: colorEgreso,
                        detalle: _detalleVencidos(store, TipoPagoCobro.pago),
                      ),
                      TarjetaDato(
                        titulo: 'Cobros Pendientes',
                        valor: dinero(store.totalPendiente(TipoPagoCobro.cobro)),
                        icono: Icons.call_received,
                        color: colorIngreso,
                        detalle: _detalleVencidos(store, TipoPagoCobro.cobro),
                      ),
                    ],
                  ),
                ),
                TabBar(
                  tabAlignment: TabAlignment.start,
                  isScrollable: true,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  tabs: [
                    Tab(text: 'Pagos mensuales (${mensualesPend.length})'),
                    Tab(
                      text:
                          'Pagos pendientes (${store.pagosCobros(TipoPagoCobro.pago, completados: false).length})',
                    ),
                    Tab(
                      text:
                          'Cobros pendientes (${store.pagosCobros(TipoPagoCobro.cobro, completados: false).length})',
                    ),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _ListaMensuales(store: store),
                      _Lista(store: store, tipo: TipoPagoCobro.pago),
                      _Lista(store: store, tipo: TipoPagoCobro.cobro),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static String _detalleVencidos(FinanzasStore store, TipoPagoCobro t) {
    final n = store
        .pagosCobros(t, completados: false)
        .where((p) => !p.sinVencimiento && diasHasta(p.vencimiento) < 0)
        .length;
    return n == 0 ? 'Nada vencido' : '$n ${n == 1 ? 'vencido' : 'vencidos'}';
  }
}

/// Texto y color del vencimiento ("Vencido hace 2 días", "Vence hoy", ...).
(String, Color?) estadoVencimiento(DateTime vencimiento) {
  final d = diasHasta(vencimiento);
  if (d < 0) return ('Vencido hace ${-d} ${d == -1 ? 'día' : 'días'}', colorEgreso);
  if (d == 0) return ('Vence hoy', colorAlerta);
  if (d <= 7) return ('Vence en $d ${d == 1 ? 'día' : 'días'}', colorAlerta);
  return ('Vence el ${fechaCorta(vencimiento)}', null);
}

// ───────────────────────────── Pagos mensuales ─────────────────────────────

class _ListaMensuales extends StatelessWidget {
  const _ListaMensuales({required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    final todos = store.pagosMensuales;
    final delMes = todos.where((p) => p.activo || p.pagadoEn(store.mes)).toList();
    final pendientes = delMes.where((p) => !p.pagadoEn(store.mes)).toList();
    final pagados = delMes.where((p) => p.pagadoEn(store.mes)).toList();
    final pausados = todos.where((p) => !p.activo && !p.pagadoEn(store.mes)).toList();
    final filas = <Widget>[
      if (todos.isEmpty)
        const Vacio(
          icono: Icons.repeat,
          titulo: 'No tenés pagos mensuales',
          detalle: 'Agregá lo que pagás todos los meses (alquiler, internet, cuotas) con "Nuevo".',
        )
      else ...[
        if (pendientes.isEmpty && delMes.isNotEmpty)
          Tarjeta(
            margin: const EdgeInsets.only(bottom: 12),
            color: colorIngreso.withValues(alpha: 0.06),
            child: ListTile(
              leading: Icon(Icons.check_circle, color: colorIngreso),
              title: Text('Todo pagado en ${nombreMes(store.mes).toLowerCase()}'),
            ),
          ),
        for (final cat in _ordenCategorias(store, delMes))
          _GrupoCategoria(
            store: store,
            categoria: cat,
            pagos: [
              ...pendientes.where((p) => p.categoria == cat),
              ...pagados.where((p) => p.categoria == cat),
            ],
          ),
        if (pausados.isNotEmpty) ...[
          const SizedBox(height: 12),
          const TituloSeccion('Pausados'),
          for (final p in pausados)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _FilaMensual(store: store, pago: p),
            ),
        ],
      ],
    ];
    const relleno = EdgeInsets.fromLTRB(24, 16, 24, 96);
    if (MediaQuery.sizeOf(context).width < 720 || delMes.isEmpty) {
      return ListView(padding: relleno, children: filas);
    }
    final lista = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: filas);
    final costado = _CostadoMensuales(store: store, delMes: delMes);
    return ListView(
      padding: relleno,
      children: [
        _HeroeMensuales(store: store, delMes: delMes),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (context, c) => c.maxWidth >= 900
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: lista),
                    const SizedBox(width: 24),
                    Expanded(flex: 2, child: costado),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [lista, const SizedBox(height: 24), costado],
                ),
        ),
      ],
    );
  }
}

/// Categorías de los pagos del mes, en el orden de las categorías de gasto (el de los colores).
List<String> _ordenCategorias(FinanzasStore store, List<PagoMensual> delMes) {
  final orden = store.categorias(TipoMovimiento.egreso);
  int pos(String c) {
    final i = orden.indexOf(c);
    return i < 0 ? orden.length : i;
  }

  return {for (final p in delMes) p.categoria}.toList()..sort((a, b) => pos(a).compareTo(pos(b)));
}

/// Una categoría con sus pagos mensuales (primero los pendientes) y cuánto lleva pagado.
class _GrupoCategoria extends StatelessWidget {
  const _GrupoCategoria({required this.store, required this.categoria, required this.pagos});

  final FinanzasStore store;
  final String categoria;
  final List<PagoMensual> pagos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    var pagado = 0.0, total = 0.0;
    for (final p in pagos) {
      final (listo, monto) = _montoDelMes(store, p);
      total += monto;
      if (listo) pagado += monto;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: colorDeCategoria(store, categoria),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        categoria,
                        style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                Text(
                  visible(store, '${dinero(pagado)} de ${dinero(total)}'),
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          for (final p in pagos)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _FilaMensual(store: store, pago: p),
            ),
        ],
      ),
    );
  }
}

/// Lo de un pago mensual en el mes que se mira: (pagado, monto). Si ya se pagó, el monto es
/// lo que se pagó de verdad.
(bool, double) _montoDelMes(FinanzasStore store, PagoMensual p) {
  if (!p.pagadoEn(store.mes)) return (false, store.montoMensual(p));
  final id = p.pagos[PagoMensual.claveMes(store.mes)];
  final mov = store.todos.where((m) => m.id == id).firstOrNull;
  return (true, mov?.monto ?? store.montoMensual(p));
}

/// Encabezado del diseño en Pagos Mensuales: lo que falta pagar este mes y cómo se reparte
/// por categoría (lo ya pagado va rayado).
class _HeroeMensuales extends StatelessWidget {
  const _HeroeMensuales({required this.store, required this.delMes});

  final FinanzasStore store;
  final List<PagoMensual> delMes;

  @override
  Widget build(BuildContext context) {
    var pagado = 0.0;
    final pendiente = <String, double>{};
    for (final p in delMes) {
      final (listo, monto) = _montoDelMes(store, p);
      if (listo) {
        pagado += monto;
      } else {
        pendiente[p.categoria] = (pendiente[p.categoria] ?? 0) + monto;
      }
    }
    final porPagar = pendiente.values.fold<double>(0, (s, v) => s + v);
    final orden = pendiente.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return HeroeReparto(
      store: store,
      titulo: 'Por Pagar en ${nombreMes(store.mes).split(' ').first}',
      monto: porPagar,
      segmentos: [
        for (final e in orden)
          SegmentoReparto(e.key, e.value, color: colorDeCategoria(store, e.key)),
        SegmentoReparto('Pagado', pagado, libre: true),
      ],
      cifras: [('Total del Mes', pagado + porPagar), ('Pagado', pagado), ('Por Pagar', porPagar)],
    );
  }
}

/// Costado del diseño: pagado vs. total de cada categoría.
class _CostadoMensuales extends StatelessWidget {
  const _CostadoMensuales({required this.store, required this.delMes});

  final FinanzasStore store;
  final List<PagoMensual> delMes;

  @override
  Widget build(BuildContext context) {
    final total = <String, double>{};
    final pagado = <String, double>{};
    for (final p in delMes) {
      final (listo, monto) = _montoDelMes(store, p);
      total[p.categoria] = (total[p.categoria] ?? 0) + monto;
      if (listo) pagado[p.categoria] = (pagado[p.categoria] ?? 0) + monto;
    }
    final orden = total.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final falta =
        total.values.fold<double>(0, (s, v) => s + v) -
        pagado.values.fold<double>(0, (s, v) => s + v);
    return CajaResumen(
      titulo: 'Pagado por Categoría',
      total: ('Te Falta Pagar', dinero(falta)),
      children: [
        for (final e in orden)
          FilaAvance(
            store: store,
            nombre: e.key,
            real: pagado[e.key] ?? 0,
            plan: e.value,
            color: colorDeCategoria(store, e.key),
            pasarseEsMalo: false,
          ),
      ],
    );
  }
}

class _FilaMensual extends StatelessWidget {
  const _FilaMensual({required this.store, required this.pago});

  final FinanzasStore store;
  final PagoMensual pago;

  @override
  Widget build(BuildContext context) {
    final p = pago;
    final tema = Theme.of(context);
    final pagado = p.pagadoEn(store.mes);
    final vence = p.vencimientoEn(store.mes);
    final movPago = pagado
        ? store.todos.where((m) => m.id == p.pagos[PagoMensual.claveMes(store.mes)]).firstOrNull
        : null;
    final (estado, colorEstado) = pagado
        ? ('Pagado${movPago != null ? ' el ${fechaCorta(movPago.fecha)}' : ''}', colorIngreso)
        : !p.activo
        ? ('Pausado', tema.colorScheme.onSurfaceVariant)
        : estadoVencimiento(vence);

    return Tarjeta(
      margin: EdgeInsets.zero,
      child: FilaAdaptable(
        onTap: () => abrirFormulario<void>(
          context: context,
          builder: (_) => _PagoMensualDialog(store: store, existente: p),
        ),
        leading: Tooltip(
          message: estado,
          child: FechaEstado(
            fecha: movPago?.fecha ?? vence,
            color: colorEstado ?? tema.colorScheme.onSurfaceVariant,
          ),
        ),
        title: Text(p.concepto),
        monto: Text(
          dinero(movPago?.monto ?? store.montoMensual(p)),
          style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        acciones: [
          if (pagado)
            TextButton(
              onPressed: () async {
                if (await confirmar(
                  context,
                  titulo: 'Deshacer Pago',
                  accion: 'Deshacer',
                  mensaje:
                      'Vuelve a quedar pendiente en ${nombreMes(store.mes).toLowerCase()} '
                      'y se borra el gasto registrado.',
                )) {
                  await store.deshacerMensual(p.id);
                }
              },
              child: const Text('Deshacer'),
            )
          else if (p.activo)
            FilledButton.tonal(onPressed: () => _pagar(context), child: const Text('Pagar')),
          PopupMenuButton<String>(
            tooltip: 'Opciones',
            onSelected: (v) async {
              switch (v) {
                case 'editar':
                  await abrirFormulario<void>(
                    context: context,
                    builder: (_) => _PagoMensualDialog(store: store, existente: p),
                  );
                case 'pausa':
                  await store.guardarPagoMensual(p.copiar(activo: !p.activo));
                case 'eliminar':
                  if (await confirmar(
                    context,
                    titulo: 'Eliminar Pago Mensual',
                    mensaje:
                        '¿Eliminar "${p.concepto}"? Los gastos que ya registraste se conservan.',
                  )) {
                    await store.eliminarPagoMensual(p.id);
                  }
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'editar', child: Text('Editar')),
              PopupMenuItem(value: 'pausa', child: Text(p.activo ? 'Pausar' : 'Reactivar')),
              const PopupMenuItem(value: 'eliminar', child: Text('Eliminar')),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pagar(BuildContext context) => dialogoPagarMensual(context, store, pago);
}

/// Pagar un pago mensual (del mes [mes], o del mes que se está mirando). Si tiene un sobre,
/// por defecto el dinero sale de ese sobre.
Future<void> dialogoPagarMensual(
  BuildContext context,
  FinanzasStore store,
  PagoMensual p, {
  DateTime? mes,
}) async {
  {
    final mesPago = mes ?? store.mes;
    final sobre = store.sobres.where((x) => x.id == p.sobreId).firstOrNull;
    var conSobre = sobre != null && sobre.saldo > 0;
    final monto = TextEditingController(text: textoMonto(p.monto));
    var moneda = Moneda.desdeCodigo(p.moneda) ?? monedaActual;
    final tipoCambio = TextEditingController(text: textoMonto(store.colonesPorDolar));
    final form = GlobalKey<FormState>();
    final hoy = hoySinHora();
    var fecha = store.enMes(hoy, mesPago) ? hoy : p.vencimientoEn(mesPago);
    final ultimo = store.recientes(1).firstOrNull;
    String? cuentaId = store.cuentaDinero(ultimo?.cuentaId)?.id;
    MetodoPago? metodo = ultimo?.metodo;
    final ok = await abrirFormulario<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => DialogoFormulario(
          titulo: 'Pagar ${p.concepto}',
          child: Form(
            key: form,
            onChanged: () => setState(() {}),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Pago de ${nombreMes(mesPago).toLowerCase()}. '
                  'Se registra como gasto en "${p.categoria}".',
                ),
                const SizedBox(height: 16),
                CampoMontoMoneda(
                  store: store,
                  monto: monto,
                  tipoCambio: tipoCambio,
                  moneda: moneda,
                  etiqueta: 'Monto pagado',
                  onMoneda: (m) => setState(() => moneda = m),
                ),
                if (sobre != null) ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: conSobre,
                    onChanged: (v) => setState(() => conSobre = v),
                    title: Text('Pagar con el sobre ${sobre.nombre} (${dinero(sobre.saldo)})'),
                  ),
                ],
                const SizedBox(height: 16),
                if (!conSobre)
                  CamposCuentaMetodo(
                    store: store,
                    cuentaId: cuentaId,
                    metodo: metodo,
                    etiquetaCuenta: 'Salió de',
                    onCuenta: (v) => setState(() => cuentaId = v),
                    onMetodo: (v) => setState(() => metodo = v),
                  ),
                const SizedBox(height: 16),
                CampoFecha(
                  etiqueta: 'Fecha de pago',
                  fecha: fecha,
                  onCambio: (f) => setState(() => fecha = f),
                ),
                BotonesFormulario(
                  textoGuardar: 'Pagado',
                  onGuardar: () {
                    if (form.currentState!.validate()) Navigator.pop(ctx, true);
                  },
                  onCancelar: () => Navigator.pop(ctx, false),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final original = leerMonto(monto.text);
    final valor = CampoMontoMoneda.convertido(store, monto.text, moneda, tipoCambio.text);
    final enOtra = moneda != monedaActual;
    final tc = leerMonto(tipoCambio.text);
    monto.dispose();
    tipoCambio.dispose();
    if (ok != true || valor == null) return;
    await store.pagarMensual(
      p.id,
      fecha: fecha,
      monto: valor,
      cuentaId: cuentaId,
      metodo: metodo,
      montoOriginal: enOtra ? original : null,
      monedaOriginal: enOtra ? moneda.codigo : null,
      tipoCambio: enOtra ? tc : null,
      sobreId: conSobre ? sobre?.id : null,
      mes: mesPago,
    );
    if (context.mounted) avisar(context, '${p.concepto}: gasto registrado en Movimientos');
  }
}

class _PagoMensualDialog extends StatefulWidget {
  const _PagoMensualDialog({required this.store, this.existente});

  final FinanzasStore store;
  final PagoMensual? existente;

  @override
  State<_PagoMensualDialog> createState() => _PagoMensualDialogState();
}

class _PagoMensualDialogState extends State<_PagoMensualDialog> {
  final _form = GlobalKey<FormState>();
  late final _concepto = TextEditingController(text: widget.existente?.concepto ?? '');
  late final _contraparte = TextEditingController(text: widget.existente?.contraparte ?? '');
  late final _monto = TextEditingController(text: textoMonto(widget.existente?.monto));
  late final _dia = TextEditingController(text: '${widget.existente?.dia ?? DateTime.now().day}');
  late final _tipoCambio = TextEditingController();
  late Moneda _moneda = Moneda.desdeCodigo(widget.existente?.moneda) ?? monedaActual;
  late String? _sobreId = widget.existente?.sobreId;
  late String _categoria =
      widget.existente?.categoria ?? widget.store.categorias(TipoMovimiento.egreso).first;

  @override
  void dispose() {
    _concepto.dispose();
    _contraparte.dispose();
    _monto.dispose();
    _dia.dispose();
    _tipoCambio.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final e = widget.existente;
    final nuevo = PagoMensual(
      id: e?.id ?? nuevoId(),
      concepto: _concepto.text.trim(),
      contraparte: _contraparte.text.trim(),
      monto: leerMonto(_monto.text)!,
      dia: int.parse(_dia.text),
      categoria: _categoria,
      activo: e?.activo ?? true,
      moneda: CampoMontoMoneda.codigoGuardado(_moneda),
      sobreId: _sobreId,
      pagos: e?.pagos,
    );
    await widget.store.guardarPagoMensual(nuevo);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final categorias = {...widget.store.categorias(TipoMovimiento.egreso), _categoria}.toList();
    return DialogoFormulario(
      titulo: widget.existente == null ? 'Nuevo pago mensual' : 'Editar pago mensual',
      child: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _concepto,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Concepto',
                hintText: 'Ej: Alquiler, Internet, Cuota del carro',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Escribí el concepto' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _contraparte,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: const InputDecoration(labelText: 'A Quién (Opcional)'),
            ),
            const SizedBox(height: 16),
            CampoMontoMoneda(
              store: widget.store,
              monto: _monto,
              tipoCambio: _tipoCambio,
              moneda: _moneda,
              conTipoCambio: false,
              onMoneda: (m) => setState(() => _moneda = m),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _dia,
              decoration: const InputDecoration(labelText: 'Día de Pago'),
              keyboardType: TextInputType.number,
              validator: (v) {
                final d = int.tryParse(v ?? '');
                return d == null || d < 1 || d > 31 ? 'Del 1 al 31' : null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _categoria,
              decoration: const InputDecoration(labelText: 'Categoría del Gasto'),
              items: [for (final c in categorias) DropdownMenuItem(value: c, child: Text(c))],
              onChanged: (v) => setState(() => _categoria = v!),
            ),
            if (widget.store.sobres.isNotEmpty) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: widget.store.sobres.any((x) => x.id == _sobreId) ? _sobreId : null,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Dinero Apartado en un Sobre (Opcional)',
                  helperMaxLines: 3,
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Ninguno')),
                  for (final x in widget.store.sobres)
                    DropdownMenuItem(
                      value: x.id,
                      child: Text('${x.emoji.isEmpty ? '' : '${x.emoji} '}${x.nombre}'),
                    ),
                ],
                onChanged: (v) => setState(() => _sobreId = v),
              ),
            ],
            BotonesFormulario(onGuardar: _guardar, onCancelar: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Pagos y cobros pendientes ─────────────────────────

class _Lista extends StatelessWidget {
  const _Lista({required this.store, required this.tipo});

  final FinanzasStore store;
  final TipoPagoCobro tipo;

  @override
  Widget build(BuildContext context) {
    final pendientes = store.pagosCobros(tipo, completados: false);
    final completados = store.pagosCobros(tipo, completados: true);
    final esPago = tipo == TipoPagoCobro.pago;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
      children: [
        if (pendientes.isEmpty)
          Vacio(
            icono: Icons.event_available_outlined,
            titulo: esPago ? 'No tenés pagos pendientes' : 'No tenés cobros pendientes',
            detalle: esPago
                ? 'Agregá deudas o pagos de una sola vez con "Nuevo".'
                : 'Agregá dinero que te deben con "Nuevo".',
          )
        else
          for (final p in pendientes)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _FilaPagoCobro(store: store, item: p),
            ),
        if (completados.isNotEmpty) ...[
          const SizedBox(height: 16),
          Tarjeta(
            margin: EdgeInsets.zero,
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                title: Text('${esPago ? 'Pagados' : 'Cobrados'} (${completados.length})'),
                children: [
                  for (final p in completados) _FilaPagoCobro(store: store, item: p, plano: true),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _FilaPagoCobro extends StatelessWidget {
  const _FilaPagoCobro({required this.store, required this.item, this.plano = false});

  final FinanzasStore store;
  final PagoCobro item;
  final bool plano;

  @override
  Widget build(BuildContext context) {
    final p = item;
    final tema = Theme.of(context);
    final (estado, colorEstado) = p.completado
        ? (
            '${p.esPago ? 'Pagado' : 'Cobrado'} el ${fechaCorta(p.fechaCompletado ?? p.vencimiento)}',
            tema.colorScheme.onSurfaceVariant,
          )
        : p.sinVencimiento
        ? ('Sin fecha límite', tema.colorScheme.onSurfaceVariant)
        : estadoVencimiento(p.vencimiento);
    final color = p.esReintegro ? colorAhorro : (p.esPago ? colorEgreso : colorIngreso);
    final verbo = p.esPago ? (p.esReintegro ? 'Reintegrar' : 'Pagar') : 'Cobrar';

    final tile = FilaAdaptable(
      anchoMinimo: 640,
      onTap: () => abrirFormulario<void>(
        context: context,
        builder: (_) => _PagoCobroDialog(store: store, tipo: p.tipo, existente: p),
      ),
      leading: !p.completado && !p.sinVencimiento
          ? Tooltip(
              message: estado,
              child: FechaEstado(
                fecha: p.vencimiento,
                color: colorEstado ?? tema.colorScheme.onSurfaceVariant,
              ),
            )
          : p.completado
          ? CircleAvatar(
              backgroundColor: tema.colorScheme.surfaceContainerHighest,
              child: Icon(Icons.check, color: tema.colorScheme.onSurfaceVariant),
            )
          : CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.1),
              child: Icon(
                p.esReintegro
                    ? Icons.savings_outlined
                    : (p.esPago ? Icons.call_made : Icons.call_received),
                color: color,
                size: 20,
              ),
            ),
      title: Text(p.concepto),
      monto: Text(
        dinero(p.completado ? p.monto : p.pendiente),
        style: tema.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: p.completado ? tema.colorScheme.onSurfaceVariant : color,
        ),
      ),
      acciones: [
        if (p.completado)
          TextButton(
            onPressed: () async {
              if (await confirmar(
                context,
                titulo: 'Deshacer',
                accion: 'Deshacer',
                mensaje: p.esReintegro
                    ? 'Vuelve a quedar pendiente y se quitan los reintegros del ahorro.'
                    : 'Vuelve a quedar pendiente y se borran los '
                          '${p.esPago ? 'gastos' : 'ingresos'} que se registraron.',
              )) {
                await store.deshacerPagoCobro(p.id);
              }
            },
            child: const Text('Deshacer'),
          )
        else ...[
          FilledButton.tonal(
            onPressed: () => abrirFormulario<void>(
              context: context,
              builder: (_) => _AbonoDialog(store: store, item: p),
            ),
            child: const Text('Abonar'),
          ),
          TextButton(
            onPressed: () => abrirFormulario<void>(
              context: context,
              builder: (_) => _AbonoDialog(store: store, item: p, todo: true),
            ),
            child: Text('$verbo todo'),
          ),
          IconButton(
            tooltip: 'Eliminar',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (await confirmar(
                context,
                titulo: 'Eliminar',
                mensaje:
                    '¿Eliminar "${p.concepto}"? Lo que ya se abonó '
                    '(${p.esReintegro ? 'reintegros' : (p.esPago ? 'gastos' : 'ingresos')}) '
                    'se conserva.',
              )) {
                await store.eliminarPagoCobro(p.id);
              }
            },
          ),
        ],
      ],
    );

    final contenido = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tile,
        if (!p.completado && p.pagado > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [BarraProgreso(valor: p.pagado / p.monto, color: color)],
            ),
          ),
        if (p.abonos.isNotEmpty)
          Theme(
            data: tema.copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 16),
              title: Text('Abonos (${p.abonos.length})', style: tema.textTheme.bodyMedium),
              children: [
                for (final a in [...p.abonos]..sort((x, y) => y.fecha.compareTo(x.fecha)))
                  ListTile(
                    dense: true,
                    title: Text(
                      a.nota.isEmpty ? fechaLarga(a.fecha) : '${fechaLarga(a.fecha)} · ${a.nota}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          dinero(a.monto),
                          style: TextStyle(color: color, fontWeight: FontWeight.w600),
                        ),
                        IconButton(
                          tooltip: 'Editar abono',
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () => abrirFormulario<void>(
                            context: context,
                            builder: (_) => _AbonoDialog(store: store, item: p, existente: a),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Eliminar abono',
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () async {
                            if (await confirmar(
                              context,
                              titulo: 'Eliminar Abono',
                              mensaje:
                                  '¿Eliminar el abono de ${dinero(a.monto)}? También se borra '
                                  '${p.esReintegro ? 'el reintegro del ahorro' : (p.esPago ? 'el gasto' : 'el ingreso')} '
                                  'que registró.',
                            )) {
                              await store.eliminarAbono(p.id, a.id);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
    return plano ? contenido : Tarjeta(margin: EdgeInsets.zero, child: contenido);
  }
}

/// Abonar (una parte o todo), o editar un abono existente.
class _AbonoDialog extends StatefulWidget {
  const _AbonoDialog({required this.store, required this.item, this.todo = false, this.existente});

  final FinanzasStore store;
  final PagoCobro item;
  final bool todo;
  final Abono? existente;

  @override
  State<_AbonoDialog> createState() => _AbonoDialogState();
}

class _AbonoDialogState extends State<_AbonoDialog> {
  final _form = GlobalKey<FormState>();
  late final _monto = TextEditingController(
    text: textoMonto(widget.existente?.monto ?? widget.item.pendiente),
  );
  final _nota = TextEditingController();
  late DateTime _fecha = widget.existente?.fecha ?? hoySinHora();
  String? _cuentaId;
  MetodoPago? _metodo;

  PagoCobro get p => widget.item;

  /// Máximo que se puede abonar: lo pendiente (+ el abono que se edita).
  double get _maximo => p.pendiente + (widget.existente?.monto ?? 0);

  @override
  void initState() {
    super.initState();
    final ultimo = widget.store.recientes(1).firstOrNull;
    _cuentaId = widget.store.cuentaDinero(ultimo?.cuentaId)?.id;
    _metodo = ultimo?.metodo;
  }

  @override
  void dispose() {
    _monto.dispose();
    _nota.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final monto = leerMonto(_monto.text)!;
    final s = widget.store;
    if (widget.existente != null) {
      await s.actualizarAbono(p.id, widget.existente!.id, monto: monto, fecha: _fecha);
    } else {
      await s.abonarPagoCobro(
        p.id,
        monto: monto,
        fecha: _fecha,
        nota: _nota.text.trim(),
        cuentaId: _cuentaId,
        metodo: _metodo,
      );
    }
    if (!mounted) return;
    Navigator.pop(context);
    avisar(
      context,
      p.esReintegro
          ? '${dinero(monto)} reintegrados al ahorro'
          : '${p.concepto}: ${p.esPago ? 'gasto' : 'ingreso'} de ${dinero(monto)} registrado',
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final titulo = widget.existente != null
        ? 'Editar abono'
        : widget.todo
        ? (p.esPago ? (p.esReintegro ? 'Reintegrar todo' : 'Pagar todo') : 'Cobrar todo')
        : 'Abonar a ${p.concepto}';
    return DialogoFormulario(
      titulo: titulo,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              [
                'Falta ${dinero(p.pendiente)} de ${dinero(p.monto)}.',
                if (p.esReintegro)
                  'El dinero vuelve al ahorro (queda retenido otra vez); no es un gasto.'
                else
                  'Se registra como ${p.esPago ? 'gasto' : 'ingreso'} en "${p.categoria}".',
              ].join(' '),
              style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            CampoMonto(
              controller: _monto,
              etiqueta: 'Monto',
              autofocus: !widget.todo,
              maximo: _maximo,
              onSubmitted: _guardar,
            ),
            if (!p.esReintegro && widget.existente == null) ...[
              const SizedBox(height: 16),
              CamposCuentaMetodo(
                store: widget.store,
                cuentaId: _cuentaId,
                metodo: _metodo,
                etiquetaCuenta: p.esPago ? 'Salió de' : 'Entró a',
                onCuenta: (v) => setState(() => _cuentaId = v),
                onMetodo: (v) => setState(() => _metodo = v),
              ),
            ],
            const SizedBox(height: 16),
            CampoFecha(fecha: _fecha, onCambio: (f) => setState(() => _fecha = f)),
            if (widget.existente == null) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _nota,
                spellCheckConfiguration: ortografia(),
                textCapitalization: TextCapitalization.sentences,
                contextMenuBuilder: menuConCorrecciones,
                decoration: const InputDecoration(labelText: 'Nota (Opcional)'),
              ),
            ],
            BotonesFormulario(
              textoGuardar: widget.existente != null ? 'Guardar' : 'Registrar',
              onGuardar: _guardar,
              onCancelar: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _PagoCobroDialog extends StatefulWidget {
  const _PagoCobroDialog({required this.store, required this.tipo, this.existente});

  final FinanzasStore store;
  final TipoPagoCobro tipo;
  final PagoCobro? existente;

  @override
  State<_PagoCobroDialog> createState() => _PagoCobroDialogState();
}

class _PagoCobroDialogState extends State<_PagoCobroDialog> {
  final _form = GlobalKey<FormState>();
  late final _concepto = TextEditingController(text: widget.existente?.concepto ?? '');
  late final _contraparte = TextEditingController(text: widget.existente?.contraparte ?? '');
  late final _monto = TextEditingController(text: textoMonto(widget.existente?.monto));
  late DateTime _vencimiento = widget.existente?.vencimiento ?? hoySinHora();
  late bool _sinVencimiento = widget.existente?.sinVencimiento ?? false;
  late String _categoria = widget.existente?.categoria ?? _categoriasBase.first;

  bool get _esPago => widget.tipo == TipoPagoCobro.pago;

  List<String> get _categoriasBase =>
      widget.store.categorias(_esPago ? TipoMovimiento.egreso : TipoMovimiento.ingreso);

  @override
  void dispose() {
    _concepto.dispose();
    _contraparte.dispose();
    _monto.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    await widget.store.guardarPagoCobro(
      PagoCobro(
        id: widget.existente?.id ?? nuevoId(),
        tipo: widget.tipo,
        concepto: _concepto.text.trim(),
        contraparte: _contraparte.text.trim(),
        monto: leerMonto(_monto.text)!,
        vencimiento: _vencimiento,
        sinVencimiento: _sinVencimiento,
        categoria: _categoria,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final categorias = {..._categoriasBase, _categoria}.toList();
    return DialogoFormulario(
      titulo: widget.existente == null
          ? (_esPago ? 'Nuevo pago pendiente' : 'Nuevo cobro pendiente')
          : (_esPago ? 'Editar pago' : 'Editar cobro'),
      child: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _concepto,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Concepto',
                hintText: _esPago
                    ? 'Ej: Deuda con tarjeta, Marchamo'
                    : 'Ej: Préstamo a Juan, Factura #12',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Escribí el concepto' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _contraparte,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: InputDecoration(
                labelText: _esPago ? 'A quién (opcional)' : 'Quién te debe (opcional)',
              ),
            ),
            const SizedBox(height: 16),
            CampoMonto(controller: _monto),
            const SizedBox(height: 16),
            CampoVencimiento(
              fecha: _vencimiento,
              indefinido: _sinVencimiento,
              onFecha: (f) => setState(() => _vencimiento = f),
              onIndefinido: (v) => setState(() => _sinVencimiento = v),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _categoria,
              decoration: InputDecoration(
                labelText: _esPago ? 'Categoría del gasto' : 'Categoría del ingreso',
              ),
              items: [for (final c in categorias) DropdownMenuItem(value: c, child: Text(c))],
              onChanged: (v) => setState(() => _categoria = v!),
            ),
            BotonesFormulario(onGuardar: _guardar, onCancelar: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

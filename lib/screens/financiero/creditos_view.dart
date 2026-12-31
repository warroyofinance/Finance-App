import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../cashew/ventanas.dart';
import '../../data/finanzas_store.dart';
import '../../models/credito.dart';
import '../../models/cuenta.dart';
import '../../models/movimiento.dart';
import '../../util/colores.dart';
import '../../util/formato.dart';
import '../../util/gemini.dart';
import '../../util/importar.dart' show leerTabla;
import '../../util/ortografia.dart';
import '../../widgets/campos.dart';
import '../../widgets/cuentas.dart';
import '../../widgets/retenido.dart';
import '../../widgets/tarjeta_dato.dart';
import '../pagos_cobros_page.dart' show estadoVencimiento;
import '../presupuestos_page.dart' show colorAlerta;
import '../../widgets/boton_mas.dart';
import '../../widgets/tarjeta.dart';

const _colorCredito = Color(0xFF7C3AED);

IconData iconoCredito(TipoCredito t) => switch (t) {
  TipoCredito.prestamo => Icons.account_balance_outlined,
  TipoCredito.cuotas => Icons.credit_card,
};

/// Créditos (préstamos) o Cuotas (compras a cuotas), cada uno en su pestaña como en Finance:
/// saldo, cuotas, intereses y amortizaciones extraordinarias. Pagar una cuota registra el
/// gasto en Movimientos.
class CreditosView extends StatefulWidget {
  const CreditosView({super.key, required this.store, required this.tipo});

  final FinanzasStore store;
  final TipoCredito tipo;

  @override
  State<CreditosView> createState() => _CreditosViewState();
}

class _CreditosViewState extends State<CreditosView> {
  bool _verCancelados = false;

  FinanzasStore get store => widget.store;

  @override
  Widget build(BuildContext context) {
    final tipo = widget.tipo;
    final esCuotas = tipo == TipoCredito.cuotas;
    final todos = store.creditos.where((c) => c.tipo == tipo).toList();
    final activos = todos.where((c) => !c.cancelado).toList();
    final cancelados = todos.where((c) => c.cancelado).toList();
    final lista = _verCancelados ? cancelados : activos;
    final delMes = store.cuotasPendientesMes.where((c) => c.tipo == tipo).toList();
    final deuda = activos.fold<double>(0, (s, c) => s + c.saldo);
    final porMes = activos.fold<double>(0, (s, c) => s + c.cuota);

    return ConBotonMas(
      tooltip: esCuotas ? 'Nueva compra a cuotas' : 'Nuevo crédito',
      onPressed: () => abrirFormulario<void>(
        context: context,
        builder: (_) => _CreditoDialog(store: store, tipo: tipo),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
        children: [
          FilaTarjetas(
            anchoMinimo: 180,
            children: [
              TarjetaDato(
                titulo: esCuotas ? 'Saldo en cuotas' : 'Deuda en créditos',
                valor: dinero(deuda),
                icono: iconoCredito(tipo),
                color: _colorCredito,
                detalle: esCuotas
                    ? '${activos.length} ${activos.length == 1 ? 'compra activa' : 'compras activas'}'
                    : '${activos.length} ${activos.length == 1 ? 'crédito activo' : 'créditos activos'}',
              ),
              TarjetaDato(
                titulo: 'Cuotas por Mes',
                valor: dinero(porMes),
                icono: Icons.calendar_month_outlined,
                color: colorEgreso,
              ),
              TarjetaDato(
                titulo: 'Por pagar en ${nombreMes(store.mes).toLowerCase()}',
                valor: dinero(delMes.fold(0, (s, c) => s + c.proximaCuotaMonto)),
                icono: Icons.event_outlined,
                color: colorAlerta,
                detalle: delMes.isEmpty ? 'Al día' : '${delMes.length} por pagar',
              ),
              if (!esCuotas || todos.any((c) => c.tasaAnual > 0))
                TarjetaDato(
                  titulo: 'Intereses Pagados',
                  valor: dinero(todos.fold(0, (s, c) => s + c.interesPagado)),
                  icono: Icons.percent,
                  color: const Color(0xFF64748B),
                  detalle:
                      'Faltan ${dinero(activos.fold(0, (s, c) => s + c.interesPendiente))} si seguís igual',
                ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                label: Text('Activos (${activos.length})'),
                selected: !_verCancelados,
                onSelected: (_) => setState(() => _verCancelados = false),
              ),
              ChoiceChip(
                label: Text('${esCuotas ? 'Pagadas' : 'Cancelados'} (${cancelados.length})'),
                selected: _verCancelados,
                onSelected: (_) => setState(() => _verCancelados = true),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => importarCreditoDesdeArchivo(context, store, tipo),
                icon: const Icon(Icons.upload_file, size: 18),
                label: const Text('Cargar desde PDF o Excel'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (lista.isEmpty)
            Vacio(
              icono: iconoCredito(tipo),
              titulo: _verCancelados
                  ? (esCuotas
                        ? 'Todavía no terminaste de pagar ninguna compra a cuotas'
                        : 'Todavía no cancelaste ningún crédito')
                  : (esCuotas ? 'No tenés compras a cuotas' : 'No tenés créditos'),
              detalle: _verCancelados
                  ? null
                  : esCuotas
                  ? 'Agregá con el botón + lo que compraste a cuotas (ej. tasa 0 a 12 meses) para '
                        'saber cuánto falta y cuándo vence cada cuota.'
                  : 'Agregá con el botón + un préstamo para llevar el saldo, las cuotas y los '
                        'intereses.',
            )
          else
            LayoutBuilder(
              builder: (context, c) {
                final columnas = (c.maxWidth / 380).floor().clamp(1, 3);
                final ancho = (c.maxWidth - 12 * (columnas - 1)) / columnas;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final cr in lista)
                      SizedBox(
                        width: ancho,
                        child: _TarjetaCredito(store: store, credito: cr),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _TarjetaCredito extends StatelessWidget {
  const _TarjetaCredito({required this.store, required this.credito});

  final FinanzasStore store;
  final Credito credito;

  @override
  Widget build(BuildContext context) {
    final c = credito;
    final tema = Theme.of(context);
    final gris = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final proxima = c.proximaCuota;
    final (estado, colorEstado) = proxima == null
        ? ('Cancelado', colorIngreso)
        : estadoVencimiento(proxima);
    return Tarjeta(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => verDetalleCredito(context, store, c.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 6, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: _colorCredito.withValues(alpha: 0.1),
                    child: Icon(iconoCredito(c.tipo), color: _colorCredito, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.nombre,
                          style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          [c.tipo.nombre, if (c.entidad.isNotEmpty) c.entidad].join(' · '),
                          style: gris,
                        ),
                      ],
                    ),
                  ),
                  MenuEditarEliminar(
                    onEditar: () => abrirFormulario<void>(
                      context: context,
                      builder: (_) => _CreditoDialog(store: store, tipo: c.tipo, existente: c),
                    ),
                    onEliminar: () => _eliminar(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                dinero(c.saldo),
                style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text('por pagar de ${dinero(c.monto)}', style: gris),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: BarraProgreso(
                  valor: c.monto <= 0 ? 1 : c.capitalPagado / c.monto,
                  color: _colorCredito,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                [
                  'Cuota ${c.cuotasPagadas} de ${c.plazoMeses}',
                  '${dinero(c.cuota)}/mes',
                  if (c.tasaAnual > 0) '${montoEditable(c.tasaAnual)}% anual' else 'sin intereses',
                ].join(' · '),
                style: gris,
              ),
              if (proxima != null) ...[
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: estado,
                        style: TextStyle(color: colorEstado, fontWeight: FontWeight.w600),
                      ),
                      TextSpan(
                        text: ' · próxima ${fechaCorta(proxima)}: ${dinero(c.proximaCuotaMonto)}',
                      ),
                    ],
                  ),
                  style: tema.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (!c.cancelado) ...[
                    FilledButton.tonalIcon(
                      onPressed: () => dialogoPagarCuota(context, store, c),
                      icon: const Icon(Icons.payments_outlined, size: 18),
                      label: const Text('Pagar cuota'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => dialogoAmortizar(context, store, c),
                      icon: const Icon(Icons.trending_down, size: 18),
                      label: const Text('Amortizar'),
                    ),
                  ],
                  TextButton(
                    onPressed: () => verDetalleCredito(context, store, c.id),
                    child: const Text('Ver detalle'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _eliminar(BuildContext context) async {
    if (await confirmar(
      context,
      titulo: 'Eliminar Crédito',
      mensaje:
          '¿Eliminar "${credito.nombre}"? Las cuotas que ya pagaste se quedan como gastos '
          'en Movimientos.',
    )) {
      await store.eliminarCredito(credito.id);
    }
  }
}

// ───────────────────────────── Detalle ─────────────────────────────

Future<void> verDetalleCredito(BuildContext context, FinanzasStore store, String id) =>
    abrirVentana<void>(
      context: context,
      builder: (_) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final c = store.credito(id);
          if (c == null) return const SizedBox.shrink();
          return _DetalleCredito(store: store, credito: c);
        },
      ),
    );

class _DetalleCredito extends StatelessWidget {
  const _DetalleCredito({required this.store, required this.credito});

  final FinanzasStore store;
  final Credito credito;

  @override
  Widget build(BuildContext context) {
    final c = credito;
    final tema = Theme.of(context);
    final gris = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final proyeccion = c.proyeccion;
    Widget dato(String titulo, String valor) => SizedBox(
      width: 150,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: gris),
          Text(valor, style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 760),
        child: DefaultTabController(
          length: 2,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 12, 0),
                child: Row(
                  children: [
                    Expanded(child: Text(c.nombre, style: tema.textTheme.titleLarge)),
                    IconButton(
                      tooltip: 'Cerrar',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    dato('Saldo', dinero(c.saldo)),
                    dato('Prestado', dinero(c.monto)),
                    dato('Capital pagado', dinero(c.capitalPagado)),
                    dato('Intereses pagados', dinero(c.interesPagado)),
                    dato('Cuota', dinero(c.cuota)),
                    dato('Cuotas que faltan', '${c.cuotasRestantes}'),
                    dato('Intereses que faltan', dinero(c.interesPendiente)),
                    if (proyeccion.isNotEmpty) dato('Terminás', fechaCorta(proyeccion.last.fecha)),
                  ],
                ),
              ),
              if (!c.cancelado)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () => dialogoPagarCuota(context, store, c),
                        icon: const Icon(Icons.payments_outlined, size: 18),
                        label: const Text('Pagar cuota'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => dialogoAmortizar(context, store, c),
                        icon: const Icon(Icons.trending_down, size: 18),
                        label: const Text('Amortización extraordinaria'),
                      ),
                    ],
                  ),
                ),
              const TabBar(
                tabs: [
                  Tab(text: 'Pagos Hechos'),
                  Tab(text: 'Plan de Pagos'),
                ],
              ),
              Flexible(
                child: TabBarView(
                  children: [
                    // Pagos hechos.
                    c.pagos.isEmpty
                        ? const Center(child: Text('Todavía no hay pagos.'))
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                            children: [
                              for (final p in c.pagosOrdenados)
                                ListTile(
                                  dense: true,
                                  leading: Icon(
                                    p.extra ? Icons.trending_down : Icons.check_circle_outline,
                                    color: p.extra ? _colorCredito : colorIngreso,
                                  ),
                                  title: Text(
                                    '${fechaCorta(p.fecha)} · '
                                    '${p.extra ? 'Amortización extraordinaria' : 'Cuota'} · '
                                    '${dinero(p.total)}',
                                  ),
                                  trailing: IconButton(
                                    tooltip: 'Eliminar pago',
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () async {
                                      if (await confirmar(
                                        context,
                                        titulo: 'Eliminar Pago',
                                        mensaje: p.movimientoId == null
                                            ? '¿Eliminar este pago? La deuda vuelve a subir.'
                                            : '¿Eliminar este pago? También se borra su gasto '
                                                  'en Movimientos y la deuda vuelve a subir.',
                                      )) {
                                        await store.eliminarPagoCredito(c.id, p.id);
                                      }
                                    },
                                  ),
                                ),
                            ],
                          ),
                    // Plan de pagos: lo pagado y lo que falta, con el estado de cada cuota.
                    _PlanDePagos(credito: c),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color colorEstadoCuota(EstadoCuota e) => switch (e) {
  EstadoCuota.pagada => colorIngreso,
  EstadoCuota.parcial => colorAlerta,
  EstadoCuota.pendiente => const Color(0xFF64748B),
  EstadoCuota.vencida => colorEgreso,
};

/// Tabla del plan de pagos (cuotas pagadas, parciales, vencidas y pendientes).
class _PlanDePagos extends StatelessWidget {
  const _PlanDePagos({required this.credito});

  final Credito credito;

  @override
  Widget build(BuildContext context) {
    final c = credito;
    final tema = Theme.of(context);
    final filas = c.planDePagos(DateTime.now());
    if (filas.isEmpty) {
      return const Center(child: Text('La cuota no alcanza para cubrir los intereses.'));
    }
    final conSeguro = filas.any((f) => f.seguro > 0);
    final estilo = tema.textTheme.bodySmall;
    String m(double v) => dineroEn(v, Moneda.desdeCodigo(c.moneda) ?? monedaActual);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 36,
          dataRowMinHeight: 32,
          dataRowMaxHeight: double.infinity,
          columnSpacing: 20,
          columns: [
            const DataColumn(label: Text('Cuota'), numeric: true),
            const DataColumn(label: Text('Fecha')),
            const DataColumn(label: Text('Pago'), numeric: true),
            const DataColumn(label: Text('Interés'), numeric: true),
            const DataColumn(label: Text('Capital'), numeric: true),
            if (conSeguro) const DataColumn(label: Text('Seguros'), numeric: true),
            const DataColumn(label: Text('Saldo'), numeric: true),
            const DataColumn(label: Text('Pagado'), numeric: true),
            const DataColumn(label: Text('Estado')),
          ],
          rows: [
            for (final f in filas)
              DataRow(
                cells: [
                  DataCell(Text(f.numero == null ? 'Extra' : '${f.numero}', style: estilo)),
                  DataCell(Text(fechaCorta(f.fecha), style: estilo)),
                  DataCell(Text(m(f.pago), style: estilo)),
                  DataCell(Text(m(f.interes), style: estilo)),
                  DataCell(Text(m(f.capital), style: estilo)),
                  if (conSeguro) DataCell(Text(m(f.seguro), style: estilo)),
                  DataCell(Text(m(f.saldo), style: estilo)),
                  DataCell(Text(f.pagado > 0 ? m(f.pagado) : '—', style: estilo)),
                  DataCell(
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: colorEstadoCuota(f.estado).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Text(
                        f.estado.nombre,
                        style: tema.textTheme.labelSmall?.copyWith(
                          color: colorEstadoCuota(f.estado),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Cargar un crédito desde un PDF, Excel o foto: la IA lee los datos y se abren en el
/// formulario para revisarlos y corregirlos antes de guardar (nada se guarda solo).
Future<void> importarCreditoDesdeArchivo(
  BuildContext context,
  FinanzasStore store,
  TipoCredito tipo,
) async {
  if (store.claveGemini.isEmpty) {
    avisar(
      context,
      'Para leer documentos se usa el asistente con IA: pegá tu clave de Gemini en '
      'Configuración → Asistente con IA.',
    );
    return;
  }
  final x = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'PDF, Excel o foto',
        extensions: ['pdf', 'xlsx', 'xls', 'csv', 'png', 'jpg', 'jpeg', 'webp'],
      ),
    ],
  );
  if (x == null || !context.mounted) return;
  final bytes = await x.readAsBytes();
  final ext = x.name.toLowerCase().split('.').last;
  if (!context.mounted) return;
  abrirVentana<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const AlertDialog(
      content: Row(
        children: [
          SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 16),
          Expanded(child: Text('Leyendo el documento...')),
        ],
      ),
    ),
  );
  CreditoDetectado? detectado;
  String? error;
  try {
    if (ext == 'pdf' || ['png', 'jpg', 'jpeg', 'webp'].contains(ext)) {
      detectado = await leerCreditoConIA(
        apiKey: store.claveGemini,
        archivo: bytes,
        mime: switch (ext) {
          'pdf' => 'application/pdf',
          'png' => 'image/png',
          'webp' => 'image/webp',
          _ => 'image/jpeg',
        },
      );
    } else {
      final tabla = leerTabla(bytes, x.name);
      final texto = tabla.take(300).map((f) => f.join(' | ')).join('\n');
      detectado = await leerCreditoConIA(apiKey: store.claveGemini, texto: texto);
    }
  } on ErrorIA catch (e) {
    error = e.mensaje;
  } on FormatException catch (e) {
    error = e.message;
  }
  if (!context.mounted) return;
  Navigator.of(context).pop();
  if (detectado == null) {
    avisar(context, error ?? 'No se pudo leer el documento.');
    return;
  }
  await abrirFormulario<void>(
    context: context,
    builder: (_) => _CreditoDialog(store: store, tipo: tipo, detectado: detectado),
  );
}

// ───────────────────────────── Pagar y amortizar ─────────────────────────────

Future<void> dialogoPagarCuota(BuildContext context, FinanzasStore store, Credito c) =>
    abrirFormulario<void>(
      context: context,
      builder: (_) => _PagoCreditoDialog(store: store, credito: c, extra: false),
    );

Future<void> dialogoAmortizar(BuildContext context, FinanzasStore store, Credito c) =>
    abrirFormulario<void>(
      context: context,
      builder: (_) => _PagoCreditoDialog(store: store, credito: c, extra: true),
    );

class _PagoCreditoDialog extends StatefulWidget {
  const _PagoCreditoDialog({required this.store, required this.credito, required this.extra});

  final FinanzasStore store;
  final Credito credito;

  /// Amortización extraordinaria (todo a capital) en vez de cuota.
  final bool extra;

  @override
  State<_PagoCreditoDialog> createState() => _PagoCreditoDialogState();
}

class _PagoCreditoDialogState extends State<_PagoCreditoDialog> {
  final _form = GlobalKey<FormState>();
  late final _monto = TextEditingController(
    text: widget.extra ? '' : textoMonto(widget.credito.proximaCuotaMonto),
  );
  late DateTime _fecha = hoySinHora();
  String? _cuentaId;
  MetodoPago? _metodo;
  bool _reducirCuota = false;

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
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final monto = leerMonto(_monto.text)!;
    final c = widget.credito;
    if (widget.extra) {
      await widget.store.amortizarCredito(
        c.id,
        monto: monto,
        fecha: _fecha,
        reducirCuota: _reducirCuota,
        cuentaId: _cuentaId,
        metodo: _metodo,
      );
    } else {
      await widget.store.pagarCuota(
        c.id,
        monto: monto,
        fecha: _fecha,
        cuentaId: _cuentaId,
        metodo: _metodo,
      );
    }
    if (!mounted) return;
    Navigator.pop(context);
    avisar(context, '${c.nombre}: gasto registrado en Movimientos');
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.credito;
    final tema = Theme.of(context);
    final monto = leerMonto(_monto.text) ?? 0;
    final gris = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final String vista;
    if (widget.extra) {
      final capital = monto > c.saldo ? c.saldo : monto;
      final nuevoSaldo = c.saldo - capital;
      final restantes = c.cuotasRestantes;
      final despues = c.copiar(
        pagos: [
          ...c.pagos,
          PagoCredito(id: '', fecha: _fecha, capital: capital, interes: 0, extra: true),
        ],
      );
      final conCuota = _reducirCuota
          ? despues.copiar(cuota: Credito.calcularCuota(nuevoSaldo, c.tasaAnual, restantes))
          : despues;
      vista = nuevoSaldo < 0.01
          ? 'Con esto cancelás el crédito.'
          : 'Saldo nuevo ${dinero(nuevoSaldo)} · ${_reducirCuota ? 'cuota ${dinero(conCuota.cuota)} por $restantes meses' : 'terminás en ${conCuota.cuotasRestantes} cuotas en vez de $restantes'}'
                ' · ahorrás ${dinero(c.interesPendiente - conCuota.interesPendiente)} en intereses';
    } else {
      final r = c.repartirCuota(monto);
      vista = 'Interés ${dinero(r.interes)} · capital ${dinero(r.capital)}';
    }
    return DialogoFormulario(
      titulo: widget.extra ? 'Amortizar ${c.nombre}' : 'Pagar cuota de ${c.nombre}',
      child: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.extra
                  ? 'Un abono extra va todo a capital (baja la deuda). Saldo actual ${dinero(c.saldo)}.'
                  : 'Cuota ${c.cuotaActual} de ${c.plazoMeses}'
                        '${c.pagadoEnCuota(c.cuotaActual) > 0 ? ' (ya abonaste ${dinero(c.pagadoEnCuota(c.cuotaActual))})' : ''}. '
                        'Si pagás menos, queda como pago parcial. Se registra como gasto en '
                        '"${c.categoria}".',
            ),
            const SizedBox(height: 16),
            CampoMonto(
              controller: _monto,
              etiqueta: widget.extra ? 'Monto a amortizar' : 'Monto de la cuota',
              autofocus: true,
              maximo: widget.extra ? c.saldo : null,
              onSubmitted: _guardar,
            ),
            const SizedBox(height: 6),
            Text(vista, style: gris),
            if (widget.extra) ...[
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Menos cuotas')),
                  ButtonSegment(value: true, label: Text('Cuota más baja')),
                ],
                selected: {_reducirCuota},
                onSelectionChanged: (s) => setState(() => _reducirCuota = s.first),
              ),
            ],
            const SizedBox(height: 16),
            CamposCuentaMetodo(
              store: widget.store,
              cuentaId: _cuentaId,
              metodo: _metodo,
              etiquetaCuenta: 'Salió de',
              onCuenta: (v) => setState(() => _cuentaId = v),
              onMetodo: (v) => setState(() => _metodo = v),
            ),
            const SizedBox(height: 16),
            CampoFecha(
              etiqueta: 'Fecha de pago',
              fecha: _fecha,
              onCambio: (f) => setState(() => _fecha = f),
            ),
            BotonesFormulario(
              textoGuardar: widget.extra ? 'Amortizar' : 'Pagar',
              onGuardar: _guardar,
              onCancelar: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Crear / editar ─────────────────────────────

class _CreditoDialog extends StatefulWidget {
  const _CreditoDialog({required this.store, required this.tipo, this.existente, this.detectado});

  final TipoCredito tipo;

  /// Datos leídos de un PDF/Excel para revisar antes de guardar.
  final CreditoDetectado? detectado;

  final FinanzasStore store;
  final Credito? existente;

  @override
  State<_CreditoDialog> createState() => _CreditoDialogState();
}

class _CreditoDialogState extends State<_CreditoDialog> {
  final _form = GlobalKey<FormState>();
  late final Credito? e = widget.existente;
  late final CreditoDetectado? d = widget.detectado;
  late final TipoCredito _tipo =
      e?.tipo ?? (d?.tipo == 'cuotas' ? TipoCredito.cuotas : widget.tipo);
  late final _nombre = TextEditingController(
    text:
        e?.nombre ??
        [if (d?.producto != null) d!.producto!, if (d?.entidad != null) d!.entidad!].join(' · '),
  );
  late final _entidad = TextEditingController(text: e?.entidad ?? d?.entidad ?? '');
  late final _numero = TextEditingController(text: e?.numero ?? d?.numero ?? '');
  late final _producto = TextEditingController(text: e?.producto ?? d?.producto ?? '');
  late final _valorBien = TextEditingController(text: textoMonto(e?.valorBien ?? d?.valorBien));
  late final _monto = TextEditingController(text: textoMonto(e?.monto ?? d?.montoFinanciado));
  late final _tasa = TextEditingController(text: textoMonto(e?.tasaAnual ?? d?.tasaAnual));
  late final _plazo = TextEditingController(
    text: e != null ? '${e!.plazoMeses}' : (d?.plazoMeses == null ? '' : '${d!.plazoMeses}'),
  );
  late final _cuota = TextEditingController(text: textoMonto(e?.cuota ?? d?.cuota));
  late final _seguro = TextEditingController(
    text: textoMonto(e?.seguroMensual ?? d?.seguroMensual),
  );
  late final _previas = TextEditingController();
  late final _nota = TextEditingController(text: e?.nota ?? d?.nota ?? '');
  late DateTime _primerPago = e?.primerPago ?? d?.primerPago ?? _mesSiguiente();
  late String _categoria = e?.categoria ?? 'Deudas';
  late bool _enDolares = (e?.moneda ?? d?.moneda) == 'USD';

  /// Mientras no se escriba la cuota a mano, se calcula sola (si vino del documento, no).
  late bool _cuotaAutomatica = e == null && d?.cuota == null;

  static DateTime _mesSiguiente() {
    final h = hoySinHora();
    return DateTime(h.year, h.month + 1, h.day > 28 ? 28 : h.day);
  }

  @override
  void dispose() {
    for (final c in [
      _nombre,
      _entidad,
      _numero,
      _producto,
      _valorBien,
      _monto,
      _tasa,
      _plazo,
      _cuota,
      _seguro,
      _previas,
      _nota,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double? get _cuotaCalculada {
    final monto = leerMonto(_monto.text);
    final plazo = int.tryParse(_plazo.text);
    if (monto == null || plazo == null || plazo <= 0) return null;
    final tasa = _tipo == TipoCredito.cuotas && _tasa.text.isEmpty
        ? 0.0
        : leerMonto(_tasa.text) ?? 0;
    return Credito.calcularCuota(monto, tasa, plazo) + (leerMonto(_seguro.text) ?? 0);
  }

  /// Última cuota calculada que se puso en el campo (para saber si se escribió otra a mano).
  late String _ultimaCalculada = _cuota.text;

  void _recalcular() {
    if (_cuotaAutomatica && _cuota.text != _ultimaCalculada) _cuotaAutomatica = false;
    if (!_cuotaAutomatica) return;
    final c = _cuotaCalculada;
    _cuota.text = c == null ? '' : montoEditable(double.parse(c.toStringAsFixed(2)));
    _ultimaCalculada = _cuota.text;
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final credito = Credito(
      id: e?.id ?? nuevoId(),
      nombre: _nombre.text.trim(),
      tipo: _tipo,
      monto: leerMonto(_monto.text)!,
      tasaAnual: leerMonto(_tasa.text) ?? 0,
      plazoMeses: int.parse(_plazo.text),
      primerPago: _primerPago,
      cuota: leerMonto(_cuota.text)!,
      entidad: _entidad.text.trim(),
      categoria: _categoria,
      nota: _nota.text.trim(),
      numero: _numero.text.trim(),
      producto: _producto.text.trim(),
      moneda: _enDolares ? 'USD' : null,
      valorBien: leerMonto(_valorBien.text),
      seguroMensual: leerMonto(_seguro.text) ?? 0,
    );
    await widget.store.guardarCredito(credito, cuotasPrevias: int.tryParse(_previas.text) ?? 0);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final categorias = {...widget.store.categorias(TipoMovimiento.egreso), _categoria}.toList();
    final calculada = _cuotaCalculada;
    final esCuotas = _tipo == TipoCredito.cuotas;
    return DialogoFormulario(
      titulo: esCuotas
          ? (e == null ? 'Nueva compra a cuotas' : 'Editar compra a cuotas')
          : (e == null ? 'Nuevo crédito' : 'Editar crédito'),
      child: Form(
        key: _form,
        onChanged: () => setState(_recalcular),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (d != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tema.colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                  'Datos leídos del documento: revisalos y corregí lo que haga falta antes de '
                  'guardar. Lo que no venía en el archivo quedó vacío.',
                ),
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _nombre,
              autofocus: true,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: InputDecoration(
                labelText: 'Nombre',
                hintText: esCuotas ? 'Ej: Refrigeradora a 12 meses' : 'Ej: Préstamo del carro',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Poné un nombre' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _entidad,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: InputDecoration(
                labelText: esCuotas ? 'Tienda o tarjeta (opcional)' : 'Banco (opcional)',
                hintText: esCuotas ? 'Ej: Gollo, Tarjeta BAC' : 'Ej: BCR, BN, Coopenae',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _numero,
                    decoration: const InputDecoration(
                      labelText: 'N.º de Crédito o Cotización (Opcional)',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _producto,
                    spellCheckConfiguration: ortografia(),
                    textCapitalization: TextCapitalization.sentences,
                    contextMenuBuilder: menuConCorrecciones,
                    decoration: const InputDecoration(labelText: 'Vehículo o Producto (Opcional)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Colones (₡)')),
                ButtonSegment(value: true, label: Text('Dólares (\$)')),
              ],
              selected: {_enDolares},
              onSelectionChanged: (s) => setState(() => _enDolares = s.first),
            ),
            const SizedBox(height: 16),
            CampoMonto(
              controller: _valorBien,
              etiqueta: 'Valor del bien (opcional)',
              opcional: true,
              moneda: _enDolares ? Moneda.dolares : Moneda.colones,
            ),
            const SizedBox(height: 16),
            CampoMonto(
              controller: _monto,
              etiqueta: esCuotas ? 'Precio de la compra' : 'Monto financiado',
              moneda: _enDolares ? Moneda.dolares : Moneda.colones,
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _tasa,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: const [FormateadorMiles()],
                    decoration: InputDecoration(
                      labelText: 'Tasa Anual %',
                      hintText: esCuotas ? '0 = sin intereses' : 'Ej: 12.5',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _plazo,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Plazo (Meses)'),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return n == null || n <= 0 ? 'Meses' : null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            CampoMonto(
              controller: _seguro,
              etiqueta: 'Seguros y cargos mensuales (opcional)',
              opcional: true,
              moneda: _enDolares ? Moneda.dolares : Moneda.colones,
            ),
            const SizedBox(height: 16),
            CampoMonto(
              controller: _cuota,
              etiqueta: 'Cuota mensual',
              moneda: _enDolares ? Moneda.dolares : Moneda.colones,
              ayuda: calculada == null || _cuotaAutomatica
                  ? null
                  : 'Calculada: ${dinero(calculada)}',
            ),
            if (!_cuotaAutomatica && calculada != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() {
                    _cuotaAutomatica = true;
                    _ultimaCalculada = _cuota.text;
                    _recalcular();
                  }),
                  child: const Text('Usar la calculada'),
                ),
              ),
            const SizedBox(height: 16),
            CampoFecha(
              etiqueta: 'Primera cuota',
              fecha: _primerPago,
              onCambio: (f) => setState(() => _primerPago = f),
            ),
            if (e == null) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _previas,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Cuotas Ya Pagadas (Opcional)'),
                validator: (v) {
                  if ((v ?? '').isEmpty) return null;
                  final n = int.tryParse(v!);
                  final plazo = int.tryParse(_plazo.text) ?? 0;
                  return n == null || n < 0 || n > plazo ? 'Entre 0 y el plazo' : null;
                },
              ),
            ],
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _categoria,
              decoration: const InputDecoration(labelText: 'Categoría del Gasto al Pagar'),
              items: [for (final c in categorias) DropdownMenuItem(value: c, child: Text(c))],
              onChanged: (v) => setState(() => _categoria = v!),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nota,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: const InputDecoration(labelText: 'Nota (Opcional)'),
            ),
            if (e != null && e!.pagos.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Los pagos ya hechos se conservan.', style: tema.textTheme.bodySmall),
            ],
            BotonesFormulario(onGuardar: _guardar, onCancelar: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

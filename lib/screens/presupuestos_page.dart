import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../cashew/ventanas.dart';
import '../data/finanzas_store.dart';
import '../models/movimiento.dart';
import '../models/pago_cobro.dart';
import '../models/presupuesto.dart';
import '../util/colores.dart';
import '../util/formato.dart';
import '../util/ortografia.dart';
import '../util/texto.dart';
import '../widgets/campos.dart';
import '../widgets/encabezado_pagina.dart';
import '../widgets/retenido.dart';
import '../widgets/tarjeta_dato.dart';
import 'ahorros_page.dart' show colorAhorro;
import '../widgets/boton_mas.dart';
import '../widgets/tarjeta.dart';
import '../widgets/reparto.dart';

const colorAlerta = Color(0xFFD97706);

/// Presupuesto en una sola pantalla (como el diseño "Mi presupuesto"): arriba el disponible del
/// mes con la barra que reparte el ingreso, abajo los egresos fijos por categoría con sus
/// conceptos y al costado ingresos, ahorros y gastado vs. presupuesto. La vista "Año" mantiene la
/// tabla anual de gastos, ingresos o ahorros.
class PresupuestosPage extends StatelessWidget {
  const PresupuestosPage({super.key, required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    return ConBotonMas(
      tooltip: 'Nuevo presupuesto',
      onPressed: () => abrirFormulario<void>(
        context: context,
        builder: (_) => _LineaDialog(store: store, tipo: TipoPresupuesto.gasto),
      ),
      child: Column(
        children: [
          EncabezadoPagina(titulo: 'Presupuestos', store: store),
          Expanded(child: _VistaPresupuesto(store: store)),
        ],
      ),
    );
  }
}

/// Nombre para mostrar de una categoría o subcuenta ("Principal › Subcuenta").
String etiquetaPresupuesto(FinanzasStore store, TipoPresupuesto tipo, String clave) {
  if (tipo != TipoPresupuesto.ahorro) return clave;
  final c = store.cuenta(clave);
  if (c == null) return 'Subcuenta eliminada';
  final g = store.grupo(c.grupoId);
  return g == null ? c.nombre : '${g.nombre} › ${c.nombre}';
}

/// "Internet" o la categoría si la línea no tiene nombre propio.
String nombreLinea(FinanzasStore store, LineaPresupuesto l) => l.nombre.isNotEmpty
    ? l.nombre
    : etiquetaPresupuesto(store, TipoPresupuesto.values.byName(l.tipo), l.clave);

/// "₡12,000 mensual" o "$2.99 trimestral".
String descripcionLinea(LineaPresupuesto l) {
  final moneda = Moneda.desdeCodigo(l.moneda);
  final monto = moneda == null ? dinero(l.monto) : dineroEn(l.monto, moneda);
  return '$monto ${l.periodicidad.nombre.toLowerCase()}';
}

final _formatoCorto = DateFormat('MMM', 'es');

String _mesCorto(int mes) {
  final t = _formatoCorto.format(DateTime(2000, mes)).replaceAll('.', '');
  return t[0].toUpperCase() + t.substring(1);
}

class _VistaPresupuesto extends StatefulWidget {
  const _VistaPresupuesto({required this.store});

  final FinanzasStore store;

  @override
  State<_VistaPresupuesto> createState() => _VistaPresupuestoState();
}

class _VistaPresupuestoState extends State<_VistaPresupuesto> {
  bool _anual = false;
  TipoPresupuesto _tipoAnual = TipoPresupuesto.gasto;
  late int _anio = widget.store.mes.year;

  @override
  Widget build(BuildContext context) {
    final selector = Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Mes'), icon: Icon(Icons.calendar_view_month)),
            ButtonSegment(value: true, label: Text('Año'), icon: Icon(Icons.calendar_month)),
          ],
          selected: {_anual},
          onSelectionChanged: (s) => setState(() => _anual = s.first),
        ),
        if (_anual) ...[
          SegmentedButton<TipoPresupuesto>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: TipoPresupuesto.gasto, label: Text('Gastos')),
              ButtonSegment(value: TipoPresupuesto.ingreso, label: Text('Ingresos')),
              ButtonSegment(value: TipoPresupuesto.ahorro, label: Text('Ahorros')),
            ],
            selected: {_tipoAnual},
            onSelectionChanged: (s) => setState(() => _tipoAnual = s.first),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Año anterior',
                onPressed: () => setState(() => _anio--),
                icon: const Icon(Icons.chevron_left),
              ),
              Text('$_anio', style: Theme.of(context).textTheme.titleMedium),
              IconButton(
                tooltip: 'Año siguiente',
                onPressed: () => setState(() => _anio++),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      ],
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
      children: [
        selector,
        const SizedBox(height: 16),
        if (_anual)
          _VistaAnual(store: widget.store, tipo: _tipoAnual, anio: _anio)
        else
          _VistaMes(store: widget.store),
      ],
    );
  }
}

// ───────────────────────────── Vista del mes ─────────────────────────────

class _VistaMes extends StatelessWidget {
  const _VistaMes({required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    const tipo = TipoPresupuesto.gasto;
    final plan = store.presupuestos(tipo);
    final lineas = store.lineas(tipo);
    // En el orden de las categorías (el mismo de los colores); las que no están, al final.
    final claves = plan.keys.toList()
      ..sort((a, b) => _posCategoria(store, a).compareTo(_posCategoria(store, b)));

    // Lo que hubo en el mes sin presupuesto asignado.
    final sinPlan = <(String, double)>[
      for (final e in store.porCategoria(TipoMovimiento.egreso))
        if (!plan.containsKey(e.key)) (e.key, e.value),
    ];

    final lista = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Egresos Fijos',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        if (claves.isEmpty)
          const Vacio(
            icono: Icons.donut_small_outlined,
            titulo: 'Sin egresos fijos',
            detalle:
                'Agregá tus gastos fijos (ej. Internet ₡15,000 mensual) con "Nuevo presupuesto".',
          )
        else
          for (final clave in claves)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _TarjetaClave(
                store: store,
                tipo: tipo,
                clave: clave,
                plan: plan[clave]!,
                real: store.realPresupuesto(tipo, clave),
                lineas: lineas.where((l) => l.clave == clave).toList(),
              ),
            ),
        const SizedBox(height: 8),
        _NuevaCategoria(store: store),
        if (sinPlan.isNotEmpty) ...[
          const SizedBox(height: 16),
          const TituloSeccion('Gastos sin presupuesto este mes'),
          Tarjeta(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (clave, monto) in sinPlan)
                  ListTile(
                    title: Text('$clave · ${dinero(monto)}'),
                    trailing: TextButton(
                      onPressed: () => abrirFormulario<void>(
                        context: context,
                        builder: (_) => _LineaDialog(store: store, tipo: tipo, clave: clave),
                      ),
                      child: const Text('Presupuestar'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
    final costado = _CostadoPresupuesto(store: store);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HeroePresupuesto(store: store),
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

/// "Nueva categoría" del diseño: crea la categoría de gasto y abre su primer concepto.
class _NuevaCategoria extends StatefulWidget {
  const _NuevaCategoria({required this.store});

  final FinanzasStore store;

  @override
  State<_NuevaCategoria> createState() => _NuevaCategoriaState();
}

class _NuevaCategoriaState extends State<_NuevaCategoria> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _agregar() async {
    final store = widget.store;
    final texto = _ctrl.text.trim();
    if (texto.isEmpty) return;
    final existente = store
        .categorias(TipoMovimiento.egreso)
        .where((c) => c.toLowerCase() == texto.toLowerCase())
        .firstOrNull;
    final nombre = existente ?? enTitulo(texto);
    if (existente == null) await store.agregarCategoria(TipoMovimiento.egreso, nombre);
    _ctrl.clear();
    if (!mounted) return;
    await abrirFormulario<void>(
      context: context,
      builder: (_) => _LineaDialog(store: store, tipo: TipoPresupuesto.gasto, clave: nombre),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: TextField(
            controller: _ctrl,
            spellCheckConfiguration: ortografia(),
            contextMenuBuilder: menuConCorrecciones,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Nueva Categoría'),
            onSubmitted: (_) => _agregar(),
          ),
        ),
        FilledButton.tonalIcon(
          onPressed: _agregar,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Agregar Categoría'),
        ),
      ],
    );
  }
}

int _posCategoria(FinanzasStore store, String c) {
  final orden = store.categorias(TipoMovimiento.egreso);
  final i = orden.indexOf(c);
  return i < 0 ? orden.length : i;
}

/// Encabezado del diseño: disponible del mes (o por quincena) = ingresos − gastos fijos −
/// ahorro presupuestados, con la barra que reparte el ingreso por categoría.
class _HeroePresupuesto extends StatefulWidget {
  const _HeroePresupuesto({required this.store});

  final FinanzasStore store;

  @override
  State<_HeroePresupuesto> createState() => _HeroePresupuestoState();
}

class _HeroePresupuestoState extends State<_HeroePresupuesto> {
  bool _quincenal = false;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final ingresos = store.totalPresupuesto(TipoPresupuesto.ingreso).plan;
    final gastos = store.totalPresupuesto(TipoPresupuesto.gasto);
    final ahorro = store.totalPresupuesto(TipoPresupuesto.ahorro).plan;
    final disponible = ingresos - gastos.plan - ahorro;
    final k = _quincenal ? 0.5 : 1.0;
    final porCategoria = store.presupuestos(TipoPresupuesto.gasto).entries.toList()
      ..sort((a, b) => _posCategoria(store, a.key).compareTo(_posCategoria(store, b.key)));
    return HeroeReparto(
      store: store,
      titulo: _quincenal ? 'Disponible por Quincena' : 'Disponible del Mes',
      monto: disponible * k,
      negativo: disponible < 0,
      factor: k,
      accion: SelectorPeriodo(
        quincenal: _quincenal,
        onCambio: (v) => setState(() => _quincenal = v),
      ),
      segmentos: [
        for (final e in porCategoria)
          SegmentoReparto(e.key, e.value, color: colorDeCategoria(store, e.key)),
        SegmentoReparto('Ahorro', ahorro, color: Colors.white),
        if (disponible > 0) SegmentoReparto('Disponible', disponible, libre: true),
        if (disponible < 0) SegmentoReparto('Faltante', -disponible),
      ],
      cifras: [
        ('Ingresos', ingresos * k),
        ('Egresos Fijos', gastos.plan * k),
        ('Ahorro', ahorro * k),
        ('Gastado Real', gastos.real),
      ],
    );
  }
}

/// Costado del diseño: gastado vs. presupuesto por categoría, ingresos y ahorros del mes.
class _CostadoPresupuesto extends StatelessWidget {
  const _CostadoPresupuesto({required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    final plan =
        store.presupuestos(TipoPresupuesto.gasto).entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => _posCategoria(store, a.key).compareTo(_posCategoria(store, b.key)));
    final total = store.totalPresupuesto(TipoPresupuesto.gasto);
    final queda = total.plan - total.real;
    Widget lineas(TipoPresupuesto t) => Column(
      children: [
        for (final l in store.lineas(t))
          if (store.planLinea(l, store.mes) > 0)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => abrirFormulario<void>(
                context: context,
                builder: (_) => _LineaDialog(store: store, tipo: t, existente: l),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(child: Text(nombreLinea(store, l))),
                    const SizedBox(width: 8),
                    Text(dinero(store.planLinea(l, store.mes))),
                  ],
                ),
              ),
            ),
      ],
    );
    Widget agregar(TipoPresupuesto t, String texto) => Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () => abrirFormulario<void>(
          context: context,
          builder: (_) => _LineaDialog(store: store, tipo: t),
        ),
        icon: const Icon(Icons.add, size: 18),
        label: Text(texto),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CajaResumen(
          titulo: 'Ingresos',
          total: ('Total', dinero(store.totalPresupuesto(TipoPresupuesto.ingreso).plan)),
          children: [
            lineas(TipoPresupuesto.ingreso),
            agregar(TipoPresupuesto.ingreso, 'Agregar Ingreso'),
          ],
        ),
        const SizedBox(height: 16),
        CajaResumen(
          titulo: 'Ahorros',
          total: ('Total', dinero(store.totalPresupuesto(TipoPresupuesto.ahorro).plan)),
          children: [
            lineas(TipoPresupuesto.ahorro),
            agregar(TipoPresupuesto.ahorro, 'Agregar Ahorro'),
          ],
        ),
        const SizedBox(height: 16),
        CajaResumen(
          titulo: 'Gastado vs Presupuesto',
          total: (queda >= 0 ? 'Te Queda por Gastar' : 'Te Pasaste por', dinero(queda.abs())),
          children: [
            for (final e in plan)
              FilaAvance(
                store: store,
                nombre: e.key,
                real: store.realPresupuesto(TipoPresupuesto.gasto, e.key),
                plan: e.value,
                color: colorDeCategoria(store, e.key),
              ),
          ],
        ),
      ],
    );
  }
}

/// Una categoría (o subcuenta) con su avance del mes y sus líneas.
class _TarjetaClave extends StatelessWidget {
  const _TarjetaClave({
    required this.store,
    required this.tipo,
    required this.clave,
    required this.plan,
    required this.real,
    required this.lineas,
  });

  final FinanzasStore store;
  final TipoPresupuesto tipo;
  final String clave;
  final double plan;
  final double real;
  final List<LineaPresupuesto> lineas;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final avance = plan > 0 ? real / plan : (real > 0 ? 2.0 : 0.0);
    final restante = plan - real;
    final Color color;
    if (plan == 0) {
      color = tema.colorScheme.outline;
    } else if (tipo == TipoPresupuesto.gasto) {
      color = avance > 1
          ? colorEgreso
          : avance >= 0.8
          ? colorAlerta
          : colorIngreso;
    } else {
      // En ingresos y ahorro, llegar al 100% es lo bueno.
      color = avance >= 1
          ? colorIngreso
          : (tipo == TipoPresupuesto.ahorro ? colorAhorro : colorAlerta);
    }
    final cuenta = tipo == TipoPresupuesto.ahorro ? store.cuenta(clave) : null;

    return Tarjeta(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (tipo == TipoPresupuesto.gasto) ...[
                        Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: colorDeCategoria(store, clave),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Flexible(
                        child: Text(
                          etiquetaPresupuesto(store, tipo, clave),
                          style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  Text('${dinero(real)} de ${dinero(plan)}', style: tema.textTheme.bodyMedium),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: BarraProgreso(valor: avance, color: color, alto: 10),
            ),
            if (cuenta != null && restante > 0)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => dialogoMovRetenido(
                    context,
                    nombre: cuenta.nombre,
                    saldo: cuenta.saldo,
                    disponible: store.disponible,
                    accion: AccionRetenido.aportar,
                    onGuardar: (m) => store.agregarMovAhorro(cuenta.id, m),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Aportar'),
                ),
              ),
            const Divider(height: 16),
            if (tipo == TipoPresupuesto.gasto) ...[
              Builder(
                builder: (context) {
                  final reales = realPorLinea(store, clave, lineas);
                  final otros = reales[''] ?? 0;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _EncabezadoColumnas(),
                      for (final l in lineas)
                        _FilaLinea(store: store, linea: l, real: reales[l.id] ?? 0),
                      if (otros > 0) _FilaOtros(store: store, real: otros),
                    ],
                  );
                },
              ),
            ] else
              for (final l in lineas) _FilaLinea(store: store, linea: l),
            if (tipo == TipoPresupuesto.gasto)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => abrirFormulario<void>(
                    context: context,
                    builder: (_) => _LineaDialog(store: store, tipo: tipo, clave: clave),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: Text('Agregar a $clave'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Lo real del mes de cada concepto de una categoría (id de línea → monto; '' = sin concepto).
/// Un movimiento va al concepto si es el pago mensual con ese nombre o si su descripción lo
/// menciona; si la categoría tiene un solo concepto, todo lo de la categoría es de ese concepto.
Map<String, double> realPorLinea(FinanzasStore store, String clave, List<LineaPresupuesto> lineas) {
  String norm(String t) => t.toLowerCase().trim();
  final porMov = <String, String>{};
  for (final p in store.pagosMensuales) {
    final id = p.pagos[PagoMensual.claveMes(store.mes)];
    if (id == null) continue;
    final l = lineas.where((l) => norm(l.nombre) == norm(p.concepto)).firstOrNull;
    if (l != null) porMov[id] = l.id;
  }
  final reales = <String, double>{};
  for (final m in store.delMesTipo(TipoMovimiento.egreso)) {
    if (m.categoria != clave) continue;
    var id = porMov[m.id];
    if (id == null) {
      final d = norm(m.descripcion);
      final l = lineas.where((l) {
        final n = norm(l.nombre);
        return n.isNotEmpty && d.isNotEmpty && (d.contains(n) || n.contains(d));
      }).firstOrNull;
      id = l?.id ?? (lineas.length == 1 ? lineas.single.id : '');
    }
    reales[id] = (reales[id] ?? 0) + m.monto;
  }
  return reales;
}

const _anchoColumna = 118.0;

/// Si caben las columnas "Presupuesto" y "Real" al lado del concepto.
bool _conColumnas(BuildContext context, BoxConstraints c) => c.maxWidth >= 460;

class _EncabezadoColumnas extends StatelessWidget {
  const _EncabezadoColumnas();

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme.labelMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return LayoutBuilder(
      builder: (context, c) => !_conColumnas(context, c)
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Expanded(child: Text('Concepto', style: estilo)),
                  SizedBox(
                    width: _anchoColumna,
                    child: Text('Presupuesto', textAlign: TextAlign.right, style: estilo),
                  ),
                  SizedBox(
                    width: _anchoColumna,
                    child: Text('Real', textAlign: TextAlign.right, style: estilo),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
    );
  }
}

/// Lo gastado en la categoría que no corresponde a ningún concepto.
class _FilaOtros extends StatelessWidget {
  const _FilaOtros({required this.store, required this.real});

  final FinanzasStore store;
  final double real;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return LayoutBuilder(
      builder: (context, c) {
        final columnas = _conColumnas(context, c);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Icon(Icons.more_horiz, size: 16, color: tema.colorScheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(child: Text('Otros Gastos', style: tema.textTheme.bodyMedium)),
              if (columnas) const SizedBox(width: _anchoColumna),
              SizedBox(
                width: _anchoColumna,
                child: Text(
                  columnas ? dinero(real) : 'Real ${dinero(real)}',
                  textAlign: TextAlign.right,
                  style: tema.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
        );
      },
    );
  }
}

class _FilaLinea extends StatelessWidget {
  const _FilaLinea({required this.store, required this.linea, this.real});

  final FinanzasStore store;
  final LineaPresupuesto linea;

  /// Lo real del mes de este concepto (solo en gastos).
  final double? real;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final l = linea;
    final esteMes = store.planLinea(l, store.mes);
    final ajustado = l.ajustadoEn(store.mes);
    final textoPlan = Text(
      esteMes == 0 ? 'no toca' : dinero(esteMes),
      textAlign: TextAlign.right,
      style: tema.textTheme.bodyMedium?.copyWith(
        fontWeight: ajustado ? FontWeight.w700 : FontWeight.w500,
        color: ajustado ? tema.colorScheme.primary : null,
      ),
    );
    final r = real;
    final pasado = r != null && r > esteMes + 0.005;
    final estiloReal = tema.textTheme.bodyMedium?.copyWith(
      color: pasado ? coralReparto : tema.colorScheme.onSurfaceVariant,
      fontWeight: pasado ? FontWeight.w600 : null,
    );
    return LayoutBuilder(
      builder: (context, c) {
        final columnas = r != null && _conColumnas(context, c);
        final columnasMonto = <Widget>[
          if (r == null)
            textoPlan
          else if (columnas) ...[
            SizedBox(width: _anchoColumna, child: textoPlan),
            SizedBox(
              width: _anchoColumna,
              child: Text(dinero(r), textAlign: TextAlign.right, style: estiloReal),
            ),
          ] else
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                textoPlan,
                Text('Real ${dinero(r)}', textAlign: TextAlign.right, style: estiloReal),
              ],
            ),
        ];
        return _filaConMenu(context, tema, l, columnasMonto);
      },
    );
  }

  Widget _filaConMenu(
    BuildContext context,
    ThemeData tema,
    LineaPresupuesto l,
    List<Widget> columnasMonto,
  ) {
    return Row(
      children: [
        Icon(Icons.repeat, size: 16, color: tema.colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [TextSpan(text: '${nombreLinea(store, l)} · ${l.periodicidad.nombre}')],
            ),
            style: tema.textTheme.bodyMedium,
          ),
        ),
        ...columnasMonto,
        PopupMenuButton<String>(
          tooltip: 'Opciones',
          onSelected: (v) async {
            switch (v) {
              case 'editar':
                await abrirFormulario<void>(
                  context: context,
                  builder: (_) => _LineaDialog(
                    store: store,
                    tipo: TipoPresupuesto.values.byName(l.tipo),
                    existente: l,
                  ),
                );
              case 'mes':
                await dialogoAjusteMes(context, store, l, store.mes);
              case 'eliminar':
                if (await confirmar(
                  context,
                  titulo: 'Eliminar Presupuesto',
                  mensaje: '¿Eliminar "${nombreLinea(store, l)}" de todos los meses?',
                )) {
                  await store.eliminarLinea(l.id);
                }
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'editar', child: Text('Editar')),
            PopupMenuItem(
              value: 'mes',
              child: Text('Ajustar solo ${nombreMes(store.mes).toLowerCase()}'),
            ),
            const PopupMenuItem(value: 'eliminar', child: Text('Eliminar')),
          ],
        ),
      ],
    );
  }
}

/// Cambiar el monto de una línea solo para un mes (o volver al monto normal).
Future<void> dialogoAjusteMes(
  BuildContext context,
  FinanzasStore store,
  LineaPresupuesto l,
  DateTime mes,
) {
  final moneda = Moneda.desdeCodigo(l.moneda);
  final ctrl = TextEditingController(text: montoEditable(l.enMes(mes)));
  return abrirFormulario<void>(
    context: context,
    builder: (ctx) => DialogoFormulario(
      titulo: '${nombreLinea(store, l)} · ${nombreMes(mes).toLowerCase()}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Normalmente: ${descripcionLinea(l)}'
            '${l.calculadoEn(mes) == 0 ? ' (este mes no le toca)' : ' → ${moneda == null ? dinero(l.calculadoEn(mes)) : dineroEn(l.calculadoEn(mes), moneda)} este mes'}. '
            'Poné otro monto solo para este mes (0 = este mes no).',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: const [FormateadorMiles()],
            decoration: InputDecoration(
              labelText: 'Monto para Este Mes',
              prefixText: '${(moneda ?? monedaActual).simbolo} ',
            ),
          ),
          Row(
            children: [
              if (l.ajustadoEn(mes))
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: TextButton(
                    onPressed: () async {
                      await store.ajustarLineaMes(l.id, mes, null);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Volver al monto normal'),
                  ),
                ),
              Expanded(
                child: BotonesFormulario(
                  onCancelar: () => Navigator.pop(ctx),
                  onGuardar: () async {
                    await store.ajustarLineaMes(l.id, mes, leerMonto(ctrl.text) ?? 0);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  ).whenComplete(ctrl.dispose);
}

// ───────────────────────────── Vista anual ─────────────────────────────

/// Tabla del año: cada línea por mes (tocar una celda la ajusta para ese mes), total por
/// categoría y totales por mes, más lo real de cada mes.
class _VistaAnual extends StatelessWidget {
  const _VistaAnual({required this.store, required this.tipo, required this.anio});

  final FinanzasStore store;
  final TipoPresupuesto tipo;
  final int anio;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final lineas = store.lineas(tipo)
      ..sort((a, b) {
        final c = etiquetaPresupuesto(
          store,
          tipo,
          a.clave,
        ).compareTo(etiquetaPresupuesto(store, tipo, b.clave));
        return c != 0 ? c : nombreLinea(store, a).compareTo(nombreLinea(store, b));
      });
    final meses = [for (var m = 1; m <= 12; m++) DateTime(anio, m)];
    final planMes = [
      for (final m in meses) lineas.fold<double>(0, (s, l) => s + store.planLinea(l, m)),
    ];
    final claves = {for (final l in lineas) l.clave}.toList();
    final realMes = [
      for (final m in meses)
        claves.fold<double>(0, (s, k) => s + store.realPresupuestoEn(tipo, k, m)),
    ];
    final totalAnual = planMes.fold<double>(0, (s, v) => s + v);
    final hoy = DateTime.now();
    final mesesTranscurridos = anio < hoy.year ? 12 : (anio == hoy.year ? hoy.month : 0);
    final planHastaHoy = planMes.take(mesesTranscurridos).fold<double>(0, (s, v) => s + v);
    final realHastaHoy = realMes.take(mesesTranscurridos).fold<double>(0, (s, v) => s + v);

    if (lineas.isEmpty) {
      return const Vacio(
        icono: Icons.calendar_month,
        titulo: 'Sin Presupuestos',
        detalle: 'Agregá líneas con "Nuevo presupuesto" para ver tu año completo.',
      );
    }

    const anchoNombre = 190.0;
    const anchoCelda = 92.0;
    Widget celda(
      String texto, {
      bool negrita = false,
      Color? color,
      Color? fondo,
      VoidCallback? onTap,
      double ancho = anchoCelda,
      TextAlign alinear = TextAlign.right,
    }) => InkWell(
      onTap: onTap,
      child: Container(
        width: ancho,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        color: fondo,
        child: Text(
          texto,
          textAlign: alinear,
          style: tema.textTheme.bodySmall?.copyWith(
            fontWeight: negrita ? FontWeight.w700 : null,
            color: color,
          ),
        ),
      ),
    );
    String corto(double v) => v == 0 ? '—' : dinero(v).replaceAll(RegExp(r'\.00$'), '');

    final filas = <Widget>[
      Row(
        children: [
          celda('Concepto', negrita: true, ancho: anchoNombre, alinear: TextAlign.left),
          for (var m = 1; m <= 12; m++) celda(_mesCorto(m), negrita: true),
          celda('Total', negrita: true),
        ],
      ),
      const Divider(height: 1),
    ];
    for (final clave in claves) {
      final deClave = lineas.where((l) => l.clave == clave).toList();
      if (deClave.length > 1 || deClave.single.nombre.isNotEmpty) {
        final sub = [
          for (final m in meses) deClave.fold<double>(0, (s, l) => s + store.planLinea(l, m)),
        ];
        filas.add(
          Row(
            children: [
              celda(
                etiquetaPresupuesto(store, tipo, clave),
                negrita: true,
                ancho: anchoNombre,
                alinear: TextAlign.left,
                fondo: cs.surfaceContainerLow,
              ),
              for (final v in sub) celda(corto(v), negrita: true, fondo: cs.surfaceContainerLow),
              celda(
                corto(sub.fold(0, (s, v) => s + v)),
                negrita: true,
                fondo: cs.surfaceContainerLow,
              ),
            ],
          ),
        );
      }
      for (final l in deClave) {
        final valores = [for (final m in meses) store.planLinea(l, m)];
        filas.add(
          Row(
            children: [
              celda(
                '${deClave.length > 1 || l.nombre.isNotEmpty ? '   ' : ''}${nombreLinea(store, l)}',
                ancho: anchoNombre,
                alinear: TextAlign.left,
                onTap: () => abrirFormulario<void>(
                  context: context,
                  builder: (_) => _LineaDialog(store: store, tipo: tipo, existente: l),
                ),
              ),
              for (var i = 0; i < 12; i++)
                celda(
                  corto(valores[i]),
                  negrita: l.ajustadoEn(meses[i]),
                  color: l.ajustadoEn(meses[i]) ? cs.primary : null,
                  onTap: () => dialogoAjusteMes(context, store, l, meses[i]),
                ),
              celda(corto(valores.fold(0, (s, v) => s + v))),
            ],
          ),
        );
      }
    }
    filas.addAll([
      const Divider(height: 1),
      Row(
        children: [
          celda('Total presupuestado', negrita: true, ancho: anchoNombre, alinear: TextAlign.left),
          for (final v in planMes) celda(corto(v), negrita: true),
          celda(corto(totalAnual), negrita: true, color: cs.primary),
        ],
      ),
      Row(
        children: [
          celda(
            switch (tipo) {
              TipoPresupuesto.gasto => 'Gastado real',
              TipoPresupuesto.ingreso => 'Recibido real',
              TipoPresupuesto.ahorro => 'Aportado real',
            },
            ancho: anchoNombre,
            alinear: TextAlign.left,
            color: cs.onSurfaceVariant,
          ),
          for (final v in realMes) celda(corto(v), color: cs.onSurfaceVariant),
          celda(corto(realMes.fold(0, (s, v) => s + v)), color: cs.onSurfaceVariant),
        ],
      ),
    ]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilaTarjetas(
          children: [
            TarjetaDato(
              titulo: 'Presupuesto $anio',
              valor: dinero(totalAnual),
              icono: Icons.calendar_month,
              color: cs.primary,
            ),
            TarjetaDato(
              titulo: 'Promedio por Mes',
              valor: dinero(totalAnual / 12),
              icono: Icons.functions,
              color: colorAhorro,
              detalle: 'Por quincena ${dinero(totalAnual / 24)}',
            ),
            TarjetaDato(
              titulo: mesesTranscurridos == 0 ? 'Real' : 'Real a la fecha',
              valor: dinero(realHastaHoy),
              icono: Icons.fact_check_outlined,
              color: tipo == TipoPresupuesto.gasto ? colorEgreso : colorIngreso,
              detalle: planHastaHoy > 0
                  ? '${(realHastaHoy / planHastaHoy * 100).round()}% de ${dinero(planHastaHoy)}'
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Tocá un mes para ajustar ese mes; tocá el nombre para editar la línea. '
          'Los meses ajustados se ven en azul.',
          style: tema.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        Tarjeta(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: filas),
          ),
        ),
      ],
    );
  }
}

// ───────────────────────────── Crear / editar una línea ─────────────────────────────

class _LineaDialog extends StatefulWidget {
  const _LineaDialog({required this.store, required this.tipo, this.clave, this.existente});

  final FinanzasStore store;
  final TipoPresupuesto tipo;
  final String? clave;
  final LineaPresupuesto? existente;

  @override
  State<_LineaDialog> createState() => _LineaDialogState();
}

class _LineaDialogState extends State<_LineaDialog> {
  final _form = GlobalKey<FormState>();
  late final _e = widget.existente;
  late String? _clave = _e?.clave ?? widget.clave ?? _opciones.firstOrNull;
  late final _nombre = TextEditingController(text: _e?.nombre ?? '');
  late final _monto = TextEditingController(text: textoMonto(_e?.monto));
  late Periodicidad _periodicidad = _e?.periodicidad ?? Periodicidad.mensual;
  late DateTime _inicio =
      _e?.inicio ??
      DateTime(widget.store.mes.year, widget.store.mes.month, DateTime.now().day.clamp(1, 28));
  late Moneda _moneda = Moneda.desdeCodigo(_e?.moneda) ?? monedaActual;

  FinanzasStore get store => widget.store;

  List<String> get _opciones => switch (widget.tipo) {
    TipoPresupuesto.gasto => store.categorias(TipoMovimiento.egreso),
    TipoPresupuesto.ingreso => store.categorias(TipoMovimiento.ingreso),
    TipoPresupuesto.ahorro => [for (final (_, c) in store.todasLasSubcuentas) c.id],
  };

  @override
  void dispose() {
    _nombre.dispose();
    _monto.dispose();
    super.dispose();
  }

  LineaPresupuesto _armar() => LineaPresupuesto(
    id: _e?.id ?? nuevoId(),
    tipo: widget.tipo.name,
    clave: _clave ?? '',
    nombre: _nombre.text.trim(),
    monto: leerMonto(_monto.text) ?? 0,
    periodicidad: _periodicidad,
    inicio: _inicio,
    moneda: _moneda == monedaActual ? null : _moneda.codigo,
    ajustes: _e?.ajustes,
  );

  Future<void> _guardar() async {
    if (!_form.currentState!.validate() || _clave == null) return;
    await store.guardarLinea(_armar());
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final opciones = {..._opciones, ?_clave}.toList();
    final vista = _armar();
    final esteAnio = [
      for (var m = 1; m <= 12; m++) store.planLinea(vista, DateTime(_inicio.year, m)),
    ];
    final veces = esteAnio.where((v) => v > 0).length;
    final etiquetaClave = switch (widget.tipo) {
      TipoPresupuesto.gasto => 'Categoría de gasto',
      TipoPresupuesto.ingreso => 'Categoría de ingreso',
      TipoPresupuesto.ahorro => 'Subcuenta de ahorro',
    };

    return DialogoFormulario(
      titulo: _e == null ? 'Nuevo presupuesto' : 'Editar presupuesto',
      child: opciones.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Primero creá subcuentas de ahorro en la página "Ahorros".'),
                BotonesFormulario(
                  textoGuardar: 'Entendido',
                  onGuardar: () => Navigator.pop(context),
                ),
              ],
            )
          : Form(
              key: _form,
              onChanged: () => setState(() {}),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _clave,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: etiquetaClave),
                    items: [
                      for (final c in opciones)
                        DropdownMenuItem(
                          value: c,
                          child: Text(etiquetaPresupuesto(store, widget.tipo, c)),
                        ),
                    ],
                    onChanged: (v) => setState(() => _clave = v),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _nombre,
                    spellCheckConfiguration: ortografia(),
                    textCapitalization: TextCapitalization.sentences,
                    contextMenuBuilder: menuConCorrecciones,
                    decoration: const InputDecoration(
                      labelText: 'Concepto (Opcional)',
                      hintText: 'Ej: Internet, Spotify, Salario quincenal',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _monto,
                          autofocus: _e == null,
                          keyboardType: TextInputType.number,
                          inputFormatters: const [FormateadorMiles()],
                          decoration: InputDecoration(
                            labelText: 'Monto de Cada Vez',
                            prefixText: '${_moneda.simbolo} ',
                          ),
                          validator: (v) =>
                              (leerMonto(v) ?? 0) <= 0 ? 'Ingresá un monto mayor a 0' : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: SegmentedButton<Moneda>(
                          showSelectedIcon: false,
                          segments: [
                            for (final m in Moneda.values)
                              ButtonSegment(value: m, label: Text(m.simbolo)),
                          ],
                          selected: {_moneda},
                          onSelectionChanged: (s) => setState(() => _moneda = s.first),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<Periodicidad>(
                    isExpanded: true,
                    initialValue: _periodicidad,
                    decoration: const InputDecoration(labelText: '¿Cada Cuánto?'),
                    items: [
                      for (final p in Periodicidad.values)
                        DropdownMenuItem(value: p, child: Text('${p.nombre} (${p.descripcion})')),
                    ],
                    onChanged: (v) => setState(() => _periodicidad = v!),
                  ),
                  const SizedBox(height: 16),
                  CampoFecha(
                    etiqueta: 'Empieza',
                    fecha: _inicio,
                    onCambio: (f) => setState(() => _inicio = f),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: tema.colorScheme.primary.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'En ${_inicio.year}: ${dinero(esteAnio.fold(0, (s, v) => s + v))} '
                      '($veces ${veces == 1 ? 'mes' : 'meses'} con monto)'
                      '${_moneda != monedaActual && store.colonesPorDolar != null ? '\nConvertido con el tipo de cambio de hoy (${dinero(store.colonesPorDolar!)}).' : ''}',
                      style: tema.textTheme.bodySmall,
                    ),
                  ),
                  Row(
                    children: [
                      if (_e != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: TextButton.icon(
                            style: TextButton.styleFrom(foregroundColor: colorEgreso),
                            onPressed: () async {
                              await store.eliminarLinea(_e.id);
                              if (context.mounted) Navigator.pop(context);
                            },
                            icon: const Icon(Icons.delete_outline, size: 18),
                            label: const Text('Eliminar'),
                          ),
                        ),
                      Expanded(
                        child: BotonesFormulario(
                          onGuardar: _guardar,
                          onCancelar: () => Navigator.pop(context),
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

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../cashew/barra_seleccion.dart';
import '../data/finanzas_store.dart';
import '../models/movimiento.dart';
import '../util/colores.dart';
import '../util/formato.dart';
import '../widgets/campos.dart';
import '../widgets/cuentas.dart';
import '../widgets/dona_categorias.dart';
import '../widgets/encabezado_pagina.dart';
import '../widgets/movimiento_tile.dart';
import '../widgets/tarjeta_dato.dart';
import '../widgets/tarjeta.dart';

enum _Orden { recientes, antiguos, mayorMonto, menorMonto }

const _nombresOrden = {
  _Orden.recientes: 'Más recientes',
  _Orden.antiguos: 'Más antiguos',
  _Orden.mayorMonto: 'Mayor monto',
  _Orden.menorMonto: 'Menor monto',
};

/// Movimientos: gastos, ingresos, transferencias y traspasos en pestañas, con búsqueda y
/// filtros. Las transferencias también cuentan en Gastos (enviadas) o Ingresos (recibidas).
class MovimientosPage extends StatefulWidget {
  const MovimientosPage({super.key, required this.store});

  final FinanzasStore store;

  @override
  State<MovimientosPage> createState() => _MovimientosPageState();
}

class _MovimientosPageState extends State<MovimientosPage> {
  final _busqueda = TextEditingController();
  final Map<TipoMovimiento, String?> _categoria = {};

  /// Pestaña Transferencias: todas, solo SINPE Móvil o solo bancarias.
  MedioTransferencia? _medio;
  bool _todoElHistorial = false;
  _Orden _orden = _Orden.recientes;

  /// Movimientos marcados (mantener presionado, o clic derecho en la computadora).
  final _marcados = <String>{};

  void _marcar(String id) => setState(() {
    if (!_marcados.remove(id)) _marcados.add(id);
  });

  Future<void> _eliminarMarcados(Set<String> ids) async {
    if (!await confirmar(
      context,
      titulo: 'Eliminar Movimientos',
      mensaje: '¿Eliminar ${ids.length} ${ids.length == 1 ? 'movimiento' : 'movimientos'}?',
    )) {
      return;
    }
    _marcados.clear();
    await store.eliminarVarios(ids);
  }

  FinanzasStore get store => widget.store;

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  bool _coincide(Movimiento m) {
    final texto = _busqueda.text.trim().toLowerCase();
    if (texto.isEmpty) return true;
    final t = m.transferencia;
    return m.categoria.toLowerCase().contains(texto) ||
        m.descripcion.toLowerCase().contains(texto) ||
        (t != null &&
            ('${t.nombre} ${t.telefono} ${t.iban} ${t.medio.nombre}').toLowerCase().contains(
              texto,
            )) ||
        m.monto.toStringAsFixed(2).contains(texto.replaceAll(',', ''));
  }

  void _ordenar(List<Movimiento> lista) {
    lista.sort(switch (_orden) {
      _Orden.recientes => (a, b) => b.fecha.compareTo(a.fecha),
      _Orden.antiguos => (a, b) => a.fecha.compareTo(b.fecha),
      _Orden.mayorMonto => (a, b) => b.monto.compareTo(a.monto),
      _Orden.menorMonto => (a, b) => a.monto.compareTo(b.monto),
    });
  }

  /// SINPE Móvil y transferencias bancarias, enviadas y recibidas.
  List<Movimiento> get _transferencias {
    final base = _todoElHistorial ? store.todos : store.delMes;
    final lista = base
        .where(
          (m) =>
              m.transferencia != null &&
              (_medio == null || m.transferencia!.medio == _medio) &&
              _coincide(m),
        )
        .toList();
    _ordenar(lista);
    return lista;
  }

  List<Movimiento> _filtrados(TipoMovimiento tipo) {
    final categoria = _categoria[tipo];
    final base = _todoElHistorial ? store.todos : store.delMes;
    final lista = base.where((m) {
      if (m.tipo != tipo) return false;
      if (categoria != null && m.categoria != categoria) return false;
      return _coincide(m);
    }).toList();
    _ordenar(lista);
    return lista;
  }

  bool get _hayFiltros =>
      _busqueda.text.isNotEmpty ||
      _categoria.values.any((c) => c != null) ||
      _medio != null ||
      _todoElHistorial ||
      _orden != _Orden.recientes;

  void _limpiarFiltros() => setState(() {
    _busqueda.clear();
    _categoria.clear();
    _medio = null;
    _todoElHistorial = false;
    _orden = _Orden.recientes;
  });

  @override
  Widget build(BuildContext context) {
    final gastos = _filtrados(TipoMovimiento.egreso);
    final ingresos = _filtrados(TipoMovimiento.ingreso);
    final transferencias = _transferencias;
    // Solo cuentan los marcados que se ven (al cambiar de mes o de filtro, los demás no).
    final visibles = {for (final m in gastos.followedBy(ingresos)) m.id: m};
    final marcados = [for (final id in _marcados) ?visibles[id]];
    final suma = marcados.fold<double>(0, (s, m) => s + (m.esIngreso ? m.monto : -m.monto));
    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          Builder(
            builder: (context) => BarraSeleccion(
              cantidad: marcados.length,
              total: '${suma < 0 ? '−' : '+'}${dinero(suma.abs())}',
              onCerrar: () => setState(_marcados.clear),
              onTodos: () => setState(() {
                final lista = switch (DefaultTabController.of(context).index) {
                  0 => gastos,
                  1 => ingresos,
                  2 => transferencias,
                  _ => const <Movimiento>[],
                };
                _marcados.addAll(lista.map((m) => m.id));
              }),
              onEliminar: () => _eliminarMarcados({for (final m in marcados) m.id}),
            ),
          ),
          EncabezadoPagina(
            titulo: 'Movimientos',
            subtitulo: 'Gastos e ingresos por separado',
            store: store,
          ),
          Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 8), child: _barraFiltros(context)),
          TabBar(
            tabAlignment: TabAlignment.start,
            isScrollable: true,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            tabs: [
              Tab(text: 'Gastos (${gastos.length})'),
              Tab(text: 'Ingresos (${ingresos.length})'),
              Tab(text: 'Transferencias (${transferencias.length})'),
              Tab(text: 'Traspasos (${store.traspasos.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _vista(TipoMovimiento.egreso, gastos),
                _vista(TipoMovimiento.ingreso, ingresos),
                _vistaTransferencias(transferencias),
                ListaTraspasos(store: store),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _barraFiltros(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 300,
          child: TextField(
            controller: _busqueda,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Buscar',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              suffixIcon: _busqueda.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Borrar búsqueda',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(_busqueda.clear),
                    ),
            ),
          ),
        ),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Mes seleccionado')),
            ButtonSegment(value: true, label: Text('Todo el historial')),
          ],
          selected: {_todoElHistorial},
          onSelectionChanged: (s) => setState(() => _todoElHistorial = s.first),
        ),
        PopupMenuButton<_Orden>(
          tooltip: 'Ordenar',
          initialValue: _orden,
          onSelected: (o) => setState(() => _orden = o),
          itemBuilder: (_) => [
            for (final o in _Orden.values) PopupMenuItem(value: o, child: Text(_nombresOrden[o]!)),
          ],
          child: Chip(
            avatar: const Icon(Icons.sort, size: 18),
            label: Text(_nombresOrden[_orden]!),
          ),
        ),
        if (_hayFiltros)
          TextButton.icon(
            onPressed: _limpiarFiltros,
            icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
            label: const Text('Limpiar filtros'),
          ),
      ],
    );
  }

  /// Las filas con un encabezado por día ("Hoy", "Ayer", "Lunes 16 de Noviembre") cuando se
  /// ordena por fecha; ordenadas por monto van sin encabezados.
  List<Widget> _conDias(List<Movimiento> movimientos) {
    final porFecha = _orden == _Orden.recientes || _orden == _Orden.antiguos;
    final hoy = DateTime.now();
    final filas = <Widget>[];
    DateTime? dia;
    for (final m in movimientos) {
      final d = DateTime(m.fecha.year, m.fecha.month, m.fecha.day);
      if (porFecha && d != dia) {
        dia = d;
        filas.add(TituloSeccion(_nombreDia(d, hoy)));
      }
      filas.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: MovimientoTile(
            store: store,
            movimiento: m,
            marcado: _marcados.contains(m.id),
            marcando: _marcados.isNotEmpty,
            onMarcar: () => _marcar(m.id),
          ),
        ),
      );
    }
    return filas;
  }

  static String _nombreDia(DateTime d, DateTime hoy) {
    final h = DateTime(hoy.year, hoy.month, hoy.day);
    final dias = h.difference(d).inDays;
    if (dias == 0) return 'Hoy';
    if (dias == 1) return 'Ayer';
    final texto = DateFormat(
      d.year == hoy.year ? "EEEE d 'de' MMMM" : "EEEE d 'de' MMMM 'de' y",
      'es',
    ).format(d);
    return texto;
  }

  Widget _vistaTransferencias(List<Movimiento> movimientos) {
    final enviado = movimientos.where((m) => !m.esIngreso).fold<double>(0, (s, m) => s + m.monto);
    final recibido = movimientos.where((m) => m.esIngreso).fold<double>(0, (s, m) => s + m.monto);
    final chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (medio, texto) in [
          (null, 'Todas'),
          (MedioTransferencia.sinpe, 'SINPE Móvil'),
          (MedioTransferencia.bancaria, 'Bancarias'),
        ])
          ChoiceChip(
            label: Text(texto),
            selected: _medio == medio,
            onSelected: (_) => setState(() => _medio = medio),
          ),
      ],
    );
    final periodo = _todoElHistorial ? 'Todo el historial' : nombreMes(store.mes);
    final resumen = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TarjetaDato(
          titulo: 'Enviado',
          valor: dinero(enviado),
          icono: Icons.north_east,
          color: colorEgreso,
          detalle: periodo,
        ),
        const SizedBox(height: 12),
        TarjetaDato(
          titulo: 'Recibido',
          valor: dinero(recibido),
          icono: Icons.south_west,
          color: colorIngreso,
          detalle: periodo,
        ),
      ],
    );
    final filas = [
      if (movimientos.isEmpty)
        Vacio(
          icono: Icons.search_off,
          titulo: _hayFiltros
              ? 'Ninguna transferencia coincide con los filtros'
              : 'Sin transferencias en ${nombreMes(store.mes).toLowerCase()}',
        ),
      ..._conDias(movimientos),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= 900) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 16, 24),
                  children: [chips, const SizedBox(height: 12), ...filas],
                ),
              ),
              SizedBox(
                width: 360,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(0, 16, 24, 24),
                  child: resumen,
                ),
              ),
            ],
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            chips,
            const SizedBox(height: 12),
            resumen,
            const SizedBox(height: 16),
            ...filas,
          ],
        );
      },
    );
  }

  Widget _vista(TipoMovimiento tipo, List<Movimiento> movimientos) {
    final esIngreso = tipo == TipoMovimiento.ingreso;
    final nombre = esIngreso ? 'ingresos' : 'gastos';
    final categorias = {
      ...store.categorias(tipo),
      ...store.todos.where((m) => m.tipo == tipo).map((m) => m.categoria),
    }.toList();
    final seleccionada = _categoria[tipo];
    final total = movimientos.fold<double>(0, (s, m) => s + m.monto);

    final chipsCategoria = SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('Todas'),
              selected: seleccionada == null,
              onSelected: (_) => setState(() => _categoria[tipo] = null),
            ),
          ),
          for (final c in categorias)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(c),
                selected: seleccionada == c,
                onSelected: (sel) => setState(() => _categoria[tipo] = sel ? c : null),
              ),
            ),
        ],
      ),
    );

    final resumen = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TarjetaDato(
          titulo: 'Total de $nombre${_hayFiltros ? ' (filtrado)' : ''}',
          valor: dinero(total),
          icono: iconoDe(tipo),
          color: colorDe(tipo),
          detalle: _todoElHistorial ? 'Todo el historial' : nombreMes(store.mes),
        ),
        const SizedBox(height: 12),
        Tarjeta(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Por categoría', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 16),
                DonaCategorias(
                  datos: FinanzasStore.agruparPorCategoria(movimientos),
                  textoVacio: 'Sin $nombre para mostrar',
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final filas = [
      if (movimientos.isEmpty)
        Vacio(
          icono: Icons.search_off,
          titulo: _hayFiltros
              ? 'Ningún movimiento coincide con los filtros'
              : 'Sin $nombre en ${nombreMes(store.mes).toLowerCase()}',
          detalle: _hayFiltros ? null : 'Registralos desde la página de Inicio.',
        ),
      ..._conDias(movimientos),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= 900) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 16, 24),
                  children: [chipsCategoria, const SizedBox(height: 12), ...filas],
                ),
              ),
              SizedBox(
                width: 360,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(0, 16, 24, 24),
                  child: resumen,
                ),
              ),
            ],
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            chipsCategoria,
            const SizedBox(height: 12),
            resumen,
            const SizedBox(height: 16),
            ...filas,
          ],
        );
      },
    );
  }
}

import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../cashew/ventanas.dart';
import '../data/finanzas_store.dart';
import '../models/cuenta.dart';
import '../models/movimiento.dart';
import '../util/colores.dart';
import '../util/formato.dart';
import '../util/gemini.dart';
import '../util/imagenes.dart';
import '../util/importar.dart';
import '../util/ortografia.dart';
import '../widgets/campos.dart';
import '../widgets/cuentas.dart';
import '../widgets/encabezado_pagina.dart';
import '../widgets/tarjeta_dato.dart' show Vacio;
import 'presupuestos_page.dart' show colorAlerta;
import '../widgets/tarjeta.dart';

/// Carga de datos: importar el estado de cuenta del banco (CSV o Excel) o dictarle/mostrarle
/// una factura al asistente con IA. Todo se revisa antes de registrarse.
class CargaDatosPage extends StatelessWidget {
  const CargaDatosPage({super.key, required this.store, this.archivoDePrueba});

  final FinanzasStore store;

  /// Solo para pruebas: archivo ya elegido (nombre, contenido), sin abrir el selector.
  final (String, Uint8List)? archivoDePrueba;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          EncabezadoPagina(
            titulo: 'Carga de Datos',
            subtitulo: 'Cargá archivos de tu banco o aplicación, o dictale tus gastos al asistente',
            store: store,
            conMes: false,
          ),
          const TabBar(
            tabAlignment: TabAlignment.start,
            isScrollable: true,
            padding: EdgeInsets.symmetric(horizontal: 12),
            tabs: [
              Tab(icon: Icon(Icons.table_view_outlined, size: 20), text: 'Banco o aplicación'),
              Tab(icon: Icon(Icons.auto_awesome_outlined, size: 20), text: 'Asistente con IA'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _ImportarArchivo(store: store, archivoDePrueba: archivoDePrueba),
                _Asistente(store: store),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Revisión (compartida) ─────────────────────────────

/// Un movimiento propuesto (del archivo o de la IA) que se puede corregir antes de registrar.
class FilaRevision {
  FilaRevision({
    required this.fecha,
    required this.tipo,
    required this.monto,
    required this.descripcion,
    required this.categoria,
    this.metodo,
    this.moneda,
    this.duplicado = false,
    this.confianza,
  }) : incluir = !duplicado;

  bool incluir;
  DateTime fecha;
  TipoMovimiento tipo;
  double monto;
  String descripcion;
  String categoria;
  MetodoPago? metodo;

  /// 'USD' si el monto está en dólares (se convierte al registrar).
  String? moneda;
  final bool duplicado;

  /// De la IA: 'alta', 'media' o 'baja'.
  final String? confianza;
}

String _categoriaPorDefecto(FinanzasStore store, TipoMovimiento tipo) {
  final lista = store.categorias(tipo);
  final otros = tipo == TipoMovimiento.ingreso ? 'Otros ingresos' : 'Otros gastos';
  return lista.contains(otros) ? otros : lista.first;
}

/// Lista de movimientos a revisar, cuenta/método para todos y el botón para registrarlos.
class _Revision extends StatefulWidget {
  const _Revision({
    super.key,
    required this.store,
    required this.filas,
    required this.onListo,
    this.cuentaInicial,
  });

  final FinanzasStore store;
  final List<FilaRevision> filas;
  final String? cuentaInicial;

  /// Se llama después de registrar (o al descartar), para limpiar.
  final VoidCallback onListo;

  @override
  State<_Revision> createState() => _RevisionState();
}

class _RevisionState extends State<_Revision> {
  late String? _cuentaId = widget.cuentaInicial;
  MetodoPago? _metodo;
  bool _guardando = false;

  Future<void> _registrar() async {
    final store = widget.store;
    final elegidas = widget.filas.where((f) => f.incluir).toList();
    if (elegidas.isEmpty) return;
    setState(() => _guardando = true);
    await store.registrarVarios([
      for (final f in elegidas)
        Movimiento(
          id: nuevoId(),
          tipo: f.tipo,
          monto: store.aPrincipal(f.monto, f.moneda),
          categoria: f.categoria,
          fecha: f.fecha,
          descripcion: f.descripcion.trim(),
          cuentaId: _cuentaId,
          metodo: f.metodo ?? _metodo,
          montoOriginal: f.moneda == null ? null : f.monto,
          monedaOriginal: f.moneda,
          tipoCambio: f.moneda == null ? null : store.colonesPorDolar,
        ),
    ]);
    if (!mounted) return;
    avisar(
      context,
      elegidas.length == 1
          ? '1 movimiento registrado'
          : '${elegidas.length} movimientos registrados',
    );
    widget.onListo();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final filas = widget.filas;
    final elegidas = filas.where((f) => f.incluir).toList();
    final duplicados = filas.where((f) => f.duplicado).length;
    final gastos = elegidas
        .where((f) => f.tipo == TipoMovimiento.egreso)
        .fold<double>(0, (s, f) => s + widget.store.aPrincipal(f.monto, f.moneda));
    final ingresos = elegidas
        .where((f) => f.tipo == TipoMovimiento.ingreso)
        .fold<double>(0, (s, f) => s + widget.store.aPrincipal(f.monto, f.moneda));
    final todas = elegidas.length == filas.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Tarjeta(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Revisá antes de registrar',
                  style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    '${elegidas.length} de ${filas.length} marcados',
                    if (gastos > 0) 'gastos ${dinero(gastos)}',
                    if (ingresos > 0) 'ingresos ${dinero(ingresos)}',
                    if (duplicados > 0)
                      '$duplicados ${duplicados == 1 ? 'parece repetido' : 'parecen repetidos'} '
                          '(desmarcados)',
                  ].join(' · '),
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                CamposCuentaMetodo(
                  store: widget.store,
                  cuentaId: _cuentaId,
                  metodo: _metodo,
                  etiquetaCuenta: 'Cuenta de todos',
                  onCuenta: (v) => setState(() => _cuentaId = v),
                  onMetodo: (v) => setState(() => _metodo = v),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => setState(() {
                        for (final f in filas) {
                          f.incluir = !todas;
                        }
                      }),
                      child: Text(todas ? 'Desmarcar todos' : 'Marcar todos'),
                    ),
                    TextButton(onPressed: widget.onListo, child: const Text('Descartar')),
                    FilledButton.icon(
                      onPressed: elegidas.isEmpty || _guardando ? null : _registrar,
                      icon: const Icon(Icons.check, size: 18),
                      label: Text(
                        elegidas.length == 1
                            ? 'Registrar 1 movimiento'
                            : 'Registrar ${elegidas.length} movimientos',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final f in filas)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _FilaRevisionTile(
              key: ObjectKey(f),
              store: widget.store,
              fila: f,
              onCambio: () => setState(() {}),
            ),
          ),
      ],
    );
  }
}

class _FilaRevisionTile extends StatefulWidget {
  const _FilaRevisionTile({
    super.key,
    required this.store,
    required this.fila,
    required this.onCambio,
  });

  final FinanzasStore store;
  final FilaRevision fila;
  final VoidCallback onCambio;

  @override
  State<_FilaRevisionTile> createState() => _FilaRevisionTileState();
}

class _FilaRevisionTileState extends State<_FilaRevisionTile> {
  late final _descripcion = TextEditingController(text: widget.fila.descripcion);
  late final _monto = TextEditingController(text: montoEditable(widget.fila.monto));

  @override
  void dispose() {
    _descripcion.dispose();
    _monto.dispose();
    super.dispose();
  }

  void _cambiar(VoidCallback f) {
    setState(f);
    widget.onCambio();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.fila;
    final tema = Theme.of(context);
    final color = colorDe(f.tipo);
    final categorias = {...widget.store.categorias(f.tipo), f.categoria}.toList();
    final moneda = Moneda.desdeCodigo(f.moneda);

    final checkbox = Checkbox(value: f.incluir, onChanged: (v) => _cambiar(() => f.incluir = v!));
    final tipo = IconButton(
      tooltip: f.tipo == TipoMovimiento.ingreso ? 'Ingreso (clic: gasto)' : 'Gasto (clic: ingreso)',
      onPressed: () => _cambiar(() {
        f.tipo = f.tipo == TipoMovimiento.ingreso ? TipoMovimiento.egreso : TipoMovimiento.ingreso;
        if (!widget.store.categorias(f.tipo).contains(f.categoria)) {
          f.categoria =
              widget.store.categoriaSugerida(f.descripcion, f.tipo) ??
              _categoriaPorDefecto(widget.store, f.tipo);
        }
      }),
      icon: CircleAvatar(
        radius: 14,
        backgroundColor: color.withValues(alpha: 0.12),
        child: Icon(iconoDe(f.tipo), size: 16, color: color),
      ),
    );
    final fecha = TextButton.icon(
      onPressed: () async {
        final elegida = await showDatePicker(
          context: context,
          initialDate: f.fecha,
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (elegida != null) _cambiar(() => f.fecha = elegida);
      },
      icon: const Icon(Icons.event, size: 16),
      label: Text(fechaCorta(f.fecha)),
    );
    final monto = SizedBox(
      width: 150,
      child: TextField(
        controller: _monto,
        textAlign: TextAlign.end,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: const [FormateadorMiles()],
        style: tema.textTheme.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w700),
        decoration: InputDecoration(
          isDense: true,
          prefixText: '${(moneda ?? monedaActual).simbolo} ',
        ),
        onChanged: (v) {
          final n = leerMonto(v);
          if (n != null && n > 0) _cambiar(() => f.monto = n);
        },
      ),
    );
    final descripcion = TextField(
      controller: _descripcion,
      spellCheckConfiguration: ortografia(),
      textCapitalization: TextCapitalization.sentences,
      contextMenuBuilder: menuConCorrecciones,
      decoration: const InputDecoration(isDense: true, hintText: 'Descripción'),
      onChanged: (v) => f.descripcion = v,
    );
    final categoria = DropdownButtonFormField<String>(
      key: ValueKey('${f.tipo}-${f.categoria}'),
      initialValue: f.categoria,
      isExpanded: true,
      decoration: const InputDecoration(isDense: true),
      items: [for (final c in categorias) DropdownMenuItem(value: c, child: Text(c))],
      onChanged: (v) => _cambiar(() => f.categoria = v!),
    );
    final avisos = [
      if (f.duplicado) ('Parece repetido: ya hay uno igual ese día', colorAlerta),
      if (f.confianza == 'baja') ('La IA no estaba segura: revisalo', colorAlerta),
      if (f.metodo != null) (f.metodo!, tema.colorScheme.onSurfaceVariant),
    ];

    return Opacity(
      opacity: f.incluir ? 1 : 0.55,
      child: Tarjeta(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 12, 8),
          child: LayoutBuilder(
            builder: (context, c) {
              final ancho = c.maxWidth >= 760;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (ancho)
                    Row(
                      children: [
                        checkbox,
                        tipo,
                        fecha,
                        const SizedBox(width: 8),
                        Expanded(child: descripcion),
                        const SizedBox(width: 12),
                        SizedBox(width: 190, child: categoria),
                        const SizedBox(width: 12),
                        monto,
                      ],
                    )
                  else ...[
                    Row(
                      children: [
                        checkbox,
                        tipo,
                        Expanded(
                          child: Align(alignment: Alignment.centerLeft, child: fecha),
                        ),
                        monto,
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [descripcion, const SizedBox(height: 8), categoria],
                      ),
                    ),
                  ],
                  if (avisos.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 12, top: 4),
                      child: Wrap(
                        spacing: 12,
                        children: [
                          for (final (texto, color) in avisos)
                            Text(texto, style: tema.textTheme.bodySmall?.copyWith(color: color)),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Banco o aplicación ─────────────────────────────

IconData iconoFuente(TipoFuente t) => switch (t) {
  TipoFuente.banco => Icons.account_balance_outlined,
  TipoFuente.aplicacion => Icons.phone_iphone,
};

/// Crear o editar un banco o aplicación de donde se cargan archivos.
Future<FuenteImportacion?> dialogoFuente(
  BuildContext context,
  FinanzasStore store, {
  FuenteImportacion? existente,
}) => abrirFormulario<FuenteImportacion>(
  context: context,
  builder: (_) => _FuenteDialog(store: store, existente: existente),
);

class _FuenteDialog extends StatefulWidget {
  const _FuenteDialog({required this.store, this.existente});

  final FinanzasStore store;
  final FuenteImportacion? existente;

  @override
  State<_FuenteDialog> createState() => _FuenteDialogState();
}

class _FuenteDialogState extends State<_FuenteDialog> {
  final _form = GlobalKey<FormState>();
  late final FuenteImportacion? e = widget.existente;
  late final _nombre = TextEditingController(text: e?.nombre ?? '');
  late TipoFuente _tipo = e?.tipo ?? TipoFuente.banco;
  late FormatoArchivo _formato = e?.formato ?? FormatoArchivo.excel;
  late String? _cuentaId = widget.store.cuentaDinero(e?.cuentaId)?.id;
  bool _reconfigurar = false;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final f = FuenteImportacion(
      id: e?.id ?? nuevoId(),
      nombre: _nombre.text.trim(),
      tipo: _tipo,
      formato: _formato,
      cuentaId: _cuentaId,
      // Si cambia el formato, las columnas se vuelven a configurar con el próximo archivo.
      columnas: _reconfigurar || e?.formato != _formato ? null : e?.columnas,
      ultimaCarga: e?.ultimaCarga,
    );
    await widget.store.guardarFuente(f);
    if (mounted) Navigator.pop(context, f);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esApp = _tipo == TipoFuente.aplicacion;
    return DialogoFormulario(
      titulo: e == null ? 'Nuevo banco o aplicación' : 'Editar ${e!.nombre}',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<TipoFuente>(
              segments: [
                for (final t in TipoFuente.values)
                  ButtonSegment(
                    value: t,
                    icon: Icon(iconoFuente(t)),
                    label: Text(t == TipoFuente.banco ? 'Banco' : 'Aplicación'),
                  ),
              ],
              selected: {_tipo},
              onSelectionChanged: (s) => setState(() => _tipo = s.first),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nombre,
              autofocus: e == null,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: InputDecoration(
                labelText: esApp ? 'Nombre de la aplicación' : 'Nombre del banco',
                hintText: esApp ? 'Ej: Money Manager, Wallet by BudgetBakers' : 'Ej: BCR, BAC, BN',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Poné un nombre' : null,
            ),
            const SizedBox(height: 16),
            Text(
              esApp
                  ? '¿En qué formato exporta la aplicación?'
                  : '¿En qué formato da el banco el estado de cuenta?',
              style: tema.textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            SegmentedButton<FormatoArchivo>(
              segments: [
                for (final f in FormatoArchivo.values)
                  ButtonSegment(value: f, label: Text(f.nombre)),
              ],
              selected: {_formato},
              onSelectionChanged: (s) => setState(() => _formato = s.first),
            ),
            if (widget.store.cuentasActivas.isNotEmpty) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: _cuentaId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Los movimientos van a la cuenta'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Sin cuenta')),
                  for (final c in widget.store.cuentasActivas)
                    DropdownMenuItem(value: c.id, child: Text(nombreCuentaDinero(c))),
                ],
                onChanged: (v) => setState(() => _cuentaId = v),
              ),
            ],
            const SizedBox(height: 12),
            if (e?.columnas != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _reconfigurar,
                onChanged: (v) => setState(() => _reconfigurar = v),
                title: const Text('Volver a configurar las columnas con el próximo archivo'),
              )
            else
              BotonesFormulario(onGuardar: _guardar, onCancelar: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

class _ImportarArchivo extends StatefulWidget {
  const _ImportarArchivo({required this.store, this.archivoDePrueba});

  final FinanzasStore store;
  final (String, Uint8List)? archivoDePrueba;

  @override
  State<_ImportarArchivo> createState() => _ImportarArchivoState();
}

class _ImportarArchivoState extends State<_ImportarArchivo> with AutomaticKeepAliveClientMixin {
  String? _fuenteId;
  List<List<String>>? _tabla;
  String _archivo = '';
  String? _error;

  /// Mostrando las columnas aunque la fuente ya las tenga (para cambiarlas).
  bool _editandoColumnas = false;

  int _filaEnc = 0;
  int? _colFecha;
  int? _colDescripcion;
  int? _colMonto;
  int? _colDebito;
  int? _colCredito;
  int? _colCategoria;
  bool _separado = false;
  bool _positivosGasto = false;

  List<FilaRevision>? _revision;

  FinanzasStore get store => widget.store;

  @override
  bool get wantKeepAlive => true;

  FuenteImportacion? get _fuente => store.fuente(_fuenteId) ?? store.fuentesImportacion.firstOrNull;

  List<String> get _encabezados =>
      _tabla == null || _filaEnc >= _tabla!.length ? const [] : _tabla![_filaEnc];

  int get _columnas => _tabla == null ? 0 : _tabla!.fold(0, (m, f) => f.length > m ? f.length : m);

  @override
  void initState() {
    super.initState();
    if (widget.archivoDePrueba case (final nombre, final bytes)) _cargar(nombre, bytes);
  }

  Future<void> _elegir() async {
    final f = _fuente;
    if (f == null) return;
    final x = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: '${f.nombre} (${f.formato.nombre})', extensions: f.formato.extensiones),
        const XTypeGroup(label: 'CSV o Excel', extensions: ['csv', 'txt', 'xlsx', 'xls']),
      ],
    );
    if (x == null) return;
    final bytes = await x.readAsBytes();
    setState(() => _cargar(x.name, bytes));
  }

  void _cargar(String nombre, Uint8List bytes) {
    try {
      final tabla = leerTabla(bytes, nombre);
      if (tabla.isEmpty) throw const FormatException('El archivo está vacío.');
      _tabla = tabla;
      _archivo = nombre;
      _error = null;
      _revision = null;
      _editandoColumnas = false;
      final columnas = _fuente?.columnas;
      if (columnas != null) {
        // Ya se configuró: directo a revisar.
        _aplicarColumnas(columnas);
        _armarRevision();
      } else {
        _filaEnc = detectarFilaEncabezado(tabla);
        _detectarColumnas();
      }
    } on FormatException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'No se pudo leer el archivo.';
    }
  }

  void _detectarColumnas() {
    final d = detectarColumnas(_encabezados);
    _colFecha = d.fecha;
    _colDescripcion = d.descripcion;
    _colMonto = d.monto;
    _colDebito = d.debito;
    _colCredito = d.credito;
    _colCategoria = _encabezados.indexWhere((e) => e.toLowerCase().contains('categor'));
    if (_colCategoria! < 0) _colCategoria = null;
    _separado = d.monto == null && d.debito != null && d.credito != null;
  }

  void _aplicarColumnas(PerfilImportacion p) {
    _filaEnc = p.filaEncabezado < (_tabla?.length ?? 0) ? p.filaEncabezado : 0;
    _colFecha = p.colFecha;
    _colDescripcion = p.colDescripcion;
    _colMonto = p.colMonto;
    _colDebito = p.colDebito;
    _colCredito = p.colCredito;
    _colCategoria = p.colCategoria;
    _separado = p.colMonto == null;
    _positivosGasto = p.positivosSonGasto;
  }

  bool get _mapeoListo =>
      _colFecha != null &&
      _colDescripcion != null &&
      (_separado ? _colDebito != null && _colCredito != null : _colMonto != null);

  String _celda(List<String> fila, int? col) => col == null || col >= fila.length ? '' : fila[col];

  /// Categoría del archivo si coincide con una de la app (sin importar mayúsculas ni tildes).
  String? _categoriaDelArchivo(String texto, TipoMovimiento tipo) {
    String normal(String s) => s
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .trim();
    final t = normal(texto);
    if (t.isEmpty) return null;
    return store.categorias(tipo).where((c) => normal(c) == t).firstOrNull;
  }

  void _armarRevision() {
    final cuentaId = store.cuentaDinero(_fuente?.cuentaId)?.id;
    final filas = <FilaRevision>[];
    for (final fila in _tabla!.skip(_filaEnc + 1)) {
      final fecha = leerFecha(_celda(fila, _colFecha));
      if (fecha == null) continue;
      TipoMovimiento tipo;
      double monto;
      if (_separado) {
        final debito = leerMontoBanco(_celda(fila, _colDebito))?.abs() ?? 0;
        final credito = leerMontoBanco(_celda(fila, _colCredito))?.abs() ?? 0;
        if (debito > 0) {
          tipo = TipoMovimiento.egreso;
          monto = debito;
        } else if (credito > 0) {
          tipo = TipoMovimiento.ingreso;
          monto = credito;
        } else {
          continue;
        }
      } else {
        final v = leerMontoBanco(_celda(fila, _colMonto));
        if (v == null || v == 0) continue;
        final gasto = _positivosGasto ? v > 0 : v < 0;
        tipo = gasto ? TipoMovimiento.egreso : TipoMovimiento.ingreso;
        monto = v.abs();
      }
      final descripcion = _celda(fila, _colDescripcion);
      filas.add(
        FilaRevision(
          fecha: fecha,
          tipo: tipo,
          monto: monto,
          descripcion: descripcion,
          categoria:
              _categoriaDelArchivo(_celda(fila, _colCategoria), tipo) ??
              store.categoriaSugerida(descripcion, tipo) ??
              _categoriaPorDefecto(store, tipo),
          duplicado: store.esDuplicado(fecha: fecha, tipo: tipo, monto: monto, cuentaId: cuentaId),
        ),
      );
    }
    filas.sort((a, b) => b.fecha.compareTo(a.fecha));
    _revision = filas;
    if (filas.isEmpty) {
      _error = 'No se encontraron movimientos. Revisá qué columna es la fecha y cuál el monto.';
      _editandoColumnas = true;
      _revision = null;
    } else {
      _error = null;
    }
  }

  /// "Ver movimientos": guarda las columnas en el banco/aplicación y arma la revisión.
  Future<void> _verMovimientos() async {
    final f = _fuente;
    if (f != null) {
      await store.guardarFuente(
        f.copiar(
          ultimaCarga: DateTime.now(),
          columnas: PerfilImportacion(
            nombre: f.nombre,
            encabezados: [for (final e in _encabezados) e.trim().toLowerCase()],
            filaEncabezado: _filaEnc,
            colFecha: _colFecha!,
            colDescripcion: _colDescripcion!,
            colMonto: _separado ? null : _colMonto,
            colDebito: _separado ? _colDebito : null,
            colCredito: _separado ? _colCredito : null,
            colCategoria: _colCategoria,
            positivosSonGasto: _positivosGasto,
            cuentaId: f.cuentaId,
          ),
        ),
      );
    }
    setState(() {
      _editandoColumnas = false;
      _armarRevision();
    });
  }

  void _limpiar() => setState(() {
    _tabla = null;
    _revision = null;
    _archivo = '';
    _error = null;
    _editandoColumnas = false;
  });

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final tema = Theme.of(context);
    final gris = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final fuentes = store.fuentesImportacion;
    final f = _fuente;
    final cuenta = store.cuentaDinero(f?.cuentaId);
    final mostrarColumnas =
        _tabla != null && _revision == null && (f?.columnas == null || _editandoColumnas);

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        Tarjeta(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '¿De dónde es el archivo?',
                  style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                if (fuentes.isEmpty) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: () async {
                        final nueva = await dialogoFuente(context, store);
                        if (nueva != null) setState(() => _fuenteId = nueva.id);
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Agregar banco o aplicación'),
                    ),
                  ),
                ] else ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final x in fuentes)
                        ChoiceChip(
                          avatar: Icon(iconoFuente(x.tipo), size: 18),
                          label: Text(x.nombre),
                          selected: x.id == f?.id,
                          onSelected: (_) {
                            _limpiar();
                            setState(() => _fuenteId = x.id);
                          },
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.add, size: 18),
                        label: const Text('Agregar'),
                        onPressed: () async {
                          final nueva = await dialogoFuente(context, store);
                          if (nueva != null) {
                            _limpiar();
                            setState(() => _fuenteId = nueva.id);
                          }
                        },
                      ),
                    ],
                  ),
                  if (f != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      [
                        f.tipo.nombre,
                        f.formato.nombre,
                        if (cuenta != null) 'a ${nombreCuentaDinero(cuenta)}',
                        f.columnas == null
                            ? 'las columnas se configuran con el primer archivo'
                            : 'columnas ya configuradas',
                      ].join(' · '),
                      style: gris,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed: _elegir,
                          icon: const Icon(Icons.upload_file, size: 18),
                          label: Text(
                            _tabla == null
                                ? 'Elegir archivo (${f.formato.nombre})'
                                : 'Elegir otro archivo',
                          ),
                        ),
                        TextButton(
                          onPressed: () => dialogoFuente(context, store, existente: f),
                          child: const Text('Editar'),
                        ),
                        if (_tabla != null) ...[
                          Icon(
                            Icons.description_outlined,
                            size: 18,
                            color: tema.colorScheme.primary,
                          ),
                          Text(_archivo, style: tema.textTheme.bodyMedium),
                          IconButton(
                            tooltip: 'Quitar archivo',
                            onPressed: _limpiar,
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: tema.textTheme.bodyMedium?.copyWith(color: colorEgreso)),
                ],
              ],
            ),
          ),
        ),
        if (mostrarColumnas) ...[const SizedBox(height: 12), _mapeo(tema, gris)],
        if (_revision != null && _revision!.isNotEmpty) ...[
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => setState(() {
                _revision = null;
                _editandoColumnas = true;
              }),
              icon: const Icon(Icons.view_column_outlined, size: 18),
              label: const Text('Cambiar columnas'),
            ),
          ),
          _Revision(
            key: ObjectKey(_revision),
            store: store,
            filas: _revision!,
            cuentaInicial: store.cuentaDinero(f?.cuentaId)?.id,
            onListo: _limpiar,
          ),
        ],
      ],
    );
  }

  Widget _mapeo(ThemeData tema, TextStyle? gris) {
    final columnas = _columnas;
    List<DropdownMenuItem<int?>> opciones() => [
      const DropdownMenuItem(value: null, child: Text('—')),
      for (var i = 0; i < columnas; i++)
        DropdownMenuItem(
          value: i,
          child: Text(
            '${letraColumna(i)} · ${_celda(_encabezados, i).isEmpty ? '(sin nombre)' : _celda(_encabezados, i)}',
          ),
        ),
    ];
    Widget selector(String etiqueta, int? valor, ValueChanged<int?> onCambio) => SizedBox(
      width: 240,
      child: DropdownButtonFormField<int?>(
        key: ValueKey('$etiqueta-$valor-$_filaEnc'),
        initialValue: valor != null && valor < columnas ? valor : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: etiqueta),
        items: opciones(),
        onChanged: (v) => setState(() => onCambio(v)),
      ),
    );
    final muestra = _tabla!.skip(_filaEnc + 1).take(5).toList();

    return Tarjeta(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '¿Qué columna es cada cosa?',
              style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Solo esta vez: queda guardado para ${_fuente?.nombre ?? 'la próxima'}.',
              style: gris,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: 160,
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    key: ValueKey('fila-$_filaEnc'),
                    initialValue: _filaEnc,
                    decoration: const InputDecoration(labelText: 'Encabezados en la Fila'),
                    items: [
                      for (var i = 0; i < _tabla!.length && i < 20; i++)
                        DropdownMenuItem(value: i, child: Text('${i + 1}')),
                    ],
                    onChanged: (v) => setState(() {
                      _filaEnc = v!;
                      _detectarColumnas();
                    }),
                  ),
                ),
                selector('Fecha', _colFecha, (v) => _colFecha = v),
                selector('Descripción', _colDescripcion, (v) => _colDescripcion = v),
                selector('Categoría (opcional)', _colCategoria, (v) => _colCategoria = v),
              ],
            ),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Una columna de monto')),
                ButtonSegment(value: true, label: Text('Débito y crédito separados')),
              ],
              selected: {_separado},
              onSelectionChanged: (s) => setState(() => _separado = s.first),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (_separado) ...[
                  selector('Débitos (gastos)', _colDebito, (v) => _colDebito = v),
                  selector('Créditos (ingresos)', _colCredito, (v) => _colCredito = v),
                ] else ...[
                  selector('Monto', _colMonto, (v) => _colMonto = v),
                  SizedBox(
                    width: 300,
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                      value: _positivosGasto,
                      onChanged: (v) => setState(() => _positivosGasto = v!),
                      title: const Text('Los montos positivos son gastos'),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            Text('Primeras filas del archivo', style: tema.textTheme.labelLarge),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 32,
                dataRowMinHeight: 28,
                dataRowMaxHeight: double.infinity,
                columnSpacing: 20,
                columns: [
                  for (var i = 0; i < columnas; i++)
                    DataColumn(
                      label: Text(
                        '${letraColumna(i)} ${_celda(_encabezados, i)}',
                        style: tema.textTheme.labelSmall,
                      ),
                    ),
                ],
                rows: [
                  for (final fila in muestra)
                    DataRow(
                      cells: [
                        for (var i = 0; i < columnas; i++)
                          DataCell(
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 220),
                              child: Text(_celda(fila, i), style: tema.textTheme.bodySmall),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _mapeoListo ? _verMovimientos : null,
                icon: const Icon(Icons.arrow_forward, size: 18),
                label: const Text('Ver movimientos'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Asistente con IA ─────────────────────────────

class _Asistente extends StatefulWidget {
  const _Asistente({required this.store});

  final FinanzasStore store;

  @override
  State<_Asistente> createState() => _AsistenteState();
}

class _AsistenteState extends State<_Asistente> with AutomaticKeepAliveClientMixin {
  final _texto = TextEditingController();
  Uint8List? _foto;
  String _tipoFoto = 'image/jpeg';
  bool _pensando = false;
  String? _error;
  List<FilaRevision>? _revision;

  FinanzasStore get store => widget.store;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _elegirFoto() async {
    final f = await elegirImagenOriginal();
    if (f == null) return;
    setState(() {
      _foto = f.bytes;
      _tipoFoto = switch (f.extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => 'image/jpeg',
      };
    });
  }

  Future<void> _analizar() async {
    setState(() {
      _pensando = true;
      _error = null;
    });
    try {
      final borradores = await analizarConIA(
        apiKey: store.claveGemini,
        texto: _texto.text,
        imagen: _foto,
        tipoImagen: _tipoFoto,
        categoriasGasto: store.categorias(TipoMovimiento.egreso),
        categoriasIngreso: store.categorias(TipoMovimiento.ingreso),
        metodos: store.metodosPago,
      );
      if (!mounted) return;
      setState(() {
        _revision = [
          for (final b in borradores)
            FilaRevision(
              fecha: b.fecha,
              tipo: b.tipo,
              monto: b.monto,
              descripcion: b.descripcion,
              categoria:
                  b.categoria ??
                  store.categoriaSugerida(b.descripcion, b.tipo) ??
                  _categoriaPorDefecto(store, b.tipo),
              metodo: b.metodo,
              moneda: b.moneda,
              confianza: b.confianza,
              duplicado: store.esDuplicado(
                fecha: b.fecha,
                tipo: b.tipo,
                monto: store.aPrincipal(b.monto, b.moneda),
              ),
            ),
        ];
        if (borradores.isEmpty) {
          _error = 'No encontré movimientos en eso. Probá describirlo de otra forma.';
        }
      });
    } on ErrorIA catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _pensando = false);
    }
  }

  void _limpiar() => setState(() {
    _texto.clear();
    _foto = null;
    _revision = null;
    _error = null;
  });

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final tema = Theme.of(context);
    final gris = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    if (store.claveGemini.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        children: [
          const Vacio(
            icono: Icons.auto_awesome_outlined,
            titulo: 'Conectá el asistente con tu clave de Gemini (gratis)',
          ),
          const SizedBox(height: 12),
          const Center(
            child: Text(
              '1. Entrá a aistudio.google.com/apikey con tu cuenta de Google.\n'
              '2. Tocá "Create API key" y copiala.\n'
              '3. Pegala acá abajo.',
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: CampoClaveGemini(store: store),
            ),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        Tarjeta(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.auto_awesome_outlined, color: tema.colorScheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Contale qué gastaste o recibiste',
                        style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Escribí o dictá (tecla Windows + H) algo como "ayer gasté 5 mil en el bus y '
                  '3,500 de café con SINPE, y hoy me pagaron 20 mil". También podés subir la foto '
                  'de una factura. Nada se registra hasta que lo revisés.',
                  style: gris,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _texto,
                  minLines: 3,
                  maxLines: 8,
                  spellCheckConfiguration: ortografia(),
                  textCapitalization: TextCapitalization.sentences,
                  contextMenuBuilder: menuConCorrecciones,
                  decoration: const InputDecoration(hintText: '¿Qué movimientos hiciste?'),
                  onChanged: (_) => setState(() {}),
                ),
                if (_foto != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.memory(
                          _foto!,
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(child: Text('Foto de la factura')),
                      IconButton(
                        tooltip: 'Quitar foto',
                        onPressed: () => setState(() => _foto = null),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pensando ? null : _elegirFoto,
                      icon: const Icon(Icons.receipt_long_outlined, size: 18),
                      label: Text(_foto == null ? 'Foto de factura' : 'Cambiar foto'),
                    ),
                    FilledButton.icon(
                      onPressed: _pensando || (_texto.text.trim().isEmpty && _foto == null)
                          ? null
                          : _analizar,
                      icon: _pensando
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.auto_awesome, size: 18),
                      label: Text(_pensando ? 'Analizando...' : 'Analizar'),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: tema.textTheme.bodyMedium?.copyWith(color: colorEgreso)),
                ],
              ],
            ),
          ),
        ),
        if (_revision != null && _revision!.isNotEmpty) ...[
          const SizedBox(height: 12),
          _Revision(key: ObjectKey(_revision), store: store, filas: _revision!, onListo: _limpiar),
        ],
      ],
    );
  }
}

/// Campo para pegar, cambiar o quitar la API key de Gemini (aquí y en Configuración).
class CampoClaveGemini extends StatefulWidget {
  const CampoClaveGemini({super.key, required this.store});

  final FinanzasStore store;

  @override
  State<CampoClaveGemini> createState() => _CampoClaveGeminiState();
}

class _CampoClaveGeminiState extends State<CampoClaveGemini> {
  late final _clave = TextEditingController(text: widget.store.claveGemini);
  bool _ver = false;

  @override
  void dispose() {
    _clave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final guardada = widget.store.claveGemini;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _clave,
          obscureText: !_ver,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: 'API Key de Gemini',
            hintText: 'AIza...',
            suffixIcon: IconButton(
              tooltip: _ver ? 'Ocultar' : 'Mostrar',
              onPressed: () => setState(() => _ver = !_ver),
              icon: Icon(_ver ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          children: [
            if (guardada.isNotEmpty)
              TextButton(
                onPressed: () async {
                  _clave.clear();
                  await widget.store.setClaveGemini('');
                  if (context.mounted) avisar(context, 'Clave quitada');
                },
                child: const Text('Quitar'),
              ),
            FilledButton(
              onPressed: _clave.text.trim().isEmpty || _clave.text.trim() == guardada
                  ? null
                  : () async {
                      await widget.store.setClaveGemini(_clave.text);
                      if (context.mounted) avisar(context, 'Clave guardada');
                    },
              child: const Text('Guardar clave'),
            ),
          ],
        ),
      ],
    );
  }
}

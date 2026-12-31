import 'package:flutter/material.dart';

import '../cashew/ventanas.dart';
import '../data/finanzas_store.dart';
import '../models/inventario.dart';
import '../models/movimiento.dart' show TipoCategoria, nuevoId;
import '../util/colores.dart';
import '../util/formato.dart';
import '../util/ortografia.dart';
import '../widgets/campos.dart';
import '../widgets/encabezado_pagina.dart';
import '../widgets/imagen.dart';
import '../widgets/retenido.dart' show MenuEditarEliminar;
import '../widgets/tarjeta_dato.dart';
import 'presupuestos_page.dart' show colorAlerta;
import '../widgets/boton_mas.dart';
import '../widgets/tarjeta.dart';

const _colorInventario = Color(0xFF0D9488);

Color colorEstadoArticulo(EstadoArticulo e) => switch (e) {
  EstadoArticulo.enUso => colorIngreso,
  EstadoArticulo.guardado => const Color(0xFF64748B),
  EstadoArticulo.prestado => colorAlerta,
  EstadoArticulo.danado => colorEgreso,
};

IconData iconoCategoriaInventario(String c) => switch (c) {
  'Electrónica' => Icons.devices_other_outlined,
  'Hogar' => Icons.home_outlined,
  'Muebles' => Icons.chair_outlined,
  'Ropa y accesorios' => Icons.checkroom_outlined,
  'Herramientas' => Icons.handyman_outlined,
  'Vehículo' => Icons.directions_car_outlined,
  'Deporte' => Icons.sports_soccer_outlined,
  'Documentos' => Icons.description_outlined,
  _ => Icons.inventory_2_outlined,
};

/// Inventario personal: lo que tenés, cuánto vale, dónde está y a quién se lo prestaste.
class InventarioPage extends StatefulWidget {
  const InventarioPage({super.key, required this.store});

  final FinanzasStore store;

  @override
  State<InventarioPage> createState() => _InventarioPageState();
}

class _InventarioPageState extends State<InventarioPage> {
  final _buscar = TextEditingController();
  EstadoArticulo? _estado;
  String? _categoria;

  FinanzasStore get store => widget.store;

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  bool _coincide(Articulo a) {
    if (_estado != null && a.estado != _estado) return false;
    if (_categoria != null && a.categoria != _categoria) return false;
    final q = _buscar.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [
      a.nombre,
      a.marca,
      a.serie,
      a.ubicacion,
      a.prestadoA,
      a.nota,
      a.categoria,
    ].any((t) => t.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final todos = store.inventario;
    final lista = todos.where(_coincide).toList();
    int cuantos(EstadoArticulo e) => todos.where((a) => a.estado == e).length;
    final prestados = todos.where((a) => a.estado == EstadoArticulo.prestado).toList();
    final categoriasUsadas = {for (final a in todos) a.categoria}.toList()..sort();

    return ConBotonMas(
      tooltip: 'Nuevo artículo',
      onPressed: () => dialogoArticulo(context, store),
      child: Column(
        children: [
          EncabezadoPagina(
            titulo: 'Inventario Personal',
            subtitulo: 'Lo que tenés, cuánto vale y dónde está',
            store: store,
            conMes: false,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 96),
              children: [
                FilaTarjetas(
                  anchoMinimo: 180,
                  children: [
                    TarjetaDato(
                      titulo: 'Artículos',
                      valor: '${todos.length}',
                      icono: Icons.inventory_2_outlined,
                      color: _colorInventario,
                      detalle:
                          '${cuantos(EstadoArticulo.enUso)} en uso · '
                          '${cuantos(EstadoArticulo.guardado)} guardados',
                    ),
                    TarjetaDato(
                      titulo: 'Valor Total',
                      valor: dinero(store.valorInventario),
                      icono: Icons.sell_outlined,
                      color: colorIngreso,
                    ),
                    TarjetaDato(
                      titulo: 'Prestados',
                      valor: '${prestados.length}',
                      icono: Icons.handshake_outlined,
                      color: colorAlerta,
                      detalle: prestados.isEmpty
                          ? 'Nada prestado'
                          : prestados
                                .map(
                                  (a) => a.prestadoA.isEmpty
                                      ? a.nombre
                                      : '${a.nombre} (${a.prestadoA})',
                                )
                                .join(', '),
                    ),
                    TarjetaDato(
                      titulo: 'Dañados',
                      valor: '${cuantos(EstadoArticulo.danado)}',
                      icono: Icons.build_circle_outlined,
                      color: colorEgreso,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 260,
                      child: TextField(
                        controller: _buscar,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          isDense: true,
                          prefixIcon: const Icon(Icons.search, size: 20),
                          hintText: 'Buscar',
                          suffixIcon: _buscar.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Limpiar',
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () => setState(_buscar.clear),
                                ),
                        ),
                      ),
                    ),
                    ChoiceChip(
                      label: Text('Todos (${todos.length})'),
                      selected: _estado == null,
                      onSelected: (_) => setState(() => _estado = null),
                    ),
                    for (final e in EstadoArticulo.values)
                      ChoiceChip(
                        label: Text('${e.nombre} (${cuantos(e)})'),
                        selected: _estado == e,
                        onSelected: (_) => setState(() => _estado = _estado == e ? null : e),
                      ),
                    if (categoriasUsadas.length > 1)
                      DropdownButton<String?>(
                        value: _categoria,
                        hint: const Text('Categoría'),
                        underline: const SizedBox.shrink(),
                        borderRadius: BorderRadius.circular(16),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('Todas las categorías')),
                          for (final c in categoriasUsadas)
                            DropdownMenuItem(value: c, child: Text(c)),
                        ],
                        onChanged: (v) => setState(() => _categoria = v),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (lista.isEmpty)
                  Vacio(
                    icono: Icons.inventory_2_outlined,
                    titulo: todos.isEmpty ? 'Tu inventario está vacío' : 'No hay artículos así',
                    detalle: todos.isEmpty
                        ? 'Anotá tus cosas de valor: la foto, el número de serie y dónde están '
                              'te sirven para garantías, seguros o si se pierden.'
                        : null,
                  )
                else
                  LayoutBuilder(
                    builder: (context, c) {
                      final columnas = (c.maxWidth / 260).floor().clamp(1, 5);
                      final ancho = (c.maxWidth - 12 * (columnas - 1)) / columnas;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final a in lista)
                            SizedBox(
                              width: ancho,
                              child: _TarjetaArticulo(store: store, articulo: a),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaArticulo extends StatelessWidget {
  const _TarjetaArticulo({required this.store, required this.articulo});

  final FinanzasStore store;
  final Articulo articulo;

  @override
  Widget build(BuildContext context) {
    final a = articulo;
    final tema = Theme.of(context);
    final gris = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final color = colorEstadoArticulo(a.estado);
    return Tarjeta(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ImagenGuardada(
            store: store,
            nombre: a.imagen,
            alto: 150,
            icono: iconoCategoriaInventario(a.categoria),
          ),
          InkWell(
            onTap: () => dialogoArticulo(context, store, existente: a),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 4, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          a.nombre,
                          style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      MenuEditarEliminar(
                        onEditar: () => dialogoArticulo(context, store, existente: a),
                        onEliminar: () async {
                          if (await confirmar(
                            context,
                            titulo: 'Eliminar Artículo',
                            mensaje: '¿Eliminar "${a.nombre}" del inventario?',
                          )) {
                            await store.eliminarArticulo(a.id);
                          }
                        },
                      ),
                    ],
                  ),
                  Text([a.categoria, if (a.marca.isNotEmpty) a.marca].join(' · '), style: gris),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(26),
                          ),
                          child: Text(
                            a.estado == EstadoArticulo.prestado && a.prestadoA.isNotEmpty
                                ? 'Prestado a ${a.prestadoA}'
                                : a.estado.nombre,
                            style: tema.textTheme.labelSmall?.copyWith(
                              color: color,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (a.valor > 0)
                          Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: Text(
                              dinero(a.valor),
                              style: tema.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (a.ubicacion.isNotEmpty || a.serie.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      [
                        if (a.ubicacion.isNotEmpty) '📍 ${a.ubicacion}',
                        if (a.serie.isNotEmpty) 'Serie ${a.serie}',
                      ].join(' · '),
                      style: gris,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> dialogoArticulo(BuildContext context, FinanzasStore store, {Articulo? existente}) =>
    abrirFormulario<void>(
      context: context,
      builder: (_) => _ArticuloDialog(store: store, existente: existente),
    );

class _ArticuloDialog extends StatefulWidget {
  const _ArticuloDialog({required this.store, this.existente});

  final FinanzasStore store;
  final Articulo? existente;

  @override
  State<_ArticuloDialog> createState() => _ArticuloDialogState();
}

class _ArticuloDialogState extends State<_ArticuloDialog> {
  final _form = GlobalKey<FormState>();
  late final Articulo? e = widget.existente;
  late final _nombre = TextEditingController(text: e?.nombre ?? '');
  late final _marca = TextEditingController(text: e?.marca ?? '');
  late final _serie = TextEditingController(text: e?.serie ?? '');
  late final _valor = TextEditingController(text: textoMonto(e?.valor));
  late final _ubicacion = TextEditingController(text: e?.ubicacion ?? '');
  late final _prestadoA = TextEditingController(text: e?.prestadoA ?? '');
  late final _nota = TextEditingController(text: e?.nota ?? '');
  late String _categoria = e?.categoria ?? 'Electrónica';
  late EstadoArticulo _estado = e?.estado ?? EstadoArticulo.enUso;
  late DateTime? _fecha = e?.fechaAdquisicion;
  late final _imagen = ImagenEnEdicion(e?.imagen);
  bool _guardando = false;

  @override
  void dispose() {
    for (final c in [_nombre, _marca, _serie, _valor, _ubicacion, _prestadoA, _nota]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_guardando || !_form.currentState!.validate()) return;
    setState(() => _guardando = true);
    await widget.store.guardarArticulo(
      Articulo(
        id: e?.id ?? nuevoId(),
        nombre: _nombre.text.trim(),
        categoria: _categoria,
        marca: _marca.text.trim(),
        serie: _serie.text.trim(),
        estado: _estado,
        valor: leerMonto(_valor.text) ?? 0,
        fechaAdquisicion: _fecha,
        ubicacion: _ubicacion.text.trim(),
        prestadoA: _estado == EstadoArticulo.prestado ? _prestadoA.text.trim() : '',
        nota: _nota.text.trim(),
        imagen: await _imagen.confirmar(widget.store),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _nuevaCategoria() async {
    final control = TextEditingController();
    final nombre = await abrirVentana<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva Categoría'),
        content: TextField(
          controller: control,
          autofocus: true,
          spellCheckConfiguration: ortografia(),
          textCapitalization: TextCapitalization.sentences,
          contextMenuBuilder: menuConCorrecciones,
          decoration: const InputDecoration(hintText: 'Ej: Cocina, Juegos'),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, control.text.trim()),
            child: const Text('Agregar'),
          ),
        ],
      ),
    );
    control.dispose();
    if (nombre == null || nombre.isEmpty) return;
    await widget.store.agregarCategoriaEn(TipoCategoria.inventario, nombre);
    setState(() => _categoria = nombre);
  }

  @override
  Widget build(BuildContext context) {
    final categorias = {...widget.store.categoriasInventario, _categoria}.toList();
    Widget texto(TextEditingController c, String etiqueta, {String? ejemplo}) => TextFormField(
      controller: c,
      spellCheckConfiguration: ortografia(),
      textCapitalization: TextCapitalization.sentences,
      contextMenuBuilder: menuConCorrecciones,
      decoration: InputDecoration(labelText: etiqueta, hintText: ejemplo),
    );
    return DialogoFormulario(
      titulo: e == null ? 'Nuevo artículo' : 'Editar artículo',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CampoImagen(store: widget.store, imagen: _imagen, alto: 180),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nombre,
              autofocus: e == null,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: const InputDecoration(
                labelText: 'Nombre',
                hintText: 'Ej: Laptop, Bicicleta',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Poné un nombre' : null,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey(_categoria),
                    initialValue: _categoria,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Categoría'),
                    items: [
                      for (final c in categorias)
                        DropdownMenuItem(
                          value: c,
                          child: Row(
                            children: [
                              Icon(iconoCategoriaInventario(c), size: 18),
                              const SizedBox(width: 8),
                              Flexible(child: Text(c)),
                            ],
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _categoria = v!),
                  ),
                ),
                IconButton(
                  tooltip: 'Nueva categoría',
                  onPressed: _nuevaCategoria,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 16),
            texto(_marca, 'Marca y modelo (opcional)', ejemplo: 'Ej: Lenovo IdeaPad 3'),
            const SizedBox(height: 16),
            texto(_serie, 'Número de serie (opcional)', ejemplo: 'Serie, IMEI o placa'),
            const SizedBox(height: 16),
            Text('Estado', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in EstadoArticulo.values)
                  ChoiceChip(
                    label: Text(s.nombre),
                    selected: _estado == s,
                    onSelected: (_) => setState(() => _estado = s),
                  ),
              ],
            ),
            if (_estado == EstadoArticulo.prestado) ...[
              const SizedBox(height: 16),
              texto(_prestadoA, 'Prestado a', ejemplo: '¿A quién se lo prestaste?'),
            ],
            const SizedBox(height: 16),
            CampoMonto(controller: _valor, etiqueta: 'Valor (opcional)', opcional: true),
            const SizedBox(height: 16),
            texto(_ubicacion, 'Ubicación (opcional)', ejemplo: 'Ej: Closet del cuarto'),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _fecha == null
                      ? OutlinedButton.icon(
                          onPressed: () => setState(() => _fecha = hoySinHora()),
                          icon: const Icon(Icons.event, size: 18),
                          label: const Text('Agregar fecha de compra'),
                        )
                      : CampoFecha(
                          etiqueta: 'Fecha de compra',
                          fecha: _fecha!,
                          onCambio: (f) => setState(() => _fecha = f),
                        ),
                ),
                if (_fecha != null)
                  IconButton(
                    tooltip: 'Quitar fecha',
                    onPressed: () => setState(() => _fecha = null),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            texto(_nota, 'Nota (opcional)', ejemplo: 'Garantía, factura, accesorios...'),
            BotonesFormulario(
              onGuardar: _guardando ? null : _guardar,
              onCancelar: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

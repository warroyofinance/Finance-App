import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../cashew/ventanas.dart';
import '../../util/ortografia.dart';
import '../../data/finanzas_store.dart';
import '../../models/financiero.dart';
import '../../models/movimiento.dart';
import '../../util/colores.dart';
import '../../util/formato.dart';
import '../../models/cuenta.dart';
import '../../widgets/campos.dart';
import '../../widgets/cuentas.dart';
import '../../widgets/imagen.dart';
import '../../widgets/retenido.dart';
import '../../widgets/tarjeta_dato.dart';
import '../presupuestos_page.dart' show colorAlerta;
import '../../widgets/boton_mas.dart';
import '../../widgets/tarjeta.dart';

const _colorCompra = Color(0xFFDB2777);

String nombrePrioridad(PrioridadCompra p) => switch (p) {
  PrioridadCompra.alta => 'Alta',
  PrioridadCompra.media => 'Media',
  PrioridadCompra.baja => 'Baja',
};

Color colorPrioridad(PrioridadCompra p) => switch (p) {
  PrioridadCompra.alta => colorEgreso,
  PrioridadCompra.media => colorAlerta,
  PrioridadCompra.baja => const Color(0xFF64748B),
};

/// Compras que querés hacer: por comprar, a futuro y ya compradas.
class ComprasView extends StatefulWidget {
  const ComprasView({super.key, required this.store});

  final FinanzasStore store;

  @override
  State<ComprasView> createState() => _ComprasViewState();
}

class _ComprasViewState extends State<ComprasView> {
  EstadoCompra? _filtro = EstadoCompra.porComprar;

  FinanzasStore get store => widget.store;

  @override
  Widget build(BuildContext context) {
    final todas = store.compras;
    final porComprar = todas.where((c) => c.estado == EstadoCompra.porComprar).toList();
    final compradasMes = todas.where(
      (c) =>
          c.estado == EstadoCompra.comprada &&
          c.fechaCompra != null &&
          store.enMes(c.fechaCompra!, DateTime.now()),
    );
    final lista = todas.where((c) => _filtro == null || c.estado == _filtro).toList()
      ..sort((a, b) {
        if (a.estado == EstadoCompra.comprada && b.estado == EstadoCompra.comprada) {
          return (b.fechaCompra ?? DateTime(0)).compareTo(a.fechaCompra ?? DateTime(0));
        }
        final p = a.prioridad.index.compareTo(b.prioridad.index);
        return p != 0
            ? p
            : (a.fechaDeseada ?? DateTime(9999)).compareTo(b.fechaDeseada ?? DateTime(9999));
      });

    int cuenta(EstadoCompra? e) => todas.where((c) => e == null || c.estado == e).length;

    return ConBotonMas(
      tooltip: 'Nueva compra',
      onPressed: () => abrirFormulario<void>(
        context: context,
        builder: (_) => _CompraDialog(store: store),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
        children: [
          FilaTarjetas(
            anchoMinimo: 180,
            children: [
              TarjetaDato(
                titulo: 'Por Comprar',
                valor: dinero(porComprar.fold(0, (s, c) => s + c.precio)),
                icono: Icons.shopping_bag_outlined,
                color: _colorCompra,
                detalle: '${porComprar.length} ${porComprar.length == 1 ? 'compra' : 'compras'}',
              ),
              TarjetaDato(
                titulo: 'Ahorrado para Compras',
                valor: dinero(porComprar.fold(0, (s, c) => s + c.ahorrado)),
                icono: Icons.savings_outlined,
                color: colorIngreso,
              ),
              TarjetaDato(
                titulo: 'Faltante',
                valor: dinero(porComprar.fold(0, (s, c) => s + c.faltante)),
                icono: Icons.hourglass_bottom,
                color: colorAlerta,
              ),
              TarjetaDato(
                titulo: 'Comprado Este Mes',
                valor: dinero(compradasMes.fold(0, (s, c) => s + (c.precioFinal ?? c.precio))),
                icono: Icons.check_circle_outline,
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
              for (final (e, nombre) in [
                (null, 'Todas'),
                (EstadoCompra.porComprar, 'Por comprar'),
                (EstadoCompra.aFuturo, 'A futuro'),
                (EstadoCompra.comprada, 'Compradas'),
              ])
                ChoiceChip(
                  label: Text('$nombre (${cuenta(e)})'),
                  selected: _filtro == e,
                  onSelected: (_) => setState(() => _filtro = e),
                ),
              const SizedBox(width: 8),
            ],
          ),
          const SizedBox(height: 16),
          if (lista.isEmpty)
            Vacio(
              icono: Icons.shopping_bag_outlined,
              titulo: todas.isEmpty ? 'Todavía no tenés compras planeadas' : 'Nada en esta lista',
              detalle: todas.isEmpty
                  ? 'Anotá lo que querés comprar, cuánto cuesta y cuánto llevás ahorrado.'
                  : null,
            )
          else
            LayoutBuilder(
              builder: (context, c) {
                // Tarjetas angostas (la foto la ocupa a lo ancho, sin franjas a los lados).
                final columnas = ((c.maxWidth + 12) / 292).floor().clamp(1, 8);
                final ancho = math.min(
                  columnas == 1 ? 340.0 : 320.0,
                  (c.maxWidth - 12 * (columnas - 1)) / columnas,
                );
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final compra in lista)
                      SizedBox(
                        width: ancho,
                        child: _TarjetaCompra(store: store, compra: compra),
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

class _TarjetaCompra extends StatelessWidget {
  const _TarjetaCompra({required this.store, required this.compra});

  final FinanzasStore store;
  final Compra compra;

  @override
  Widget build(BuildContext context) {
    final c = compra;
    final tema = Theme.of(context);
    final comprada = c.estado == EstadoCompra.comprada;
    final colorP = colorPrioridad(c.prioridad);
    return Tarjeta(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (c.imagen != null)
            ImagenGuardada(store: store, nombre: c.imagen, alto: 300, ajustada: true),
          _contenido(context, c, tema, comprada, colorP),
          if (c.link.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => abrirEnlace(context, c.link),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Abrir enlace de compra'),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _contenido(BuildContext context, Compra c, ThemeData tema, bool comprada, Color colorP) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 6, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  c.nombre,
                  style: tema.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    decoration: comprada ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
              if (!comprada)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: colorP.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Text(
                    nombrePrioridad(c.prioridad),
                    style: tema.textTheme.labelSmall?.copyWith(color: colorP),
                  ),
                ),
              PopupMenuButton<String>(
                tooltip: 'Opciones',
                onSelected: (v) => _opcion(context, v),
                itemBuilder: (_) => [
                  if (!comprada) const PopupMenuItem(value: 'editar', child: Text('Editar')),
                  if (c.estado == EstadoCompra.porComprar)
                    const PopupMenuItem(value: 'futuro', child: Text('Pasar a "A futuro"')),
                  if (c.estado == EstadoCompra.aFuturo)
                    const PopupMenuItem(value: 'porComprar', child: Text('Pasar a "Por comprar"')),
                  const PopupMenuItem(value: 'eliminar', child: Text('Eliminar')),
                ],
              ),
            ],
          ),
          Text(
            [
              if (c.categoria.isNotEmpty) c.categoria,
              if (comprada && c.fechaCompra != null)
                'Comprada el ${fechaCorta(c.fechaCompra!)}'
              else if (c.fechaDeseada != null)
                'Para el ${fechaCorta(c.fechaDeseada!)}',
            ].join(' · '),
            style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          if (comprada) ...[
            Text(
              dinero(c.precioFinal ?? c.precio),
              style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (c.precioFinal != null && c.precioFinal != c.precio)
              Text(
                c.precioFinal! < c.precio
                    ? 'Ahorraste ${dinero(c.precio - c.precioFinal!)} vs. lo estimado'
                    : 'Costó ${dinero(c.precioFinal! - c.precio)} más de lo estimado',
                style: tema.textTheme.bodySmall?.copyWith(
                  color: c.precioFinal! < c.precio ? colorIngreso : colorEgreso,
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () async {
                  if (await confirmar(
                    context,
                    titulo: 'Deshacer Compra',
                    accion: 'Deshacer',
                    mensaje: 'Vuelve a "Por comprar" y se borra el gasto registrado.',
                  )) {
                    await store.deshacerCompra(c.id);
                  }
                },
                child: const Text('Deshacer'),
              ),
            ),
          ] else ...[
            Text(
              dinero(c.precio),
              style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: BarraProgreso(valor: c.ahorrado / c.precio, color: colorIngreso),
            ),
            const SizedBox(height: 6),
            Text(
              c.faltante <= 0
                  ? '¡Ya tenés todo ahorrado!'
                  : 'Ahorrado ${dinero(c.ahorrado)} · faltan ${dinero(c.faltante)}',
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _ajustarAhorro(context),
                  icon: const Icon(Icons.savings_outlined, size: 18),
                  label: const Text('Ahorrado'),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => _comprar(context),
                  icon: const Icon(Icons.shopping_cart_checkout, size: 18),
                  label: const Text('Comprar'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _opcion(BuildContext context, String v) async {
    final c = compra;
    switch (v) {
      case 'editar':
        await abrirFormulario<void>(
          context: context,
          builder: (_) => _CompraDialog(store: store, existente: c),
        );
      case 'futuro':
        await store.guardarCompra(c.copiar(estado: EstadoCompra.aFuturo));
      case 'porComprar':
        await store.guardarCompra(c.copiar(estado: EstadoCompra.porComprar));
      case 'eliminar':
        if (await confirmar(
          context,
          titulo: 'Eliminar Compra',
          mensaje: c.estado == EstadoCompra.comprada
              ? '¿Eliminar "${c.nombre}" de la lista? El gasto registrado se conserva en Movimientos.'
              : '¿Eliminar "${c.nombre}"?',
        )) {
          await store.eliminarCompra(c.id);
        }
    }
  }

  /// Actualiza cuánto llevás ahorrado para esta compra (es solo seguimiento, no mueve dinero).
  Future<void> _ajustarAhorro(BuildContext context) async {
    final ctrl = TextEditingController(text: textoMonto(compra.ahorrado));
    final valor = await abrirFormulario<double>(
      context: context,
      builder: (ctx) => DialogoFormulario(
        titulo: 'Ahorrado para ${compra.nombre}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '¿Cuánto llevás juntado para esta compra? '
              'Es solo para seguimiento; no mueve dinero de tu disponible.',
            ),
            const SizedBox(height: 16),
            CampoMonto(
              controller: ctrl,
              etiqueta: 'Monto ahorrado',
              autofocus: true,
              opcional: true,
              onSubmitted: () => Navigator.pop(ctx, leerMonto(ctrl.text) ?? 0),
            ),
            BotonesFormulario(
              onGuardar: () => Navigator.pop(ctx, leerMonto(ctrl.text) ?? 0),
              onCancelar: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (valor != null && valor >= 0) await store.guardarCompra(compra.copiar(ahorrado: valor));
  }

  Future<void> _comprar(BuildContext context) async {
    final precio = TextEditingController(text: textoMonto(compra.precio));
    final form = GlobalKey<FormState>();
    var fecha = hoySinHora();
    final cats = store.categorias(TipoMovimiento.egreso);
    var categoria = cats.firstWhere(
      (c) => c.toLowerCase() == compra.categoria.toLowerCase(),
      orElse: () => cats.last,
    );
    final ultimo = store.recientes(1).firstOrNull;
    String? cuentaId = store.cuentaDinero(ultimo?.cuentaId)?.id;
    MetodoPago? metodo = ultimo?.metodo;
    final ok = await abrirFormulario<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => DialogoFormulario(
          titulo: 'Comprar ${compra.nombre}',
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Se registra el gasto en Movimientos.'),
                const SizedBox(height: 16),
                CampoMonto(controller: precio, etiqueta: 'Precio final'),
                const SizedBox(height: 16),
                CampoFecha(
                  etiqueta: 'Fecha de compra',
                  fecha: fecha,
                  onCambio: (f) => setState(() => fecha = f),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: categoria,
                  decoration: const InputDecoration(labelText: 'Categoría del Gasto'),
                  items: [for (final c in cats) DropdownMenuItem(value: c, child: Text(c))],
                  onChanged: (v) => setState(() => categoria = v!),
                ),
                const SizedBox(height: 16),
                CamposCuentaMetodo(
                  store: store,
                  cuentaId: cuentaId,
                  metodo: metodo,
                  etiquetaCuenta: 'Salió de',
                  onCuenta: (v) => setState(() => cuentaId = v),
                  onMetodo: (v) => setState(() => metodo = v),
                ),
                BotonesFormulario(
                  textoGuardar: 'Comprada',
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
    final valor = leerMonto(precio.text);
    precio.dispose();
    if (ok != true || valor == null) return;
    await store.marcarComprada(
      compra.id,
      precio: valor,
      fecha: fecha,
      categoria: categoria,
      cuentaId: cuentaId,
      metodo: metodo,
    );
    if (context.mounted) avisar(context, '${compra.nombre}: gasto registrado en Movimientos');
  }
}

class _CompraDialog extends StatefulWidget {
  const _CompraDialog({required this.store, this.existente});

  final FinanzasStore store;
  final Compra? existente;

  @override
  State<_CompraDialog> createState() => _CompraDialogState();
}

class _CompraDialogState extends State<_CompraDialog> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.existente?.nombre ?? '');
  late String _categoria = widget.existente?.categoria ?? '';
  late final _precio = TextEditingController(text: textoMonto(widget.existente?.precio));
  late final _ahorrado = TextEditingController(text: textoMonto(widget.existente?.ahorrado));
  late final _nota = TextEditingController(text: widget.existente?.nota ?? '');
  late final _link = TextEditingController(text: widget.existente?.link ?? '');
  late PrioridadCompra _prioridad = widget.existente?.prioridad ?? PrioridadCompra.media;
  late DateTime? _fecha = widget.existente?.fechaDeseada;
  late bool _aFuturo = widget.existente?.estado == EstadoCompra.aFuturo;
  late final _imagen = ImagenEnEdicion(widget.existente?.imagen);

  @override
  void dispose() {
    _nombre.dispose();
    _precio.dispose();
    _ahorrado.dispose();
    _nota.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final e = widget.existente;
    final comprada = e?.estado == EstadoCompra.comprada;
    await widget.store.guardarCompra(
      Compra(
        id: e?.id ?? nuevoId(),
        nombre: _nombre.text.trim(),
        categoria: _categoria,
        prioridad: _prioridad,
        precio: leerMonto(_precio.text)!,
        ahorrado: leerMonto(_ahorrado.text) ?? 0,
        fechaDeseada: _fecha,
        // Editar una compra ya hecha no la devuelve a la lista (conserva su gasto).
        estado: comprada
            ? EstadoCompra.comprada
            : (_aFuturo ? EstadoCompra.aFuturo : EstadoCompra.porComprar),
        precioFinal: comprada ? e!.precioFinal : null,
        fechaCompra: comprada ? e!.fechaCompra : null,
        movimientoId: comprada ? e!.movimientoId : null,
        nota: _nota.text.trim(),
        link: _link.text.trim(),
        imagen: await _imagen.confirmar(widget.store),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return DialogoFormulario(
      titulo: widget.existente == null ? 'Nueva compra' : 'Editar compra',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CampoImagen(store: widget.store, imagen: _imagen, alto: 160),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nombre,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: '¿Qué Querés Comprar?',
                hintText: 'Ej: Celular nuevo',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Escribí qué es' : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _categoria,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Categoría'),
              items: [
                const DropdownMenuItem(value: '', child: Text('Sin categoría')),
                for (final c in {
                  ...widget.store.categoriasDe(TipoCategoria.compra),
                  if (_categoria.isNotEmpty) _categoria,
                })
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (v) => setState(() => _categoria = v ?? ''),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: CampoMonto(controller: _precio, etiqueta: 'Precio estimado'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CampoMonto(controller: _ahorrado, etiqueta: 'Ya ahorrado', opcional: true),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Prioridad', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            SegmentedButton<PrioridadCompra>(
              segments: [
                for (final p in PrioridadCompra.values)
                  ButtonSegment(value: p, label: Text(nombrePrioridad(p))),
              ],
              selected: {_prioridad},
              onSelectionChanged: (s) => setState(() => _prioridad = s.first),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _fecha == null
                      ? OutlinedButton.icon(
                          onPressed: () => setState(() => _fecha = hoySinHora()),
                          icon: const Icon(Icons.event, size: 18),
                          label: const Text('Agregar fecha deseada'),
                        )
                      : CampoFecha(
                          etiqueta: 'Fecha deseada',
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
            const SizedBox(height: 8),
            if (widget.existente?.estado != EstadoCompra.comprada)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Es para más adelante (A futuro)'),
                value: _aFuturo,
                onChanged: (v) => setState(() => _aFuturo = v),
              ),
            TextFormField(
              controller: _link,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Link de Compra (Opcional)',
                hintText: 'https://...',
                prefixIcon: Icon(Icons.link),
              ),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return null;
                final u = Uri.tryParse(t.startsWith('http') ? t : 'https://$t');
                return u == null || !u.host.contains('.') ? 'El enlace no es válido' : null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nota,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: const InputDecoration(labelText: 'Nota (Opcional)'),
            ),
            BotonesFormulario(onGuardar: _guardar, onCancelar: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

/// Abre un enlace en el navegador (agrega https:// si falta).
Future<void> abrirEnlace(BuildContext context, String enlace) async {
  final t = enlace.trim();
  final uri = Uri.tryParse(t.startsWith('http') ? t : 'https://$t');
  final ok = uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) avisar(context, 'No se pudo abrir el enlace');
}

import 'package:flutter/material.dart';

import '../cashew/ventanas.dart';
import '../data/finanzas_store.dart';
import '../models/apunte.dart';
import '../models/movimiento.dart' show nuevoId;
import '../util/colores.dart';
import '../util/formato.dart';
import '../util/ortografia.dart';
import '../widgets/boton_mas.dart';
import '../widgets/campos.dart';
import '../widgets/encabezado_pagina.dart';
import '../widgets/retenido.dart' show MenuEditarEliminar;
import '../widgets/tarjeta_dato.dart' show Vacio;
import 'presupuestos_page.dart' show colorAlerta;
import '../widgets/tarjeta.dart';

Color colorPrioridadApunte(PrioridadApunte p) => switch (p) {
  PrioridadApunte.alta => colorEgreso,
  PrioridadApunte.media => colorAlerta,
  PrioridadApunte.baja => const Color(0xFF64748B),
};

/// Apuntes: notas sobre próximos pagos, movimientos o recordatorios financieros.
class ApuntesPage extends StatefulWidget {
  const ApuntesPage({super.key, required this.store});

  final FinanzasStore store;

  @override
  State<ApuntesPage> createState() => _ApuntesPageState();
}

class _ApuntesPageState extends State<ApuntesPage> {
  bool _completados = false;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final todos = store.apuntes;
    final pendientes = todos.where((a) => !a.completado).toList();
    final hechos = todos.where((a) => a.completado).toList();
    final lista = _completados ? hechos : pendientes;
    return ConBotonMas(
      tooltip: 'Nuevo apunte',
      onPressed: () => dialogoApunte(context, store),
      child: Column(
        children: [
          EncabezadoPagina(titulo: 'Apuntes', store: store, conMes: false),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, espacioBotonMas),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text('Pendientes (${pendientes.length})'),
                      selected: !_completados,
                      onSelected: (_) => setState(() => _completados = false),
                    ),
                    ChoiceChip(
                      label: Text('Completados (${hechos.length})'),
                      selected: _completados,
                      onSelected: (_) => setState(() => _completados = true),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (lista.isEmpty)
                  Vacio(
                    icono: Icons.sticky_note_2_outlined,
                    titulo: _completados
                        ? 'Nada completado todavía'
                        : 'No tenés apuntes pendientes',
                  )
                else
                  for (final a in lista)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TarjetaApunte(store: store, apunte: a),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Un apunte con su casilla de completado (en la página y en Inicio).
class TarjetaApunte extends StatelessWidget {
  const TarjetaApunte({
    super.key,
    required this.store,
    required this.apunte,
    this.compacta = false,
  });

  final FinanzasStore store;
  final Apunte apunte;
  final bool compacta;

  @override
  Widget build(BuildContext context) {
    final a = apunte;
    final tema = Theme.of(context);
    final hoy = hoySinHora();
    final rec = a.recordatorio;
    final vencido = rec != null && !a.completado && rec.isBefore(hoy);
    final color = colorPrioridadApunte(a.prioridad);
    final contenido = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: a.completado,
          onChanged: (v) => store.guardarApunte(a.copiar(completado: v ?? false)),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.titulo,
                  style: tema.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    decoration: a.completado ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (a.descripcion.isNotEmpty && !compacta) ...[
                  const SizedBox(height: 2),
                  Text(a.descripcion, style: tema.textTheme.bodyMedium),
                ],
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (rec != null)
                      Text(
                        '${vencido ? '⚠ ' : ''}${fechaCorta(rec)}',
                        style: tema.textTheme.bodySmall?.copyWith(
                          color: vencido ? colorEgreso : tema.colorScheme.onSurfaceVariant,
                          fontWeight: vencido ? FontWeight.w600 : null,
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Text(
                        a.prioridad.nombre,
                        style: tema.textTheme.labelSmall?.copyWith(color: color),
                      ),
                    ),
                    if (a.categoria.isNotEmpty) Text(a.categoria, style: tema.textTheme.bodySmall),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (!compacta)
          MenuEditarEliminar(
            onEditar: () => dialogoApunte(context, store, existente: a),
            onEliminar: () async {
              if (await confirmar(
                context,
                titulo: 'Eliminar Apunte',
                mensaje: '¿Eliminar "${a.titulo}"?',
              )) {
                await store.eliminarApunte(a.id);
              }
            },
          ),
      ],
    );
    if (compacta) {
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => dialogoApunte(context, store, existente: a),
        child: contenido,
      );
    }
    return Tarjeta(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => dialogoApunte(context, store, existente: a),
        child: Padding(padding: const EdgeInsets.only(left: 4), child: contenido),
      ),
    );
  }
}

Future<void> dialogoApunte(BuildContext context, FinanzasStore store, {Apunte? existente}) =>
    abrirFormulario<void>(
      context: context,
      builder: (_) => _ApunteDialog(store: store, existente: existente),
    );

class _ApunteDialog extends StatefulWidget {
  const _ApunteDialog({required this.store, this.existente});

  final FinanzasStore store;
  final Apunte? existente;

  @override
  State<_ApunteDialog> createState() => _ApunteDialogState();
}

class _ApunteDialogState extends State<_ApunteDialog> {
  final _form = GlobalKey<FormState>();
  late final Apunte? e = widget.existente;
  late final _titulo = TextEditingController(text: e?.titulo ?? '');
  late final _descripcion = TextEditingController(text: e?.descripcion ?? '');
  late final _categoria = TextEditingController(text: e?.categoria ?? '');
  late DateTime _fecha = e?.fecha ?? hoySinHora();
  late DateTime? _recordatorio = e?.recordatorio;
  late PrioridadApunte _prioridad = e?.prioridad ?? PrioridadApunte.media;
  late bool _completado = e?.completado ?? false;

  @override
  void dispose() {
    _titulo.dispose();
    _descripcion.dispose();
    _categoria.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    await widget.store.guardarApunte(
      Apunte(
        id: e?.id ?? nuevoId(),
        titulo: _titulo.text.trim(),
        descripcion: _descripcion.text.trim(),
        fecha: _fecha,
        recordatorio: _recordatorio,
        completado: _completado,
        prioridad: _prioridad,
        categoria: _categoria.text.trim(),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return DialogoFormulario(
      titulo: e == null ? 'Nuevo apunte' : 'Editar apunte',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _titulo,
              autofocus: e == null,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: const InputDecoration(
                labelText: 'Título',
                hintText: 'Ej: El próximo 15 debo pagar el seguro',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Escribí el apunte' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descripcion,
              minLines: 2,
              maxLines: 6,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: const InputDecoration(labelText: 'Descripción (Opcional)'),
            ),
            const SizedBox(height: 16),
            CampoFecha(fecha: _fecha, onCambio: (f) => setState(() => _fecha = f)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _recordatorio == null
                      ? OutlinedButton.icon(
                          onPressed: () => setState(() => _recordatorio = hoySinHora()),
                          icon: const Icon(Icons.notifications_none, size: 18),
                          label: const Text('Agregar recordatorio'),
                        )
                      : CampoFecha(
                          etiqueta: 'Recordatorio',
                          fecha: _recordatorio!,
                          onCambio: (f) => setState(() => _recordatorio = f),
                        ),
                ),
                if (_recordatorio != null)
                  IconButton(
                    tooltip: 'Quitar recordatorio',
                    onPressed: () => setState(() => _recordatorio = null),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Prioridad', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            SegmentedButton<PrioridadApunte>(
              segments: [
                for (final p in PrioridadApunte.values)
                  ButtonSegment(value: p, label: Text(p.nombre)),
              ],
              selected: {_prioridad},
              onSelectionChanged: (s) => setState(() => _prioridad = s.first),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _categoria,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: const InputDecoration(
                labelText: 'Categoría (Opcional)',
                hintText: 'Ej: Seguros, Préstamos',
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _completado,
              onChanged: (v) => setState(() => _completado = v ?? false),
              title: const Text('Completado'),
            ),
            BotonesFormulario(onGuardar: _guardar, onCancelar: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

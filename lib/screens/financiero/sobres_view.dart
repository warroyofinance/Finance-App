import 'package:flutter/material.dart';

import '../../cashew/ventanas.dart';
import '../../util/ortografia.dart';
import '../../data/finanzas_store.dart';
import '../../models/ahorro.dart';
import '../../models/financiero.dart';
import '../../models/cuenta.dart';
import '../../models/movimiento.dart';
import '../../util/formato.dart';
import '../../widgets/campos.dart';
import '../../widgets/cuentas.dart';
import '../../widgets/retenido.dart';
import '../../widgets/tarjeta_dato.dart';
import '../../widgets/boton_mas.dart';
import '../../widgets/tarjeta.dart';

const colorSobre = Color(0xFFEA580C);

/// Sobres bancarios: en cada banco, sobres con dinero apartado para algo.
/// Depositar saca del disponible (no es gasto); pagar un gasto con un sobre no toca el disponible.
class SobresView extends StatelessWidget {
  const SobresView({super.key, required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    final bancos = store.cuentasConSobres;
    return ConBotonMas(
      tooltip: 'Nueva cuenta bancaria',
      onPressed: () => dialogoCuentaDinero(context, store),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
        children: [
          FilaTarjetas(
            anchoMinimo: 180,
            children: [
              TarjetaDato(
                titulo: 'Total en Sobres',
                valor: dinero(store.totalSobres),
                icono: Icons.mail_outline,
                color: colorSobre,
                detalle:
                    '${store.cantidadSobres} sobres en ${bancos.length} '
                    '${bancos.length == 1 ? 'banco' : 'bancos'}',
              ),
              TarjetaDato(
                titulo: 'Disponible (Fuera de Sobres)',
                valor: dinero(store.disponible),
                icono: Icons.account_balance_wallet_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
            ],
          ),
          const SizedBox(height: 16),
          TituloSeccion('Mis Cuentas Bancarias'),
          const SizedBox(height: 4),
          if (bancos.isEmpty)
            const Vacio(
              icono: Icons.account_balance_outlined,
              titulo: 'Agregá tu primera cuenta bancaria',
              detalle:
                  'Los sobres viven dentro de una cuenta (ej. "Vacaciones" en tu cuenta del BCR). '
                  'Las cuentas son las mismas de Configuración → Cuentas y efectivo.',
            )
          else
            for (final b in bancos)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _SeccionBanco(store: store, banco: b),
              ),
        ],
      ),
    );
  }
}

class _SeccionBanco extends StatelessWidget {
  const _SeccionBanco({required this.store, required this.banco});

  final FinanzasStore store;
  final CuentaDinero banco;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final sobres = store.sobresDe(banco.id);
    return Tarjeta(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: colorSobre.withValues(alpha: 0.1),
                  child: const Icon(Icons.account_balance_outlined, color: colorSobre),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    banco.archivada
                        ? '${nombreCuentaDinero(banco)} · Archivada'
                        : nombreCuentaDinero(banco),
                    style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                // En el teléfono comparte el ancho con el nombre (baja de línea si hace falta).
                Flexible(
                  child: Text.rich(
                    TextSpan(
                      text: 'En Sobres  ',
                      style: tema.textTheme.titleSmall,
                      children: [
                        TextSpan(
                          text: dinero(store.enSobresDeCuenta(banco.id)),
                          style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.end,
                  ),
                ),
                MenuEditarEliminar(
                  onEditar: () => dialogoCuentaDinero(context, store, existente: banco),
                  onEliminar: () async {
                    if (await confirmar(
                      context,
                      titulo: 'Eliminar ${banco.nombre}',
                      mensaje: sobres.isEmpty
                          ? '¿Eliminar la cuenta? Si ya tiene movimientos, se archiva '
                                '(conserva su historial).'
                          : 'La cuenta tiene sobres, así que se archiva: sus sobres y su '
                                'historial se conservan.',
                    )) {
                      await store.eliminarCuentaDinero(banco.id);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, c) {
                final columnas = (c.maxWidth / 330).floor().clamp(1, 3);
                final ancho = (c.maxWidth - 12 * (columnas - 1)) / columnas;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final s in sobres)
                      SizedBox(
                        width: ancho,
                        child: _TarjetaSobre(store: store, sobre: s),
                      ),
                    SizedBox(
                      width: ancho,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: () => abrirFormulario<void>(
                          context: context,
                          builder: (_) => _SobreDialog(store: store, banco: banco),
                        ),
                        icon: const Icon(Icons.add),
                        label: const Text('Nuevo sobre'),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TarjetaSobre extends StatelessWidget {
  const _TarjetaSobre({required this.store, required this.sobre});

  final FinanzasStore store;
  final Sobre sobre;

  @override
  Widget build(BuildContext context) {
    final s = sobre;
    final tema = Theme.of(context);
    void mov(AccionRetenido a) => dialogoMovRetenido(
      context,
      nombre: s.nombre,
      saldo: s.saldo,
      disponible: store.disponible,
      accion: a,
      esSobre: true,
      onGuardar: (m) => store.agregarMovSobre(s.id, m),
    );
    return Material(
      color: tema.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: tema.dividerTheme.color ?? tema.dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (s.emoji.isEmpty)
                  const Icon(Icons.mail_outline, size: 18, color: colorSobre)
                else
                  Text(s.emoji, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.nombre,
                    style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                MenuEditarEliminar(
                  onEditar: () => abrirFormulario<void>(
                    context: context,
                    builder: (_) => _SobreDialog(
                      store: store,
                      banco: store.cuentaDinero(s.bancoId)!,
                      existente: s,
                    ),
                  ),
                  onEliminar: () async {
                    if (await confirmar(
                      context,
                      titulo: 'Eliminar Sobre',
                      mensaje: '¿Eliminar "${s.nombre}"? Su saldo vuelve a contar como disponible.',
                    )) {
                      await store.eliminarSobre(s.id);
                    }
                  },
                ),
              ],
            ),
            Text(
              dinero(s.saldo),
              style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (s.objetivo.isNotEmpty) Text(s.objetivo, style: tema.textTheme.bodyMedium),
            if (s.meta != null && s.meta! > 0) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: BarraProgreso(valor: s.saldo / s.meta!, color: colorSobre),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () => mov(AccionRetenido.aportar),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Depositar'),
                ),
                TextButton.icon(
                  onPressed: s.saldo > 0 ? () => mov(AccionRetenido.retirar) : null,
                  icon: const Icon(Icons.remove, size: 16),
                  label: const Text('Retirar'),
                ),
                TextButton.icon(
                  onPressed: s.saldo > 0 ? () => _pagarGasto(context) : null,
                  icon: const Icon(Icons.shopping_cart_outlined, size: 16),
                  label: const Text('Pagar gasto'),
                ),
              ],
            ),
            HistorialRetenido(
              movimientos: s.movimientos,
              esSobre: true,
              onEliminar: (m) => store.eliminarMovSobre(s.id, m.id),
              onEditar: (m) => store.actualizarMovSobre(s.id, m),
            ),
          ],
        ),
      ),
    );
  }

  /// Registra un gasto pagado con el dinero del sobre.
  Future<void> _pagarGasto(BuildContext context) async {
    final s = sobre;
    final monto = TextEditingController();
    final desc = TextEditingController();
    final form = GlobalKey<FormState>();
    var fecha = hoySinHora();
    final cats = store.categorias(TipoMovimiento.egreso);
    var categoria = cats.first;
    final ok = await abrirFormulario<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => DialogoFormulario(
          titulo: 'Pagar un gasto con ${s.nombre}',
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Se registra el gasto y el dinero sale del sobre (saldo ${dinero(s.saldo)}), '
                  'sin tocar tu disponible.',
                ),
                const SizedBox(height: 16),
                CampoMonto(controller: monto, autofocus: true, maximo: s.saldo),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: categoria,
                  decoration: const InputDecoration(labelText: 'Categoría del Gasto'),
                  items: [for (final c in cats) DropdownMenuItem(value: c, child: Text(c))],
                  onChanged: (v) => setState(() => categoria = v!),
                ),
                const SizedBox(height: 16),
                CampoFecha(fecha: fecha, onCambio: (f) => setState(() => fecha = f)),
                const SizedBox(height: 16),
                TextFormField(
                  controller: desc,
                  spellCheckConfiguration: ortografia(),
                  textCapitalization: TextCapitalization.sentences,
                  contextMenuBuilder: menuConCorrecciones,
                  decoration: const InputDecoration(labelText: 'Descripción (Opcional)'),
                ),
                BotonesFormulario(
                  textoGuardar: 'Registrar gasto',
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
    final valor = leerMonto(monto.text);
    final descripcion = desc.text.trim();
    monto.dispose();
    desc.dispose();
    if (ok != true || valor == null) return;
    await store.gastarDeSobre(
      s.id,
      monto: valor,
      fecha: fecha,
      categoria: categoria,
      descripcion: descripcion,
    );
    if (context.mounted) avisar(context, 'Gasto registrado y descontado de ${s.nombre}');
  }
}

class _SobreDialog extends StatefulWidget {
  const _SobreDialog({required this.store, required this.banco, this.existente});

  final FinanzasStore store;
  final CuentaDinero banco;
  final Sobre? existente;

  @override
  State<_SobreDialog> createState() => _SobreDialogState();
}

class _SobreDialogState extends State<_SobreDialog> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.existente?.nombre ?? '');
  late final _meta = TextEditingController(text: textoMonto(widget.existente?.meta));
  late final _objetivo = TextEditingController(text: widget.existente?.objetivo ?? '');
  late final _emoji = TextEditingController(text: widget.existente?.emoji ?? '');
  late DateTime? _fechaObjetivo = widget.existente?.fechaObjetivo;
  final _inicial = TextEditingController();

  @override
  void dispose() {
    _nombre.dispose();
    _meta.dispose();
    _objetivo.dispose();
    _emoji.dispose();
    _inicial.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final e = widget.existente;
    final meta = leerMonto(_meta.text);
    final inicial = leerMonto(_inicial.text);
    await widget.store.guardarSobre(
      Sobre(
        id: e?.id ?? nuevoId(),
        bancoId: widget.banco.id,
        nombre: _nombre.text.trim(),
        meta: meta != null && meta > 0 ? meta : null,
        objetivo: _objetivo.text.trim(),
        fechaObjetivo: _fechaObjetivo,
        emoji: _emoji.text.trim(),
        movimientos:
            e?.movimientos ??
            [
              if (inicial != null && inicial > 0)
                MovAhorro(
                  id: nuevoId(),
                  tipo: TipoMovAhorro.saldoInicial,
                  monto: inicial,
                  fecha: hoySinHora(),
                ),
            ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final nuevo = widget.existente == null;
    return DialogoFormulario(
      titulo: nuevo ? 'Nuevo sobre en ${widget.banco.nombre}' : 'Editar sobre',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nombre,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Nombre',
                hintText: 'Ej: Vacaciones, Marchamo',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Poné un nombre' : null,
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 96,
                  child: TextFormField(
                    controller: _emoji,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 20),
                    decoration: const InputDecoration(labelText: 'Ícono', hintText: '🚍'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _objetivo,
                    spellCheckConfiguration: ortografia(),
                    textCapitalization: TextCapitalization.sentences,
                    contextMenuBuilder: menuConCorrecciones,
                    decoration: const InputDecoration(
                      labelText: 'Objetivo (Opcional)',
                      hintText: 'Ej: Frenillos, pasajes del mes',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            CampoMonto(controller: _meta, etiqueta: 'Monto objetivo (opcional)', opcional: true),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _fechaObjetivo == null
                      ? OutlinedButton.icon(
                          onPressed: () => setState(() => _fechaObjetivo = hoySinHora()),
                          icon: const Icon(Icons.event, size: 18),
                          label: const Text('Agregar fecha objetivo'),
                        )
                      : CampoFecha(
                          etiqueta: 'Fecha objetivo',
                          fecha: _fechaObjetivo!,
                          onCambio: (f) => setState(() => _fechaObjetivo = f),
                        ),
                ),
                if (_fechaObjetivo != null)
                  IconButton(
                    tooltip: 'Quitar fecha',
                    onPressed: () => setState(() => _fechaObjetivo = null),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
            if (nuevo) ...[
              const SizedBox(height: 16),
              CampoMonto(
                controller: _inicial,
                etiqueta: 'Saldo inicial (opcional)',
                opcional: true,
              ),
            ],
            BotonesFormulario(onGuardar: _guardar, onCancelar: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

/// Abre el detalle de un sobre (saldo, objetivo, progreso, acciones y movimientos).
Future<void> verSobre(BuildContext context, FinanzasStore store, String sobreId) =>
    abrirVentana<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ListenableBuilder(
              listenable: store,
              builder: (context, _) {
                final sobre = store.sobres.where((x) => x.id == sobreId).firstOrNull;
                if (sobre == null) return const Text('Este sobre ya no existe.');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _TarjetaSobre(store: store, sobre: sobre),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cerrar'),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );

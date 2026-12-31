import 'package:flutter/material.dart';

import '../cashew/ventanas.dart';
import '../data/finanzas_store.dart';
import '../models/cuenta.dart';
import '../models/movimiento.dart';
import '../util/formato.dart';
import '../util/ortografia.dart';
import 'campos.dart';
import 'tarjeta.dart';

IconData iconoCuentaDinero(TipoCuentaDinero t) => switch (t) {
  TipoCuentaDinero.banco => Icons.account_balance_outlined,
  TipoCuentaDinero.efectivo => Icons.payments_outlined,
};

/// Ícono según el nombre del método (los métodos los define el usuario).
IconData iconoMetodo(MetodoPago m) {
  final n = m.toLowerCase();
  if (n.contains('efectivo')) return Icons.payments_outlined;
  if (n.contains('sinpe') || n.contains('móvil') || n.contains('movil')) {
    return Icons.phone_android;
  }
  if (n.contains('crédito') || n.contains('credito')) return Icons.credit_score;
  if (n.contains('tarjeta') || n.contains('débito') || n.contains('debito')) {
    return Icons.credit_card;
  }
  if (n.contains('transfer')) return Icons.swap_horiz;
  return Icons.payment_outlined;
}

/// Método de pago que tiene sentido para cada tipo de cuenta (si existe en la lista).
MetodoPago? metodoSugerido(FinanzasStore store, CuentaDinero? c) {
  final metodos = store.metodosPago;
  bool hay(String palabra) => metodos.any((m) => m.toLowerCase().contains(palabra));
  String primero(String palabra) => metodos.firstWhere((m) => m.toLowerCase().contains(palabra));
  if (c?.tipo == TipoCuentaDinero.efectivo) return hay('efectivo') ? primero('efectivo') : null;
  if (hay('débito')) return primero('débito');
  return metodos.where((m) => !m.toLowerCase().contains('efectivo')).firstOrNull;
}

/// "BCR · Cuenta de ahorros" o "Efectivo".
String nombreCuentaDinero(CuentaDinero c) =>
    c.entidad.isEmpty || c.entidad == c.nombre ? c.nombre : '${c.nombre} · ${c.entidad}';

/// Selector de cuenta (opcional) y método de pago, lado a lado.
/// Si no hay cuentas creadas, solo muestra el método.
class CamposCuentaMetodo extends StatelessWidget {
  const CamposCuentaMetodo({
    super.key,
    required this.store,
    required this.cuentaId,
    required this.metodo,
    required this.onCuenta,
    required this.onMetodo,
    this.etiquetaCuenta = 'Cuenta',
    this.conMetodo = true,
  });

  final FinanzasStore store;
  final String? cuentaId;
  final MetodoPago? metodo;
  final ValueChanged<String?> onCuenta;
  final ValueChanged<MetodoPago?> onMetodo;
  final String etiquetaCuenta;

  /// Sin el campo "Método de Pago" (las transferencias ya lo dicen).
  final bool conMetodo;

  @override
  Widget build(BuildContext context) {
    final cuentas = [
      ...store.cuentasActivas,
      if (cuentaId != null && !store.cuentasActivas.any((c) => c.id == cuentaId))
        ?store.cuentaDinero(cuentaId),
    ];
    final campoCuenta = DropdownButtonFormField<String?>(
      key: ValueKey('cuenta-$cuentaId'),
      initialValue: cuentaId,
      isExpanded: true,
      decoration: InputDecoration(labelText: etiquetaCuenta),
      items: [
        const DropdownMenuItem(value: null, child: Text('Sin cuenta')),
        for (final c in cuentas)
          DropdownMenuItem(
            value: c.id,
            child: Row(
              children: [
                Icon(iconoCuentaDinero(c.tipo), size: 18),
                const SizedBox(width: 8),
                Flexible(child: Text(nombreCuentaDinero(c))),
              ],
            ),
          ),
      ],
      onChanged: (v) {
        onCuenta(v);
        if (conMetodo && metodo == null && v != null) {
          onMetodo(metodoSugerido(store, store.cuentaDinero(v)));
        }
      },
    );
    final campoMetodo = DropdownButtonFormField<MetodoPago?>(
      key: ValueKey('metodo-$metodo'),
      initialValue: metodo,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Método de Pago'),
      items: [
        const DropdownMenuItem(value: null, child: Text('Sin especificar')),
        for (final m in [
          ...store.metodosPago,
          if (metodo != null && !store.metodosPago.contains(metodo)) metodo!,
        ])
          DropdownMenuItem(
            value: m,
            child: Row(
              children: [
                Icon(iconoMetodo(m), size: 18),
                const SizedBox(width: 8),
                Flexible(child: Text(m)),
              ],
            ),
          ),
      ],
      onChanged: onMetodo,
    );
    if (!conMetodo) return campoCuenta;
    if (cuentas.isEmpty) return campoMetodo;
    return LayoutBuilder(
      builder: (context, c) => c.maxWidth < 620
          ? Column(children: [campoCuenta, const SizedBox(height: 16), campoMetodo])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: campoCuenta),
                const SizedBox(width: 12),
                Expanded(child: campoMetodo),
              ],
            ),
    );
  }
}

/// Crear o editar una cuenta bancaria o de efectivo.
Future<void> dialogoCuentaDinero(
  BuildContext context,
  FinanzasStore store, {
  CuentaDinero? existente,
  TipoCuentaDinero tipoInicial = TipoCuentaDinero.banco,
}) => abrirFormulario<void>(
  context: context,
  builder: (_) => _CuentaDineroDialog(store: store, existente: existente, tipoInicial: tipoInicial),
);

class _CuentaDineroDialog extends StatefulWidget {
  const _CuentaDineroDialog({required this.store, this.existente, required this.tipoInicial});

  final FinanzasStore store;
  final CuentaDinero? existente;
  final TipoCuentaDinero tipoInicial;

  @override
  State<_CuentaDineroDialog> createState() => _CuentaDineroDialogState();
}

class _CuentaDineroDialogState extends State<_CuentaDineroDialog> {
  final _form = GlobalKey<FormState>();
  late TipoCuentaDinero _tipo = widget.existente?.tipo ?? widget.tipoInicial;
  late final _nombre = TextEditingController(text: widget.existente?.nombre ?? '');
  late final _entidad = TextEditingController(text: widget.existente?.entidad ?? '');
  late final _saldo = TextEditingController(text: textoMonto(widget.existente?.saldoInicial));

  @override
  void dispose() {
    _nombre.dispose();
    _entidad.dispose();
    _saldo.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final e = widget.existente;
    await widget.store.guardarCuentaDinero(
      CuentaDinero(
        id: e?.id ?? nuevoId(),
        nombre: _nombre.text.trim(),
        tipo: _tipo,
        entidad: _entidad.text.trim(),
        saldoInicial: leerMonto(_saldo.text) ?? 0,
        archivada: e?.archivada ?? false,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return DialogoFormulario(
      titulo: widget.existente == null ? 'Nueva cuenta' : 'Editar cuenta',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<TipoCuentaDinero>(
              segments: [
                for (final t in TipoCuentaDinero.values)
                  ButtonSegment(
                    value: t,
                    icon: Icon(iconoCuentaDinero(t)),
                    label: Text(switch (t) {
                      TipoCuentaDinero.banco => 'Banco',
                      TipoCuentaDinero.efectivo => 'Efectivo',
                    }),
                  ),
              ],
              selected: {_tipo},
              onSelectionChanged: (s) => setState(() => _tipo = s.first),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nombre,
              autofocus: true,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: InputDecoration(
                labelText: 'Nombre',
                hintText: switch (_tipo) {
                  TipoCuentaDinero.banco => 'Ej: Cuenta de ahorros, Cuenta salario',
                  TipoCuentaDinero.efectivo => 'Ej: Efectivo, Billetera',
                },
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Poné un nombre' : null,
            ),
            if (_tipo != TipoCuentaDinero.efectivo) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _entidad,
                spellCheckConfiguration: ortografia(),
                textCapitalization: TextCapitalization.sentences,
                contextMenuBuilder: menuConCorrecciones,
                decoration: const InputDecoration(
                  labelText: 'Banco o App (Opcional)',
                  hintText: 'Ej: BCR, BN, BAC, Davivienda, Multimoney',
                ),
              ),
            ],
            const SizedBox(height: 16),
            CampoMonto(
              controller: _saldo,
              etiqueta: 'Saldo inicial',
              opcional: true,
              permiteNegativo: true,
            ),
            BotonesFormulario(onGuardar: _guardar, onCancelar: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

/// Lista de traspasos entre cuentas (pestaña de Movimientos).
class ListaTraspasos extends StatelessWidget {
  const ListaTraspasos({super.key, required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final lista = store.traspasos;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => dialogoTraspaso(context, store),
            icon: const Icon(Icons.swap_horiz, size: 18),
            label: const Text('Nuevo traspaso'),
          ),
        ),
        const SizedBox(height: 12),
        if (lista.isEmpty)
          Tarjeta(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Un traspaso mueve dinero entre tus cuentas (ej. sacar efectivo del cajero). '
                'No es ingreso ni gasto.',
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          )
        else
          for (final t in lista)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Tarjeta(
                margin: EdgeInsets.zero,
                child: ListTile(
                  onTap: () => dialogoTraspaso(context, store, existente: t),
                  leading: CircleAvatar(
                    backgroundColor: tema.colorScheme.primary.withValues(alpha: 0.1),
                    child: Icon(Icons.swap_horiz, color: tema.colorScheme.primary, size: 20),
                  ),
                  title: Text(
                    '${fechaCorta(t.fecha)} · '
                    '${store.cuentaDinero(t.desdeId)?.nombre ?? 'Cuenta eliminada'} → '
                    '${store.cuentaDinero(t.haciaId)?.nombre ?? 'Cuenta eliminada'}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        dinero(t.monto),
                        style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      IconButton(
                        tooltip: 'Eliminar',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          if (await confirmar(
                            context,
                            titulo: 'Eliminar Traspaso',
                            mensaje: '¿Eliminar el traspaso de ${dinero(t.monto)}?',
                          )) {
                            await store.eliminarTraspaso(t.id);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

/// Registrar o editar un traspaso entre cuentas (ej. retiro de efectivo del cajero).
Future<void> dialogoTraspaso(BuildContext context, FinanzasStore store, {Traspaso? existente}) =>
    abrirFormulario<void>(
      context: context,
      builder: (ctx) => DialogoFormulario(
        titulo: existente == null ? 'Traspaso entre cuentas' : 'Editar traspaso',
        child: FormTraspaso(
          store: store,
          existente: existente,
          onListo: () => Navigator.pop(ctx),
          onCancelar: () => Navigator.pop(ctx),
        ),
      ),
    );

class FormTraspaso extends StatefulWidget {
  const FormTraspaso({
    super.key,
    required this.store,
    this.existente,
    required this.onListo,
    this.onCancelar,
  });

  final FinanzasStore store;
  final Traspaso? existente;
  final VoidCallback onListo;
  final VoidCallback? onCancelar;

  @override
  State<FormTraspaso> createState() => _FormTraspasoState();
}

class _FormTraspasoState extends State<FormTraspaso> {
  final _form = GlobalKey<FormState>();
  late String? _desde = widget.existente?.desdeId ?? widget.store.cuentasActivas.firstOrNull?.id;
  late String? _hacia =
      widget.existente?.haciaId ??
      widget.store.cuentasActivas
          .where((c) => c.id != _desde && c.tipo == TipoCuentaDinero.efectivo)
          .firstOrNull
          ?.id ??
      widget.store.cuentasActivas.where((c) => c.id != _desde).firstOrNull?.id;
  late final _monto = TextEditingController(text: textoMonto(widget.existente?.monto));
  late final _nota = TextEditingController(text: widget.existente?.nota ?? '');
  late DateTime _fecha = widget.existente?.fecha ?? hoySinHora();

  @override
  void dispose() {
    _monto.dispose();
    _nota.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    await widget.store.guardarTraspaso(
      Traspaso(
        id: widget.existente?.id ?? nuevoId(),
        desdeId: _desde!,
        haciaId: _hacia!,
        monto: leerMonto(_monto.text)!,
        fecha: _fecha,
        nota: _nota.text.trim(),
      ),
    );
    widget.onListo();
  }

  @override
  Widget build(BuildContext context) {
    final cuentas = widget.store.cuentasActivas;
    if (cuentas.length < 2) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Para hacer traspasos necesitás al menos dos cuentas '
            '(por ejemplo tu banco y tu efectivo). Agregalas en Configuración → Cuentas y efectivo.',
          ),
          BotonesFormulario(
            textoGuardar: 'Entendido',
            onGuardar: widget.onCancelar ?? widget.onListo,
          ),
        ],
      );
    }
    DropdownMenuItem<String> item(CuentaDinero c) => DropdownMenuItem(
      value: c.id,
      child: Row(
        children: [
          Icon(iconoCuentaDinero(c.tipo), size: 18),
          const SizedBox(width: 8),
          Flexible(
            child: Text('${nombreCuentaDinero(c)} (${dinero(widget.store.saldoCuenta(c.id))})'),
          ),
        ],
      ),
    );
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _desde,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Sale de'),
            items: [for (final c in cuentas) item(c)],
            onChanged: (v) => setState(() => _desde = v),
          ),
          const SizedBox(height: 8),
          const Center(child: Icon(Icons.arrow_downward)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _hacia,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Entra a'),
            items: [for (final c in cuentas) item(c)],
            validator: (v) => v == null || v == _desde ? 'Elegí una cuenta distinta' : null,
            onChanged: (v) => setState(() => _hacia = v),
          ),
          const SizedBox(height: 16),
          CampoMonto(controller: _monto, autofocus: true, onSubmitted: _guardar),
          const SizedBox(height: 16),
          CampoFecha(fecha: _fecha, onCambio: (f) => setState(() => _fecha = f)),
          const SizedBox(height: 16),
          TextFormField(
            controller: _nota,
            spellCheckConfiguration: ortografia(),
            textCapitalization: TextCapitalization.sentences,
            contextMenuBuilder: menuConCorrecciones,
            decoration: const InputDecoration(
              labelText: 'Nota (Opcional)',
              hintText: 'Ej: Retiro en cajero',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Un traspaso no es ingreso ni gasto: solo cambia dónde está tu dinero.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          BotonesFormulario(onGuardar: _guardar, onCancelar: widget.onCancelar),
        ],
      ),
    );
  }
}

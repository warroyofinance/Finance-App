import 'package:flutter/material.dart';

import '../../cashew/ventanas.dart';
import '../../util/ortografia.dart';
import '../../data/finanzas_store.dart';
import '../../models/financiero.dart';
import '../../models/movimiento.dart' show nuevoId;
import '../../util/colores.dart';
import '../../util/formato.dart';
import '../../widgets/campos.dart';
import '../../widgets/cuentas.dart' show nombreCuentaDinero;
import '../../widgets/tarjeta_dato.dart';
import '../../widgets/boton_mas.dart';
import '../../widgets/tarjeta.dart';

/// Salario: configuración (bruto, frecuencia, deducciones de ley) y registro de cada pago,
/// que se guarda como ingreso neto en la categoría Salario.
class SalarioView extends StatelessWidget {
  const SalarioView({super.key, required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cfg = store.configSalario;
    final pct = cfg.porcentajeDeducciones;
    final brutoPago = cfg.brutoPorPago;
    final deduccionPago = brutoPago * pct / 100;
    final pagos = store.pagosSalario;
    final quincenal = cfg.frecuencia == FrecuenciaSalario.quincenal;

    final configuracion = Tarjeta(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Mi salario',
                    style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => abrirFormulario<void>(
                    context: context,
                    builder: (_) => _ConfigDialog(store: store),
                  ),
                  icon: const Icon(Icons.tune, size: 18),
                  label: const Text('Configurar'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const SizedBox(height: 16),
            Text('Deducciones (${pct.toStringAsFixed(2)}%)', style: tema.textTheme.titleSmall),
            const SizedBox(height: 4),
            for (final d in cfg.deducciones)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(child: Text(d.nombre, style: tema.textTheme.bodyMedium)),
                    SizedBox(
                      width: 64,
                      child: Text(
                        '${d.porcentaje.toStringAsFixed(2)}%',
                        textAlign: TextAlign.right,
                        style: tema.textTheme.bodySmall?.copyWith(
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 110,
                      child: Text(
                        dinero(brutoPago * d.porcentaje / 100),
                        textAlign: TextAlign.right,
                        style: tema.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            if (cfg.deducciones.isEmpty) Text('Sin deducciones', style: tema.textTheme.bodySmall),
          ],
        ),
      ),
    );

    final historial = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TituloSeccion('Pagos Recibidos'),
        const SizedBox(height: 4),
        if (pagos.isEmpty)
          const Vacio(
            icono: Icons.payments_outlined,
            titulo: 'Todavía no registraste pagos de salario',
            detalle: 'Cada pago se guarda como ingreso (neto) en Movimientos.',
          )
        else
          for (final p in pagos)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Tarjeta(
                margin: EdgeInsets.zero,
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  onTap: () => abrirFormulario<void>(
                    context: context,
                    builder: (_) => _PagoSalarioDialog(store: store, existente: p),
                  ),
                  leading: CircleAvatar(
                    backgroundColor: colorIngreso.withValues(alpha: 0.1),
                    child: Icon(Icons.payments_outlined, color: colorIngreso, size: 20),
                  ),
                  title: Text(
                    '${fechaLarga(p.fecha)}${quincenal ? ' · ${p.fecha.day <= 15 ? '1ª' : '2ª'} quincena' : ''}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        dinero(p.neto),
                        style: tema.textTheme.titleSmall?.copyWith(
                          color: colorIngreso,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Eliminar',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          if (await confirmar(
                            context,
                            titulo: 'Eliminar Pago de Salario',
                            mensaje:
                                'Se borra también el ingreso de ${dinero(p.neto)} en Movimientos.',
                          )) {
                            await store.eliminarPagoSalario(p.id);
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

    return ConBotonMas(
      tooltip: 'Registrar pago',
      onPressed: () => abrirFormulario<void>(
        context: context,
        builder: (_) => _PagoSalarioDialog(store: store),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
        children: [
          FilaTarjetas(
            anchoMinimo: 170,
            children: [
              TarjetaDato(
                titulo: quincenal ? 'Bruto por quincena' : 'Bruto mensual',
                valor: dinero(brutoPago),
                icono: Icons.work_outline,
                color: tema.colorScheme.primary,
              ),
              TarjetaDato(
                titulo: 'Deducciones',
                valor: dinero(deduccionPago),
                icono: Icons.remove_circle_outline,
                color: colorEgreso,
                detalle: '${pct.toStringAsFixed(2)}% del bruto',
              ),
              TarjetaDato(
                titulo: quincenal ? 'Neto por quincena' : 'Neto mensual',
                valor: dinero(brutoPago - deduccionPago),
                icono: Icons.account_balance_wallet_outlined,
                color: colorIngreso,
              ),
              if (quincenal)
                TarjetaDato(
                  titulo: 'Neto Mensual',
                  valor: dinero(cfg.brutoMensual - cfg.brutoMensual * pct / 100),
                  icono: Icons.calendar_month_outlined,
                  color: colorIngreso,
                ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth >= 1000) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 420, child: configuracion),
                    const SizedBox(width: 16),
                    Expanded(child: historial),
                  ],
                );
              }
              return Column(children: [configuracion, const SizedBox(height: 16), historial]);
            },
          ),
        ],
      ),
    );
  }
}

class _ConfigDialog extends StatefulWidget {
  const _ConfigDialog({required this.store});

  final FinanzasStore store;

  @override
  State<_ConfigDialog> createState() => _ConfigDialogState();
}

class _ConfigDialogState extends State<_ConfigDialog> {
  final _form = GlobalKey<FormState>();
  late final cfg = widget.store.configSalario;
  late final _bruto = TextEditingController(text: textoMonto(cfg.brutoMensual));
  late FrecuenciaSalario _frecuencia = cfg.frecuencia;
  late final List<(TextEditingController, TextEditingController)> _deducciones = [
    for (final d in cfg.deducciones)
      (TextEditingController(text: d.nombre), TextEditingController(text: d.porcentaje.toString())),
  ];

  @override
  void dispose() {
    _bruto.dispose();
    for (final (n, p) in _deducciones) {
      n.dispose();
      p.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    await widget.store.setConfigSalario(
      ConfigSalario(
        brutoMensual: leerMonto(_bruto.text) ?? 0,
        frecuencia: _frecuencia,
        deducciones: [
          for (final (n, p) in _deducciones)
            if (n.text.trim().isNotEmpty)
              Deduccion(n.text.trim(), double.tryParse(p.text.replaceAll(',', '.')) ?? 0),
        ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return DialogoFormulario(
      titulo: 'Configurar Salario',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CampoMonto(
              controller: _bruto,
              etiqueta: 'Salario bruto mensual',
              autofocus: true,
              opcional: true,
            ),
            const SizedBox(height: 16),
            SegmentedButton<FrecuenciaSalario>(
              segments: const [
                ButtonSegment(
                  value: FrecuenciaSalario.quincenal,
                  label: Text('Me pagan quincenal'),
                ),
                ButtonSegment(value: FrecuenciaSalario.mensual, label: Text('Me pagan mensual')),
              ],
              selected: {_frecuencia},
              onSelectionChanged: (s) => setState(() => _frecuencia = s.first),
            ),
            const SizedBox(height: 20),
            Text('Deducciones', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            for (var i = 0; i < _deducciones.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextFormField(
                        controller: _deducciones[i].$1,
                        spellCheckConfiguration: ortografia(),
                        textCapitalization: TextCapitalization.sentences,
                        contextMenuBuilder: menuConCorrecciones,
                        decoration: const InputDecoration(isDense: true, hintText: 'Nombre'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 90,
                      child: TextFormField(
                        controller: _deducciones[i].$2,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(isDense: true, suffixText: '%'),
                        validator: (v) =>
                            double.tryParse((v ?? '').replaceAll(',', '.')) == null ? '¿%?' : null,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Quitar',
                      onPressed: () => setState(() {
                        final (n, p) = _deducciones.removeAt(i);
                        n.dispose();
                        p.dispose();
                      }),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(
                  () =>
                      _deducciones.add((TextEditingController(), TextEditingController(text: '0'))),
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Agregar deducción'),
              ),
            ),
            BotonesFormulario(onGuardar: _guardar, onCancelar: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

class _PagoSalarioDialog extends StatefulWidget {
  const _PagoSalarioDialog({required this.store, this.existente});

  final FinanzasStore store;
  final PagoSalario? existente;

  @override
  State<_PagoSalarioDialog> createState() => _PagoSalarioDialogState();
}

class _PagoSalarioDialogState extends State<_PagoSalarioDialog> {
  final _form = GlobalKey<FormState>();
  late final _e = widget.existente;
  late final _cfg = widget.store.configSalario;
  late final _bruto = TextEditingController(text: textoMonto(_e?.bruto ?? _cfg.brutoPorPago));
  late final _bonos = TextEditingController(text: textoMonto(_e?.bonos));
  late final _otros = TextEditingController(text: textoMonto(_e?.otros));
  late DateTime _fecha = _e?.fecha ?? hoySinHora();
  late final double _pct = _e?.porcentajeDeducciones ?? _cfg.porcentajeDeducciones;

  /// Cuenta donde se depositó: la del pago que se edita, o la del último salario.
  late String? _cuentaId = _e?.cuentaId ?? widget.store.pagosSalario.firstOrNull?.cuentaId;

  @override
  void dispose() {
    _bruto.dispose();
    _bonos.dispose();
    _otros.dispose();
    super.dispose();
  }

  PagoSalario _armar() => PagoSalario(
    id: _e?.id ?? nuevoId(),
    fecha: _fecha,
    bruto: leerMonto(_bruto.text) ?? 0,
    bonos: leerMonto(_bonos.text) ?? 0,
    otros: leerMonto(_otros.text) ?? 0,
    porcentajeDeducciones: _pct,
    movimientoId: _e?.movimientoId,
    cuentaId: _cuentaId,
  );

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    await widget.store.guardarPagoSalario(_armar());
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final vista = _armar();
    return DialogoFormulario(
      titulo: _e == null ? 'Registrar pago de salario' : 'Editar pago de salario',
      child: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CampoFecha(
              etiqueta: 'Fecha de pago',
              fecha: _fecha,
              onCambio: (f) => setState(() => _fecha = f),
            ),
            const SizedBox(height: 16),
            CampoMonto(controller: _bruto, etiqueta: 'Salario bruto', autofocus: true),
            if (widget.store.cuentasActivas.isNotEmpty) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: widget.store.cuentaDinero(_cuentaId)?.id,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Se Depositó en'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Sin cuenta')),
                  for (final c in widget.store.cuentasActivas)
                    DropdownMenuItem(value: c.id, child: Text(nombreCuentaDinero(c))),
                ],
                onChanged: (v) => setState(() => _cuentaId = v),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: CampoMonto(controller: _bonos, etiqueta: 'Bonos / extras', opcional: true),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CampoMonto(controller: _otros, etiqueta: 'Otros ingresos', opcional: true),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colorIngreso.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Deducciones (${_pct.toStringAsFixed(2)}%)')),
                      Text('−${dinero(vista.deducciones)}', style: TextStyle(color: colorEgreso)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(child: Text('Neto a recibir', style: tema.textTheme.titleSmall)),
                      Text(
                        dinero(vista.neto),
                        style: tema.textTheme.titleMedium?.copyWith(
                          color: colorIngreso,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Se guarda como ingreso en la categoría "Salario" dentro de Movimientos.',
              style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            BotonesFormulario(onGuardar: _guardar, onCancelar: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../cashew/ventanas.dart';
import '../data/finanzas_store.dart';
import '../models/movimiento.dart';
import '../screens/inicio/inicio_comun.dart' show diaCorto, tituloMovimiento;
import '../util/formato.dart';
import '../util/tema.dart';
import 'campos.dart';

/// Diferencial cambiario de un pago: se escribe lo que cobró el banco y la diferencia con lo
/// registrado queda como un movimiento aparte, ligado al pago.
class FormDiferencial extends StatefulWidget {
  const FormDiferencial({
    super.key,
    required this.store,
    this.pago,
    required this.onListo,
    this.onCancelar,
  });

  final FinanzasStore store;

  /// Pago fijo (desde su comprobante). Sin él, se elige de la lista.
  final Movimiento? pago;
  final VoidCallback onListo;
  final VoidCallback? onCancelar;

  @override
  State<FormDiferencial> createState() => _FormDiferencialState();
}

class _FormDiferencialState extends State<FormDiferencial> {
  final _form = GlobalKey<FormState>();
  final _cobrado = TextEditingController();
  Movimiento? _pago;

  /// Gastos recientes, del más nuevo al más viejo.
  late final List<Movimiento> _pagos =
      (widget.store.todos.where((m) => !m.esIngreso && !m.esDiferencial).toList()..sort((a, b) {
            final f = b.fecha.compareTo(a.fecha);
            return f != 0 ? f : b.id.compareTo(a.id);
          }))
          .take(60)
          .toList();

  @override
  void initState() {
    super.initState();
    if (widget.pago != null) _elegir(widget.pago!);
  }

  @override
  void dispose() {
    _cobrado.dispose();
    super.dispose();
  }

  void _elegir(Movimiento m) {
    _pago = m;
    final d = widget.store.diferencialDe(m.id);
    _cobrado.text = d == null ? '' : textoMonto(widget.store.cobradoPorBanco(m));
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    await widget.store.guardarDiferencial(_pago!, leerMonto(_cobrado.text)!);
    widget.onListo();
  }

  @override
  Widget build(BuildContext context) {
    final c = Paleta.actual;
    Widget dato(String titulo, String valor, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(titulo, style: TextStyle(fontSize: 14, color: c.textoSuave)),
          ),
          Text(valor, style: estiloMonto(16, color: color ?? c.texto)),
        ],
      ),
    );
    return Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.pago == null) ...[
            DropdownButtonFormField<String>(
              initialValue: _pago?.id,
              isExpanded: true,
              itemHeight: null,
              decoration: const InputDecoration(labelText: 'Pago'),
              items: [
                for (final m in _pagos)
                  DropdownMenuItem(
                    value: m.id,
                    child: Text(
                      '${tituloMovimiento(m)} · ${diaCorto(m.fecha, hoySinHora())} · ${dinero(m.monto)}',
                    ),
                  ),
              ],
              validator: (v) => v == null ? 'Elegí el pago' : null,
              onChanged: (v) => setState(() => _elegir(_pagos.firstWhere((m) => m.id == v))),
            ),
            const SizedBox(height: 16),
          ],
          if (_pago != null) ...[
            dato('Registrado', dinero(_pago!.monto)),
            const SizedBox(height: 10),
          ],
          CampoMonto(
            controller: _cobrado,
            etiqueta: 'Cobrado por el Banco',
            autofocus: widget.pago != null,
            onSubmitted: _guardar,
          ),
          const SizedBox(height: 10),
          ListenableBuilder(
            listenable: _cobrado,
            builder: (context, _) {
              final monto = leerMonto(_cobrado.text);
              final d = _pago == null || monto == null ? null : monto - _pago!.monto;
              return dato(
                'Diferencial Cambiario',
                d == null ? '—' : '${d < -0.004 ? '+' : (d > 0.004 ? '−' : '')}${dinero(d.abs())}',
                color: d == null || d.abs() < 0.005
                    ? null
                    : (d > 0 ? Paleta.actual.aviso : Paleta.positivo),
              );
            },
          ),
          BotonesFormulario(
            onGuardar: _guardar,
            onCancelar: widget.onCancelar,
            textoGuardar: 'Guardar',
          ),
        ],
      ),
    );
  }
}

/// Ventana del diferencial de un pago (desde su comprobante).
Future<void> abrirDiferencial(BuildContext context, FinanzasStore store, Movimiento pago) =>
    abrirFormulario<void>(
      context: context,
      builder: (ctx) => DialogoFormulario(
        titulo: 'Diferencial Cambiario',
        child: FormDiferencial(
          store: store,
          pago: pago,
          onListo: () => Navigator.pop(ctx),
          onCancelar: () => Navigator.pop(ctx),
        ),
      ),
    );

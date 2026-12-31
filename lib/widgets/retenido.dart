import 'package:flutter/material.dart';

import '../cashew/ventanas.dart';
import '../util/ortografia.dart';
import '../models/ahorro.dart';
import '../models/movimiento.dart';
import '../util/colores.dart';
import '../util/formato.dart';
import 'campos.dart';

/// Piezas compartidas por subcuentas de ahorro y sobres bancarios (dinero apartado).

enum AccionRetenido { aportar, retirar, intereses, actualizarValor }

class BarraProgreso extends StatelessWidget {
  const BarraProgreso({super.key, required this.valor, required this.color, this.alto = 8});

  final double valor;
  final Color color;
  final double alto;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: LinearProgressIndicator(
        value: valor.isFinite ? valor.clamp(0, 1) : 0,
        minHeight: alto,
        color: color,
        backgroundColor: color.withValues(alpha: 0.12),
      ),
    );
  }
}

/// Diálogo para aportar, retirar o registrar ganancias en una subcuenta o sobre.
Future<void> dialogoMovRetenido(
  BuildContext context, {
  required String nombre,
  required double saldo,
  required double disponible,
  required AccionRetenido accion,
  required Future<void> Function(MovAhorro) onGuardar,
  bool esSobre = false,
}) {
  return abrirFormulario<void>(
    context: context,
    builder: (_) => _MovRetenidoDialog(
      nombre: nombre,
      saldo: saldo,
      disponible: disponible,
      accion: accion,
      onGuardar: onGuardar,
      esSobre: esSobre,
    ),
  );
}

class _MovRetenidoDialog extends StatefulWidget {
  const _MovRetenidoDialog({
    required this.nombre,
    required this.saldo,
    required this.disponible,
    required this.accion,
    required this.onGuardar,
    required this.esSobre,
  });

  final String nombre;
  final double saldo;
  final double disponible;
  final AccionRetenido accion;
  final Future<void> Function(MovAhorro) onGuardar;
  final bool esSobre;

  @override
  State<_MovRetenidoDialog> createState() => _MovRetenidoDialogState();
}

class _MovRetenidoDialogState extends State<_MovRetenidoDialog> {
  final _form = GlobalKey<FormState>();
  final _monto = TextEditingController();
  final _nota = TextEditingController();
  DateTime _fecha = hoySinHora();

  @override
  void dispose() {
    _monto.dispose();
    _nota.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final valor = leerMonto(_monto.text)!;
    final (tipo, monto) = switch (widget.accion) {
      AccionRetenido.aportar => (TipoMovAhorro.aporte, valor),
      AccionRetenido.retirar => (TipoMovAhorro.retiro, valor),
      AccionRetenido.intereses => (TipoMovAhorro.rendimiento, valor),
      AccionRetenido.actualizarValor => (TipoMovAhorro.rendimiento, valor - widget.saldo),
    };
    if (monto != 0) {
      await widget.onGuardar(
        MovAhorro(id: nuevoId(), tipo: tipo, monto: monto, fecha: _fecha, nota: _nota.text.trim()),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final n = widget.nombre;
    final (titulo, etiqueta, ayuda) = switch (widget.accion) {
      AccionRetenido.aportar => (
        widget.esSobre ? 'Depositar en $n' : 'Aportar a $n',
        widget.esSobre ? 'Monto a depositar' : 'Monto a aportar',
        'Sale de tu disponible (${dinero(widget.disponible)}). No cuenta como gasto.',
      ),
      AccionRetenido.retirar => (
        'Retirar de $n',
        'Monto a retirar',
        'Vuelve a tu disponible. Saldo actual: ${dinero(widget.saldo)}.',
      ),
      AccionRetenido.intereses => (
        'Registrar intereses en $n',
        'Intereses ganados',
        'Se suman al saldo sin tocar tu disponible.',
      ),
      AccionRetenido.actualizarValor => (
        'Actualizar valor de $n',
        'Valor actual',
        'Valor registrado: ${dinero(widget.saldo)}. La diferencia se guarda como ganancia o pérdida.',
      ),
    };
    return DialogoFormulario(
      titulo: titulo,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              ayuda,
              style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            CampoMonto(
              controller: _monto,
              etiqueta: etiqueta,
              autofocus: true,
              maximo: widget.accion == AccionRetenido.retirar ? widget.saldo : null,
              onSubmitted: _guardar,
            ),
            const SizedBox(height: 16),
            CampoFecha(fecha: _fecha, onCambio: (f) => setState(() => _fecha = f)),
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

String nombreMovRetenido(MovAhorro m, {bool esSobre = false}) => switch (m.tipo) {
  TipoMovAhorro.aporte when m.esTransferencia => 'Aporte desde otro ahorro',
  TipoMovAhorro.aporte when m.pagoCobroId != null => 'Reintegro',
  TipoMovAhorro.aporte => esSobre ? 'Depósito' : 'Aporte',
  TipoMovAhorro.retiro when m.esTransferencia => 'Pasado a otro ahorro',
  TipoMovAhorro.retiro when m.pagoCobroId != null => 'Retiro por reintegrar',
  TipoMovAhorro.retiro => m.movimientoId != null ? 'Pago de gasto' : 'Retiro',
  TipoMovAhorro.saldoInicial => 'Saldo inicial',
  TipoMovAhorro.rendimiento => m.monto >= 0 ? 'Ganancia' : 'Pérdida',
};

/// Historial desplegable de movimientos de una subcuenta o sobre.
class HistorialRetenido extends StatelessWidget {
  const HistorialRetenido({
    super.key,
    required this.movimientos,
    required this.onEliminar,
    required this.onEditar,
    this.esSobre = false,
  });

  final List<MovAhorro> movimientos;
  final Future<void> Function(MovAhorro) onEliminar;

  /// Recibe el movimiento ya modificado (mismo id).
  final Future<void> Function(MovAhorro) onEditar;
  final bool esSobre;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final lista = [...movimientos]..sort((a, b) => b.fecha.compareTo(a.fecha));
    return Theme(
      data: tema.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.only(right: 12),
        title: Text('Historial (${lista.length})', style: tema.textTheme.bodyMedium),
        children: [
          for (final m in lista)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${fechaCorta(m.fecha)} · ${nombreMovRetenido(m, esSobre: esSobre)}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${m.efectoEnCuenta >= 0 ? '+' : '−'}${dinero(m.efectoEnCuenta.abs())}',
                    style: TextStyle(
                      color: m.efectoEnCuenta >= 0 ? colorIngreso : colorEgreso,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Editar',
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: () => abrirFormulario<void>(
                      context: context,
                      builder: (_) => _EditarMovRetenido(
                        mov: m,
                        titulo: 'Editar ${nombreMovRetenido(m, esSobre: esSobre).toLowerCase()}',
                        onGuardar: onEditar,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Eliminar',
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: () async {
                      final extra = m.movimientoId != null
                          ? ' También se borrará el gasto que se pagó con esto.'
                          : '';
                      if (await confirmar(
                        context,
                        titulo: 'Eliminar del Historial',
                        mensaje:
                            '¿Eliminar "${nombreMovRetenido(m, esSobre: esSobre)}" de ${dinero(m.monto.abs())}?$extra',
                      )) {
                        await onEliminar(m);
                      }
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

/// Editar monto, fecha y nota de un movimiento de ahorro o sobre (el tipo no cambia).
class _EditarMovRetenido extends StatefulWidget {
  const _EditarMovRetenido({required this.mov, required this.titulo, required this.onGuardar});

  final MovAhorro mov;
  final String titulo;
  final Future<void> Function(MovAhorro) onGuardar;

  @override
  State<_EditarMovRetenido> createState() => _EditarMovRetenidoState();
}

class _EditarMovRetenidoState extends State<_EditarMovRetenido> {
  final _form = GlobalKey<FormState>();
  late final _monto = TextEditingController(text: montoEditable(widget.mov.monto));
  late final _nota = TextEditingController(text: widget.mov.nota);
  late DateTime _fecha = widget.mov.fecha;

  bool get _conSigno => widget.mov.tipo == TipoMovAhorro.rendimiento;

  @override
  void dispose() {
    _monto.dispose();
    _nota.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final m = widget.mov;
    await widget.onGuardar(
      MovAhorro(
        id: m.id,
        tipo: m.tipo,
        monto: leerMonto(_monto.text)!,
        fecha: _fecha,
        nota: _nota.text.trim(),
        movimientoId: m.movimientoId,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return DialogoFormulario(
      titulo: widget.titulo,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CampoMonto(
              controller: _monto,
              autofocus: true,
              permiteNegativo: _conSigno,
              onSubmitted: _guardar,
            ),
            const SizedBox(height: 16),
            CampoFecha(fecha: _fecha, onCambio: (f) => setState(() => _fecha = f)),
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

/// Menú "⋮" con Editar / Eliminar.
class MenuEditarEliminar extends StatelessWidget {
  const MenuEditarEliminar({super.key, required this.onEditar, required this.onEliminar});

  final VoidCallback onEditar;
  final VoidCallback onEliminar;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<bool>(
      tooltip: 'Opciones',
      onSelected: (editar) => editar ? onEditar() : onEliminar(),
      itemBuilder: (_) => const [
        PopupMenuItem(value: true, child: Text('Editar')),
        PopupMenuItem(value: false, child: Text('Eliminar')),
      ],
    );
  }
}

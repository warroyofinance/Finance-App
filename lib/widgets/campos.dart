import 'package:flutter/material.dart';

import '../cashew/teclado_monto.dart';
import '../cashew/ventanas.dart';
import '../util/formato.dart';
import '../util/texto.dart';

/// Texto inicial de un campo de monto ('' si no hay monto).
String textoMonto(double? monto) => monto == null || monto == 0 ? '' : montoEditable(monto);

/// Campo de monto con el símbolo de la moneda y comas de miles mientras se escribe.
/// Valida > 0 (o distinto de 0 si [permiteNegativo]); si es [opcional] puede quedar vacío.
class CampoMonto extends StatelessWidget {
  const CampoMonto({
    super.key,
    required this.controller,
    this.etiqueta = 'Monto',
    this.focusNode,
    this.autofocus = false,
    this.permiteNegativo = false,
    this.opcional = false,
    this.ayuda,
    this.maximo,
    this.onSubmitted,
    this.moneda,
  });

  /// Moneda del monto si no es la principal (cambia el símbolo).
  final Moneda? moneda;

  final TextEditingController controller;
  final String etiqueta;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool permiteNegativo;
  final bool opcional;
  final String? ayuda;
  final double? maximo;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      decoration: InputDecoration(
        labelText: etiqueta,
        prefixText: '${(moneda ?? monedaActual).simbolo} ',
        helperText: ayuda,
        helperMaxLines: 2,
        suffixIcon: IconButton(
          tooltip: 'Calculadora',
          icon: const Icon(Icons.calculate_outlined),
          onPressed: () async {
            final n = await pedirMonto(
              context,
              inicial: leerMonto(controller.text)?.abs(),
              simbolo: (moneda ?? monedaActual).simbolo,
            );
            if (n != null) controller.text = montoEditable(n);
          },
        ),
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
      inputFormatters: [FormateadorMiles(permiteNegativo: permiteNegativo)],
      validator: (v) {
        if (opcional && (v ?? '').trim().isEmpty) return null;
        final n = leerMonto(v);
        if (n == null) return 'Ingresá un monto';
        if (opcional && n == 0) return null;
        if (permiteNegativo ? n == 0 : n <= 0) {
          return permiteNegativo ? 'El monto no puede ser 0' : 'Ingresá un monto mayor a 0';
        }
        // Medio céntimo de margen: el máximo puede traer restos de decimales.
        if (maximo != null && n > maximo! + 0.005) return 'Máximo ${dinero(maximo!)}';
        return null;
      },
      onFieldSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
    );
  }
}

/// Campo que abre el calendario al hacer clic.
class CampoFecha extends StatelessWidget {
  const CampoFecha({
    super.key,
    required this.fecha,
    required this.onCambio,
    this.etiqueta = 'Fecha',
  });

  final DateTime fecha;
  final ValueChanged<DateTime> onCambio;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final elegida = await showDatePicker(
          context: context,
          initialDate: fecha,
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (elegida != null) onCambio(elegida);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: etiqueta,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 20),
        ),
        child: Text(fechaLarga(fecha)),
      ),
    );
  }
}

/// Fecha límite que también puede quedar "Indefinido" (sin fecha).
class CampoVencimiento extends StatelessWidget {
  const CampoVencimiento({
    super.key,
    required this.fecha,
    required this.indefinido,
    required this.onFecha,
    required this.onIndefinido,
    this.etiqueta = 'Fecha de vencimiento',
  });

  final DateTime fecha;
  final bool indefinido;
  final ValueChanged<DateTime> onFecha;
  final ValueChanged<bool> onIndefinido;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (indefinido)
          InputDecorator(
            decoration: InputDecoration(
              labelText: etiqueta,
              suffixIcon: const Icon(Icons.all_inclusive, size: 20),
            ),
            child: const Text('Indefinido (sin fecha límite)'),
          )
        else
          CampoFecha(etiqueta: etiqueta, fecha: fecha, onCambio: onFecha),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          value: indefinido,
          onChanged: (v) => onIndefinido(v ?? false),
          title: const Text('Indefinido'),
        ),
      ],
    );
  }
}

DateTime hoySinHora() {
  final h = DateTime.now();
  return DateTime(h.year, h.month, h.day);
}

/// Diálogo estándar con título, contenido desplazable y ancho máximo.
class DialogoFormulario extends StatelessWidget {
  const DialogoFormulario({super.key, required this.titulo, required this.child});

  final String titulo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hoja = DentroDeHoja.de(context);
    final contenido = SingleChildScrollView(
      padding: hoja ? const EdgeInsets.fromLTRB(20, 0, 20, 24) : const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(enTitulo(titulo), style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
    if (hoja) {
      // Teléfono: sube con el teclado para que no tape lo que se escribe.
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: contenido,
      );
    }
    return Dialog(
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: contenido),
    );
  }
}

/// Fila de botones Cancelar / Guardar al pie de un formulario.
class BotonesFormulario extends StatelessWidget {
  const BotonesFormulario({
    super.key,
    required this.onGuardar,
    this.onCancelar,
    this.textoGuardar = 'Guardar',
  });

  final VoidCallback? onGuardar;
  final VoidCallback? onCancelar;
  final String textoGuardar;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      // Wrap: en pantallas angostas los botones bajan de línea en vez de cortarse.
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        runSpacing: 8,
        children: [
          if (onCancelar != null) TextButton(onPressed: onCancelar, child: const Text('Cancelar')),
          FilledButton.icon(
            onPressed: onGuardar,
            icon: const Icon(Icons.check, size: 18),
            label: Text(textoGuardar),
          ),
        ],
      ),
    );
  }
}

Future<bool> confirmar(
  BuildContext context, {
  required String titulo,
  required String mensaje,
  String accion = 'Eliminar',
}) async {
  final ok = await abrirVentana<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(enTitulo(titulo)),
      content: Text(mensaje),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(accion)),
      ],
    ),
  );
  return ok == true;
}

void avisar(BuildContext context, String mensaje) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(mensaje), behavior: SnackBarBehavior.floating, width: 440),
    );
}

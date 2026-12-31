import 'package:flutter/material.dart';

import '../cashew/ventanas.dart';
import '../data/finanzas_store.dart';
import '../models/movimiento.dart';
import 'campos.dart';
import 'movimiento_form.dart';

Future<void> editarMovimiento(BuildContext context, FinanzasStore store, Movimiento m) {
  return abrirFormulario<void>(
    context: context,
    builder: (ctx) => DialogoFormulario(
      titulo: 'Editar Movimiento',
      child: MovimientoForm(
        store: store,
        existente: m,
        onGuardar: (editado) async {
          await store.guardarMovimiento(editado);
          if (ctx.mounted) Navigator.pop(ctx);
        },
        onCancelar: () => Navigator.pop(ctx),
      ),
    ),
  );
}

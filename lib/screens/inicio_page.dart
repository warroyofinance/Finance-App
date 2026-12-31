import 'package:flutter/material.dart';

import '../cashew/ventanas.dart';
import '../data/finanzas_store.dart';
import '../util/formato.dart';
import '../util/registro_rapido.dart';
import '../widgets/campos.dart';
import '../widgets/movimiento_form.dart';
import 'inicio/inicio_escritorio.dart';
import 'inicio/inicio_movil.dart';
import 'paginas.dart';

/// Abre la tarjeta de "Registrar movimiento" (desde el botón + de Inicio).
Future<void> abrirRegistroMovimiento(
  BuildContext context,
  FinanzasStore store, {
  RegistroRapido? borrador,
}) {
  return abrirFormulario<void>(
    context: context,
    builder: (ctx) => DialogoFormulario(
      titulo: 'Registrar Movimiento',
      child: MovimientoForm(
        store: store,
        borrador: borrador,
        textoGuardar: 'Registrar',
        onCancelar: () => Navigator.pop(ctx),
        onTraspasoListo: () {
          Navigator.pop(ctx);
          avisar(context, 'Traspaso registrado');
        },
        onDiferencialListo: () {
          Navigator.pop(ctx);
          avisar(context, 'Diferencial registrado');
        },
        onGuardarConSobre: (m, sobreId) async {
          await store.gastarDeSobre(
            sobreId,
            monto: m.monto,
            fecha: m.fecha,
            categoria: m.categoria,
            descripcion: m.descripcion,
            metodo: m.metodo,
            montoOriginal: m.montoOriginal,
            monedaOriginal: m.monedaOriginal,
            tipoCambio: m.tipoCambio,
          );
          if (ctx.mounted) Navigator.pop(ctx);
          if (context.mounted) {
            avisar(context, 'Gasto pagado con el sobre: ${m.categoria} ${dinero(m.monto)}');
          }
        },
        onGuardar: (m) async {
          await store.guardarMovimiento(m);
          if (ctx.mounted) Navigator.pop(ctx);
          if (context.mounted) {
            avisar(
              context,
              '${m.esIngreso ? 'Ingreso' : 'Gasto'} registrado: ${m.categoria} ${dinero(m.monto)}',
            );
          }
        },
      ),
    ),
  );
}

/// Inicio. El teléfono y la computadora tienen cada uno su propio diseño
/// (inicio/inicio_movil.dart e inicio/inicio_escritorio.dart); los datos son los mismos.
class InicioPage extends StatelessWidget {
  const InicioPage({super.key, required this.store, this.alIr, this.alMas});

  final FinanzasStore store;

  /// Navega a otra página.
  final ValueChanged<Pagina>? alIr;

  /// Abre todas las páginas ("Más").
  final VoidCallback? alMas;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.sizeOf(context).width < 720
        ? InicioMovil(store: store, alIr: alIr, alMas: alMas)
        : InicioEscritorio(store: store, alIr: alIr, alMas: alMas);
  }
}

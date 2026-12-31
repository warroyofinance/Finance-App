import 'package:animations/animations.dart';
import 'package:flutter/material.dart';

import '../cashew/selector_categoria.dart';
import '../cashew/tocable.dart';
import '../data/finanzas_store.dart';
import '../models/movimiento.dart';
import '../screens/inicio/inicio_comun.dart' show TipoVisual, descripcionBreve, tituloMovimiento;
import '../util/colores.dart';
import '../util/formato.dart';
import '../util/tema.dart';
import 'campos.dart';
import 'movimiento_detalle.dart';
import 'reparto.dart' show colorDeCategoria, textoReparto;
import 'tarjeta.dart';

/// Fila de un movimiento con el ícono de su categoría. Tocarla abre el comprobante (en el
/// teléfono la fila crece hasta llenar la pantalla); mantenerla presionada la marca.
class MovimientoTile extends StatelessWidget {
  const MovimientoTile({
    super.key,
    required this.store,
    required this.movimiento,
    this.marcado = false,
    this.marcando = false,
    this.onMarcar,
  });

  final FinanzasStore store;
  final Movimiento movimiento;
  final bool marcado;

  /// Hay otros marcados: tocar la fila la marca en vez de abrirla.
  final bool marcando;
  final VoidCallback? onMarcar;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width >= 720) {
      return _fila(context, () => verMovimiento(context, store, movimiento));
    }
    // OpenContainerNavigation de Cashew (GPL-3.0).
    return OpenContainer<void>(
      tappable: false,
      transitionDuration: const Duration(milliseconds: 450),
      closedElevation: 0,
      openElevation: 0,
      closedColor: Paleta.tarjeta,
      openColor: Paleta.fondo,
      middleColor: Paleta.fondo,
      closedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radioTarjeta)),
      openBuilder: (_, _) => pantallaMovimiento(store, movimiento),
      closedBuilder: (context, abrir) => _fila(context, abrir),
    );
  }

  Widget _fila(BuildContext context, VoidCallback abrir) {
    final m = movimiento;
    final tema = Theme.of(context);
    final v = TipoVisual.de(m);
    final escritorio = MediaQuery.sizeOf(context).width >= 720;
    // SINPE y transferencias conservan su ícono; lo demás lleva el de su categoría.
    final transferencia = m.transferencia != null;
    return Tarjeta(
      margin: EdgeInsets.zero,
      color: marcado ? Paleta.actual.acentoSuave : null,
      child: Tocable(
        onTap: marcando ? onMarcar : abrir,
        onLongPress: onMarcar,
        child: ListTile(
          leading: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (hijo, a) => ScaleTransition(scale: a, child: hijo),
            child: marcado
                ? CircleAvatar(
                    key: const ValueKey(true),
                    backgroundColor: Paleta.acento,
                    child: Icon(Icons.check, color: Paleta.sobreAcento, size: 20),
                  )
                : CircleAvatar(
                    key: const ValueKey(false),
                    backgroundColor: transferencia ? v.fondo : colorDeCategoria(store, m.categoria),
                    child: Icon(
                      transferencia ? v.icono : iconoDeCategoria(m.categoria),
                      color: transferencia ? v.color : textoReparto,
                      size: 20,
                    ),
                  ),
          ),
          title: Text(tituloMovimiento(m)),
          subtitle: descripcionBreve(m).isEmpty ? null : Text(descripcionBreve(m)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${m.esIngreso ? '+' : '−'}${dinero(m.monto)}',
                style: tema.textTheme.titleSmall?.copyWith(
                  color: colorDe(m.tipo),
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (escritorio && !marcando)
                IconButton(
                  tooltip: 'Eliminar',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirmar(
                      context,
                      titulo: 'Eliminar Movimiento',
                      mensaje: '¿Eliminar "${tituloMovimiento(m)}" por ${dinero(m.monto)}?',
                    )) {
                      await store.eliminar(m.id);
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

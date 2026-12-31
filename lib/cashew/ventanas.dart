// Adaptado de Cashew (https://github.com/jameskokoska/Cashew), © James Kokoska y colaboradores.
// Licencia GPL-3.0 (ver LICENSE). Modificado para Finance el 31/12/2026.

import 'package:flutter/material.dart';

/// Marca que el contenido está dentro de una hoja de abajo (el formulario no dibuja su cuadro).
class DentroDeHoja extends InheritedWidget {
  const DentroDeHoja({super.key, required super.child});

  static bool de(BuildContext context) =>
      context.getInheritedWidgetOfExactType<DentroDeHoja>() != null;

  @override
  bool updateShouldNotify(DentroDeHoja oldWidget) => false;
}

/// Cuadro que aparece creciendo apenas, con un fundido. (openPopup de Cashew)
Future<T?> abrirVentana<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
}) {
  final temas = InheritedTheme.capture(
    from: context,
    to: Navigator.of(context, rootNavigator: true).context,
  );
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: barrierColor ?? Colors.black.withValues(alpha: 0.4),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, _, _) => temas.wrap(SafeArea(child: Builder(builder: builder))),
    transitionBuilder: (_, anim, _, hijo) => ScaleTransition(
      scale: Tween<double>(
        begin: anim.status == AnimationStatus.reverse ? 0.9 : 0.95,
        end: 1,
      ).animate(CurvedAnimation(parent: anim, curve: Curves.easeInOutQuart)),
      child: FadeTransition(opacity: anim, child: hijo),
    ),
  );
}

/// Formulario: en el teléfono sube desde abajo y se cierra deslizándolo; en la computadora
/// sale como ventana. (openBottomSheet de Cashew)
Future<T?> abrirFormulario<T>({required BuildContext context, required WidgetBuilder builder}) {
  if (MediaQuery.sizeOf(context).width >= 720) {
    return abrirVentana<T>(context: context, builder: builder);
  }
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    ),
    builder: (_) => DentroDeHoja(child: Builder(builder: builder)),
  );
}

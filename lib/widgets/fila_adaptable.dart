import 'package:flutter/material.dart';

import '../util/tema.dart' show radioControl;

/// Fila de lista con monto y botones a la derecha. Si no hay espacio (pantallas angostas),
/// el monto queda junto al título y los botones pasan a una segunda línea.
class FilaAdaptable extends StatelessWidget {
  const FilaAdaptable({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    required this.monto,
    this.acciones = const [],
    this.onTap,
    this.anchoMinimo = 560,
  });

  final Widget? leading;
  final Widget title;
  final Widget? subtitle;
  final Widget monto;
  final List<Widget> acciones;
  final VoidCallback? onTap;

  /// Ancho desde el cual todo cabe en una sola línea.
  final double anchoMinimo;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= anchoMinimo) {
          return ListTile(
            onTap: onTap,
            leading: leading,
            title: title,
            subtitle: subtitle,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [monto, const SizedBox(width: 8), ...acciones],
            ),
          );
        }
        final tema = Theme.of(context);
        return InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radioControl),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (leading != null) ...[leading!, const SizedBox(width: 12)],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DefaultTextStyle.merge(style: tema.textTheme.bodyLarge, child: title),
                          if (subtitle != null)
                            DefaultTextStyle.merge(
                              style: tema.textTheme.bodyMedium?.copyWith(
                                color: tema.colorScheme.onSurfaceVariant,
                              ),
                              child: subtitle!,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    monto,
                  ],
                ),
                if (acciones.isNotEmpty)
                  Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: acciones,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

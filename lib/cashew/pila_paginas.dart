// Adaptado de Cashew (https://github.com/jameskokoska/Cashew), © James Kokoska y colaboradores.
// Licencia GPL-3.0 (ver LICENSE). Modificado para Finance el 31/12/2026.

import 'package:flutter/material.dart';

/// Páginas principales: solo se crean al visitarlas, conservan su lugar (desplazamiento,
/// pestaña, filtros) al volver, y aparecen con un fundido. Las escondidas no se redibujan
/// hasta que se vuelve a ellas. (FadeIndexedStack + LazyIndexedStack de Cashew)
class PilaPaginas extends StatefulWidget {
  const PilaPaginas({super.key, required this.indice, required this.total, required this.pagina});

  final int indice;
  final int total;
  final Widget Function(int i) pagina;

  @override
  State<PilaPaginas> createState() => PilaPaginasState();
}

class PilaPaginasState extends State<PilaPaginas> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
    value: 1,
  );
  late final _hijos = List<Widget?>.filled(widget.total, null);
  late final _desplaza = List.generate(widget.total, (_) => ScrollController());
  late final _vuelta = List<int>.filled(widget.total, 0);

  /// Vuelve a abrir la página actual desde el principio (al tocarla otra vez en el menú).
  void reiniciar() => setState(() {
    _vuelta[widget.indice]++;
    _anim.forward(from: 0);
  });

  @override
  void didUpdateWidget(PilaPaginas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.indice != widget.indice) _anim.forward(from: 0);
  }

  @override
  void dispose() {
    _anim.dispose();
    for (final c in _desplaza) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.indice;
    _hijos[i] = KeyedSubtree(key: ValueKey(_vuelta[i]), child: widget.pagina(i));
    return FadeTransition(
      opacity: CurvedAnimation(parent: _anim, curve: Curves.easeOut),
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.012),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic)),
        child: IndexedStack(
          index: i,
          sizing: StackFit.expand,
          children: [
            for (var n = 0; n < widget.total; n++)
              TickerMode(
                enabled: n == i,
                child: ExcludeFocus(
                  excluding: n != i,
                  child: PrimaryScrollController(
                    controller: _desplaza[n],
                    child: _hijos[n] ?? const SizedBox.shrink(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

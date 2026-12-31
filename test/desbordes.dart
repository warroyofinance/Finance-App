import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Filas que se salen de su espacio (para saber cuál es cuando una prueba avisa de un
/// desborde). Cada texto dice el ancho disponible, lo que ocupan los hijos y quién es.
List<String> desbordes(WidgetTester tester) => [
  for (final r in tester.allRenderObjects.whereType<RenderFlex>())
    if (r.direction == Axis.horizontal && r.hasSize)
      ...() {
        var w = 0.0;
        final hijos = <String>[];
        var c = r.firstChild;
        while (c != null) {
          final caja = c;
          w += caja.size.width;
          hijos.add('${caja.size.width.round()} ${_quien(caja)}');
          c = (c.parentData! as FlexParentData).nextSibling;
        }
        return w > r.size.width + 0.5
            ? ['${r.size.width.round()} < ${w.round()}: ${_quien(r, 6)} | ${hijos.join(' / ')}']
            : <String>[];
      }(),
];

String _quien(RenderObject r, [int n = 2]) =>
    r.debugCreator.toString().split('←').take(n).map((x) => x.trim()).join(' < ');

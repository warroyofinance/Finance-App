import 'package:flutter/material.dart';

import '../models/movimiento.dart';
import 'tema.dart';

/// Verde de los ingresos y rojo de los gastos, legibles en el tema elegido (más claros en el
/// oscuro).
Color get colorIngreso => Paleta.positivo;
Color get colorEgreso =>
    Paleta.actual.brillo == Brightness.dark ? const Color(0xFFF08A7E) : const Color(0xFFDC2626);

Color colorDe(TipoMovimiento tipo) => tipo == TipoMovimiento.ingreso ? colorIngreso : colorEgreso;

IconData iconoDe(TipoMovimiento tipo) =>
    tipo == TipoMovimiento.ingreso ? Icons.arrow_downward : Icons.arrow_upward;

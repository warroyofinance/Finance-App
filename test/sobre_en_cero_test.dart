import 'package:finanzas_flutter/models/ahorro.dart';
import 'package:finanzas_flutter/models/financiero.dart';
import 'package:finanzas_flutter/widgets/campos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  MovAhorro mov(String id, TipoMovAhorro tipo, double monto) =>
      MovAhorro(id: id, tipo: tipo, monto: monto, fecha: DateTime(2026, 12, 1));

  test('el saldo de un sobre no arrastra restos de decimales', () {
    final s = Sobre(
      id: 's',
      bancoId: 'b',
      nombre: 'Disponible',
      movimientos: [
        mov('1', TipoMovAhorro.aporte, 0.1),
        mov('2', TipoMovAhorro.aporte, 0.2),
        mov('3', TipoMovAhorro.aporte, 1655.77),
        mov('4', TipoMovAhorro.retiro, 1655.77),
      ],
    );
    expect(s.saldo, 0.3);
    s.movimientos.add(mov('5', TipoMovAhorro.retiro, 0.3));
    expect(s.saldo, 0);
  });

  testWidgets('se puede retirar todo aunque el máximo traiga restos de decimales', (t) async {
    final form = GlobalKey<FormState>();
    final c = TextEditingController(text: '1342.78');
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: form,
            child: CampoMonto(controller: c, maximo: 1342.779999999996),
          ),
        ),
      ),
    );
    expect(form.currentState!.validate(), isTrue);
    c.text = '1342.80';
    expect(form.currentState!.validate(), isFalse);
  });
}

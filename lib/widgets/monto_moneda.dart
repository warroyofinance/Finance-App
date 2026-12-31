import 'package:flutter/material.dart';

import '../data/finanzas_store.dart';
import '../util/formato.dart';
import 'campos.dart';

/// Monto con selector de moneda (₡ / $). Si se elige la otra moneda, muestra el tipo de cambio
/// (editable) y cuánto es en la moneda principal. Así se registra "Spotify $2.99" y queda en
/// colones según el tipo de cambio.
class CampoMontoMoneda extends StatelessWidget {
  const CampoMontoMoneda({
    super.key,
    required this.store,
    required this.monto,
    required this.tipoCambio,
    required this.moneda,
    required this.onMoneda,
    this.etiqueta = 'Monto',
    this.focusNode,
    this.autofocus = false,
    this.onSubmitted,
    this.onCambio,
    this.conTipoCambio = true,
  });

  /// false: solo se elige la moneda (ej. al definir un pago mensual en dólares) y se muestra
  /// el equivalente al tipo de cambio de hoy, sin pedirlo.
  final bool conTipoCambio;

  final FinanzasStore store;
  final TextEditingController monto;

  /// Colones por dólar a usar (se muestra solo si la moneda no es la principal).
  final TextEditingController tipoCambio;
  final Moneda moneda;
  final ValueChanged<Moneda> onMoneda;
  final String etiqueta;
  final FocusNode? focusNode;
  final bool autofocus;
  final VoidCallback? onSubmitted;

  /// Para refrescar la conversión mientras se escribe.
  final VoidCallback? onCambio;

  bool get enOtra => moneda != monedaActual;

  /// Monto convertido a la moneda principal (null si falta algún dato).
  /// Moneda guardada como código ('USD'); null = la moneda principal.
  static String? codigoGuardado(Moneda m) => m == monedaActual ? null : m.codigo;

  static double? convertido(FinanzasStore store, String montoTexto, Moneda moneda, String tcTexto) {
    final m = leerMonto(montoTexto);
    if (m == null) return null;
    if (moneda == monedaActual) return m;
    final tc = leerMonto(tcTexto);
    if (tc == null || tc <= 0) return null;
    return store.aPrincipal(m, moneda.codigo, tipoCambio: tc);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final equivalente = convertido(store, monto.text, moneda, tipoCambio.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: CampoMonto(
                controller: monto,
                etiqueta: etiqueta,
                focusNode: focusNode,
                autofocus: autofocus,
                moneda: moneda,
                onSubmitted: onSubmitted,
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: SegmentedButton<Moneda>(
                showSelectedIcon: false,
                segments: [
                  for (final m in Moneda.values)
                    ButtonSegment(value: m, label: Text(m.simbolo), tooltip: m.nombre),
                ],
                selected: {moneda},
                onSelectionChanged: (s) {
                  if (tipoCambio.text.isEmpty && store.colonesPorDolar != null) {
                    tipoCambio.text = montoEditable(store.colonesPorDolar!);
                  }
                  onMoneda(s.first);
                },
              ),
            ),
          ],
        ),
        if (enOtra && !conTipoCambio)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              store.colonesPorDolar == null
                  ? 'Se convierte al tipo de cambio del día en que pagues.'
                  : switch (leerMonto(monto.text)) {
                      final m? =>
                        '≈ ${dinero(store.aPrincipal(m, moneda.codigo))} al tipo de cambio de hoy',
                      null => 'Se convierte al tipo de cambio del día en que pagues.',
                    },
              style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          ),
        if (enOtra && conTipoCambio) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: tipoCambio,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: const [FormateadorMiles()],
                  onChanged: (_) => onCambio?.call(),
                  decoration: InputDecoration(
                    labelText: 'Tipo de cambio (₡ por \$)',
                    helperText: store.tipoCambio == null
                        ? 'Sin conexión: escribilo a mano'
                        : 'BCCR hoy: venta ${montoEditable(store.tipoCambio!.venta)}',
                  ),
                  validator: (v) => (leerMonto(v) ?? 0) <= 0 ? 'Ingresá el tipo de cambio' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Se Registra Como'),
                  child: Text(
                    equivalente == null ? '—' : dinero(equivalente),
                    style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../data/finanzas_store.dart';
import '../widgets/encabezado_pagina.dart';
import 'financiero/sobres_view.dart';

/// Sobres bancarios (antes era una pestaña de Financiero).
class SobresPage extends StatelessWidget {
  const SobresPage({super.key, required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        EncabezadoPagina(titulo: 'Sobres Bancarios', store: store, conMes: false),
        Expanded(child: SobresView(store: store)),
      ],
    );
  }
}

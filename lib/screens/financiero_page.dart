import 'package:flutter/material.dart';

import '../data/finanzas_store.dart';
import '../widgets/encabezado_pagina.dart';
import '../models/credito.dart';
import 'financiero/compras_view.dart';
import 'financiero/creditos_view.dart';
import 'financiero/salario_view.dart';

/// Financiero: compras planeadas, créditos, cuotas y salario (los sobres tienen su página).
class FinancieroPage extends StatelessWidget {
  const FinancieroPage({super.key, required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          EncabezadoPagina(titulo: 'Financiero', store: store, conMes: false),
          const TabBar(
            tabAlignment: TabAlignment.start,
            isScrollable: true,
            padding: EdgeInsets.symmetric(horizontal: 12),
            tabs: [
              Tab(icon: Icon(Icons.shopping_bag_outlined, size: 20), text: 'Compras'),
              Tab(icon: Icon(Icons.account_balance_outlined, size: 20), text: 'Créditos'),
              Tab(icon: Icon(Icons.credit_card, size: 20), text: 'Cuotas'),
              Tab(icon: Icon(Icons.payments_outlined, size: 20), text: 'Salario'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                ComprasView(store: store),
                CreditosView(store: store, tipo: TipoCredito.prestamo),
                CreditosView(store: store, tipo: TipoCredito.cuotas),
                SalarioView(store: store),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

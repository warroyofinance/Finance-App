import 'package:flutter/material.dart';

/// Páginas de la app, en el orden del menú. Configuración va aparte (perfil).
enum Pagina {
  inicio('Inicio', 'Inicio', Icons.home_outlined, Icons.home_rounded),
  movimientos('Movimientos', 'Movimientos', Icons.receipt_long_outlined, Icons.receipt_long),
  cargaDatos('Carga de Datos', 'Carga', Icons.upload_file_outlined, Icons.upload_file),
  presupuestos('Presupuestos', 'Presupuestos', Icons.donut_small_outlined, Icons.donut_small),
  ahorros('Ahorros', 'Ahorros', Icons.savings_outlined, Icons.savings),
  pagosCobros('Pagos y Cobros', 'Pagos', Icons.event_note_outlined, Icons.event_note),
  financiero('Financiero', 'Financiero', Icons.insights_outlined, Icons.insights),
  sobres('Sobres Bancarios', 'Sobres', Icons.mail_outline, Icons.mail),
  inventario('Inventario Personal', 'Inventario', Icons.inventory_2_outlined, Icons.inventory_2),
  apuntes('Apuntes', 'Apuntes', Icons.sticky_note_2_outlined, Icons.sticky_note_2),
  configuracion('Configuración', 'Configuración', Icons.settings_outlined, Icons.settings);

  const Pagina(this.nombre, this.corto, this.icono, this.iconoActivo);

  final String nombre;

  /// Nombre corto para la barra de abajo del teléfono.
  final String corto;
  final IconData icono;
  final IconData iconoActivo;

  /// Las que aparecen en el menú (todas menos Configuración).
  static List<Pagina> get delPanel => values.where((p) => p != configuracion).toList();

  /// Las que se pueden poner en la barra de abajo del teléfono (y aparecen en "Más").
  static List<Pagina> get elegibles =>
      values.where((p) => p != inicio && p != configuracion).toList();

  static Pagina? porNombre(String nombre) => values.asNameMap()[nombre];
}

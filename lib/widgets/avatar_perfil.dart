import 'dart:convert';

import 'package:flutter/material.dart';

/// Foto de perfil redonda; si no hay foto, muestra las iniciales del nombre.
class AvatarPerfil extends StatelessWidget {
  const AvatarPerfil({super.key, required this.nombre, this.fotoBase64, this.radio = 20});

  final String nombre;
  final String? fotoBase64;
  final double radio;

  String get _iniciales {
    final partes = nombre.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (partes.isEmpty) return '?';
    return partes.take(2).map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final foto = fotoBase64;
    return CircleAvatar(
      radius: radio,
      backgroundColor: cs.primary,
      foregroundImage: foto == null ? null : MemoryImage(base64Decode(foto)),
      child: Text(
        _iniciales,
        style: TextStyle(color: cs.onPrimary, fontWeight: FontWeight.w700, fontSize: radio * 0.8),
      ),
    );
  }
}

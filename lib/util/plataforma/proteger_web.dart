import 'dart:typed_data';

/// En la web no hay DPAPI: no se cifra nada (la sesión no se recuerda con contraseña).
Uint8List? protegerDatos(Uint8List datos) => null;

Uint8List? desprotegerDatos(Uint8List datos) => null;

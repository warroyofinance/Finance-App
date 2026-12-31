// Funciones que solo existen en la versión web (márgenes del iPhone, Face ID, enlaces de
// atajos). En Windows no hacen nada.
export 'plataforma/navegador_io.dart' if (dart.library.js_interop) 'plataforma/navegador_web.dart';

// Cifrado de la sesión recordada: DPAPI en Windows; en la web no se cifra (y no se recuerda).
export 'plataforma/proteger_windows.dart'
    if (dart.library.js_interop) 'plataforma/proteger_web.dart';

// Genera el ícono de la app a partir de una imagen fuente.
//
//   dart run tool/generar_icono.dart <imagen>
//
// - Recorta el cuadro redondeado del ícono (quita el fondo blanco alrededor).
// - Deja las esquinas transparentes con un borde suavizado.
// - Escribe windows/runner/resources/app_icon.ico (varios tamaños, para ventana y barra
//   de tareas) y assets/icono.png (logo dentro de la app).
import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('Uso: dart run tool/generar_icono.dart <imagen>');
    exit(64);
  }
  final fuente = img.decodeImage(File(args.first).readAsBytesSync());
  if (fuente == null) {
    stderr.writeln('No se pudo leer la imagen');
    exit(1);
  }
  final base = fuente.convert(numChannels: 4);

  bool esFondo(img.Pixel p) => p.a < 20 || (p.r > 225 && p.g > 225 && p.b > 225);

  // 1. Caja del ícono: filas/columnas con suficientes píxeles que no son fondo.
  int primero(int n, bool Function(int) tieneIcono) {
    for (var i = 0; i < n; i++) {
      if (tieneIcono(i)) return i;
    }
    return 0;
  }

  bool filaConIcono(int y) {
    var c = 0;
    for (var x = 0; x < base.width; x++) {
      if (!esFondo(base.getPixel(x, y))) c++;
    }
    return c > base.width * 0.2;
  }

  bool columnaConIcono(int x) {
    var c = 0;
    for (var y = 0; y < base.height; y++) {
      if (!esFondo(base.getPixel(x, y))) c++;
    }
    return c > base.height * 0.2;
  }

  final arriba = primero(base.height, filaConIcono);
  final abajo = base.height - 1 - primero(base.height, (i) => filaConIcono(base.height - 1 - i));
  final izq = primero(base.width, columnaConIcono);
  final der = base.width - 1 - primero(base.width, (i) => columnaConIcono(base.width - 1 - i));
  final lado = math.max(der - izq, abajo - arriba) + 1;
  final cx = (izq + der) / 2, cy = (arriba + abajo) / 2;
  final recorte = img.copyCrop(
    base,
    x: (cx - lado / 2).round(),
    y: (cy - lado / 2).round(),
    width: lado,
    height: lado,
  );

  // 2. Radio de las esquinas: sobre la diagonal desde la esquina, el borde redondeado
  //    aparece a una distancia t = r·(1 − 1/√2).
  var t = 0;
  while (t < lado ~/ 2 && esFondo(recorte.getPixel(t, t))) {
    t++;
  }
  final radio = (t / (1 - 1 / math.sqrt2)).clamp(lado * 0.08, lado * 0.3);
  stdout.writeln('Ícono: ${lado}px, radio de esquina ≈ ${radio.round()}px');

  // 3. Máscara de rectángulo redondeado (1,2% hacia adentro para no dejar halo blanco).
  final margen = lado * 0.012;
  final r = radio - margen * 0.5;
  final limite = lado - margen;
  for (var y = 0; y < lado; y++) {
    for (var x = 0; x < lado; x++) {
      final px = x + 0.5, py = y + 0.5;
      // Distancia con signo al rectángulo redondeado [margen, limite].
      final qx = math.max(math.max(margen + r - px, px - (limite - r)), 0.0);
      final qy = math.max(math.max(margen + r - py, py - (limite - r)), 0.0);
      final dentroX = px - margen, dentroY = py - margen;
      double cobertura;
      if (dentroX < 0 || dentroY < 0 || px > limite || py > limite) {
        cobertura = 0;
      } else if (qx > 0 && qy > 0) {
        final d = math.sqrt(qx * qx + qy * qy) - r;
        cobertura = (0.5 - d).clamp(0.0, 1.0);
      } else {
        final bordes = [px - margen, py - margen, limite - px, limite - py].reduce(math.min);
        cobertura = (bordes + 0.5).clamp(0.0, 1.0);
      }
      final p = recorte.getPixel(x, y);
      p.a = (p.a * cobertura).round();
    }
  }

  // 4. Salidas.
  img.Image tamano(int s) => img.copyResize(
    recorte,
    width: s,
    height: s,
    interpolation: s < lado ~/ 2 ? img.Interpolation.average : img.Interpolation.cubic,
  );

  final tamanos = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256];
  final ico = img.IcoEncoder().encodeImages([for (final s in tamanos) tamano(s)]);
  File('windows/runner/resources/app_icon.ico').writeAsBytesSync(ico);
  Directory('assets').createSync();
  File('assets/icono.png').writeAsBytesSync(img.encodePng(tamano(512)));
  stdout.writeln(
    'Listo: windows/runner/resources/app_icon.ico (${tamanos.join(', ')}) y assets/icono.png',
  );
}

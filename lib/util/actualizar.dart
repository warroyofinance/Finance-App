import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// El de la app abierta (null en las pruebas).
Actualizador? actualizadorApp;

/// Actualizaciones automáticas desde GitHub Releases (el mismo repositorio público donde
/// se publicaba la Finance anterior). Las versiones de esta app llevan la etiqueta
/// `flutter-v<versión>` y el instalador `Finance-Setup-<versión>.exe`.
///
/// Al abrir (y cada 6 horas) busca una versión nueva y la descarga en segundo plano. Cuando
/// está lista se avisa arriba con "Actualizar ahora"; si no se toca, se instala sola al cerrar.
class Actualizador extends ChangeNotifier {
  Actualizador({required this.versionActual});

  static const repositorio = 'warroyofinance/Finance-App';
  static const prefijoEtiqueta = 'flutter-v';

  final String versionActual;

  /// Versión nueva ya descargada y lista para instalar.
  String? lista;
  File? _instalador;
  Timer? _timer;
  bool _buscando = false;

  /// Solo en la app instalada (no al programar ni en las pruebas).
  static bool get disponible => kReleaseMode && !kIsWeb && Platform.isWindows;

  void iniciar() {
    if (!disponible) return;
    unawaited(buscar());
    _timer = Timer.periodic(const Duration(hours: 6), (_) => buscar());
  }

  Future<void> buscar() async {
    if (_buscando || lista != null) return;
    _buscando = true;
    final cliente = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final r = await cliente.getUrl(
        Uri.parse('https://api.github.com/repos/$repositorio/releases?per_page=100'),
      );
      r.headers
        ..set(HttpHeaders.userAgentHeader, 'Finance')
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      final resp = await r.close();
      if (resp.statusCode != 200) return;
      final releases = jsonDecode(await resp.transform(utf8.decoder).join()) as List;
      final nueva = elegirVersion(releases, versionActual);
      if (nueva == null) return;
      final (version, url, tamano) = nueva;
      final carpeta = Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}Finance-actualizacion',
      );
      await carpeta.create(recursive: true);
      final archivo = File('${carpeta.path}${Platform.pathSeparator}Finance-Setup-$version.exe');
      if (!await archivo.exists() || await archivo.length() != tamano) {
        final parcial = File('${archivo.path}.parcial');
        final d = await cliente.getUrl(Uri.parse(url));
        d.headers.set(HttpHeaders.userAgentHeader, 'Finance');
        final dr = await d.close();
        if (dr.statusCode != 200) return;
        await dr.pipe(parcial.openWrite());
        if (await parcial.length() != tamano) return;
        await parcial.rename(archivo.path);
      }
      _instalador = archivo;
      lista = version;
      notifyListeners();
    } catch (_) {
      // Sin internet o GitHub no responde: se reintenta más tarde.
    } finally {
      cliente.close(force: true);
      _buscando = false;
    }
  }

  /// Instala la versión nueva sin preguntar nada y vuelve a abrir la app.
  Future<void> instalarYReiniciar() => _instalar(reabrir: true);

  /// Al cerrar la app: si hay una versión descargada, se instala sola (sin volver a abrir).
  Future<void> alCerrar() => _instalar(reabrir: false);

  Future<void> _instalar({required bool reabrir}) async {
    final i = _instalador;
    if (i == null || !await i.exists()) return;
    await Process.start(i.path, ['/S', if (reabrir) '/ABRIR'], mode: ProcessStartMode.detached);
    _instalador = null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// La versión más nueva publicada para esta app que sea mayor a [actual]:
/// (versión, url del instalador, tamaño en bytes). Ignora las versiones de la Finance anterior.
(String, String, int)? elegirVersion(List<dynamic> releases, String actual) {
  (String, String, int)? mejor;
  for (final r in releases) {
    if (r is! Map || r['draft'] == true || r['prerelease'] == true) continue;
    final etiqueta = '${r['tag_name'] ?? ''}';
    if (!etiqueta.startsWith(Actualizador.prefijoEtiqueta)) continue;
    final version = etiqueta.substring(Actualizador.prefijoEtiqueta.length);
    if (compararVersiones(version, mejor?.$1 ?? actual) <= 0) continue;
    for (final a in (r['assets'] as List? ?? const [])) {
      final nombre = '${a['name']}';
      if (nombre.startsWith('Finance-Setup-') && nombre.endsWith('.exe')) {
        mejor = (version, '${a['browser_download_url']}', (a['size'] as num).toInt());
        break;
      }
    }
  }
  return mejor;
}

/// Compara "0.18.0" con "0.17.2": positivo si a es más nueva.
int compararVersiones(String a, String b) {
  List<int> partes(String v) => [for (final p in v.split('.')) int.tryParse(p) ?? 0];
  final x = partes(a), y = partes(b);
  for (var i = 0; i < 3; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d;
  }
  return 0;
}

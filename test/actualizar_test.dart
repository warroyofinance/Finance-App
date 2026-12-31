import 'package:finanzas_flutter/util/actualizar.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object> release(String etiqueta, String instalador, {bool draft = false}) => {
  'tag_name': etiqueta,
  'draft': draft,
  'prerelease': false,
  'assets': [
    {'name': instalador, 'browser_download_url': 'https://x/$instalador', 'size': 100},
  ],
};

void main() {
  test('compara versiones por número', () {
    expect(compararVersiones('0.18.0', '0.17.9'), greaterThan(0));
    expect(compararVersiones('0.9.0', '0.10.0'), lessThan(0));
    expect(compararVersiones('1.0.0', '1.0.0'), 0);
  });

  test('elige la versión más nueva de esta app e ignora la Finance anterior', () {
    final releases = [
      release('v1.70.0', 'Finance-Setup-1.70.0.exe'), // la Finance anterior (Electron)
      release('flutter-v0.19.0', 'Finance-Setup-0.19.0.exe', draft: true),
      release('flutter-v0.18.2', 'Finance-Setup-0.18.2.exe'),
      release('flutter-v0.18.1', 'Finance-Setup-0.18.1.exe'),
    ];
    final v = elegirVersion(releases, '0.18.0');
    expect(v?.$1, '0.18.2');
    expect(v?.$2, 'https://x/Finance-Setup-0.18.2.exe');
    expect(elegirVersion(releases, '0.18.2'), isNull);
    expect(elegirVersion([release('v1.70.0', 'Finance-Setup-1.70.0.exe')], '0.18.0'), isNull);
  });
}

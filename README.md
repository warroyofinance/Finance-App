# Finance

App de finanzas personales hecha con Flutter (Windows y web).

## Licencia

Finance se distribuye bajo la GNU General Public License v3.0 (ver [LICENSE](LICENSE)).

Incluye código adaptado de [Cashew](https://github.com/jameskokoska/Cashew), © James Kokoska y
colaboradores, también bajo GPL-3.0. Los archivos adaptados están en `lib/cashew/` (además de
partes de `lib/widgets/movimiento_tile.dart` y `lib/widgets/reparto.dart`) y fueron modificados
para Finance desde el 31/12/2026. Finance no está afiliada a Cashew ni usa su marca.

## Compilar

```
flutter pub get
flutter build windows --release
flutter build web --release
```

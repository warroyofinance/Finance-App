import 'package:flutter/material.dart';

/// Temas de la app (se eligen en Configuración). El ícono de la app cambia con el tema.
enum TemaApp {
  verde('Verde', 'icono_verde'),
  azul('Claro Azul', 'icono_azul'),
  oscuro('Oscuro', 'icono_oscuro');

  const TemaApp(this.nombre, this.icono);

  final String nombre;

  /// Archivo del ícono de este tema (assets/iconos/<icono>.png y .ico).
  final String icono;

  String get rutaIcono => 'assets/iconos/$icono.png';

  /// Lee el tema guardado (los datos viejos tenían "claro", "oscuro", "verde" o "finance").
  static TemaApp desde(String? nombre) => switch (nombre) {
    'azul' || 'claro' => azul,
    'oscuro' => oscuro,
    _ => verde,
  };
}

/// Colores de un tema.
class ColoresTema {
  const ColoresTema({
    required this.brillo,
    required this.fondo,
    required this.tarjeta,
    required this.tarjeta2,
    required this.suave,
    required this.fuerte,
    required this.campo,
    required this.borde,
    required this.texto,
    required this.textoSuave,
    required this.acento,
    required this.sobreAcento,
    required this.acentoSuave,
    required this.enlace,
    required this.heroe,
    required this.heroeTexto,
    required this.oscuro,
    required this.oscuroTexto,
    required this.oscuroSub,
    required this.oscuroResalte,
    required this.menuFondo,
    required this.menuBorde,
    required this.menuMarca,
    required this.menuTexto,
    required this.menuTextoActivo,
    required this.menuFondoActivo,
    required this.menuIcono,
    required this.menuIconoActivo,
    required this.menuIa,
    required this.positivo,
    required this.aviso,
    required this.categorias,
    required this.tintes,
    required this.gasto,
    required this.ingreso,
    required this.traspaso,
    required this.azul,
  });

  final Brightness brillo;
  final Color fondo, tarjeta, tarjeta2, suave, fuerte, campo, borde, texto, textoSuave;
  final Color acento, sobreAcento, acentoSuave, enlace;

  /// Tarjeta del saldo.
  final Color heroe, heroeTexto;

  /// Tarjeta oscura (ahorros).
  final Color oscuro, oscuroTexto, oscuroSub, oscuroResalte;

  /// Menú lateral de la computadora.
  final Color menuFondo, menuBorde, menuMarca, menuTexto, menuTextoActivo, menuFondoActivo;
  final Color menuIcono, menuIconoActivo, menuIa;
  final Color positivo, aviso;

  /// Colores para categorías y sobres, y su fondo suave.
  final List<Color> categorias, tintes;

  /// (fondo, color) del ícono de cada tipo de movimiento.
  final (Color, Color) gasto, ingreso, traspaso, azul;
}

const _verde = ColoresTema(
  brillo: Brightness.light,
  fondo: Color(0xFFF3F4EF),
  tarjeta: Colors.white,
  tarjeta2: Colors.white,
  suave: Color(0xFFECEEE8),
  fuerte: Color(0xFFE6E8E1),
  campo: Color(0xFFF8F9F5),
  borde: Color(0xFFDDE0D8),
  texto: Color(0xFF14211C),
  textoSuave: Color(0xFF5B6660),
  acento: Color(0xFF0F5C4D),
  sobreAcento: Colors.white,
  acentoSuave: Color(0xFFDCE6E1),
  enlace: Color(0xFF0F5C4D),
  heroe: Color(0xFF0F5C4D),
  heroeTexto: Colors.white,
  oscuro: Color(0xFF14211C),
  oscuroTexto: Colors.white,
  oscuroSub: Color(0xFFB7C2BC),
  oscuroResalte: Color(0xFF7FD1B9),
  menuFondo: Color(0xFF14211C),
  menuBorde: Color(0xFF14211C),
  menuMarca: Colors.white,
  menuTexto: Color(0xFFC9D2CD),
  menuTextoActivo: Colors.white,
  menuFondoActivo: Color(0x1AFFFFFF),
  menuIcono: Color(0xFF93A29A),
  menuIconoActivo: Color(0xFF7FD1B9),
  menuIa: Color(0x0FFFFFFF),
  positivo: Color(0xFF0F6B3A),
  aviso: Color(0xFFB4530E),
  categorias: [Color(0xFF0F5C4D), Color(0xFF7FB3A5), Color(0xFFD29A52), Color(0xFF1F3A8A)],
  tintes: [Color(0xFFDCE6E1), Color(0xFFE6F0EC), Color(0xFFF6E7DA), Color(0xFFE3E8F4)],
  gasto: (Color(0xFFF6E7DA), Color(0xFF8A3A08)),
  ingreso: (Color(0xFFE2EFE7), Color(0xFF0F5132)),
  traspaso: (Color(0xFFDCE6E1), Color(0xFF0F5C4D)),
  azul: (Color(0xFFE3E8F4), Color(0xFF1F3A8A)),
);

const _azul = ColoresTema(
  brillo: Brightness.light,
  fondo: Color(0xFFF4F7FC),
  tarjeta: Colors.white,
  tarjeta2: Color(0xFFFAFCFF),
  suave: Color(0xFFEBF0F7),
  fuerte: Color(0xFFE1E7F2),
  campo: Color(0xFFF7F9FD),
  borde: Color(0xFFDCE3EE),
  texto: Color(0xFF0F1B2D),
  textoSuave: Color(0xFF55627A),
  acento: Color(0xFF1E5BD6),
  sobreAcento: Colors.white,
  acentoSuave: Color(0xFFE3ECFB),
  enlace: Color(0xFF1E5BD6),
  heroe: Color(0xFF1E5BD6),
  heroeTexto: Colors.white,
  oscuro: Color(0xFF0F2A5C),
  oscuroTexto: Colors.white,
  oscuroSub: Color(0xFFB9C8E6),
  oscuroResalte: Color(0xFF9CC0FF),
  menuFondo: Colors.white,
  menuBorde: Color(0xFFDCE3EE),
  menuMarca: Color(0xFF0F1B2D),
  menuTexto: Color(0xFF3A475E),
  menuTextoActivo: Color(0xFF1747B0),
  menuFondoActivo: Color(0xFFE3ECFB),
  menuIcono: Color(0xFF7A88A0),
  menuIconoActivo: Color(0xFF1E5BD6),
  menuIa: Color(0xFFF0F5FD),
  positivo: Color(0xFF0F6B3A),
  aviso: Color(0xFFB4530E),
  categorias: [Color(0xFF1E5BD6), Color(0xFF7DA2E8), Color(0xFFE0913F), Color(0xFF0F2A5C)],
  tintes: [Color(0xFFE3ECFB), Color(0xFFEDF2FC), Color(0xFFFBEBDD), Color(0xFFE1E6F0)],
  gasto: (Color(0xFFFBEBDD), Color(0xFF8A3A08)),
  ingreso: (Color(0xFFE2EFE7), Color(0xFF0F5132)),
  traspaso: (Color(0xFFE3ECFB), Color(0xFF1747B0)),
  azul: (Color(0xFFE8E6F8), Color(0xFF4B3FA8)),
);

const _oscuro = ColoresTema(
  brillo: Brightness.dark,
  fondo: Color(0xFF0E1412),
  tarjeta: Color(0xFF17201D),
  tarjeta2: Color(0xFF1B2522),
  suave: Color(0xFF222C28),
  fuerte: Color(0xFF26302C),
  campo: Color(0xFF1B2522),
  borde: Color(0xFF26302C),
  texto: Color(0xFFE8EEEB),
  textoSuave: Color(0xFF9AA7A1),
  acento: Color(0xFF3FBF9A),
  sobreAcento: Color(0xFF0A0F0D),
  acentoSuave: Color(0xFF1C3A32),
  enlace: Color(0xFF5FD3AE),
  heroe: Color(0xFF1C3A32),
  heroeTexto: Color(0xFFE8EEEB),
  oscuro: Color(0xFF121A17),
  oscuroTexto: Color(0xFFE8EEEB),
  oscuroSub: Color(0xFF9AA7A1),
  oscuroResalte: Color(0xFF5FD3AE),
  menuFondo: Color(0xFF0A0F0D),
  menuBorde: Color(0xFF1C2421),
  menuMarca: Color(0xFFE8EEEB),
  menuTexto: Color(0xFFAEB9B4),
  menuTextoActivo: Colors.white,
  menuFondoActivo: Color(0x14FFFFFF),
  menuIcono: Color(0xFF6F7C76),
  menuIconoActivo: Color(0xFF3FBF9A),
  menuIa: Color(0x143FBF9A),
  positivo: Color(0xFF5BD69A),
  aviso: Color(0xFFF0A35E),
  categorias: [Color(0xFF3FBF9A), Color(0xFF7DA2E8), Color(0xFFF0A35E), Color(0xFFC59BEA)],
  tintes: [Color(0x293FBF9A), Color(0x2E7DA2E8), Color(0x29F0A35E), Color(0x29C59BEA)],
  gasto: (Color(0x29F0A35E), Color(0xFFF0A35E)),
  ingreso: (Color(0x295BD69A), Color(0xFF5BD69A)),
  traspaso: (Color(0x293FBF9A), Color(0xFF5FD3AE)),
  azul: (Color(0x2E7DA2E8), Color(0xFF9DB8F0)),
);

ColoresTema coloresDe(TemaApp t) => switch (t) {
  TemaApp.verde => _verde,
  TemaApp.azul => _azul,
  TemaApp.oscuro => _oscuro,
};

/// Colores del tema elegido (se cambian al elegir otro tema; toda la app se vuelve a dibujar).
abstract final class Paleta {
  static ColoresTema _c = _verde;
  static TemaApp tema = TemaApp.verde;

  static void usar(TemaApp t) {
    tema = t;
    _c = coloresDe(t);
  }

  static ColoresTema get actual => _c;
  static Color get fondo => _c.fondo;
  static Color get tarjeta => _c.tarjeta;
  static Color get tarjeta2 => _c.tarjeta2;
  static Color get suave => _c.suave;
  static Color get fuerte => _c.fuerte;
  static Color get campo => _c.campo;
  static Color get borde => _c.borde;
  static Color get texto => _c.texto;
  static Color get textoSuave => _c.textoSuave;
  static Color get acento => _c.acento;
  static Color get sobreAcento => _c.sobreAcento;
  static Color get acentoSuave => _c.acentoSuave;
  static Color get enlace => _c.enlace;
  static Color get aviso => _c.aviso;
  static Color get positivo => _c.positivo;
}

/// Familias de letra incluidas en la app. DM Sans no trae el "₡": lo toma de Space Grotesk.
const letraTexto = 'DMSans';
const letraNumeros = 'SpaceGrotesk';
const _respaldo = [letraNumeros];

/// Estilo de los montos y números grandes (Space Grotesk).
TextStyle estiloMonto(double tamano, {Color? color, FontWeight peso = FontWeight.w600}) =>
    TextStyle(
      fontFamily: letraNumeros,
      fontSize: tamano,
      fontWeight: peso,
      color: color,
      letterSpacing: tamano >= 28 ? -0.5 : 0,
    );

const radioTarjeta = 28.0;
const radioControl = 16.0;

ThemeData temaDe(TemaApp tema) {
  Paleta.usar(tema);
  final c = coloresDe(tema);
  final p = (
    brillo: c.brillo,
    primario: c.acento,
    sobrePrimario: c.sobreAcento,
    fondo: c.fondo,
    tarjeta: c.tarjeta,
    tarjetaSuave: c.suave,
    tarjetaFuerte: c.fuerte,
    campo: c.campo,
    borde: c.borde,
    texto: c.texto,
    textoSuave: c.textoSuave,
  );
  final esquema = ColorScheme.fromSeed(seedColor: p.primario, brightness: p.brillo).copyWith(
    primary: p.primario,
    onPrimary: p.sobrePrimario,
    primaryContainer: c.acentoSuave,
    onPrimaryContainer: c.brillo == Brightness.dark ? c.texto : c.acento,
    surface: p.tarjeta,
    onSurface: p.texto,
    onSurfaceVariant: p.textoSuave,
    surfaceContainerLowest: p.tarjeta,
    surfaceContainerLow: p.tarjetaSuave,
    surfaceContainer: p.tarjetaSuave,
    surfaceContainerHigh: p.tarjetaFuerte,
    surfaceContainerHighest: p.tarjetaFuerte,
    outline: p.textoSuave,
    outlineVariant: p.borde,
    surfaceTint: Colors.transparent,
  );
  // DM Sans para todo; títulos grandes en Space Grotesk.
  final base = ThemeData(brightness: p.brillo).textTheme
      .apply(fontFamily: letraTexto, bodyColor: p.texto, displayColor: p.texto);
  TextStyle? grotesk(TextStyle? t) => t?.copyWith(
    fontFamily: letraNumeros,
    fontWeight: FontWeight.w600,
    fontFamilyFallback: _respaldo,
  );
  TextStyle? conRespaldo(TextStyle? t) => t?.copyWith(fontFamilyFallback: _respaldo);
  final textos = base.copyWith(
    displayLarge: grotesk(base.displayLarge),
    displayMedium: grotesk(base.displayMedium),
    displaySmall: grotesk(base.displaySmall),
    headlineLarge: grotesk(base.headlineLarge),
    headlineMedium: grotesk(base.headlineMedium),
    headlineSmall: grotesk(base.headlineSmall),
    titleLarge: conRespaldo(base.titleLarge),
    titleMedium: conRespaldo(base.titleMedium),
    titleSmall: conRespaldo(base.titleSmall),
    bodyLarge: conRespaldo(base.bodyLarge),
    bodyMedium: conRespaldo(base.bodyMedium),
    bodySmall: conRespaldo(base.bodySmall),
    labelLarge: conRespaldo(base.labelLarge),
    labelMedium: conRespaldo(base.labelMedium),
    labelSmall: conRespaldo(base.labelSmall),
  );
  // Botones y selectores en forma de píldora (bordes completamente redondos).
  const redondeado = StadiumBorder();
  final bordeCampo = OutlineInputBorder(
    borderRadius: BorderRadius.circular(radioControl),
    borderSide: BorderSide(color: p.borde),
  );
  const rellenoBoton = EdgeInsets.symmetric(horizontal: 18, vertical: 14);

  return ThemeData(
    colorScheme: esquema,
    fontFamily: letraTexto,
    fontFamilyFallback: _respaldo,
    textTheme: textos,
    scaffoldBackgroundColor: p.fondo,
    canvasColor: p.tarjeta,
    dividerTheme: DividerThemeData(color: p.borde, space: 1),
    cardTheme: CardThemeData(
      color: p.tarjeta,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radioTarjeta),
        side: BorderSide(color: p.borde),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.tarjeta,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radioTarjeta)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.campo,
      border: bordeCampo,
      enabledBorder: bordeCampo,
      focusedBorder: bordeCampo.copyWith(borderSide: BorderSide(color: p.primario, width: 1.6)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(padding: rellenoBoton, shape: redondeado),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: rellenoBoton,
        shape: redondeado,
        side: BorderSide(color: p.borde),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: redondeado)),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(shape: redondeado)),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        side: BorderSide(color: p.borde),
        shape: redondeado,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide(color: p.borde),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    expansionTileTheme: ExpansionTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radioControl)),
      collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radioControl)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.tarjeta,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radioControl),
        side: BorderSide(color: p.borde),
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(p.tarjeta),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radioControl),
            side: BorderSide(color: p.borde),
          ),
        ),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.primario,
      foregroundColor: p.sobrePrimario,
      shape: const CircleBorder(),
      elevation: 3,
    ),
    snackBarTheme: SnackBarThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radioControl)),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: p.texto.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: TextStyle(color: p.tarjeta, fontSize: 12),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: p.tarjeta,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(radioTarjeta)),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      dividerColor: p.borde,
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(color: p.primario, width: 3),
        borderRadius: BorderRadius.circular(3),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: p.tarjeta,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radioTarjeta)),
    ),
  );
}

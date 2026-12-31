import 'package:flutter/material.dart';

import '../../data/finanzas_store.dart';
import '../../main.dart' show nombreApp;
import '../../util/tema.dart';
import '../../widgets/avatar_perfil.dart';
import '../asistente_page.dart';
import '../paginas.dart';

/// Diseño de COMPUTADORA: menú lateral con el logo (clic para plegarlo o desplegarlo), las
/// páginas, el Asistente IA y el perfil (abre Configuración). Plegado: solo íconos.
/// Los colores salen del tema elegido.
class MenuLateral extends StatelessWidget {
  const MenuLateral({
    super.key,
    required this.store,
    required this.seleccion,
    required this.onSeleccion,
    this.compacto = false,
    this.onAlternar,
  });

  final FinanzasStore store;
  final Pagina seleccion;
  final ValueChanged<Pagina> onSeleccion;
  final bool compacto;

  /// Plegar o desplegar el menú (clic en el logo).
  final VoidCallback? onAlternar;

  @override
  Widget build(BuildContext context) {
    final c = Paleta.actual;
    final nombre = store.nombreUsuario;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: compacto ? 84 : 260,
      // Panel flotante con las esquinas bien redondeadas.
      margin: const EdgeInsets.fromLTRB(12, 12, 0, 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.menuFondo,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: c.menuBorde),
      ),
      // Durante la animación el contenido se adapta al ancho real (así no se sale nada).
      child: LayoutBuilder(
        builder: (context, caja) {
          final plegado = compacto || caja.maxWidth < 200;
          return SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 22, 14, 18),
                  child: Semantics(
                    label: onAlternar == null
                        ? null
                        : (plegado ? 'Mostrar panel' : 'Ocultar panel'),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: onAlternar,
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Row(
                          mainAxisAlignment: plegado
                              ? MainAxisAlignment.center
                              : MainAxisAlignment.start,
                          children: [
                            Image.asset(
                              Paleta.tema.rutaIcono,
                              width: plegado ? 40 : 48,
                              height: plegado ? 40 : 48,
                              filterQuality: FilterQuality.medium,
                            ),
                            if (!plegado) ...[
                              const SizedBox(width: 12),
                              Flexible(
                                child: Text(nombreApp, style: estiloMonto(24, color: c.menuMarca)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    children: [
                      for (final p in Pagina.delPanel)
                        _ItemMenu(
                          icono: seleccion == p ? p.iconoActivo : p.icono,
                          texto: p.nombre,
                          activo: seleccion == p,
                          compacto: plegado,
                          onTap: () => onSeleccion(p),
                        ),
                      const SizedBox(height: 18),
                      // Asistente IA.
                      Tooltip(
                        message: plegado ? 'Asistente IA' : '',
                        child: Material(
                          color: c.menuIa,
                          borderRadius: BorderRadius.circular(24),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(24),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(builder: (_) => AsistentePage(store: store)),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                mainAxisAlignment: plegado
                                    ? MainAxisAlignment.center
                                    : MainAxisAlignment.start,
                                children: [
                                  Icon(Icons.auto_awesome, size: 17, color: c.menuIconoActivo),
                                  if (!plegado) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      'Asistente IA',
                                      style: TextStyle(
                                        color: c.menuMarca,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Perfil: abre Configuración.
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
                  child: Tooltip(
                    message: plegado ? Pagina.configuracion.nombre : '',
                    child: Material(
                      color: seleccion == Pagina.configuracion
                          ? c.menuFondoActivo
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(22),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () => onSeleccion(Pagina.configuracion),
                        child: Padding(
                          padding: EdgeInsets.all(plegado ? 6 : 10),
                          child: Row(
                            mainAxisAlignment: plegado
                                ? MainAxisAlignment.center
                                : MainAxisAlignment.start,
                            children: [
                              AvatarPerfil(
                                nombre: nombre.isEmpty ? 'Mi perfil' : nombre,
                                fotoBase64: store.fotoPerfil,
                                radio: 18,
                              ),
                              if (!plegado) ...[
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    nombre.isEmpty ? 'Mi Perfil' : nombre,
                                    style: TextStyle(
                                      color: c.menuMarca,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Icon(Icons.settings_outlined, size: 18, color: c.menuIcono),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ItemMenu extends StatelessWidget {
  const _ItemMenu({
    required this.icono,
    required this.texto,
    required this.activo,
    required this.compacto,
    required this.onTap,
  });

  final IconData icono;
  final String texto;
  final bool activo;
  final bool compacto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Paleta.actual;
    final item = Material(
      color: activo ? c.menuFondoActivo : Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisAlignment: compacto ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Icon(icono, size: 19, color: activo ? c.menuIconoActivo : c.menuIcono),
              if (!compacto) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    texto,
                    style: TextStyle(
                      fontSize: 14,
                      color: activo ? c.menuTextoActivo : c.menuTexto,
                      fontWeight: activo ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: compacto ? Tooltip(message: texto, child: item) : item,
    );
  }
}

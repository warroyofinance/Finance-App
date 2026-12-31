import 'package:flutter/material.dart';

import '../../data/finanzas_store.dart';
import '../../util/tema.dart';
import '../paginas.dart';

/// Diseño del TELÉFONO: barra de abajo con 3 páginas que elige la persona, Inicio al centro
/// (botón redondo levantado) y "Más" con todas las páginas.
class BarraMovil extends StatelessWidget {
  const BarraMovil({
    super.key,
    required this.store,
    required this.seleccion,
    required this.onSeleccion,
    required this.onMas,
  });

  final FinanzasStore store;
  final Pagina seleccion;
  final ValueChanged<Pagina> onSeleccion;
  final VoidCallback onMas;

  @override
  Widget build(BuildContext context) {
    final slots = [for (final n in store.barraMovil) ?Pagina.porNombre(n)];
    final enBarra = {Pagina.inicio, ...slots};
    final enMas = !enBarra.contains(seleccion);
    Widget item(Pagina p) => _ItemBarra(
      icono: seleccion == p ? p.iconoActivo : p.icono,
      texto: p.corto,
      tooltip: p.nombre,
      activo: seleccion == p,
      onTap: () => onSeleccion(p),
    );
    final inicio = seleccion == Pagina.inicio;
    return Container(
      decoration: BoxDecoration(
        color: Paleta.tarjeta,
        border: Border(top: BorderSide(color: Paleta.borde)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final p in slots.take(2)) Expanded(child: item(p)),
              Expanded(
                child: Tooltip(
                  message: Pagina.inicio.nombre,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSeleccion(Pagina.inicio),
                    // Botón redondo que sobresale de la barra, con "Inicio" debajo.
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.topCenter,
                      children: [
                        Positioned(
                          top: -22,
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Paleta.acento,
                              border: Border.all(color: Paleta.fondo, width: 4),
                            ),
                            child: Icon(Icons.home_rounded, color: Paleta.sobreAcento, size: 26),
                          ),
                        ),
                        Positioned(
                          bottom: 9,
                          child: Text(
                            'Inicio',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: inicio ? FontWeight.w700 : FontWeight.w500,
                              color: inicio ? Paleta.acento : Paleta.textoSuave,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              for (final p in slots.skip(2)) Expanded(child: item(p)),
              Expanded(
                child: _ItemBarra(
                  icono: Icons.more_horiz,
                  texto: 'Más',
                  tooltip: 'Más',
                  activo: enMas,
                  onTap: onMas,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemBarra extends StatelessWidget {
  const _ItemBarra({
    required this.icono,
    required this.texto,
    required this.tooltip,
    required this.activo,
    required this.onTap,
  });

  final IconData icono;
  final String texto;
  final String tooltip;
  final bool activo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = activo ? Paleta.acento : Paleta.textoSuave;
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 34,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icono, color: color, size: 23),
            const SizedBox(height: 4),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5,
                color: color,
                fontWeight: activo ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Más": todas las páginas en cuadros (un punto marca las que ya están en la barra) y el
/// botón Editar para elegir las 3 páginas de la barra.
Future<void> abrirHojaMas(
  BuildContext context,
  FinanzasStore store, {
  required Pagina seleccion,
  required ValueChanged<Pagina> onSeleccion,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Paleta.fondo,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
  ),
  builder: (ctx) => _HojaMas(
    store: store,
    seleccion: seleccion,
    onSeleccion: (p) {
      Navigator.pop(ctx);
      onSeleccion(p);
    },
  ),
);

class _HojaMas extends StatefulWidget {
  const _HojaMas({required this.store, required this.seleccion, required this.onSeleccion});

  final FinanzasStore store;
  final Pagina seleccion;
  final ValueChanged<Pagina> onSeleccion;

  @override
  State<_HojaMas> createState() => _HojaMasState();
}

class _HojaMasState extends State<_HojaMas> {
  /// Mientras se edita: las páginas elegidas, en orden.
  List<String>? _borrador;

  @override
  Widget build(BuildContext context) {
    final borrador = _borrador;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC4C9BF),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (borrador == null) ..._ver(context) else ..._editar(context, borrador),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _ver(BuildContext context) {
    final enBarra = widget.store.barraMovil.toSet();
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              'Todas las Páginas',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 22),
            ),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              backgroundColor: Paleta.tarjeta,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            onPressed: () => setState(() => _borrador = [...widget.store.barraMovil]),
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: const Text('Editar'),
          ),
        ],
      ),
      const SizedBox(height: 16),
      GrillaPaginas(
        seleccion: widget.seleccion,
        marcadas: {for (final n in enBarra) ?Pagina.porNombre(n)},
        onSeleccion: widget.onSeleccion,
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: Paleta.acento, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'Ya está en tu barra inferior',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Paleta.textoSuave),
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _editar(BuildContext context, List<String> borrador) {
    final tema = Theme.of(context);
    final listo = borrador.length == 3;
    final paginas = Pagina.elegibles;
    Widget vista(Pagina? p, {bool inicio = false}) => Expanded(
      child: Column(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: inicio ? Paleta.acentoSuave : (p == null ? null : Paleta.suave),
              border: p == null && !inicio
                  ? Border.all(color: const Color(0xFFB9BFB3), width: 1.5)
                  : null,
            ),
            child: Icon(
              inicio ? Icons.home_rounded : p?.icono,
              size: 18,
              color: inicio ? Paleta.acento : Paleta.texto,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            inicio ? 'Inicio' : (p?.corto ?? 'Vacío'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: inicio ? Paleta.acento : (p == null ? const Color(0xFF8A938D) : Paleta.texto),
            ),
          ),
        ],
      ),
    );
    Pagina? enLugar(int i) => i < borrador.length ? Pagina.porNombre(borrador[i]) : null;
    return [
      Row(
        children: [
          TextButton(
            onPressed: () => setState(() => _borrador = null),
            child: const Text('Cancelar'),
          ),
          Expanded(
            child: Text(
              'Editar Barra',
              textAlign: TextAlign.center,
              style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: listo
                ? () async {
                    await widget.store.setBarraMovil(borrador);
                    if (mounted) setState(() => _borrador = null);
                  }
                : null,
            child: const Text('Listo', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      const SizedBox(height: 10),
      // Vista previa de la barra.
      Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: Paleta.tarjeta,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Paleta.borde),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            vista(enLugar(0)),
            vista(enLugar(1)),
            vista(null, inicio: true),
            vista(enLugar(2)),
            Expanded(
              child: Column(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: Paleta.suave),
                    child: Icon(Icons.more_horiz, size: 18, color: Paleta.texto),
                  ),
                  const SizedBox(height: 4),
                  const Text('Más', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Paleta.tarjeta,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Paleta.borde),
        ),
        child: Column(
          children: [
            for (var i = 0; i < paginas.length; i++)
              _FilaElegir(
                pagina: paginas[i],
                numero: borrador.indexOf(paginas[i].name) + 1,
                apagada: listo && !borrador.contains(paginas[i].name),
                ultima: i == paginas.length - 1,
                onTap: () => setState(() {
                  final n = paginas[i].name;
                  if (borrador.contains(n)) {
                    borrador.remove(n);
                  } else if (borrador.length < 3) {
                    borrador.add(n);
                  }
                }),
              ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Text(
        'Seleccionadas ${borrador.length} de 3',
        style: tema.textTheme.bodySmall?.copyWith(color: Paleta.textoSuave),
      ),
    ];
  }
}

class _FilaElegir extends StatelessWidget {
  const _FilaElegir({
    required this.pagina,
    required this.numero,
    required this.apagada,
    required this.ultima,
    required this.onTap,
  });

  final Pagina pagina;

  /// Posición en la barra (1 a 3); 0 si no está elegida.
  final int numero;
  final bool apagada;
  final bool ultima;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final elegida = numero > 0;
    return InkWell(
      onTap: onTap,
      child: Opacity(
        opacity: apagada ? 0.45 : 1,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          decoration: BoxDecoration(
            border: ultima ? null : Border(bottom: BorderSide(color: Paleta.suave)),
          ),
          child: Row(
            children: [
              Icon(pagina.icono, color: Paleta.acento, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  pagina.nombre,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                ),
              ),
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: elegida ? Paleta.acento : null,
                  border: Border.all(
                    color: elegida ? Paleta.acento : const Color(0xFFB9BFB3),
                    width: 2,
                  ),
                ),
                child: elegida
                    ? Text(
                        '$numero',
                        style: TextStyle(
                          color: Paleta.sobreAcento,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cuadros de todas las páginas, de a 3 por fila (crecen si el nombre ocupa dos líneas).
class GrillaPaginas extends StatelessWidget {
  const GrillaPaginas({
    super.key,
    required this.seleccion,
    required this.onSeleccion,
    this.marcadas = const {},
    this.columnas = 3,
  });

  final Pagina seleccion;
  final ValueChanged<Pagina> onSeleccion;
  final Set<Pagina> marcadas;
  final int columnas;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final ancho = (c.maxWidth - 10 * (columnas - 1)) / columnas;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final p in Pagina.elegibles)
              SizedBox(
                width: ancho,
                child: _Cuadro(
                  pagina: p,
                  activa: p == seleccion,
                  marcada: marcadas.contains(p),
                  onTap: () => onSeleccion(p),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Cuadro extends StatelessWidget {
  const _Cuadro({
    required this.pagina,
    required this.activa,
    required this.marcada,
    required this.onTap,
  });

  final Pagina pagina;
  final bool activa;
  final bool marcada;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: activa ? Paleta.acentoSuave : Paleta.tarjeta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: activa ? Paleta.acento : Paleta.borde),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Stack(
          children: [
            Container(
              constraints: const BoxConstraints(minHeight: 92),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(pagina.icono, color: Paleta.acento, size: 24),
                  const SizedBox(height: 8),
                  Text(
                    pagina.nombre,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
            if (marcada)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: Paleta.acento, shape: BoxShape.circle),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

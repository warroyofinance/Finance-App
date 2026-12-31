import 'package:flutter/material.dart';

import '../data/finanzas_store.dart';
import '../util/gemini.dart';
import '../util/ortografia.dart';
import 'carga_datos_page.dart' show CampoClaveGemini;

/// Agente IA: preguntas sobre tus finanzas (gastos, pagos, sobres, ahorros, créditos). Responde
/// con los datos actuales de la app; para registrar movimientos con IA está Carga de datos.
class AsistentePage extends StatefulWidget {
  const AsistentePage({super.key, required this.store});

  final FinanzasStore store;

  @override
  State<AsistentePage> createState() => _AsistentePageState();
}

class _AsistentePageState extends State<AsistentePage> {
  final _texto = TextEditingController();
  final _scroll = ScrollController();

  /// (true = la persona, texto).
  final _mensajes = <(bool, String)>[];
  bool _pensando = false;

  static const _sugerencias = [
    '¿Cómo voy este mes?',
    '¿Qué pagos tengo esta quincena?',
    '¿En qué estoy gastando más?',
    '¿Cuánto puedo ahorrar este mes?',
    '¿Cómo van mis sobres?',
  ];

  @override
  void dispose() {
    _texto.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _enviar([String? pregunta]) async {
    final q = (pregunta ?? _texto.text).trim();
    if (q.isEmpty || _pensando) return;
    final historial = [..._mensajes];
    setState(() {
      _mensajes.add((true, q));
      _texto.clear();
      _pensando = true;
    });
    _bajar();
    String respuesta;
    try {
      respuesta = await preguntarFinanzas(
        apiKey: widget.store.claveGemini,
        contexto: widget.store.resumenParaIA(),
        historial: historial,
        pregunta: q,
      );
    } on ErrorIA catch (e) {
      respuesta = '⚠️ ${e.mensaje}';
    }
    if (!mounted) return;
    setState(() {
      _mensajes.add((false, respuesta.trim()));
      _pensando = false;
    });
    _bajar();
  }

  void _bajar() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) {
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Asistente IA'),
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.claveGemini.isEmpty) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(Icons.auto_awesome, size: 48, color: cs.primary),
                      const SizedBox(height: 12),
                      Text(
                        'Conectá el asistente con tu clave de Gemini (gratis)',
                        textAlign: TextAlign.center,
                        style: tema.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        '1. Entrá a aistudio.google.com/apikey con tu cuenta de Google.\n'
                        '2. Tocá "Create API key" y copiala.\n'
                        '3. Pegala acá abajo.',
                      ),
                      const SizedBox(height: 16),
                      CampoClaveGemini(store: store),
                    ],
                  ),
                ),
              ),
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      children: [
                        if (_mensajes.isEmpty) ...[
                          const SizedBox(height: 24),
                          Icon(Icons.auto_awesome, size: 44, color: cs.primary),
                          const SizedBox(height: 12),
                          Text(
                            'Preguntame sobre tus finanzas',
                            textAlign: TextAlign.center,
                            style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 20),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final s in _sugerencias)
                                ActionChip(label: Text(s), onPressed: () => _enviar(s)),
                            ],
                          ),
                        ],
                        for (final (persona, texto) in _mensajes)
                          Align(
                            alignment: persona ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              constraints: const BoxConstraints(maxWidth: 640),
                              decoration: BoxDecoration(
                                color: persona ? cs.primary : cs.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: SelectableText(
                                texto.replaceAll('**', ''),
                                style: tema.textTheme.bodyMedium?.copyWith(
                                  color: persona ? cs.onPrimary : cs.onSurface,
                                ),
                              ),
                            ),
                          ),
                        if (_pensando)
                          const Padding(
                            padding: EdgeInsets.all(12),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: SizedBox.square(
                                dimension: 22,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _texto,
                              minLines: 1,
                              maxLines: 5,
                              spellCheckConfiguration: ortografia(),
                              textCapitalization: TextCapitalization.sentences,
                              contextMenuBuilder: menuConCorrecciones,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _enviar(),
                              decoration: const InputDecoration(hintText: 'Escribí tu pregunta'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            tooltip: 'Enviar',
                            onPressed: _pensando ? null : _enviar,
                            icon: const Icon(Icons.send),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

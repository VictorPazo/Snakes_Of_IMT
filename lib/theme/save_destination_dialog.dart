import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../utils/snake_marker.dart';
import '../utils/snake_risk.dart';
import 'app_theme.dart';

/// Pergunta onde salvar uma identificação: no histórico, no mapa de
/// avistamentos ou nos dois. Devolve `(noHistorico, noMapa)`, ou null se a
/// pessoa cancelar.
///
/// [speciesPhotoUrl] e [risk] desenham o marcador da própria identificação
/// no mapa de exemplo, igual ao que vai aparecer no mapa de verdade.
Future<(bool, bool)?> showSaveDestinationDialog(
  BuildContext context, {
  required bool hasLocation,
  required String speciesPhotoUrl,
  required SnakeRisk? risk,
}) {
  return showDialog<(bool, bool)>(
    context: context,
    builder: (_) => _SaveDestinationDialog(
      hasLocation: hasLocation,
      speciesPhotoUrl: speciesPhotoUrl,
      risk: risk,
    ),
  );
}

class _SaveDestinationDialog extends StatefulWidget {
  final bool hasLocation;
  final String speciesPhotoUrl;
  final SnakeRisk? risk;

  const _SaveDestinationDialog({
    required this.hasLocation,
    required this.speciesPhotoUrl,
    required this.risk,
  });

  @override
  State<_SaveDestinationDialog> createState() => _SaveDestinationDialogState();
}

class _SaveDestinationDialogState extends State<_SaveDestinationDialog> {

  bool historico = true;
  late bool mapa = widget.hasLocation;

  @override
  Widget build(BuildContext context) {

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg - 4,
        vertical: AppSpacing.lg,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg - 4,
          AppSpacing.lg - 2,
          AppSpacing.lg - 4,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "save_where_title".tr(),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            // Cartões selecionáveis não dizem sozinhos que dá para marcar
            // mais de um; a frase tira a dúvida antes do primeiro toque.
            Text(
              "save_where_hint".tr(),
              style: const TextStyle(fontSize: 13.5, color: Colors.black54),
            ),
            const SizedBox(height: AppSpacing.md),

            // Rolável para caber em telas baixas e com a fonte do sistema
            // aumentada; os botões ficam sempre à vista, fora da rolagem.
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _OpcaoDeDestino(
                      icone: Icons.history_rounded,
                      titulo: "save_option_history".tr(),
                      subtitulo: "save_option_history_hint".tr(),
                      selecionada: historico,
                      onTap: () => setState(() => historico = !historico),
                    ),
                    const SizedBox(height: AppSpacing.sm + 2),
                    // Sem GPS não há onde pôr o pino: a opção aparece, mas
                    // apagada, dizendo por quê.
                    _OpcaoDeDestino(
                      icone: Icons.map_outlined,
                      titulo: "save_option_map".tr(),
                      subtitulo: widget.hasLocation
                          ? "save_option_map_hint".tr()
                          : "save_option_map_no_location".tr(),
                      selecionada: mapa,
                      onTap: widget.hasLocation
                          ? () => setState(() => mapa = !mapa)
                          : null,
                      extra: _MapaDeExemplo(
                        speciesPhotoUrl: widget.speciesPhotoUrl,
                        risk: widget.risk,
                        ativo: mapa,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: AppSpacing.md + 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text("cancel".tr()),
                ),
                const SizedBox(width: AppSpacing.sm),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg + 2,
                      vertical: AppSpacing.sm + 6,
                    ),
                  ),
                  onPressed: historico || mapa
                      ? () => Navigator.pop(context, (historico, mapa))
                      : null,
                  child: Text("save".tr()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Cartão que liga e desliga ao toque, no lugar da caixinha de seleção
/// simples: a área de toque é o cartão inteiro, e o verde do app marca o
/// que está escolhido.
class _OpcaoDeDestino extends StatelessWidget {
  final IconData icone;
  final String titulo;
  final String subtitulo;
  final bool selecionada;
  final VoidCallback? onTap;
  final Widget? extra;

  const _OpcaoDeDestino({
    required this.icone,
    required this.titulo,
    required this.subtitulo,
    required this.selecionada,
    required this.onTap,
    this.extra,
  });

  static const Duration _duracao = Duration(milliseconds: 180);
  static const Color _bordaApagada = Color(0xFFDCE3DF);

  @override
  Widget build(BuildContext context) {

    const cor = AppColors.accent;

    return Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: _duracao,
            curve: Curves.easeOut,
            padding: const EdgeInsets.all(AppSpacing.sm + 4),
            // A borda tem sempre 2 de largura e só troca de cor: mudar a
            // espessura empurraria o conteúdo um pixel a cada toque.
            decoration: BoxDecoration(
              color: selecionada ? const Color(0xFFEFF5F2) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selecionada ? cor : _bordaApagada,
                width: 2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AnimatedContainer(
                      duration: _duracao,
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: selecionada ? cor : const Color(0xFFEDF2EF),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        icone,
                        size: 22,
                        color: selecionada ? Colors.white : Colors.black45,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm + 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titulo,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitulo,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.3,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),

                    // Quadrado arredondado, e não círculo: o círculo lê como
                    // escolha única, e aqui dá para marcar os dois.
                    AnimatedSwitcher(
                      duration: _duracao,
                      transitionBuilder: (filho, animacao) =>
                          ScaleTransition(scale: animacao, child: filho),
                      child: selecionada
                          ? Container(
                              key: const ValueKey(true),
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: cor,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                            )
                          : Container(
                              key: const ValueKey(false),
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: const Color(0xFFC3CCC6),
                                  width: 2,
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
                if (extra != null) ...[
                  const SizedBox(height: AppSpacing.sm + 4),
                  extra!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Um avistamento desenhado no mapa de exemplo.
class _Avistamento {
  final double x;
  final double y;
  final String foto;
  final SnakeRisk risco;

  const _Avistamento(this.x, this.y, this.foto, this.risco);
}

// 🗺️ MAPA DE EXEMPLO
// Ilustração, e não o mapa de verdade, por dois motivos. Um mapa real da
// região da pessoa com serpentes inventadas ao redor faria parecer que há
// avistamentos perto dela. E o desenho não tem nome de rua nem de
// estabelecimento, que só distrairiam do que importa: o próprio registro
// entre os de outras pessoas, com as cores de risco do mapa real.
//
// As quatro fotos vêm em miniatura nos assets (6 KB cada), para o pop-up
// abrir sem baixar nada. Posições em fração da largura e da altura,
// apontando para onde fica o bico de cada pino.
class _MapaDeExemplo extends StatelessWidget {
  final String speciesPhotoUrl;
  final SnakeRisk? risk;
  final bool ativo;

  const _MapaDeExemplo({
    required this.speciesPhotoUrl,
    required this.risk,
    required this.ativo,
  });

  static const List<_Avistamento> _outros = [
    _Avistamento(0.13, 0.42, 'assets/sightings/boa_constrictor.jpg',
        SnakeRisk.low),
    _Avistamento(0.32, 0.90, 'assets/sightings/micrurus_corallinus.jpg',
        SnakeRisk.high),
    _Avistamento(0.86, 0.33, 'assets/sightings/philodryas_olfersii.jpg',
        SnakeRisk.medium),
    _Avistamento(0.90, 0.92, 'assets/sightings/spilotes_pullatus.jpg',
        SnakeRisk.low),
  ];

  static const double _seuX = 0.56;
  static const double _seuY = 0.70;

  @override
  Widget build(BuildContext context) {

    final corDoSeu = SnakeMarker.colorFor(risk ?? SnakeRisk.high);

    return ExcludeSemantics(
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: ativo ? 1 : 0.5,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 140,
            width: double.infinity,
            child: LayoutBuilder(
              builder: (context, limites) {
                final w = limites.maxWidth;
                final h = limites.maxHeight;

                return Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(painter: _RuasPainter()),
                    ),

                    for (final a in _outros)
                      _posicionar(
                        w: w,
                        h: h,
                        x: a.x,
                        y: a.y,
                        pino: _Pino(
                          lado: 28,
                          cor: SnakeMarker.colorFor(a.risco),
                          foto: Image.asset(a.foto, fit: BoxFit.cover),
                        ),
                      ),

                    // Ponto azul da localização, como no mapa do app.
                    Positioned(
                      left: _seuX * w - 6,
                      top: _seuY * h - 6,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: const Color(0xFF4285F4),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: const [
                            BoxShadow(color: Colors.black26, blurRadius: 3),
                          ],
                        ),
                      ),
                    ),

                    // O registro desta identificação: maior, e com a mesma
                    // foto que está no topo do resultado (já em cache).
                    _posicionar(
                      w: w,
                      h: h,
                      x: _seuX,
                      y: _seuY,
                      pino: _Pino(
                        lado: 42,
                        cor: corDoSeu,
                        foto: Image.network(
                          speciesPhotoUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              Container(color: corDoSeu.withValues(alpha: 0.3)),
                        ),
                      ),
                    ),

                    // Etiqueta logo acima do pino, para não haver dúvida de
                    // qual deles é o da pessoa.
                    Positioned(
                      left: _seuX * w - 60,
                      width: 120,
                      top: _seuY * h - _Pino.alturaTotal(42) - 22,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 4,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                          child: Text(
                            "save_map_preview_you".tr(),
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Põe o pino com o bico exatamente no ponto (x, y).
  Widget _posicionar({
    required double w,
    required double h,
    required double x,
    required double y,
    required _Pino pino,
  }) {
    return Positioned(
      left: x * w - pino.lado / 2,
      top: y * h - _Pino.alturaTotal(pino.lado),
      child: pino,
    );
  }
}

/// O mesmo alfinete de `snake_marker.dart`, em tamanho de ilustração: foto
/// redonda, anel na cor do risco e um bico apontando para o local.
class _Pino extends StatelessWidget {
  final double lado;
  final Color cor;
  final Widget foto;

  const _Pino({required this.lado, required this.cor, required this.foto});

  static double ponta(double lado) => lado * 0.22;
  static double alturaTotal(double lado) => lado + ponta(lado);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: lado,
      height: alturaTotal(lado),
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: lado * 0.7,
            child: CustomPaint(
              size: Size(lado * 0.5, lado * 0.3 + ponta(lado)),
              painter: _BicoPainter(cor),
            ),
          ),
          Container(
            width: lado,
            height: lado,
            padding: EdgeInsets.all(lado * 0.07),
            decoration: BoxDecoration(
              color: cor,
              shape: BoxShape.circle,
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 3,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Container(
              padding: EdgeInsets.all(lado * 0.05),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: ClipOval(child: foto),
            ),
          ),
        ],
      ),
    );
  }
}

class _BicoPainter extends CustomPainter {
  final Color cor;

  _BicoPainter(this.cor);

  @override
  void paint(Canvas canvas, Size size) {
    final bico = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(bico, Paint()..color = cor);
  }

  @override
  bool shouldRepaint(_BicoPainter old) => old.cor != cor;
}

/// Quarteirões, uma avenida, uma praça e um córrego, nas cores claras do
/// mapa do app e sem nenhum texto.
class _RuasPainter extends CustomPainter {

  @override
  void paint(Canvas canvas, Size size) {

    final w = size.width;
    final h = size.height;

    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFEEF1EC));

    // Praça
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.03, h * 0.06, w * 0.2, h * 0.22),
        const Radius.circular(8),
      ),
      Paint()..color = const Color(0xFFD3E7CE),
    );

    // Córrego
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.60, h * 1.1)
        ..quadraticBezierTo(w * 0.72, h * 0.62, w * 1.08, h * 0.68),
      Paint()
        ..color = const Color(0xFFC8DEEF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round,
    );

    final contorno = Paint()
      ..color = const Color(0xFFDCE1DA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final rua = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;

    final ruas = [
      [Offset(-5, h * 0.52), Offset(w + 5, h * 0.40)],
      [Offset(-5, h * 0.14), Offset(w + 5, h * 0.05)],
      [Offset(w * 0.26, -5), Offset(w * 0.36, h + 5)],
      [Offset(w * 0.70, -5), Offset(w * 0.64, h + 5)],
      [Offset(w * 0.47, -5), Offset(w * 0.50, h * 0.46)],
      [Offset(-5, h * 0.80), Offset(w * 0.30, h * 0.76)],
    ];
    for (final r in ruas) {
      canvas.drawLine(r[0], r[1], contorno);
    }
    for (final r in ruas) {
      canvas.drawLine(r[0], r[1], rua);
    }

    // Avenida em curva, mais larga, por cima das ruas.
    final avenida = Path()
      ..moveTo(-10, h * 0.98)
      ..cubicTo(w * 0.35, h * 0.70, w * 0.55, h * 1.02, w + 10, h * 0.22);
    canvas.drawPath(
      avenida,
      Paint()
        ..color = const Color(0xFFD5DBD2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12,
    );
    canvas.drawPath(
      avenida,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.5,
    );
  }

  @override
  bool shouldRepaint(_RuasPainter old) => false;
}

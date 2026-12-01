// Animação de conexão: a caixinha do ECG em 3D low-poly, branca, girando sobre a tela desfocada
// enquanto o app conecta ao ESP. Some sozinha quando conecta (com um "Conectado!") ou quando falha.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../ble/ecg_ble.dart';
import 'deci_marca.dart';
import 'tema.dart';

// ------------------------------------------------------------------ geometria da caixa
// Perfil da frente (x, y): retângulo com os dois cantos de cima chanfrados, como o gabinete do ECG.
// A caixa é esse perfil extrudado na profundidade (z).
const _largura = 0.75, _altura = 0.95, _chanfro = 0.26, _fundo = 0.62;
const List<(double, double)> _perfil = [
  (-_largura, 0),
  (_largura, 0),
  (_largura, _altura - _chanfro),
  (_largura - _chanfro, _altura),
  (-_largura + _chanfro, _altura),
  (-_largura, _altura - _chanfro),
];

class _V {
  const _V(this.x, this.y, this.z);
  final double x, y, z;
  _V operator -(_V o) => _V(x - o.x, y - o.y, z - o.z);
  _V operator +(_V o) => _V(x + o.x, y + o.y, z + o.z);
  _V operator *(double k) => _V(x * k, y * k, z * k);
  double dot(_V o) => x * o.x + y * o.y + z * o.z;
  _V cross(_V o) => _V(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  _V get unit {
    final n = math.sqrt(dot(this));
    return n == 0 ? this : this * (1 / n);
  }
}

/// Faces da caixa em triângulos (o "low poly"): tampas da frente/trás em leque e laterais em dois triângulos.
final List<List<_V>> _triangulos = () {
  final frente = [for (final (x, y) in _perfil) _V(x, y - _altura / 2, _fundo)];
  final tras = [for (final (x, y) in _perfil) _V(x, y - _altura / 2, -_fundo)];
  final tris = <List<_V>>[];
  _V centro(List<_V> p) => p.reduce((a, b) => a + b) * (1 / p.length);
  final cf = centro(frente), ct = centro(tras);
  for (var i = 0; i < _perfil.length; i++) {
    final j = (i + 1) % _perfil.length;
    tris.add([cf, frente[i], frente[j]]);
    tris.add([ct, tras[j], tras[i]]);
    tris.add([frente[i], tras[i], tras[j]]);
    tris.add([frente[i], tras[j], frente[j]]);
  }
  return tris;
}();

/// Desenha a caixa girada [angulo] (rad) em torno do eixo vertical, vista um pouco de cima.
class CaixaLowPolyPainter extends CustomPainter {
  CaixaLowPolyPainter(this.angulo, {this.flutuar = 0});
  final double angulo;
  final double flutuar; // -1..1: sobe e desce de leve

  @override
  void paint(Canvas canvas, Size size) {
    final escala = size.shortestSide * 0.36;
    final centroTela = size.center(Offset(0, -flutuar * size.height * 0.03));
    const inclinacao = 0.45; // olhar um pouco de cima
    final cy = math.cos(angulo), sy = math.sin(angulo);
    final cx = math.cos(inclinacao), sx = math.sin(inclinacao);
    _V girar(_V p) {
      final x1 = p.x * cy + p.z * sy, z1 = -p.x * sy + p.z * cy; // em torno de y
      final y2 = p.y * cx - z1 * sx, z2 = p.y * sx + z1 * cx; // em torno de x
      return _V(x1, y2, z2);
    }

    const camera = 4.2;
    Offset projetar(_V p) {
      final f = camera / (camera - p.z);
      return centroTela + Offset(p.x * f * escala, -p.y * f * escala);
    }

    // brilho branco atrás da caixa, para ela se destacar do fundo desfocado
    canvas.drawCircle(
      size.center(Offset.zero),
      escala * 1.45,
      Paint()
        ..shader = ui.Gradient.radial(size.center(Offset.zero), escala * 1.45,
            [Colors.white.withValues(alpha: 0.9), Colors.white.withValues(alpha: 0)]),
    );
    // sombra no "chão"
    canvas.drawOval(
      Rect.fromCenter(
          center: size.center(Offset(0, size.height * 0.3)), width: escala * 2.3 * (1 - flutuar * 0.06), height: escala * 0.32),
      Paint()
        ..color = DeciCores.coral.withValues(alpha: 0.22)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, escala * 0.08),
    );

    final luz = const _V(-0.5, 0.65, 0.95).unit;
    final faces = <(double, Path, Color)>[];
    for (final t in _triangulos) {
      final p = [for (final v in t) girar(v)];
      var n = (p[1] - p[0]).cross(p[2] - p[0]).unit;
      final c = (p[0] + p[1] + p[2]) * (1 / 3);
      if (n.dot(c) < 0) n = n * -1; // normal para fora (a caixa é convexa e centrada na origem)
      if (n.dot(const _V(0, 0, camera) - c) <= 0) continue; // face de costas
      // sombreado plano por triângulo: branco iluminado, rosado-acinzentado na sombra
      final k = math.max(0.0, n.dot(luz));
      final cor = Color.lerp(const Color(0xFFE2D0D4), Colors.white, math.pow(k, 0.7).toDouble())!;
      final s = [for (final v in p) projetar(v)];
      faces.add((c.z, Path()..addPolygon(s, true), cor));
    }
    faces.sort((a, b) => a.$1.compareTo(b.$1));
    final aresta = Paint()
      ..color = const Color(0xFFE8D6DA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeJoin = StrokeJoin.round;
    for (final (_, path, cor) in faces) {
      canvas.drawPath(path, Paint()..color = cor);
      canvas.drawPath(path, aresta);
    }
  }

  @override
  bool shouldRepaint(covariant CaixaLowPolyPainter old) => old.angulo != angulo || old.flutuar != flutuar;
}

/// A caixa girando sem parar.
class CaixaGirando extends StatefulWidget {
  const CaixaGirando({super.key, this.tamanho = 190, this.girando = true});
  final double tamanho;
  final bool girando;
  @override
  State<CaixaGirando> createState() => _CaixaGirandoState();
}

class _CaixaGirandoState extends State<CaixaGirando> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void initState() {
    super.initState();
    if (widget.girando) _c.repeat();
  }

  @override
  void didUpdateWidget(CaixaGirando old) {
    super.didUpdateWidget(old);
    if (widget.girando && !_c.isAnimating) _c.repeat();
    if (!widget.girando && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => SizedBox.square(
          dimension: widget.tamanho,
          child: CustomPaint(
            painter: CaixaLowPolyPainter(0.5 + _c.value * 2 * math.pi, flutuar: math.sin(_c.value * 4 * math.pi)),
          ),
        ),
      );
}

/// Cobre a tela com o fundo desfocado e a caixa girando enquanto [ble] está conectando.
/// Ao conectar mostra "Conectado!" por um instante; se falhar ou for cancelada, some na hora.
class SobreposicaoConexao extends StatefulWidget {
  const SobreposicaoConexao({super.key, required this.ble});
  final EcgBle ble;
  @override
  State<SobreposicaoConexao> createState() => _SobreposicaoConexaoState();
}

class _SobreposicaoConexaoState extends State<SobreposicaoConexao> {
  bool _visivel = false, _conectou = false;
  String? _nome;
  EstadoBle? _anterior;

  @override
  void initState() {
    super.initState();
    widget.ble.addListener(_mudou);
    _mudou();
  }

  @override
  void dispose() {
    widget.ble.removeListener(_mudou);
    super.dispose();
  }

  void _mudou() {
    final e = widget.ble.estado;
    if (e == _anterior) return;
    final antes = _anterior;
    _anterior = e;
    if (e == EstadoBle.conectando) {
      setState(() {
        _visivel = true;
        _conectou = false;
        _nome = widget.ble.nomeConectando;
      });
    } else if (antes == EstadoBle.conectando && e == EstadoBle.conectado) {
      setState(() => _conectou = true);
      Future.delayed(const Duration(milliseconds: 1100), () {
        if (mounted && _conectou) setState(() => _visivel = false);
      });
    } else if (_visivel) {
      setState(() => _visivel = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !_visivel,
      child: AnimatedOpacity(
        opacity: _visivel ? 1 : 0,
        duration: const Duration(milliseconds: 280),
        child: !_visivel && !_conectou && _anterior != EstadoBle.conectando
            ? const SizedBox.expand()
            : ClipRect(
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 9, sigmaY: 9),
                  // Material: fica fora do Scaffold, então precisa dele para o texto ter o estilo do tema
                  child: Material(
                    color: DeciCores.creme.withValues(alpha: 0.55),
                    child: SafeArea(
                      child: Center(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          CaixaGirando(girando: _visivel),
                          const SizedBox(height: 18),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            child: Row(
                              key: ValueKey(_conectou),
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_conectou) ...[
                                  const Icon(Icons.check_circle_rounded, color: Color(0xFF2E9E6B), size: 24),
                                  const SizedBox(width: 6),
                                ],
                                Text(
                                  _conectou ? 'Conectado!' : 'Conectando ao ECG…',
                                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Cores.texto),
                                ),
                              ],
                            ),
                          ),
                          if (_nome != null) ...[
                            const SizedBox(height: 4),
                            Text(_nome!, style: const TextStyle(color: Cores.suave, fontSize: 13.5)),
                          ],
                          const SizedBox(height: 14),
                          if (!_conectou)
                            TextButton(onPressed: widget.ble.cancelarConexao, child: const Text('Cancelar')),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

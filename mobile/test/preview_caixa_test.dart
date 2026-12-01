// Prévia da caixa low-poly em vários ângulos: flutter test test/preview_caixa_test.dart --dart-define=PREVIEW=pasta
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ic_ecg/ui/conexao_animada.dart';
import 'package:ic_ecg/ui/deci_marca.dart';

const _saida = String.fromEnvironment('PREVIEW');

void main() {
  test('caixa em vários ângulos', () async {
    if (_saida.isEmpty) return;
    const lado = 260.0, n = 6;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.drawRect(const Rect.fromLTWH(0, 0, lado * n, lado), Paint()..color = DeciCores.creme);
    for (var i = 0; i < n; i++) {
      c.save();
      c.translate(lado * i, 0);
      CaixaLowPolyPainter(0.5 + i * math.pi / n).paint(c, const Size(lado, lado));
      c.restore();
    }
    final img = await rec.endRecording().toImage((lado * n).toInt(), lado.toInt());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$_saida/caixa.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

// Versão do app, personagem dormindo/acordado e animação de conexão (caixa girando, fundo desfocado).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ic_ecg/ble/ecg_ble.dart';
import 'package:ic_ecg/ui/conexao_animada.dart';
import 'package:ic_ecg/ui/deci_marca.dart';
import 'package:ic_ecg/versao.dart';

void main() {
  test('versão mostrada no app = versão do pubspec', () {
    final linha = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(linha.split(':')[1].trim().split('+').first, versaoApp);
  });

  testWidgets('personagem dorme e acorda sem erro', (tester) async {
    Widget app(bool dormindo) => MaterialApp(home: Center(child: MascoteSonolento(dormindo: dormindo, tamanho: 80)));
    await tester.pumpWidget(app(true));
    await tester.pump(const Duration(seconds: 2));
    expect(find.bySemanticsLabel(RegExp('dormindo')), findsOneWidget);
    await tester.pumpWidget(app(false));
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel(RegExp('acordado')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('animação de conexão aparece ao conectar e some depois', (tester) async {
    final ble = EcgBle();
    await tester.pumpWidget(MaterialApp(
      home: Stack(children: [
        const Scaffold(body: Center(child: Text('tela de fundo'))),
        Positioned.fill(child: SobreposicaoConexao(ble: ble)),
      ]),
    ));
    expect(find.text('Conectando ao ECG…'), findsNothing);

    // conectando: caixa girando + nome do ECG + cancelar
    ble.simularEstado(EstadoBle.conectando, nome: 'IC-ECG-3F2A');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Conectando ao ECG…'), findsOneWidget);
    expect(find.text('IC-ECG-3F2A'), findsOneWidget);
    expect(find.byType(CaixaGirando), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);

    // conectou: "Conectado!" por um instante e some
    ble.simularEstado(EstadoBle.conectado);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Conectado!'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(tester.widget<IgnorePointer>(find.descendant(of: find.byType(SobreposicaoConexao), matching: find.byType(IgnorePointer)).first).ignoring,
        isTrue);

    // nova tentativa que falha: some na hora
    ble.simularEstado(EstadoBle.conectando);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Conectando ao ECG…'), findsOneWidget);
    ble.simularEstado(EstadoBle.desligado);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Conectando ao ECG…'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

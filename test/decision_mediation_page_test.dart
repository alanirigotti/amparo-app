import 'dart:async';

import 'package:amparo/core/services/link_opening_service.dart';
import 'package:amparo/core/theme/app_theme.dart';
import 'package:amparo/features/scan/data/services/phishing_heuristic_service.dart';
import 'package:amparo/features/scan/domain/entities/scan_result.dart';
import 'package:amparo/features/scan/presentation/pages/scan_result_page.dart';
import 'package:amparo/features/scan/presentation/services/decision_mediation_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'analysis_result_test.dart' show pixPayload;
import 'fixtures/legacy_phishing_heuristic_service.dart';

class _Opener extends LinkOpeningService {
  Future<bool> Function() action = () async => true;
  final calls = <String>[];
  @override
  Future<bool> open(String value) {
    calls.add(value);
    return action();
  }
}

Future<void> _pump(
  WidgetTester tester,
  ScanResult result,
  _Opener opener, {
  double scale = 1,
  double width = 360,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: ScanResultPage(result: result, linkOpeningService: opener),
    ),
  );
}

Future<void> _tap(WidgetTester tester, String label) async {
  final finder = find.text(label);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  const heuristic = PhishingHeuristicService();

  for (final raw in [
    'https://example.com',
    'http://example.com',
    'http://192.168.0.1/login',
    'https://',
    'texto',
    pixPayload,
  ]) {
    testWidgets('fonte 200%, largura 320 e detalhes: $raw', (tester) async {
      final result = heuristic.analyze(raw);
      final opener = _Opener();
      await _pump(tester, result, opener, scale: 2, width: 320);
      expect(tester.takeException(), isNull);
      final mediation = const DecisionMediationService().mediate(result);
      expect(find.text(mediation.uncertainty), findsOneWidget);
      // Technical details are no longer shown to lay users.
      expect(find.textContaining('Versão das regras'), findsNothing);
      expect(find.textContaining('Pontuação'), findsNothing);
      expect(find.textContaining('Data registrada'), findsNothing);
      for (final signal in mediation.plainSignals) {
        expect(find.text(signal.title), findsOneWidget);
      }
      if (mediation.destination != null) {
        await _tap(tester, 'Ver o link completo');
        expect(find.text(raw), findsOneWidget);
        expect(find.text(mediation.verificationSummary), findsOneWidget);
      } else {
        expect(find.text('Ver o link completo'), findsNothing);
      }
      if (raw == pixPayload) {
        expect(find.text('Como confirmar se é verdade?'), findsNothing);
        expect(find.text('Antes de pagar'), findsOneWidget);
      } else {
        await _tap(tester, 'Como confirmar se é verdade?');
        for (final step in mediation.verificationSteps) {
          expect(find.text(step.title), findsOneWidget);
        }
        expect(opener.calls, isEmpty);
        await _tap(tester, 'Entendi');
      }
      if (result.canOpen) {
        await _tap(tester, 'Abrir site');
        expect(tester.takeException(), isNull);
        await tester.tap(find.widgetWithText(TextButton, 'Voltar'));
        await tester.pumpAndSettle();
      }
      expect(opener.calls, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  for (final fail in ['false', 'throw']) {
    testWidgets('falha $fail libera interface para tentar de novo', (
      tester,
    ) async {
      final result = heuristic.analyze('http://example.com');
      final opener = _Opener()
        ..action = () async {
          if (fail == 'throw') throw StateError('Launcher failed');
          return false;
        };
      await _pump(tester, result, opener);
      await _tap(tester, 'Abrir site');
      expect(opener.calls, isEmpty);
      await _tap(tester, 'Sim, abrir');
      expect(opener.calls, hasLength(1));
      expect(find.textContaining('Não foi possível'), findsWidgets);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Abrir site'),
            )
            .onPressed,
        isNotNull,
      );
      opener.action = () async => true;
      await _tap(tester, 'Abrir site');
      await _tap(tester, 'Sim, abrir');
      expect(opener.calls, hasLength(2));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'saída da tela durante abertura não causa setState após dispose',
    (tester) async {
      final pending = Completer<bool>();
      final result = heuristic.analyze('https://example.com');
      final opener = _Opener()..action = () => pending.future;
      await _pump(tester, result, opener);
      await _tap(tester, 'Abrir site');
      await _tap(tester, 'Sim, abrir');
      expect(find.text('Aguarde…'), findsOneWidget);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      pending.complete(true);
      await tester.pumpAndSettle();
      expect(opener.calls, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('resultado sem detalhes de execução continua legível', (
    tester,
  ) async {
    final result = const LegacyPhishingHeuristicService().analyze(
      'http://example.com',
    );
    await _pump(tester, result, _Opener());
    expect(find.text('Cuidado com este link'), findsOneWidget);
    expect(find.text('Site sem cadeado de proteção'), findsOneWidget);
    await _tap(tester, 'Ver o link completo');
    expect(
      find.text('Não é possível informar quais verificações foram feitas.'),
      findsOneWidget,
    );
    expect(result.evidence, isNull);
    expect(tester.takeException(), isNull);
  });

  for (final raw in [
    'https://example.com',
    'http://example.com',
    'http://192.168.0.1/login',
  ]) {
    testWidgets('semântica, contraste e áreas de toque: $raw', (tester) async {
      final handle = tester.ensureSemantics();
      try {
        final result = heuristic.analyze(raw);
        await _pump(tester, result, _Opener());
        final mediation = const DecisionMediationService().mediate(result);
        final node = tester.getSemantics(
          find.bySemanticsLabel('${mediation.title}. ${mediation.explanation}'),
        );
        expect(node.flagsCollection.isLiveRegion, isTrue);
        expect(node.flagsCollection.isHeader, isTrue);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await tester.ensureVisible(find.text('Voltar'));
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        expect(tester.takeException(), isNull);
      } finally {
        handle.dispose();
      }
    });
  }
}

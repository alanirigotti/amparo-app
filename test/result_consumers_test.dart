import 'package:amparo/core/services/link_opening_service.dart';
import 'package:amparo/core/services/risk_feedback_service.dart';
import 'package:amparo/features/scan/data/services/phishing_heuristic_service.dart';
import 'package:amparo/features/scan/domain/entities/scan_result.dart';
import 'package:amparo/features/scan/domain/repositories/scan_repository.dart';
import 'package:amparo/features/scan/domain/usecases/analyze_qr_code_use_case.dart';
import 'package:amparo/features/scan/presentation/cubit/scan_cubit.dart';
import 'package:amparo/features/scan/presentation/pages/scan_result_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'analysis_result_test.dart' show pixPayload;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const heuristic = PhishingHeuristicService();

  for (final (raw, label) in [
    ('texto', 'Este código não é um link'),
    ('https://', 'Não foi possível conferir'),
    (pixPayload, 'Este código é um Pix'),
  ]) {
    testWidgets('resultado sem classificação: $raw', (tester) async {
      final result = heuristic.analyze(raw);
      final opener = _OpeningService();
      await tester.pumpWidget(
        MaterialApp(
          home: ScanResultPage(result: result, linkOpeningService: opener),
        ),
      );
      expect(find.text(label), findsOneWidget);
      expect(find.textContaining('Pontuação'), findsNothing);
      expect(find.text('Perigo: não abra este link'), findsNothing);
      expect(find.text('Abrir site'), findsNothing);
      expect(find.text('Ver o link completo'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Voltar'), findsOneWidget);
      expect(
        find.text('Antes de pagar'),
        raw == pixPayload ? findsOneWidget : findsNothing,
      );
      expect(opener.opened, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('risco alto não oferece abertura', (tester) async {
    final result = heuristic.analyze('http://192.168.0.1/login');
    await tester.pumpWidget(MaterialApp(home: ScanResultPage(result: result)));
    expect(find.text('Perigo: não abra este link'), findsOneWidget);
    expect(find.text('Este código leva para:'), findsOneWidget);
    expect(find.text('192.168.0.1'), findsOneWidget);
    expect(find.text('Por quê?'), findsOneWidget);
    expect(find.text('Link sem nome de site'), findsOneWidget);
    expect(find.textContaining('HTTPS'), findsNothing);
    expect(find.text('Abrir site'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Voltar'), findsOneWidget);
  });

  testWidgets('URL elegível só abre após confirmação explícita', (
    tester,
  ) async {
    const url = 'https://example.com/?token=private-sentinel#fragment';
    final result = heuristic.analyze(url);
    final opener = _OpeningService();
    await tester.pumpWidget(
      MaterialApp(
        home: ScanResultPage(result: result, linkOpeningService: opener),
      ),
    );
    expect(find.textContaining('private-sentinel'), findsNothing);
    final button = find.text('Abrir site');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(opener.opened, isEmpty);
    expect(find.text('Abrir este site?'), findsOneWidget);
    expect(find.text('example.com'), findsWidgets);
    expect(find.textContaining('private-sentinel'), findsNothing);
    await tester.tap(find.widgetWithText(TextButton, 'Voltar'));
    await tester.pumpAndSettle();
    expect(opener.opened, isEmpty);
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sim, abrir'));
    await tester.pumpAndSettle();
    expect(opener.opened, [url]);
  });

  testWidgets('link completo e passos de confirmação ficam sob demanda', (
    tester,
  ) async {
    const url = 'http://example.com/caminho';
    await tester.pumpWidget(
      MaterialApp(home: ScanResultPage(result: heuristic.analyze(url))),
    );
    expect(find.text('Cuidado com este link'), findsOneWidget);
    expect(find.text(url), findsNothing);
    await tester.ensureVisible(find.text('Ver o link completo'));
    await tester.tap(find.text('Ver o link completo'));
    await tester.pumpAndSettle();
    expect(find.text(url), findsOneWidget);
    await tester.ensureVisible(find.text('Como confirmar se é verdade?'));
    await tester.tap(find.text('Como confirmar se é verdade?'));
    await tester.pumpAndSettle();
    expect(find.text('Abra o app oficial'), findsOneWidget);
    await tester.tap(find.text('Entendi'));
    await tester.pumpAndSettle();
    expect(find.text('Abra o app oficial'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test(
    'feedback não sinaliza risco para resultados não classificados',
    () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            calls.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      const feedback = RiskFeedbackService();
      await feedback.notify(heuristic.analyze('texto'));
      await feedback.notify(heuristic.analyze('https://'));
      expect(calls, isEmpty);
      await feedback.notify(heuristic.analyze('https://example.com'));
      await feedback.notify(heuristic.analyze('http://example.com'));
      await feedback.notify(heuristic.analyze('http://192.168.0.1/login'));
      expect(calls.map((c) => c.method), [
        'HapticFeedback.vibrate',
        'HapticFeedback.vibrate',
        'HapticFeedback.vibrate',
        'SystemSound.play',
      ]);
      expect(calls.map((c) => c.arguments), [
        'HapticFeedbackType.selectionClick',
        'HapticFeedbackType.mediumImpact',
        'HapticFeedbackType.heavyImpact',
        'SystemSoundType.alert',
      ]);
    },
  );

  test('sucesso do Cubit transporta qualquer estado de análise', () async {
    final cubit = ScanCubit(AnalyzeQrCodeUseCase(_Repository()));
    addTearDown(cubit.close);
    for (final raw in ['https://example.com', 'https://', 'texto']) {
      await cubit.analyze(raw);
      expect(cubit.state.status, ScanStatus.success);
      expect(
        cubit.state.result!.analysisStatus,
        heuristic.analyze(raw).analysisStatus,
      );
    }
  });
}

class _OpeningService extends LinkOpeningService {
  final opened = <String>[];
  @override
  Future<bool> open(String value) async {
    opened.add(value);
    return true;
  }
}

class _Repository implements ScanRepository {
  @override
  Future<ScanResult> analyzeQrCode(String rawValue) async =>
      const PhishingHeuristicService().analyze(rawValue);
}

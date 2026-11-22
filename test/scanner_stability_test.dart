import 'dart:async';

import 'package:amparo/core/services/risk_feedback_service.dart';
import 'package:amparo/features/scan/data/services/phishing_heuristic_service.dart';
import 'package:amparo/features/scan/domain/entities/scan_result.dart';
import 'package:amparo/features/scan/domain/repositories/scan_repository.dart';
import 'package:amparo/features/scan/domain/usecases/analyze_qr_code_use_case.dart';
import 'package:amparo/features/scan/presentation/cubit/scan_cubit.dart';
import 'package:amparo/features/scan/presentation/pages/scan_page.dart';
import 'package:amparo/features/scan/presentation/pages/scan_result_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class _Camera extends MobileScannerController {
  _Camera() : super(autoStart: false);
  bool failStop = false;
  bool failStart = false;
  int starts = 0;
  int stops = 0;
  int disposed = 0;
  Completer<void>? pendingStop;
  @override
  Future<void> start({
    CameraFacing? cameraDirection,
    CameraLensType? cameraLensType,
  }) async {
    starts++;
    if (failStart) throw StateError('start failed');
  }

  @override
  Future<void> stop() async {
    stops++;
    if (pendingStop != null) await pendingStop!.future;
    if (failStop) throw StateError('stop failed');
  }

  @override
  // This fake never attaches a platform camera; super.dispose would call it.
  // ignore: must_call_super
  Future<void> dispose() async {
    disposed++;
  }
}

class _Feedback extends RiskFeedbackService {
  int calls = 0;
  @override
  Future<void> notify(ScanResult result) async {
    calls++;
    throw StateError('feedback failed');
  }
}

class _Repository implements ScanRepository {
  final calls = <String>[];
  Completer<ScanResult>? pending;
  bool technicalFailure = false;
  @override
  Future<ScanResult> analyzeQrCode(String rawValue) async {
    calls.add(rawValue);
    if (technicalFailure) throw StateError('technical failure');
    if (pending != null) return pending!.future;
    final result = const PhishingHeuristicService().analyze(rawValue);
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Harness {
  final camera = _Camera();
  final feedback = _Feedback();
  final repository = _Repository();
  late ScanCubit cubit;
  late void Function(BarcodeCapture) detect;
  Future<void> pump(WidgetTester tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    cubit = ScanCubit(AnalyzeQrCodeUseCase(repository));
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(
          value: cubit,
          child: ScanPage(
            cameraController: camera,
            feedbackService: feedback,
            previewBuilder: (_, _, callback) {
              detect = callback;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void capture(String raw) =>
      detect(BarcodeCapture(barcodes: [Barcode(rawValue: raw)]));
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'feedback e parada falham mas resultado e retorno continuam disponíveis',
    (tester) async {
      final h = _Harness()..camera.failStop = true;
      await h.pump(tester);
      h.capture('https://example.com');
      h.capture('https://example.org');
      await tester.pumpAndSettle();
      expect(find.byType(ScanResultPage), findsOneWidget);
      expect(h.repository.calls, ['https://example.com']);
      expect(h.feedback.calls, 1);
      await _tap(tester, 'Voltar');
      expect(h.camera.starts, greaterThan(1));
      h.capture('https://example.org');
      await tester.pumpAndSettle();
      expect(h.repository.calls, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'entrada manual bloqueia captura mesmo se stop falhar e app retomar',
    (tester) async {
      final h = _Harness()..camera.failStop = true;
      await h.pump(tester);
      await _tap(tester, 'Digitar um link');
      final starts = h.camera.starts;
      h.capture('https://camera.example');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(h.camera.starts, starts);
      expect(h.repository.calls, isEmpty);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      await tester.enterText(
        find.byType(TextFormField),
        'https://manual.example/?token=secret',
      );
      await _tap(tester, 'Conferir link');
      expect(h.repository.calls, ['https://manual.example/?token=secret']);
      expect(find.byType(ScanResultPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('cancelar entrada manual retoma câmera', (tester) async {
    final h = _Harness();
    await h.pump(tester);
    await _tap(tester, 'Digitar um link');
    Navigator.of(tester.element(find.byType(TextFormField))).pop();
    await tester.pumpAndSettle();
    expect(h.camera.starts, greaterThan(1));
    expect(h.repository.calls, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'falha de reinício permite tentar câmera novamente e entrada manual',
    (tester) async {
      final h = _Harness()..camera.failStart = true;
      await h.pump(tester);
      expect(find.textContaining('A câmera não abriu'), findsOneWidget);
      h.camera.failStart = false;
      await _tap(tester, 'Tentar câmera novamente');
      expect(find.textContaining('A câmera não abriu'), findsNothing);
      await _tap(tester, 'Digitar um link');
      expect(find.byType(TextFormField), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'análise concluída em segundo plano aguarda retomada sem abrir outra câmera',
    (tester) async {
      final h = _Harness()..repository.pending = Completer<ScanResult>();
      await h.pump(tester);
      h.capture('https://example.com');
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      h.repository.pending!.complete(
        const PhishingHeuristicService().analyze('https://example.com'),
      );
      await tester.pump();
      expect(find.byType(ScanResultPage), findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byType(ScanResultPage), findsOneWidget);
      final starts = h.camera.starts;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(h.camera.starts, starts);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('descarte durante parada pendente não navega e libera câmera', (
    tester,
  ) async {
    final h = _Harness();
    await h.pump(tester);
    h.camera.pendingStop = Completer<void>();
    h.capture('https://example.com');
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    h.camera.pendingStop!.complete();
    await tester.pumpAndSettle();
    expect(h.camera.disposed, 1);
    expect(find.byType(ScanResultPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('falha técnica permite analisar novamente', (tester) async {
    final h = _Harness()..repository.technicalFailure = true;
    await h.pump(tester);
    h.capture('https://example.com');
    await tester.pumpAndSettle();
    expect(
      find.text('Não foi possível ler este QR Code. Tente de novo.'),
      findsOneWidget,
    );
    h.repository.technicalFailure = false;
    h.capture('https://example.com');
    await tester.pumpAndSettle();
    expect(find.byType(ScanResultPage), findsOneWidget);
    expect(h.repository.calls, hasLength(2));
  });

  testWidgets('resultado chega à tela com evidências e sem registro salvo', (
    tester,
  ) async {
    final h = _Harness();
    await h.pump(tester);
    h.capture('https://example.com');
    await tester.pumpAndSettle();
    expect(find.text('Não encontramos sinais de golpe'), findsOneWidget);
    final page = tester.widget<ScanResultPage>(find.byType(ScanResultPage));
    expect(page.result.id, isNull);
    expect(page.result.evidence!.executedRules, hasLength(10));
    expect(page.result.score, 0);
    expect(page.result.canOpen, isTrue);
  });
}

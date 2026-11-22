import 'package:amparo/core/services/app_info_service.dart';
import 'package:amparo/core/services/link_opening_service.dart';
import 'package:amparo/core/theme/app_theme.dart';
import 'package:amparo/features/about/data/privacy_policy_service.dart';
import 'package:amparo/features/about/domain/legal_documents.dart';
import 'package:amparo/features/about/presentation/pages/about_page.dart';
import 'package:amparo/features/about/presentation/pages/document_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Info extends AppInfoService {
  const _Info([this.connected = true]);
  final bool? connected;
  @override
  Future<String> installedVersion() async => '2.3.4 (42)';
  @override
  Future<bool?> hasInternet() async => connected;
}

class _Opener extends LinkOpeningService {
  _Opener({this.success = true, this.error = false});
  final bool success;
  final bool error;
  final opened = <String>[];
  @override
  Future<bool> open(String value) async {
    opened.add(value);
    if (error) throw PlatformException(code: 'unavailable');
    return success;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const url = 'https://example.org/privacy/';

  test('política exige HTTPS configurado sem credenciais', () async {
    final opener = _Opener();
    for (final value in [
      '',
      'bad url',
      'http://example.org',
      'https://',
      'https://user:pass@example.org',
    ]) {
      expect(
        await PrivacyPolicyService(url: value, linkOpening: opener).open(),
        PrivacyOpenResult.notConfigured,
      );
    }
    expect(opener.opened, isEmpty);
  });

  test(
    'sem conexão não inicia navegador; conexão desconhecida permite tentativa',
    () async {
      final opener = _Opener();
      expect(
        await PrivacyPolicyService(
          url: url,
          appInfo: const _Info(false),
          linkOpening: opener,
        ).open(),
        PrivacyOpenResult.offline,
      );
      expect(opener.opened, isEmpty);
      expect(
        await PrivacyPolicyService(
          url: url,
          appInfo: const _Info(null),
          linkOpening: opener,
        ).open(),
        PrivacyOpenResult.opened,
      );
      expect(opener.opened, [url]);
    },
  );

  test('falha ou exceção do navegador retorna erro recuperável', () async {
    for (final opener in [_Opener(success: false), _Opener(error: true)]) {
      expect(
        await PrivacyPolicyService(
          url: url,
          appInfo: const _Info(),
          linkOpening: opener,
        ).open(),
        PrivacyOpenResult.failed,
      );
    }
  });

  test(
    'versão vem do pacote instalado e ausência do canal é tratada',
    () async {
      const channel = MethodChannel('amparo/app_info');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        channel,
        (call) async =>
            call.method == 'installedVersion' ? '9.8.7 (65)' : false,
      );
      expect(await const AppInfoService().installedVersion(), '9.8.7 (65)');
      expect(await const AppInfoService().hasInternet(), false);
      messenger.setMockMethodCallHandler(channel, null);
      expect(
        await const AppInfoService().installedVersion(),
        'Não disponível neste dispositivo',
      );
      expect(await const AppInfoService().hasInternet(), isNull);
    },
  );

  Future<void> showAbout(
    WidgetTester tester, {
    PrivacyPolicyService? service,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AboutPage(
          appInfo: const _Info(),
          privacyService: service ?? const PrivacyPolicyService(url: ''),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Sobre abre termos nativos e permite retornar', (tester) async {
    await showAbout(tester);
    expect(find.text('Versão instalada: 2.3.4 (42)'), findsOneWidget);
    await tester.tap(find.text('Termos de Uso'));
    await tester.pumpAndSettle();
    expect(find.byType(TermsPage), findsOneWidget);
    expect(find.text('1. Finalidade'), findsOneWidget);
    expect(
      find.textContaining('Uma URL classificada como baixo risco'),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Sobre o AMPARO'), findsOneWidget);
    await tester.ensureVisible(find.text('Como funciona a análise'));
    await tester.tap(find.text('Como funciona a análise'));
    await tester.pumpAndSettle();
    expect(find.text('Baixo risco não garante segurança'), findsOneWidget);
  });

  testWidgets('URL ausente oferece política offline', (tester) async {
    await showAbout(tester);
    await tester.tap(find.text('Política de Privacidade'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ainda não está configurado'), findsOneWidget);
    await tester.tap(find.text('Ler sem internet'));
    await tester.pumpAndSettle();
    expect(find.text('1. Identificação e abrangência'), findsOneWidget);
  });

  testWidgets('offline informa problema e mantém navegação', (tester) async {
    await showAbout(
      tester,
      service: PrivacyPolicyService(
        url: url,
        appInfo: const _Info(false),
        linkOpening: _Opener(),
      ),
    );
    await tester.tap(find.text('Política de Privacidade'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Não foi identificada uma conexão'),
      findsOneWidget,
    );
    await tester.tap(find.text('Voltar'));
    await tester.pumpAndSettle();
    expect(find.text('Sobre o AMPARO'), findsOneWidget);
  });

  testWidgets(
    'abre política pública e preserva a tela ao voltar do navegador',
    (tester) async {
      final opener = _Opener();
      await showAbout(
        tester,
        service: PrivacyPolicyService(
          url: url,
          appInfo: const _Info(),
          linkOpening: opener,
        ),
      );
      await tester.tap(find.text('Política de Privacidade'));
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(opener.opened, [url]);
      expect(find.text('Sobre o AMPARO'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  testWidgets('falha ao abrir oferece cópia local', (tester) async {
    await showAbout(
      tester,
      service: PrivacyPolicyService(
        url: url,
        appInfo: const _Info(),
        linkOpening: _Opener(error: true),
      ),
    );
    await tester.tap(find.text('Política de Privacidade'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Não foi possível abrir o navegador'),
      findsOneWidget,
    );
  });

  testWidgets('documentos em 320px e fonte 200% rolam sem overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final sections in [
      LegalDocuments.terms,
      LegalDocuments.privacy,
      LegalDocuments.analysis,
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (_, child) => MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: DocumentPage(title: 'Documento', sections: sections),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -500),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Sobre possui rótulos, contraste e alvos acessíveis', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await showAbout(tester);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    } finally {
      semantics.dispose();
    }
  });
}

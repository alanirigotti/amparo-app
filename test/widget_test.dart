import 'package:amparo/features/auth/domain/entities/user_profile.dart';
import 'package:amparo/features/auth/domain/repositories/auth_repository.dart';
import 'package:amparo/features/scan/data/services/phishing_heuristic_service.dart';
import 'package:amparo/features/scan/domain/entities/scan_result.dart';
import 'package:amparo/features/scan/domain/repositories/scan_repository.dart';
import 'package:amparo/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('entra com perfil local e apresenta o dashboard', (tester) async {
    final authRepository = _MemoryAuthRepository();
    final scanRepository = _MemoryScanRepository();

    await tester.pumpWidget(
      AmparoApp(authRepository: authRepository, scanRepository: scanRepository),
    );
    await tester.pumpAndSettle();

    expect(find.text('Como podemos chamar você?'), findsOneWidget);

    await tester.ensureVisible(find.text('Sobre o AMPARO'));
    await tester.tap(find.text('Sobre o AMPARO'));
    await tester.pumpAndSettle();
    expect(find.text('Termos de Uso'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('profile-name-field')),
      'Maria',
    );
    await tester.ensureVisible(find.byKey(const Key('enter-button')));
    await tester.tap(find.byKey(const Key('enter-button')));
    await tester.pumpAndSettle();

    expect(find.text('Olá, Maria!'), findsOneWidget);
    expect(find.text('Ler QR Code'), findsOneWidget);
    expect(find.text('Histórico'), findsNothing);
    expect(find.byType(NavigationDestination), findsNWidgets(2));
    expect(find.text('Dicas'), findsOneWidget);

    await tester.tap(find.byTooltip('Sobre o AMPARO'));
    await tester.pumpAndSettle();
    expect(find.text('Termos de Uso'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Olá, Maria!'), findsOneWidget);
  });
}

class _MemoryAuthRepository implements AuthRepository {
  UserProfile? _profile;

  @override
  Future<UserProfile?> restoreSession() async => _profile;

  @override
  Future<UserProfile> signIn(String name) async {
    _profile = UserProfile(name: name);
    return _profile!;
  }

  @override
  Future<void> signOut() async => _profile = null;
}

class _MemoryScanRepository implements ScanRepository {
  final _heuristic = const PhishingHeuristicService();

  @override
  Future<ScanResult> analyzeQrCode(String rawValue) async =>
      _heuristic.analyze(rawValue);
}

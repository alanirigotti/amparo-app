import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/database/app_database.dart';
import 'core/theme/app_theme.dart';
import 'shared/widgets/app_logo.dart';
import 'features/auth/data/repositories/local_auth_repository.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/presentation/cubit/auth_cubit.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/dashboard/presentation/pages/dashboard_page.dart';
import 'features/scan/data/repositories/local_scan_repository.dart';
import 'features/scan/data/services/phishing_heuristic_service.dart';
import 'features/scan/domain/repositories/scan_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final database = AppDatabase();
  runApp(
    AmparoApp(
      authRepository: LocalAuthRepository(database),
      scanRepository: const LocalScanRepository(PhishingHeuristicService()),
    ),
  );
}

class AmparoApp extends StatelessWidget {
  const AmparoApp({
    required this.authRepository,
    required this.scanRepository,
    super.key,
  });

  final AuthRepository authRepository;
  final ScanRepository scanRepository;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AuthRepository>.value(value: authRepository),
        RepositoryProvider<ScanRepository>.value(value: scanRepository),
      ],
      child: BlocProvider(
        create: (_) => AuthCubit(authRepository)..restoreSession(),
        child: MaterialApp(
          title: 'AMPARO',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: const _AuthGate(),
        ),
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, state) {
        if (state.status == AuthStatus.loading) {
          return const _StartupPage();
        }
        if (state.status == AuthStatus.signedIn && state.profile != null) {
          return DashboardPage(
            profile: state.profile!,
            scanRepository: context.read<ScanRepository>(),
          );
        }
        return const LoginPage();
      },
    );
  }
}

class _StartupPage extends StatelessWidget {
  const _StartupPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Semantics(
          label: 'Carregando AMPARO',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLogo(),
              const SizedBox(height: 18),
              const CircularProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}

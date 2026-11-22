import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/widgets/page_container.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../about/presentation/pages/about_page.dart';
import '../../../auth/domain/entities/user_profile.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../scan/domain/repositories/scan_repository.dart';
import '../../../scan/domain/usecases/analyze_qr_code_use_case.dart';
import '../../../scan/presentation/cubit/scan_cubit.dart';
import '../../../scan/presentation/pages/scan_page.dart';
import '../../../tips/presentation/pages/tips_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    required this.profile,
    required this.scanRepository,
    super.key,
  });

  final UserProfile profile;
  final ScanRepository scanRepository;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _selectedIndex = 0;

  Future<void> _openScanner() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => BlocProvider(
          create: (_) => ScanCubit(AnalyzeQrCodeUseCase(widget.scanRepository)),
          child: const ScanPage(),
        ),
      ),
    );
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sair do perfil?'),
        content: const Text('Seu nome será apagado deste celular.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await context.read<AuthCubit>().signOut();
    }
  }

  Widget _currentPage() => switch (_selectedIndex) {
    0 => _HomePage(profile: widget.profile, onScan: _openScanner),
    _ => const TipsPage(),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppLogo(size: 28),
            SizedBox(width: 8),
            Flexible(child: Text('AMPARO')),
          ],
        ),
        actions: [
          if (MediaQuery.sizeOf(context).width >= 400 &&
              MediaQuery.textScalerOf(context).scale(1) <= 1.3)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: SizedBox(
                width: 64,
                child: Center(
                  child: Text(
                    widget.profile.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Sobre o AMPARO',
            onPressed: () => Navigator.of(
              context,
            ).push<void>(MaterialPageRoute(builder: (_) => const AboutPage())),
            icon: const Icon(Icons.info_outline),
          ),
          IconButton(
            tooltip: 'Sair do perfil',
            onPressed: _signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _currentPage(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Início',
          ),
          NavigationDestination(
            icon: Icon(Icons.lightbulb_outline),
            selectedIcon: Icon(Icons.lightbulb),
            label: 'Dicas',
          ),
        ],
      ),
    );
  }
}

class _HomePage extends StatelessWidget {
  const _HomePage({required this.profile, required this.onScan});

  final UserProfile profile;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: PageContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Olá, ${profile.name}!',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Leia o QR Code aqui antes de abrir.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 22),
            Card(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Container(
                      width: 108,
                      height: 108,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Icon(
                        Icons.qr_code_scanner_rounded,
                        size: 66,
                        color: Theme.of(context).colorScheme.primary,
                        semanticLabel: 'Leitor de QR Code',
                      ),
                    ),
                    const SizedBox(height: 22),
                    FilledButton.icon(
                      key: const Key('scan-button'),
                      onPressed: onScan,
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      label: const Text('Ler QR Code'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Como funciona',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            const _StepCard(
              number: '1',
              title: 'Leia o código',
              description: 'Aponte a câmera para o QR Code.',
            ),
            const SizedBox(height: 10),
            const _StepCard(
              number: '2',
              title: 'Veja o aviso',
              description: 'Verde, amarelo ou vermelho.',
            ),
            const SizedBox(height: 10),
            const _StepCard(
              number: '3',
              title: 'Decida com calma',
              description: 'Na dúvida, não abra.',
            ),
          ],
        ),
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.number,
    required this.title,
    required this.description,
  });

  final String number;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
              child: Text(
                number,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 3),
                  Text(description),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

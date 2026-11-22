import 'package:flutter/material.dart';
import '../../../../core/services/app_info_service.dart';
import '../../../../shared/widgets/page_container.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../data/privacy_policy_service.dart';
import '../../domain/legal_documents.dart';
import 'document_page.dart';

class AboutPage extends StatefulWidget {
  const AboutPage({
    this.privacyService = const PrivacyPolicyService(),
    this.appInfo = const AppInfoService(),
    super.key,
  });
  final PrivacyPolicyService privacyService;
  final AppInfoService appInfo;

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  late final Future<String> _version = widget.appInfo.installedVersion();
  bool _opening = false;

  void _document(String title, List<DocumentSection> sections) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DocumentPage(title: title, sections: sections),
      ),
    );
  }

  Future<void> _privacy() async {
    if (_opening) return;
    setState(() => _opening = true);
    final result = await widget.privacyService.open();
    if (!mounted) return;
    setState(() => _opening = false);
    if (result == PrivacyOpenResult.opened) return;
    final message = switch (result) {
      PrivacyOpenResult.notConfigured =>
        'O endereço público da política ainda não está configurado. Você pode ler a cópia disponível neste aplicativo.',
      PrivacyOpenResult.offline =>
        'Não foi identificada uma conexão com a internet. Conecte o aparelho e tente novamente ou leia a cópia sem internet.',
      _ =>
        'Não foi possível abrir o navegador. Tente novamente ou leia a cópia sem internet.',
    };
    final local = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Política de Privacidade'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Voltar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ler sem internet'),
          ),
        ],
      ),
    );
    if (local == true && mounted) {
      _document('Política de Privacidade', LegalDocuments.privacy);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sobre o AMPARO')),
    body: SafeArea(
      child: SingleChildScrollView(
        child: PageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const AppLogo(size: 64),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'AMPARO',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Aplicativo acadêmico e educativo de apoio à prevenção de phishing. Analisa endereços lidos em QR Codes ou informados manualmente.',
              ),
              const SizedBox(height: 12),
              FutureBuilder<String>(
                future: _version,
                builder: (_, snapshot) =>
                    Text('Versão instalada: ${snapshot.data ?? 'Carregando…'}'),
              ),
              const SizedBox(height: 24),
              Semantics(
                header: true,
                child: Text(
                  'Documentação',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => const TermsPage()),
                ),
                child: const Text('Termos de Uso'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _opening ? null : _privacy,
                child: Text(_opening ? 'Abrindo…' : 'Política de Privacidade'),
              ),
              const SizedBox(height: 8),
              const Text(
                'A política pública abre no navegador. Se a página não carregar, volte ao aplicativo e consulte a cópia sem internet.',
              ),
              TextButton(
                onPressed: () => _document(
                  'Política de Privacidade',
                  LegalDocuments.privacy,
                ),
                child: const Text('Ler política sem internet'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => _document(
                  'Como funciona a análise',
                  LegalDocuments.analysis,
                ),
                child: const Text('Como funciona a análise'),
              ),
              const SizedBox(height: 24),
              Semantics(
                header: true,
                child: Text(
                  'Informações',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Projeto acadêmico. O uso do aplicativo não implica participação em pesquisa. A participação em estudos é voluntária e independente.',
              ),
              const SizedBox(height: 12),
              const Text(
                'Responsável: ${LegalDocuments.responsible}\nContato: ${LegalDocuments.contact}',
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

import 'package:flutter/material.dart';

import '../../../../shared/widgets/page_container.dart';

class TipsPage extends StatelessWidget {
  const TipsPage({super.key});

  static const _tips = [
    (
      Icons.language_outlined,
      'Leia o nome do site',
      'Letras trocadas ou palavras a mais podem imitar empresas.',
    ),
    (
      Icons.lock_outline,
      'O cadeado não garante tudo',
      'Golpistas também usam o cadeado. Veja os outros sinais.',
    ),
    (
      Icons.password_outlined,
      'Não digite senha com pressa',
      'Bancos não pedem senha por QR Code inesperado.',
    ),
    (
      Icons.timer_outlined,
      'Desconfie da pressa',
      '“Pague agora” ou “prêmio” são truques comuns.',
    ),
    (
      Icons.support_agent_outlined,
      'Confirme por outro caminho',
      'Ligue para um número que você já conhece.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: PageContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Dicas', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(
              'Uma pausa ajuda a evitar golpes.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 20),
            for (final tip in _tips) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          tip.$1,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tip.$2,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              tip.$3,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

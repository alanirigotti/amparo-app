import 'package:flutter/material.dart';

import '../../../../core/services/link_opening_service.dart';
import '../../../../shared/widgets/page_container.dart';
import '../../../../shared/widgets/risk_badge.dart';
import '../../domain/entities/content_type.dart';
import '../../domain/entities/scan_result.dart';
import '../models/decision_mediation.dart';
import '../services/decision_mediation_service.dart';

class ScanResultPage extends StatefulWidget {
  const ScanResultPage({
    required this.result,
    this.linkOpeningService = const LinkOpeningService(),
    super.key,
  });
  final ScanResult result;
  final LinkOpeningService linkOpeningService;
  @override
  State<ScanResultPage> createState() => _ScanResultPageState();
}

class _ScanResultPageState extends State<ScanResultPage> {
  bool _opening = false;

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _requestOpen(String host) async {
    final result = widget.result;
    final url = result.normalizedUrl;
    if (_opening || url == null || !result.canOpen) return;
    final opener = widget.linkOpeningService;
    setState(() => _opening = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text('Abrir este site?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Você vai sair do AMPARO e abrir:'),
              const SizedBox(height: 8),
              Text(host, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              const Text(
                'Confira se o nome está certo antes de digitar qualquer dado.',
              ),
            ],
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Voltar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 58)),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sim, abrir'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      final opened = await opener.open(url);
      if (!opened) {
        _message('Não foi possível abrir o navegador. Tente de novo ou volte.');
      }
    } catch (_) {
      _message('Não foi possível abrir o navegador. Tente de novo ou volte.');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _showHowToConfirm(DecisionMediation mediation) =>
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text('Como confirmar se é verdade'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, step) in mediation.verificationSteps.indexed)
                _NumberedStep(number: index + 1, text: step),
            ],
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 58)),
              onPressed: () => Navigator.pop(context),
              child: const Text('Entendi'),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final mediation = const DecisionMediationService().mediate(result);
    final destination = mediation.destination;
    final canOpen =
        destination != null &&
        mediation.actions.contains(DecisionAction.openWithConfirmation);
    final showRawContent =
        destination == null &&
        result.contentType != ContentType.pix &&
        result.rawValue.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight:
            56 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 3),
        title: const Text('Resultado'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: PageContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  container: true,
                  liveRegion: true,
                  header: true,
                  excludeSemantics: true,
                  label: '${mediation.title}. ${mediation.explanation}',
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: result.backgroundColor,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: result.color, width: 2),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Icon(result.icon, size: 64, color: result.color),
                          const SizedBox(height: 10),
                          Text(
                            mediation.title,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  color: result.color,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            mediation.explanation,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (destination != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const Icon(Icons.public, size: 28),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Este código leva para:'),
                                Text(
                                  destination,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (showRawContent) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('O código diz:'),
                          const SizedBox(height: 4),
                          SelectableText(
                            result.rawValue,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (mediation.plainSignals.isNotEmpty) ...[
                  const _Heading('Por quê?'),
                  _DotList(items: mediation.plainSignals, color: result.color),
                ],
                if (mediation.beforePaying.isNotEmpty) ...[
                  const _Heading('Antes de pagar'),
                  _DotList(items: mediation.beforePaying, color: result.color),
                ],
                const SizedBox(height: 20),
                if (canOpen) ...[
                  FilledButton.icon(
                    onPressed: _opening
                        ? null
                        : () => _requestOpen(destination),
                    icon: _opening
                        ? const Icon(Icons.hourglass_top_rounded)
                        : const Icon(Icons.open_in_new_rounded),
                    label: Text(_opening ? 'Aguarde…' : 'Abrir site'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Voltar'),
                  ),
                ] else
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: const Text('Voltar'),
                  ),
                if (mediation.actions.contains(
                  DecisionAction.verifyIndependently,
                )) ...[
                  const SizedBox(height: 4),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      textStyle: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                    onPressed: () => _showHowToConfirm(mediation),
                    child: const Text('Como confirmar se é verdade?'),
                  ),
                ],
                if (destination != null) ...[
                  const SizedBox(height: 8),
                  Card(
                    child: ExpansionTile(
                      title: const Text('Ver o link completo'),
                      shape: const Border(),
                      collapsedShape: const Border(),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SelectableText(
                          result.rawValue,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 10),
                        Text(mediation.verificationSummary),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  mediation.uncertainty,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    ),
  );
}

class _DotList extends StatelessWidget {
  const _DotList({required this.items, required this.color});
  final List<PlainText> items;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        children: [
          for (final (index, item) in items.indexed) ...[
            if (index > 0) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Icon(Icons.circle, size: 12, color: color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(item.explanation),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _NumberedStep extends StatelessWidget {
  const _NumberedStep({required this.number, required this.text});
  final int number;
  final PlainText text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: scheme.secondaryContainer,
            child: Text(
              '$number',
              style: TextStyle(
                color: scheme.onSecondaryContainer,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(text.explanation),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

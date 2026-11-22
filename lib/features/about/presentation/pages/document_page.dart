import 'package:flutter/material.dart';
import '../../../../shared/widgets/page_container.dart';
import '../../domain/legal_documents.dart';

class DocumentPage extends StatelessWidget {
  const DocumentPage({required this.title, required this.sections, super.key});
  final String title;
  final List<DocumentSection> sections;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: SingleChildScrollView(
        child: PageContainer(
          child: SelectionArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final section in sections) ...[
                  Semantics(
                    header: true,
                    child: Text(
                      section.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    section.body,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class TermsPage extends StatelessWidget {
  const TermsPage({super.key});
  @override
  Widget build(BuildContext context) => const DocumentPage(
    title: 'Termos de Uso',
    sections: LegalDocuments.terms,
  );
}

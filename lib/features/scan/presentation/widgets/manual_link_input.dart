import 'package:flutter/material.dart';

/// The route owns the controller until its closing animation is disposed.
class ManualLinkInput extends StatefulWidget {
  const ManualLinkInput({super.key});

  @override
  State<ManualLinkInput> createState() => _ManualLinkInputState();
}

class _ManualLinkInputState extends State<ManualLinkInput> {
  final _controller = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _submitted = false;

  void _submit() {
    if (_submitted || !(_form.currentState?.validate() ?? false)) return;
    _submitted = true;
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        24,
        20,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Digitar um link',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text('Cole ou digite o link que você recebeu.'),
            const SizedBox(height: 18),
            TextFormField(
              controller: _controller,
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Link',
                hintText: 'https://exemplo.com',
                prefixIcon: Icon(Icons.link),
              ),
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'Cole ou digite um link.'
                  : null,
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.security_outlined),
              label: const Text('Conferir link'),
            ),
          ],
        ),
      ),
    ),
  );
}

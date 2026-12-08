import 'package:flutter/material.dart';

import '../watchlist_controller.dart';

/// Create/rename dialog with inline validation. Returns the trimmed name, or
/// `null` if cancelled.
class WatchlistNameDialog extends StatefulWidget {
  const WatchlistNameDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    required this.validate,
    this.initialName = '',
  });

  final String title;
  final String confirmLabel;
  final String? Function(String name) validate;
  final String initialName;

  static Future<String?> show(
    BuildContext context, {
    required String title,
    required String confirmLabel,
    required String? Function(String name) validate,
    String initialName = '',
  }) =>
      showDialog<String>(
        context: context,
        builder: (_) => WatchlistNameDialog(
          title: title,
          confirmLabel: confirmLabel,
          validate: validate,
          initialName: initialName,
        ),
      );

  @override
  State<WatchlistNameDialog> createState() => _WatchlistNameDialogState();
}

class _WatchlistNameDialogState extends State<WatchlistNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  )..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initialName.length,
    );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final error = widget.validate(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: WatchlistController.maxNameLength,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(labelText: 'Name', errorText: _error),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.confirmLabel)),
      ],
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/models.dart';
import '../common/category_icons.dart';
import '../common/errors.dart';

/// Asks for a category name. Returns null if cancelled.
Future<String?> askCategoryName(
  BuildContext context, {
  required String title,
  required String action,
  String initial = '',
}) {
  return showDialog<String>(
    context: context,
    builder: (context) =>
        _CategoryNameDialog(title: title, action: action, initial: initial),
  );
}

class _CategoryNameDialog extends StatefulWidget {
  const _CategoryNameDialog({
    required this.title,
    required this.action,
    required this.initial,
  });

  final String title;
  final String action;
  final String initial;

  @override
  State<_CategoryNameDialog> createState() => _CategoryNameDialogState();
}

class _CategoryNameDialogState extends State<_CategoryNameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isNotEmpty) Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 80,
        textCapitalization: .sentences,
        decoration: InputDecoration(
          labelText: 'Name',
          hintText: 'For example, Bathroom or Exterior',
          // The icon follows the name as it's typed.
          prefixIcon: ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => Icon(iconForCategory(_controller.text)),
          ),
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.action)),
      ],
    );
  }
}

/// Asks for a name and creates the category. Returns it, or null if the
/// person cancelled or it failed (the error is shown).
Future<Category?> createCategoryInteractively(
  BuildContext context,
  WidgetRef ref,
) async {
  final name = await askCategoryName(
    context,
    title: 'New category',
    action: 'Add',
  );
  if (name == null) return null;
  try {
    final category = await ref.read(categoryRepositoryProvider).create(name);
    ref.invalidate(categoriesProvider);
    return category;
  } catch (error) {
    if (context.mounted) showErrorSnackBar(context, error);
    return null;
  }
}

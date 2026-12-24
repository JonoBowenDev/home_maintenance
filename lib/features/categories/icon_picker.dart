import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/models.dart';
import '../common/category_icons.dart';
import '../common/errors.dart';

/// Lets the person pick an icon for [category], then saves it.
Future<void> changeCategoryIcon(
  BuildContext context,
  WidgetRef ref,
  Category category,
) async {
  final picked = await showDialog<_Pick>(
    context: context,
    builder: (context) => _IconPickerDialog(category: category),
  );
  if (picked == null) return;
  try {
    await ref.read(categoryRepositoryProvider).setIcon(category.id, picked.key);
    ref.invalidate(categoriesProvider);
  } catch (error) {
    if (context.mounted) showErrorSnackBar(context, error);
  }
}

/// The dialog's answer. A null [key] means "guess it from the name".
final class _Pick {
  const _Pick(this.key);

  final String? key;
}

class _IconPickerDialog extends StatefulWidget {
  const _IconPickerDialog({required this.category});

  final Category category;

  @override
  State<_IconPickerDialog> createState() => _IconPickerDialogState();
}

class _IconPickerDialogState extends State<_IconPickerDialog> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final query = _search.trim().toLowerCase();
    final options = categoryIconOptions.where((o) {
      if (query.isEmpty) return true;
      return o.label.toLowerCase().contains(query) ||
          o.keywords.any((k) => k.startsWith(query));
    }).toList();
    final guessed = guessCategoryIcon(widget.category.name);

    return AlertDialog(
      title: Text('Icon for ${widget.category.name}'),
      content: SizedBox(
        width: 420,
        height: 420,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search, for example "tools" or "water"',
              ),
              onChanged: (value) => setState(() => _search = value),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: .zero,
              leading: Icon(guessed.icon),
              title: const Text('Automatic'),
              subtitle: const Text('Picked from the name'),
              selected: widget.category.iconKey == null,
              onTap: () => Navigator.of(context).pop(const _Pick(null)),
            ),
            const Divider(),
            Expanded(
              child: options.isEmpty
                  ? const Center(child: Text('No icons match that.'))
                  : GridView.extent(
                      maxCrossAxisExtent: 88,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                      children: [
                        for (final option in options)
                          Tooltip(
                            message: option.label,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () =>
                                  Navigator.of(context).pop(_Pick(option.key)),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  color: option.key == widget.category.iconKey
                                      ? scheme.secondaryContainer
                                      : null,
                                ),
                                padding: const EdgeInsets.all(4),
                                child: Column(
                                  mainAxisAlignment: .center,
                                  children: [
                                    Icon(option.icon, size: 28),
                                    const SizedBox(height: 4),
                                    Text(
                                      option.label,
                                      maxLines: 1,
                                      overflow: .ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

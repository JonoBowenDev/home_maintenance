import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../common/async_views.dart';
import '../common/category_icons.dart';
import '../shell/home_shell.dart';
import 'category_dialogs.dart';

/// Every category, with how many jobs are still to do in each.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    final jobs = ref.watch(jobsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
        actions: const [SettingsButton()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        // Several tabs stay alive at once, so their buttons must not share
        // the default hero tag.
        heroTag: null,
        onPressed: () => createCategoryInteractively(context, ref),
        icon: const Icon(Icons.create_new_folder_outlined),
        label: const Text('New category'),
      ),
      body: AsyncValuesView(
        values: [categories, jobs],
        onRetry: () => reloadAll(ref),
        builder: (context) {
          final list = categories.value!;
          if (list.isEmpty) {
            return const EmptyView(
              icon: Icons.folder_outlined,
              title: 'No categories yet',
              message:
                  'Categories group your jobs by where they are in the home. '
                  'Add one, such as Bathroom, Exterior or Whole house.',
            );
          }
          return RefreshIndicator(
            onRefresh: () => reloadAll(ref),
            child: ReadableWidth(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  for (final category in list)
                    Builder(
                      builder: (context) {
                        final count = jobs.value!
                            .where(
                              (j) => j.isActive && j.categoryId == category.id,
                            )
                            .length;
                        return ListTile(
                          leading: CategoryAvatar(category.name),
                          title: Text(category.name),
                          subtitle: Text(
                            count == 1 ? '1 job to do' : '$count jobs to do',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.go('/categories/${category.id}'),
                        );
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

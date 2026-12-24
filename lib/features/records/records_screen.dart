import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/models.dart';
import '../common/async_views.dart';
import '../common/layout.dart';
import 'export_record.dart';

/// The home's records: appliances and warranties, tradespeople, and the
/// exported maintenance record.
class RecordsScreen extends ConsumerWidget {
  const RecordsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assets = ref.watch(assetsProvider).value ?? const <Asset>[];
    final contacts = ref.watch(contactsProvider).value ?? const <Contact>[];
    final today = ref.watch(todayProvider);
    final activeAssets = assets.where((a) => !a.isArchived).toList();
    final endingSoon = activeAssets.where((a) {
      final until = a.warrantyUntil;
      return until != null && !(until < today) && today.daysUntil(until) <= 90;
    }).length;
    final activeContacts = contacts.where((c) => !c.isArchived).length;

    return Scaffold(
      appBar: mainAppBar(context, title: 'Records'),
      body: ReadableWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 32),
          children: [
            _RecordCard(
              icon: Icons.heat_pump,
              title: 'Appliances and warranties',
              subtitle: [
                activeAssets.length == 1
                    ? '1 appliance'
                    : '${activeAssets.length} appliances',
                if (endingSoon > 0)
                  '$endingSoon ${endingSoon == 1 ? 'warranty ends' : 'warranties end'} within 3 months',
              ].join('  ·  '),
              onTap: () => context.go('/records/appliances'),
            ),
            _RecordCard(
              icon: Icons.engineering,
              title: 'Tradespeople',
              subtitle: activeContacts == 1
                  ? '1 tradesperson'
                  : '$activeContacts tradespeople',
              onTap: () => context.go('/records/tradespeople'),
            ),
            _RecordCard(
              icon: Icons.picture_as_pdf_outlined,
              title: 'Export maintenance record',
              subtitle:
                  'Everything done, with dates, costs and photos, as a PDF. '
                  'For selling the house, insurance or warranty claims.',
              onTap: () => exportMaintenanceRecord(context, ref),
            ),
            _RecordCard(
              icon: Icons.playlist_add_check,
              title: 'Add common jobs',
              subtitle: 'A starter list with sensible timing.',
              onTap: () => context.push('/starter-jobs'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: scheme.secondaryContainer,
          child: Icon(icon, color: scheme.onSecondaryContainer),
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Icon(Icons.chevron_right, color: scheme.outline),
        onTap: onTap,
      ),
    );
  }
}

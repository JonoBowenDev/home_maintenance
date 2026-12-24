import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// From this width the tabs move to a rail on the left, and the Add job,
/// Search and Settings buttons move into it.
const wideBreakpoint = 720.0;

/// From this width a tapped job opens in a panel beside the list.
const twoPaneBreakpoint = 1200.0;

/// The widest the main content column gets.
const contentMaxWidth = 720.0;

bool isWide(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= wideBreakpoint;

bool isTwoPane(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= twoPaneBreakpoint;

/// The top bar of a main screen.
///
/// On a phone it is a normal bar, with Search and Settings on the right. On
/// a computer the title (and [wideActions]) line up with the content column
/// below, instead of sitting in the far corners; Search and Settings are in
/// the rail.
PreferredSizeWidget mainAppBar(
  BuildContext context, {
  required String title,
  List<Widget> wideActions = const [],
}) {
  if (!isWide(context)) {
    return AppBar(
      title: Text(title),
      actions: const [SearchButton(), SettingsButton()],
    );
  }
  return AppBar(
    titleSpacing: 0,
    toolbarHeight: 64,
    title: LayoutBuilder(
      builder: (context, constraints) => Center(
        child: SizedBox(
          width: constraints.maxWidth < contentMaxWidth
              ? constraints.maxWidth
              : contentMaxWidth,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                ...wideActions,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Opens the search screen.
class SearchButton extends StatelessWidget {
  const SearchButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Search',
      icon: const Icon(Icons.search),
      onPressed: () => context.push('/search'),
    );
  }
}

/// The gear: light or dark mode, the calendar feed, emails and signing out.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Settings',
      icon: const Icon(Icons.settings_outlined),
      onPressed: () => context.push('/settings'),
    );
  }
}

/// A floating button on a phone only. On a computer the same action is at
/// the top of the rail (Add job) or in the title row.
Widget? phoneFab(BuildContext context, Widget fab) =>
    isWide(context) ? null : fab;

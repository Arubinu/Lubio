// SPDX-License-Identifier: GPL-3.0-or-later
//
// Main shell: the three tabs of the mockup with the floating glass bar.

import 'package:material_ui/material_ui.dart';

import '../features/blister/blister_view.dart';
import '../features/focus/focus_view.dart';
import '../features/protocols/protocols_view.dart';
import '../shared/widgets.dart';
import 'app_state.dart';
import '../features/journal/journal_view.dart';
import '../features/profiles/profiles.dart';
import '../l10n/l10n.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final _controllers = List.generate(4, (_) => ScrollController());


  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    if (!s.loaded) return const Scaffold(body: SizedBox());
    final pad = MediaQuery.of(context).padding;

    Widget tab(int i, Widget child) => ListView(
      controller: _controllers[i],
      padding: EdgeInsets.fromLTRB(18, pad.top + 16, 18, pad.bottom + 110),
      // Names of the people followed, from two people on.
      children: [const ProfileBar(), child],
    );

    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(
            index: _index,
            children: [
              tab(0, const FocusView()),
              tab(1, const BlisterView()),
              tab(2, const ProtocolsView()),
              tab(3, const JournalView()),
            ],
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: pad.bottom + 18,
            child: GlassNavBar(
              items: [
                GlassNavItem(Icons.schedule_rounded, context.l10n.tabFocus),
                GlassNavItem(Icons.grid_view_rounded, context.l10n.tabBlister),
                GlassNavItem(Icons.medication_outlined, context.l10n.tabTreatments),
                GlassNavItem(Icons.menu_book_rounded, context.l10n.tabJournal),
              ],
              index: _index,
              onChanged: (i) {
                if (i == _index && _controllers[i].hasClients) {
                  _controllers[i].animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
                }
                setState(() => _index = i);
              },
            ),
          ),
        ],
      ),
    );
  }
}

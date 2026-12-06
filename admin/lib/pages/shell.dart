import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../session.dart';
import 'classes_page.dart';
import 'dashboard_page.dart';
import 'quizzes_page.dart';
import 'students_page.dart';
import 'users_page.dart';
import 'words_page.dart';

class _Destination {
  const _Destination(this.label, this.icon, this.selectedIcon, this.builder);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget Function(AdminSession) builder;
}

/// Sol menülü panel kabuğu. Dar ekranda menü çekmeceye taşınır.
class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.session});

  final AdminSession session;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  /// Açılmış sayfalar canlı tutulur: geri dönünce veriler Firestore'dan
  /// baştan okunmaz (ücretsiz plandaki günlük okuma kotası çabuk dolar).
  final _opened = <int>{0};

  /// Geniş/dar düzen arasında geçince de sayfalar yeniden kurulmasın.
  final _stackKey = GlobalKey();

  late final List<_Destination> _destinations = [
    _Destination(
      'Genel Bakış',
      Icons.dashboard_outlined,
      Icons.dashboard,
      (s) => DashboardPage(session: s),
    ),
    _Destination(
      'Kelimeler',
      Icons.translate_outlined,
      Icons.translate,
      (s) => WordsPage(session: s),
    ),
    _Destination(
      'Quizler',
      Icons.quiz_outlined,
      Icons.quiz,
      (s) => QuizzesPage(session: s),
    ),
    _Destination(
      'Sınıflar',
      Icons.groups_outlined,
      Icons.groups,
      (s) => ClassesPage(session: s),
    ),
    _Destination(
      'Öğrenciler',
      Icons.school_outlined,
      Icons.school,
      (s) => StudentsPage(session: s),
    ),
    if (widget.session.isAdmin)
      _Destination(
        'Kullanıcılar',
        Icons.manage_accounts_outlined,
        Icons.manage_accounts,
        (s) => UsersPage(session: s),
      ),
  ];

  void _select(int i) => setState(() {
    _index = i;
    _opened.add(i);
  });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final session = widget.session;
    final page = IndexedStack(
      key: _stackKey,
      index: _index,
      sizing: StackFit.expand,
      children: [
        for (var i = 0; i < _destinations.length; i++)
          _opened.contains(i)
              ? KeyedSubtree(
                  key: ValueKey(i),
                  child: _destinations[i].builder(session),
                )
              : const SizedBox.shrink(),
      ],
    );

    final account = _AccountBox(session: session);

    if (!wide) {
      return Scaffold(
        appBar: AppBar(title: Text(_destinations[_index].label)),
        drawer: NavigationDrawer(
          selectedIndex: _index,
          onDestinationSelected: (i) {
            _select(i);
            Navigator.pop(context);
          },
          children: [
            const _Brand(),
            for (final d in _destinations)
              NavigationDrawerDestination(
                icon: Icon(d.icon),
                selectedIcon: Icon(d.selectedIcon),
                label: Text(d.label),
              ),
            const Divider(),
            account,
          ],
        ),
        body: page,
      );
    }

    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NavigationRail(
            extended: true,
            minExtendedWidth: 232,
            selectedIndex: _index,
            onDestinationSelected: _select,
            leading: const _Brand(),
            trailing: Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(width: 232, child: account),
              ),
            ),
            destinations: [
              for (final d in _destinations)
                NavigationRailDestination(
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.selectedIcon),
                  label: Text(d.label),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: page),
        ],
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Row(
        children: [
          Icon(Icons.school, color: scheme.primary),
          const SizedBox(width: 10),
          Text(
            'İngilizce Öğren',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _AccountBox extends StatelessWidget {
  const _AccountBox({required this.session});

  final AdminSession session;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: ListTile(
        leading: CircleAvatar(
          child: Text(
            session.email.isEmpty ? '?' : session.email[0].toUpperCase(),
          ),
        ),
        title: Text(
          session.email,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        subtitle: Text(session.role.label),
        trailing: IconButton(
          tooltip: 'Çıkış yap',
          icon: const Icon(Icons.logout),
          onPressed: session.signOut,
        ),
      ),
    );
  }
}

/// Öğrenci verisinin kapsamı: admin için "tüm okul" ya da bir sınıf,
/// öğretmen için kendi sınıflarından biri.
class ScopeSelector extends StatelessWidget {
  const ScopeSelector({
    super.key,
    required this.session,
    required this.classes,
    required this.value,
    required this.onChanged,
  });

  final AdminSession session;
  final List<ClassRoom> classes;

  /// null = tüm okul (yalnızca admin).
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownMenu<String?>(
      key: ValueKey('${classes.length}-$value'),
      width: 240,
      initialSelection: value,
      label: const Text('Kapsam'),
      leadingIcon: const Icon(Icons.filter_alt_outlined),
      onSelected: onChanged,
      dropdownMenuEntries: [
        if (session.isAdmin)
          const DropdownMenuEntry(value: null, label: 'Tüm okul'),
        for (final c in classes) DropdownMenuEntry(value: c.id, label: c.label),
      ],
    );
  }
}

/// Sınıf listesini dinler ve kapsam seçimini yönetir. Öğretmen için ilk sınıf
/// varsayılan seçilir; öğretmenin hiç sınıfı yoksa [builder] boş kapsamla çağrılır.
class ScopedBuilder extends StatefulWidget {
  const ScopedBuilder({
    super.key,
    required this.session,
    required this.builder,
  });

  final AdminSession session;
  final Widget Function(
    BuildContext context,
    List<ClassRoom> classes,
    ({bool ready, String? classId}) scope,
    Widget selector,
  )
  builder;

  @override
  State<ScopedBuilder> createState() => _ScopedBuilderState();
}

class _ScopedBuilderState extends State<ScopedBuilder> {
  late final Stream<List<ClassRoom>> _classes = widget.session.admin
      .watchClasses(
        teacherId: widget.session.isAdmin ? null : widget.session.uid,
      );
  String? _selected;
  bool _touched = false;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ClassRoom>>(
      stream: _classes,
      builder: (context, snap) {
        final classes = snap.data ?? const <ClassRoom>[];
        String? classId = _selected;
        if (!widget.session.isAdmin) {
          if (!classes.any((c) => c.id == classId)) {
            classId = classes.isEmpty ? null : classes.first.id;
          }
        } else if (_touched && !classes.any((c) => c.id == classId)) {
          classId = null;
        }
        final ready =
            snap.hasData && (widget.session.isAdmin || classId != null);
        final selector = ScopeSelector(
          session: widget.session,
          classes: classes,
          value: classId,
          onChanged: (v) => setState(() {
            _selected = v;
            _touched = true;
          }),
        );
        return widget.builder(context, classes, (
          ready: ready,
          classId: classId,
        ), selector);
      },
    );
  }
}

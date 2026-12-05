import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/responsive_grid.dart';

/// Yalnızca admin: tüm kullanıcılar ve rolleri.
class UsersPage extends StatefulWidget {
  const UsersPage({super.key, required this.session});

  final AdminSession session;

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  late final _users = widget.session.admin.watchAllUsers();
  late final _roles = widget.session.admin.watchRoles();
  String _query = '';
  Role? _roleFilter;

  Future<void> _setRole(UserProfile u, Role current, Role next) async {
    if (next == current) return;
    if (next == Role.admin) {
      final ok = await confirm(
        context,
        title: 'Admin yapılsın mı?',
        message:
            '${u.label} tüm içeriği, sınıfları ve kullanıcı rollerini yönetebilecek.',
        action: 'Admin yap',
      );
      if (!ok || !mounted) return;
    }
    await runGuarded(
      context,
      () => widget.session.admin.setRole(u.uid, next),
      success: '${u.label} artık ${next.label.toLowerCase()}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<UserProfile>>(
      stream: _users,
      builder: (context, userSnap) => StreamBuilder<Map<String, Role>>(
        stream: _roles,
        builder: (context, roleSnap) {
          const header = PageHeader(
            title: 'Kullanıcılar',
            subtitle:
                'Öğretmen olacak kişi önce öğrenci uygulamasından ya da bu panelin giriş '
                'sayfasından hesap açar; sonra buradan rolünü değiştirirsin.',
          );
          if (!userSnap.hasData || !roleSnap.hasData) {
            return PageBody(
              children: [
                header,
                asyncState(userSnap.hasError ? userSnap : roleSnap),
              ],
            );
          }
          final roles = roleSnap.data!;
          final users = userSnap.data!;
          Role roleOf(String uid) => roles[uid] ?? Role.student;
          final q = _query.trim().toLowerCase();
          final rows = users
              .where((u) => _roleFilter == null || roleOf(u.uid) == _roleFilter)
              .where(
                (u) =>
                    q.isEmpty ||
                    u.label.toLowerCase().contains(q) ||
                    u.email.toLowerCase().contains(q),
              )
              .toList();

          return PageBody(
            children: [
              header,
              ResponsiveGrid(
                minItemWidth: 200,
                children: [
                  for (final r in Role.values)
                    StatTile(
                      icon: switch (r) {
                        Role.student => Icons.school_outlined,
                        Role.teacher => Icons.co_present_outlined,
                        Role.admin => Icons.admin_panel_settings_outlined,
                      },
                      label: '${r.label} sayısı',
                      value: '${users.where((u) => roleOf(u.uid) == r).length}',
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: 300,
                            child: TextField(
                              decoration: const InputDecoration(
                                labelText: 'Ad ya da e-posta ara',
                                prefixIcon: Icon(Icons.search),
                              ),
                              onChanged: (v) => setState(() => _query = v),
                            ),
                          ),
                          SegmentedButton<Role?>(
                            segments: [
                              const ButtonSegment(
                                value: null,
                                label: Text('Tümü'),
                              ),
                              for (final r in Role.values)
                                ButtonSegment(value: r, label: Text(r.label)),
                            ],
                            selected: {_roleFilter},
                            onSelectionChanged: (v) =>
                                setState(() => _roleFilter = v.first),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (rows.isEmpty)
                        const EmptyState(
                          icon: Icons.person_search,
                          message: 'Kullanıcı bulunamadı.',
                        )
                      else
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columnSpacing: 32,
                            columns: const [
                              DataColumn(label: Text('Ad')),
                              DataColumn(label: Text('E-posta')),
                              DataColumn(label: Text('Kayıt')),
                              DataColumn(label: Text('Rol')),
                            ],
                            rows: [
                              for (final u in rows)
                                DataRow(
                                  cells: [
                                    DataCell(
                                      Text(
                                        u.displayName.isEmpty
                                            ? '—'
                                            : u.displayName,
                                      ),
                                    ),
                                    DataCell(Text(u.email)),
                                    DataCell(Text(formatDateTime(u.createdAt))),
                                    DataCell(
                                      u.uid == widget.session.uid
                                          ? Text('${roleOf(u.uid).label} (sen)')
                                          : DropdownButton<Role>(
                                              value: roleOf(u.uid),
                                              underline:
                                                  const SizedBox.shrink(),
                                              onChanged: (r) => _setRole(
                                                u,
                                                roleOf(u.uid),
                                                r!,
                                              ),
                                              items: [
                                                for (final r in Role.values)
                                                  DropdownMenuItem(
                                                    value: r,
                                                    child: Text(r.label),
                                                  ),
                                              ],
                                            ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

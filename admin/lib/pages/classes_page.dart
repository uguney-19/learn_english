import 'package:flutter/services.dart';
import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../session.dart';
import '../widgets/common.dart';
import '../widgets/responsive_grid.dart';

/// Sınıflar: aç, adını değiştir, sil; katılma kodunu öğrencilerle paylaş.
class ClassesPage extends StatefulWidget {
  const ClassesPage({super.key, required this.session});

  final AdminSession session;

  @override
  State<ClassesPage> createState() => _ClassesPageState();
}

class _ClassesPageState extends State<ClassesPage> {
  late final AdminSession s = widget.session;
  late final _classes = s.admin.watchClasses(
    teacherId: s.isAdmin ? null : s.uid,
  );
  // Admin, sınıf açarken öğretmen seçebilsin diye personel listesi.
  late final Stream<Map<String, Role>> _roles = s.isAdmin
      ? s.admin.watchRoles()
      : Stream.value(const {});
  late final Stream<List<UserProfile>> _users = s.isAdmin
      ? s.admin.watchAllUsers()
      : Stream.value(const []);

  Future<void> _create(
    Map<String, Role> roles,
    Map<String, UserProfile> users,
  ) async {
    final staff = [
      for (final e in roles.entries)
        (uid: e.key, label: users[e.key]?.label ?? e.key, role: e.value),
    ]..sort((a, b) => a.label.compareTo(b.label));
    final result = await showDialog<({String name, String teacherId})>(
      context: context,
      builder: (_) => _ClassDialog(session: s, staff: staff),
    );
    if (result == null || !mounted) return;
    String? code;
    final ok = await runGuarded(context, () async {
      code = await s.admin.createClass(
        name: result.name,
        teacherId: result.teacherId,
      );
    });
    if (ok && mounted) {
      showSnack(context, '“${result.name}” açıldı. Katılma kodu: $code');
    }
  }

  Future<void> _rename(ClassRoom c) async {
    final controller = TextEditingController(text: c.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sınıfın adını değiştir'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(labelText: 'Sınıf adı'),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    await runGuarded(
      context,
      () => s.admin.renameClass(c.id, name),
      success: 'Sınıf adı güncellendi.',
    );
  }

  Future<void> _delete(ClassRoom c) async {
    final ok = await confirm(
      context,
      title: 'Sınıf silinsin mi?',
      message:
          '“${c.name}” silinecek ve ${c.id} kodu artık çalışmayacak. Öğrencilerin hesapları ve '
          'geçmiş sonuçları silinmez; öğrenciler yeni bir koda katılabilir.',
    );
    if (!ok || !mounted) return;
    await runGuarded(
      context,
      () => s.admin.deleteClass(c.id),
      success: 'Sınıf silindi.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, Role>>(
      stream: _roles,
      builder: (context, roleSnap) => StreamBuilder<List<UserProfile>>(
        stream: _users,
        builder: (context, userSnap) => StreamBuilder<List<ClassRoom>>(
          stream: _classes,
          builder: (context, snap) {
            final roles = roleSnap.data ?? const {};
            final users = {
              for (final u in userSnap.data ?? const <UserProfile>[]) u.uid: u,
            };
            final header = PageHeader(
              title: 'Sınıflar',
              subtitle: 'Öğrenciler, uygulamadaki Profil sekmesinden sınıf koduyla katılır.',
              actions: [
                FilledButton.icon(
                  onPressed: snap.hasData ? () => _create(roles, users) : null,
                  icon: const Icon(Icons.add),
                  label: const Text('Sınıf aç'),
                ),
              ],
            );
            if (!snap.hasData) {
              return PageBody(children: [header, asyncState(snap)]);
            }
            final classes = snap.data!;
            return PageBody(
              children: [
                header,
                if (classes.isEmpty)
                  const Card(
                    child: EmptyState(
                      icon: Icons.groups_outlined,
                      message: 'Henüz sınıf yok. Bir sınıf aç ve katılma kodunu öğrencilerinle paylaş.',
                    ),
                  )
                else
                  ResponsiveGrid(
                    minItemWidth: 300,
                    children: [
                      for (final c in classes)
                        _ClassCard(
                          key: ValueKey(c.id),
                          room: c,
                          session: s,
                          teacher:
                              c.teacherName ??
                              users[c.teacherId]?.label ??
                              (c.teacherId == s.uid
                                  ? s.email
                                  : 'Bilinmeyen öğretmen'),
                          onRename: () => _rename(c),
                          onDelete: () => _delete(c),
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ClassCard extends StatefulWidget {
  const _ClassCard({
    super.key,
    required this.room,
    required this.session,
    required this.teacher,
    required this.onRename,
    required this.onDelete,
  });

  final ClassRoom room;
  final AdminSession session;
  final String teacher;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  State<_ClassCard> createState() => _ClassCardState();
}

class _ClassCardState extends State<_ClassCard> {
  late final _students = widget.session.admin.watchClassStudents(
    widget.room.id,
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final room = widget.room;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    room.name,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Diğer',
                  onSelected: (v) =>
                      v == 'rename' ? widget.onRename() : widget.onDelete(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'rename',
                      child: Text('Adını değiştir'),
                    ),
                    PopupMenuItem(value: 'delete', child: Text('Sil')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            // Sınıfı açan öğretmen, kartın etiketinde.
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Chip(
                avatar: Icon(
                  Icons.person_outline,
                  size: 18,
                  color: scheme.onTertiaryContainer,
                ),
                label: Text(
                  room.teacherId == widget.session.uid
                      ? '${widget.teacher} (sen)'
                      : widget.teacher,
                ),
                labelStyle: TextStyle(color: scheme.onTertiaryContainer),
                backgroundColor: scheme.tertiaryContainer,
                side: BorderSide.none,
                visualDensity: VisualDensity.compact,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Katılma kodu',
              style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            Row(
              children: [
                SelectableText(
                  room.id,
                  style: text.headlineSmall?.copyWith(
                    fontFamily: 'monospace',
                    letterSpacing: 4,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
                IconButton(
                  tooltip: 'Kodu kopyala',
                  icon: const Icon(Icons.copy, size: 18),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: room.id));
                    if (context.mounted) {
                      showSnack(context, 'Kod kopyalandı: ${room.id}');
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            StreamBuilder<List<UserProfile>>(
              stream: _students,
              builder: (context, snap) => Row(
                children: [
                  Icon(
                    Icons.school_outlined,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    snap.hasData ? '${snap.data!.length} öğrenci' : '…',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClassDialog extends StatefulWidget {
  const _ClassDialog({required this.session, required this.staff});

  final AdminSession session;
  final List<({String uid, String label, Role role})> staff;

  @override
  State<_ClassDialog> createState() => _ClassDialogState();
}

class _ClassDialogState extends State<_ClassDialog> {
  final _name = TextEditingController();
  late String _teacher = widget.session.uid;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Sınıf aç'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              maxLength: 60,
              decoration: InputDecoration(
                labelText: 'Sınıf adı',
                hintText: 'ör. 5-A İngilizce',
                errorText: _error,
              ),
            ),
            if (widget.session.isAdmin && widget.staff.isNotEmpty) ...[
              const SizedBox(height: 8),
              DropdownMenu<String>(
                expandedInsets: EdgeInsets.zero,
                initialSelection: _teacher,
                label: const Text('Öğretmen'),
                onSelected: (v) =>
                    setState(() => _teacher = v ?? widget.session.uid),
                dropdownMenuEntries: [
                  for (final t in widget.staff)
                    DropdownMenuEntry(
                      value: t.uid,
                      label: t.uid == widget.session.uid
                          ? '${t.label} (sen)'
                          : '${t.label} · ${t.role.label}',
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () {
            if (_name.text.trim().isEmpty) {
              setState(() => _error = 'Sınıf adı gerekli.');
              return;
            }
            Navigator.pop(context, (
              name: _name.text.trim(),
              teacherId: _teacher,
            ));
          },
          child: const Text('Aç'),
        ),
      ],
    );
  }
}

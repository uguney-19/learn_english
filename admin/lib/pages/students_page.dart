import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../session.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/responsive_grid.dart';
import 'shell.dart';

/// Öğrencilerin özet tablosu ve öğrenci ayrıntısı.
class StudentsPage extends StatelessWidget {
  const StudentsPage({super.key, required this.session});

  final AdminSession session;

  @override
  Widget build(BuildContext context) {
    return ScopedBuilder(
      session: session,
      builder: (context, classes, scope, selector) {
        final header = PageHeader(
          title: 'Öğrenciler',
          subtitle:
              'Son 1000 quiz sonucuna göre özet. Ayrıntı için öğrenciye tıkla.',
          actions: [if (classes.isNotEmpty || session.isAdmin) selector],
        );
        if (!scope.ready) {
          return PageBody(
            children: [
              header,
              if (!session.isAdmin && classes.isEmpty)
                const Card(
                  child: EmptyState(
                    icon: Icons.groups_outlined,
                    message: 'Öğrencilerini görmek için önce Sınıflar sayfasından bir sınıf aç.',
                  ),
                )
              else
                const Center(child: CircularProgressIndicator()),
            ],
          );
        }
        return _StudentsBody(
          key: ValueKey(scope.classId),
          session: session,
          classId: scope.classId,
          classes: classes,
          header: header,
        );
      },
    );
  }
}

class _StudentRow {
  _StudentRow(this.profile, List<QuizResult> results)
    : quizCount = results.length,
      ratio = _ratio(results),
      last = results.isEmpty ? null : results.first.createdAt;

  final UserProfile profile;
  final int quizCount;
  final double? ratio;
  final DateTime? last;

  static double? _ratio(List<QuizResult> r) {
    final total = r.fold<int>(0, (s, x) => s + x.total);
    return total == 0 ? null : r.fold<int>(0, (s, x) => s + x.score) / total;
  }
}

class _StudentsBody extends StatefulWidget {
  const _StudentsBody({
    super.key,
    required this.session,
    required this.classId,
    required this.classes,
    required this.header,
  });

  final AdminSession session;
  final String? classId;
  final List<ClassRoom> classes;
  final Widget header;

  @override
  State<_StudentsBody> createState() => _StudentsBodyState();
}

class _StudentsBodyState extends State<_StudentsBody> {
  late final AdminSession s = widget.session;
  late final _students = widget.classId == null
      ? s.admin.watchAllUsers()
      : s.admin.watchClassStudents(widget.classId!);
  late final _results = s.admin.watchRecentResults(
    classId: widget.classId,
    limit: 1000,
  );
  late final Stream<Map<String, Role>> _roles = s.isAdmin
      ? s.admin.watchRoles()
      : Stream.value(const {});
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<UserProfile>>(
      stream: _students,
      builder: (context, studentSnap) => StreamBuilder<List<QuizResult>>(
        stream: _results,
        builder: (context, resultSnap) => StreamBuilder<Map<String, Role>>(
          stream: _roles,
          builder: (context, roleSnap) {
            final snaps = [studentSnap, resultSnap, roleSnap];
            final failed = snaps.where((x) => x.hasError).firstOrNull;
            if (failed != null || snaps.any((x) => !x.hasData)) {
              return PageBody(
                children: [widget.header, asyncState(failed ?? studentSnap)],
              );
            }
            final roles = roleSnap.data!;
            final byUid = <String, List<QuizResult>>{};
            for (final r in resultSnap.data!) {
              byUid.putIfAbsent(r.uid, () => []).add(r);
            }
            final q = _query.trim().toLowerCase();
            final rows = [
              for (final p in studentSnap.data!)
                if (!roles.containsKey(p.uid) &&
                    (q.isEmpty ||
                        p.label.toLowerCase().contains(q) ||
                        p.email.toLowerCase().contains(q)))
                  _StudentRow(p, byUid[p.uid] ?? const []),
            ];
            final classNames = {
              for (final c in widget.classes)
                c.id: classLabel(c, widget.classes),
            };

            return PageBody(
              children: [
                widget.header,
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: 300,
                            child: TextField(
                              decoration: const InputDecoration(
                                labelText: 'Ad ya da e-posta ara',
                                prefixIcon: Icon(Icons.search),
                              ),
                              onChanged: (v) => setState(() => _query = v),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (rows.isEmpty)
                          EmptyState(
                            icon: Icons.school_outlined,
                            message: widget.classId == null
                                ? 'Henüz öğrenci yok.'
                                : 'Bu sınıfta henüz öğrenci yok. Katılma kodu: ${widget.classId}',
                          )
                        else
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              showCheckboxColumn: false,
                              columnSpacing: 32,
                              columns: const [
                                DataColumn(label: Text('Öğrenci')),
                                DataColumn(label: Text('E-posta')),
                                DataColumn(label: Text('Sınıf')),
                                DataColumn(label: Text('Quiz'), numeric: true),
                                DataColumn(label: Text('Başarı')),
                                DataColumn(label: Text('Son quiz')),
                              ],
                              rows: [
                                for (final r in rows)
                                  DataRow(
                                    onSelectChanged: (_) =>
                                        _openDetail(r.profile),
                                    cells: [
                                      DataCell(
                                        Text(
                                          r.profile.displayName.isEmpty
                                              ? '—'
                                              : r.profile.displayName,
                                        ),
                                      ),
                                      DataCell(Text(r.profile.email)),
                                      DataCell(
                                        Text(
                                          classNames[r.profile.classId] ??
                                              (r.profile.classId ?? '—'),
                                        ),
                                      ),
                                      DataCell(Text('${r.quizCount}')),
                                      DataCell(
                                        r.ratio == null
                                            ? const Text('—')
                                            : RatioBadge(
                                                ratio: r.ratio!,
                                                color: ratioStatus(r.ratio!)
                                                    .color,
                                              ),
                                      ),
                                      DataCell(Text(formatDateTime(r.last))),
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
      ),
    );
  }

  void _openDetail(UserProfile p) {
    showDialog<void>(
      context: context,
      builder: (_) =>
          _StudentDetail(session: s, profile: p, classes: widget.classes),
    );
  }
}

class _StudentDetail extends StatefulWidget {
  const _StudentDetail({
    required this.session,
    required this.profile,
    required this.classes,
  });

  final AdminSession session;
  final UserProfile profile;
  final List<ClassRoom> classes;

  @override
  State<_StudentDetail> createState() => _StudentDetailState();
}

class _StudentDetailState extends State<_StudentDetail> {
  late final _results = widget.session.admin.watchStudentResults(
    widget.profile.uid,
    // Öğretmen yalnızca kendi sınıfındaki sonuçları okuyabilir.
    classId: widget.session.isAdmin ? null : widget.profile.classId,
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = widget.profile;

    return AlertDialog(
      title: Text(p.label),
      content: SizedBox(
        width: 640,
        child: StreamBuilder<List<QuizResult>>(
          stream: _results,
          builder: (context, snap) {
            if (!snap.hasData) return asyncState(snap);
            final results = snap.data!;
            final stats = DashboardStats.compute(
              results,
              now: DateTime.now(),
              dayCount: 3650,
              topMissed: 8,
            );
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(p.email, style: text.bodyMedium),
                  const SizedBox(height: 16),
                  if (widget.session.isAdmin)
                    Row(
                      children: [
                        const Text('Sınıf:'),
                        const SizedBox(width: 12),
                        DropdownMenu<String?>(
                          width: 240,
                          initialSelection: p.classId,
                          onSelected: (v) => runGuarded(
                            context,
                            () => widget.session.admin.moveStudent(p.uid, v),
                            success: 'Öğrencinin sınıfı güncellendi.',
                          ),
                          dropdownMenuEntries: [
                            const DropdownMenuEntry(
                              value: null,
                              label: 'Sınıfsız',
                            ),
                            for (final c in widget.classes)
                              DropdownMenuEntry(
                                value: c.id,
                                label: classLabel(c, widget.classes),
                              ),
                          ],
                        ),
                      ],
                    ),
                  const SizedBox(height: 16),
                  ResponsiveGrid(
                    minItemWidth: 160,
                    spacing: 12,
                    children: [
                      StatTile(
                        icon: Icons.task_alt,
                        label: 'Quiz',
                        value: '${results.length}',
                      ),
                      StatTile(
                        icon: Icons.insights,
                        label: 'Başarı',
                        value: percent(stats.averageRatio),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'En çok yanlış yaptığı kelimeler',
                    style: text.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  if (stats.missedWords.isEmpty)
                    const Text('Yanlış cevap yok.')
                  else
                    HorizontalBars(
                      valueSuffix: ' yanlış',
                      items: [
                        for (final m in stats.missedWords)
                          (label: m.english, value: m.count),
                      ],
                    ),
                  const SizedBox(height: 16),
                  Text('Son sonuçlar', style: text.titleSmall),
                  if (results.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('Henüz quiz çözmedi.'),
                    )
                  else
                    for (final r in results.take(15))
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: RatioBadge(
                          ratio: r.ratio,
                          color: ratioStatus(r.ratio).color,
                        ),
                        title: Text(
                          '${r.quizTitle ?? 'Rastgele quiz'} • ${r.score} / ${r.total}',
                        ),
                        subtitle: Text(
                          [
                            formatDateTime(r.createdAt),
                            if (r.wrongWords.isNotEmpty)
                              'Yanlış: ${r.wrongWords.join(', ')}',
                          ].join(' • '),
                        ),
                      ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Kapat'),
        ),
      ],
    );
  }
}

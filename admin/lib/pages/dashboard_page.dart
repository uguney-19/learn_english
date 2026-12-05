import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../session.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/responsive_grid.dart';
import 'shell.dart';

/// Genel bakış: sayılar, son 14 günün grafikleri, zor kelimeler, son sonuçlar.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.session, this.now});

  final AdminSession session;

  /// Testler için sabit "şimdi".
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    return ScopedBuilder(
      session: session,
      builder: (context, classes, scope, selector) {
        final header = PageHeader(
          title: 'Genel Bakış',
          subtitle: session.isAdmin
              ? 'Okulun son 14 günü'
              : 'Sınıfının son 14 günü',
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
                    message:
                        'Henüz sınıfın yok. Sınıflar sayfasından bir sınıf aç ve\n'
                        'katılma kodunu öğrencilerinle paylaş.',
                  ),
                )
              else
                const Center(child: CircularProgressIndicator()),
            ],
          );
        }
        return _DashboardBody(
          key: ValueKey(scope.classId),
          session: session,
          classId: scope.classId,
          header: header,
          now: now ?? DateTime.now(),
        );
      },
    );
  }
}

class _DashboardBody extends StatefulWidget {
  const _DashboardBody({
    super.key,
    required this.session,
    required this.classId,
    required this.header,
    required this.now,
  });

  final AdminSession session;
  final String? classId;
  final Widget header;
  final DateTime now;

  @override
  State<_DashboardBody> createState() => _DashboardBodyState();
}

class _DashboardBodyState extends State<_DashboardBody> {
  late final AdminSession s = widget.session;
  late final _words = s.content.watchWords();
  late final _quizzes = s.content.watchQuizzes();
  late final _results = s.admin.watchRecentResults(classId: widget.classId);
  late final _students = widget.classId == null
      ? s.admin.watchAllUsers()
      : s.admin.watchClassStudents(widget.classId!);
  late final Stream<Map<String, Role>> _roles = s.isAdmin
      ? s.admin.watchRoles()
      : Stream.value(const {});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Word>>(
      stream: _words,
      builder: (context, wordsSnap) => StreamBuilder<List<QuizDef>>(
        stream: _quizzes,
        builder: (context, quizSnap) => StreamBuilder<List<QuizResult>>(
          stream: _results,
          builder: (context, resultSnap) => StreamBuilder<List<UserProfile>>(
            stream: _students,
            builder: (context, studentSnap) => StreamBuilder<Map<String, Role>>(
              stream: _roles,
              builder: (context, roleSnap) {
                final snaps = [
                  wordsSnap,
                  quizSnap,
                  resultSnap,
                  studentSnap,
                  roleSnap,
                ];
                final failed = snaps.where((x) => x.hasError).firstOrNull;
                if (failed != null || snaps.any((x) => !x.hasData)) {
                  return PageBody(
                    children: [widget.header, asyncState(failed ?? wordsSnap)],
                  );
                }
                final roles = roleSnap.data!;
                final students = studentSnap.data!
                    .where((p) => !roles.containsKey(p.uid))
                    .toList();
                return _content(
                  context,
                  words: wordsSnap.data!,
                  quizzes: quizSnap.data!,
                  results: resultSnap.data!,
                  students: students,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context, {
    required List<Word> words,
    required List<QuizDef> quizzes,
    required List<QuizResult> results,
    required List<UserProfile> students,
  }) {
    final stats = DashboardStats.compute(results, now: widget.now);
    final names = {for (final p in students) p.uid: p.label};
    final published = quizzes.where((q) => q.published).length;
    final byLevel = wordsByLevel(words);

    return PageBody(
      children: [
        widget.header,
        ResponsiveGrid(
          minItemWidth: 200,
          children: [
            StatTile(
              icon: Icons.school_outlined,
              label: 'Öğrenciler',
              value: '${students.length}',
              caption: '${stats.activeStudents} öğrenci son 14 günde aktif',
            ),
            StatTile(
              icon: Icons.translate,
              label: 'Kelimeler',
              value: '${words.length}',
              caption:
                  '${words.map((w) => w.category).where((c) => c.isNotEmpty).toSet().length} kategori',
            ),
            StatTile(
              icon: Icons.quiz_outlined,
              label: 'Yayındaki quizler',
              value: '$published',
              caption: '${quizzes.length - published} taslak',
            ),
            StatTile(
              icon: Icons.task_alt,
              label: 'Çözülen quiz',
              value: '${stats.quizCount}',
              caption: 'son 14 gün',
            ),
            StatTile(
              icon: Icons.insights,
              label: 'Ortalama başarı',
              value: percent(stats.averageRatio),
              caption: 'son 14 gün, tüm sorular',
            ),
          ],
        ),
        const SizedBox(height: 16),
        ResponsiveGrid(
          minItemWidth: 420,
          children: [
            SectionCard(
              title: 'Günlük çözülen quiz',
              subtitle: 'Son 14 gün',
              child: DailyQuizChart(days: stats.days),
            ),
            SectionCard(
              title: 'Günlük ortalama başarı',
              subtitle:
                  'Doğru cevapların tüm sorulara oranı; boş günler atlanır',
              child: DailySuccessChart(days: stats.days),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ResponsiveGrid(
          minItemWidth: 420,
          children: [
            SectionCard(
              title: 'En çok yanlış yapılan kelimeler',
              subtitle: 'Son 14 gündeki yanlış cevap sayısı',
              child: stats.missedWords.isEmpty
                  ? const EmptyState(
                      icon: Icons.sentiment_satisfied_alt,
                      message: 'Henüz yanlış cevap yok.',
                    )
                  : HorizontalBars(
                      valueSuffix: ' yanlış',
                      items: [
                        for (final m in stats.missedWords)
                          (label: m.english, value: m.count),
                      ],
                    ),
            ),
            SectionCard(
              title: 'Seviyeye göre kelimeler',
              subtitle: '— seviyesi verilmemiş kelimeler',
              child: HorizontalBars(
                valueSuffix: ' kelime',
                items: [
                  for (final e in byLevel.entries)
                    (label: e.key, value: e.value),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Son quiz sonuçları',
          child: results.isEmpty
              ? const EmptyState(
                  icon: Icons.hourglass_empty,
                  message: 'Henüz quiz çözülmedi.',
                )
              : _RecentResultsTable(
                  results: results.take(10).toList(),
                  names: names,
                ),
        ),
      ],
    );
  }
}

class _RecentResultsTable extends StatelessWidget {
  const _RecentResultsTable({required this.results, required this.names});

  final List<QuizResult> results;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 32,
        columns: const [
          DataColumn(label: Text('Öğrenci')),
          DataColumn(label: Text('Quiz')),
          DataColumn(label: Text('Puan'), numeric: true),
          DataColumn(label: Text('Başarı')),
          DataColumn(label: Text('Tarih')),
        ],
        rows: [
          for (final r in results)
            DataRow(
              cells: [
                DataCell(Text(names[r.uid] ?? 'Bilinmeyen öğrenci')),
                DataCell(Text(r.quizTitle ?? 'Rastgele quiz')),
                DataCell(Text('${r.score} / ${r.total}')),
                DataCell(
                  RatioBadge(ratio: r.ratio, color: ratioStatus(r.ratio).color),
                ),
                DataCell(Text(formatDateTime(r.createdAt))),
              ],
            ),
        ],
      ),
    );
  }
}

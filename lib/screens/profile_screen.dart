import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Öğrencinin hesabı, sınıfı ve son quiz sonuçları.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.user,
    required this.auth,
    required this.account,
    required this.progress,
  });

  final AppUser user;
  final AuthService auth;
  final AccountRepository account;
  final ProgressRepository progress;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final Stream<List<QuizResult>> _results = widget.progress.watchResults(
    widget.user.uid,
  );
  late final Stream<UserProfile?> _profile = widget.account.watchProfile(
    widget.user.uid,
  );

  void _snack(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _editName(UserProfile profile) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial: profile.displayName),
    );
    if (name == null) return;
    try {
      await widget.account.setDisplayName(widget.user.uid, name);
    } catch (_) {
      _snack('Ad kaydedilemedi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profilim'),
        actions: [
          TextButton.icon(
            onPressed: widget.auth.signOut,
            icon: const Icon(Icons.logout),
            label: const Text('Çıkış yap'),
          ),
        ],
      ),
      body: StreamBuilder<UserProfile?>(
        stream: _profile,
        builder: (context, profileSnap) {
          final profile = profileSnap.data;
          return StreamBuilder<List<QuizResult>>(
            stream: _results,
            builder: (context, snapshot) {
              final results = snapshot.data ?? const <QuizResult>[];
              final name = profile?.label ?? widget.user.email ?? 'Öğrenci';
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  GradientBox(
                    gradient: AppColors.brand,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.violet,
                              child: Text(
                                name.isEmpty
                                    ? '?'
                                    : name.characters.first.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                name,
                                style: text.titleLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (profile != null)
                              IconButton(
                                tooltip: 'Adını düzenle',
                                color: Colors.white,
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _editName(profile),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          results.isEmpty
                              ? 'Henüz quiz çözülmedi'
                              : '${results.length} quiz • ortalama %${_average(results)}',
                          style: text.titleSmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.95),
                          ),
                        ),
                        if (results.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _Stat(
                                icon: Icons.quiz_rounded,
                                value: '${results.length}',
                                label: 'quiz',
                              ),
                              const SizedBox(width: 8),
                              _Stat(
                                icon: Icons.check_circle_rounded,
                                value:
                                    '${results.fold<int>(0, (s, r) => s + r.score)}',
                                label: 'doğru cevap',
                              ),
                              const SizedBox(width: 8),
                              _Stat(
                                icon: Icons.emoji_events_rounded,
                                value:
                                    '${results.where((r) => r.total > 0 && r.score == r.total).length}',
                                label: 'tam puan',
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (profile?.classId != null)
                    _ClassCard(
                      profile: profile!,
                      account: widget.account,
                      onMessage: _snack,
                    ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Icon(Icons.history_rounded, color: AppColors.pink),
                      const SizedBox(width: 8),
                      Text(
                        'Son quiz sonuçları',
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (snapshot.hasError)
                    const Text('Sonuçlar yüklenemedi.')
                  else if (!snapshot.hasData)
                    const Center(child: CircularProgressIndicator())
                  else if (results.isEmpty)
                    const Text('Quiz sekmesinden ilk quiz’ini çöz!')
                  else
                    for (final r in results) _ResultTile(result: r),
                ],
              );
            },
          );
        },
      ),
    );
  }

  static int _average(List<QuizResult> results) {
    final total = results.fold<int>(0, (s, r) => s + r.total);
    if (total == 0) return 0;
    final score = results.fold<int>(0, (s, r) => s + r.score);
    return (score * 100 / total).round();
  }
}

/// Başlıktaki küçük istatistik kutusu.
class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.white, size: 20),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 11),
          ),
        ],
      ),
    ),
  );
}

/// Öğrencinin sınıfı. Sınıf değiştirmek için ayrılır; uygulama kod ekranına döner.
class _ClassCard extends StatefulWidget {
  const _ClassCard({
    required this.profile,
    required this.account,
    required this.onMessage,
  });

  final UserProfile profile;
  final AccountRepository account;
  final ValueChanged<String> onMessage;

  @override
  State<_ClassCard> createState() => _ClassCardState();
}

class _ClassCardState extends State<_ClassCard> {
  late Future<ClassRoom?> _room = _load();

  Future<ClassRoom?> _load() =>
      widget.account.loadClass(widget.profile.classId!);

  @override
  void didUpdateWidget(_ClassCard old) {
    super.didUpdateWidget(old);
    if (old.profile.classId != widget.profile.classId) _room = _load();
  }

  Future<void> _change() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sınıf değiştirilsin mi?'),
        content: const Text(
          'Bu sınıftan ayrılırsın; yeni sınıfının kodunu girmen gerekir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sınıftan ayrıl'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.account.leaveClass(widget.profile.uid);
    } catch (_) {
      widget.onMessage('Sınıftan ayrılınamadı.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return GradientBox(
      gradient: AppColors.ocean,
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: FutureBuilder<ClassRoom?>(
        future: _room,
        builder: (context, snap) => Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.groups_rounded, color: Colors.white),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    snap.data?.label ?? 'Sınıf',
                    style: text.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Sınıf kodu: ${widget.profile.classId}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: _change,
              child: const Text('Sınıf değiştir'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.result});

  final QuizResult result;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.score(result.ratio);
    final text = Theme.of(context).textTheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        leading: CircleAvatar(
          backgroundColor: color,
          foregroundColor: Colors.white,
          child: Text(
            '${(result.ratio * 100).round()}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        title: Text(
          '${result.quizTitle ?? 'Rastgele quiz'} • ${result.score} / ${result.total} doğru',
          style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(_formatDate(result.createdAt)),
      ),
    );
  }

  static String _formatDate(DateTime? d) {
    if (d == null) return 'Kaydediliyor…';
    final l = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(l.day)}.${two(l.month)}.${l.year} ${two(l.hour)}:${two(l.minute)}';
  }
}

/// Ad düzenleme penceresi; metin denetleyicisini kendi yaşam döngüsünde yönetir.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Adın'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 60,
        decoration: const InputDecoration(hintText: 'Öğretmeninin göreceği ad'),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Kaydet'),
        ),
      ],
    );
  }
}

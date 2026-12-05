import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';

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
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: Text(
                        profile?.label ?? widget.user.email ?? 'Öğrenci',
                      ),
                      subtitle: Text(
                        results.isEmpty
                            ? 'Henüz quiz çözülmedi'
                            : '${results.length} quiz • ortalama %${_average(results)}',
                      ),
                      trailing: profile == null
                          ? null
                          : IconButton(
                              tooltip: 'Adını düzenle',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => _editName(profile),
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (profile != null)
                    _ClassCard(
                      profile: profile,
                      account: widget.account,
                      onMessage: _snack,
                    ),
                  const SizedBox(height: 16),
                  Text('Son quiz sonuçları', style: text.titleMedium),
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

/// Öğrencinin sınıfı: katılma kodu girme ya da sınıftan ayrılma.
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
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;
  Future<ClassRoom?>? _room;

  @override
  void initState() {
    super.initState();
    _loadRoom();
  }

  @override
  void didUpdateWidget(_ClassCard old) {
    super.didUpdateWidget(old);
    if (old.profile.classId != widget.profile.classId) _loadRoom();
  }

  void _loadRoom() {
    final id = widget.profile.classId;
    _room = id == null ? null : widget.account.loadClass(id);
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final room = await widget.account.joinClass(
        uid: widget.profile.uid,
        code: _code.text,
      );
      _code.clear();
      widget.onMessage('“${room.name}” sınıfına katıldın.');
    } on AppFailure catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Sınıfa katılınamadı. Tekrar dene.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    try {
      await widget.account.leaveClass(widget.profile.uid);
    } catch (_) {
      widget.onMessage('Sınıftan ayrılınamadı.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = _room;
    if (room != null) {
      return Card(
        child: FutureBuilder<ClassRoom?>(
          future: room,
          builder: (context, snap) => ListTile(
            leading: const CircleAvatar(child: Icon(Icons.groups_outlined)),
            title: Text(snap.data?.name ?? 'Sınıf'),
            subtitle: Text('Sınıf kodu: ${widget.profile.classId}'),
            trailing: TextButton(onPressed: _leave, child: const Text('Ayrıl')),
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Sınıfına katıl',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            const Text(
              'Öğretmeninin verdiği 6 haneli kodu yaz; sonuçlarını öğretmenin görebilir.',
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _code,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'Sınıf kodu',
                      border: const OutlineInputBorder(),
                      errorText: _error,
                    ),
                    onSubmitted: (_) => _join(),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: _busy ? null : _join,
                  child: const Text('Katıl'),
                ),
              ],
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
    final scheme = Theme.of(context).colorScheme;
    final color = result.ratio >= 0.7
        ? Colors.green.shade600
        : result.ratio >= 0.4
        ? Colors.orange.shade700
        : scheme.error;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color,
        foregroundColor: Colors.white,
        child: Text('${(result.ratio * 100).round()}'),
      ),
      title: Text(
        '${result.quizTitle ?? 'Rastgele quiz'} • ${result.score} / ${result.total} doğru',
      ),
      subtitle: Text(_formatDate(result.createdAt)),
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

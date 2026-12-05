import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../services/progress_repository.dart';

/// Öğrencinin hesabı ve son quiz sonuçları.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.user,
    required this.auth,
    required this.progress,
  });

  final AppUser user;
  final AuthService auth;
  final ProgressRepository progress;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final Stream<List<QuizResult>> _results = widget.progress.watchResults(
    widget.user.uid,
  );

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
      body: StreamBuilder<List<QuizResult>>(
        stream: _results,
        builder: (context, snapshot) {
          final results = snapshot.data ?? const <QuizResult>[];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(widget.user.email ?? 'Öğrenci'),
                  subtitle: Text(
                    results.isEmpty
                        ? 'Henüz quiz çözülmedi'
                        : '${results.length} quiz • ortalama %${_average(results)}',
                  ),
                ),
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

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.result});

  final QuizResult result;

  @override
  Widget build(BuildContext context) {
    final ratio = result.total == 0 ? 0.0 : result.score / result.total;
    final scheme = Theme.of(context).colorScheme;
    final color = ratio >= 0.7
        ? Colors.green.shade600
        : ratio >= 0.4
        ? Colors.orange.shade700
        : scheme.error;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color,
        foregroundColor: Colors.white,
        child: Text('${(ratio * 100).round()}'),
      ),
      title: Text('${result.score} / ${result.total} doğru'),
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

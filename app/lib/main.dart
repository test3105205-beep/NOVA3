import 'brain.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kAccent = Color(0xFFB36BFF);
const kBg = Color(0xFF05060F);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await Store.load();
  runApp(NovaApp(store: store));
}

// ---------------------------------------------------------------
// Speicher: Persönlichkeit, Einstellungen und Gedächtnis liegen
// getrennt voneinander (eigene Schlüssel).
// ---------------------------------------------------------------
class Store extends ChangeNotifier {
  Store(this._p) {
    persona = _readMap('persona', {
      'name': 'Nova',
      'voice': 'Verspielt',
      'playful': 0.7,
      'sarcasm': 0.4,
      'drama': 0.3,
      'teasing': 0.5,
    });
    settings = _readMap('settings', {'userName': ''});
    memories = _readList('memories');
    chat = _readList('chat');
    tasks = _readList('tasks');
  }

  final SharedPreferences _p;
  late Map<String, dynamic> persona;
  late Map<String, dynamic> settings;
  late List<Map<String, dynamic>> memories;
  late List<Map<String, dynamic>> chat;
  late List<Map<String, dynamic>> tasks;

  static Future<Store> load() async =>
      Store(await SharedPreferences.getInstance());

  Map<String, dynamic> _readMap(String k, Map<String, dynamic> def) {
    final s = _p.getString(k);
    if (s == null) return Map<String, dynamic>.from(def);
    return {...def, ...Map<String, dynamic>.from(jsonDecode(s) as Map)};
  }

  List<Map<String, dynamic>> _readList(String k) {
    final s = _p.getString(k);
    if (s == null) return [];
    return (jsonDecode(s) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  void _save(String k, Object v) {
    _p.setString(k, jsonEncode(v));
    notifyListeners();
  }

  String _id() => DateTime.now().microsecondsSinceEpoch.toString();
  int _now() => DateTime.now().millisecondsSinceEpoch;

  void savePersona() => _save('persona', persona);
  void saveSettings() => _save('settings', settings);

  void addMemory(String text) {
    memories.insert(0, {'id': _id(), 'text': text, 'ts': _now()});
    _save('memories', memories);
  }

  void editMemory(String id, String text) {
    final i = memories.indexWhere((m) => m['id'] == id);
    if (i >= 0) {
      memories[i]['text'] = text;
      _save('memories', memories);
    }
  }

  void deleteMemory(String id) {
    memories.removeWhere((m) => m['id'] == id);
    _save('memories', memories);
  }

  void clearMemories() {
    memories.clear();
    _save('memories', memories);
  }

  void addChat(String role, String text) {
    chat.add({'role': role, 'text': text, 'ts': _now()});
    _save('chat', chat);
  }

  void clearChat() {
    chat.clear();
    _save('chat', chat);
  }

  void addTask(String title) {
    tasks.insert(0, {'title': title, 'ts': _now()});
    _save('tasks', tasks);
  }

  void clearTasks() {
    tasks.clear();
    _save('tasks', tasks);
  }
}

String fmt(int ts) {
  final d = DateTime.fromMillisecondsSinceEpoch(ts);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}. ${two(d.hour)}:${two(d.minute)}';
}

Future<String?> askText(BuildContext c, String title, {String initial = ''}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: ctrl, autofocus: true, maxLines: null),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Abbrechen')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('OK')),
      ],
    ),
  );
}

Future<bool> confirm(BuildContext c, String question) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(question),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Löschen')),
      ],
    ),
  );
  return r ?? false;
}

// ---------------------------------------------------------------
// App
// ---------------------------------------------------------------
class NovaApp extends StatelessWidget {
  const NovaApp({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nova',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: kBg,
        colorScheme: const ColorScheme.dark(primary: kAccent),
        navigationBarTheme:
            const NavigationBarThemeData(backgroundColor: Color(0xFF0B0D1C)),
        appBarTheme: const AppBarTheme(backgroundColor: kBg, elevation: 0),
      ),
      home: Shell(store: store),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.store});
  final Store store;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    return Scaffold(
      body: IndexedStack(
        index: _i,
        children: [
          NovaScreen(store: s),
          MemoryScreen(store: s),
          TasksScreen(store: s),
          SettingsScreen(store: s),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.blur_on), label: 'Nova'),
          NavigationDestination(
              icon: Icon(Icons.psychology), label: 'Gedächtnis'),
          NavigationDestination(icon: Icon(Icons.checklist), label: 'Aufgaben'),
          NavigationDestination(icon: Icon(Icons.tune), label: 'Einstellungen'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------
// Nova-Bildschirm (Kern + Chat)
// ---------------------------------------------------------------
enum NovaState { idle, listening, speaking }

class NovaScreen extends StatefulWidget {
  const NovaScreen({super.key, required this.store});
  final Store store;

  @override
  State<NovaScreen> createState() => _NovaScreenState();
}

class _NovaScreenState extends State<NovaScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  final TextEditingController _input = TextEditingController();
  NovaState _state = NovaState.idle;

  Store get store => widget.store;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _input.dispose();
    super.dispose();
  }

  String get _label => switch (_state) {
        NovaState.idle => 'Bereit',
        NovaState.listening => 'Ich höre zu …',
        NovaState.speaking => 'Spricht …',
      };

  void _toggleMic() {
    setState(() {
      _state = _state == NovaState.listening
          ? NovaState.idle
          : NovaState.listening;
    });
  }

  void _stop() => setState(() => _state = NovaState.idle);

    Future<void> _sendBrain() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    store.addChat('user', text);

    if (text.toLowerCase().startsWith('merk dir ')) {
      final m = text.substring(9).trim();
      store.addMemory(m);
      store.addTask('Erinnerung gespeichert: $m');
    }

    setState(() => _state = NovaState.speaking);
    final reply = await askNova(
      url: (store.settings['serverUrl'] as String?) ?? '',
      token: (store.settings['token'] as String?) ?? '',
      chat: store.chat,
      persona: store.persona,
      memories: store.memories,
      userName: (store.settings['userName'] as String?) ?? '',
    );
    if (!mounted) return;
    store.addChat('nova', reply);
    setState(() => _state = NovaState.idle);
    }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    store.addChat('user', text);

    String reply;
    if (text.toLowerCase().startsWith('merk dir ')) {
      final m = text.substring(9).trim();
      store.addMemory(m);
      store.addTask('Erinnerung gespeichert: $m');
      reply = 'Gespeichert: "$m"';
    } else {
      reply = 'Mein Gehirn ist noch nicht angeschlossen (Phase 4). '
          'Aber sag mal "merk dir …", das kann ich schon!';
    }

    setState(() => _state = NovaState.speaking);
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      store.addChat('nova', reply);
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() => _state = NovaState.idle);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          return LayoutBuilder(builder: (context, c) {
            final showCore = c.maxHeight > 520;
            final msgs = store.chat.reversed.toList();
            final micActive = _state == NovaState.listening;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
                  child: Row(
                    children: [
                      Text(
                        (store.persona['name'] as String).toUpperCase(),
                        style:
                            const TextStyle(letterSpacing: 6, fontSize: 18),
                      ),
                      const Spacer(),
                      if (micActive)
                        const Row(children: [
                          Icon(Icons.fiber_manual_record,
                              color: Colors.redAccent, size: 14),
                          SizedBox(width: 6),
                          Text('Mikrofon aktiv'),
                        ]),
                      IconButton(
                        tooltip: 'Stopp',
                        icon: const Icon(Icons.stop_circle_outlined),
                        onPressed: _stop,
                      ),
                    ],
                  ),
                ),
                if (showCore)
                  SizedBox(
                    height: 200,
                    child: Center(
                      child: AnimatedBuilder(
                        animation: _ctrl,
                        builder: (_, __) => CustomPaint(
                          size: const Size(200, 200),
                          painter: CorePainter(_ctrl.value, _state),
                        ),
                      ),
                    ),
                  ),
                if (showCore) Text(_label),
                Expanded(
                  child: msgs.isEmpty
                      ? const Center(
                          child: Text(
                            'Schreib mir etwas oder sag "merk dir …"',
                            style: TextStyle(color: Colors.white54),
                          ),
                        )
                      : ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          itemCount: msgs.length,
                          itemBuilder: (_, i) {
                            final m = msgs[i];
                            final isUser = m['role'] == 'user';
                            return Align(
                              alignment: isUser
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                margin:
                                    const EdgeInsets.symmetric(vertical: 4),
                                padding: const EdgeInsets.all(12),
                                constraints:
                                    const BoxConstraints(maxWidth: 300),
                                decoration: BoxDecoration(
                                  color: isUser
                                      ? kAccent.withValues(alpha: 0.3)
                                      : Colors.white10,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(m['text'] as String),
                              ),
                            );
                          },
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: _toggleMic,
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: micActive
                                ? Colors.redAccent
                                : kAccent.withValues(alpha: 0.25),
                            border: Border.all(color: kAccent),
                          ),
                          child: Icon(micActive ? Icons.stop : Icons.mic),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _input,
                          onSubmitted: (_) => _send(),
                          decoration: InputDecoration(
                            hintText: 'Nachricht …',
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.send),
                        onPressed: _send,
                      ),
                    ],
                  ),
                ),
              ],
            );
          });
        },
      ),
    );
  }
}

// ---------------------------------------------------------------
// Gedächtnis
// ---------------------------------------------------------------
class MemoryScreen extends StatelessWidget {
  const MemoryScreen({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final items = store.memories;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Gedächtnis'),
            actions: [
              IconButton(
                tooltip: 'Alles löschen',
                icon: const Icon(Icons.delete_sweep),
                onPressed: items.isEmpty
                    ? null
                    : () async {
                        if (await confirm(
                            context, 'Gesamtes Gedächtnis löschen?')) {
                          store.clearMemories();
                        }
                      },
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () async {
              final t = await askText(context, 'Neue Erinnerung');
              if (t != null && t.isNotEmpty) store.addMemory(t);
            },
            child: const Icon(Icons.add),
          ),
          body: items.isEmpty
              ? const Center(
                  child: Text('Noch keine Erinnerungen.',
                      style: TextStyle(color: Colors.white54)),
                )
              : ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final m = items[i];
                    return ListTile(
                      title: Text(m['text'] as String),
                      subtitle: Text(fmt(m['ts'] as int)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () async {
                              final t = await askText(
                                  context, 'Erinnerung bearbeiten',
                                  initial: m['text'] as String);
                              if (t != null && t.isNotEmpty) {
                                store.editMemory(m['id'] as String, t);
                              }
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () =>
                                store.deleteMemory(m['id'] as String),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------
// Aufgaben
// ---------------------------------------------------------------
class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final items = store.tasks;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Aufgaben'),
            actions: [
              IconButton(
                tooltip: 'Liste leeren',
                icon: const Icon(Icons.delete_sweep),
                onPressed: items.isEmpty
                    ? null
                    : () async {
                        if (await confirm(context, 'Aufgabenliste leeren?')) {
                          store.clearTasks();
                        }
                      },
              ),
            ],
          ),
          body: items.isEmpty
              ? const Center(
                  child: Text('Noch keine Aufgaben ausgeführt.',
                      style: TextStyle(color: Colors.white54)),
                )
              : ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (_, i) => ListTile(
                    leading:
                        const Icon(Icons.check_circle, color: Colors.green),
                    title: Text(items[i]['title'] as String),
                    subtitle: Text(fmt(items[i]['ts'] as int)),
                  ),
                ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------
// Einstellungen
// ---------------------------------------------------------------
const kVoices = ['Sanft', 'Verspielt', 'Ruhig', 'Energisch'];

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final p = store.persona;

        Widget slider(String label, String key) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(label),
                ),
                Slider(
                  value: (p[key] as num).toDouble(),
                  onChanged: (v) {
                    p[key] = v;
                    store.savePersona();
                  },
                ),
              ],
            );

        final voice = kVoices.contains(p['voice']) ? p['voice'] as String : kVoices[1];

        return Scaffold(
          appBar: AppBar(title: const Text('Einstellungen')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Persönlichkeit',
                  style: TextStyle(fontSize: 18, color: kAccent)),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: p['name'] as String,
                decoration: const InputDecoration(
                    labelText: 'Name der KI', border: OutlineInputBorder()),
                onChanged: (v) {
                  p['name'] = v.trim().isEmpty ? 'Nova' : v.trim();
                  store.savePersona();
                },
              ),
              slider('Verspieltheit', 'playful'),
              slider('Sarkasmus', 'sarcasm'),
              slider('Dramatik', 'drama'),
              slider('Neckerei', 'teasing'),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Icon(Icons.lock, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Feste Sicherheitsregel: Die Rolle bleibt Fiktion. '
                          'Keine Manipulation, Drohungen, Kontrolle oder '
                          'Isolation von anderen Menschen.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text('Stimme',
                  style: TextStyle(fontSize: 18, color: kAccent)),
              const SizedBox(height: 8),
              DropdownButton<String>(
                value: voice,
                isExpanded: true,
                items: kVoices
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  p['voice'] = v;
                  store.savePersona();
                },
              ),
              const Text(
                'Die echte Stimme folgt in Phase 5.',
                style: TextStyle(color: Colors.white54),
              ),
              const SizedBox(height: 24),
              const Text('Über dich',
                  style: TextStyle(fontSize: 18, color: kAccent)),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: store.settings['userName'] as String,
                decoration: const InputDecoration(
                    labelText: 'Dein Name', border: OutlineInputBorder()),
                onChanged: (v) {
                  store.settings['userName'] = v.trim();
                  store.saveSettings();
                },
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                icon: const Icon(Icons.delete_outline),
                label: const Text('Chat-Verlauf löschen'),
                onPressed: () async {
                  if (await confirm(context, 'Chat-Verlauf löschen?')) {
                    store.clearChat();
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
// ---------------------------------------------------------------
// Animierter KI-Kern
// ---------------------------------------------------------------
class CorePainter extends CustomPainter {
  CorePainter(this.t, this.state);
  final double t;
  final NovaState state;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final amp = switch (state) {
      NovaState.idle => 0.04,
      NovaState.listening => 0.10,
      NovaState.speaking => 0.16,
    };
    final pulse = 1 + amp * math.sin(t * 2 * math.pi * 2);
    final r = size.width * 0.28 * pulse;

    canvas.drawCircle(
      c,
      r * 1.7,
      Paint()
        ..shader = RadialGradient(colors: [
          kAccent.withValues(alpha: 0.35),
          Colors.transparent,
        ]).createShader(Rect.fromCircle(center: c, radius: r * 1.7)),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFF7ACB), Color(0xFF6B3BFF)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = kAccent.withValues(alpha: 0.7);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(t * 2 * math.pi);
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: r * 1.4),
      0,
      math.pi * 1.4,
      false,
      ring,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(CorePainter old) => true;
}

import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() => runApp(const NovaApp());

class NovaApp extends StatelessWidget {
  const NovaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nova',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF05060F),
        colorScheme: const ColorScheme.dark(primary: Color(0xFFB36BFF)),
      ),
      home: const HomeScreen(),
    );
  }
}

enum NovaState { idle, listening, speaking }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  NovaState _state = NovaState.idle;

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
    super.dispose();
  }

  String get _label => switch (_state) {
        NovaState.idle => 'Bereit',
        NovaState.listening => 'Ich höre zu …',
        NovaState.speaking => 'Nova spricht …',
      };

  void _toggleMic() {
    setState(() {
      _state = _state == NovaState.listening
          ? NovaState.idle
          : NovaState.listening;
    });
  }

  @override
  Widget build(BuildContext context) {
    final micActive = _state == NovaState.listening;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Text('NOVA',
                      style: TextStyle(letterSpacing: 6, fontSize: 18)),
                  const Spacer(),
                  if (micActive)
                    const Row(children: [
                      Icon(Icons.fiber_manual_record,
                          color: Colors.redAccent, size: 14),
                      SizedBox(width: 6),
                      Text('Mikrofon aktiv'),
                    ]),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: AnimatedBuilder(
                  animation: _ctrl,
                  builder: (_, __) => CustomPaint(
                    size: const Size(260, 260),
                    painter: CorePainter(_ctrl.value, _state),
                  ),
                ),
              ),
            ),
            Text(_label, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 24),
            GestureDetector(
              onTap: _toggleMic,
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: micActive
                      ? Colors.redAccent
                      : const Color(0xFFB36BFF).withValues(alpha: 0.25),
                  border: Border.all(color: const Color(0xFFB36BFF)),
                ),
                child: Icon(micActive ? Icons.stop : Icons.mic, size: 34),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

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
      r * 1.9,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFB36BFF).withValues(alpha: 0.35),
          Colors.transparent,
        ]).createShader(Rect.fromCircle(center: c, radius: r * 1.9)),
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
      ..color = const Color(0xFFB36BFF).withValues(alpha: 0.7);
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

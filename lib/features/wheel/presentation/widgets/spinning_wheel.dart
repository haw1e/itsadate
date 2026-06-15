import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/wheel_option.dart';
import '../../providers/wheel_provider.dart';

class SpinningWheel extends StatefulWidget {
  final WheelConfig config;
  final VoidCallback? onFinished;

  const SpinningWheel({
    super.key,
    required this.config,
    this.onFinished,
  });

  @override
  State<SpinningWheel> createState() => _SpinningWheelState();
}

class _SpinningWheelState extends State<SpinningWheel> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  double _rotationAngle = 0;
  bool _isSpinning = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );

    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutQuart,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _spin(WidgetRef ref) {
    if (_isSpinning) return;

    final winnerIndex = ref.read(wheelActionsProvider).pickWinnerIndex(widget.config);
    if (winnerIndex == -1) return;

    setState(() => _isSpinning = true);

    // Calculate the angle for the winner
    final options = widget.config.options;
    final totalWeight = options.fold<double>(0, (sum, item) => sum + item.weight);
    
    double startAngleOfWinner = 0;
    for (int i = 0; i < winnerIndex; i++) {
      startAngleOfWinner += (options[i].weight / totalWeight) * 2 * pi;
    }
    double sweepAngleOfWinner = (options[winnerIndex].weight / totalWeight) * 2 * pi;
    
    // Middle of the winning segment
    final centerOfWinnerAngle = startAngleOfWinner + (sweepAngleOfWinner / 2);

    // Pointer is at the top (270 degrees or 3*pi/2).
    // The wheel segments are drawn starting from 0 (3 o'clock) clockwise.
    // To align centerOfWinnerAngle with the pointer (3*pi/2):
    // Rotation required = (3*pi/2) - centerOfWinnerAngle
    
    const fullTurns = 6;
    final targetRotation = (3 * pi / 2) - centerOfWinnerAngle + (2 * pi * fullTurns);
    
    _controller.reset();
    _animation = Tween<double>(begin: _rotationAngle % (2 * pi), end: targetRotation).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutQuart),
    )..addListener(() {
        setState(() {
          _rotationAngle = _animation.value;
        });
      });

    _controller.forward().then((_) {
      setState(() => _isSpinning = false);
      _showWinnerDialog(options[winnerIndex]);
      if (widget.onFinished != null) widget.onFinished!();
    });
  }

  void _showWinnerDialog(WheelOption winner) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¡Tenemos un ganador! 🏆'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: winner.color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10)],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              winner.label,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('¡Genial!'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        return Column(
          children: [
            Text(
              widget.config.title,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.pink),
            ),
            const SizedBox(height: 20),
            Stack(
              alignment: Alignment.center,
              children: [
                GestureDetector(
                  onTap: () => _spin(ref),
                  child: Transform.rotate(
                    angle: _rotationAngle,
                    child: CustomPaint(
                      size: const Size(300, 300),
                      painter: WheelPainter(options: widget.config.options),
                    ),
                  ),
                ),
                // Pointer
                Positioned(
                  top: -10,
                  child: Icon(Icons.arrow_drop_down, size: 50, color: Colors.pink.shade800),
                ),
                // Center Hub
                Container(
                  width: 50,
                  height: 50,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 5)],
                  ),
                  child: Center(
                    child: Icon(_isSpinning ? Icons.sync : Icons.play_arrow, color: Colors.pink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _isSpinning ? null : () => _spin(ref),
              icon: const Icon(Icons.refresh),
              label: const Text('¡Girar la ruleta!'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.pink,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        );
      },
    );
  }
}

class WheelPainter extends CustomPainter {
  final List<WheelOption> options;

  WheelPainter({required this.options});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: radius);

    final totalWeight = options.fold<double>(0, (sum, item) => sum + item.weight);
    double startAngle = 0;

    for (final option in options) {
      final sweepAngle = (option.weight / totalWeight) * 2 * pi;
      final paint = Paint()
        ..color = option.color
        ..style = PaintingStyle.fill;

      canvas.drawArc(rect, startAngle, sweepAngle, true, paint);

      // Draw text
      _drawText(canvas, center, radius, startAngle, sweepAngle, option.label);

      startAngle += sweepAngle;
    }

    // Draw border
    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas.drawCircle(center, radius, borderPaint);
  }

  void _drawText(Canvas canvas, Offset center, double radius, double startAngle, double sweepAngle, String text) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );

    textPainter.layout();

    final angle = startAngle + sweepAngle / 2;
    final x = center.dx + (radius * 0.7) * cos(angle);
    final y = center.dy + (radius * 0.7) * sin(angle);

    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(angle);
    textPainter.paint(canvas, Offset(-textPainter.width / 2, -textPainter.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

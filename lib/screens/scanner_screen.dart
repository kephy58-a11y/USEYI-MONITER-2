import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../models/student.dart';
import '../services/attendance_service.dart';
import '../theme/app_colors.dart';
import 'student_profile_screen.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});
  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> with WidgetsBindingObserver {
  late final MobileScannerController controller;
  bool locked = false;
  bool torchOn = false;
  String message = 'Point the camera at a student QR code';
  Student? lastStudent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    controller = MobileScannerController(detectionSpeed: DetectionSpeed.normal, detectionTimeoutMs: 700, autoStart: false);
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) controller.start(); });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) controller.start();
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) controller.stop();
  }

  @override
  void dispose() { WidgetsBinding.instance.removeObserver(this); controller.dispose(); super.dispose(); }

  Future<void> toggleTorch() async {
    try { await controller.toggleTorch(); if (mounted) setState(() => torchOn = !torchOn); }
    catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Flashlight is not available on this device.'))); }
  }

  Future<void> handleCode(String raw) async {
    if (locked || raw.trim().isEmpty) return;
    setState(() => locked = true);
    final id = raw.trim();
    try {
      final student = AttendanceService.findStudent(id);
      if (student == null || !student.active) {
        HapticFeedback.heavyImpact();
        if (mounted) setState(() { lastStudent = null; message = student == null ? 'Student ID $id was not found' : 'This student is inactive'; });
        await Future.delayed(const Duration(milliseconds: 1800));
      } else {
        final added = await AttendanceService.markPresent(student.id);
        if (added) HapticFeedback.mediumImpact(); else HapticFeedback.selectionClick();
        if (mounted) setState(() { lastStudent = student; message = added ? 'Attendance recorded' : 'Already marked present today'; });
        if (mounted) {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => StudentProfileScreen(studentId: student.id)));
        }
        await Future.delayed(const Duration(milliseconds: 400));
      }
    } catch (_) {
      if (mounted) setState(() { lastStudent = null; message = 'Could not save attendance. Please try again.'; });
      await Future.delayed(const Duration(milliseconds: 1800));
    }
    if (mounted) setState(() { locked = false; message = 'Ready for the next student'; });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text(
          'Scan Student',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: 'Flashlight',
            icon: Icon(
              torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
            ),
            onPressed: toggleTorch,
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: MobileScanner(
              controller: controller,
              onDetect: (capture) {
                if (locked) return;
                for (final barcode in capture.barcodes) {
                  final value = barcode.rawValue;
                  if (value != null && value.trim().isNotEmpty) {
                    handleCode(value);
                    break;
                  }
                }
              },
              errorBuilder: (context, error) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.no_photography_rounded,
                          color: Colors.white,
                          size: 60,
                        ),
                        const SizedBox(height: 15),
                        const Text(
                          'Camera could not be started',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Allow camera permission for USYEI Monitor and try again.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: () => controller.start(),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Center(
            child: SizedBox(
              width: 285,
              height: 285,
              child: CustomPaint(painter: _ScannerCornersPainter()),
            ),
          ),
          Positioned(
            top: 25,
            left: 20,
            right: 20,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: .55),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Text(
                  'Align the QR code inside the frame',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 22,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .78),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                children: [
                  Icon(
                    lastStudent != null && message == 'Attendance recorded'
                        ? Icons.check_circle_rounded
                        : Icons.qr_code_scanner_rounded,
                    color: lastStudent != null ? AppColors.present : Colors.white,
                    size: 34,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (lastStudent != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${lastStudent!.name} • ${lastStudent!.id}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

}

class _ScannerCornersPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = AppColors.upshiftOrange..strokeWidth = 5..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
    const l = 45.0;
    final r = size.width;
    final b = size.height;
    final paths = [
      [Offset(0, l), Offset(0, 0), Offset(l, 0)], [Offset(r-l, 0), Offset(r, 0), Offset(r, l)],
      [Offset(0, b-l), Offset(0, b), Offset(l, b)], [Offset(r-l, b), Offset(r, b), Offset(r, b-l)],
    ];
    for (final points in paths) { final path = Path()..moveTo(points[0].dx, points[0].dy)..lineTo(points[1].dx, points[1].dy)..lineTo(points[2].dx, points[2].dy); canvas.drawPath(path, p); }
  }
  @override bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

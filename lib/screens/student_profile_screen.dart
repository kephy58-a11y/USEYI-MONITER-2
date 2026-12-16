import 'package:flutter/material.dart';
import 'dart:io';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:intl/intl.dart';

import '../models/student.dart';
import '../services/attendance_service.dart';
import '../theme/app_colors.dart';

class StudentProfileScreen extends StatelessWidget {
  final String studentId;
  const StudentProfileScreen({super.key, required this.studentId});

  @override
  Widget build(BuildContext context) {
    final student = AttendanceService.findStudent(studentId);
    if (student == null) {
      return Scaffold(appBar: AppBar(title: const Text('Student')), body: const Center(child: Text('Student not found.')));
    }
    final allDays = <Map<String, dynamic>>[];
    final now = DateTime.now();
    for (var i = 0; i < 30; i++) {
      final d = now.subtract(Duration(days: i));
      final rows = AttendanceService.attendanceForDay(d);
      if (rows.any((r) => '${r['studentId']}' == student.id)) allDays.add(rows.firstWhere((r) => '${r['studentId']}' == student.id));
    }
    final rate = 30 == 0 ? 0 : (allDays.length / 30 * 100).round();

    return Scaffold(
      appBar: AppBar(title: const Text('Student Profile'), actions: [IconButton(onPressed: () => _showQr(context, student), icon: const Icon(Icons.qr_code_2_rounded))]),
      body: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 30), children: [
        Card(child: Padding(padding: const EdgeInsets.all(20), child: Row(children: [
          CircleAvatar(radius: 42, backgroundColor: AppColors.upshiftBlue,
            backgroundImage: student.photoPath.isNotEmpty && File(student.photoPath).existsSync() ? FileImage(File(student.photoPath)) : null,
            child: student.photoPath.isEmpty || !File(student.photoPath).existsSync() ? Text(_initials(student.name), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)) : null),
          const SizedBox(width: 15),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(student.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)), const SizedBox(height: 3), Text('ID: ${student.id}', style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)), const SizedBox(height: 9), _Chip(student.active ? 'Active' : 'Inactive', student.active ? AppColors.present : AppColors.absent, student.active ? AppColors.presentSoft : AppColors.absentSoft)])),
        ]))),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Student information', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 14),
          _InfoRow(Icons.business_rounded, 'Organization', student.organization.isEmpty ? AttendanceService.organization() : student.organization),
          _InfoRow(Icons.wc_rounded, 'Sex', student.sex.isEmpty ? 'Not recorded' : (student.sex == 'M' ? 'Male' : 'Female')),
          _InfoRow(Icons.cake_rounded, 'Age', student.age == null ? 'Not recorded' : '${student.age}'),
          if (student.dateOfBirth.isNotEmpty) _InfoRow(Icons.calendar_today_rounded, 'Date of birth', student.dateOfBirth),
          _InfoRow(Icons.school_rounded, 'Program', student.program.isEmpty ? 'Not specified' : student.program),
          _InfoRow(Icons.calendar_today_rounded, 'Cohort / Year', student.cohort.isEmpty ? 'Not specified' : student.cohort),
          if (student.phone.isNotEmpty) _InfoRow(Icons.phone_rounded, 'Phone', student.phone),
        ]))),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Attendance summary', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _Metric('Present', '${allDays.length}', AppColors.present)),
            const SizedBox(width: 8),
            Expanded(child: _Metric('Last 30 days', '$rate%', AppColors.upshiftBlue)),
          ]),
          if (allDays.isNotEmpty) ...[
            const SizedBox(height: 15),
            Text('Last recorded: ${DateFormat('d MMM, hh:mm a').format(DateTime.tryParse('${allDays.first['timestamp']}')?.toLocal() ?? DateTime.now())}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ],
        ]))),
        const SizedBox(height: 14),
        FilledButton.icon(onPressed: () => _showQr(context, student), icon: const Icon(Icons.qr_code_2_rounded), label: const Text('Show student QR')),
      ]),
    );
  }

  static String _initials(String name) { final p = name.trim().split(RegExp(r'\s+')); return p.length > 1 ? '${p.first[0]}${p.last[0]}'.toUpperCase() : (p.isEmpty ? '?' : p.first[0].toUpperCase()); }
  void _showQr(BuildContext context, Student student) { showDialog(context: context, builder: (_) => AlertDialog(title: Text(student.name), content: Column(mainAxisSize: MainAxisSize.min, children: [QrImageView(data: student.id, size: 230), const SizedBox(height: 8), Text(student.id, style: const TextStyle(fontWeight: FontWeight.w800))]), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))])); }
}

class _InfoRow extends StatelessWidget { final IconData icon; final String title, value; const _InfoRow(this.icon, this.title, this.value); @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 13), child: Row(children: [Icon(icon, color: AppColors.upshiftBlue, size: 20), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(color: AppColors.muted, fontSize: 11)), const SizedBox(height: 2), Text(value, style: const TextStyle(fontWeight: FontWeight.w700))]))])); }
class _Metric extends StatelessWidget { final String label, value; final Color color; const _Metric(this.label, this.value, this.color); @override Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: color.withValues(alpha: .07), borderRadius: BorderRadius.circular(16)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color)), const SizedBox(height: 4), Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 11, fontWeight: FontWeight.w700))])); }
class _Chip extends StatelessWidget { final String label; final Color color, soft; const _Chip(this.label, this.color, this.soft); @override Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(30)), child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900))); }

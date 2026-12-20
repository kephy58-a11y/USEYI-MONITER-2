import 'dart:convert';

import 'package:flutter/material.dart';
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
    final rate = (allDays.length / 30 * 100).round();
    final dob = DateTime.tryParse(student.dateOfBirth);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Student Profile'), actions: [IconButton(onPressed: () => _showQr(context, student), icon: const Icon(Icons.qr_code_2_rounded))]),
      body: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 30), children: [
        Card(child: Padding(padding: const EdgeInsets.all(20), child: Row(children: [
          CircleAvatar(radius: 48, backgroundColor: AppColors.upshiftBlueSoft,
            backgroundImage: student.photoBase64.isEmpty ? null : MemoryImage(base64Decode(student.photoBase64)),
            child: student.photoBase64.isEmpty ? Text(_initials(student.name), style: TextStyle(color: AppColors.upshiftBlue, fontSize: 24, fontWeight: FontWeight.w900)) : null),
          const SizedBox(width: 15),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(student.name, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 3), Text('ID: ${student.id}', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
            const SizedBox(height: 9), _Chip(student.active ? 'Active' : 'Inactive', student.active ? AppColors.present : AppColors.absent, student.active ? AppColors.presentSoft : AppColors.absentSoft),
          ])),
        ]))),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Student information', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 14),
          _InfoRow(Icons.school_rounded, 'Program', student.program.isEmpty ? 'Not specified' : student.program),
          _InfoRow(Icons.calendar_today_rounded, 'Cohort / Year', student.cohort.isEmpty ? 'Not specified' : student.cohort),
          _InfoRow(Icons.wc_rounded, 'Sex', student.sex.isEmpty ? 'Not specified' : (student.sex == 'F' ? 'Female' : 'Male')),
          _InfoRow(Icons.cake_outlined, 'Age', student.age == null ? 'Not specified' : '${student.age} years'),
          _InfoRow(Icons.event_rounded, 'Date of birth', dob == null ? 'Not specified' : DateFormat('d MMMM yyyy').format(dob)),
          if (student.phone.isNotEmpty) _InfoRow(Icons.phone_rounded, 'Phone', student.phone),
        ]))),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Attendance summary', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 14),
          Row(children: [Expanded(child: _Metric('Present', '${allDays.length}', AppColors.present)), const SizedBox(width: 8), Expanded(child: _Metric('Last 30 days', '$rate%', AppColors.upshiftBlue))]),
          if (allDays.isNotEmpty) ...[const SizedBox(height: 15), Text('Last recorded: ${DateFormat('d MMM, hh:mm a').format(DateTime.tryParse('${allDays.first['timestamp']}')?.toLocal() ?? DateTime.now())}', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))],
        ]))),
        const SizedBox(height: 14),
        FilledButton.icon(onPressed: () => _showQr(context, student), icon: const Icon(Icons.qr_code_2_rounded), label: const Text('Show student QR')),
      ]),
    );
  }

  static String _initials(String name) { final p = name.trim().split(RegExp(r'\s+')); return p.length > 1 ? '${p.first[0]}${p.last[0]}'.toUpperCase() : (p.isEmpty || p.first.isEmpty ? '?' : p.first[0].toUpperCase()); }
  void _showQr(BuildContext context, Student student) { showDialog(context: context, builder: (_) => AlertDialog(title: Text(student.name), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [QrImageView(data: student.id, size: 230), const SizedBox(height: 8), Text(student.id, style: const TextStyle(fontWeight: FontWeight.w800))])), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))])); }
}

class _InfoRow extends StatelessWidget { final IconData icon; final String title, value; const _InfoRow(this.icon, this.title, this.value); @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 13), child: Row(children: [Icon(icon, color: AppColors.upshiftBlue, size: 20), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)), const SizedBox(height: 2), Text(value, style: const TextStyle(fontWeight: FontWeight.w700))]))])); }
class _Metric extends StatelessWidget { final String label, value; final Color color; const _Metric(this.label, this.value, this.color); @override Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(16)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color)), const SizedBox(height: 4), Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w700))])); }
class _Chip extends StatelessWidget { final String label; final Color color, soft; const _Chip(this.label, this.color, this.soft); @override Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(30)), child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900))); }

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../services/attendance_service.dart';
import '../theme/app_colors.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  DateTime selected = DateTime.now();
  final TextEditingController search = TextEditingController();
  String filter = 'All';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> exportCsv() async {
    final csv = AttendanceService.attendanceCsv(selected);
    final day = DateFormat('yyyy-MM-dd').format(selected);
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            utf8.encode(csv),
            mimeType: 'text/csv',
            name: 'attendance_$day.csv',
          ),
        ],
        subject: 'Attendance - $day',
        fileNameOverrides: ['attendance_$day.csv'],
      ),
    );
  }

  Future<void> chooseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selected,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Select attendance date',
    );
    if (picked != null && mounted) {
      setState(() => selected = picked);
    }
  }

  Future<void> toggleAttendance(String studentId, bool currentlyPresent) async {
    if (currentlyPresent) {
      await AttendanceService.setAbsent(studentId, date: selected);
    } else {
      await AttendanceService.setPresent(studentId, date: selected);
    }
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final activeStudents = AttendanceService.getStudents()
        .where((student) => student.active)
        .toList();
    final rows = AttendanceService.attendanceForDay(selected);
    final presentIds = rows.map((row) => '${row['studentId']}').toSet();
    final activeIds = activeStudents.map((student) => student.id).toSet();
    final present = presentIds.intersection(activeIds).length;
    final absent = activeStudents.length - present;
    final rate = activeStudents.isEmpty
        ? 0
        : (present / activeStudents.length * 100).round();
    final query = search.text.trim().toLowerCase();

    final visibleStudents = activeStudents.where((student) {
      final searchable =
          '${student.id} ${student.name} ${student.program} ${student.cohort}'
              .toLowerCase();
      final matchesSearch = query.isEmpty || searchable.contains(query);
      final isPresent = presentIds.contains(student.id);
      final matchesFilter = filter == 'All' ||
          (filter == 'Present' ? isPresent : !isPresent);
      return matchesSearch && matchesFilter;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: chooseDate,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 52,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_month_rounded,
                          color: AppColors.upshiftBlue,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            DateFormat('EEEE, d MMM yyyy').format(selected),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Export CSV',
                onPressed: exportCsv,
                icon: const Icon(Icons.ios_share_rounded),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              Expanded(
                child: _MiniStat(
                  'Present', '$present', AppColors.present, AppColors.presentSoft,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MiniStat(
                  'Absent', '$absent', AppColors.absent, AppColors.absentSoft,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MiniStat(
                  'Rate', '$rate%', AppColors.upshiftBlue,
                  AppColors.upshiftBlueSoft,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 7),
          child: TextField(
            controller: search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Search attendance',
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 2, 18, 10),
          child: Row(
            children: [
              Expanded(
                child: _Pill(
                  'All', filter == 'All', () => setState(() => filter = 'All'),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _Pill(
                  'Present', filter == 'Present',
                  () => setState(() => filter = 'Present'),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _Pill(
                  'Absent', filter == 'Absent',
                  () => setState(() => filter = 'Absent'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: visibleStudents.isEmpty
              ? const Center(
                  child: Text(
                    'No attendance records match this filter.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 120),
                  itemCount: visibleStudents.length,
                  separatorBuilder: (_, index) => const SizedBox(height: 7),
                  itemBuilder: (context, index) {
                    final student = visibleStudents[index];
                    final isPresent = presentIds.contains(student.id);
                    final attendanceRow = rows
                        .where((row) => '${row['studentId']}' == student.id)
                        .toList();
                    final timestamp = attendanceRow.isEmpty
                        ? null
                        : DateTime.tryParse(
                            '${attendanceRow.first['timestamp']}',
                          )?.toLocal();

                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => toggleAttendance(student.id, isPresent),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: isPresent
                                    ? AppColors.presentSoft
                                    : AppColors.absentSoft,
                                foregroundColor: isPresent
                                    ? AppColors.present
                                    : AppColors.absent,
                                child: Icon(
                                  isPresent
                                      ? Icons.check_rounded
                                      : Icons.remove_rounded,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      student.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      student.id,
                                      style: const TextStyle(
                                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isPresent
                                          ? AppColors.presentSoft
                                          : AppColors.absentSoft,
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    child: Text(
                                      isPresent ? 'PRESENT' : 'ABSENT',
                                      style: TextStyle(
                                        color: isPresent
                                            ? AppColors.present
                                            : AppColors.absent,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  if (timestamp != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      DateFormat('hh:mm a').format(timestamp),
                                      style: const TextStyle(
                                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final Color soft;

  const _MiniStat(this.label, this.value, this.color, this.soft);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;

  const _Pill(this.text, this.selected, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.upshiftBlue : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.upshiftBlue : AppColors.border,
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : AppColors.muted,
          ),
        ),
      ),
    );
  }
}

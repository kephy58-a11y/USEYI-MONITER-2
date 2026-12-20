import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/photo_tools.dart';
import '../models/student.dart';
import '../services/attendance_service.dart';
import '../theme/app_colors.dart';
import 'student_profile_screen.dart';

class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  final search = TextEditingController();
  String filter = 'All';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> importCsv() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['csv']);
    if (file == null) return;
    final content = utf8.decode(await file.readAsBytes(), allowMalformed: true);
    final rows = _parseCsv(content);
    var imported = 0;
    var skipped = 0;
    for (final parts in rows) {
      if (parts.isEmpty) continue;
      final first = parts.first.replaceFirst('\uFEFF', '').trim().toLowerCase();
      if (first == 'id' || first == 'student id') continue;
      final id = parts.isNotEmpty ? parts[0].replaceFirst('\uFEFF', '').trim() : '';
      final name = parts.length > 1 ? parts[1].trim() : '';
      final program = parts.length > 2 ? parts[2].trim() : '';
      final cohort = parts.length > 3 ? parts[3].trim() : '';
      if (id.isEmpty || name.isEmpty || AttendanceService.findStudent(id) != null) {
        skipped++;
        continue;
      }
      await AttendanceService.saveStudent(Student(id: id, name: name, program: program, cohort: cohort));
      imported++;
    }
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imported $imported student(s)${skipped > 0 ? ', skipped $skipped invalid or duplicate row(s)' : ''}.')));
  }

  List<List<String>> _parseCsv(String input) {
    final rows = <List<String>>[];
    final row = <String>[];
    final field = StringBuffer();
    var inQuotes = false;
    void finishField() { row.add(field.toString()); field.clear(); }
    void finishRow() { finishField(); if (row.any((v) => v.trim().isNotEmpty)) rows.add(List<String>.from(row)); row.clear(); }
    for (var i = 0; i < input.length; i++) {
      final c = input[i];
      if (c == '"') {
        if (inQuotes && i + 1 < input.length && input[i + 1] == '"') { field.write('"'); i++; }
        else { inQuotes = !inQuotes; }
      } else if (c == ',' && !inQuotes) finishField();
      else if ((c == '\n' || c == '\r') && !inQuotes) { if (c == '\r' && i + 1 < input.length && input[i + 1] == '\n') i++; finishRow(); }
      else field.write(c);
    }
    if (field.isNotEmpty || row.isNotEmpty) finishRow();
    return rows;
  }

  Future<String> _pickPhoto([String current = '']) async {
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null) return current;
    final bytes = await file.readAsBytes();
    return shrinkPhotoBase64(base64Encode(bytes));
  }

  String _makeStudentId(String cohort, String sex) {
    final cohortDigits = RegExp(r'\d+').firstMatch(cohort)?.group(0) ?? '01';
    final cohortCode = 'C${cohortDigits.padLeft(2, '0')}';
    final sexCode = sex == 'F' ? 'F' : 'M';
    var maxSequence = 0;
    for (final student in AttendanceService.getStudents()) {
      final match = RegExp(r'-(\d{4,})$').firstMatch(student.id);
      if (match != null) {
        final value = int.tryParse(match.group(1)!) ?? 0;
        if (value > maxSequence) maxSequence = value;
      }
    }
    var sequenceNumber = maxSequence + 1;
    String candidate() => 'USYEI-${DateTime.now().year}-$cohortCode-$sexCode-${sequenceNumber.toString().padLeft(4, '0')}';
    while (AttendanceService.findStudent(candidate()) != null) { sequenceNumber++; }
    return candidate();
  }

  int? _calculateAge(DateTime dob) {
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) age--;
    return age;
  }

  Future<void> studentDialog({Student? existing}) async {
    final isEdit = existing != null;
    final name = TextEditingController(text: existing?.name ?? '');
    final program = TextEditingController(text: existing?.program ?? '');
    final cohort = TextEditingController(text: existing?.cohort ?? '');
    final age = TextEditingController(text: existing?.age?.toString() ?? '');
    String sex = existing?.sex.isNotEmpty == true ? existing!.sex : 'M';
    DateTime? dob = DateTime.tryParse(existing?.dateOfBirth ?? '');
    String photo = existing?.photoBase64 ?? '';
    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, refreshDialog) => AlertDialog(
        title: Text(isEdit ? 'Edit Student' : 'Register Student'),
        content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          GestureDetector(
            onTap: () async { final picked = await _pickPhoto(photo); refreshDialog(() => photo = picked); },
            child: Column(children: [
              CircleAvatar(radius: 43, backgroundColor: AppColors.upshiftBlueSoft,
                backgroundImage: photo.isEmpty ? null : MemoryImage(base64Decode(photo)),
                child: photo.isEmpty ? Icon(Icons.add_a_photo_rounded, size: 30, color: AppColors.upshiftBlue) : null),
              const SizedBox(height: 6),
              Text(photo.isEmpty ? 'Add student photograph' : 'Change photograph', style: TextStyle(color: AppColors.upshiftBlue, fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(height: 16),
          TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Full name *')),
          const SizedBox(height: 10),
          TextField(controller: program, decoration: const InputDecoration(labelText: 'Program')),
          const SizedBox(height: 10),
          TextField(controller: cohort, decoration: const InputDecoration(labelText: 'Cohort (e.g. 3)')),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(value: sex, decoration: const InputDecoration(labelText: 'Sex'), items: const [DropdownMenuItem(value: 'M', child: Text('Male (M)')), DropdownMenuItem(value: 'F', child: Text('Female (F)'))], onChanged: (v) { if (v != null) refreshDialog(() => sex = v); }),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: () async {
            final picked = await showDatePicker(context: context, initialDate: dob ?? DateTime(2010), firstDate: DateTime(1900), lastDate: DateTime.now());
            if (picked != null) refreshDialog(() { dob = picked; age.text = '${_calculateAge(picked)}'; });
          }, icon: const Icon(Icons.cake_outlined), label: Text(dob == null ? 'Optional date of birth' : 'DOB: ${dob!.day}/${dob!.month}/${dob!.year}')),
          const SizedBox(height: 8),
          TextField(controller: age, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Age (optional; calculated from DOB)')),
          const SizedBox(height: 12),
          if (!isEdit) Text('A unique USYEI student ID will be generated automatically when you save.', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          if (isEdit) Text('Student ID: ${existing.id}', style: TextStyle(fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ]))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final studentName = name.text.trim();
              if (studentName.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Full name is required.')));
                return;
              }
              final studentId = existing?.id ?? _makeStudentId(cohort.text.trim(), sex);
              final parsedAge = dob != null ? _calculateAge(dob!) : int.tryParse(age.text.trim());
              await AttendanceService.saveStudent(Student(
                id: studentId, name: studentName, program: program.text.trim(),
                cohort: cohort.text.trim(), active: existing?.active ?? true,
                age: parsedAge, dateOfBirth: dob?.toIso8601String() ?? '',
                sex: sex, photoBase64: photo,
              ));
              if (!mounted) return;
              Navigator.pop(dialogContext);
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(isEdit ? 'Student updated successfully.' : 'Student registered. ID: $studentId')));
            },
            child: Text(isEdit ? 'Save changes' : 'Register student'),
          ),
        ],
      )),
    );
    name.dispose(); program.dispose(); cohort.dispose(); age.dispose();
  }

  void showQr(Student student) {
    showDialog(context: context, builder: (_) => AlertDialog(
      title: Text('Student QR Code'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(student.name, style: TextStyle(fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.border)), child: QrImageView(data: student.id, size: 220)),
        const SizedBox(height: 10),
        Text(student.id, style: TextStyle(fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text('Close'))],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final all = AttendanceService.getStudents();
    final q = search.text.trim().toLowerCase();
    final students = all.where((s) {
      final matchesSearch = q.isEmpty || s.id.toLowerCase().contains(q) || s.name.toLowerCase().contains(q) || s.program.toLowerCase().contains(q) || s.cohort.toLowerCase().contains(q);
      final matchesFilter = filter == 'All' || (filter == 'Active' ? s.active : !s.active);
      return matchesSearch && matchesFilter;
    }).toList();

    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 8), child: TextField(controller: search, onChanged: (_) => setState(() {}), decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Search ID, name, program or cohort'))),
      Padding(padding: const EdgeInsets.fromLTRB(18, 4, 18, 12), child: Row(children: [
        Expanded(child: _FilterPill(label: 'All', selected: filter == 'All', onTap: () => setState(() => filter = 'All'))),
        const SizedBox(width: 7),
        Expanded(child: _FilterPill(label: 'Active', selected: filter == 'Active', onTap: () => setState(() => filter = 'Active'))),
        const SizedBox(width: 7),
        Expanded(child: _FilterPill(label: 'Inactive', selected: filter == 'Inactive', onTap: () => setState(() => filter = 'Inactive'))),
        const SizedBox(width: 8),
        IconButton.filledTonal(onPressed: importCsv, tooltip: 'Import CSV', icon: const Icon(Icons.upload_file_rounded)),
        const SizedBox(width: 4),
        IconButton.filled(onPressed: () => studentDialog(), tooltip: 'Add student', icon: const Icon(Icons.person_add_alt_1_rounded)),
      ])),
      Expanded(
        child: students.isEmpty
            ? _EmptyStudents(onAdd: () => studentDialog())
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 120),
                itemCount: students.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final s = students[i];
                  return Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StudentProfileScreen(studentId: s.id))).then((_) => setState(() {})),
                      child: Padding(padding: const EdgeInsets.all(13), child: Row(children: [
                        _Avatar(name: s.name, photoBase64: s.photoBase64),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                          const SizedBox(height: 3),
                          Text('${s.id}${s.program.isEmpty ? '' : ' • ${s.program}'}${s.cohort.isEmpty ? '' : ' • ${s.cohort}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 7),
                          _StatusChip(label: s.active ? 'Active' : 'Inactive', color: s.active ? AppColors.present : AppColors.absent, soft: s.active ? AppColors.presentSoft : AppColors.absentSoft),
                        ])),
                        IconButton(tooltip: 'Show QR', onPressed: () => showQr(s), icon: Icon(Icons.qr_code_2_rounded, color: AppColors.upshiftBlue)),
                        PopupMenuButton<String>(onSelected: (v) async {
                          if (v == 'edit') await studentDialog(existing: s);
                          if (v == 'deactivate') { await AttendanceService.saveStudent(s.copyWith(active: false)); setState(() {}); }
                          if (v == 'activate') { await AttendanceService.saveStudent(s.copyWith(active: true)); setState(() {}); }
                          if (v == 'delete') { await AttendanceService.deleteStudent(s.id); setState(() {}); }
                        }, itemBuilder: (_) => [
                          const PopupMenuItem(value: 'edit', child: Text('Edit student')),
                          PopupMenuItem(value: s.active ? 'deactivate' : 'activate', child: Text(s.active ? 'Deactivate' : 'Activate')),
                          const PopupMenuDivider(),
                          const PopupMenuItem(value: 'delete', child: Text('Delete student')),
                        ]),
                      ])),
                    ),
                  );
                },
              ),
      ),
    ]);
  }
}

class _FilterPill extends StatelessWidget {
  final String label; final bool selected; final VoidCallback onTap;
  const _FilterPill({required this.label, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(onTap: onTap, child: Container(height: 38, alignment: Alignment.center, decoration: BoxDecoration(color: selected ? AppColors.upshiftBlue : Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: selected ? AppColors.upshiftBlue : AppColors.border)), child: Text(label, style: TextStyle(color: selected ? Colors.white : AppColors.muted, fontSize: 11, fontWeight: FontWeight.w800))));
}

class _Avatar extends StatelessWidget {
  final String name;
  final String photoBase64;
  const _Avatar({required this.name, required this.photoBase64});
  @override
  Widget build(BuildContext context) {
    final p = name.trim().split(RegExp(r'\s+'));
    final initials = p.length > 1 ? '${p.first[0]}${p.last[0]}' : (p.isEmpty ? '?' : p.first.substring(0, 1));
    return CircleAvatar(radius: 25, backgroundColor: AppColors.upshiftBlueSoft, foregroundColor: AppColors.upshiftBlue, backgroundImage: photoBase64.isEmpty ? null : MemoryImage(base64Decode(photoBase64)), child: photoBase64.isEmpty ? Text(initials.toUpperCase(), style: TextStyle(fontWeight: FontWeight.w900)) : null);
  }
}

class _StatusChip extends StatelessWidget {
  final String label; final Color color, soft;
  const _StatusChip({required this.label, required this.color, required this.soft});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(30)), child: Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w900)));
}

class _EmptyStudents extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyStudents({required this.onAdd});
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(30), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    Container(width: 78, height: 78, decoration: BoxDecoration(color: AppColors.upshiftBlueSoft, borderRadius: BorderRadius.circular(24)), child: Icon(Icons.groups_rounded, size: 42, color: AppColors.upshiftBlue)),
    const SizedBox(height: 18),
    Text('No students yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
    const SizedBox(height: 6),
    Text('Add your first student to start taking attendance.', textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
    const SizedBox(height: 18),
    SizedBox(width: 190, child: FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.person_add_alt_1_rounded), label: Text('Add student'))),
  ])));
}

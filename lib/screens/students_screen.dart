import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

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
      final first = parts.first.trim().toLowerCase();
      if (first == 'id' || first == 'student id') continue;
      final id = parts.isNotEmpty ? parts[0].trim() : '';
      final name = parts.length > 1 ? parts[1].trim() : '';
      final program = parts.length > 2 ? parts[2].trim() : '';
      final cohort = parts.length > 3 ? parts[3].trim() : '';
      if (id.isEmpty || name.isEmpty) { skipped++; continue; }
      await AttendanceService.saveStudent(Student(id: id, name: name, program: program, cohort: cohort));
      imported++;
    }
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imported $imported student(s)${skipped > 0 ? ', skipped $skipped invalid row(s)' : ''}.')));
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


  Future<void> studentDialog({Student? existing}) async {
    final isEdit = existing != null;
    final name = TextEditingController(text: existing?.name ?? '');
    final program = TextEditingController(text: existing?.program ?? '');
    final cohort = TextEditingController(text: existing?.cohort ?? '');
    final age = TextEditingController(text: existing?.age?.toString() ?? '');
    final dob = TextEditingController(text: existing?.dateOfBirth ?? '');
    String sex = existing?.sex.isNotEmpty == true ? existing!.sex : 'M';
    String? photoPath = existing?.photoPath;
    DateTime? selectedDob = DateTime.tryParse(existing?.dateOfBirth ?? '');

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, refresh) =>
        AlertDialog(
          title: Text(isEdit ? 'Edit Member Profile' : 'Register Member'),
          content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Column(children: [
                CircleAvatar(radius: 42, backgroundImage: photoPath != null && File(photoPath!).existsSync() ? FileImage(File(photoPath!)) : null,
                  child: photoPath == null || !File(photoPath!).existsSync() ? const Icon(Icons.person, size: 42) : null),
                TextButton.icon(onPressed: () async {
                  final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 900);
                  if (picked == null) return;
                  final dir = await getApplicationDocumentsDirectory();
                  final saved = await File(picked.path).copy('${dir.path}/member_${DateTime.now().microsecondsSinceEpoch}.jpg');
                  refresh(() => photoPath = saved.path);
                }, icon: const Icon(Icons.photo_camera), label: Text(photoPath == null ? 'Add profile photo *' : 'Change photo')),
              ])),
              TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Full name *')),
              const SizedBox(height: 10),
              Text('Sex *', style: Theme.of(context).textTheme.labelLarge),
              Row(children: [
                Expanded(child: RadioListTile<String>(contentPadding: EdgeInsets.zero, title: const Text('Male'), value: 'M', groupValue: sex, onChanged: (v) => refresh(() => sex = v!))),
                Expanded(child: RadioListTile<String>(contentPadding: EdgeInsets.zero, title: const Text('Female'), value: 'F', groupValue: sex, onChanged: (v) => refresh(() => sex = v!))),
              ]),
              TextField(controller: cohort, decoration: const InputDecoration(labelText: 'Cohort *', hintText: 'e.g. 03')),
              const SizedBox(height: 10),
              TextField(controller: program, decoration: const InputDecoration(labelText: 'Program (optional)')),
              const SizedBox(height: 10),
              TextField(controller: age, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Age (optional)')),
              const SizedBox(height: 10),
              OutlinedButton.icon(onPressed: () async {
                final date = await showDatePicker(context: context, initialDate: selectedDob ?? DateTime(2005), firstDate: DateTime(1940), lastDate: DateTime.now());
                if (date != null) refresh(() {
                  selectedDob = date;
                  dob.text = date.toIso8601String().substring(0, 10);
                  final now = DateTime.now();
                  var years = now.year - date.year;
                  if (now.month < date.month || (now.month == date.month && now.day < date.day)) years--;
                  age.text = '$years';
                });
              }, icon: const Icon(Icons.calendar_month), label: Text(selectedDob == null ? 'Date of birth (optional)' : dob.text)),
              const SizedBox(height: 10),
              Text('Organization', style: Theme.of(context).textTheme.labelSmall),
              Text(AttendanceService.organization(), style: const TextStyle(fontWeight: FontWeight.w700)),
              if (isEdit) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Member ID: ${existing.id}', style: const TextStyle(fontWeight: FontWeight.w800))),
            ],
          ))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            FilledButton(onPressed: () async {
              final memberName = name.text.trim();
              final memberCohort = cohort.text.trim();
              if (memberName.isEmpty || memberCohort.isEmpty || photoPath == null || !File(photoPath!).existsSync()) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Full name, cohort and profile photo are required.')));
                return;
              }
              final parsedAge = selectedDob != null ? int.tryParse(age.text) : int.tryParse(age.text);
              final memberId = existing?.id ?? await AttendanceService.generateMemberId(memberCohort, sex);
              final history = List<String>.from(existing?.sexChangeHistory ?? const []);
              if (existing != null && existing.sex != sex && existing.sex.isNotEmpty) {
                history.add('${DateTime.now().toIso8601String()}: ${existing.sex} → $sex (admin correction)');
              }
              await AttendanceService.saveStudent(Student(
                id: memberId, name: memberName, program: program.text.trim(),
                cohort: memberCohort, age: parsedAge, sex: sex,
                dateOfBirth: dob.text.trim(), organization: existing?.organization.isNotEmpty == true ? existing!.organization : AttendanceService.organization(),
                photoPath: photoPath!, active: existing?.active ?? true,
                sexChangeHistory: history,
              ));
              if (!mounted) return;
              Navigator.pop(dialogContext);
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(isEdit ? 'Member profile updated.' : 'Member registered. ID: $memberId')));
            }, child: Text(isEdit ? 'Save profile' : 'Register member')),
          ],
        ),
      ),
    );
    name.dispose(); program.dispose(); cohort.dispose(); age.dispose(); dob.dispose();
  }

  void showQr(Student student) {
    showDialog(context: context, builder: (_) => AlertDialog(
      title: const Text('Student QR Code'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(student.name, style: const TextStyle(fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.border)), child: QrImageView(data: student.id, size: 220)),
        const SizedBox(height: 10),
        Text(student.id, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.muted)),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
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
                        s.photoPath.isNotEmpty && File(s.photoPath).existsSync() ? CircleAvatar(radius: 25, backgroundImage: FileImage(File(s.photoPath))) : _Avatar(name: s.name),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                          const SizedBox(height: 3),
                          Text('${s.id}${s.program.isEmpty ? '' : ' • ${s.program}'}${s.cohort.isEmpty ? '' : ' • ${s.cohort}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 11, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 7),
                          _StatusChip(label: s.active ? 'Active' : 'Inactive', color: s.active ? AppColors.present : AppColors.absent, soft: s.active ? AppColors.presentSoft : AppColors.absentSoft),
                        ])),
                        IconButton(tooltip: 'Show QR', onPressed: () => showQr(s), icon: const Icon(Icons.qr_code_2_rounded, color: AppColors.upshiftBlue)),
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
  Widget build(BuildContext context) => GestureDetector(onTap: onTap, child: Container(height: 38, alignment: Alignment.center, decoration: BoxDecoration(color: selected ? AppColors.upshiftBlue : Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: selected ? AppColors.upshiftBlue : AppColors.border)), child: Text(label, style: TextStyle(color: selected ? Colors.white : AppColors.muted, fontSize: 11, fontWeight: FontWeight.w800))));
}

class _Avatar extends StatelessWidget {
  final String name;
  const _Avatar({required this.name});
  @override
  Widget build(BuildContext context) {
    final p = name.trim().split(RegExp(r'\s+'));
    final initials = p.length > 1 ? '${p.first[0]}${p.last[0]}' : (p.isEmpty ? '?' : p.first.substring(0, 1));
    return CircleAvatar(radius: 25, backgroundColor: AppColors.upshiftBlueSoft, foregroundColor: AppColors.upshiftBlue, child: Text(initials.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w900)));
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
    Container(width: 78, height: 78, decoration: BoxDecoration(color: AppColors.upshiftBlueSoft, borderRadius: BorderRadius.circular(24)), child: const Icon(Icons.groups_rounded, size: 42, color: AppColors.upshiftBlue)),
    const SizedBox(height: 18),
    const Text('No students yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
    const SizedBox(height: 6),
    const Text('Add your first student to start taking attendance.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
    const SizedBox(height: 18),
    SizedBox(width: 190, child: FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.person_add_alt_1_rounded), label: const Text('Add student'))),
  ])));
}

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class UserGuideScreen extends StatelessWidget {
  const UserGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('User Guide')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
        children: const [
          _GuideIntro(),
          SizedBox(height: 18),
          _GuideSection(
            icon: Icons.dashboard_rounded,
            title: '1. Getting started',
            steps: [
              'Open the Dashboard to see the student and attendance overview.',
              'Use the bottom navigation to move between Dashboard, Students, Scan and Attendance.',
              'Open the menu for Attendance Sheet, Programs, Activities & Outcomes, Reports, App Information and this User Guide.',
              'Use the Dark theme switch in the menu to change between light mode and the dark navy appearance. Your choice is saved on this phone.',
              'Use Change Staff PIN in the menu to change the app access PIN.',
            ],
          ),
          _GuideSection(
            icon: Icons.people_alt_rounded,
            title: '2. Register and manage students',
            steps: [
              'Open Students and tap the add-student button.',
              'Enter the student name. A unique USYEI Student ID is generated automatically. Program and Cohort are optional.',
              'Optionally add the student photograph, sex and date of birth. The profile photograph appears in the Students list and on the student profile.',
              'Tap Register student. Select a student to open the profile, or use the QR icon to display their student QR code.',
              'Use the three-dot menu on a student row to edit, activate, deactivate or delete that record.',
              'The app keeps existing Student IDs unchanged. New IDs are generated in the format USYEI-year-cohort-sex-sequence. The QR code identifies the student using that permanent ID.',
            ],
          ),
          _GuideSection(
            icon: Icons.qr_code_scanner_rounded,
            title: '3. Record attendance',
            steps: [
              'Open Scan from the centre button in the bottom navigation.',
              'Allow camera access if Android asks, then scan a student QR code.',
              'The app looks up the student ID and records attendance for the day.',
              'A student can only be marked present once per day. Review records in Attendance or Attendance Sheet.',
            ],
          ),
          _GuideSection(
            icon: Icons.table_view_rounded,
            title: '4. Import students from a CSV file',
            steps: [
              'Prepare a .csv file in a spreadsheet app such as Excel or Google Sheets, then save or download it as CSV.',
              'Use these column headings in the first row: Student ID, Name, Program, Cohort. The first two columns are required; Program and Cohort may be blank.',
              'Add one student per row. Every row must have a Student ID and Name. Student IDs must be unique.',
              'Example: USYEI-2026-C03-M-0038, Amina Namusoke, Digital Skills, Cohort 3',
              'In USYEI Monitor, open Students and tap the upload/import icon beside the filters.',
              'Choose the CSV file from your phone. The app reports how many records were imported and how many invalid or duplicate rows were skipped.',
              'Check the Students list after importing. Importing students does not import attendance history.',
            ],
          ),
          _GuideSection(
            icon: Icons.ios_share_rounded,
            title: '5. Export attendance to CSV',
            steps: [
              'Open Attendance and select the date you want to report.',
              'Use the CSV share/export action to create and share the attendance file.',
              'The attendance export contains Date, Student ID, Name, Program, Cohort, Status and Time.',
              'Attendance CSV exports are reports. The student import tool is for student lists, not for restoring attendance history.',
            ],
          ),
          _GuideSection(
            icon: Icons.bar_chart_rounded,
            title: '6. Programs and reports',
            steps: [
              'Use Programs to review programme records.',
              'Use Activities & Outcomes to record programme activities and outcomes.',
              'Open Reports to review the available monitoring summaries.',
            ],
          ),
          _GuideSection(
            icon: Icons.backup_rounded,
            title: '7. Protect your information',
            steps: [
              'Keep a copy of important CSV exports in a safe location.',
              'A CSV student list contains student details but does not include profile photographs, QR images, settings or attendance history.',
              'This build stores its records locally on the device. Do not assume records are backed up to the cloud or transferred automatically to another phone.',
            ],
          ),
          SizedBox(height: 12),
          Text(
            'USYEI Monitor • Kephy Tech',
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _GuideIntro extends StatelessWidget {
  const _GuideIntro();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.upshiftBlueDark, AppColors.upshiftBlue],
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.menu_book_rounded, color: Colors.white, size: 30),
            SizedBox(height: 10),
            Text('Welcome to USYEI Monitor',
                style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
            SizedBox(height: 5),
            Text('A practical guide to student records, QR attendance, reports and CSV files.',
                style: TextStyle(color: Colors.white, height: 1.4)),
          ],
        ),
      );
}

class _GuideSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<String> steps;

  const _GuideSection({required this.icon, required this.title, required this.steps});

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(icon, color: AppColors.upshiftBlue),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900))),
              ]),
              const SizedBox(height: 12),
              ...List.generate(steps.length, (index) => Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: AppColors.upshiftBlueSoft, borderRadius: BorderRadius.circular(7)),
                        child: Text('${index + 1}', style: const TextStyle(color: AppColors.upshiftBlue, fontSize: 11, fontWeight: FontWeight.w900)),
                      ),
                      const SizedBox(width: 9),
                      Expanded(child: Text(steps[index], style: const TextStyle(height: 1.4))),
                    ]),
                  )),
            ],
          ),
        ),
      );
}

import '../app_version.dart';
import 'package:flutter/material.dart';
import 'package:hive_ce/hive.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

import '../models/student.dart';
import '../services/attendance_service.dart';
import '../theme/app_colors.dart';
import '../services/cloud_sync.dart';
import 'auth_gate.dart';
import 'cloud_sync_screen.dart';
import 'attendance_screen.dart';
import 'attendance_sheet_screen.dart';
import 'lock_screen.dart';
import 'scanner_screen.dart';
import 'students_screen.dart';
import 'programs_screen.dart';
import 'activities_screen.dart';
import 'reports_screen.dart';
import 'app_info_screen.dart';
import 'user_guide_screen.dart';
import 'data_transfer_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int index = 0;

  @override
  void initState() {
    super.initState();
    CloudSync.start();
  }

  Future<void> openScanner() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ScannerScreen()));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardTab(onScan: openScanner, onRefresh: () => setState(() {})),
      const StudentsScreen(),
      const AttendanceScreen(),
    ];

    final titles = ['Dashboard', 'Students', 'Attendance'];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset('assets/icon/app_icon.png', width: 40, height: 40),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('USYEI Monitor', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                Text(titles[index], style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
              ],
            ),
          ],
        ),
        actions: [
          Builder(
            builder: (menuContext) => IconButton(
              tooltip: 'Menu',
              icon: const Icon(Icons.menu_rounded),
              onPressed: () => Scaffold.of(menuContext).openDrawer(),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      drawer: _buildDrawer(context),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ValueListenableBuilder<int>(
            valueListenable: CloudSync.changes,
            builder: (context, version, _) => IndexedStack(
              index: index,
              children: [for (final page in pages) KeyedSubtree(key: ValueKey(version), child: page)],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          height: 76,
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(top: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: .8))),
          ),
          child: Row(
            children: [
              Expanded(child: _SymmetricNavItem(icon: Icons.dashboard_outlined, activeIcon: Icons.dashboard_rounded, label: 'Dashboard', selected: index == 0, onTap: () => setState(() => index = 0))),
              Expanded(child: _SymmetricNavItem(icon: Icons.people_outline_rounded, activeIcon: Icons.people_rounded, label: 'Students', selected: index == 1, onTap: () => setState(() => index = 1))),
              Expanded(child: _SymmetricScanItem(onTap: openScanner)),
              Expanded(child: _SymmetricNavItem(icon: Icons.calendar_month_outlined, activeIcon: Icons.calendar_month_rounded, label: 'Attendance', selected: index == 2, onTap: () => setState(() => index = 2))),
            ],
          ),
        ),
      ),
    );
  }

  Drawer _buildDrawer(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [AppColors.upshiftBlueDark, AppColors.upshiftBlue]),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: Image.asset('assets/icon/app_icon.png', width: 58, height: 58),
                  ),
                  const SizedBox(width: 14),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('USYEI Monitor', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                      SizedBox(height: 3),
                      Text('Powered by Kephy Tech', style: TextStyle(color: Colors.white70, fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
            const SizedBox(height: 10),
            _drawerTile(Icons.dashboard_rounded, 'Dashboard', () { Navigator.pop(context); setState(() => index = 0); }),
            _drawerTile(Icons.people_rounded, 'Students', () { Navigator.pop(context); setState(() => index = 1); }),
            _drawerTile(Icons.calendar_month_rounded, 'Attendance', () { Navigator.pop(context); setState(() => index = 2); }),
            _drawerTile(Icons.fact_check_rounded, 'Attendance Sheet', () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const AttendanceSheetScreen()));
            }),
            _drawerTile(Icons.folder_special_rounded, 'Programs', () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const ProgramsScreen()));
            }),
            _drawerTile(Icons.event_note_rounded, 'Activities & Outcomes', () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const ActivitiesScreen()));
            }),
            _drawerTile(Icons.assessment_rounded, 'Reports', () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsScreen()));
            }),
            _drawerTile(Icons.info_outline_rounded, 'App Information & Share', () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const AppInfoScreen()));
            }),
            _drawerTile(Icons.menu_book_rounded, 'User Guide & CSV Help', () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const UserGuideScreen()));
            }),
            _drawerTile(Icons.swap_horiz_rounded, 'Offline Data Transfer', () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const DataTransferScreen()));
            }),
            ValueListenableBuilder(
              valueListenable: Hive.box('settings').listenable(keys: const ['darkMode']),
              builder: (context, box, _) {
                final enabled = box.get('darkMode', defaultValue: false) == true;
                return SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 22),
                  secondary: Icon(enabled ? Icons.dark_mode_rounded : Icons.light_mode_rounded, color: AppColors.upshiftBlue),
                  title: Text('Dark theme', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(enabled ? 'Dark navy appearance is on' : 'Light appearance is on'),
                  value: enabled,
                  activeThumbColor: AppColors.upshiftOrange,
                  onChanged: (value) => box.put('darkMode', value),
                );
              },
            ),
            const Divider(height: 24),
            _drawerTile(Icons.lock_reset_rounded, 'Change Staff PIN', () { Navigator.pop(context); _changePin(); }),
            _drawerTile(Icons.cloud_sync_rounded, 'Cloud Sync', () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const CloudSyncScreen())); }),
                ],
              ),
            ),
            const Divider(height: 1),
            if (firebaseReady) _drawerTile(Icons.logout_rounded, 'Sign out', () { Navigator.pop(context); signOutAndRestart(context); }),
            Padding(
              padding: EdgeInsets.all(20),
              child: Text('USYEI Monitor • v$kAppVersion\nKephy Tech', textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerTile(IconData icon, String label, VoidCallback onTap) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 22),
      leading: Icon(icon, color: AppColors.upshiftBlue),
      title: Text(label, style: TextStyle(fontWeight: FontWeight.w700)),
      trailing: Icon(Icons.chevron_right_rounded, size: 20, color: Theme.of(context).colorScheme.onSurfaceVariant),
      onTap: onTap,
    );
  }

  Future<void> _changePin() async {
    final current = TextEditingController();
    final fresh = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Change Staff PIN'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: current, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Current PIN')),
          const SizedBox(height: 10),
          TextField(controller: fresh, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'New PIN')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final settings = Hive.box('settings');
              final stored = '${settings.get('pin', defaultValue: kDefaultPin)}';
              if (current.text.trim() != stored) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Current PIN is incorrect.')));
                return;
              }
              if (fresh.text.trim().length < 4) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN must contain at least 4 digits.')));
                return;
              }
              await settings.put('pin', fresh.text.trim());
              if (context.mounted) { Navigator.pop(context); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN changed successfully.'))); }
            },
            child: Text('Save'),
          ),
        ],
      ),
    );
    current.dispose();
    fresh.dispose();
  }
}

class DashboardTab extends StatelessWidget {
  final VoidCallback onScan;
  final VoidCallback onRefresh;
  const DashboardTab({super.key, required this.onScan, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final students = AttendanceService.getStudents();
    final active = students.where((s) => s.active).toList();
    final present = AttendanceService.presentCount();
    final absent = AttendanceService.absentCount();
    final rate = active.isEmpty ? 0 : (present / active.length * 100).round();
    final today = DateFormat('EEEE, d MMMM yyyy').format(DateTime.now());
    final recent = AttendanceService.attendanceForDay().reversed.take(5).toList();

    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 120),
        children: [
          Text('Good day 👋', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 3),
          Text('Here is today’s attendance overview.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(today, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: _StatCard(label: 'Students', value: '${active.length}', icon: Icons.people_rounded, color: AppColors.upshiftBlue, soft: AppColors.upshiftBlueSoft)),
            const SizedBox(width: 10),
            Expanded(child: _StatCard(label: 'Present', value: '$present', icon: Icons.check_circle_rounded, color: AppColors.present, soft: AppColors.presentSoft)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _StatCard(label: 'Absent', value: '$absent', icon: Icons.person_off_rounded, color: AppColors.absent, soft: AppColors.absentSoft)),
            const SizedBox(width: 10),
            Expanded(child: _StatCard(label: 'Rate', value: '$rate%', icon: Icons.insights_rounded, color: AppColors.upshiftOrangeDark, soft: AppColors.orangeSoft)),
          ]),
          const SizedBox(height: 18),
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onScan,
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Row(children: [
                  Container(width: 66, height: 66, decoration: BoxDecoration(color: AppColors.upshiftBlue, borderRadius: BorderRadius.circular(17)), child: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 34)),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Take attendance', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                    SizedBox(height: 4),
                    Text('Scan student QR codes and mark them present.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 14, height: 1.35)),
                  ])),
                  Icon(Icons.arrow_forward_ios_rounded, size: 17, color: AppColors.upshiftBlue),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text('Recent attendance', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          if (recent.isEmpty)
            const _EmptyCard(icon: Icons.event_available_rounded, title: 'No attendance yet', subtitle: 'Scan a student QR code to start today’s attendance.')
          else
            ...recent.map((row) {
              final student = AttendanceService.findStudent('${row['studentId']}');
              final stamp = DateTime.tryParse('${row['timestamp']}')?.toLocal();
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                    leading: _Avatar(initials: _initials(student?.name ?? 'Student'), color: AppColors.upshiftBlue),
                    title: Text(student?.name ?? '${row['studentId']}', style: TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(stamp == null ? 'Present' : 'Present • ${DateFormat('hh:mm a').format(stamp)}'),
                    trailing: _StatusChip(label: 'Present', color: AppColors.present, soft: AppColors.presentSoft),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  static String _initials(String name) {
    final p = name.trim().split(RegExp(r'\s+'));
    if (p.isEmpty) return '?';
    return p.length == 1 ? p.first.substring(0, 1).toUpperCase() : '${p.first[0]}${p.last[0]}'.toUpperCase();
  }
}

class _StatCard extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color, soft;
  const _StatCard({required this.label, required this.value, required this.icon, required this.color, required this.soft});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 112),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(16)),
                      child: Icon(icon, color: color, size: 28),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(value, style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: color, height: 1.05)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 15, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ),
      );
}

class _Avatar extends StatelessWidget {
  final String initials;
  final Color color;
  const _Avatar({required this.initials, required this.color});
  @override
  Widget build(BuildContext context) => CircleAvatar(backgroundColor: color.withValues(alpha: .12), foregroundColor: color, child: Text(initials, style: TextStyle(fontWeight: FontWeight.w900)));
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color, soft;
  const _StatusChip({required this.label, required this.color, required this.soft});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(30)), child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900)));
}

class _EmptyCard extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  const _EmptyCard({required this.icon, required this.title, required this.subtitle});
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(22), child: Column(children: [Icon(icon, size: 40, color: AppColors.upshiftBlue), const SizedBox(height: 10), Text(title, style: TextStyle(fontWeight: FontWeight.w900)), const SizedBox(height: 5), Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12))])));
}


class _SymmetricNavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SymmetricNavItem({required this.icon, required this.activeIcon, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.upshiftBlue : AppColors.muted;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? activeIcon : icon, color: color, size: 23),
            const SizedBox(height: 3),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: color)),
          ],
        ),
      ),
    );
  }
}

class _SymmetricScanItem extends StatelessWidget {
  final VoidCallback onTap;
  const _SymmetricScanItem({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [AppColors.upshiftBlue, AppColors.upshiftBlueDark]),
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: AppColors.upshiftBlue.withValues(alpha: .25), blurRadius: 8, offset: const Offset(0, 3))],
              ),
              child: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 23),
            ),
            const SizedBox(height: 2),
            Text('Scan', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.upshiftBlue)),
          ],
        ),
      ),
    );
  }
}

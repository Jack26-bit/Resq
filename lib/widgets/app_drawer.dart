import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../theme/colors.dart';

/// Reusable tactical drawer used across all shell screens.
class AppDrawer extends StatefulWidget {
  const AppDrawer({super.key, this.localPreview = false, this.pilot = false});

  final bool localPreview;
  final bool pilot;

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: C.surfaceLow,
      child: SafeArea(
        child: ListView(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 16, 16),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.asset(
                        'assets/images/echo_logo.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('RESQ',
                            style: TextStyle(
                                fontFamily: 'SpaceGrotesk',
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: Colors.white)),
                        Text('TACTICAL COMMAND',
                            style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 9,
                                letterSpacing: 2,
                                color: Color(0xFF666666))),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close,
                        color: Color(0xFF666666), size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(color: Color(0xFF2A2A2A), height: 1),
            const SizedBox(height: 16),

            // Data Transparency section
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text('SERVICES TRANSPARENCY',
                  style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      color: Color(0xFF666666))),
            ),
            const SizedBox(height: 12),
            _dataItem(
                Icons.gps_fixed, 'GPS', 'Check the live fix on the SOS screen'),
            _dataItem(Icons.cloud_outlined, 'Cloud sync',
                'Reports retry while the app is open'),
            _dataItem(
                Icons.bluetooth,
                'Nearby chat',
                widget.pilot
                    ? 'Pair phones to exchange offline alerts'
                    : 'Nearby delivery unavailable'),
            ListTile(
              leading: const Icon(Icons.contact_emergency_outlined),
              title: const Text('Emergency card & SOS queue'),
              subtitle: const Text('Saved contact and local pending reports'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).pushNamed('/readiness');
              },
            ),
            const Divider(color: Color(0xFF2A2A2A), height: 1),
            const SizedBox(height: 16),

            // ML Kit Tools
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text('ML KIT TOOLS',
                  style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      color: Color(0xFF666666))),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading:
                  const Icon(Icons.translate_rounded, color: C.info, size: 20),
              title: const Text('TRANSLATE',
                  style: TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: Colors.white)),
              subtitle: const Text('55+ languages · on-device',
                  style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10,
                      color: Color(0xFF888888))),
              trailing: const Icon(Icons.chevron_right,
                  color: Color(0xFF444444), size: 20),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).pushNamed('/translate');
              },
            ),

            const SizedBox(height: 16),
            const Divider(color: Color(0xFF2A2A2A), height: 1),
            const SizedBox(height: 16),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text('FAMILY SAFETY',
                  style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      color: Color(0xFF666666))),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: const Icon(Icons.group_add, color: C.primary, size: 20),
              title: const Text('ADD MEMBER',
                  style: TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: Colors.white)),
              subtitle: const Text('Sync to ResqNet cloud',
                  style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10,
                      color: Color(0xFF888888))),
              trailing: const Icon(Icons.chevron_right,
                  color: Color(0xFF444444), size: 20),
              onTap: () {
                Navigator.of(context).pop();
                _showAddFamilyMemberDialog(context);
              },
            ),
            if (widget.localPreview || widget.pilot) ...[
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacy and account data'),
                onTap: () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  navigator.pushNamed('/privacy');
                },
              ),
              ListTile(
                leading: const Icon(Icons.inbox_outlined),
                title: Text(
                    widget.pilot ? 'Responder inbox' : 'Test responder inbox'),
                subtitle: const Text('Authorized accounts only'),
                onTap: () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  navigator.pushNamed('/responder');
                },
              ),
              ListTile(
                leading: const Icon(Icons.school_outlined),
                title: const Text('SOS training simulation'),
                onTap: () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  navigator.pushNamed('/training');
                },
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(
                    widget.pilot ? 'Sign out' : 'Sign out of local preview'),
                onTap: () async {
                  final navigator = Navigator.of(context);
                  await FirebaseAuth.instance.signOut();
                  if (navigator.mounted)
                    navigator.popUntil((route) => route.isFirst);
                },
              ),
            ],
            // Footer version
            const Padding(
              padding: EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: C.onSurfaceVar, size: 16),
                  SizedBox(width: 8),
                  Expanded(
                      child: Text('ResQ · Delivery is not guaranteed',
                          style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 9,
                              letterSpacing: 1.5,
                              color: Color(0xFF666666)))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dataItem(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF555555), size: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: Colors.white)),
                Text(value,
                    style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10,
                        color: Color(0xFF888888))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAddFamilyMemberDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final relCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.surfaceLow,
        title: const Text('ADD FAMILY MEMBER',
            style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontWeight: FontWeight.w800,
                color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                  labelText: 'Name',
                  labelStyle: TextStyle(color: C.onSurfaceVar)),
            ),
            TextField(
              controller: phoneCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                  labelText: 'Phone',
                  labelStyle: TextStyle(color: C.onSurfaceVar)),
              keyboardType: TextInputType.phone,
            ),
            TextField(
              controller: relCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                  labelText: 'Relation',
                  labelStyle: TextStyle(color: C.onSurfaceVar)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child:
                const Text('CANCEL', style: TextStyle(color: C.onSurfaceVar)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: C.primary),
            onPressed: () async {
              final user = FirebaseAuth.instance.currentUser;
              if (user != null && nameCtrl.text.isNotEmpty) {
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(user.uid)
                    .collection('family')
                    .add({
                  'name': nameCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'relation': relCtrl.text.trim(),
                  'addedAt': FieldValue.serverTimestamp(),
                });
              }
              if (context.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('SAVE', style: TextStyle(color: Colors.black)),
          ),
        ],
      ),
    );
  }
}

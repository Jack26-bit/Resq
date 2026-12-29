import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import 'package:geolocator/geolocator.dart';
import '../theme/colors.dart';
import '../core/platform/bluetooth_mesh_support.dart';
import '../widgets/app_drawer.dart';
import 'package:image_picker/image_picker.dart';
import 'smart_scan_screen.dart';
import '../services/offline_mesh_service.dart';

class SosScreen extends StatefulWidget {
  const SosScreen({super.key, this.readLocation});

  final Future<Position?> Function()? readLocation;

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _desc = TextEditingController();
  String _selected = 'Medical';

  final ImagePicker _picker = ImagePicker();
  final List<XFile> _mediaFiles = [];

  final _types = ['Medical', 'Fire', 'Structural', 'Trapped'];

  // ML Kit Smart Scan results
  ScanResults? _scanResults;
  bool _hasScanData = false;
  bool _isSending = false;
  bool _allowMesh = false;
  Position? _currentPosition;
  bool _locating = true;
  @override
  void initState() {
    super.initState();
    unawaited(_loadLocation());
  }

  static Future<Position?> _readDeviceLocation() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      return null;
    }
    return Geolocator.getCurrentPosition(
      locationSettings:
          const LocationSettings(timeLimit: Duration(seconds: 12)),
    );
  }

  Future<void> _loadLocation() async {
    Position? position;
    try {
      position = await (widget.readLocation ?? _readDeviceLocation)();
    } catch (error) {
      debugPrint('SOS location unavailable: ${error.runtimeType}');
    }
    if (!mounted) return;
    setState(() {
      _currentPosition = position;
      _locating = false;
    });
  }

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  Future<void> _openSmartScan() async {
    final results = await Navigator.of(context).push<ScanResults>(
      MaterialPageRoute(builder: (_) => const SmartScanScreen()),
    );
    if (results != null && mounted) {
      setState(() {
        _scanResults = results;
        _hasScanData = true;
      });
      // Auto-fill the description with scan summary
      if (_desc.text.isEmpty) {
        _desc.text = results.summary;
      } else {
        _desc.text = '${_desc.text}\n\n[ML SCAN] ${results.summary}';
      }
      // Try to auto-select criticality from detections
      _autoSelectCriticality(results);
    }
  }

  void _autoSelectCriticality(ScanResults results) {
    for (final log in results.log) {
      final lower = log.toLowerCase();
      if (lower.contains('structural') || lower.contains('debris')) {
        setState(() => _selected = 'Structural');
        return;
      }
      if (lower.contains('person') || lower.contains('clothing')) {
        setState(() => _selected = 'Trapped');
        return;
      }
      if (lower.contains('supplies') || lower.contains('food')) {
        setState(() => _selected = 'Medical');
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: C.bg,
      drawer: const AppDrawer(),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 120),
              child: Column(
                children: [
                  const Text(
                    'Report SOS',
                    style: TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      fontWeight: FontWeight.w900,
                      fontSize: 48,
                      letterSpacing: -2,
                      color: Colors.white,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Prepare and save your emergency report',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                      color: C.onSurfaceVar,
                    ),
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    'ResQ is not an emergency dispatch service. Contact local emergency services directly when possible.',
                    style: TextStyle(color: C.onSurfaceVar),
                  ),
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).pushNamed('/readiness'),
                    icon: const Icon(Icons.fact_check_outlined),
                    label: const Text('Emergency card & SOS queue'),
                  ),
                  _locationCard(),
                  const SizedBox(height: 20),

                  // ── ML Kit Smart Scan Section ──
                  _smartScanSection(),
                  const SizedBox(height: 20),

                  // ── Scan Results (if available) ──
                  if (_hasScanData && _scanResults != null)
                    _scanResultsCard(),
                  if (_hasScanData) const SizedBox(height: 20),

                  _descriptionField(),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                          child: _mediaBtn(Icons.photo_camera, 'Add Images', _captureImage)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _mediaBtn(Icons.videocam, 'Record Video', _captureVideo)),
                    ],
                  ),
                  if (_mediaFiles.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _mediaFiles.map((file) {
                        return Chip(
                          label: Text(
                            file.name.length > 20 ? '${file.name.substring(0, 17)}...' : file.name,
                            style: const TextStyle(fontFamily: 'Inter', fontSize: 10, color: Colors.white),
                          ),
                          backgroundColor: C.surfaceHigh,
                          deleteIcon: const Icon(Icons.close, size: 14, color: Colors.white),
                          onDeleted: () {
                            setState(() => _mediaFiles.remove(file));
                          },
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 20),
                  _criticalitySection(),
                  if (supportsBluetoothMesh)
                    CheckboxListTile(
                      value: _allowMesh,
                      onChanged: _isSending ? null : (value) => setState(() => _allowMesh = value ?? false),
                      title: const Text('Also share with nearby peers'),
                      subtitle: const Text('This may expose report details and your location to nearby devices. Peer identity and receipt are not verified.'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  const SizedBox(height: 28),
                  GestureDetector(
                    onTap: _isSending ? null : _submitSOS,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      decoration: BoxDecoration(
                        color: _isSending ? C.surfaceHigh : C.primary,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: _isSending
                            ? []
                            : [
                                BoxShadow(
                                  color: Colors.white.withOpacity(0.1),
                                  blurRadius: 50,
                                )
                              ],
                      ),
                      child: _isSending
                          ? const Center(
                              child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  color: C.primary,
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Send SOS',
                                  style: TextStyle(
                                    fontFamily: 'SpaceGrotesk',
                                    fontWeight: FontWeight.w900,
                                    fontSize: 22,
                                    color: C.onPrimary,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Icon(Icons.send, color: C.onPrimary, size: 22),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'The app saves your report on this device and attempts delivery.',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10,
                      letterSpacing: 1.5,
                      color: C.outline,
                      height: 1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── ML Kit Smart Scan Button ──────────────────────────────────────────────
  Widget _smartScanSection() {
    return GestureDetector(
      onTap: _openSmartScan,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            colors: [
              const Color(0xFF00E5FF).withOpacity(0.12),
              const Color(0xFF00E5FF).withOpacity(0.04),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: const Color(0xFF00E5FF).withOpacity(0.2),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF00E5FF).withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.radar_rounded,
                  color: Color(0xFF00E5FF), size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'SMART SCAN',
                        style: TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          letterSpacing: 1,
                          color: Color(0xFF00E5FF),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF00E5FF).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'ML KIT',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                            color: Color(0xFF00E5FF),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _hasScanData
                        ? 'Scan complete — ${_scanResults!.detections.length} object(s) detected'
                        : 'Scan environment to auto-detect hazards',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      color: _hasScanData
                          ? const Color(0xFF34C759)
                          : C.onSurfaceVar,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              _hasScanData ? Icons.check_circle : Icons.chevron_right,
              color:
                  _hasScanData ? const Color(0xFF34C759) : const Color(0xFF00E5FF),
              size: 24,
            ),
          ],
        ),
      ),
    );
  }

  // ── Scan Results Card ─────────────────────────────────────────────────────
  Widget _scanResultsCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: C.surfaceLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.analytics_outlined,
                  color: Color(0xFF00E5FF), size: 16),
              const SizedBox(width: 8),
              const Text(
                'DETECTION RESULTS',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.5,
                  color: Color(0xFF00E5FF),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  setState(() {
                    _scanResults = null;
                    _hasScanData = false;
                  });
                },
                child: const Icon(Icons.close, color: C.outline, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ..._scanResults!.log.take(5).map(
                (entry) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF00E5FF),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          entry,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: C.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          if (_scanResults!.log.length > 5)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '+${_scanResults!.log.length - 5} more detection(s)',
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  color: C.outline,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _locationCard() {
    final position = _currentPosition;
    final coordinates = position == null
        ? null
        : '${position.latitude.abs().toStringAsFixed(4)} ${position.latitude < 0 ? 'S' : 'N'}, '
            '${position.longitude.abs().toStringAsFixed(4)} ${position.longitude < 0 ? 'W' : 'E'}';
    final status = _locating
        ? 'Checking location…'
        : coordinates ?? 'Location unavailable';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: C.surfaceLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Location', style: TextStyle(color: C.outline)),
          const SizedBox(height: 4),
          Semantics(
            liveRegion: true,
            child: Text(status,
                style: const TextStyle(color: Colors.white, fontSize: 17)),
          ),
          if (!_locating && position == null) ...[
            const SizedBox(height: 4),
            const Text(
              'You can still save a report without GPS. Add a location in the description if you know it.',
              style: TextStyle(color: C.onSurfaceVar),
            ),
            TextButton(
              onPressed: () {
                setState(() => _locating = true);
                unawaited(_loadLocation());
              },
              child: const Text('Retry location'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _descriptionField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'DESCRIBE YOUR SITUATION',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.5,
              color: C.outline,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: C.surfaceLow,
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.all(20),
          child: TextField(
            controller: _desc,
            maxLines: 5,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w500,
              fontSize: 16,
              color: C.onSurface,
            ),
            decoration: const InputDecoration(
              hintText:
                  'Medical emergency, structural collapse, or immediate threat...',
              hintStyle: TextStyle(color: C.outlineVar, fontSize: 15),
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ),
      ],
    );
  }

  Widget _criticalitySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            'CRITICALITY LEVEL',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.5,
              color: C.outline,
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _types.map((t) {
            final sel = _selected == t;
            return GestureDetector(
              onTap: () => setState(() => _selected = t),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: sel ? C.error : C.surfaceHigh,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: sel
                      ? [
                          BoxShadow(
                            color: C.error.withOpacity(0.1),
                            blurRadius: 12,
                          )
                        ]
                      : null,
                ),
                child: Text(
                  t.toUpperCase(),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    color: sel ? C.onError : C.onSurface,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Future<void> _captureImage() async {
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.camera);
      if (image != null && mounted) {
        setState(() {
          _mediaFiles.add(image);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error capturing image: $e', style: const TextStyle(color: Colors.white)), backgroundColor: C.error));
      }
    }
  }

  Future<void> _captureVideo() async {
    try {
      final XFile? video = await _picker.pickVideo(source: ImageSource.camera);
      if (video != null && mounted) {
        setState(() {
          _mediaFiles.add(video);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error capturing video: $e', style: const TextStyle(color: Colors.white)), backgroundColor: C.error));
      }
    }
  }

  Widget _mediaBtn(IconData icon, String label, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 32),
        decoration: BoxDecoration(
          color: C.surfaceHigh,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 32),
            const SizedBox(height: 10),
            Text(
              label.toUpperCase(),
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
                color: C.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitSOS() async {
    if (_isSending) return;
    setState(() => _isSending = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      final position = _currentPosition;
      final data = {
        'ownerUid': user?.uid,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
        'description': _desc.text,
        'criticality': _selected,
        'location': position == null
            ? null
            : {'latitude': position.latitude, 'longitude': position.longitude},
        'ml_scan_data': _hasScanData && _scanResults != null
            ? {'summary': _scanResults!.summary, 'log': _scanResults!.log}
            : null,
        'status': 'PENDING_RESPONSE',
      };
      final files = <Map<String, String>>[];
      const maxMediaBytes = 20 * 1024 * 1024;
      var totalBytes = 0;
      for (final file in List<XFile>.of(_mediaFiles)) {
        totalBytes += await file.length();
        if (totalBytes > maxMediaBytes) {
          throw StateError('Attachments must total 20 MB or less.');
        }
        final name = file.name.toLowerCase();
        final contentType = file.mimeType ??
            switch (name.split('.').last) {
              'mp4' || 'm4v' => 'video/mp4',
              'mov' => 'video/quicktime',
              'webm' => 'video/webm',
              'png' => 'image/png',
              'heic' => 'image/heic',
              'heif' => 'image/heif',
              'webp' => 'image/webp',
              'gif' => 'image/gif',
              'jpg' || 'jpeg' => 'image/jpeg',
              _ => throw StateError('Unsupported attachment type: ${file.name}'),
            };
        files.add({
          'name': file.name,
          'contentType': contentType,
          'bytes': base64Encode(await file.readAsBytes()),
        });
      }

      final service = OfflineMeshService();
      await service.queueSosReport(const Uuid().v4(), {
        ...data,
        'queuedMedia': files,
      });
      unawaited(service.syncOfflineData());
      if (_allowMesh) {
        // Never broadcast account identifiers or ML scan data to unknown peers.
        unawaited(service.broadcastSos({
          'timestamp': data['timestamp'],
          'description': data['description'],
          'criticality': data['criticality'],
          'location': data['location'],
        }));
      }

      if (!mounted) return;
      setState(() {
        _desc.clear();
        _allowMesh = false;
        _mediaFiles.clear();
        _hasScanData = false;
        _scanResults = null;
      });
      _showQueued(context, hasLocation: position != null);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save SOS: $error'),
            backgroundColor: C.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _showQueued(BuildContext context, {required bool hasLocation}) {
    final detail = 'Your SOS was saved on this device. ResQ will retry '
        'sending it while the app is open. Delivery has not been confirmed. You can check the device queue from the emergency card.'
        '${hasLocation ? '' : '\n\nGPS location was unavailable.'}';

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: C.surfaceMid,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Text(
          'SOS SAVED',
          style: TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontWeight: FontWeight.w900,
            color: C.primary,
          ),
        ),
        content: Text(
          detail,
          style: const TextStyle(
            fontFamily: 'Inter',
            color: C.onSurfaceVar,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
            },
            child: const Text(
              'ACKNOWLEDGE',
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontWeight: FontWeight.w700,
                color: C.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

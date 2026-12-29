import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import 'package:geolocator/geolocator.dart';

import '../theme/colors.dart';
import '../services/sos_outbox.dart';
import '../widgets/app_drawer.dart';

import 'package:image_picker/image_picker.dart';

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

  bool _isSending = false;
  bool _includeApprox = false;
  Position? _currentPosition;
  bool _locating = false;
  @override
  void initState() {
    super.initState();
    if (widget.readLocation != null) {
      _locating = true;
      unawaited(_loadLocation());
    }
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
      locationSettings: const LocationSettings(
        timeLimit: Duration(seconds: 12),
      ),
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
                    onPressed: () =>
                        Navigator.of(context).pushNamed('/readiness'),
                    icon: const Icon(Icons.fact_check_outlined),
                    label: const Text('Emergency card & SOS queue'),
                  ),
                  _locationCard(),
                  const SizedBox(height: 20),

                  const Text(
                    'Smart Scan is unavailable pending provider and privacy validation.',
                  ),
                  const SizedBox(height: 12),
                  _descriptionField(),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _mediaBtn(
                          Icons.photo_camera,
                          'Add Images',
                          _captureImage,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _mediaBtn(
                          Icons.videocam,
                          'Record Video',
                          _captureVideo,
                        ),
                      ),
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
                            file.name.length > 20
                                ? '${file.name.substring(0, 17)}...'
                                : file.name,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 10,
                              color: Colors.white,
                            ),
                          ),
                          backgroundColor: C.surfaceHigh,
                          deleteIcon: const Icon(
                            Icons.close,
                            size: 14,
                            color: Colors.white,
                          ),
                          onDeleted: () {
                            setState(() => _mediaFiles.remove(file));
                          },
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 20),
                  _criticalitySection(),
                  const Text(
                    'Nearby delivery is unavailable in this phase. No peer receipt is claimed.',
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
                                ),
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

  Widget _locationCard() {
    final position = _currentPosition;
    final fix = position == null
        ? null
        : approximateFix(
            position.latitude,
            position.longitude,
            position.accuracy,
            position.timestamp,
            DateTime.now(),
          );
    final status = _locating
        ? 'Checking location…'
        : fix == null
        ? 'Location unavailable'
        : 'Approximate fix available (±${position!.accuracy.round()} m)';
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
            child: Text(
              status,
              style: const TextStyle(color: Colors.white, fontSize: 17),
            ),
          ),
          if (!_locating) ...[
            const SizedBox(height: 4),
            const Text(
              'You can still save a report without GPS. Add a location in the description if you know it.',
              style: TextStyle(color: C.onSurfaceVar),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  _locating = true;
                  _includeApprox = false;
                });
                unawaited(_loadLocation());
              },
              child: const Text('Retry location / Refresh'),
            ),
            CheckboxListTile(
              title: const Text('Include approximate location'),
              subtitle: const Text(
                'Off by default; rounded to 0.01 degrees. Old or poor fixes are omitted.',
              ),
              value: _includeApprox && fix != null,
              onChanged: fix == null
                  ? null
                  : (value) => setState(() => _includeApprox = value ?? false),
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
              hintText: 'Medical emergency, structural collapse, or immediate threat...',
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: sel ? C.error : C.surfaceHigh,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: sel
                      ? [
                          BoxShadow(
                            color: C.error.withOpacity(0.1),
                            blurRadius: 12,
                          ),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error capturing image: $e',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: C.error,
          ),
        );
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error capturing video: $e',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: C.error,
          ),
        );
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
      if (user == null) throw StateError('A device profile is required.');
      final position = _currentPosition;
      Map<String, double>? location() => !_includeApprox || position == null
          ? null
          : approximateFix(
              position.latitude,
              position.longitude,
              position.accuracy,
              position.timestamp,
              DateTime.now(),
            );
      final reviewed = location();
      final description = _desc.text.trim();
      if (description.length > 4096)
        throw StateError('Description must be 4096 characters or fewer.');
      final type = _selected;
      final media = List<XFile>.of(_mediaFiles);
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Review report'),
          scrollable: true,
          content: Text(
            'Type: $type\nDescription: $description\nLocation: ${reviewed == null ? 'omitted' : 'approximate $reviewed (omitted if expired)'}\nAttachments: ${media.length}\nSave locally, then retry cloud persistence for up to 24 hours. No peer or responder receipt. No official dispatch.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save locally'),
            ),
          ],
        ),
      );
      if (ok != true ||
          !mounted ||
          FirebaseAuth.instance.currentUser?.uid != user.uid)
        return;
      final data = <String, dynamic>{
        'ownerUid': user.uid,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
        'description': description,
        'criticality': type,
        'location': location(),
        'ml_scan_data': null,
        'status': 'PENDING_RESPONSE',
      };
      final files = <Map<String, String>>[];
      const maxMediaBytes = 20 * 1024 * 1024;
      var totalBytes = 0;
      for (final file in media) {
        totalBytes += await file.length();
        if (totalBytes > maxMediaBytes) {
          throw StateError('Attachments must total 20 MB or less.');
        }
        final name = file.name.toLowerCase();
        final contentType =
            file.mimeType ??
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
              _ => throw StateError(
                'Unsupported attachment type: ${file.name}',
              ),
            };
        files.add({
          'name': file.name,
          'contentType': contentType,
          'bytes': base64Encode(await file.readAsBytes()),
        });
      }

      if (!mounted || FirebaseAuth.instance.currentUser?.uid != user.uid)
        return;
      data['location'] = location();
      final service = OfflineMeshService();
      await service.queueSosReport(const Uuid().v4(), {
        ...data,
        'queuedMedia': files,
      });
      unawaited(service.syncOfflineData());
      if (!mounted) return;
      setState(() {
        _desc.clear();
        _includeApprox = false;
        _mediaFiles.clear();
      });
      _showQueued(context, hasLocation: data['location'] != null);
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
    final detail =
        'Your SOS was saved on this device. ResQ will retry '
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

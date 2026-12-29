import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:image_picker/image_picker.dart';

import '../services/ml_image_labeler.dart';

class LocalImageScanScreen extends StatefulWidget {
  const LocalImageScanScreen({super.key});

  @override
  State<LocalImageScanScreen> createState() => _LocalImageScanScreenState();
}

class _LocalImageScanScreenState extends State<LocalImageScanScreen> {
  final _picker = ImagePicker();
  final _model = MlImageLabeler();
  Uint8List? _photo;
  List<ImageLabel>? _labels;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _recoverImage();
  }

  Future<void> _recoverImage() async {
    await _run(() async {
      final recovered = await _picker.retrieveLostData();
      if (recovered.exception case final error?) throw error;
      return recovered.files?.firstOrNull;
    });
  }

  Future<void> _run(Future<XFile?> Function() getPhoto) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final photo = await getPhoto();
      if (photo == null || !mounted) return;
      setState(() {
        _photo = null;
        _labels = null;
      });
      if (await photo.length() > 12 * 1024 * 1024) {
        if (mounted) setState(() => _error = 'Choose a photo under 12 MB.');
        return;
      }
      final image = await photo.readAsBytes();
      if (!mounted) return;
      setState(() => _photo = image);
      final labels = await _model.processImageFile(photo.path);
      if (!mounted) return;
      labels.sort((a, b) => b.confidence.compareTo(a.confidence));
      setState(() => _labels = labels.take(8).toList());
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.code == 'camera_access_denied'
          ? 'Camera access was denied. Choose a photo or allow camera access in settings.'
          : 'This photo or the on-device model could not be opened.');
    } catch (_) {
      if (mounted) setState(() => _error = 'Photo analysis failed. Try a different photo.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      } else {
        _model.dispose();
      }
    }
  }

  void _pick(ImageSource source) => _run(() => _picker.pickImage(
    source: source,
    maxWidth: 1600,
    maxHeight: 1600,
  ));

  @override
  void dispose() {
    if (!_busy) _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Smart Scan')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Choose a photo to get general labels from Google ML Kit. '
              'ResQ processes the photo on this device. Check labels before using them.'),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : () => _pick(ImageSource.camera),
            icon: const Icon(Icons.camera_alt_outlined),
            label: const Text('Take a photo'),
          ),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _pick(ImageSource.gallery),
            icon: const Icon(Icons.photo_outlined),
            label: const Text('Choose a photo'),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_photo case final photo?)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  photo,
                  height: 210,
                  fit: BoxFit.contain,
                  cacheWidth: 900,
                  semanticLabel: 'Selected photo',
                  errorBuilder: (_, __, ___) =>
                      const Text('Photo preview is unavailable.'),
                ),
              ),
            ),
          if (_error case final error?) Semantics(liveRegion: true, child: Text(error)),
          if (_labels case final labels?)
            Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(labels.isEmpty ? 'No labels found.' : 'Suggested labels',
                      style: Theme.of(context).textTheme.titleMedium),
                  for (final label in labels)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(label.label),
                      subtitle: Text('Model confidence ${(label.confidence * 100).round()}%'),
                    ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

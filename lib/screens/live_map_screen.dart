import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'report_receipt.dart';
import 'nearby_places_screen.dart' show openMapsSearch;

/// Experimental owner-only report list. Map tiles require a separate explicit
/// action; there is no GPS request, invented location, or responder claim.
class LiveMapScreen extends StatelessWidget {
  const LiveMapScreen({super.key, this.localPreview = false});
  final bool localPreview;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My reports')),
    body: StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        final user = snapshot.data;
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (user == null)
          return const Center(child: Text('Device session required.'));
        return _OwnerReports(
          key: ValueKey(user.uid),
          uid: user.uid,
          localPreview: localPreview,
        );
      },
    ),
  );
}

class _OwnerReports extends StatefulWidget {
  const _OwnerReports({
    super.key, required this.uid, required this.localPreview,
  });
  final String uid;
  final bool localPreview;
  @override
  State<_OwnerReports> createState() => _OwnerReportsState();
}

class _OwnerReportsState extends State<_OwnerReports> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _reports;
  bool _showTiles = false;

  @override
  void initState() {
    super.initState();
    _reports = FirebaseFirestore.instance
        .collection('sos_reports')
        .where('ownerUid', isEqualTo: widget.uid)
        .orderBy('timestamp', descending: true)
        .limit(50)
        .snapshots(includeMetadataChanges: true);
  }

  LatLng? _location(Map<String, dynamic> data) {
    final location = data['location'];
    if (location is! Map) return null;
    final lat = location['latitude'];
    final lng = location['longitude'];
    if (lat is! num ||
        lng is! num ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat.abs() > 90 ||
        lng.abs() > 180) return null;
    return LatLng(lat.toDouble(), lng.toDouble());
  }

  @override
  Widget build(
    BuildContext context,
  ) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _reports,
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return const Center(
              child: Text('Reports unavailable. Reopen to retry.'),
            );
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final metadata = snapshot.data!.metadata;
          final docs = snapshot.data!.docs
              .where((doc) => doc.data()['ownerUid'] == widget.uid)
              .toList();
          final locations = <Marker>{
            for (final doc in docs)
              if (_location(doc.data()) != null)
                Marker(
                  markerId: MarkerId(doc.id),
                  position: _location(doc.data())!,
                  infoWindow: const InfoWindow(title: 'Saved report location'),
                ),
          };
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Your saved reports. Responder actions do not dispatch official help.',
              ),
            ),
          if (locations.isNotEmpty && (kIsWeb || widget.localPreview))
            const Text(
              'Map tiles are disabled in the local preview and on web pending authorized provider configuration.',
            ),
          if (locations.isNotEmpty && !kIsWeb && !widget.localPreview) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => setState(() => _showTiles = !_showTiles),
              child: Text(
                _showTiles ? 'Hide map tiles' : 'Enable optional map tiles',
              ),
              const SizedBox(height: 12),
              if (docs.isEmpty)
                const Text(
                  'No records in this snapshot. This is not proof that there are no incidents.',
                ),
              for (final doc in docs)
                Card(
                  key: ValueKey(doc.id),
                  child: ListTile(
                    title:
                        Text(doc.data()['criticality']?.toString() ?? 'Report'),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${doc.metadata.hasPendingWrites ? 'Local write pending' : doc.metadata.isFromCache ? 'Cached report' : 'Stored by the service'}\nReport ID: ${doc.id}\n${_location(doc.data()) == null ? 'No location included' : 'Saved location; may be historical'}',
                        ),
                        if ((widget.localPreview || widget.pilot) &&
                            !doc.metadata.hasPendingWrites)
                          ReportReceiptStatus(doc.id),
                        if (widget.pilot || widget.localPreview)
                          if (_location(doc.data()) case final point?)
                            TextButton.icon(
                              onPressed: () => openMapsSearch(
                                context,
                                '${point.latitude},${point.longitude}',
                                discloseLocation: true,
                              ),
                              icon: const Icon(Icons.open_in_new),
                              label: const Text('Open saved location in Maps'),
                            ),
                      ],
                    ),
                  ),
                ),
              if (locations.isNotEmpty &&
                  !kIsWeb &&
                  !widget.localPreview &&
                  !widget.pilot) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => setState(() => _showTiles = !_showTiles),
                  child: Text(
                    _showTiles ? 'Hide map tiles' : 'Enable optional map tiles',
                  ),
                ),
                const Text(
                  'Map tiles use the configured Google Maps provider and may require connectivity. They do not read your current GPS.',
                ),
                if (_showTiles)
                  SizedBox(
                    height: 280,
                    child: GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: locations.first.position,
                        zoom: 10,
                      ),
                      markers: locations,
                      myLocationEnabled: false,
                      myLocationButtonEnabled: false,
                      mapToolbarEnabled: false,
                    ),
                  ),
              ],
            ],
          );
        },
      );
}

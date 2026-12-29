import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> openMapsSearch(BuildContext context, String query,
    {bool discloseLocation = false}) async {
  if (discloseLocation) {
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Share this location with Google Maps?'),
        content: const Text('Google Maps receives the location when it opens.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Open Maps')),
        ],
      ),
    );
    if (approved != true || !context.mounted) return;
  }
  try {
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // Provide the same retry state for a missing app or failed launch.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open Maps. Try again.')),
    );
  }
}

class PilotPlacesScreen extends StatelessWidget {
  const PilotPlacesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Nearby places')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                  'Open a place search in Google Maps. Call ahead to confirm hours and availability.'),
              const SizedBox(height: 12),
              for (final place in const [
                'Hospitals',
                'Pharmacies',
                'Groceries',
                'Food'
              ])
                ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: Text(place),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () => openMapsSearch(context, '$place near me'),
                ),
            ],
          ),
        ),
      );
}

class NearbyPlacesScreen extends StatefulWidget {
  const NearbyPlacesScreen({super.key});

  @override
  State<NearbyPlacesScreen> createState() => _NearbyPlacesScreenState();
}

typedef _Place = ({String name, String category, LatLng point});

class _NearbyPlacesScreenState extends State<NearbyPlacesScreen> {
  static const _banjaraLayout = LatLng(13.038, 77.665);
  static const _categories = [
    'All',
    'Shops',
    'Clothing',
    'Groceries',
    'Food',
    'Pharmacy',
    'Services'
  ];
  final _map = MapController();
  final _client = http.Client();
  List<_Place> _places = [];
  LatLng _center = _banjaraLayout;
  String _category = 'All';
  bool _usingLocation = false;
  bool _loading = true;
  bool _mapReady = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPlaces();
  }

  @override
  void dispose() {
    _client.close();
    _map.dispose();
    super.dispose();
  }

  Future<void> _loadPlaces() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final endpoint = kIsWeb
          ? Uri.base.resolve('/api/places')
          : Uri.http('127.0.0.1:8082', '/api/places');
      final uri = endpoint.replace(queryParameters: {
        'lat': _center.latitude.toStringAsFixed(3),
        'lon': _center.longitude.toStringAsFixed(3),
      });
      final response =
          await _client.get(uri).timeout(const Duration(seconds: 16));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      if (response.statusCode != 200) {
        setState(() => _error =
            body['error'] as String? ?? 'The place directory is unavailable.');
        return;
      }
      setState(() => _places = [
            for (final place in body['places'] as List)
              (
                name: place['name'] as String,
                category: place['category'] as String,
                point: LatLng((place['lat'] as num).toDouble(),
                    (place['lon'] as num).toDouble())
              ),
          ]);
    } catch (_) {
      if (mounted) {
        setState(() =>
            _error = 'The place directory is unavailable. Try again shortly.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _locate() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (!kIsWeb) {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          throw StateError('Location permission was not granted.');
        }
      }
      final fix = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 15)),
      );
      if (!mounted) return;
      _moveTo(
          LatLng(double.parse(fix.latitude.toStringAsFixed(3)),
              double.parse(fix.longitude.toStringAsFixed(3))),
          true);
      await _loadPlaces();
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error =
              'Location is unavailable. Check location permissions or browse the displayed map.';
        });
      }
    }
  }

  void _moveTo(LatLng point, bool usingLocation) {
    setState(() {
      _center = point;
      _usingLocation = usingLocation;
      _places = [];
    });
    if (_mapReady) _map.move(point, 15);
  }

  IconData _placeIcon(String category) => switch (category) {
        'Clothing' => Icons.checkroom_outlined,
        'Groceries' => Icons.local_grocery_store_outlined,
        'Food' => Icons.restaurant_outlined,
        'Pharmacy' || 'Services' => Icons.local_pharmacy_outlined,
        _ => Icons.storefront_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final listed = _places
        .where((place) => _category == 'All' || place.category == _category)
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Nearby places')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Text(
                  _usingLocation
                      ? 'Near your location'
                      : 'Banjara Layout, Bengaluru',
                  style: theme.textTheme.titleLarge),
              const SizedBox(height: 6),
              const Text(
                  'Nearby search shares an approximate area with OpenStreetMap services. Listings can change.'),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                OutlinedButton.icon(
                  onPressed: _loading ? null : _locate,
                  icon: const Icon(Icons.my_location),
                  label: const Text('Use my location'),
                ),
                if (_usingLocation)
                  TextButton(
                      onPressed: _loading
                          ? null
                          : () {
                              _moveTo(_banjaraLayout, false);
                              _loadPlaces();
                            },
                      child: const Text('Banjara Layout')),
              ]),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 285,
                  child: FlutterMap(
                    mapController: _map,
                    options: MapOptions(
                        initialCenter: _center,
                        initialZoom: 15,
                        maxZoom: 19,
                        interactionOptions: const InteractionOptions(
                            flags:
                                InteractiveFlag.all & ~InteractiveFlag.rotate),
                        onMapReady: () => _mapReady = true),
                    children: [
                      TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.example.resqnet_ai'),
                      MarkerLayer(markers: [
                        Marker(
                            point: _center,
                            child: Icon(Icons.my_location,
                                color: theme.colorScheme.primary)),
                        for (final place in listed)
                          Marker(
                              point: place.point,
                              width: 32,
                              height: 32,
                              child: Tooltip(
                                  message: place.name,
                                  child: Icon(_placeIcon(place.category),
                                      color: const Color(0xff244c86),
                                      size: 23))),
                      ]),
                      SimpleAttributionLayer(
                        builder: (_) => Semantics(
                          link: true,
                          child: GestureDetector(
                            onTap: () => launchUrl(Uri.https(
                                'www.openstreetmap.org', '/copyright')),
                            child: const Text('© OpenStreetMap contributors'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                for (final category in _categories)
                  ChoiceChip(
                      label: Text(category),
                      selected: _category == category,
                      onSelected: (_) => setState(() => _category = category)),
              ]),
              const SizedBox(height: 8),
              if (_loading)
                const LinearProgressIndicator(
                    semanticsLabel: 'Searching nearby places')
              else if (_error case final error?) ...[
                Text(error),
                TextButton(
                    onPressed: _loadPlaces,
                    child: const Text('Retry place search')),
              ] else if (listed.isEmpty)
                const Text(
                    'No mapped places in this category were found nearby.'),
              for (final place in listed)
                ListTile(
                  leading: Icon(_placeIcon(place.category)),
                  title: Text(place.name),
                  subtitle: Text(place.category),
                  onTap: () {
                    if (_mapReady) _map.move(place.point, 17);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

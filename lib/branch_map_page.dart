import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class _RouteStepItem {
  final String instruction;
  final String streetName;
  final double distanceMeters;
  final IconData icon;
  final LatLng location;

  const _RouteStepItem({
    required this.instruction,
    required this.streetName,
    required this.distanceMeters,
    required this.icon,
    required this.location,
  });
}

Future<Position?> _acquireCurrentPosition(BuildContext context, {bool showError = true}) async {
  try {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      if (showError && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Aktifkan GPS / Layanan Lokasi HP Anda terlebih dahulu.')));
      }
      return null;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      if (showError && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Izin lokasi ditolak. Aktifkan izin lokasi di pengaturan aplikasi.')));
      }
      return null;
    }
    return await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high));
  } catch (e) {
    if (showError && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal membaca GPS: $e')));
    }
    return null;
  }
}

String formatDistanceLabel(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  return '${(meters / 1000).toStringAsFixed(2)} km';
}

String formatDurationLabel(double seconds) {
  final mins = (seconds / 60).round();
  if (mins < 60) return '${mins < 1 ? 1 : mins} mnt';
  final h = mins ~/ 60;
  final m = mins % 60;
  return '${h}j ${m}m';
}

// ============================================================================
// HALAMAN NAVIGASI & RUTE OPENSTREETMAP CABANG
// ============================================================================
class BranchNavigationPage extends StatefulWidget {
  final BranchItem branch;
  final AppDataController? ctrl;

  const BranchNavigationPage({super.key, required this.branch, this.ctrl});

  @override
  State<BranchNavigationPage> createState() => _BranchNavigationPageState();
}

class _BranchNavigationPageState extends State<BranchNavigationPage> {
  final MapController _mapCtrl = MapController();
  StreamSubscription<Position>? _posSub;

  LatLng? _userLatLng;
  List<LatLng> _routePoints = [];
  List<_RouteStepItem> _steps = [];
  double? _routeDistanceMeters;
  double? _routeDurationSeconds;
  double? _straightDistanceMeters;

  String _profile = 'driving';
  bool _loadingGps = false;
  bool _loadingRoute = false;
  bool _liveNavigating = false;
  bool _showStepsSheet = true;
  String? _routeError;

  LatLng get _branchPoint => LatLng(widget.branch.latitude, widget.branch.longitude);

  @override
  void initState() {
    super.initState();
    _initLocationAndRoute();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _mapCtrl.dispose();
    super.dispose();
  }

  Future<void> _initLocationAndRoute() async {
    setState(() => _loadingGps = true);
    final pos = await _acquireCurrentPosition(context, showError: true);
    if (!mounted) return;
    setState(() => _loadingGps = false);
    if (pos != null) {
      final userPt = LatLng(pos.latitude, pos.longitude);
      _updateUserPoint(userPt, fitCamera: true);
      await _fetchOsrmRoute();
    }
  }

  void _updateUserPoint(LatLng pt, {bool fitCamera = false}) {
    final straight = const Distance().as(LengthUnit.Meter, pt, _branchPoint).toDouble();
    setState(() {
      _userLatLng = pt;
      _straightDistanceMeters = straight;
    });
    if (fitCamera && mounted) {
      final midLat = (pt.latitude + _branchPoint.latitude) / 2;
      final midLng = (pt.longitude + _branchPoint.longitude) / 2;
      final zoom = straight > 20000 ? 10.5 : (straight > 5000 ? 12.5 : 14.2);
      _mapCtrl.move(LatLng(midLat, midLng), zoom);
    }
  }

  Future<void> _toggleLiveNavigation() async {
    if (_liveNavigating) {
      await _posSub?.cancel();
      _posSub = null;
      if (mounted) setState(() => _liveNavigating = false);
      return;
    }

    if (_userLatLng == null) {
      await _initLocationAndRoute();
      if (_userLatLng == null) return;
    }

    setState(() => _liveNavigating = true);
    _mapCtrl.move(_userLatLng!, 16.5);

    _posSub?.cancel();
    _posSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 10),
    ).listen((pos) {
      if (!mounted) return;
      final nextPt = LatLng(pos.latitude, pos.longitude);
      _updateUserPoint(nextPt);
      _mapCtrl.move(nextPt, _mapCtrl.camera.zoom < 15.5 ? 16.2 : _mapCtrl.camera.zoom);
      _fetchOsrmRoute(silent: true);
    });
  }

  Future<void> _fetchOsrmRoute({bool silent = false}) async {
    if (_userLatLng == null) return;
    if (!silent) {
      setState(() {
        _loadingRoute = true;
        _routeError = null;
      });
    }

    final u = _userLatLng!;
    final b = _branchPoint;
    final uri = Uri.parse(
      'https://router.project-osrm.org/route/v1/$_profile/${u.longitude},${u.latitude};${b.longitude},${b.latitude}?overview=full&geometries=geojson&steps=true',
    );

    try {
      final resp = await http.get(uri, headers: {'User-Agent': '2SMemberApp/1.0'}).timeout(const Duration(seconds: 12));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final routes = (data['routes'] as List?) ?? [];
        if (routes.isNotEmpty) {
          final r0 = routes.first as Map<String, dynamic>;
          final coords = ((r0['geometry'] as Map)['coordinates'] as List?) ?? [];
          final pts = coords.map((c) {
            final arr = c as List;
            return LatLng((arr[1] as num).toDouble(), (arr[0] as num).toDouble());
          }).toList();

          final parsedSteps = <_RouteStepItem>[];
          final legs = (r0['legs'] as List?) ?? [];
          if (legs.isNotEmpty) {
            final rawSteps = ((legs.first as Map)['steps'] as List?) ?? [];
            for (final st in rawSteps) {
              final sMap = st as Map<String, dynamic>;
              final maneuver = (sMap['maneuver'] as Map?) ?? {};
              final type = (maneuver['type'] ?? '').toString();
              final modifier = (maneuver['modifier'] ?? '').toString();
              final loc = (maneuver['location'] as List?) ?? [b.longitude, b.latitude];
              final street = (sMap['name'] ?? '').toString();
              final dist = ((sMap['distance'] ?? 0) as num).toDouble();
              final translated = _translateManeuver(type, modifier, street);
              parsedSteps.add(_RouteStepItem(
                instruction: translated.$1,
                streetName: street,
                distanceMeters: dist,
                icon: translated.$2,
                location: LatLng((loc[1] as num).toDouble(), (loc[0] as num).toDouble()),
              ));
            }
          }

          if (!mounted) return;
          setState(() {
            _routePoints = pts;
            _steps = parsedSteps;
            _routeDistanceMeters = ((r0['distance'] ?? 0) as num).toDouble();
            _routeDurationSeconds = ((r0['duration'] ?? 0) as num).toDouble();
            _loadingRoute = false;
            _routeError = null;
          });
          return;
        }
      }
      if (mounted && !silent) {
        setState(() {
          _loadingRoute = false;
          _routeError = 'Rute jalan tidak ditemukan, menampilkan jarak garis lurus.';
          _routePoints = [u, b];
        });
      }
    } catch (_) {
      if (mounted && !silent) {
        setState(() {
          _loadingRoute = false;
          _routeError = 'Gagal memuat rute OSRM (cek internet), menampilkan jarak langsung.';
          _routePoints = [u, b];
        });
      }
    }
  }

  (String, IconData) _translateManeuver(String type, String modifier, String street) {
    final road = street.trim().isNotEmpty ? ' ke $street' : '';
    if (type == 'depart') return ('Mulai perjalanan$road', Icons.my_location);
    if (type == 'arrive') return ('Tiba di ${widget.branch.name}', Icons.flag_rounded);
    if (type == 'roundabout' || type == 'rotary') return ('Masuk bundaran$road', Icons.roundabout_right);
    if (modifier.contains('sharp right') || modifier.contains('right')) return ('Belok kanan$road', Icons.turn_right);
    if (modifier.contains('slight right')) return ('Serong kanan$road', Icons.turn_slight_right);
    if (modifier.contains('sharp left') || modifier.contains('left')) return ('Belok kiri$road', Icons.turn_left);
    if (modifier.contains('slight left')) return ('Serong kiri$road', Icons.turn_slight_left);
    if (modifier.contains('uturn')) return ('Putar balik$road', Icons.u_turn_left);
    return ('Lurus terus$road', Icons.straight);
  }

  Future<void> _openExternalMapNav() async {
    if (widget.branch.mapsUrl.trim().isNotEmpty) {
      final customUri = Uri.parse(widget.branch.mapsUrl.trim());
      if (await canLaunchUrl(customUri)) {
        await launchUrl(customUri, mode: LaunchMode.externalApplication);
        return;
      }
    }

    final b = _branchPoint;
    final geoUri = Uri.parse('geo:${b.latitude},${b.longitude}?q=${b.latitude},${b.longitude}(${Uri.encodeComponent(widget.branch.name)})');
    if (await canLaunchUrl(geoUri)) {
      await launchUrl(geoUri, mode: LaunchMode.externalApplication);
    } else {
      final osmUrl = Uri.parse('https://www.openstreetmap.org/directions?from=${_userLatLng?.latitude ?? ""},${_userLatLng?.longitude ?? ""}&to=${b.latitude},${b.longitude}');
      await launchUrl(osmUrl, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _chatBranchWa() async {
    final raw = widget.branch.phone;
    final phone = widget.ctrl != null ? widget.ctrl!.normalizePhone(raw) : raw.replaceAll(RegExp(r'\D'), '');
    if (phone.length < 9) return;
    final msg = 'Halo Admin ${widget.branch.name}, saya ingin menanyakan lokasi atau servis HP.';
    await launchUrl(Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final distText = _routeDistanceMeters != null
        ? formatDistanceLabel(_routeDistanceMeters!)
        : (_straightDistanceMeters != null ? '~${formatDistanceLabel(_straightDistanceMeters!)}' : 'Menghitung...');
    final etaText = _routeDurationSeconds != null ? formatDurationLabel(_routeDurationSeconds!) : '-';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: JpColors.creamLight,
        title: Text(widget.branch.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: JpColors.navy)),
        actions: [
          IconButton(
            tooltip: 'Pusatkan ke Cabang',
            onPressed: () => _mapCtrl.move(_branchPoint, 15.5),
            icon: const Icon(Icons.storefront, color: JpColors.orange),
          ),
          IconButton(
            tooltip: 'Perbarui GPS & Rute',
            onPressed: _initLocationAndRoute,
            icon: const Icon(Icons.my_location, color: Color(0xFF1E56A0)),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: Color(0xFFF0DFC2)))),
            child: Column(
              children: [
                Row(
                  children: [
                    _modeChip('driving', Icons.directions_car, 'Motor/Mobil'),
                    const SizedBox(width: 6),
                    _modeChip('cycling', Icons.directions_bike, 'Sepeda'),
                    const SizedBox(width: 6),
                    _modeChip('walking', Icons.directions_walk, 'Jalan Kaki'),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: const Color(0xFFFFF4DC), borderRadius: BorderRadius.circular(10), border: Border.all(color: JpColors.gold)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.route, size: 16, color: JpColors.orange),
                        const SizedBox(width: 5),
                        Text('Jarak: $distText', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: JpColors.navy)),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: const Color(0xFFEAF3FF), borderRadius: BorderRadius.circular(10)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.schedule, size: 16, color: Color(0xFF1E56A0)),
                        const SizedBox(width: 5),
                        Text('Estimasi: $etaText', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: Color(0xFF1E56A0))),
                      ]),
                    ),
                    const Spacer(),
                    if (_loadingGps || _loadingRoute) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: JpColors.orange)),
                  ],
                ),
                if (_routeError != null) ...[
                  const SizedBox(height: 5),
                  Text(_routeError!, style: const TextStyle(fontSize: 11, color: Colors.deepOrange, fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapCtrl,
                  options: MapOptions(initialCenter: _branchPoint, initialZoom: 15.0),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.member2s.app',
                    ),
                    if (_routePoints.isNotEmpty)
                      PolylineLayer(
                        polylines: [
                          Polyline(points: _routePoints, color: const Color(0xFF1E56A0), strokeWidth: 5.5),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _branchPoint,
                          width: 130,
                          height: 62,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: JpColors.navy, borderRadius: BorderRadius.circular(8), border: Border.all(color: JpColors.gold)),
                                child: Text(widget.branch.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                              ),
                              const Icon(Icons.location_on, color: JpColors.orange, size: 36),
                            ],
                          ),
                        ),
                        if (_userLatLng != null)
                          Marker(
                            point: _userLatLng!,
                            width: 44,
                            height: 44,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.blue.withValues(alpha: 0.22),
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                              child: const Center(
                                child: CircleAvatar(radius: 9, backgroundColor: Color(0xFF1D4ED8), child: Icon(Icons.navigation, size: 11, color: Colors.white)),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const RichAttributionWidget(
                      attributions: [TextSourceAttribution('© OpenStreetMap contributors')],
                    ),
                  ],
                ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Column(
                    children: [
                      FloatingActionButton.small(
                        heroTag: 'toggle_steps',
                        backgroundColor: Colors.white,
                        foregroundColor: JpColors.navy,
                        tooltip: 'Petunjuk Arah',
                        onPressed: () => setState(() => _showStepsSheet = !_showStepsSheet),
                        child: Icon(_showStepsSheet ? Icons.expand_more : Icons.directions),
                      ),
                      const SizedBox(height: 8),
                      FloatingActionButton.extended(
                        heroTag: 'live_nav_btn',
                        backgroundColor: _liveNavigating ? Colors.red : JpColors.orange,
                        foregroundColor: Colors.white,
                        onPressed: _toggleLiveNavigation,
                        icon: Icon(_liveNavigating ? Icons.stop_circle : Icons.navigation_rounded, size: 18),
                        label: Text(_liveNavigating ? 'Stop Navigasi' : 'Mulai Navigasi', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_showStepsSheet)
            Expanded(
              flex: 4,
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFF0DFC2), width: 1.5)),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                      child: Row(
                        children: [
                          const Icon(Icons.alt_route, color: JpColors.orange, size: 19),
                          const SizedBox(width: 6),
                          Expanded(child: Text('Petunjuk Arah (${_steps.length} langkah)', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: JpColors.navy))),
                          TextButton.icon(onPressed: _openExternalMapNav, icon: const Icon(Icons.open_in_new, size: 15), label: const Text('App Peta', style: TextStyle(fontSize: 12))),
                          IconButton(tooltip: 'Chat WA Cabang', onPressed: _chatBranchWa, icon: const Icon(Icons.chat, color: Colors.green, size: 20)),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: _steps.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(widget.branch.address, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, color: JpColors.navy)),
                                  const SizedBox(height: 6),
                                  const Text('Aktifkan GPS untuk memuat rute jalan & petunjuk arah.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: JpColors.navyMuted)),
                                ],
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              itemCount: _steps.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (_, i) {
                                final st = _steps[i];
                                return ListTile(
                                  dense: true,
                                  onTap: () => _mapCtrl.move(st.location, 17.0),
                                  leading: CircleAvatar(radius: 16, backgroundColor: const Color(0xFFFFF4DC), child: Icon(st.icon, size: 17, color: JpColors.orange)),
                                  title: Text(st.instruction, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: JpColors.navy)),
                                  trailing: Text(st.distanceMeters > 0 ? formatDistanceLabel(st.distanceMeters) : '', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: JpColors.navyMuted)),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _modeChip(String mode, IconData icon, String label) {
    final sel = _profile == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _profile = mode);
          _fetchOsrmRoute();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
          decoration: BoxDecoration(
            color: sel ? JpColors.orange : const Color(0xFFFFF8EC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: sel ? JpColors.orange : JpColors.inputBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: sel ? Colors.white : JpColors.navy),
              const SizedBox(width: 4),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: sel ? Colors.white : JpColors.navy))),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// PICKER LOKASI PETA OPENSTREETMAP (UNTUK ADMIN TAMBAH / EDIT CABANG)
// ============================================================================
class BranchLocationPickerPage extends StatefulWidget {
  final LatLng initialPoint;
  const BranchLocationPickerPage({super.key, required this.initialPoint});

  @override
  State<BranchLocationPickerPage> createState() => _BranchLocationPickerPageState();
}

class _BranchLocationPickerPageState extends State<BranchLocationPickerPage> {
  final MapController _mapCtrl = MapController();
  final _searchC = TextEditingController();
  late LatLng _picked;
  bool _searching = false;
  List<Map<String, dynamic>> _searchResults = [];

  @override
  void initState() {
    super.initState();
    _picked = widget.initialPoint;
  }

  @override
  void dispose() {
    _searchC.dispose();
    _mapCtrl.dispose();
    super.dispose();
  }

  Future<void> _searchAddress() async {
    final q = _searchC.text.trim();
    if (q.isEmpty) return;
    setState(() => _searching = true);
    try {
      final uri = Uri.parse('https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(q)}&format=json&limit=5');
      final resp = await http.get(uri, headers: {'User-Agent': '2SMemberApp/1.0'}).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200 && mounted) {
        final raw = jsonDecode(resp.body) as List;
        setState(() => _searchResults = raw.cast<Map<String, dynamic>>());
      }
    } catch (_) {}
    if (mounted) setState(() => _searching = false);
  }

  Future<void> _useMyGps() async {
    final pos = await _acquireCurrentPosition(context);
    if (pos != null && mounted) {
      final pt = LatLng(pos.latitude, pos.longitude);
      setState(() => _picked = pt);
      _mapCtrl.move(pt, 16.5);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: JpColors.creamLight,
        title: const Text('Pilih Titik Lokasi Cabang', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: JpColors.navy)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _picked),
            child: const Text('PILIH', style: TextStyle(fontWeight: FontWeight.w900, color: JpColors.orange)),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapCtrl,
            options: MapOptions(
              initialCenter: _picked,
              initialZoom: 15.0,
              onTap: (_, latLng) => setState(() {
                _picked = latLng;
                _searchResults = [];
              }),
            ),
            children: [
              TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.member2s.app'),
              MarkerLayer(
                markers: [
                  Marker(point: _picked, width: 48, height: 48, child: const Icon(Icons.location_on, color: Colors.red, size: 44)),
                ],
              ),
              const RichAttributionWidget(attributions: [TextSourceAttribution('© OpenStreetMap contributors')]),
            ],
          ),
          Positioned(
            top: 10,
            left: 12,
            right: 12,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 8)]),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchC,
                          onSubmitted: (_) => _searchAddress(),
                          decoration: const InputDecoration(border: InputBorder.none, hintText: 'Cari nama jalan / kota / area...', hintStyle: TextStyle(fontSize: 13)),
                        ),
                      ),
                      if (_searching)
                        const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      else
                        IconButton(onPressed: _searchAddress, icon: const Icon(Icons.search, color: JpColors.orange)),
                    ],
                  ),
                ),
                if (_searchResults.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    constraints: const BoxConstraints(maxHeight: 190),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 8)]),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _searchResults.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final r = _searchResults[i];
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.place, color: JpColors.orange, size: 18),
                          title: Text((r['display_name'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                          onTap: () {
                            final pt = LatLng(double.parse(r['lat'].toString()), double.parse(r['lon'].toString()));
                            setState(() {
                              _picked = pt;
                              _searchResults = [];
                            });
                            _mapCtrl.move(pt, 16.0);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 18,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: FloatingActionButton.small(
                    heroTag: 'gps_pick_btn',
                    backgroundColor: Colors.white,
                    onPressed: _useMyGps,
                    child: const Icon(Icons.my_location, color: Color(0xFF1E56A0)),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 10)]),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Tap peta untuk pindahkan pin', style: TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                          Text('${_picked.latitude.toStringAsFixed(6)}, ${_picked.longitude.toStringAsFixed(6)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: JpColors.navy)),
                        ]),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: JpColors.orange),
                        onPressed: () => Navigator.pop(context, _picked),
                        icon: const Icon(Icons.check, size: 17),
                        label: const Text('Gunakan Titik Ini'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

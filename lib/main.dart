import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'map_view.dart';
import 'places.dart';
import 'storage.dart';

const night = Color(0xFF102A36);
const ice = Color(0xFFBFE6EF);
const signal = Color(0xFFFF6B2C);

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: night),
    home: const RecordScreen(),
  ),
);

class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key});

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> {
  late final WebViewController _web;
  final List<List<double>> _points = []; // [долгота, широта, высота]
  StreamSubscription<Position>? _gps;
  Timer? _timer;
  DateTime? _start;
  Duration _elapsed = Duration.zero;
  double _meters = 0;
  bool _ready = false;
  bool _is3d = false;
  bool _topo = true;
  bool _en = false;

  String t(String ru, String en) => _en ? en : ru;
  bool get _recording => _gps != null;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'Ready',
        onMessageReceived: (_) {
          setState(() => _ready = true);
          _js('setPlaces($placesJson)');
          _js('setTopo($_topo)');
          _js('setLang($_en)');
          _draw(_points, follow: _recording);
        },
      )
      ..loadHtmlString(mapHtml, baseUrl: 'https://localhost/');
  }

  void _js(String code) {
    if (_ready) _web.runJavaScript(code);
  }

  void _draw(List<dynamic> points, {required bool follow}) {
    final coords = [
      for (final p in points) [p[0], p[1]],
    ];
    _js('showTrack(${jsonEncode(coords)}, $follow)');
  }

  void _show(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<bool> _checkPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      _show(
        t(
          'Включите геолокацию в настройках телефона',
          'Turn on location in settings',
        ),
      );
      return false;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    final ok =
        p == LocationPermission.always || p == LocationPermission.whileInUse;
    if (!ok) {
      _show(
        t(
          'Разрешите доступ к геолокации в настройках',
          'Allow location access in settings',
        ),
      );
    }
    return ok;
  }

  Future<void> _toggle() async {
    if (_recording) return _stop();
    if (!await _checkPermission() || !mounted || _recording) return;
    _points.clear();
    _meters = 0;
    _elapsed = Duration.zero;
    _start = DateTime.now();
    _draw(_points, follow: true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _elapsed = DateTime.now().difference(_start!));
    });
    setState(() {
      _gps = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          distanceFilter: 5,
        ),
      ).listen(_addPoint, onError: (e) => _show('Ошибка GPS: $e'));
    });
  }

  void _addPoint(Position p) {
    if (p.accuracy > 30) return;
    setState(() {
      if (_points.isNotEmpty) {
        _meters += Geolocator.distanceBetween(
          _points.last[1],
          _points.last[0],
          p.latitude,
          p.longitude,
        );
      }
      _points.add([p.longitude, p.latitude, p.altitude]);
    });
    _draw(_points, follow: true);
  }

  Future<void> _stop() async {
    _gps?.cancel();
    _timer?.cancel();
    setState(() => _gps = null);
    if (_points.length < 2) {
      _show(
        t(
          'Слишком мало точек, поход не сохранён',
          'Too few points, hike not saved',
        ),
      );
      return;
    }
    final hike = {
      'date': _start!.toIso8601String(),
      'seconds': _elapsed.inSeconds,
      'meters': _meters,
      'points': List.of(_points),
    };
    try {
      await writeHikes([hike, ...await loadHikes()]);
      if (mounted) _show(t('Поход сохранён', 'Hike saved'));
    } catch (e) {
      if (mounted) _show(t('Не удалось сохранить: $e', 'Could not save: $e'));
    }
  }

  Future<void> _openSaved() async {
    final List<dynamic> hikes;
    try {
      hikes = await loadHikes();
    } catch (e) {
      _show(t('Не удалось открыть походы: $e', 'Could not open hikes: $e'));
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, refresh) => hikes.isEmpty
            ? SizedBox(
                height: 160,
                child: Center(
                  child: Text(
                    t('Пока нет сохранённых походов', 'No saved hikes yet'),
                  ),
                ),
              )
            : ListView(
                children: [
                  for (final h in hikes)
                    ListTile(
                      leading: const Icon(Icons.route),
                      title: Text(
                        (h['date'] as String)
                            .substring(0, 16)
                            .replaceFirst('T', ' '),
                      ),
                      subtitle: Text(
                        '${(h['meters'] / 1000).toStringAsFixed(2)} ${t('км', 'km')}, '
                        '${Duration(seconds: h['seconds']).toString().split('.').first}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          refresh(() => hikes.remove(h));
                          await writeHikes(hikes);
                        },
                      ),
                      onTap: () {
                        Navigator.pop(sheet);
                        _draw(h['points'], follow: false);
                      },
                    ),
                ],
              ),
      ),
    );
  }

  Widget _button(Widget child, VoidCallback? onTap) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: FloatingActionButton.small(
      heroTag: null,
      backgroundColor: night,
      foregroundColor: Colors.white,
      onPressed: onTap,
      child: child,
    ),
  );

  Widget _stat(String label, String value) => Expanded(
    child: Column(
      children: [
        FittedBox(
          child: Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Text(label, style: const TextStyle(color: ice)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          WebViewWidget(controller: _web),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _button(Text(_is3d ? '2D' : '3D'), () {
                      setState(() => _is3d = !_is3d);
                      _js('set3d($_is3d)');
                    }),
                    _button(const Icon(Icons.add), () => _js('map.zoomIn()')),
                    _button(
                      const Icon(Icons.remove),
                      () => _js('map.zoomOut()'),
                    ),
                    _button(
                      const Icon(Icons.rotate_left),
                      () => _js('rotate(45)'),
                    ),
                    _button(
                      const Icon(Icons.rotate_right),
                      () => _js('rotate(-45)'),
                    ),
                    _button(
                      const Icon(Icons.navigation),
                      () => _js('map.resetNorth()'),
                    ),
                    _button(
                      const Icon(Icons.terrain),
                      () => _js('goAlpineCamp()'),
                    ),
                    _button(
                      const Icon(Icons.history),
                      _recording ? null : _openSaved,
                    ),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _button(Text(_en ? 'RU' : 'EN'), () {
                      setState(() => _en = !_en);
                      _js('setLang($_en)');
                    }),
                    _button(const Icon(Icons.layers), () {
                      setState(() => _topo = !_topo);
                      _js('setTopo($_topo)');
                    }),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: night,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        _stat(
                          t('высота', 'altitude'),
                          _points.isEmpty
                              ? '—'
                              : '${_points.last[2].round()} ${t('м', 'm')}',
                        ),
                        _stat(
                          t('время', 'time'),
                          _elapsed.toString().split('.').first,
                        ),
                        _stat(
                          t('путь', 'distance'),
                          '${(_meters / 1000).toStringAsFixed(2)} ${t('км', 'km')}',
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _toggle,
                      style: FilledButton.styleFrom(
                        backgroundColor: signal,
                        foregroundColor: night,
                        minimumSize: const Size.fromHeight(56),
                      ),
                      icon: Icon(_recording ? Icons.stop : Icons.play_arrow),
                      label: Text(
                        _recording
                            ? t('Завершить', 'Finish')
                            : t('Начать поход', 'Start hike'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// lib/features/scan/screens/scan_screen_qr.dart
// Auto-detect QR & barcodes, navigate to QrResultScreen on hit,
// supports zoom slider, pinch-to-zoom, "scan from gallery", drawer,
// and captures the scanned frame.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:native_device_orientation/native_device_orientation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:securescan/features/scan/screens/qr_result_screen.dart';
import 'package:securescan/widgets/app_drawer.dart';

class ScanScreenQR extends StatefulWidget {
  const ScanScreenQR({Key? key}) : super(key: key);

  @override
  State<ScanScreenQR> createState() => _ScanScreenQRState();
}

// -------------------- Result model for navigation --------------------

class QrResultData {
  final String raw;
  final String? format; // e.g., "qrCode", "ean13"
  final String kind; // "url", "phone", "product", "text", "wifi", "vcard", etc.
  final Map<String, dynamic>? data;
  final Uint8List? imageBytes; // captured frame
  final DateTime timestamp;

  const QrResultData({
    required this.raw,
    required this.kind,
    this.format,
    this.data,
    this.imageBytes,
    required this.timestamp,
  });
}

// -------------------- Internal classification --------------------

enum _PayloadKind {
  url,
  phone,
  email,
  wifi,
  vcard,
  calendar,
  geo,
  json,
  text,
  product,
}

class _Payload {
  final _PayloadKind kind;
  final String raw;
  final Map<String, dynamic>? data;
  final String? symbology;
  final DateTime ts;

  _Payload(
      this.kind,
      this.raw, {
        this.data,
        this.symbology,
        DateTime? ts,
      }) : ts = ts ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'raw': raw,
    'data': data,
    'symbology': symbology,
    'ts': ts.toIso8601String(),
  };
}

// -------------------- Screen --------------------

class _ScanScreenQRState extends State<ScanScreenQR>
    with SingleTickerProviderStateMixin {
  static const Color _brandBlue = Color(0xFF0A66FF);
  static const _prefsKey = 'scan_history';
  static const _historyCap = 200;

  /// Safe Browsing API key (optional)
  String kSafeBrowsingApiKey = '';

  // Torch + zoom state
  bool _torchOn = false;
  double _zoom = 1.0; // 1x .. ~4x
  double _baseZoomOnScaleStart = 1.0;

  // Scanner controller
  final MobileScannerController _cameraController = MobileScannerController(
    facing: CameraFacing.back,
    detectionSpeed: DetectionSpeed.normal,
    detectionTimeoutMs: 250,
    returnImage: true, // so we get image bytes with BarcodeCapture
  );

  final ImagePicker _picker = ImagePicker();

  // Scan state
  String? _lastScanned;
  bool _isProcessing = false;
  Map<String, dynamic>? _parsedJson;
  Uint8List? _lastImageBytes;

  // Sweep animation
  late final AnimationController _sweepController;
  late final Animation<double> _sweep;

  @override
  void initState() {
    super.initState();

    // Lock to portrait while scanning
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _sweep = CurvedAnimation(parent: _sweepController, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _sweepController.dispose();
    _cameraController.dispose();

    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);

    super.dispose();
  }

  // -------------------- Detect & handle --------------------

  void _onDetect(BarcodeCapture capture) {
    if (_isProcessing || capture.barcodes.isEmpty) return;

    final picked = capture.barcodes.first;
    final imageBytes = capture.image;

    _handleBarcode(picked, imageBytes);
  }

  void _applyZoom() {
    // _zoom is UI value in range [1.0, 4.0]
    final normalized = ((_zoom - 1.0) / 3.0).clamp(0.0, 1.0);
    _cameraController.setZoomScale(normalized);
  }


  Future<void> _handleBarcode(Barcode barcode, Uint8List? imageBytes) async {
    final raw = barcode.rawValue;
    if (raw == null) return;

    if (_isProcessing || raw == _lastScanned) return;

    setState(() {
      _isProcessing = true;
      _lastScanned = raw;
      _parsedJson = null;
      _lastImageBytes = imageBytes;
    });

    // Try parsing JSON (for QR payloads)
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        _parsedJson = decoded;
      }
    } catch (_) {
      _parsedJson = null;
    }

    await Future.delayed(const Duration(milliseconds: 200));
    await _cameraController.stop();

    // Classify payload
    final payload = _classifyPayload(
      raw,
      symbology: barcode.format.name,
    );

    // Save to history
    await _saveScan(payload);

    setState(() => _isProcessing = false);

    // Navigate to result screen
    final result = QrResultData(
      raw: payload.raw,
      kind: payload.kind.name,
      format: payload.symbology,
      data: payload.data,
      imageBytes: _lastImageBytes,
      timestamp: payload.ts,
    );

    if (!mounted) return;

    Navigator.of(context)
        .push(
      MaterialPageRoute(
        builder: (_) => QrResultScreen(result: result),
      ),
    )
        .then((_) async {
      // When coming back, resume scanning
      _lastScanned = null;
      _lastImageBytes = null;
      await _cameraController.start();
    });
  }

  // Scan from gallery
  Future<void> _scanFromGallery() async {
    if (_isProcessing) return;

    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    setState(() => _isProcessing = true);

    try {
      final capture = await _cameraController.analyzeImage(picked.path);

      if (capture == null || capture.barcodes.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No code found in this image')),
          );
        }
        setState(() => _isProcessing = false);
        return;
      }

      // Use frame image from capture if present, otherwise fallback to file bytes
      Uint8List? frameBytes = capture.image;
      frameBytes ??= await picked.readAsBytes();

      final barcode = capture.barcodes.first;
      await _handleBarcode(barcode, frameBytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to scan image: $e')),
        );
      }
      setState(() => _isProcessing = false);
    }
  }

  // -------------------- Classification --------------------

  static final _urlRegex =
  RegExp(r'^(https?:\/\/)[^\s]+$', caseSensitive: false);
  static final _phoneRegex = RegExp(r'^\+?[0-9]{6,15}$');
  static final _geoRegex = RegExp(
    r'^(?:geo:)?\s*(-?\d{1,2}\.\d+)\s*,\s*(-?\d{1,3}\.\d+)(?:,.*)?$',
    caseSensitive: false,
  );

  _Payload _classifyPayload(String raw, {String? symbology}) {
    final s = raw.trim();
    final sym = symbology?.toLowerCase() ?? '';

    final bool isQr = sym.contains('qr');
    final bool isBarcode = !isQr && sym.isNotEmpty;

    // ----- Barcodes → treat as product / ISBN (never as phone) -----
    if (isBarcode) {
      final code = s;
      bool isIsbn = false;

      if ((code.length == 13 &&
          (code.startsWith('978') || code.startsWith('979')) &&
          RegExp(r'^\d{13}$').hasMatch(code)) ||
          (code.length == 10 && RegExp(r'^\d{9}[\dX]$').hasMatch(code))) {
        isIsbn = true;
      }

      return _Payload(
        _PayloadKind.product,
        s,
        symbology: symbology,
        data: {
          'code': code,
          'isIsbn': isIsbn,
        },
      );
    }

    // ----- QR & generic classification -----

    // URL
    if (_urlRegex.hasMatch(s)) {
      return _Payload(_PayloadKind.url, s, symbology: symbology);
    }

    // Phone
    if (s.startsWith('tel:')) {
      return _Payload(
        _PayloadKind.phone,
        s.substring(4),
        symbology: symbology,
      );
    }
    if (_phoneRegex.hasMatch(s)) {
      return _Payload(_PayloadKind.phone, s, symbology: symbology);
    }

    // Email
    if (s.toLowerCase().startsWith('mailto:')) {
      final addr = s.substring(7);
      return _Payload(
        _PayloadKind.email,
        addr,
        data: {'mailto': s},
        symbology: symbology,
      );
    }
    if (RegExp(r'^[\w\.\-+]+@[\w\.\-]+\.[A-Za-z]{2,}\$').hasMatch(s)) {
      return _Payload(_PayloadKind.email, s, symbology: symbology);
    }

    // Wi-Fi
    if (s.startsWith('WIFI:')) {
      final parts = <String, String>{};
      for (final seg in s.substring(5).split(';')) {
        if (seg.trim().isEmpty) continue;
        final idx = seg.indexOf(':');
        if (idx == -1) continue;
        parts[seg.substring(0, idx)] = seg.substring(idx + 1);
      }
      return _Payload(
        _PayloadKind.wifi,
        s,
        data: {
          'ssid': parts['S'] ?? '',
          'auth': parts['T'] ?? '',
          'password': parts['P'] ?? '',
          'hidden': parts['H'] == 'true',
        },
        symbology: symbology,
      );
    }

    // vCard
    if (s.contains('BEGIN:VCARD')) {
      return _Payload(_PayloadKind.vcard, s, symbology: symbology);
    }

    // Calendar
    if (s.contains('BEGIN:VEVENT') || s.contains('BEGIN:VCALENDAR')) {
      return _Payload(_PayloadKind.calendar, s, symbology: symbology);
    }

    // Geo
    final gm = _geoRegex.firstMatch(s);
    if (gm != null) {
      final lat = double.tryParse(gm.group(1)!);
      final lng = double.tryParse(gm.group(2)!);
      return _Payload(
        _PayloadKind.geo,
        s,
        data: {'lat': lat, 'lng': lng},
        symbology: symbology,
      );
    }

    // JSON
    if (_parsedJson != null) {
      return _Payload(
        _PayloadKind.json,
        s,
        data: _parsedJson,
        symbology: symbology,
      );
    }

    // Plain text
    return _Payload(_PayloadKind.text, s, symbology: symbology);
  }

  // -------------------- History --------------------

  Future<void> _saveScan(_Payload payload) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_prefsKey) ?? <String>[];

      list.add(jsonEncode(payload.toJson()));

      final pruned = list.length > _historyCap
          ? list.sublist(list.length - _historyCap)
          : list;

      await prefs.setStringList(_prefsKey, pruned);
    } catch (_) {
      // ignore
    }
  }

  // -------------------- URL Safe Browsing (kept for future use) --------------------

  Future<bool?> _isUnsafeUrl(String url) async {
    if (kSafeBrowsingApiKey.isEmpty) return null;
    try {
      final endpoint =
          'https://safebrowsing.googleapis.com/v4/threatMatches:find?key=$kSafeBrowsingApiKey';
      final body = {
        'client': {'clientId': 'scanapp', 'clientVersion': '1.0'},
        'threatInfo': {
          'threatTypes': [
            'MALWARE',
            'SOCIAL_ENGINEERING',
            'UNWANTED_SOFTWARE',
            'POTENTIALLY_HARMFUL_APPLICATION'
          ],
          'platformTypes': ['ANY_PLATFORM'],
          'threatEntryTypes': ['URL'],
          'threatEntries': [
            {'url': url}
          ]
        }
      };
      final res = await http.post(
        Uri.parse(endpoint),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
      if (res.statusCode == 200) {
        final map = jsonDecode(res.body) as Map<String, dynamic>;
        return (map['matches'] != null && (map['matches'] as List).isNotEmpty);
      }
    } catch (_) {}
    return null;
  }

  // -------------------- UI --------------------

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    final double frameW = size.width * 0.86;
    final double frameH = frameW;

    final bool canZoomOut = _zoom > 1.0 + 0.001;
    final bool canZoomIn = _zoom < 4.0 - 0.001;

    return Scaffold(
      backgroundColor: Colors.black,
      drawer: const AppDrawer(),
      body: Stack(
        children: [
          // Camera preview with pinch-to-zoom
          Positioned.fill(
            child: NativeDeviceOrientationReader(
              useSensor: true,
              builder: (context) {
                final orientation =
                NativeDeviceOrientationReader.orientation(context);

                int quarterTurns = 0;
                switch (orientation) {
                  case NativeDeviceOrientation.portraitUp:
                    quarterTurns = 0;
                    break;
                  case NativeDeviceOrientation.landscapeLeft:
                    quarterTurns = 1;
                    break;
                  case NativeDeviceOrientation.landscapeRight:
                    quarterTurns = 3;
                    break;
                  case NativeDeviceOrientation.portraitDown:
                    quarterTurns = 2;
                    break;
                  case NativeDeviceOrientation.unknown:
                  default:
                    quarterTurns = 0;
                }

                return GestureDetector(
                  onScaleStart: (details) {
                    _baseZoomOnScaleStart = _zoom;
                  },
                  onScaleUpdate: (details) {
                    if (details.pointerCount < 2) return;
                    final newZoom =
                    (_baseZoomOnScaleStart * details.scale).clamp(1.0, 4.0);
                    setState(() {
                      _zoom = newZoom;
                    });
                    _applyZoom();
                  },
                  child: RotatedBox(
                    quarterTurns: quarterTurns,
                    child: MobileScanner(
                      controller: _cameraController,
                      fit: BoxFit.cover,
                      onDetect: _onDetect,
                    ),
                  ),
                );
              },
            ),
          ),

          // Top controls (drawer, flash, gallery, switch camera)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(
                children: [
                  Builder(
                    builder: (ctx) => _roundIconButton(
                      icon: Icons.menu,
                      onTap: () => Scaffold.of(ctx).openDrawer(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _roundIconButton(
                    icon: _torchOn ? Icons.flash_on : Icons.flash_off,
                    onTap: () async {
                      try {
                        await _cameraController.toggleTorch();
                      } catch (_) {}
                      setState(() => _torchOn = !_torchOn);
                    },
                  ),
                  const SizedBox(width: 8),
                  _roundIconButton(
                    icon: Icons.photo_library_outlined,
                    onTap: _scanFromGallery,
                  ),
                  const Spacer(),
                  _roundIconButton(
                    icon: Icons.cameraswitch,
                    onTap: () => _cameraController.switchCamera(),
                  ),
                ],
              ),
            ),
          ),

          // Framing + sweep
          Align(
            alignment: Alignment.center,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: frameW,
              height: frameH,
              child: Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white70, width: 2),
                    ),
                  ),
                  _cornerGuide(top: true, left: true),
                  _cornerGuide(top: true, right: true),
                  _cornerGuide(bottom: true, left: true),
                  _cornerGuide(bottom: true, right: true),
                  AnimatedBuilder(
                    animation: _sweep,
                    builder: (context, _) {
                      final bandH = frameH * 0.42;
                      final y = (_sweep.value * (frameH - bandH));
                      return Positioned(
                        left: 0,
                        right: 0,
                        top: y,
                        child: IgnorePointer(
                          child: Container(
                            height: bandH,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  _brandBlue.withOpacity(0.55),
                                  _brandBlue.withOpacity(0.30),
                                  _brandBlue.withOpacity(0.10),
                                  Colors.transparent,
                                ],
                                stops: const [0, 0.45, 0.8, 1],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          // Hint text
          Positioned(
            left: 0,
            right: 0,
            bottom: 140,
            child: const _HintBubble(
              text: 'Point camera at a code to scan',
            ),
          ),

          // Zoom slider
          Positioned(
            left: 16,
            right: 16,
            bottom: 80,
            child: Row(
              children: [
                Icon(
                  Icons.zoom_out,
                  color: canZoomOut ? Colors.white : Colors.white38,
                  size: 20,
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: Colors.white,
                      inactiveTrackColor: Colors.white24,
                      thumbColor: Colors.white,
                      overlayColor: Colors.white24,
                      trackHeight: 3,
                    ),
                    child: Slider(
                      min: 1.0,
                      max: 4.0,
                      value: _zoom,
                        onChanged: (value) {
                          setState(() {
                            _zoom = value;
                          });
                          _applyZoom();
                        },
                    ),
                  ),
                ),
                Icon(
                  Icons.zoom_in,
                  color: canZoomIn ? Colors.white : Colors.white38,
                  size: 20,
                ),
              ],
            ),
          ),

          // Banner Ad at bottom
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: 64,
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              padding:
              const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: Text(
                  'Ad Space',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    letterSpacing: 0.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------- Widget helpers --------------------

  Widget _roundIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.black54,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }

  Widget _cornerGuide({
    bool top = false,
    bool left = false,
    bool right = false,
    bool bottom = false,
  }) {
    const double len = 28;
    const double thick = 5;
    return Positioned(
      top: top ? 0 : null,
      bottom: bottom ? 0 : null,
      left: left ? 0 : null,
      right: right ? 0 : null,
      child: CustomPaint(
        size: const Size(len, len),
        painter: _CornerPainter(
          color: _brandBlue,
          thickness: thick,
          top: top,
          left: left,
          right: right,
          bottom: bottom,
        ),
      ),
    );
  }
}

class _HintBubble extends StatelessWidget {
  final String text;
  const _HintBubble({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      margin: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white),
      ),
    );
  }
}

// Painter for blue corner brackets
class _CornerPainter extends CustomPainter {
  final Color color;
  final double thickness;
  final bool top, left, right, bottom;

  _CornerPainter({
    required this.color,
    required this.thickness,
    required this.top,
    required this.left,
    required this.right,
    required this.bottom,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = thickness
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    if (top && left) {
      path.moveTo(0, size.height * 0.6);
      path.lineTo(0, 0);
      path.lineTo(size.width * 0.6, 0);
    } else if (top && right) {
      path.moveTo(size.width * 0.4, 0);
      path.lineTo(size.width, 0);
      path.lineTo(size.width, size.height * 0.6);
    } else if (bottom && left) {
      path.moveTo(0, size.height * 0.4);
      path.lineTo(0, size.height);
      path.lineTo(size.width * 0.6, size.height);
    } else if (bottom && right) {
      path.moveTo(size.width * 0.4, size.height);
      path.lineTo(size.width, size.height);
      path.lineTo(size.width, size.height * 0.4);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CornerPainter old) =>
      old.color != color || old.thickness != thickness;
}
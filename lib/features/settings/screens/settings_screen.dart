// settings_screen.dart
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:securescan/widgets/app_drawer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:securescan/features/generate/screens/generator_screen.dart';
import 'package:securescan/features/scan/screens/scan_screen_qr.dart';
import 'package:securescan/themes.dart';

import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../history/screens/history_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String selectedTheme = 'System Mode';
  final List<String> themeModes = ['Light', 'Dark', 'System Mode'];

  static const _primaryBlue = Color(0xFF0A66FF);

  // ---- Banner ad fields ----
  BannerAd? _bannerAd;
  bool _isBannerAdReady = false;

  // Google's test banner id for development
  static const String _googleTestBannerAdUnitId =
      'ca-app-pub-3940256099942544/6300978111';

  // Replace with your production ad unit id
  static const String _productionBannerAdUnitId =
      'ca-app-pub-4377808055186677/6450297239';

  String get _adUnitId => kDebugMode ? _googleTestBannerAdUnitId : _productionBannerAdUnitId;

  // optional retry attempts
  int _loadAttempts = 0;
  static const int _maxLoadAttempts = 3;

  @override
  void initState() {
    super.initState();
    _loadThemePreference();
    _loadBannerAd();
  }

  // ---- Banner loader with retries ----
  void _loadBannerAd() {
    _bannerAd?.dispose();
    _bannerAd = BannerAd(
      adUnitId: _adUnitId,
      request: const AdRequest(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          setState(() {
            _isBannerAdReady = true;
            _loadAttempts = 0;
          });
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          _isBannerAdReady = false;
          _loadAttempts += 1;
          debugPrint('[Settings] Banner failed to load: $error (attempt $_loadAttempts)');
          if (_loadAttempts <= _maxLoadAttempts) {
            final delaySeconds = 1 << (_loadAttempts - 1); // 1,2,4
            Future.delayed(Duration(seconds: delaySeconds), _loadBannerAd);
          } else {
            debugPrint('[Settings] Banner: giving up after $_loadAttempts attempts.');
          }
          setState(() {});
        },
      ),
    );
    _bannerAd!.load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  Future<void> _loadThemePreference() async {
    final prefs = await SharedPreferences.getInstance();
    final mode = prefs.getString('themeMode') ?? 'System Mode';
    setState(() => selectedTheme = mode);
  }

  Future<void> _saveThemePreference(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', mode);

    setState(() => selectedTheme = mode);
    // NOTE: calling platformBrightness directly doesn't change app theme.
    // You should wire this into your app-level ThemeController if you have one.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Theme set to $mode'),
        backgroundColor: _primaryBlue,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Ad height 0 when not ready (so nothing is shown)
    final adHeight = _isBannerAdReady && _bannerAd != null
        ? _bannerAd!.size.height.toDouble()
        : 0.0;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,

      // ---------------- Drawer ----------------
      drawer: const AppDrawer(),
      // ---------------- AppBar ----------------
      appBar: AppBar(
        backgroundColor: theme.appBarTheme.backgroundColor,
        elevation: 0.5,
        leading: Builder(
          builder: (context) => IconButton(
            icon: Icon(Icons.menu, color: theme.colorScheme.onSurface),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        centerTitle: true,
        title: Text(
          "Settings",
          style: textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // ---------------- Body ----------------
      body: Column(
        children: [
          const SizedBox(height: 10),

          // THEME DROPDOWN TILE
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Container(
              height: 68,
              decoration: BoxDecoration(
                color: isDark ? Colors.black26 : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? Colors.white24 : const Color(0xFFC0C0C0),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 60,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white10 : const Color(0xFFF4F4F4),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(12),
                        bottomLeft: Radius.circular(12),
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        FontAwesomeIcons.circleHalfStroke,
                        color: Color(0xFF006EFF),
                        size: 18,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16, right: 8),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: selectedTheme,
                          icon: Icon(
                            Icons.arrow_drop_down,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                          dropdownColor: isDark ? Colors.black : Colors.white,
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                          items: themeModes.map((String theme) {
                            return DropdownMenuItem<String>(
                              value: theme,
                              child: Text(theme),
                            );
                          }).toList(),
                          onChanged: (value) {
                            if (value != null) _saveThemePreference(value);
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // OTHER SETTINGS
          _buildSettingsTile(
            icon: FontAwesomeIcons.userShield,
            title: "Privacy & Permissions Policy",
            onTap: () {},
          ),
          _buildSettingsTile(
            icon: FontAwesomeIcons.lock,
            title: "Security",
            onTap: () {},
          ),
          _buildSettingsTile(
            icon: FontAwesomeIcons.circleInfo,
            title: "App Info & Support",
            onTap: () {},
          ),

          const Spacer(),

          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: "QR & Barcode Scanner Generator ",
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white70 : Colors.black54,
                    ),
                  ),
                  TextSpan(
                    text: "©️ 2025",
                    style: textTheme.bodyMedium?.copyWith(
                      color: isDark ? Colors.white38 : Colors.black45,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ---------- Banner Ad spot: shows nothing until ad is ready ----------
          SizedBox(
            width: double.infinity,
            height: adHeight,
            child: _isBannerAdReady && _bannerAd != null
                ? Center(
              child: SizedBox(
                width: _bannerAd!.size.width.toDouble(),
                height: _bannerAd!.size.height.toDouble(),
                child: AdWidget(ad: _bannerAd!),
              ),
            )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  // ---------------- Utility Widgets ----------------

  static Widget _divider() => Divider(
    height: 1,
    thickness: 1,
    color: const Color(0xFF000000).withOpacity(0.1),
  );

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 68,
          decoration: BoxDecoration(
            color: isDark ? Colors.black26 : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? Colors.white24 : const Color(0xFFC0C0C0),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 60,
                height: double.infinity,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white10 : const Color(0xFFF4F4F4),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(12),
                    bottomLeft: Radius.circular(12),
                  ),
                ),
                child: Center(
                  child: Icon(icon, color: const Color(0xFF006EFF), size: 18),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Drawer Tile Widget (kept to match your existing style)
class _DrawerTile extends StatelessWidget {
  const _DrawerTile({
    required this.title,
    required this.iconPath,
    required this.onTap,
    this.iconTint,
  });

  final String title;
  final String iconPath;
  final VoidCallback onTap;
  final Color? iconTint;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      leading: Image.asset(iconPath, width: 20, height: 20, color: iconTint),
      title: Text(
        title,
        style: textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      onTap: onTap,
      horizontalTitleGap: 16,
      minLeadingWidth: 28,
    );
  }
}
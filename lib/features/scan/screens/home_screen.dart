import 'package:flutter/material.dart';
import 'package:securescan/widgets/app_drawer.dart';
import 'package:share_plus/share_plus.dart';

import 'package:securescan/features/generate/screens/generator_screen.dart';
import 'package:securescan/features/generate/screens/my_qr_screen.dart';
import 'package:securescan/features/scan/screens/scan_screen_qr.dart';
import 'package:securescan/features/scan/screens/scan_image_screen.dart';
import 'package:securescan/features/settings/screens/settings_screen.dart';

import '../../history/screens/history_screen.dart';

import 'package:google_mobile_ads/google_mobile_ads.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();

  static const _primaryBlue = Color(0xFF0A66FF);

  // TODO: Replace with your real Play Store URL
  static const String _playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.example.securescan';

  static const String _shareMessage =
      'I am using QR & Barcode Scanner Generator App, the fast and secure QR and Barcode reader. '
      'Try it now! $_playStoreUrl';
  
}

class _HomeScreenState extends State<HomeScreen> {
  BannerAd? _bannerAd;
  bool _isBannerAdReady = false;

  // Test Banner Ad unit id provided by Google - replace with your real unit id for production
  static const String _testBannerAdUnitId =
      'ca-app-pub-3940256099942544/6300978111';

  @override
  void initState() {
    super.initState();
    _loadBannerAd();
  }

  void _loadBannerAd() {
    _bannerAd = BannerAd(
      adUnitId: '_testBannerAdUnitId',
      request: const AdRequest(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (Ad ad) {
          setState(() {
            _isBannerAdReady = true;
          });
        },
        onAdFailedToLoad: (Ad ad, LoadAdError error) {
          // dispose the ad here and keep showing fallback UI if needed
          ad.dispose();
          debugPrint('BannerAd failed to load: $error');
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

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,

      // ---------------- Drawer ----------------
      drawer: const AppDrawer(),
      // ---------------- AppBar ----------------
      appBar: AppBar(
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        elevation: 0,
        centerTitle: true,
        leading: Builder(
          builder: (context) => IconButton(
            icon: Icon(Icons.menu, color: colorScheme.onSurface),
            onPressed: () => Scaffold.of(context).openDrawer(),
            splashRadius: 24,
          ),
        ),
        title: Text(
          'QR & Barcode Scanner Generator',
          style: textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // ---------------- Body ----------------
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const SizedBox(height: 48),

              PrimaryCTA(
                label: 'Scan',
                iconPath: 'assets/icons/misc/scan_qr_icon_white.png',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ScanScreenQR(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 24),

              PrimaryCTA(
                label: 'Create QR',
                iconPath: 'assets/icons/misc/create_qr_icon_white.png',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CreateQRCodePage(),
                    ),
                  );
                },
              ),

              const Spacer(),

              // ---------- Banner Ad (replaces the old 'Ads Space' Container) ----------
              Container(
                width: double.infinity,
                height: _isBannerAdReady ? AdSize.banner.height.toDouble() : 200,
                decoration: BoxDecoration(
                  color: _isBannerAdReady ? Colors.transparent : const Color(0xFF7A7A7A),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: _isBannerAdReady && _bannerAd != null
                    ? SizedBox(
                  width: _bannerAd!.size.width.toDouble(),
                  height: _bannerAd!.size.height.toDouble(),
                  child: AdWidget(ad: _bannerAd!),
                )
                    : Text(
                  'Ad Loading...',
                  style: textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _divider() => Divider(
    height: 1,
    thickness: 1,
    color: const Color(0xFF000000).withOpacity(0.1),
  );
}

/// Rounded blue CTA with left icon + centered text
class PrimaryCTA extends StatelessWidget {
  const PrimaryCTA({
    required this.label,
    required this.onTap,
    required this.iconPath,
    super.key,
  });

  final String label;
  final String iconPath;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 28,
            spreadRadius: 2,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: SizedBox(
        width: 187,
        height: 88,
        child: ElevatedButton(
          onPressed: onTap,
          style: ElevatedButton.styleFrom(
            elevation: 0,
            backgroundColor: const Color(0xFF0A66FF),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(iconPath, width: 28, height: 28, fit: BoxFit.contain),
              const SizedBox(width: 12),
              Text(
                label,
                style: textTheme.labelLarge?.copyWith(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Drawer list tile using textTheme and PNG tinting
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
      leading: Image.asset(
        iconPath,
        width: 20,
        height: 20,
        color: iconTint,
      ),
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
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Servicio de monetización con Google AdMob.
/// Usa IDs oficiales de prueba en desarrollo; antes de publicar en Google Play,
/// reemplaza `prodBannerAndroidId` y `prodInterstitialAndroidId` con tus IDs reales.
class AdService {
  static const String _testBannerAndroidId =
      'ca-app-pub-3940256099942544/6300978111';
  static const String _testInterstitialAndroidId =
      'ca-app-pub-3940256099942544/1033173712';

  // Reemplazar con tus Ad Unit IDs reales de Google AdMob antes de compilar en release.
  static const String _prodBannerAndroidId = _testBannerAndroidId;
  static const String _prodInterstitialAndroidId = _testInterstitialAndroidId;

  bool _initialized = false;
  InterstitialAd? _interstitialAd;
  int _completedMatches = 0;

  String get bannerAdUnitId =>
      kReleaseMode ? _prodBannerAndroidId : _testBannerAndroidId;

  String get interstitialAdUnitId =>
      kReleaseMode ? _prodInterstitialAndroidId : _testInterstitialAndroidId;

  Future<void> init() async {
    if (_initialized || kIsWeb || !Platform.isAndroid) return;
    try {
      await MobileAds.instance.initialize();
      _initialized = true;
      _loadInterstitial();
    } catch (_) {
      // No bloquear la app si los servicios de anuncios no están disponibles
    }
  }

  BannerAd? createBannerAd({required VoidCallback onLoaded}) {
    if (!_initialized || kIsWeb || !Platform.isAndroid) return null;
    final ad = BannerAd(
      adUnitId: bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) => onLoaded(),
        onAdFailedToLoad: (ad, error) => ad.dispose(),
      ),
    );
    ad.load();
    return ad;
  }

  void _loadInterstitial() {
    if (!_initialized) return;
    InterstitialAd.load(
      adUnitId: interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (ad) {
              ad.dispose();
              _interstitialAd = null;
              _loadInterstitial();
            },
            onAdFailedToShowFullScreenContent: (ad, err) {
              ad.dispose();
              _interstitialAd = null;
              _loadInterstitial();
            },
          );
        },
        onAdFailedToLoad: (_) => _interstitialAd = null,
      ),
    );
  }

  /// Muestra un anuncio intersticial cada 2 partidas terminadas para mantener
  /// una buena experiencia de usuario.
  void onMatchCompleted() {
    _completedMatches++;
    if (_completedMatches % 2 == 0 && _interstitialAd != null) {
      _interstitialAd!.show();
      _interstitialAd = null;
    } else if (_interstitialAd == null) {
      _loadInterstitial();
    }
  }
}

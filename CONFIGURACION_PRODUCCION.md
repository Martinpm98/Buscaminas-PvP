# Guía de Configuración para Producción — Buscaminas PvP

El proyecto ya compila y funciona completamente en modos **Solitario**, **Contra la IA (Baja, Media, Alta)** y **Local sin internet (Bluetooth / Nearby Connections)**, además de usar IDs de prueba oficiales de **Google AdMob**.

Para activar el **multijugador en línea**, los **logros reales de Google Play Games** y tus **anuncios reales de AdMob** antes de publicar en Google Play, sigue estos 4 pasos:

---

## 1. Firebase (Multijugador en línea)
1. Crea un proyecto en [Firebase Console](https://console.firebase.google.com/).
2. Agrega una app Android con el paquete: `com.buscaminaspvp.buscaminas_pvp`.
3. Descarga `google-services.json` y colócalo en `android/app/google-services.json`.
4. En **Authentication**, activa **Anonymous** sign-in.
5. En **Realtime Database**, crea una base de datos y configura reglas básicas para `rooms` y `quick_match`:
   ```json
   {
     "rules": {
       "rooms": {
         ".read": "auth != null",
         ".write": "auth != null"
       },
       "quick_match": {
         ".read": "auth != null",
         ".write": "auth != null"
       }
     }
   }
   ```
6. En `android/settings.gradle.kts` y `android/app/build.gradle.kts`, agrega el plugin `com.google.gms.google-services`.

---

## 2. Google Play Games Services v2 (Login y Logros oficiales)
1. En [Google Play Console](https://play.google.com/console), ve a **Play Games Services → Setup and management → Configuration**.
2. Crea el proyecto de Play Games, vincula tu app Android con el SHA-1 de tu firma de subida (*Upload Key*) y copia el **Project ID**.
3. Pega tu Project ID en `android/app/src/main/res/values/games-ids.xml` (`game_services_project_id`).
4. Crea los 8 logros en Play Console y reemplaza los IDs `CgkI_REPLACE_*` en `lib/core/models/achievement.dart`.

---

## 3. Google AdMob (Monetización)
1. Crea tu app en [Google AdMob](https://admob.google.com/) y genera:
   - Un bloque de anuncios tipo **Banner**.
   - Un bloque de anuncios tipo **Intersticial**.
2. Reemplaza el `APPLICATION_ID` de prueba en `android/app/src/main/AndroidManifest.xml` por tu App ID real de AdMob.
3. Reemplaza `_prodBannerAndroidId` y `_prodInterstitialAndroidId` en `lib/services/ads/ad_service.dart` por tus Ad Unit IDs reales.

---

## 4. Compilar para Google Play (`.aab`)
1. Genera tu `keystore` de firma (`keytool -genkey ...`) y configúralo en `android/app/build.gradle.kts`.
2. Ejecuta:
   ```bash
   flutter build appbundle --release
   ```
3. Sube el archivo generado en `build/app/outputs/bundle/release/app-release.aab` a Google Play Console.

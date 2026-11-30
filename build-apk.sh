#!/usr/bin/env bash
# Buduje plik BibliotekaTRPG.apk z plików aplikacji. Uruchamiany przez GitHub Actions.
set -euo pipefail

echo "== 1. Instalacja Capacitor =="
npm install --no-audit --no-fund

echo "== 2. Pliki aplikacji =="
rm -rf www android
mkdir -p www
cp index.html manifest.webmanifest icon-*.png zxing.min.js www/

echo "== 3. Projekt Android =="
npx cap add android

APP=android/app
MAN=$APP/src/main/AndroidManifest.xml

# Zapis do folderu Dokumenty na starszych Androidach (10 i starsze)
sed -i 's#<application#<application android:requestLegacyExternalStorage="true"#' "$MAN"
sed -i 's#</manifest>#    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32" />\n    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="29" />\n    <uses-permission android:name="android.permission.CAMERA" />\n</manifest>#' "$MAN"

# Numer wersji rośnie z każdą budową, więc aktualizacja instaluje się na starej wersji bez utraty danych
RUN="${GITHUB_RUN_NUMBER:-1}"
sed -i "s/versionCode 1$/versionCode ${RUN}/" $APP/build.gradle
sed -i "s/versionName \"1.0\"/versionName \"1.${RUN}\"/" $APP/build.gradle

# Zawsze ten sam klucz podpisu, żeby aktualizacje się instalowały
cat >> $APP/build.gradle <<'GRADLE'

android {
    signingConfigs {
        stable {
            storeFile file('../../stable.keystore')
            storePassword 'android'
            keyAlias 'trpg'
            keyPassword 'android'
        }
    }
    buildTypes {
        debug { signingConfig signingConfigs.stable }
        release { signingConfig signingConfigs.stable }
    }
    lint {
        checkReleaseBuilds false
        abortOnError false
    }
}
GRADLE

echo "== 4. Ikona i ekran startowy =="
mkdir -p assets
cp logo.png assets/logo.png
npx capacitor-assets generate --android \
  --iconBackgroundColor '#5e1b2d' --iconBackgroundColorDark '#5e1b2d' \
  --splashBackgroundColor '#5e1b2d' --splashBackgroundColorDark '#5e1b2d' \
  || echo "!! Ikony pominięte — aplikacja będzie miała domyślną ikonę"

npx cap sync android

echo "== 5. Kompilacja =="
cd android
chmod +x gradlew
./gradlew assembleRelease --no-daemon --stacktrace
cd ..
cp android/app/build/outputs/apk/release/app-release.apk BibliotekaTRPG.apk
ls -la BibliotekaTRPG.apk
echo "== Gotowe =="

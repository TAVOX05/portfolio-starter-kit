#!/usr/bin/env bash
# Empaqueta dist/megaderrumbe.html en un APK firmado, sin Gradle.
# Requiere JDK 17+ y el SDK de Android (build-tools y platform 35).
set -euo pipefail
cd "$(dirname "$0")/.."
SDK="${ANDROID_HOME:-$HOME/android-sdk}"
AAPT2="$(find "$SDK" -name aapt2 -type f | sort | tail -1)"; BT="$(dirname "$AAPT2")"
JAR="$(find "$SDK" -name android.jar -path '*android-35/*' | head -1)"
[ -n "$AAPT2" ] && [ -n "$JAR" ] || { echo "No encuentro build-tools o platform 35 en $SDK"; exit 1; }
O=dist/apk; rm -rf "$O"; mkdir -p "$O/assets" "$O/cls" "$O/gen"
cp dist/megaderrumbe.html "$O/assets/index.html"
"$AAPT2" compile --dir android/res -o "$O/res.zip"
"$AAPT2" link -o "$O/base.apk" -I "$JAR" --manifest android/AndroidManifest.xml -A "$O/assets" --java "$O/gen" "$O/res.zip"
javac -nowarn --release 11 -cp "$JAR" -d "$O/cls" $(find android/java "$O/gen" -name '*.java')
"$BT/d8" --release --min-api 26 --lib "$JAR" --output "$O" $(find "$O/cls" -name '*.class')
(cd "$O" && zip -q -j base.apk classes.dex)
"$BT/zipalign" -f -p 4 "$O/base.apk" "$O/aligned.apk"
KEY="${KEYSTORE:-android/local.keystore}"; PASS="${KEYPASS:-megaderrumbe}"
[ -f "$KEY" ] || keytool -genkeypair -keystore "$KEY" -storepass "$PASS" -keypass "$PASS" -alias game -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Megaderrumbe" 2>/dev/null
"$BT/apksigner" sign --ks "$KEY" --ks-pass "pass:$PASS" --out dist/megaderrumbe.apk "$O/aligned.apk"
"$BT/apksigner" verify --print-certs dist/megaderrumbe.apk | head -1
rm -rf "$O" dist/megaderrumbe.apk.idsig; ls -la dist/megaderrumbe.apk

#!/usr/bin/env bash
# Revisa el APK exportado. Uso: BUILD_TOOLS=$ANDROID_HOME/build-tools/36.1.0 tests/check_apk.sh build/juego.apk
set -u; B=${BUILD_TOOLS:?}; A=$1; rc=0
say() { if [ "$2" = 0 ]; then echo "ok     $1"; else echo "FALLA  $1"; rc=1; fi; }
D=$("$B/aapt2" dump badging "$A" 2>/dev/null)
grep -qE "(minSdkVersion|sdkVersion):'31'" <<<"$D"; say "minSdk 31 (Android 12)" $?
grep -q "targetSdkVersion:'35'" <<<"$D"; say "targetSdk 35" $?
grep -q "native-code: 'arm64-v8a'$" <<<"$D"; say "solo arm64-v8a" $?
[ "$(grep -c '^uses-permission' <<<"$D")" -le 2 ] && ! grep -q 'permission.INTERNET' <<<"$D"; say "sin permiso de internet" $?
grep -q "uses-feature: name=.android.hardware.vulkan.version" <<<"$D"; say "exige Vulkan" $?
"$B/apksigner" verify "$A" >/dev/null 2>&1; say "firma válida" $?
"$B/zipalign" -c -P 16 4 "$A" >/dev/null 2>&1; say "bibliotecas alineadas a 16 KB en el zip" $?
[ "$(unzip -l "$A" | grep -c 'shader_cache/SceneForwardMobile')" -ge 44 ]; say "shaders del puesto ya compilados (si falla: tools/hornear.gd)" $?
T=$(mktemp -d); unzip -q "$A" 'lib/arm64-v8a/*' -d "$T"
for so in "$T"/lib/arm64-v8a/*.so; do readelf -lW "$so" | awk '$1=="LOAD" && $NF!="0x4000" && $NF!="0x10000"{f=1} END{exit f}'; say "segmentos de 16 KB: $(basename "$so")" $?; done
exit $rc

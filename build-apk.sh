#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
SDK="/usr/lib/android-sdk"
AAPT="$SDK/build-tools/debian/aapt"
AAPT2="$SDK/build-tools/debian/aapt2"
DX="$SDK/build-tools/debian/dx"
APKSIGNER="$SDK/build-tools/debian/apksigner"
ZIPALIGN="$SDK/build-tools/debian/zipalign"
ANDROID_JAR="$SDK/platforms/android-23/android.jar"

mkdir -p "$ROOT/build/gen" "$ROOT/build/classes" "$ROOT/build/dist" "$ROOT/dist"
rm -rf "$ROOT/build/gen/com" "$ROOT/build/classes/com"

"$AAPT" package -f -m -J "$ROOT/build/gen" -M "$ROOT/AndroidManifest.xml" \
  -S "$ROOT/res" -I "$ANDROID_JAR"

javac -source 8 -target 8 -cp "$ANDROID_JAR" \
  -d "$ROOT/build/classes" \
  "$ROOT/build/gen/com/bsr/characterlab/R.java" \
  "$ROOT/src/com/bsr/characterlab/MainActivity.java"

"$DX" --dex --output="$ROOT/build/classes.dex" "$ROOT/build/classes"

"$AAPT" package -f \
  -M "$ROOT/AndroidManifest.xml" \
  -S "$ROOT/res" \
  -A "$ROOT/assets" \
  -I "$ANDROID_JAR" \
  -F "$ROOT/build/unsigned.apk"

cd "$ROOT/build"
cp unsigned.apk aligned.apk
"$ZIPALIGN" -f 4 aligned.apk "$ROOT/build/dist-aligned.apk"
cp "$ROOT/build/dist-aligned.apk" "$ROOT/build/unsigned-aligned.apk"
cd "$ROOT"

python3 - <<'PY'
import zipfile
apk = '/root/BSR-Character-Lab/build/unsigned-aligned.apk'
with zipfile.ZipFile(apk, 'a', compression=zipfile.ZIP_DEFLATED) as z:
    z.write('/root/BSR-Character-Lab/build/classes.dex', 'classes.dex')
PY

KEYSTORE="$ROOT/build/release.keystore"
if [ ! -f "$KEYSTORE" ]; then
  keytool -genkeypair -v -keystore "$KEYSTORE" -storepass android -keypass android \
    -alias bsr-character-lab -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=BSR Character Lab, OU=Mobile, O=BSR, L=Unknown, C=US" >/dev/null 2>&1
fi

"$APKSIGNER" sign --ks "$KEYSTORE" --ks-key-alias bsr-character-lab \
  --ks-pass pass:android --key-pass pass:android \
  --out "$ROOT/dist/BSR-Character-Lab.apk" "$ROOT/build/unsigned-aligned.apk"

"$APKSIGNER" verify --verbose "$ROOT/dist/BSR-Character-Lab.apk"
echo "$ROOT/dist/BSR-Character-Lab.apk"

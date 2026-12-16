#!/bin/bash
# First run flutter build web --release --no-web-resources-cdn from the project root.
set -euo pipefail
cd "$(dirname "$0")/../.."
export PATH="${JAVA_HOME:?Set JAVA_HOME to JDK 17}/bin:${ANDROID_HOME:?Set ANDROID_HOME to Android SDK}/build-tools/35.0.0:$PATH"
sdk="$ANDROID_HOME/platforms/android-35/android.jar"
src=packaging/offline-android
dir=$(mktemp -d "$PWD/build/apk.XXXXXX")
trap 'rm -rf "$dir"' EXIT
mkdir -p "$dir/assets/canvaskit" "$dir/classes" releases
version=$(python3 -c 'import json;print(json.load(open("build/web/version.json"))["version"])')
code=$(python3 -c 'import json;print(json.load(open("build/web/version.json"))["build_number"])')
out="releases/Sudoku-$version.apk"
cp "$src/index.html" build/web/{main.dart.js,version.json} "$dir/assets/"
cp -R build/web/assets "$dir/assets/"
cp build/web/canvaskit/canvaskit.{js,wasm} "$dir/assets/canvaskit/"
# The APK supplies versioned assets, so do not register a service worker.
python3 - "$dir/assets/flutter_bootstrap.js" <<'PY'
from pathlib import Path
import sys
text=Path('build/web/flutter_bootstrap.js').read_text()
prefix, marker, tail=text.rpartition('_flutter.loader.load(')
assert marker and '"useLocalCanvasKit":true' in prefix
Path(sys.argv[1]).write_text(prefix+marker+"{config:{canvasKitVariant:'full',canvasKitBaseUrl:'/canvaskit/'}});\n")
PY
aapt2 compile --dir "$src/res" -o "$dir/res.zip"
aapt2 link -I "$sdk" --manifest "$src/AndroidManifest.xml" -A "$dir/assets" --version-code "$code" --version-name "$version" -o "$dir/base.apk" "$dir/res.zip"
javac --release 17 -cp "$sdk" -d "$dir/classes" "$src/SudokuActivity.java"
d8 --min-api 26 --lib "$sdk" --output "$dir" "$dir/classes/dev/karthik/sudoku/"*.class
(cd "$dir" && zip -q base.apk classes.dex)
zipalign -f 4 "$dir/base.apk" "$dir/aligned.apk"
# Keep this app's signing identity local and stable across upgrades.
umask 077
mkdir -p .signing
key=.signing/sudoku.p12
pass=.signing/password
if [[ ! -f "$key" ]]; then
  openssl rand -hex 32 > "$pass"
  keytool -genkeypair -keystore "$key" -storepass:file "$pass" -storetype PKCS12 -alias sudoku -keyalg RSA -keysize 3072 -validity 10000 -dname "CN=Sudoku Personal"
fi
apksigner sign --ks "$key" --ks-pass "file:$pass" --v4-signing-enabled false --out "$dir/signed.apk" "$dir/aligned.apk"
apksigner verify --verbose "$dir/signed.apk"
zipalign -c 4 "$dir/signed.apk"
cp "$dir/signed.apk" "$out"
chmod 644 "$out"
aapt dump badging "$out" | head -n 12

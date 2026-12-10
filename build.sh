#!/usr/bin/env bash
# Builds PARALLAX.apk from index.html (+ icon.png) using Capacitor. Run by GitHub Actions.
set -euo pipefail
ROOT="$(pwd)"

rm -rf app
mkdir -p app/www
cp index.html app/www/index.html
cd app

echo "=== 1/4 Install Capacitor ==="
cat > package.json <<'JSON'
{ "name": "parallax-hud", "version": "1.0.0", "private": true }
JSON
npm install --no-audit --no-fund \
  @capacitor/core@7 @capacitor/cli@7 @capacitor/android@7 \
  @capacitor/filesystem@7 @capacitor/share@7

cat > capacitor.config.json <<'JSON'
{
  "appId": "com.parallax.hud",
  "appName": "PARALLAX",
  "webDir": "www",
  "backgroundColor": "#000000",
  "server": { "androidScheme": "https" }
}
JSON

echo "=== 2/4 Create Android project ==="
npx cap add android

echo "=== 3/4 Camera permission, landscape, fullscreen, icon ==="
python3 - <<'PY'
import re
# Manifest: camera permission + landscape
p = 'android/app/src/main/AndroidManifest.xml'
s = open(p, encoding='utf-8').read()
if 'screenOrientation' not in s:
    s = s.replace('<activity', '<activity android:screenOrientation="sensorLandscape"', 1)
perm = ('    <uses-permission android:name="android.permission.CAMERA" />\n'
        '    <uses-feature android:name="android.hardware.camera" android:required="false" />\n')
if 'permission.CAMERA' not in s:
    s = s.replace('</manifest>', perm + '</manifest>')
open(p, 'w', encoding='utf-8').write(s)

# Theme: hide status bar, draw into the notch area
p = 'android/app/src/main/res/values/styles.xml'
s = open(p, encoding='utf-8').read()
m = re.search(r'<style name="AppTheme\.NoActionBar"[^>]*>', s)
if m:
    add = ('\n        <item name="android:windowFullscreen">true</item>'
           '\n        <item name="android:windowLayoutInDisplayCutoutMode">shortEdges</item>')
    s = s[:m.end()] + add + s[m.end():]
    open(p, 'w', encoding='utf-8').write(s)
else:
    print('NOTE: theme not found, skipping fullscreen tweak')
PY

if [ -f "$ROOT/icon.png" ]; then
  for f in $(find android/app/src/main/res -name 'ic_launcher*.png'); do
    size=$(identify -format '%wx%h' "$f" 2>/dev/null || true)
    [ -n "$size" ] && convert "$ROOT/icon.png" -resize "${size}!" "$f" || true
  done
  for f in $(find android/app/src/main/res -name 'ic_launcher_background.xml'); do
    sed -i 's/#[0-9A-Fa-f]\{6\}/#000000/' "$f" || true
  done
fi

echo "=== 4/4 Build APK ==="
cd android
chmod +x gradlew
./gradlew assembleDebug --no-daemon --stacktrace
cd ..
cp android/app/build/outputs/apk/debug/app-debug.apk "$ROOT/PARALLAX.apk"
ls -la "$ROOT/PARALLAX.apk"

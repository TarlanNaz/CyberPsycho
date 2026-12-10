#!/usr/bin/env bash
set -euo pipefail

output=${1:?Укажите абсолютный каталог для APK}
sdk=${ANDROID_HOME:?Укажите ANDROID_HOME}
mkdir -p "$output"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

release=https://github.com/godotengine/godot-builds/releases/download/3.5.1-stable
curl -fsSL --retry 3 "$release/Godot_v3.5.1-stable_linux_headless.64.zip" -o "$work/editor.zip"
curl -fsSL --retry 3 "$release/Godot_v3.5.1-stable_export_templates.tpz" -o "$work/templates.tpz"

export XDG_CONFIG_HOME="$work/config"
export XDG_DATA_HOME="$work/data"
templates="$XDG_DATA_HOME/godot/templates/3.5.1.stable"
mkdir -p "$XDG_CONFIG_HOME/godot" "$templates"
unzip -q "$work/editor.zip" -d "$work"
unzip -jq "$work/templates.tpz" templates/android_debug.apk templates/android_release.apk -d "$templates"

keystore="$work/debug.keystore"
keytool -genkeypair -keyalg RSA -alias androiddebugkey -keypass android \
  -keystore "$keystore" -storepass android -dname 'CN=Android Debug,O=Android,C=US' -validity 9999
cat > "$XDG_CONFIG_HOME/godot/editor_settings-3.tres" <<EOF
[gd_resource type="EditorSettings" format=2]

[resource]
export/android/android_sdk_path = "$sdk"
export/android/debug_keystore = "$keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
EOF

editor="$work/Godot_v3.5.1-stable_linux_headless.64"
"$editor" --version
apk="$work/cyberpsycho-debug.apk"
"$editor" --path "$PWD" --export-debug Android "$apk"
"$sdk/build-tools/30.0.3/apksigner" verify --print-certs "$apk"
unzip -Z1 "$apk" > "$work/apk-entries"
grep -Fx 'lib/arm64-v8a/libgodot_android.so' "$work/apk-entries"
grep -Fx 'lib/armeabi-v7a/libgodot_android.so' "$work/apk-entries"
grep -Fx 'assets/project.binary' "$work/apk-entries"
install -m 644 "$apk" "$output/"

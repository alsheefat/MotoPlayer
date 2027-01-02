#!/usr/bin/env bash
# Builds a debug APK on a GitHub runner and publishes it as a pre-release.
# A failed build publishes the end of its log instead.
cd "$(dirname "$0")/.."
mkdir -p build

main() {
  set -euo pipefail
  V=4.7-stable
  base=https://github.com/godotengine/godot/releases/download/$V
  curl -fsSL -o /tmp/godot.zip "$base/Godot_v${V}_linux.x86_64.zip"
  curl -fsSL -o /tmp/templates.tpz "$base/Godot_v${V}_export_templates.tpz"
  unzip -qo /tmp/godot.zip -d /tmp/godot
  godot=/tmp/godot/Godot_v${V}_linux.x86_64
  templates="$HOME/.local/share/godot/export_templates/4.7.stable"
  mkdir -p "$templates"
  unzip -qoj /tmp/templates.tpz templates/android_debug.apk templates/android_release.apk templates/version.txt -d "$templates"

  python3 -m venv /tmp/venv
  /tmp/venv/bin/pip install -q scons==4.9.1
  git clone -q --depth 1 --branch 10.0.0-stable https://github.com/godotengine/godot-cpp native/godot-cpp
  (cd native && /tmp/venv/bin/scons -j"$(nproc)" platform=linux target=template_debug)
  (cd native && /tmp/venv/bin/scons -j"$(nproc)" platform=android arch=arm64 target=template_debug ndk_version="$(basename "$ANDROID_NDK_LATEST_HOME")")

  keytool -genkeypair -keystore /tmp/debug.keystore -storepass android -keypass android \
    -alias androiddebugkey -dname "CN=Android Debug" -keyalg RSA -keysize 2048 -validity 10000
  export GODOT_ANDROID_KEYSTORE_DEBUG_PATH=/tmp/debug.keystore
  export GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey
  export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
  mkdir -p "$HOME/.config/godot"
  printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\nexport/android/android_sdk_path = "%s"\nexport/android/java_sdk_path = "%s"\n' \
    "$ANDROID_HOME" "$JAVA_HOME_17_X64" > "$HOME/.config/godot/editor_settings-4.7.tres"

  mkdir -p game/.godot
  echo "res://motoplayer.gdextension" > game/.godot/extension_list.cfg
  "$godot" --headless --path game --import
  timeout 120 "$godot" --headless --path game --script res://smoke_test.gd
  "$godot" --headless --path game --export-debug Android "$PWD/build/MotoPlayer.apk"
  unzip -l build/MotoPlayer.apk | grep libmotoplayer
}

main 2>&1 | tee build/log.txt
status=${PIPESTATUS[0]}

if [ "$status" = 0 ]; then
  gh release create "test-$GITHUB_RUN_NUMBER" build/MotoPlayer.apk --target "$GITHUB_SHA" --prerelease \
    --title "Test build $GITHUB_RUN_NUMBER" --notes "Debug APK for arm64 phones. Uninstall any earlier test build first."
else
  tail -c 8000 build/log.txt > build/tail.txt
  gh release create "failed-$GITHUB_RUN_NUMBER" --target "$GITHUB_SHA" --prerelease \
    --title "Failed build $GITHUB_RUN_NUMBER" --notes-file build/tail.txt
fi
exit "$status"

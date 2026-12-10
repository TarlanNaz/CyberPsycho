#!/usr/bin/env bash
set -euo pipefail

output=${1:?Укажите абсолютный каталог для RPM}
mkdir -p "$output/rpm"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

release=https://github.com/savegame/godot/releases/download/v3.5.1-stable-sailfish-3
for asset in godot.x11.opt.tools.x64 godot.sailfish.opt.arm64 godot.sailfish.opt.arm; do
  curl -fsSL --retry 3 "$release/$asset" -o "$work/$asset"
done
(
  cd "$work"
  sha256sum --check --strict <<'EOF'
160fd8be6ddf1cb45381f6307aa7c45d6833a25de893bbe5f5578d5ab40f45b7  godot.x11.opt.tools.x64
ce9ad930b19285fe8ee2549affd27984a9db467967b7eea24b09165e66e47915  godot.sailfish.opt.arm64
763635f198b8c5c83511aaf47ea6da10663c7f95b65349de80425d4e770b8a52  godot.sailfish.opt.arm
EOF
)
chmod +x "$work/godot.x11.opt.tools.x64"

project="$work/project"
mkdir -p "$project"
git ls-files -z | tar --null -T - -cf - | tar -xf - -C "$project"
cp tools/aurora/export_presets.cfg "$project/export_presets.cfg"

editor="$work/godot.x11.opt.tools.x64"
"$editor" --version
LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a "$editor" --audio-driver Dummy \
  --path "$project" --export-pack SailfishOS "$work/cyberpsycho.pck"
test -s "$work/cyberpsycho.pck"

install -m 644 "$work"/godot.sailfish.opt.* "$work/cyberpsycho.pck" tools/aurora/*.spec tools/aurora/*.desktop "$output/rpm/"
for size in 86 108 128 172; do
  convert assets/menu/arena.png -thumbnail "${size}x${size}^" -gravity center \
    -extent "${size}x${size}" "PNG32:$output/rpm/icon-$size.png"
done

sdk=hub.omp.ru/public/sdk-build-tools:5.1.5@sha256:7e9cbced02b42f8addb224e2eecf4a73e31e7581e7a0d68812b0df20857aaaaf
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp \
  -e AURORA_SIGN_KEY_B64 -e AURORA_SIGN_CERT_B64 \
  -v "$output:/sources" -w /sources --entrypoint bash "$sdk" -euo pipefail -c '
    key_b64=${AURORA_SIGN_KEY_B64:-}
    cert_b64=${AURORA_SIGN_CERT_B64:-}
    if [[ -n "$key_b64" || -n "$cert_b64" ]]; then
      : "${key_b64:?Требуется AURORA_SIGN_KEY_B64}" "${cert_b64:?Требуется AURORA_SIGN_CERT_B64}"
      umask 077
      printf "%s" "$key_b64" | base64 -d > /tmp/aurora-key.pem
      printf "%s" "$cert_b64" | base64 -d > /tmp/aurora-cert.pem
      umask 022
      apptool config --sign-key /tmp/aurora-key.pem --sign-cert /tmp/aurora-cert.pem
    fi
    unset key_b64 cert_b64 AURORA_SIGN_KEY_B64 AURORA_SIGN_CERT_B64
    apptool build --arm32 --arm64 --nosign --noval
    apptool sign
    for arch in aarch64 armv7hl; do
      package="RPMS/io.github.tarlannaz.cyberpsycho-1.0.0-1.$arch.rpm"
      test -s "$package"
      test "$(rpm -qp --qf "%{ARCH}" "$package")" = "$arch"
      rpm -qpl "$package"
      rpmsign-external dump "$package"
    done
  '

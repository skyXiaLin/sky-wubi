#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WIN="$ROOT/windows"
STAGE="$WIN/stage"
OUT="$WIN/dist"
VENDOR="$WIN/vendor"
NSIS="${MAKENSIS:-makensis}"
# This directory contains only generated public installation resources.
rm -rf -- "$STAGE"
mkdir -p "$STAGE/data" "$STAGE/config" "$STAGE/Licenses" "$OUT" "$VENDOR"
INSTALLER="$VENDOR/weasel-0.18.0.0-installer.exe"
if [ ! -f "$INSTALLER" ]; then
  curl --fail --location --retry 3 'https://github.com/rime/weasel/releases/download/0.18.0/weasel-0.18.0.0-installer.exe' --output "$INSTALLER.download"
  mv "$INSTALLER.download" "$INSTALLER"
fi
EXPECTED=f2eebdc008df4516a3392fb581885974a1af4a66aef8609bbdc9f7910b9943a8
if command -v sha256sum >/dev/null; then
  ACTUAL="$(sha256sum "$INSTALLER" | cut -d ' ' -f1)"
else
  ACTUAL="$(shasum -a 256 "$INSTALLER" | cut -d ' ' -f1)"
fi
[ "$ACTUAL" = "$EXPECTED" ] || { echo 'ERROR: upstream installer SHA-256 mismatch' >&2; exit 1; }
cp "$ROOT/shared/dictionaries/"*.dict.yaml "$STAGE/data/"
cp "$ROOT/macos/Resources/Rime/sky_pinyin_extra.dict.yaml" "$STAGE/data/"
python3 "$ROOT/shared/dictionaries/stage_dictionaries.py" \
  --wubi "$ROOT/shared/dictionaries/wubi86.dict.yaml" \
  --pinyin "$ROOT/shared/dictionaries/pinyin_simp.dict.yaml" \
  --output "$STAGE/data"
cp "$WIN/config/"*.schema.yaml "$STAGE/data/"
cp "$WIN/config/weasel.custom.yaml" "$STAGE/data/"
cp "$WIN/config/default-off.yaml" "$STAGE/data/default.yaml"
cp "$WIN/config/learning-on.yaml" "$STAGE/config/"
cp "$WIN/config/sky_learning.yaml" "$STAGE/config/learning-off.yaml"
cp "$WIN/config/sky_learning.yaml" "$STAGE/data/"
cp "$WIN/config/"*.lua "$STAGE/data/"
mkdir -p "$STAGE/data/lua"
cp "$WIN/config/lua/"*.lua "$STAGE/data/lua/"
cp "$ROOT/shared/branding/sky-wubi.ico" "$STAGE/"
cp "$ROOT/shared/licenses/"*.txt "$STAGE/Licenses/"
cp "$WIN/README.txt" "$WIN/NOTICE.txt" "$STAGE/"
cd "$WIN/installer"
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    STAGE="$(cygpath -w "$STAGE")"; OUT="$(cygpath -w "$OUT")"; VENDOR="$(cygpath -w "$VENDOR")"
    export MSYS_NO_PATHCONV=1
    PREFIX=/;;
  *) PREFIX=-;;
esac
for MODE in LearningOn LearningOff Restore; do
  "$NSIS" "${PREFIX}V2" "${PREFIX}DSTAGE=$STAGE" "${PREFIX}DOUTDIR=$OUT" "${PREFIX}DMODE=$MODE" settings.nsi
done
"$NSIS" "${PREFIX}V2" "${PREFIX}DSTAGE=$STAGE" "${PREFIX}DOUTDIR=$OUT" "${PREFIX}DVENDOR=$VENDOR" setup.nsi
echo "Built: $OUT/sky-wubi-windows-1.2.6-setup.exe"

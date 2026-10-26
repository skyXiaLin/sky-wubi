#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WIN="$ROOT/windows"
STAGE="$WIN/stage"
OUT="$WIN/dist"
VENDOR="$WIN/vendor"
NSIS="${MAKENSIS:-makensis}"
mkdir -p "$STAGE/data" "$STAGE/config" "$STAGE/Licenses" "$OUT" "$VENDOR"
INSTALLER="$VENDOR/weasel-0.17.4.0-installer.exe"
if [ ! -f "$INSTALLER" ]; then
  curl --fail --location --retry 3 'https://github.com/rime/weasel/releases/download/0.17.4/weasel-0.17.4.0-installer.exe' --output "$INSTALLER.download"
  mv "$INSTALLER.download" "$INSTALLER"
fi
EXPECTED=cf509534a8f5f8af9c98ed7cbb8f135439f145a8cbe7e50ede42bb5b5ab45c29
if command -v sha256sum >/dev/null; then
  ACTUAL="$(sha256sum "$INSTALLER" | cut -d ' ' -f1)"
else
  ACTUAL="$(shasum -a 256 "$INSTALLER" | cut -d ' ' -f1)"
fi
[ "$ACTUAL" = "$EXPECTED" ] || { echo 'ERROR: upstream installer SHA-256 mismatch' >&2; exit 1; }
cp "$ROOT/shared/dictionaries/"*.dict.yaml "$STAGE/data/"
cp "$WIN/config/"*.schema.yaml "$STAGE/data/"
cp "$WIN/config/weasel.custom.yaml" "$STAGE/data/"
cp "$WIN/config/default-off.yaml" "$STAGE/data/default.yaml"
cp "$WIN/config/default-"*.yaml "$STAGE/config/"
cp "$ROOT/shared/branding/sky-wubi.ico" "$STAGE/"
cp "$ROOT/shared/licenses/"*.txt "$STAGE/Licenses/"
cp "$WIN/README.txt" "$WIN/NOTICE.txt" "$STAGE/"
cd "$WIN/installer"
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    STAGE="$(cygpath -m "$STAGE")"; OUT="$(cygpath -m "$OUT")"; VENDOR="$(cygpath -m "$VENDOR")"
    export MSYS_NO_PATHCONV=1
    PREFIX=/;;
  *) PREFIX=-;;
esac
for MODE in LearningOn LearningOff Restore; do
  "$NSIS" "${PREFIX}V2" "${PREFIX}DSTAGE=$STAGE" "${PREFIX}DOUTDIR=$OUT" "${PREFIX}DMODE=$MODE" settings.nsi
done
"$NSIS" "${PREFIX}V2" "${PREFIX}DSTAGE=$STAGE" "${PREFIX}DOUTDIR=$OUT" "${PREFIX}DVENDOR=$VENDOR" setup.nsi
echo "Built: $OUT/sky-wubi-windows-0.1.0-setup.exe"

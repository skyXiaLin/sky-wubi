#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/Vendor"
shasum -a 256 -c SHA256SUMS.txt
# Restore pinned upstream archives offline; do not overwrite an edited directory.
if [[ ! -d dist ]]; then
    tar -xjf rime-33e7814-macOS-universal.tar.bz2
fi
if [[ ! -d rime-wubi-152a0d3f3efe40cae216d1e3b338242446848d07 ]]; then
    tar -xzf wubi.tar.gz
fi
if [[ ! -d rime-pinyin-simp-0c6861ef7420ee780270ca6d993d18d4101049d0 ]]; then
    tar -xzf pinyin.tar.gz
fi
echo 'Pinned engine and dictionaries are ready. No network download or installation performed.'

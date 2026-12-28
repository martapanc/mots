#!/bin/bash
# Puts the Matxa model (Catalan voices, 141 MB, free for non-commercial use) in data/voices/, where the app's build
# takes it from. Copies Practica's if it is there; otherwise downloads the same file.
set -euo pipefail
cd "$(dirname "$0")/.."

SHA=e84f76ca4527a862018e2a8e166d81f116d631aa21daed3edc7d7531da777c76
FILE=matxa_multiaccent_wavenext_e2e.onnx
URL="https://huggingface.co/projecte-aina/matxa-tts-cat-multiaccent/resolve/3197e253f147cf9e39106bf47d8505c9004065cc/$FILE"
PRACTICA="../practica/data/models/matxa/$FILE"
OUT=data/voices/matxa.onnx

ok() { [[ -f "$1" ]] && echo "$SHA  $1" | shasum -a 256 -c - >/dev/null 2>&1; }

if ok "$OUT"; then echo "The Matxa model is already there."; exit; fi
mkdir -p data/voices
if ok "$PRACTICA"; then cp "$PRACTICA" "$OUT.part"; else curl -fL --progress-bar -o "$OUT.part" "$URL"; fi
ok "$OUT.part" || { echo "The file is damaged: run this again." >&2; exit 1; }
mv "$OUT.part" "$OUT"
echo "Matxa model ready: $OUT"

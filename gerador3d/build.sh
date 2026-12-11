#!/bin/bash
# Gera o vídeo completo: narração -> linha do tempo -> quadros 3D -> áudio -> mp4
set -e
cd "$(dirname "$0")"
OUT=${1:-../videos/numero-na-cabeca-parte-1.mp4}
[ -d node_modules ] || npm install
python3 -c "import edge_tts" 2>/dev/null || pip install edge-tts
[ -f audio/words.json ] || SSL_CERT_FILE=${SSL_CERT_FILE:-/root/.ccr/ca-bundle.crt} python3 tts.py audio
python3 timeline.py audio
rm -rf frames && node render.js frames 30
python3 audio.py audio
ffmpeg -v error -y -framerate 30 -i frames/f%05d.jpg -i mix.wav \
  -c:v libx264 -preset slow -crf 18 -pix_fmt yuv420p -profile:v high -movflags +faststart \
  -af "loudnorm=I=-14:TP=-1.0:LRA=11" -c:a aac -b:a 192k -ar 44100 -shortest "$OUT"
echo "pronto: $OUT"

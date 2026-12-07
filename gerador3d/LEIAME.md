# Gerador 3D (Blender) — "A cada 100 anos"

Requisitos: `pip install bpy edge-tts numpy pillow`, ffmpeg.

1. `python3 tts.py` — narração (falas.json) com tempo de cada palavra
2. `python3 render.py previa` — 1 quadro por plano (conferência)
3. `python3 render.py quadros 0 9999` — todos os quadros (Cycles, 720x1280, retomável)
4. `python3 audio.py` — narração + trilha + efeitos
5. `python3 montagem.py` — upscale 1080x1920, legendas, contador, CTA e áudio -> `videos/`

Para uma história nova: troque `falas.json`, rode o tts e ajuste os planos em `cenas.py` (lista SHOTS).

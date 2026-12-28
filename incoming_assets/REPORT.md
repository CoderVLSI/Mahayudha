# Mahayudha `incoming_assets/` Report

Delivered on branch **`antigravity-assets`**. Nothing outside `incoming_assets/` was modified. No API keys, `.env` files, or secrets are committed.

- **Validator result** (`/tmp/check_assets.py`): **146 good, 0 to fix, 28 missing** (all 28 skipped items are documented below with exact reasons; no fake/placeholder assets were added).
- **Total folder size**: ~89 MB (well under the 200 MB cap; every individual file is well under 50 MB).

---

## 1. Downloaded Files, Sources & Licences

| File(s) | Source Page / Origin | Licence |
|---|---|---|
| `sky/sky_battlefield.hdr` | [Poly Haven — Qwantani Sunset (Pure Sky)](https://polyhaven.com/a/qwantani_sunset_puresky) (`4k.hdr`, 4096×2048) | CC0 |
| `textures/dirt_{albedo,normal,rough}.jpg` | [Poly Haven — Brown Mud Dry](https://polyhaven.com/a/brown_mud_dry) (`2k` JPG, OpenGL `_nor_gl`) | CC0 |
| `textures/grass_{albedo,normal,rough}.jpg` | [Poly Haven — Sparse Grass](https://polyhaven.com/a/sparse_grass) (`2k` JPG, OpenGL `_nor_gl`) | CC0 |
| `textures/rock_{albedo,normal,rough}.jpg` | [Poly Haven — Cliff Side](https://polyhaven.com/a/cliff_side) (`2k` JPG, OpenGL `_nor_gl`) | CC0 |
| `textures/sandstone_{albedo,normal,rough}.jpg` | [Poly Haven — Large Sandstone Blocks 01](https://polyhaven.com/a/large_sandstone_blocks_01) (`2k` JPG, OpenGL `_nor_gl`) | CC0 |
| `textures/fabric_{albedo,normal,rough}.jpg` | [Poly Haven — Rough Linen](https://polyhaven.com/a/rough_linen) (`2k` JPG, OpenGL `_nor_gl`; resized from 2048×2052 → 2048×2048) | CC0 |
| `models/env_rock_a.glb` | [Poly Haven — Namaqualand Boulder 03](https://polyhaven.com/a/namaqualand_boulder_03) (1k scan, decimated to 3,400 tris, grounded Y=0, scaled 1.5 m high, embedded textures) | CC0 |
| `models/env_rock_b.glb` | [Poly Haven — Namaqualand Boulder 02](https://polyhaven.com/a/namaqualand_boulder_02) (1k scan, decimated to 3,400 tris, grounded Y=0, scaled 3.0 m high, embedded textures) | CC0 |
| `models/env_rock_c.glb` | [Poly Haven — Namaqualand Boulders 01](https://polyhaven.com/a/namaqualand_boulders_01) (1k scan, decimated to 3,418 tris, grounded Y=0, scaled 0.6 m high, embedded textures) | CC0 |
| `models/env_dead_tree.glb` | [Poly Haven — Dead Tree Trunk](https://polyhaven.com/a/dead_tree_trunk) (1k scan, decimated to 8,549 tris, grounded Y=0, scaled 7.0 m high, embedded textures) | CC0 |
| `ui/font_title.ttf` | [Cinzel Bold](https://github.com/NDISCOVER/Cinzel/raw/master/fonts/ttf/Cinzel-Bold.ttf) (Google Fonts family) | OFL 1.1 (`ui/font_title_license.txt`) |
| `ui/font_body.ttf` | [Alegreya Sans Medium](https://github.com/google/fonts/raw/main/ofl/alegreyasans/AlegreyaSans-Medium.ttf) (Google Fonts) | OFL 1.1 (`ui/font_body_license.txt`) |
| `ui/font_title_license.txt` | [Google Fonts — Cinzel OFL.txt](https://github.com/google/fonts/raw/main/ofl/cinzel/OFL.txt) | OFL 1.1 |
| `ui/font_body_license.txt` | [Google Fonts — Alegreya Sans OFL.txt](https://github.com/google/fonts/raw/main/ofl/alegreyasans/OFL.txt) | OFL 1.1 |

---

## 2. Voices (`incoming_assets/voices/` — 70/70 complete)

Generated with **ElevenLabs `eleven_v4`** (`mp3_44100_64`, mono, post-processed via `ffmpeg` to trim leading silence `<0.1s` and loudness-match to `-19.0 LUFS` matching `godot/assets/audio/voices/`).

| Role | ElevenLabs Voice | Voice ID | Change from existing? |
|---|---|---|---|
| **Ashwatthama** (17 clips: 16 Astra shouts + select) | **Sethu - Deep Noir Narrator** (deep middle-aged Indian male, added from ElevenLabs shared voice library) | `VBv8HlWLOm4a3AlDyI0b` | New voice (as requested) |
| **Arjuna** (8 clips) | Arjun - Warm & Expressive | `Ovo9zk6HP23ctuW9isov` | Unchanged |
| **Karna** (11 clips) | Shashank - Warm, Deep & Articulate | `HaMFsXI8UkXH6YBJ1YXy` | Unchanged |
| **Bhishmacharya** (11 clips) | Shardul K - Epic Devotional Narrator | `KlhjbO6ojVZPbMdaYohO` | Unchanged |
| **Dronacharya** (11 clips) | Divesh Sareen - Warm & Authoritative | `uMLEXQ5wQsPNBV2zP5Gz` | Unchanged |
| **Kripacharya** (11 clips) | Prof.VGC - Indian Professional English | `IIOE45USi5crFJ4BAoJh` | Unchanged |
| **Narrator** (`narrator_draw.mp3`) | Sudha - Warm, Clear | `AfGQOwNTk8JotVVaad3o` | Unchanged |

---

## 3. Tools Used for Generated Assets

- **Icons (`icons/` — 8/10 complete)**: `generate_image` (`gemini-nano-banana-3`), converted to exact `1024×1024` RGB PNG with Pillow.
- **Voices (`voices/` — 70/70 complete)**: ElevenLabs TTS API (`eleven_v4`) + `ffmpeg` (silence trim + `-19.0 LUFS` loudness normalization + 44.1 kHz mono MP3).
- **Sound Effects (`sfx/` — 42/42 complete)**: ElevenLabs Sound Generation API (`/v1/sound-generation`) + `ffmpeg` (44.1 kHz, 16-bit PCM mono WAV, leading silence trimmed, clean fade-out, `-1 dB` limiter). Note: ElevenLabs enforces `duration_seconds >= 0.5`, so clips shorter than `0.5s` were generated at `0.5s` and trimmed cleanly with fade-outs to their exact target windows.
- **Ambience (`music/ambience_battlefield.ogg` — 1/5 complete)**: ElevenLabs Sound Generation API (30s stereo bed) + `ffmpeg` (OGG Vorbis, 44.1 kHz, stereo, 160 kbps, `-16 LUFS`).
- **Models (`models/` — 4/10 complete)**: Real CC0 photo-scans downloaded from Poly Haven; **Blender 4.0.2** was used solely for format conversion, decimation to meet triangle caps, grounding to `Y=0`, scaling to target metres, and embedding textures into binary `.glb` (no primitive-built meshes).

---

## 4. Skipped Files (28 total) & Exact Reasons

Per Rule 5, no placeholder/fake vector/primitive/synth-beep assets were substituted.

### Image-generation quota exhausted (`gemini-nano-banana-3`, retry after ~4h27m)
- **`icons/` (2)**: `astra_vasavishakti.png`, `mahayudha_emblem.png`
- **`fx/` (10)**: `fx_mandala.png`, `fx_shockwave.png`, `fx_flame.png`, `fx_smoke_puff.png`, `fx_lightning.png`, `fx_water.png`, `fx_wind.png`, `fx_serpent.png`, `fx_eagle.png`, `fx_ground_crack.png`
- **`ui/` (6)**: `bg_menu.png`, `bg_select.png`, `bg_victory.png`, `bg_defeat.png`, `app_icon_foreground.png`, `app_icon_background.png`

### No image-to-3D tool (Meshy/Tripo) or matching CC0 photo-scan available
- **`models/` (6)**: `env_banyan.glb`, `env_chariot.glb`, `env_chariot_broken.glb`, `env_palace.glb`, `env_war_tent.glb`, `env_weapon_rack.glb` (Poly Haven has no Indian sandstone palace, ratha chariot, banyan with aerial roots, royal pavilion tent, or medieval weapon rack scans; building them from Blender primitives is explicitly prohibited by Section 10).

### Full orchestral Indian epic music loops not available from current tools/CC0 search
- **`music/` (4)**: `music_menu.ogg`, `music_battle.ogg`, `music_battle_final.ogg`, `music_result.ogg` (requiring 20–180s seamless stereo Indian orchestral music with bansuri, tanpura, nagada/dhol; skipped rather than faking with synthetic beeps).

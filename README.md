# Mahayudha

A 3D Kurukshetra battler with **archery duels** (six heroes, 16 astras) and **mace duels** (Bhima vs Duryodhana), built with **Godot 4.3**, procedurally modeled **Blender 4.0** assets, synthesized & AI-extensible **Shankha / Astra SFX**, custom **GLSL shaders**, and a **Cloud Run-ready FastAPI + WebSocket multiplayer backend**.

---

## Architecture

```
Mahayudha/
├── godot/
│   ├── project.godot            # Godot 4.3 project config (1280x720, gl_compatibility)
│   ├── export_presets.cfg       # Linux Desktop & Android APK export presets
│   ├── autoload/
│   │   ├── game_state.gd        # 6 archers, 2 mace fighters, 16 astras, match state
│   │   ├── audio_manager.gd     # 19 procedural PCM SFX + AI SFX API integration
│   │   └── network_client.gd    # REST room management + WebSocket match relay
│   ├── scenes/
│   │   ├── main_menu.tscn       # Live 3D title screen & settings
│   │   ├── char_select.tscn     # Hero roster & classic duel presets
│   │   ├── astra_select.tscn    # 16-Astra library & 5-slot loadout deck
│   │   ├── multiplayer_lobby.tscn # Room-code creation/join lobby
│   │   ├── arena.tscn           # 3D Kurukshetra battlefield
│   │   ├── mace_duel.tscn       # Bhima vs Duryodhana
│   │   └── hud.tscn             # Battle HUD, Astra bar, timer, Victory/Defeat
│   ├── scripts/
│   │   ├── arena.gd             # Battlefield orchestration, camera, 5:00 timer
│   │   ├── archer.gd            # Player, tactical AI, & remote archer controller
│   │   ├── projectile.gd        # Arrow & Astra projectiles (homing, volley, AoE)
│   │   ├── vfx_spawner.gd       # Ground sigils, sky beams, vortices, arrow trails
│   │   ├── battlefield.gd       # Terrain, grass, surfaces
│   │   ├── mace_*.gd            # Mace duel: fighter, rig, scene, selection
│   │   ├── menu_stage.gd        # Living battlefield behind the main menu
│   │   └── *.gd                 # UI scene controllers
│   ├── shaders/                 # 6 custom .gdshader files (sky, sigil, beam, vortex, plume, trail)
│   └── assets/
│       ├── models/              # Heroes, bows, arrows, maces, chariots and props (.glb)
│       ├── icons/               # Portraits, Astra icons, quiver & logo
│       └── audio/               # Voices, sound effects and ambience
├── backend/
│   ├── main.py                  # FastAPI + WebSockets relay & /api/sfx/generate proxy
│   ├── requirements.txt
│   ├── Procfile                 # Starter Tier Cloud Run (--no-build) entrypoint
│   ├── Dockerfile.byop          # Optional BYOP container build (PORT=8080)
│   ├── deploy_cloudrun.md       # Exact gcloud run deploy guide
│   └── test_backend.py          # Unittest suite (5/5 passing)
├── tools/
│   ├── blender/                 # Procedural Blender 4.0 scripts & export_manifest.json
│   └── audio/                   # sfx_prompts.json & WAV preview generator
└── scripts/
    ├── setup_tools.sh           # Install Godot 4.3, Blender, python3-numpy, optional templates
    ├── build_desktop.sh         # Headless Linux Desktop release export
    └── build_android.sh         # Headless Android APK debug/release export
```

---

## Controls

| Input | Action |
|---|---|
| `W` `A` `S` `D` / Arrow Keys | Move & strafe |
| `Left Mouse` / `Space` | Hold to draw bow, release to fire (tap for quick shot) |
| `Shift` / `Ctrl` | Jump |
| `Q` / `Alt` | Dodge roll (brief invulnerability frames) |
| `1` – `5` | Cast equipped Astras |
| `R` | Reload quiver / trigger ready ultimate |
| `Esc` | Pause menu |

### Mobile & Touch Controls

Touch controls are automatically displayed on Android / touch-enabled devices (`expand` full-screen aspect):
- **Bottom-left virtual joystick** — multi-touch movement & strafing.
- **Right-half screen drag** — smooth 2D yaw + pitch crosshair aiming with soft target lock-on.
- **Bottom-right combat cluster** — `FIRE BOW` (hold to draw with charge ring, release to fire), `DODGE`, `JUMP`, 5 Astra skill buttons (`1`–`5`), quiver counter, and `R` reload.
- **Dynamic crosshair & procedural animations** — ornate gold reticle contracts as you draw, shifts crimson-gold on target lock, and flashes an X-hitmarker on impact/crit; all heroes feature procedural idle breathing, run/strafe lean + footstep dust, sideways bow-draw stance & recoil, 360° dodge roll, jump stretch/landing squash, Astra cast surge, hit flinch, and defeat collapse.

---

## Playable Characters (Kurukshetra Roster)

| Hero | Weapon | Profile |
|---|---|---|
| **Arjuna** (`arjuna`) | Gandiva Bow | Pandava Prince — balanced speed/power, high accuracy |
| **Karna** (`karna`) | Vijaya Bow | Anga King — heavy damage, sun-gold blazing aura |
| **Bhishmacharya** (`bhishmacharya`) | Silver Great Bow | Grand Patriarch — high HP & defense, glacial precision |
| **Dronacharya** (`dronacharya`) | Gilded Bow | Supreme Guru — fast cooldowns, tactical mastery |
| **Kripacharya** (`kripacharya`) | Curved Ash Bow | Royal Preceptor — agile, rapid fire, crisp crits |
| **Ashwatthama** (`ashwatthama`) | Great Bow | Son of Drona — hits hard, wears less |

### The Eighteen Days

The story of the war, day by day, with cutscenes on the battlefield, battles with their own goals, and astras won on the way. Days 1 to 5 can be played.

### Bhagavad Gita

All 700 verses in Sanskrit with transliteration, plain English, Annie Besant's translation (1922), Hindi and word by word. Meanings: Bhagavad Gita verse data from readgita.com (https://readgita.com), CC BY 4.0.

### Mace duels

**Bhima** (stronger, special *Earthquake*) against **Duryodhana** (faster, special *Diamond Body*, weak at the thighs).
Left click attack (three-hit combo), right click block; block late to parry. On a phone use the round buttons. The pause menu lists every key.

Classic duel presets are available in **Characters** (*Bhishma vs Arjuna*, *Drona vs Arjuna*, *Kripacharya vs Karna*).

---

## Astra Library (Equip Any 5)

| Astra | Effect |
|---|---|
| **Agneyastra** (`agneyastra`) | Fire pillar with burn burst |
| **Varunastra** (`varunastra`) | Water crescent wave — slow + knockback |
| **Nagastra** (`nagastra`) | Homing emerald serpent strike with poison DoT |
| **Indrastra** (`indrastra`) | High-speed lightning storm strike with stun |
| **Brahmastra** (`brahmastra`) | Ultimate cosmic sky beam with massive AoE |
| **Pashupatastra** (`pashupatastra`) | Crimson-violet divine surge with armor pierce |
| **Narayanastra** (`narayanastra`) | Radiant 5-arrow volley |
| **Vajrastra** (`vajrastra`) | Thunderbolt shield-breaker |

Eight more are in the game: open **Divine Astras** in the menu, or see `ASTRAS` in `godot/autoload/game_state.gd`.

---

## Multiplayer (Friendly Battle Room Codes)

1. Start the backend locally:
   ```bash
   pip install -r backend/requirements.txt
   uvicorn backend.main:app --host 0.0.0.0 --port 8080
   ```
   Or deploy it to Google Cloud Run (see [Cloud Run Deployment](#cloud-run-deployment) below).
2. Launch Mahayudha and open **FRIENDLY BATTLE (MULTIPLAYER)**.
3. Enter your **Player Name** and **Backend Server URL** (defaults to `MAHAYUDHA_BACKEND_URL` env, `user://net_config.cfg`, or the live Cloud Run backend `https://mahayudha-backend-143874765115.asia-east1.run.app`).
4. **Host**: click **CREATE ROOM** to generate a 6-character room code (e.g., `MAHA42`) and share it with your opponent.
5. **Friend**: enter the room code and click **JOIN ROOM**.
6. Once both heroes appear in the P1/P2 slots, click **START BATTLE**.

Run the backend test suite:
```bash
python3 -m unittest backend/test_backend.py -v
```

---

## Audio, Voice Acting & SFX API Key Setup

Mahayudha ships with:
- **39 offline-ready ElevenLabs `eleven_v4` MP3 voice lines** (`godot/assets/audio/voices/`, `675 KB` total — zero API key embedded in the app or repo):
  - **Female Narrator / Announcer (`Sudha`)**: welcome intro, battle start, 30-second warning, Victory, Defeat, and Rematch cues.
  - **5 Distinct Indian Male Warrior Voices**: hero select intros and in-battle Astra shouts for **Arjuna** (`Arjun`), **Karna** (`Shashank`), **Bhishmacharya** (`Shardul K`), **Dronacharya** (`Divesh Sareen`), and **Kripacharya** (`Prof.VGC`).
- **19 deterministic procedural PCM sound effects** (`bow_draw`, `bow_release`, `arrow_whoosh`, `hit_impact`, `hit_shield`, all 8 Astras, 3 UI tones, and 3 Shankha conch calls) plus a looping ambient battlefield wind bed.

To optionally upgrade SFX with AI-generated audio:
- **In-game**: open **AUDIO / API SETTINGS** on the main menu, pick a provider (`Procedural`, `Backend Proxy`, or `ElevenLabs`), enter your API key (and backend URL if using `Backend Proxy`), and save. Settings persist to `user://sfx_config.cfg`.
- **Environment variables (client or backend)**:
  - `SFX_API_KEY` — provider API key (never committed to git)
  - `SFX_API_PROVIDER` — `procedural` | `backend_proxy` | `elevenlabs`
  - `SFX_API_ENDPOINT` (client) / `SFX_API_URL` (backend) — optional override URL

Generated audio is cached under `user://sfx_cache/`. If no key is set or the API returns HTTP `503` / `{ "fallback": "procedural" }`, the game seamlessly falls back to procedural audio.

---

## Cloud Run Deployment

See [`backend/deploy_cloudrun.md`](backend/deploy_cloudrun.md) for the full guide. Live deployment:
- **URL**: `https://mahayudha-backend-143874765115.asia-east1.run.app`
- **Project**: `friendly-legend-j4flp` (`asia-east1`, Starter Tier)

Quick BYOP deploy from repo root:

```bash
gcloud run deploy mahayudha-backend \
  --source backend \
  --region us-east1 \
  --allow-unauthenticated \
  --port 8080
```

Optionally pass `--set-env-vars SFX_API_PROVIDER=elevenlabs,SFX_API_KEY=<YOUR_KEY>` (or configure via Secret Manager).

---

## Building Desktop & Android APK

### 1. Install Tools & Export Templates

```bash
# Installs Godot 4.3-stable (~/.local/bin/godot4), Blender 4.0, and python3-numpy
./scripts/setup_tools.sh

# Download Godot 4.3-stable export templates (~1 GB) required for Desktop & Android exports
./scripts/setup_tools.sh --with-templates

# Ensure ~/.local/bin is on PATH for direct `godot` / `godot4` commands
export PATH="$HOME/.local/bin:$PATH"
```

### 2. Linux Desktop Build

```bash
./scripts/build_desktop.sh
```
Outputs `dist/linux/Mahayudha.x86_64` and `dist/linux/Mahayudha.pck`.

### 3. Android APK Build

Prerequisites:
- Godot 4.3-stable export templates (`./scripts/setup_tools.sh --with-templates`)
- JDK 17 or 21 (`JAVA_HOME` set)
- Android SDK (`ANDROID_HOME` set, with `platform-tools`, `build-tools;34.0.0`, and `platforms;android-34`)

```bash
# Debug APK (auto-generates ~/.android/debug.keystore if missing)
./scripts/build_android.sh

# Release APK
export GODOT_ANDROID_KEYSTORE_RELEASE=/path/to/release.keystore
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=your_alias
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=your_password
./scripts/build_android.sh --release
```
Outputs `dist/android/Mahayudha.apk`.

### Current Environment Build Status

- **Installed & verified in VM**: Blender `4.0.2` (`/usr/bin/blender`), `python3-numpy`, Godot `4.3.stable.official.77dcf97d8` (`~/.local/bin/godot4`), Godot `4.3.stable` export templates (`~/.local/share/godot/export_templates/4.3.stable`), Java 21, `ANDROID_HOME=/opt/android-sdk` (`platforms` 34–36, `build-tools` 33–35).
- **Verified APK build**: `v1.4.0` (`versionCode=4`, `54M`, `arm64-v8a` + `x86_64`, debug-signed and `apksigner verify` OK) with the live Cloud Run backend URL (`https://mahayudha-backend-143874765115.asia-east1.run.app`) and all 39 ElevenLabs `eleven_v4` voice lines baked in.
- **Android release signing**: requires a user-supplied release keystore via the env vars above (`GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `*_USER`, `*_PASSWORD`).

---

## Regenerating Assets

```bash
# Regenerate all 15 Blender .glb models & export_manifest.json
blender --background --python tools/blender/export_all.py

# Validate & preview procedural SFX prompts
python3 tools/audio/generate_sfx_previews.py
```

---

## Running in Godot Editor

Open `godot/project.godot` in Godot 4.3+ and press **F5** (Play).
Headless validation:
```bash
~/.local/bin/godot4 --headless --path godot --quit
```

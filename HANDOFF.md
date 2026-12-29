# Handoff: Mahayudha

Last updated 2026-12-29. Read this first, then `README.md`.

## Where things stand

- Working branch: `claude/kind-lovelace-jsfuq3`, based on `main` (`ca4ec7d`).
- The branch is on GitHub. Pushing was refused (403) for most of 2026-12-28 and then started working. If it fails again, the owner has to reconnect GitHub or install the Claude GitHub App on the repo.
- No pull request is open, and nothing is merged into `main`.

### Done

- Six archers on the owner's own models, bows, arrows and **chariots with horses** (`tools/world/fit_chariots.py`, `war_chariot.gd`). Ashwatthama's portrait is the owner's painting: keep it.
- **Mace duels** (owner chose a separate mode; archery stays): `mace_duel.gd`, `mace_fighter.gd` (all rules), `mace_rig.gd`, `mace_select.gd`. Bodies and maces are **stand-ins** made by `tools/characters/mace_standins.py` until the owner sends Bhima, Duryodhana and two maces.
- **Antigravity's assets** (branch `antigravity-assets`, 146 files) are fitted by `tools/world/fit_antigravity.py`: 8 astra icons, 70 voices, 42 sounds, ambience, fonts, ground/rock/stone/cloth textures, sky, rocks.
- New world: `battlefield.gd` (mountains, grass, surfaces), `battle_ground.gdshader`, sky photograph.
- **Main menu**: `menu_stage.gd` (live battlefield, one camera shot per menu line, slow tour when idle), `menu_item.gd`, `main_menu.gd`.
- **Battle screen**: `hud.gd` builds it for both kinds of duel, `hud_parts.gd` draws the pieces (bars with a trail of the last blow, clock ribbon, astra slots, arrow marks). `HudParts.RoundButton` is the joystick-like round button; its icons are drawn in `HudParts.Signs`, so there are no icon files. `RoundButton.make(sign, caption, size, colour)` adds another.
- **Warriors, Astras, Play with a friend**: `epic_screen.gd` is their base; `epic_ui.gd` (panels, buttons, lettering) and `epic_tile.gd` (pictures to pick) are the shared look. All screens use one `MenuStage`, which is handed from screen to screen (`claim` / `park`); `MODES` says where the heroes stand per screen. Heroes load in the background with `set_hero`.
- **Astras**: each of the 16 has its own effects and its own cast pose. `astra_fx.gd` holds the effects (`charge` at the hero, `loose` at the bow, `dress` and `trail` in flight, `impact`, `mark` for the ones that fall from the sky, `preview` for the menu, `warm_up` so that phones do not stutter at the first cast); `astra_gestures.gd` holds the poses, played by `hero_pose_modifier.gd`. An astra leaves the bow after `AstraGestures.windup(id)`, 0.28 to 0.42 s. Shaders are `shaders/fx_*.gdshader`. Colours are in `VFXSpawner.ASTRA_PALETTES`. A new astra needs an entry in all three, or it falls back to a plain look.
- **Controls**: tap an astra to cast, hold it (button or keys 1 to 5) to aim it with a marker on the ground (`astra_aim.gd`), let go to cast, slide onto CANCEL or click the right mouse button to call it off. The rules are in `archer.gd` (`begin_astra_aim`, `release_astra_aim`, `cancel_astra_aim`, `astra_refusal`). Astra and dodge presses up to 0.45 s early are remembered. On touch the astras fan out around the fire button (`hud.gd` `_lay_out`), slow slides aim finely and fast ones turn quickly (`arena.gd` `_apply_touch_drag`). Aim speed and vibration are in Settings and kept in `user://controls.cfg`.
- Difficulty Easy/Normal/Hard for both modes (`GameState.difficulty`, `archer.gd` `ai_skill`). Archer health is 1.6 times what it was.

### Tests (all pass)

| Command (`godot4 --headless --path godot --fixed-fps 60 --script ...`) | Result |
|---|---|
| `res://tests/playtest.gd -- matches=0` (add `only=astras`, `only=phone,endings` or `only=screens,bow,controls` to run parts side by side) | 126 checks |
| `res://tests/playtest.gd -- level=1 matches=8` (0 easy, 1 normal, 2 hard) | bot wins 7/8, 7/8, 2/8; about 25 to 30 s a duel |
| `res://tests/mace_playtest.gd` | 38 checks |
| `res://tests/menu_test.gd` | 32 checks, all menu screens |
| `tools/online_test.sh` | a real online duel on one machine: local server and two copies of the game |
| `cd backend && python -m pytest` | 5 tests |

### Not done

- Antigravity did not deliver 28 files: icons `astra_vasavishakti` and `mahayudha_emblem`; all 10 of `fx/`; 4 backgrounds and 2 app icons; models banyan, chariot, chariot_broken, palace, war_tent, weapon_rack; 4 music tracks. **There is no music.**
- Never tested: an online duel over the internet against the hosted server (only on one machine), a real phone (speed, heat, touch feel).
- Portraits of the five heroes other than Ashwatthama are made from their game models, free of charge: `tools/characters/portrait_shots.gd` photographs, `portraits.py` paints. Run both again if a model changes. Ashwatthama keeps the owner's painting.

### Android APK

- `scripts/build_android.sh --release` with the release keystore variables pointing at a debug key gives a fast build for testing. Version 1.6.0 (code 6) was built this way; the arm64-only file is 130 MB (`architectures/x86_64=false` for that build only).
- Cloud container without the Android SDK: `apt-get install apksigner adb zipalign`, then a folder with `platform-tools/adb` and `build-tools/34.0.0/apksigner` as links serves as `ANDROID_HOME` and as `android_sdk_path` in the editor settings.
- The debug key is not in the repo, and each container makes its own. Android refuses an update signed with another key: uninstall the old game first.
- To see what a phone will draw: unzip `assets/` from the APK and run it with `--display-driver x11 --rendering-driver opengl3_es` (needs `libegl1 libegl-mesa0 libgles2`). Desktop OpenGL cannot read the APK's ETC2 textures and shows them black or missing.

## What the owner asked for

1. Raise everything (models, animations, world, effects, feel) towards AAA.
2. Ashwatthama as the 6th hero, with their painting as the portrait.
3. Playtest everything: errors, fun, bow draw, aiming. Add more astras. They can supply astra portraits.
4. `anti-gravity.md`, so Antigravity makes the assets and Claude adds them.
5. **"Use my models"**: replace the six heroes with the ones from their `Kurukshetra_Warriors.zip`.

6. Bhima and Duryodhana with maces, as a **separate mode** (decided 2026-12-28).
7. "Make main menu AAA" (2026-12-28).

Agreements: ask before spending Tripo, Higgsfield or ElevenLabs credits. No pull request unless asked. Show before and after.

## Job 1 (done): the owner's models

- `tools/characters/fit_warriors.py` fits the bodies of `Kurukshetra_Warriors.zip` to the game skeleton. It takes skeleton, animations and quiver from the older heroes in git commit `1336ef4`, reshapes the nose, adds a quiver strap, fixes the hair under two crowns and recolours Ashwatthama from purple to dark red.
- `tools/characters/fit_bows.py` (run in Blender) prepares `Kurukshetra_Bows_and_Arrows.zip`: thins bows from about 50k to 20-27k triangles and keeps their `Draw` shape. `hero_bow.gd` bends the bow and draws the string to the fingers.
- The zips are not in the repo. They are only needed to run these scripts again or to add more heroes.
- Known limits: the pack's texture is stretched on the sides of head and body, visible only close up. Hero portraits still show the older designs; the pack has matching `References/*_Head.png` (offer them, keep the owner's Ashwatthama painting).

## Good to know

- Godot 4.3, `gl_compatibility`, Android and Linux. GLBs carry material **names** only; the look comes from `hero_materials.gd` and `arrow_look.gd`.
- After adding textures: import, run `python3 tools/characters/set_import_flags.py`, import again.
- `projectile.setup()` runs before the node is in the tree. It must not use `get_node("/root/...")`; that bug silently disabled every astra.
- Pictures need a display: `xvfb-run -a -s "-screen 0 1280x720x24" godot4 --path godot --rendering-driver opengl3 --audio-driver Dummy ...`
- The heroes are built by `tools/characters/build_heroes.py` (Blender 4.0; base data from `fetch_base.sh`).

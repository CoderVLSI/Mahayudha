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

### The war of eighteen days (all 18 days and the night after can be played)

The owner asked for the whole war, all 18 days, with cutscenes and the complete Gita.

- `scripts/war_days.gd` holds all 19 chapters (18 days and the night after): story, battles, rules, prizes, and every shot direction. `PASSING` are people who are on the field only in the lines that name them; `SIZES` who is taller or smaller than a common man.
- `scripts/cutscene.gd` plays the story with the real heroes, chariots and armies. A line is `[speaker, words, direction]`; the list of directions is at the top of the file. A line with a voice file (`WarDays.voice_file`: named by speaker and words, so scenes can grow) is heard. A person who has a model `assets/models/<id>.glb` appears on the field once they are given a side there; without one they are only heard.
- `scripts/war_field.gd`: light for each hour, the two armies (one draw call each), arrow storms. `scripts/war_props.gd`: Abhimanyu's wheel, the lake, the burning camp and the like.
- `autoload/campaign.gd`: progress, stars, astras won, Gita bookmarks (`user://campaign.cfg`). `foe_might()` makes early foes hit softer.
- `scripts/war.gd` is the map of the war; `scripts/gita.gd` the reader: 700 verses, Sanskrit, transliteration, plain English, Besant 1922, Hindi, word by word. The credit to readgita.com (https://readgita.com, CC BY 4.0) must stay on that screen. Sources: `assets/gita/CREDITS.txt`.
- In the war the archers fight from their chariots, as the owner asked (`archer.gd` `board`, `mount`; `war_chariot.gd` `take`, `steer`): Krishna drives Arjuna, Shalya drives Karna on day 17, a charioteer with Sanjaya's body drives everyone else. `on_foot` and `drivers` in `war_days.gd` say who differs. Free duels, online play and the maces stay on foot (the owner decided so on 2026-12-30). In a cutscene `ride:arjuna:krishna shot:ride` shows him being driven.
- Whoever speaks a verse must be in the picture; `campaign_test.gd` checks it. The owner's complaint came from an old build (1.7.0), so the menu now shows the version (`application/config/version`; keep it equal to the one in `export_presets.cfg`).
- Balance on Normal, last measured 2026-12-30 with 8 bot fights each: every battle is won at least 5 times in 8.
- `scripts/vishvarupa.gd` is the vision of chapter 11, 900 m above the field. First the serene form (`vishvarupa.py`), then from 11.24 the terrible one, as the owner asked: `wrath()` shows five faces with burning mouths (`kala.glb`, made by `tools/characters/kala.py` from the head of the owner's Vishvarupa, blend shape `wrath`, shader `kala.gdshader`), `devour()` the rivers of warriors, `heroes()` Bhishma, Drona and Karna among them. Arjuna shrinks back and shakes (`tremble:x:amount`, in `hero_pose_modifier.gd`). Watch out: the Compatibility renderer leaves lamps out of the first thing it draws with a shader; `Vishvarupa.watch()` says how that is got round.
- The soldiers (`tools/world/make_soldiers.py`) are thinned from the owner's Arjuna and Karna. The five pieces of music (story, war, palace, vision, sorrow) come from ElevenLabs Music on the owner's subscription, looped with a crossfade; `tools/audio/make_music.py` made the synthesised ones before them.
- On 2026-12-29 the owner sent Krishna, Abhimanyu, Yudhishthira, Nakula and Sahadeva (`GLBs-1.zip`, not in the repo). `tools/characters/fit_story.py --pack <dir>` repaints lips and beards, clears skin and cloth that pierced the armour, thins them from 218-356k to 68-108k triangles and fits them to the game skeleton; then `story_clips.py` (run in Blender) gives the four unarmed ones calm clips and the gestures `talk`, `bless`, `raise`, `fold`. They have no textures: colour is in the vertices, metallic and roughness in UV (`HeroMaterials.PAINTED`).
- On 2026-12-29 the owner put all ten packs on the GitHub release `Assets`. Every person in them is fitted (`fit_story.py`, then `story_clips.py`, or `mace_clips.py` for Bhima and Duryodhana) and acts in the story, except the packs' Ashwatthama, because the owner chose another model of him earlier. The packs' Vishvarupa has 13 more divine faces and the canopy of Shesha; only its head is used so far.
- Krishna speaks the Gita verses on the field (`WarDays.verse_voice`); the discus is made in code (`WarField.discus`). Abhimanyu borrows Arjuna's bow and arrows (`HeroRig.LENDS`).
- Bhima, Duryodhana and Bhima's mace (`tools/characters/bhima_gada.py`) are the owner's. Duryodhana's mace is from Codex's pack 14.
- Voices: the ElevenLabs key is a network secret of the environment (host api.elevenlabs.io). `python3 tools/audio/story_voices.py` lists the lines still silent and their price; `--only "2.3|part of a line" --spend N` makes them. All story lines are voiced. `TONE` there makes Arjuna afraid before the Vishvarupa. The owner allowed 10,000 credits on the second account; the counter showed 9,414 spent at the end of 2026-12-29 (it started at 14,735), so make nothing more without asking. The counter lags by many minutes. One minute of music costs 800 or more, speech about 0.23 a character.
- The opening of day 1 plays in the palace of Hastinapura: `scripts/palace.gd` (hall high above the field, directions `place:palace` / `place:field`, shots `hall`, `throne`, `sight`). `tools/world/make_palace.py` builds the hall in Blender and bakes its light, `finish_palace.py` cleans the picture. Dhritarashtra and Sanjaya are the owner's.

### The living battlefield, the reins and the faces (1.12.0)

The owner's three complaints of 2026-12-29: Krishna without the reins, armies standing round "as if there's some bull ring fight going on", and faces that do not move in speech. How it works now:

- **Armies fight.** `WarField.melee()` puts pairs of men into a ring (one draw call each side), `WarField.fallen()` the dead, `give_way()` makes men run aside from the chariots and the two fighters, `din()` is the sound. The moves (stand, cheer, run, two bouts, win, die, lie, shoot) are baked by `tools/world/make_soldiers.py` and `moves_to_res.gd` into `soldier_moves.res`; `shaders/army.gdshader` plays them on the GPU. In a cutscene `war:stand|charge|fight|over` says what the armies do; the default is fight by day, over by night, and `"war"` in a day of `war_days.gd` changes it. `"peace": true` on a battle means that the war is over and nobody fights beside it (day 18's duel by the lake, the night after).
- **Krishna drives.** In the story Arjuna's chariot is on the field whenever Arjuna or Krishna is (`_team` in `cutscene.gd`): Krishna sits on the driver's seat, Arjuna stands behind him; `afoot` takes them down. The straps are drawn each frame from the horses' bits to his palms (`war_chariot.gd` `holder`, `_draw_reins`). The stiff reins in the chariot models were taken out by `tools/world/free_reins.py`; run it again on any new chariot.
- **Faces.** `tools/characters/make_faces.py` gave all 41 people jaw, lips, brows, lids and the inside of a mouth. It needs the models as they were at commit a971111 and refuses one that already has a jaw. `hero_face.gd` moves them (blinking, moods), `lips.gd` reads the lips for a voice from `assets/audio/lips.json`. **After making new voices run `tools/audio/lips.py`**, or that line has still lips; `campaign_test.gd` (`only=lips`) checks it. `mood:who:glad` in a direction sets a mood by hand.
- **Packs 11 to 13** (`Mahayudha-11-13.zip`, the owner's) are fitted by `tools/world/fit_props.py`: elephant, horses, conch, discus, spear, trident, wheel, throne, camp gear. `war_gear.gd` puts them into hands and onto the field, `war_beast.gd` moves the animals. The directions that use them are at the top of `cutscene.gd`.

### Codex's packs 14 and 15 (1.13.0)

Codex publishes on branch `codex-assets` and the release `Assets`; packs 11 to 13 there are the same as the owner's zip. `tools/world/fit_props.py` fits 14 and 15 too.

- **Eight astra arrows** `arrow_<astra>.glb`: on the string for astras that are drawn (`HeroRig._nock`), and in flight (`HeroRig.astra_arrow`, `IN_FLIGHT`).
- **Duryodhana's mace** is now the pack's, with a longer shaft for two hands. It took the place of the stand-in.
- **The camp**: `war_camp.gd` `build()` is a place of the story (`place:tent`, shots `council`, `table`, `camp_wide`; days 3, 7, 9, 11 and 12). `behind()` is the gate, towers and palisade behind each army (`camp_far.glb`). The burning camp of the last night has a blue gate and towers.
- **Left out**: the pack's bows (Gandiva, Vijaya) and its mace for Bhima, because the owner chose their own before. Ask before swapping.
- `guests` in a day of `war_days.gd` are people who are there only while a line names them, on that day alone (the brothers in Bhishma's tent, day 9).
- Lamps (OmniLight3D) light the heroes' double-sided materials unreliably in the Compatibility renderer. The tent is therefore lit by turning `sun_light`.

### Tests (all pass)

| Command (`godot4 --headless --path godot --fixed-fps 60 --script ...`) | Result |
|---|---|
| `res://tests/playtest.gd -- matches=0` (add `only=astras`, `only=phone,endings` or `only=screens,bow,controls` to run parts side by side) | 126 checks |
| `res://tests/playtest.gd -- level=1 matches=8` (0 easy, 1 normal, 2 hard) | bot wins 7/8, 7/8, 2/8; about 25 to 30 s a duel |
| `res://tests/mace_playtest.gd` | 38 checks |
| `res://tests/menu_test.gd` | 36 checks, all menu screens |
| `res://tests/campaign_test.gd` (parts: `only=words,progress,screens`, `only=lips`, `only=story days=1-5`, `only=flow`) | all pass: the Gita's 700 verses, all days, saving, screens, cutscenes (who holds the reins, whether the armies fight, whether the speaker's lips move), a day from start to end |
| `res://tests/campaign_test.gd -- bots=3 n=8 level=1` | how hard a day is; see "Balance" |
| `tools/online_test.sh` | a real online duel on one machine: local server and two copies of the game. Needs `backend/requirements.txt`; name the right Python with `PYTHON=...` |
| `cd backend && python -m pytest` | 5 tests |

Balance on Normal, bot with a wandering aim, 8 fights (the seed is fixed, so repeating a run adds nothing): days 9, 6, 14.2, 15.2 and 19 are the hardest (5/8), the others 6/8 to 8/8.

### Not done

- Antigravity did not deliver 28 files: icons `astra_vasavishakti` and `mahayudha_emblem`; all 10 of `fx/`; 4 backgrounds and 2 app icons; models banyan, chariot, chariot_broken, palace, war_tent, weapon_rack; 4 music tracks. The menu and free duels borrow `story.ogg` and `war.ogg`; the settings have a music volume (bus `Music`, made in `audio_manager.gd`).
- Never tested: an online duel over the internet against the hosted server (only on one machine), a real phone (speed, heat, touch feel).
- Portraits of the five heroes other than Ashwatthama are made from their game models, free of charge: `tools/characters/portrait_shots.gd` photographs, `portraits.py` paints. Run both again if a model changes. Ashwatthama keeps the owner's painting.

### Desktop

- `scripts/build_desktop.sh [linux|windows|all]` writes `dist/linux` and `dist/windows`; program and `.pck` belong together. The templates come from the official 4.3 `export_templates.tpz`.
- The icon inside the `.exe` needs rcedit, on Linux through wine (editor settings `export/windows/rcedit` and `/wine`). Wine crashed here with `free(): invalid pointer` until it was started with a clean environment (`env -i HOME=... PATH=... WINEPREFIX=...`).
- On a computer the game starts full screen; F11 or the settings change it (`GameState.set_full_screen`, only in exported builds). The `.exe` was only tried under wine, and it is not signed, so Windows warns at the first start.

### The icon

The owner wants Bhagwan Krishna blowing the Panchajanya, the conch raised to the top right as in the Gita Press (Gorakhpur) pictures. `tools/characters/icon_shot.gd` photographs the game's own Krishna, `app_icon.py` makes all the icon files (`assets/icons/app_icon*`).

### Android APK

- `scripts/build_android.sh --release` with the release keystore variables pointing at a debug key gives a fast build for testing. Version 1.13.2 (code 15) was built this way (`architectures/x86_64=false` for that build only).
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

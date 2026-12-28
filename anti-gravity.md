# Asset order for Antigravity: Mahayudha

You make the files listed here and push them. Claude checks them and puts them into the game.
**You do not edit the game.**

## 1. Rules (read first)

1. **Put every file inside one new folder at the top of the repo: `incoming_assets/`.**
   It sits next to `README.md`, `backend/`, `godot/` and `tools/`. It is **not** inside `godot/`.
2. **Do not create, edit, move, rename or delete anything outside `incoming_assets/`.** That includes `godot/`, `tools/`, `README.md`, scripts and scenes. Do not open the project in the Godot editor, because it rewrites files.
3. **Use the exact file names below**: lowercase, with underscores. No `_final`, `_v2`, spaces or extra files.
4. **Do not make hero models or hero portraits.** Those are finished.
5. **Do not fake an asset.** No flat vector shapes, stacked cubes and cylinders, beeps, or empty files. If you cannot make a good version, skip the file and list it in `REPORT.md`. The game already has a fallback for everything here.
6. **Licences:** only use files you generated, or CC0 / OFL downloads. Record the source of each download in `REPORT.md`. No ripped game assets or film music.
7. **Never commit API keys, `.env` files or passwords.**
8. Each file must be under 50 MB, and the whole folder under 200 MB. Do not use Git LFS.

## 2. Exact folder layout

```text
Mahayudha/
├── README.md              (do not touch)
├── backend/               (do not touch)
├── godot/                 (do not touch)
├── tools/                 (do not touch)
└── incoming_assets/       <- EVERYTHING GOES HERE
    ├── REPORT.md
    ├── icons/             10 .png
    ├── voices/            70 .mp3
    ├── sfx/               42 .wav
    ├── music/              5 .ogg
    ├── fx/                10 .png
    ├── textures/          15 .jpg
    ├── sky/                1 .hdr
    ├── models/            10 .glb
    └── ui/                 6 .png, 2 .ttf, 2 .txt
```

**Order of work:** icons, voices, sfx, music, fx, sky, textures, models, ui. Commit after each folder, so finished work is safe if you stop early.

## 3. Icons: `incoming_assets/icons/`

PNG, exactly **1024 x 1024**, RGB, no transparency.

**Match the style of** `godot/assets/icons/astra_nagastra.png` and `astra_agneyastra.png`: painted digital fantasy art, one large centred subject, engraved gold metal, glowing energy, dark vignette background. The subject must read clearly at 64 x 64. No text, no border, no people.

Start each prompt with: *"Hand-painted AAA fantasy game ability icon, single centred subject, ornate engraved ancient Indian gold, glowing magical energy, dramatic rim light, dark vignette background, square, no text, no border."* Then add:

| File | Subject |
|---|---|
| `astra_vayavyastra.png` | Golden arrow inside a spiralling pale-teal cyclone, with leaves and dust pulled into the wind |
| `astra_garudastra.png` | Garuda, a fierce golden eagle with wings spread, diving with an arrow in its talons, amber glow |
| `astra_suryastra.png` | Flaming spear-arrow in front of a blazing sun disc with engraved rays, orange and white-gold |
| `astra_parvatastra.png` | Jagged mountain peak torn from the earth, floating boulders, glowing cracks, ochre dust |
| `astra_sammohanastra.png` | Arrow with a hypnotic lotus-shaped eye at its centre, spiralling pink and violet mist |
| `astra_bhargavastra.png` | Parashurama's battle axe in front of a storm of red-hot arrows falling from a dark sky |
| `astra_vasavishakti.png` | Indra's divine spear-dart, white-blue and crackling with lightning, tip pointing up and right |
| `astra_brahmashirsha.png` | Arrow whose head is four blazing divine faces, crimson-black fire, ruined land below |
| `astra_vajrastra.png` | Indra's vajra, a double-ended diamond thunderbolt in engraved gold with cyan lightning (replaces a flat vector icon) |
| `mahayudha_emblem.png` | Game emblem: golden war bow and upright arrow over an engraved lotus-chakra, ember glow (replaces a flat logo). No letters |

## 4. Voices: `incoming_assets/voices/`

MP3, 44.1 kHz, mono, 64 kbps or better. Less than 0.1 s of silence at the start. No music and no reverb. Match the loudness of the clips in `godot/assets/audio/voices/`.

Use the **same ElevenLabs voices as the existing clips**: Arjuna = Arjun, Karna = Shashank, Bhishmacharya = Shardul K, Dronacharya = Divesh Sareen, Kripacharya = Prof.VGC, and the existing narrator voice. For **Ashwatthama**, pick one new Indian male voice that is deep, hoarse and furious, and use it for all 17 of his clips. If a voice is no longer available, use the closest match and write that in `REPORT.md`.

**Astra shouts** are named `<hero>_astra_<astra>.mp3`. The hero shouts only the weapon's name, as a battle cry, in **0.8 to 1.6 seconds**.

| `<astra>` | Shout | Say it like |
|---|---|---|
| `vayavyastra` | Vayavyastra! | vaa-yav-YAAS-tra |
| `garudastra` | Garudastra! | ga-roo-DAAS-tra |
| `suryastra` | Suryastra! | soor-YAAS-tra |
| `parvatastra` | Parvatastra! | par-va-TAAS-tra |
| `sammohanastra` | Sammohanastra! | sum-mo-ha-NAAS-tra |
| `bhargavastra` | Bhargavastra! | bhaar-ga-VAAS-tra |
| `vasavishakti` | Vasavi Shakti! | VAA-sa-vee SHAK-ti |
| `brahmashirsha` | Brahmashirsha! | brah-ma-SHEER-sha |
| `agneyastra` | Agneyastra! | aag-nay-YAAS-tra |
| `varunastra` | Varunastra! | vaa-roo-NAAS-tra |
| `nagastra` | Nagastra! | naa-GAAS-tra |
| `indrastra` | Indrastra! | in-DRAAS-tra |
| `brahmastra` | Brahmastra! | brah-MAAS-tra |
| `pashupatastra` | Pashupatastra! | paa-shu-pa-TAAS-tra |
| `narayanastra` | Narayanastra! | naa-raa-ya-NAAS-tra |
| `vajrastra` | Vajrastra! | vaj-RAAS-tra |

| `<hero>` | Which astras | Clips |
|---|---|---|
| `ashwatthama` | all 16 | 16 |
| `arjuna` | the first 8 rows | 8 |
| `karna`, `bhishmacharya`, `dronacharya`, `kripacharya` | the first 8 rows, plus `pashupatastra`, `narayanastra`, `vajrastra` | 11 each, 44 total |

Two more clips:

| File | Line | Length |
|---|---|---|
| `ashwatthama_select.mp3` | "I am Ashwatthama, son of Drona. The gem on my brow burns, and so does my wrath!" | 4 to 7 s |
| `narrator_draw.mp3` | "The sun sets on Kurukshetra, and neither warrior has fallen." | 3 to 5 s |

## 5. Sound effects: `incoming_assets/sfx/`

WAV, 16-bit PCM, 44.1 kHz, mono, peak at -1 dB. The sound starts immediately and ends with a clean fade. Real recorded or generated foley, not synth beeps.

| File | Seconds | Sound |
|---|---|---|
| `bow_draw.wav` | 0.6 to 1.0 | Heavy wooden war bow creaking as the string is pulled |
| `bow_release.wav` | 0.2 to 0.5 | Deep string twang and wooden snap |
| `arrow_whoosh.wav` | 0.3 to 0.6 | Arrow passing close by |
| `arrow_ground.wav` | 0.2 to 0.6 | Arrow thudding into dirt, shaft quivering |
| `hit_impact.wav` | 0.2 to 0.6 | Arrow punching into armour |
| `hit_headshot.wav` | 0.3 to 0.8 | Sharper, brighter armour hit with a metal ring |
| `hit_shield.wav` | 0.3 to 0.7 | Bronze deflection clang |
| `perfect_shot.wav` | 0.3 to 0.7 | Short bright temple-bell shimmer |
| `reload.wav` | 0.6 to 1.2 | Arrows rattling into a leather quiver |
| `footstep_1.wav`, `footstep_2.wav`, `footstep_3.wav`, `footstep_4.wav` | 0.1 to 0.4 | Four different armoured steps on dry earth |
| `jump.wav` | 0.2 to 0.6 | Cloth and armour effort |
| `land.wav` | 0.2 to 0.6 | Heavy landing on dirt |
| `dodge_roll.wav` | 0.4 to 0.9 | Body roll with cloth and armour |
| `death_fall.wav` | 0.6 to 1.8 | Armoured body collapsing |
| `heartbeat_loop.wav` | 1.0 to 4.0 | Low heartbeat, **seamless loop** |
| `conch_start.wav` | 1.5 to 4.0 | Shankha blown as a call to battle |
| `conch_victory.wav` | 1.5 to 5.0 | Triumphant shankha with war drums |
| `conch_defeat.wav` | 1.5 to 5.0 | Mournful falling shankha |
| `ui_click.wav` | 0.05 to 0.3 | Small antique brass click |
| `ui_hover.wav` | 0.05 to 0.3 | Very soft brass tick |
| `ui_select.wav` | 0.2 to 0.8 | Golden temple bell confirm |
| `astra_impact_small.wav` | 0.5 to 1.5 | Magical explosion with dirt debris |
| `astra_impact_large.wav` | 1.0 to 3.0 | Huge divine detonation with deep bass |

Sixteen astra casts, each **1.0 to 3.0 s**:

| File | Sound |
|---|---|
| `astra_agneyastra.wav` | Roaring fire pillar |
| `astra_varunastra.wav` | Surging tidal wave |
| `astra_nagastra.wav` | Giant serpent hiss and coiling energy |
| `astra_indrastra.wav` | Thunder crack and lightning |
| `astra_brahmastra.wav` | Cosmic drone rising to a massive boom |
| `astra_pashupatastra.wav` | Dark roaring vortex with a metallic bell |
| `astra_narayanastra.wav` | Celestial choir, then a rapid arrow volley |
| `astra_vajrastra.wav` | Diamond thunderbolt strike |
| `astra_vayavyastra.wav` | Howling gale blast |
| `astra_garudastra.wav` | Giant eagle screech and wing beats |
| `astra_suryastra.wav` | Searing solar beam |
| `astra_parvatastra.wav` | Mountain tearing apart, boulders falling |
| `astra_sammohanastra.wav` | Hypnotic veena shimmer |
| `astra_bhargavastra.wav` | Sky opening into a storm of arrows |
| `astra_vasavishakti.wav` | Lightning spear launch with a ringing tail |
| `astra_brahmashirsha.wav` | Four heavy explosions over a dark roar |

## 6. Music: `incoming_assets/music/`

OGG Vorbis, 44.1 kHz, stereo, 128 kbps or better, about -16 LUFS. **No words sung.** Files marked "loop" must repeat with no gap or click.

| File | Seconds | Music |
|---|---|---|
| `music_menu.ogg` | 60 to 150, loop | Slow, noble Indian epic: bansuri, tanpura, low strings, distant war drums |
| `music_battle.ogg` | 90 to 180, loop | Driving war drums (nagada, dhol), strings, brass, about 130 BPM |
| `music_battle_final.ogg` | 40 to 90, loop | More intense version of the battle track, same key and tempo |
| `music_result.ogg` | 20 to 60, loop | Calm, solemn after-battle theme |
| `ambience_battlefield.ogg` | 30 to 90, loop | Wind over a plain, banners flapping, far army murmur, crows. No music |

## 7. Effect textures: `incoming_assets/fx/`

PNG, **1024 x 1024**, RGB, **pure black background (0,0,0)**, white or light-grey artwork only. The game adds the colour, and black becomes invisible. Keep the outer 5% fully black. No text.

| File | Artwork |
|---|---|
| `fx_mandala.png` | Perfectly centred circular yantra magic circle, seen flat from above |
| `fx_shockwave.png` | Single soft ring with fine radial streaks |
| `fx_flame.png` | One tall flame tongue, centred |
| `fx_smoke_puff.png` | One soft detailed smoke puff |
| `fx_lightning.png` | One vertical branching lightning bolt, top to bottom |
| `fx_water.png` | Circular water splash crown |
| `fx_wind.png` | Curved wind streaks forming a spiral |
| `fx_serpent.png` | Rearing cobra with open hood, facing the viewer |
| `fx_eagle.png` | Eagle seen from above, wings fully spread, head pointing up |
| `fx_ground_crack.png` | Radial cracks spreading from the centre, seen from above |

## 8. Sky: `incoming_assets/sky/`

| File | What |
|---|---|
| `sky_battlefield.hdr` | Equirectangular **4096 x 2048** Radiance HDR. Late-afternoon golden sun, partly cloudy, no buildings or trees. Download a CC0 "pure sky" HDRI from Poly Haven. Do not use an AI-generated image |

## 9. Ground and surface textures: `incoming_assets/textures/`

Download **real photo-scanned CC0 materials** from Poly Haven or ambientCG. Do not generate them. JPG, **2048 x 2048**, seamless. Five materials with three maps each:

| Material | Look | Files |
|---|---|---|
| Dirt | Dry, cracked, trampled brown earth with small stones | `dirt_albedo.jpg`, `dirt_normal.jpg`, `dirt_rough.jpg` |
| Grass | Dry yellow-green grass with soil showing through | `grass_albedo.jpg`, `grass_normal.jpg`, `grass_rough.jpg` |
| Rock | Weathered cliff rock | `rock_albedo.jpg`, `rock_normal.jpg`, `rock_rough.jpg` |
| Sandstone | Warm carved or block sandstone | `sandstone_albedo.jpg`, `sandstone_normal.jpg`, `sandstone_rough.jpg` |
| Fabric | Coarse woven tent cloth, neutral light colour | `fabric_albedo.jpg`, `fabric_normal.jpg`, `fabric_rough.jpg` |

**Use the OpenGL normal map** (file name often ends in `_nor_gl` or `_NormalGL`), not the DirectX one.

## 10. Environment models: `incoming_assets/models/`

**How to make them:** use CC0 photo-scans, or an image-to-3D tool such as Tripo or Meshy. **Do not build them from cubes, cones and cylinders in a Blender script.** That is what they are replacing.

**Technical rules**
- Binary `.glb`, with textures embedded (colour, normal, roughness), at most 2048 x 2048 each.
- 1 unit = 1 metre, **+Y is up, the front faces +Z**, all transforms applied.
- The origin is at ground level in the centre, so the lowest point is at Y = 0.
- No cameras, lights, animations or ground planes in the file.
- Game-ready UVs, no holes, no floating pieces.

| File | Object | Size in metres | Max triangles |
|---|---|---|---|
| `env_rock_a.glb` | Wide weathered boulder | about 3 wide, 1.5 high | 4,000 |
| `env_rock_b.glb` | Tall standing rock | about 2 wide, 3 high | 4,000 |
| `env_rock_c.glb` | Cluster of small rocks | about 2 wide, 0.6 high | 4,000 |
| `env_banyan.glb` | Old banyan with aerial roots, leaves as alpha cards | about 11 wide, 10 high | 25,000 |
| `env_dead_tree.glb` | Bare, war-burnt tree | about 5 wide, 7 high | 10,000 |
| `env_palace.glb` | Ancient Indian sandstone fort-palace: towers, domes, carved gate | about 37 wide, 23 high | 40,000 |
| `env_war_tent.glb` | Royal war pavilion, neutral cream cloth with gold trim | about 7 wide, 5.5 high | 12,000 |
| `env_chariot.glb` | Two-wheeled ratha with canopy and spoked wheels, no horses | about 2.5 wide, 3.8 high, 5 long | 20,000 |
| `env_chariot_broken.glb` | Same chariot wrecked: snapped wheel, burnt wood | about 3 wide, 2 high | 20,000 |
| `env_weapon_rack.glb` | Wooden rack with spears, shields and bows | about 2.5 wide, 2 high | 10,000 |

## 11. Screens and fonts: `incoming_assets/ui/`

Painted cinematic art in the same style as the icons. **No text or logo in any picture.**

| File | Size | What |
|---|---|---|
| `bg_menu.png` | 2560 x 1440 | Kurukshetra at dawn, two vast armies, dust and banners. Keep the **centre dark and simple**, because the menu sits there |
| `bg_select.png` | 2560 x 1440 | Dim royal armoury with torchlight and weapon racks, low contrast |
| `bg_victory.png` | 2560 x 1440 | Golden light breaking over a won battlefield, raised banners |
| `bg_defeat.png` | 2560 x 1440 | Broken bow and fallen chariot in dusk rain |
| `app_icon_foreground.png` | 1024 x 1024 | Emblem **with transparent background** (RGBA), kept inside the middle 60% |
| `app_icon_background.png` | 1024 x 1024 | Plain dark maroon to black painted gradient, faint lotus pattern |
| `font_title.ttf` | | **Cinzel** Bold, from Google Fonts |
| `font_title_license.txt` | | Its OFL licence text |
| `font_body.ttf` | | **Alegreya Sans** Medium, from Google Fonts |
| `font_body_license.txt` | | Its OFL licence text |

## 12. Check your work

Save the script below **outside the repo** (for example `/tmp/check_assets.py`) and run it from the repo root with `python3 /tmp/check_assets.py`. It needs only Python 3. Fix every `WRONG` and `EXTRA`. `MISSING` is allowed only for files you explain in `REPORT.md`.

Then look at every picture and model and listen to every sound yourself. The script checks names and sizes, not quality.

```python
import json, os, struct, sys, wave

ROOT = "incoming_assets"
SPEC = {}  # path -> (kind, limits)

def add(folder, kind, limits, names):
    for n in names.split():
        SPEC[f"{folder}/{n}"] = (kind, limits)

NEW = "vayavyastra garudastra suryastra parvatastra sammohanastra bhargavastra vasavishakti brahmashirsha".split()
OLD = "agneyastra varunastra nagastra indrastra brahmastra pashupatastra narayanastra vajrastra".split()
add("icons", "png", (1024, 1024, "RGB"), " ".join(f"astra_{a}.png" for a in NEW) + " astra_vajrastra.png mahayudha_emblem.png")
cast = {"ashwatthama": NEW + OLD, "arjuna": NEW}
for h in "karna bhishmacharya dronacharya kripacharya".split():
    cast[h] = NEW + OLD[5:]
for h, astras in cast.items():
    add("voices", "mp3", None, " ".join(f"{h}_astra_{a}.mp3" for a in astras))
add("voices", "mp3", None, "ashwatthama_select.mp3 narrator_draw.mp3")
SFX = """bow_draw .6 1|bow_release .2 .5|arrow_whoosh .3 .6|arrow_ground .2 .6|hit_impact .2 .6|hit_headshot .3 .8|hit_shield .3 .7
perfect_shot .3 .7|reload .6 1.2|footstep_1 .1 .4|footstep_2 .1 .4|footstep_3 .1 .4|footstep_4 .1 .4|jump .2 .6|land .2 .6|dodge_roll .4 .9
death_fall .6 1.8|heartbeat_loop 1 4|conch_start 1.5 4|conch_victory 1.5 5|conch_defeat 1.5 5|ui_click .05 .3|ui_hover .05 .3|ui_select .2 .8
astra_impact_small .5 1.5|astra_impact_large 1 3"""
for row in SFX.replace("\n", "|").split("|"):
    n, lo, hi = row.split()
    add("sfx", "wav", (float(lo), float(hi)), n + ".wav")
add("sfx", "wav", (1.0, 3.0), " ".join(f"astra_{a}.wav" for a in NEW + OLD))
add("music", "ogg", None, "music_menu.ogg music_battle.ogg music_battle_final.ogg music_result.ogg ambience_battlefield.ogg")
add("fx", "png", (1024, 1024, "RGB"), " ".join(f"fx_{n}.png" for n in "mandala shockwave flame smoke_puff lightning water wind serpent eagle ground_crack".split()))
add("sky", "hdr", None, "sky_battlefield.hdr")
add("textures", "jpg", (2048, 2048), " ".join(f"{m}_{k}.jpg" for m in "dirt grass rock sandstone fabric".split() for k in "albedo normal rough".split()))
for n, t in dict(rock_a=4000, rock_b=4000, rock_c=4000, banyan=25000, dead_tree=10000, palace=40000, war_tent=12000, chariot=20000, chariot_broken=20000, weapon_rack=10000).items():
    add("models", "glb", t, f"env_{n}.glb")
add("ui", "png", (2560, 1440, "RGB"), "bg_menu.png bg_select.png bg_victory.png bg_defeat.png")
add("ui", "png", (1024, 1024, "RGBA"), "app_icon_foreground.png")
add("ui", "png", (1024, 1024, "RGB"), "app_icon_background.png")
add("ui", "ttf", None, "font_title.ttf font_body.ttf")
add("ui", "txt", None, "font_title_license.txt font_body_license.txt")
SPEC["REPORT.md"] = ("txt", None)

def jpg_size(b):
    i = 2
    while i + 9 < len(b):
        if b[i] != 0xFF:
            i += 1
        elif b[i + 1] in (0xC0, 0xC1, 0xC2):
            h, w = struct.unpack(">HH", b[i + 5:i + 9])
            return w, h
        elif b[i + 1] in (0xFF, 0x01) or 0xD0 <= b[i + 1] <= 0xD8:
            i += 1 if b[i + 1] == 0xFF else 2
        else:
            i += 2 + struct.unpack(">H", b[i + 2:i + 4])[0]
    return None

def check(path, kind, lim):
    b = open(path, "rb").read()
    if len(b) > 50 * 2**20: return "over 50 MB"
    if kind == "txt": return None if len(b) > 100 else "nearly empty"
    if len(b) < 2000: return "nearly empty"
    if kind == "png":
        if b[:8] != b"\x89PNG\r\n\x1a\n": return "not a real PNG"
        w, h, _, colour = struct.unpack(">IIBB", b[16:26])
        got = (w, h, {2: "RGB", 6: "RGBA"}.get(colour, "other colour mode"))
        return None if got == lim else f"is {got}, needs {lim}"
    if kind == "jpg":
        got = jpg_size(b) if b[:2] == b"\xff\xd8" else None
        return None if got == lim else f"is {got}, needs {lim}"
    if kind == "wav":
        try:
            with wave.open(path) as w:
                fmt = (w.getframerate(), w.getnchannels(), w.getsampwidth() * 8)
                sec = w.getnframes() / w.getframerate()
        except (wave.Error, EOFError) as e:
            return f"unreadable: {e}"
        if fmt != (44100, 1, 16): return f"is {fmt}, needs (44100, 1, 16)"
        return None if lim[0] - .02 <= sec <= lim[1] + .02 else f"{sec:.2f} s, needs {lim[0]} to {lim[1]}"
    if kind == "mp3": return None if b[:3] == b"ID3" or (b[0] == 0xFF and b[1] & 0xE0 == 0xE0) else "not a real MP3"
    if kind == "ogg": return None if b[:4] == b"OggS" and b"vorbis" in b[:200] else "not OGG Vorbis"
    if kind == "hdr": return None if b[:2] == b"#?" and b"-Y 2048 +X 4096" in b[:2000] else "not a 4096 x 2048 Radiance HDR"
    if kind == "ttf": return None if b[:4] in (b"\0\1\0\0", b"true") else "not a TTF"
    if kind == "glb":
        if b[:4] != b"glTF": return "not a binary GLB"
        g = json.loads(b[20:20 + struct.unpack("<I", b[12:16])[0]])
        tris = 0
        for m in g.get("meshes", []):
            for p in m["primitives"]:
                a = p.get("indices", p["attributes"]["POSITION"])
                tris += g["accessors"][a]["count"] // 3
        if not g.get("images"): return "no embedded textures"
        if any("bufferView" not in i for i in g["images"]): return "textures are not embedded"
        if g.get("animations") or g.get("cameras"): return "remove animations and cameras"
        return None if 0 < tris <= lim else f"{tris} triangles, limit {lim}"

bad = missing = good = 0
for rel, (kind, lim) in sorted(SPEC.items()):
    p = os.path.join(ROOT, rel)
    if not os.path.isfile(p):
        missing += 1; print("MISSING", rel); continue
    err = check(p, kind, lim)
    if err: bad += 1; print("WRONG  ", rel, "->", err)
    else: good += 1
for d, _, files in os.walk(ROOT):
    for f in files:
        rel = os.path.relpath(os.path.join(d, f), ROOT).replace(os.sep, "/")
        if rel not in SPEC: bad += 1; print("EXTRA  ", rel)
print(f"{good} good, {bad} to fix, {missing} missing, {len(SPEC)} expected")
sys.exit(1 if bad else 0)
```

## 13. `incoming_assets/REPORT.md`

Write a short report with:
- a table of every downloaded file: file name, source page link, licence;
- the voice used for Ashwatthama, and any other voice you had to change;
- which tool made the music, sound effects and models;
- every skipped file and why.

## 14. Push it

Push to a **new branch named `antigravity-assets`**. Do not push to `main`, do not force-push, and do not merge.

```bash
git fetch origin
```

```bash
git switch -c antigravity-assets origin/main
```

Add the files, then stage **only** the drop folder:

```bash
git add incoming_assets
```

This must print nothing. If it lists a file, unstage that file:

```bash
git diff --cached --name-only | grep -v '^incoming_assets/'
```

```bash
git commit -m "Add incoming assets for Mahayudha"
```

```bash
git push -u origin antigravity-assets
```

When it is pushed, tell the user: **"Assets are on the branch `antigravity-assets`."** Claude takes it from there.

## 15. For Claude: where each folder goes

Antigravity can ignore this section.

| From `incoming_assets/` | To |
|---|---|
| `icons/astra_*.png` | `godot/assets/icons/`, resized to 512 x 512 |
| `icons/mahayudha_emblem.png` | `godot/assets/icons/mahayudha_logo.png` |
| `voices/` | `godot/assets/audio/voices/` |
| `sfx/`, `music/` | `godot/assets/audio/sfx/`, `godot/assets/audio/music/` (new; `audio_manager.gd` must load them before the synth fallback) |
| `fx/`, `textures/`, `sky/` | `godot/assets/textures/fx/`, `world/`, `sky/` |
| `models/env_*.glb` | `godot/assets/models/`, then update the placement list in `arena.gd` |
| `ui/` | `godot/assets/ui/`, `godot/assets/fonts/`, and launcher icons in `export_presets.cfg` |

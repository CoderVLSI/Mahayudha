# 3D model order for Codex: Mahayudha

**Status 2026-12-29: everybody on this list has arrived (release `Assets`) and is in the game. Nothing here is to be made any more, except a mace for Duryodhana if a finer one is wanted.**

You make the models listed here and push them. Claude checks them, animates them and puts them into the game.
**You do not edit the game.**

The game is a Mahabharata battler (Godot 4.3, Android phones). Its story campaign follows the 18 days of the Kurukshetra war, with cutscenes. Six archers are finished. The people below appear in the story but have no model yet.

## 1. Rules (read first)

1. **Put every file inside one new folder at the top of the repo: `incoming_models/`.** It sits next to `README.md`, `backend/`, `godot/` and `tools/`. It is **not** inside `godot/`.
2. **Do not create, edit, move, rename or delete anything outside `incoming_models/`.** Do not open the project in the Godot editor, because it rewrites files.
3. **Use the exact file names below.** No `_final`, `_v2`, spaces or extra files.
4. **Do not make these. They are finished, or the owner has them:**
   - Arjuna, Karna, Bhishma, Drona, Kripa, Ashwatthama, and their bows, arrows and chariots
   - **Bhima and Duryodhana, and their maces** (the owner will supply these)
5. **Do not fake a model.** No bodies built from cubes, capsules and cylinders. If you cannot make a good version, skip it and say so in `REPORT.md`.
6. **Licences:** only models you make, or CC0 sources. Name every source in `REPORT.md`. No ripped game models.
7. **Never commit API keys, `.env` files or passwords.** Ask the owner before spending paid credits.
8. Each file under 40 MB. No Git LFS.
9. These are sacred and beloved figures. Make them dignified: no gore, no revealing clothing, no horns or fangs on human characters.

10. **Already delivered on 2026-12-29, do not make them again:** Krishna, Abhimanyu, Yudhishthira, Nakula and Sahadeva (numbers 1, 2, 3, 14 and 15 in section 5). Their weapons in section 7 are still wanted. That leaves 11 characters.

## 2. Folder layout

```text
Mahayudha/
├── 3D_models.md           (this file, do not touch)
├── godot/                 (do not touch)
├── tools/                 (do not touch)
└── incoming_models/       <- EVERYTHING GOES HERE
    ├── REPORT.md
    ├── characters/        11 .glb
    ├── army/               3 .glb
    ├── weapons/            9 .glb
    └── previews/           one .png per model: front and back, 1024 px high
```

## 3. Match the six finished heroes

Look at these before you start. The new people must look as if they came from the same set:

- Models: `godot/assets/models/arjuna.glb`, `karna.glb`, `bhishmacharya.glb`
- Their textures: `godot/assets/textures/heroes/arjuna_body.jpg`, `arjuna_face.jpg` and so on
- Painted portraits: `godot/assets/icons/portrait_*.png`

The look: realistic proportions, heroic build, engraved gold armour and jewellery over rich silk, real folds in the cloth, natural Indian faces, each one a different person. It must read well from 3 metres (cutscene close-ups) and from 25 metres (battle).

## 4. Technical rules for characters

This is the same format as the owner's `Kurukshetra_Warriors` pack, so the game's tools can read it.

- Binary `.glb` with textures inside it. **1 unit = 1 metre, +Y up, the face looks towards +Z**, feet at Y = 0, centred on X and Z, all transforms applied.
- **One mesh, one skin, no animations**, no cameras, lights or ground.
- **Pose:** relaxed A-pose, arms straight and 25 to 45 degrees out from the body, palms facing the thighs, fingers slightly apart, legs straight with a small gap. Mouth closed, eyes open.
- **Triangles:** 60,000 to 100,000 per character. Put them in the face, hands, armour edges and cloth folds.
- **No weapon in the hand and none stuck to the body.** Weapons are separate files (section 7).
- **No long loose cape.** Cloth hanging from the waist is fine and goes on `SashFront` and `SashBack`.
- Arms, legs and body must be separate volumes. Sleeves, hair and skirts must not weld an arm to the chest or one leg to the other.
- At most 4 bone influences per vertex, weights adding up to 1. Bend the elbows, knees, neck and fingers to test. Nothing may tear or collapse.

**Materials** (use these names, and leave out the ones you do not need):

| Material name ends with | What it covers | Textures |
|---|---|---|
| `body` | skin, cloth, leather | colour, OpenGL normal, metallic-roughness, 2048 x 2048 |
| `face` | head, hair, beard, eyes | colour, 2048 x 2048, face sharp and evenly lit, no painted shadows |
| `gold` | crown, armour, jewellery | plain values are fine |
| `silver`, `dark`, `gem` | small parts | plain values are fine |

**Skeleton:** exactly these 55 bone names, with this parent order (the names of a Unity or VRM humanoid):

```text
Root > Hips > Spine > Chest > UpperChest > Neck > Head
UpperChest > LeftShoulder > LeftUpperArm > LeftLowerArm > LeftHand
LeftHand > LeftThumbMetacarpal > LeftThumbProximal > LeftThumbDistal
LeftHand > LeftIndexProximal > LeftIndexIntermediate > LeftIndexDistal      (same for Middle, Ring, Little)
Hips > LeftUpperLeg > LeftLowerLeg > LeftFoot > LeftToes
Hips > SashFront
Hips > SashBack
(all Left... bones again as Right...)
```

"Left" is the character's own left, which is at **+X**.

## 5. Characters: `incoming_models/characters/`

Make them **in this order**. The first six matter most: commit and push after each one, so the game can use it at once.

| # | File | Who, and what they do in the story | How they look | Height |
|---|---|---|---|---|
| 1 | `krishna.glb` | Arjuna's charioteer and guide. Speaks the Gita; in almost every cutscene | Young and calm, slight smile, deep blue-grey skin, large eyes. Yellow silk dhoti, gold crown with **one peacock feather**, long flower garland, Kaustubha jewel on the chest, armlets, long dark hair. No armour | 1.88 |
| 2 | `abhimanyu.glb` | Arjuna's son. Playable on day 13, alone in the wheel | **Sixteen**, slim and quick, no beard, fearless face that resembles Arjuna. Light gold chest armour, white and blue cloth, small crown, short dark hair | 1.76 |
| 3 | `yudhishthira.glb` | Eldest Pandava, the king. His half-truth ends Drona | About 50, lean, gentle and tired, short beard. White and gold silk, light royal armour, tall simple crown, white shawl over one shoulder | 1.84 |
| 4 | `shikhandi.glb` | Rides before Arjuna on day 10; Bhishma will not shoot | Warrior with fine, serious features, no beard, hair tied up. Full armour in silver and deep red. Dignified, never comic | 1.76 |
| 5 | `jayadratha.glb` | Closes the wheel behind Abhimanyu; dies at sunset on day 14 | King of Sindhu, 40, proud and uneasy, thick moustache. Black and silver armour, boar crest, dark green cloth | 1.86 |
| 6 | `ghatotkacha.glb` | Bhima's giant son. Fights in the night of day 14 | Rakshasa: huge, bald, copper-brown skin, broad jaw, large ears with rings, short tusks, bronze armour, tiger skin at the waist. Fierce but good | 3.60 |
| 7 | `dhrishtadyumna.glb` | Commander of the Pandava army; kills Drona | 35, born from fire: warm reddish skin, sharp face, short beard. Red-gold armour with flame patterns | 1.86 |
| 8 | `shalya.glb` | Karna's driver on day 17; last commander, day 18 | King of Madra, 60, heavy build, grey beard. Dark blue and gold armour, elephant-goad crest | 1.86 |
| 9 | `dushasana.glb` | Duryodhana's brother. Dragged Draupadi by the hair | 38, thick-set, cruel mouth, curled moustache. Dark red and black armour, heavy gold | 1.90 |
| 10 | `draupadi.glb` | Queen of the Pandavas; the wrong done to her is why they fight | Dark-skinned, regal, burning eyes, **long open hair**. Deep red silk sari that covers her fully, gold jewellery. Not armoured | 1.70 |
| 11 | `sanjaya.glb` | Sees the war from afar and tells it. The narrator of every day | 55, kind, clear eyes, grey beard. Plain white and ochre robes, turban, prayer beads. No armour | 1.76 |
| 12 | `dhritarashtra.glb` | The blind king who listens to Sanjaya | 75, large and once strong, white beard, **pale blind eyes**. Heavy royal robes in maroon, tall crown | 1.88 |
| 13 | `vyasa.glb` | The sage who stops the last weapons | Very old, dark skin, long white beard, piled matted hair, deer skin and bark cloth, staff **not** included | 1.78 |
| 14 | `nakula.glb` | Fourth Pandava, the swordsman | 34, the most handsome of the brothers, short hair, thin moustache. Green and gold armour, horse crest | 1.82 |
| 15 | `sahadeva.glb` | Fifth Pandava, who kills Shakuni | Nakula's twin: same face, calmer look, clean-shaven, violet and silver armour, star crest | 1.82 |
| 16 | `satyaki.glb` | Arjuna's pupil, who breaks through on day 14 | 36, wiry, laughing eyes, short beard. White and bronze armour, lion crest | 1.80 |

For women and robed people, keep the legs as two separate legs under the cloth, and weight the cloth to the legs and to `SashFront` and `SashBack`, so they can walk.

## 6. Armies: `incoming_models/army/`

These are drawn hundreds of times at once, so they must be light. Same skeleton, pose and direction as in section 4.

| File | What | Triangles | Textures |
|---|---|---|---|
| `soldier_pandava.glb` | Foot soldier: leather and bronze armour, blue and white cloth, helmet | **1,500 to 2,500**, one material | one colour texture, 512 x 512 |
| `soldier_kaurava.glb` | The same soldier with other armour and helmet, red and black cloth | **1,500 to 2,500**, one material | one colour texture, 512 x 512 |
| `war_elephant.glb` | War elephant about 3.4 m high: armoured forehead, painted trunk, cloth, wooden tower on its back, no riders. Your own sensible bone names, at least head, 4 trunk bones, ears, tail and 3 bones in each leg | up to 25,000 | colour and normal, 2048 x 2048 |

## 7. Weapons and props: `incoming_models/weapons/`

No skeleton. Colour, normal and metallic-roughness textures up to 1024 x 1024. The **origin is where the hand holds it**.

| File | What | Direction | Size | Triangles |
|---|---|---|---|---|
| `sudarshana.glb` | Krishna's discus: golden wheel with 12 spokes and a blade edge | flat in the XY plane, origin in the centre | 0.45 across | 6,000 |
| `conch_panchajanya.glb` | Krishna's conch: white shell with gold mouthpiece and rim | mouthpiece at -Z, origin at the grip | 0.28 long | 6,000 |
| `conch_devadatta.glb` | Arjuna's conch: pearl shell with silver bands | same | 0.26 long | 6,000 |
| `shakti_spear.glb` | Indra's spear that Karna throws once: white gold, lightning pattern | tip towards +Y | 2.1 long | 8,000 |
| `spear.glb` | Plain war spear | tip towards +Y | 2.2 long | 800 |
| `sword.glb` | Khanda: straight broad blade, basket hilt | tip towards +Y | 0.95 long | 4,000 |
| `shield.glb` | Round shield with four bosses, painted leather and bronze | front towards +Z | 0.65 across | 3,000 |
| `chariot_wheel.glb` | Broken chariot wheel, as Abhimanyu held it and as Karna's sank: spokes, iron rim, mud | flat in the XY plane, origin in the centre | 1.3 across | 6,000 |
| `bed_of_arrows.glb` | About 60 arrows standing in the ground, evenly high, on which Bhishma lies. Without Bhishma | origin on the ground in the centre, his head towards -Z | 2.2 long, 0.9 wide, 0.75 high | 15,000 |

## 8. Check your work

Save this script **outside the repo** (for example `/tmp/check_models.py`) and run it from the top of the repo with `python3 /tmp/check_models.py`. It needs only Python 3. Fix every `WRONG` and `EXTRA`. `MISSING` is fine while you are still working.

```python
import json, os, struct

ROOT = "incoming_models"
F = [s + f + p for s in ("Left", "Right") for f in ("Index", "Middle", "Ring", "Little") for p in ("Proximal", "Intermediate", "Distal")]
BONES = set("Root Hips Spine Chest UpperChest Neck Head SashFront SashBack".split()) | set(F) | {
    s + b for s in ("Left", "Right") for b in "Shoulder UpperArm LowerArm Hand ThumbMetacarpal ThumbProximal ThumbDistal UpperLeg LowerLeg Foot Toes".split()}
SPEC = {}  # path -> (height or longest side in metres, least and most triangles, needs the skeleton)
for n, h in dict(krishna=1.88, abhimanyu=1.76, yudhishthira=1.84, shikhandi=1.76, jayadratha=1.86, ghatotkacha=3.6, dhrishtadyumna=1.86, shalya=1.86, dushasana=1.9,
                 draupadi=1.7, sanjaya=1.76, dhritarashtra=1.88, vyasa=1.78, nakula=1.82, sahadeva=1.82, satyaki=1.8).items():
    SPEC[f"characters/{n}.glb"] = (h, 40000, 110000, True)
SPEC["army/soldier_pandava.glb"] = SPEC["army/soldier_kaurava.glb"] = (1.75, 800, 2600, True)
SPEC["army/war_elephant.glb"] = (3.4, 5000, 26000, False)
for n, size, tris in [("sudarshana", .45, 6000), ("conch_panchajanya", .28, 6000), ("conch_devadatta", .26, 6000), ("shakti_spear", 2.1, 8000), ("spear", 2.2, 800),
                      ("sword", .95, 4000), ("shield", .65, 3000), ("chariot_wheel", 1.3, 6000), ("bed_of_arrows", 2.2, 15000)]:
    SPEC[f"weapons/{n}.glb"] = (size, 50, tris * 1.05, False)


def problems(path, size, low, high, person):
    b = open(path, "rb").read()
    if b[:4] != b"glTF": return ["not a binary GLB"]
    g = json.loads(b[20:20 + struct.unpack("<I", b[12:16])[0]]); out = []; acc = g["accessors"]
    prims = [p for m in g.get("meshes", []) for p in m["primitives"]]
    tris = sum(acc[p["indices"]]["count"] // 3 for p in prims if "indices" in p)
    if not low <= tris <= high: out.append(f"{tris} triangles, wanted {low} to {int(high)}")
    pos = [acc[p["attributes"]["POSITION"]] for p in prims]; lo = [min(a["min"][i] for a in pos) for i in range(3)]; hi = [max(a["max"][i] for a in pos) for i in range(3)]
    tall = path.split(os.sep)[-2] != "weapons"
    got = hi[1] - lo[1] if tall else max(h - l for h, l in zip(hi, lo))
    if not .88 * size <= got <= 1.15 * size: out.append(f"size {got:.2f} m, wanted {size}")
    if tall and abs(lo[1]) > .03: out.append(f"lowest point at Y = {lo[1]:.2f}, wanted 0")
    if any("bufferView" not in i for i in g.get("images", [])): out.append("textures are not inside the file")
    if not g.get("images"): out.append("no textures")
    if any("NORMAL" not in p["attributes"] or "TEXCOORD_0" not in p["attributes"] for p in prims): out.append("normals or UVs missing")
    if g.get("animations") or g.get("cameras"): out.append("has animations or cameras")
    if person:
        if len(g.get("skins", [])) != 1: return out + ["needs exactly one skin"]
        names = {g["nodes"][i].get("name") for i in g["skins"][0]["joints"]}
        if BONES - names: out.append("bones missing: " + ", ".join(sorted(BONES - names)))
        if names - BONES: out.append("extra bones: " + ", ".join(sorted(map(str, names - BONES))))
        if any("JOINTS_1" in p["attributes"] for p in prims): out.append("more than 4 bone influences")
    if len(b) > 40e6: out.append("over 40 MB")
    return out


seen = set()
for d, _, files in os.walk(ROOT):
    for f in files:
        p = os.path.relpath(os.path.join(d, f), ROOT); q = p.replace(os.sep, "/"); seen.add(q)
        if q in SPEC:
            bad = problems(os.path.join(d, f), *SPEC[q]); print("WRONG  " if bad else "OK     ", q, "; ".join(bad))
        elif q != "REPORT.md" and not (q.startswith("previews/") and q.endswith(".png")): print("EXTRA  ", q)
for q in SPEC:
    if q not in seen: print("MISSING", q)
```

The script checks format, not beauty. **Also look at every model yourself**, front, back and close to the face, and compare it with `arjuna.glb`. Check that the face looks towards +Z: the nose must point to +Z.

## 9. Report

`incoming_models/REPORT.md`: one line per model with how it was made, its sources and licences, its triangle count and anything you are not happy with.

## 10. Push

```bash
git fetch origin claude/kind-lovelace-jsfuq3
```

```bash
git checkout -b codex-3d-models origin/claude/kind-lovelace-jsfuq3
```

After each finished model:

```bash
git add incoming_models
```

Nothing may be listed by this command:

```bash
git diff --cached --name-only | grep -v '^incoming_models/'
```

```bash
git commit -m "Add story models"
```

```bash
git push -u origin codex-3d-models
```

Then tell the owner: **"Models are on the branch `codex-3d-models`."** Claude takes it from there: it fits the game's skeleton and animations, thins the models for phones and places them in the cutscenes and battles.

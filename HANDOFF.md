# Handoff: Mahayudha

Last updated 2026-12-28. Read this first, then `README.md` (which is partly out of date, see "Later").

## Where things stand

- Working branch: `claude/kind-lovelace-jsfuq3`, based on `main` (`ca4ec7d`).
- **Pushing failed with a 403 all day**: Claude had no GitHub access to the repo. The owner has to connect GitHub or install the Claude GitHub App. If this file is not on GitHub, the work is only in the original session and in the backup file `mahayudha-work.bundle` that was sent to the owner.
- To restore from the bundle, in a clone of the repo:

  ```bash
  git fetch /path/to/mahayudha-work.bundle claude/kind-lovelace-jsfuq3:claude/kind-lovelace-jsfuq3
  ```

### Done

- Six heroes with a 76-bone skeleton and 26 animations, including Ashwatthama (`ashwatthama`). His portrait is the owner's own painting: keep it.
- Bow draws and releases properly, mouse aiming, arrow lead and drop compensation, perfect shots, headshots, damage numbers, real pause and pause menu, draw result, match stats, online hit/rematch handling (**online play is not tested**).
- 16 astras (8 new). All 16 pass the damage and status-effect checks. The new icons are placeholders.
- `anti-gravity.md`: the order sheet for assets Antigravity will make. It delivers to `incoming_assets/` on branch `antigravity-assets`. Section 15 says where each folder goes in the game.

### Not done

- The owner's hero models are **not in the game yet**. The game still uses the older bodies.
- 8 of 99 playtest checks fail, and the AI is too strong (below).

## What the owner asked for

1. Raise everything (models, animations, world, effects, feel) towards AAA.
2. Ashwatthama as the 6th hero, with their painting as the portrait.
3. Playtest everything: errors, fun, bow draw, aiming. Add more astras. They can supply astra portraits.
4. `anti-gravity.md`, so Antigravity makes the assets and Claude adds them.
5. **"Use my models"**: replace the six heroes with the ones from their `Kurukshetra_Warriors.zip`.

Agreements: ask before spending Tripo, Higgsfield or ElevenLabs credits. No pull request unless asked. Show before and after.

## Next job 1: put the owner's models in the game

**Needs `Kurukshetra_Warriors.zip`.** It is not in the repo (68 MB). In a new session, ask the owner to attach it again.

Facts about the pack:
- GLBs: Arjuna, Karna, Bhishmacharya, Dronacharya, Kripacharya, Ashwadhama. About 96–102k triangles, 55 bones, A-pose, facing **+Z**, no animations, no bow.
- Materials are named `<Hero> | body, face, gold, silver, bronze, dark, gem`. Body textures are 1536 x 1024 front/back sheets; the face texture is 1254 x 1254.
- A test in the engine drove four of them with the game's aim, run, dodge and cast animations. No limbs broke.
- Problems to fix: nose too sharp in profile, stretched textures at the sides, Bhishmacharya's white clips to pure white in bright light, and Ashwatthama wears purple with a lion chestplate, unlike the painting (recolour towards dark red and bronze).

Design (decided, **not written yet**): a numpy script `tools/characters/fit_warriors.py`, using `tools/characters/glbio.py`. It fits each body to the skeleton the game already uses, so animations, `hero_rig.gd` and `hero_pose_modifier.gd` keep working.

1. **Donor** = the current `godot/assets/models/<hero>.glb`. Keep its skeleton, animations, bow and quiver, and drop everything else.
   - Bow: connected pieces weighted only to `bow`, `limb_u`, `limb_d`, `string`.
   - Quiver: `leather`, `gold_*`, `wood`, `feather` pieces weighted only to `spine3` with centre z > 0.12.
   - The donor files are overwritten by the result, so read them from git commit `1336ef4`.
2. **Turn** the owner's mesh 180 degrees about Y (x and z change sign), so it faces -Z.
3. **Fit limbs:** per bone, move the joint onto the matching game joint, rotate to the game bone's direction and stretch along the bone. Blend with the skin weights. Spread the wrist twist along the forearm. Joint positions already match within a few centimetres.
   - Keep their own ankle and toe **height**, because boots are thicker than the old sandals.
   - Do not snap the torso to the joints. Map heights piecewise (hip line, shoulder line, neck, head) with a small depth shift.
4. **Bone names:** `LeftUpperArm` to `upperarm.L`, `LeftLowerArm` to `forearm.L` + `forearm_twist.L`, and so on. Thumb, Index, Middle, Ring, Little are `finger1` to `finger5`. Redistribute Hips/Spine/Chest/UpperChest weights by height over `hips`, `spine1`, `spine2`, `spine3`.
5. **Cloth:** `SashFront` goes on the `sash_0..2` chain. `SashBack` goes on `kacha_0..2`, moved to the back. Drop the animation channels of both. Remove the cape bones, because these designs have no cape.
6. **Nose:** within the nose area set depth = cheek surface + a smooth ramp (about 2 cm at the tip, near 0 between the eyes) times a soft sideways falloff. Then recompute the face normals.
7. **Output:** GLBs without images. Save textures as `godot/assets/textures/heroes/<hero>_*`, with sizes in multiples of 4 (face to 1024). Build the materials in `hero_materials.gd`. The hit flash currently uses the `skin` shader, so give the new body and face materials an emission flash in `hero_rig.gd`.
8. Afterwards delete unused hero textures and shaders. Godot makes lower-detail versions on import, which covers phones.

Check with `tools/dev/rig_states.gd` (12 gameplay poses in one picture), then character select, HUD and the playtest. Look at grip on the bow, string hand, elbows, skirt against legs, and feet on the ground.

The five other portraits will no longer match the new models. The pack has matching `References/*_Head.png`. Offer this to the owner; do not change it unasked.

## Next job 2: finish the playtest fixes

Run from the repo root:

```bash
godot4 --headless --path godot --fixed-fps 60 --script res://tests/playtest.gd -- matches=6
```

Last result: 91 of 99 passed. (`Parameter "m" is null` is only noise from running without a display.)

| Failing check | Notes |
|---|---|
| Joystick moves, fire while moving, fire-thumb aim, release off the button, astra button, right-side swipe | All touch. **Cause not confirmed.** Headless ignored the 1280 x 720 window size (it reported 64 x 64, viewport 1280 x 1280), so injected touches may land in the wrong place. Fix the test's coordinates first, then judge the game code (`_bind_touch` and `_input` in `hud.gd`) |
| Jump | Read as 0.0 m. Check `trigger_jump` / `_can_act` and the Shift key mapping |
| Headshot | Aiming at the head did not register. Check `_hit_point` height, the 1.56 m limit in `apply_hit`, and the lock-on point |

**Balance:** the test bot lost 6 of 6, in 16 s on average. It hit 15%, the AI 33–66%. Aim for 60–90 s fights that an average player wins about half the time. Lower AI accuracy and astra rate, or raise health. Also check why the player's accuracy is so low: arrow lead or lock may be off.

## Next job 3: Antigravity's assets

When the owner says they are pushed: fetch `antigravity-assets`, run the checker from section 12 of `anti-gravity.md`, look at and listen to the files, then place them as section 15 says. `audio_manager.gd` has no loader for real sound effects or music yet.

## Later

- World and effects: ground, grass, rocks, tents, palace, sky, soft particles, less glare on ground sigils. `godot/assets/textures/world/` has textures that are not used yet. The arena layout is in `arena.gd`, `_setup_battlefield_props`.
- Backend unit tests and a two-player online test have not been run (`backend/requirements.txt` needs a virtualenv; `MAHAYUDHA_BACKEND_URL` selects the server).
- README still says five heroes and eight astras.

## Good to know

- Godot 4.3, `gl_compatibility`, Android and Linux. GLBs carry material **names** only; the look comes from `hero_materials.gd` and `arrow_look.gd`.
- After adding textures: import, run `python3 tools/characters/set_import_flags.py`, import again.
- `projectile.setup()` runs before the node is in the tree. It must not use `get_node("/root/...")`; that bug silently disabled every astra.
- Pictures need a display: `xvfb-run -a -s "-screen 0 1280x720x24" godot4 --path godot --rendering-driver opengl3 --audio-driver Dummy ...`
- The heroes are built by `tools/characters/build_heroes.py` (Blender 4.0; base data from `fetch_base.sh`).

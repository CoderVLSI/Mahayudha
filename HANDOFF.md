# Handoff: Mahayudha

Last updated 2026-12-28. Read this first, then `README.md` (which is partly out of date, see "Later").

## Where things stand

- Working branch: `claude/kind-lovelace-jsfuq3`, based on `main` (`ca4ec7d`).
- The branch is on GitHub. Pushing was refused (403) for most of 2026-12-28 and then started working. If it fails again, the owner has to reconnect GitHub or install the Claude GitHub App on the repo.
- No pull request is open, and nothing is merged into `main`.

### Done

- Six heroes with a 76-bone skeleton and 26 animations, including Ashwatthama (`ashwatthama`). His portrait is the owner's own painting: keep it.
- Bow draws and releases properly, mouse aiming, arrow lead and drop compensation, perfect shots, headshots, damage numbers, real pause and pause menu, draw result, match stats, online hit/rematch handling (**online play is not tested**).
- 16 astras (8 new). All 16 pass the damage and status-effect checks. The new icons are placeholders.
- `anti-gravity.md`: the order sheet for assets Antigravity will make. It delivers to `incoming_assets/` on branch `antigravity-assets`. Section 15 says where each folder goes in the game.

- **The owner's six hero models, six bows and six arrows are in the game** (see job 1).

### Not done

- 7 of 94 playtest checks fail (six touch, one headshot), and the AI is too strong (below).

## What the owner asked for

1. Raise everything (models, animations, world, effects, feel) towards AAA.
2. Ashwatthama as the 6th hero, with their painting as the portrait.
3. Playtest everything: errors, fun, bow draw, aiming. Add more astras. They can supply astra portraits.
4. `anti-gravity.md`, so Antigravity makes the assets and Claude adds them.
5. **"Use my models"**: replace the six heroes with the ones from their `Kurukshetra_Warriors.zip`.

6. Asked on 2026-12-28 whether to turn the game from an archery duel into a Mahabharata battler, adding **Bhima and Duryodhana with maces**. Answer given: yes, by adding melee next to the bows. Nothing built yet.

Agreements: ask before spending Tripo, Higgsfield or ElevenLabs credits. No pull request unless asked. Show before and after.

## Job 1 (done): the owner's models

- `tools/characters/fit_warriors.py` fits the bodies of `Kurukshetra_Warriors.zip` to the game skeleton. It takes skeleton, animations and quiver from the older heroes in git commit `1336ef4`, reshapes the nose, adds a quiver strap, fixes the hair under two crowns and recolours Ashwatthama from purple to dark red.
- `tools/characters/fit_bows.py` (run in Blender) prepares `Kurukshetra_Bows_and_Arrows.zip`: thins bows from about 50k to 20-27k triangles and keeps their `Draw` shape. `hero_bow.gd` bends the bow and draws the string to the fingers.
- The zips are not in the repo. They are only needed to run these scripts again or to add more heroes.
- Known limits: the pack's texture is stretched on the sides of head and body, visible only close up. Hero portraits still show the older designs; the pack has matching `References/*_Head.png` (offer them, keep the owner's Ashwatthama painting).

## Next job 2: finish the playtest fixes

Run from the repo root:

```bash
godot4 --headless --path godot --fixed-fps 60 --script res://tests/playtest.gd -- matches=6
```

Last result: 87 of 94 passed with `matches=1` (the number of checks grows with `matches`). (`Parameter "m" is null` is only noise from running without a display.)

| Failing check | Notes |
|---|---|
| Joystick moves, fire while moving, fire-thumb aim, release off the button, astra button, right-side swipe | All touch. **Cause not confirmed.** Headless ignored the 1280 x 720 window size (it reported 64 x 64, viewport 1280 x 1280), so injected touches may land in the wrong place. Fix the test's coordinates first, then judge the game code (`_bind_touch` and `_input` in `hud.gd`) |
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

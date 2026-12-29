#!/usr/bin/env python3
"""Voices for the story, by ElevenLabs. It spends the owner's characters: ask first.

  story_voices.py [--day 1] [--only "1.1|2.47|part of a line"] [--model eleven_v4_turbo] [--spend 609]

Without --spend it only counts. Lines that have a voice already are skipped. The key is not here: in the cloud
environment the network adds it; elsewhere set ELEVENLABS_API_KEY. A line's file is named by its words, so
changing the words asks for a new voice.
"""
import argparse, json, os, pathlib, subprocess, urllib.error, urllib.request
ROOT = pathlib.Path(__file__).parents[2]
OUT = ROOT / "godot/assets/audio/voices"
API = "https://api.elevenlabs.io/v1"
VOICES = {  # the archers keep the voices of their battle cries
    "arjuna": "Ovo9zk6HP23ctuW9isov", "karna": "HaMFsXI8UkXH6YBJ1YXy", "bhishmacharya": "KlhjbO6ojVZPbMdaYohO",
    "dronacharya": "uMLEXQ5wQsPNBV2zP5Gz", "kripacharya": "IIOE45USi5crFJ4BAoJh", "ashwatthama": "VBv8HlWLOm4a3AlDyI0b",
    "": "uMLEXQ5wQsPNBV2zP5Gz",  # verses told by nobody on the field are Sanjaya's words
    "krishna": "mTX2MaBD2CZR41Db9iDg", "sanjaya": "uMLEXQ5wQsPNBV2zP5Gz", "dhritarashtra": "IIOE45USi5crFJ4BAoJh",
    "yudhishthira": "BWV4IRlW1UOtjFu9XL20", "bhima": "ZKLMo7Hivg10TWXRJJCi", "duryodhana": "DDavU0DewxVhl2DCyu3L", "abhimanyu": "5gLmwAt5f6ds5Lk8THRi",
    "nakula": "txk8uOzZ0iCh0B9mFSRG", "iravan": "QO77Jm7ZRjzxGeGXwFuo", "yuyutsu": "8WmSvG0bwxybNvWVamWH", "vyasa": "HqRQSXEwwdjbY3dgUSzb",
    "draupadi": "AfGQOwNTk8JotVVaad3o", "kunti": "QCzL5yD6UcwZgNMhRj6G", "gandhari": "OnEBeQazKx29cIsjC5EQ",
}
TONE = [  # how a line is said, by its first words: before the Vishvarupa Arjuna is afraid
    (("You touch the sky", "Your mouths, terrible", "All the sons of Dhritarashtra", "They are rushing", "As the many currents", "As moths fly", "You lick up"), "[terrified, voice shaking] "),
    (("Tell me who you are", "I took you for my friend", "If I made fun", "I have seen what", "Let me see you as you were"), "[trembling, stammering with fear] "),
]
MODEL = {"draupadi": "eleven_v4"}  # Sudha's voice is made for this one
RATE = {"eleven_v4_turbo": .23, "eleven_v4": 1.0}  # credits a character; turbo as measured on 2026-12-29


def call(path, body=None):
    head = {"Content-Type": "application/json"}
    if os.environ.get("ELEVENLABS_API_KEY"): head["xi-api-key"] = os.environ["ELEVENLABS_API_KEY"]
    return urllib.request.urlopen(urllib.request.Request(API + path, json.dumps(body).encode() if body else None, head), timeout=90).read()


def level(f):
    """As loud as the battle cries, near enough."""
    tmp = f.with_suffix(".tmp.mp3")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f, "-af", "loudnorm=I=-16:TP=-1.5:LRA=9", "-ar", "44100", "-b:a", "64k", tmp], check=True); tmp.replace(f)


a = argparse.ArgumentParser(); a.add_argument("--day", type=int); a.add_argument("--only", default=""); a.add_argument("--who", default="", help="speakers, by comma"); a.add_argument("--model", default="eleven_v4_turbo"); a.add_argument("--spend", type=int, default=0)
a = a.parse_args()
said = subprocess.run([os.environ.get("GODOT", "godot4"), "--headless", "--path", ROOT / "godot", "--script", ROOT / "tools/audio/story_lines.gd"], capture_output=True, text=True).stdout
lines = json.loads(next(l for l in said.splitlines() if l.startswith("LINES "))[6:])
want = [w for w in a.only.split("|") if w]
todo, seen = [], set()
for l in lines:
    if a.who and l["who"] not in a.who.split(","): continue
    if a.day and l["day"] != a.day or want and not any(w == l["ref"] or not w[0].isdigit() and w in l["words"] for w in want): continue
    if l["file"] in seen or (OUT / (l["file"] + ".mp3")).exists(): continue
    seen.add(l["file"]); todo.append(l)
model = lambda l: MODEL.get(l["who"], a.model)
tone = lambda l: next((t for r, t in TONE if l["who"] == "arjuna" and any(l["words"].startswith(w) for w in r)), "")
cost = lambda l: len(tone(l) + l["words"]) * RATE[model(l)]
for l in todo: print(f"{l['day']:2} {l['who'] or '-':14} {cost(l):6.1f}  {l['words']}")
print(f"{len(todo)} lines, {sum(map(cost, todo)):.0f} credits on {a.model}")
if a.spend:
    left = a.spend
    for l in todo:
        if l["who"] not in VOICES: print("no voice chosen for", l["who"] or "the narrator", ":", l["words"][:40]); continue
        if cost(l) > left: print("does not fit any more:", l["words"][:50]); continue
        try: sound = call(f"/text-to-speech/{VOICES[l['who']]}?output_format=mp3_44100_64", {"text": tone(l) + l["words"], "model_id": model(l), "voice_settings": {"stability": .30 if tone(l) else .45, "similarity_boost": .8}})
        except urllib.error.HTTPError as e: print("REFUSED", e.code, e.read()[:300]); break
        (OUT / (l["file"] + ".mp3")).write_bytes(sound); level(OUT / (l["file"] + ".mp3")); left -= cost(l); print(l["file"], len(sound) // 1024, "KB,", left, "left")

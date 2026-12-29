"""Packs the Bhagavad Gita for the game: one small file a chapter in godot/assets/gita.

    python3 -I tools/gita/pack_gita.py <folder of github.com/anki38/gita-verses-dataset>

Sanskrit, transliteration and Annie Besant's English (1922) are in the public domain. The plain
meanings, Hindi, summaries and word glosses are CC BY 4.0, readgita.com: keep the credit line.
"""
import json
import sys
from pathlib import Path

COUNTS = [47, 72, 43, 42, 29, 47, 30, 28, 34, 42, 55, 20, 34, 27, 20, 24, 28, 78]
src = Path(sys.argv[1]) / "data"
out = Path(__file__).resolve().parents[2] / "godot/assets/gita"
verses = json.loads((src / "verses.json").read_text("utf-8"))
chapters = json.loads((src / "chapters.json").read_text("utf-8"))
assert len(verses) == 700 and len(chapters) == 18
for c in chapters:
    n = c["chapter"]
    mine = sorted((v for v in verses if v["chapter"] == n), key=lambda v: v["verse"])
    assert [v["verse"] for v in mine] == list(range(1, COUNTS[n - 1] + 1)), n
    packed = []
    for v in mine:
        row = {
            "by": v["speaker"], "sa": v["sanskrit"], "ia": v["iast"], "en": v["meaning_english"],
            "be": v["translation_besant_1922"], "hi": v["meaning_hindi"], "one": v["summary_english"],
            "w": [[w["sanskrit"], w["iast"], w["english"], w["hindi"]] for w in v["words"]],
        }
        assert all(row.values()), v["id"]
        packed.append(row)
    doc = {"name": c["name_roman"], "sa": c["name_sanskrit"], "en": c["name_english"], "about": c["summary"], "verses": packed}
    (out / f"ch{n:02d}.json").write_text(json.dumps(doc, ensure_ascii=False, separators=(",", ":")), "utf-8")
print("18 chapters, 700 verses ->", out)

"""Rebuilds data/words.json from words.txt (one word per line, most common first).

Only needed after changing words.txt. Setup:
  pip install numpy
  Download conceptnet-numberbatch-17-06-300.gz (1.2 GB) from
    https://github.com/piskvorky/gensim-data/releases/tag/conceptnet-numberbatch-17-06-300
  python build_words.py path/to/conceptnet-numberbatch-17-06-300.gz

It writes four things:
  words        the word list
  vectors      each word's embedding: 300 whole numbers from -127 to 127
  reach        the highest pass_score at which 3 letters can still be reached from each word
  suggestions  a few good next words for each word, used by the Hint button
"""
import base64
import gzip
import json
import sys
from pathlib import Path

import numpy as np

SUGGESTIONS = 12
NONE = 65535
HERE = Path(__file__).resolve().parent
OUTPUT = HERE.parent / "data" / "words.json"
wanted = [w for w in (HERE / "words.txt").read_text(encoding="utf-8").lower().split()
          if w.isascii() and w.isalpha() and 3 <= len(w) <= 10]

found, lookup = {}, set(wanted)
with gzip.open(sys.argv[1], "rt", encoding="utf-8", errors="ignore") as model:
    for line in model:
        if line.startswith("/c/en/"):
            word, _, numbers = line[6:].partition(" ")
            if word in lookup:
                found[word] = np.array(numbers.split(), dtype=np.float32)
words = [w for w in dict.fromkeys(wanted) if w in found]
print("Not in the model, left out:", ", ".join(sorted(lookup - set(words))) or "none")

vectors = np.array([found[w] for w in words])
vectors = np.round(vectors / np.abs(vectors).max(axis=1, keepdims=True) * 127).astype(np.int8)
unit = vectors.astype(np.float32)
unit /= np.linalg.norm(unit, axis=1, keepdims=True)


ENDINGS = {"", "s", "es", "d", "ed", "r", "er", "ers", "ing", "ings"}


def same_word(longer, shorter):
    """Keep in step with is_same_word() in scripts/word_rules.gd."""
    shared = 0
    while shared < len(shorter) and longer[shared] == shorter[shared]:
        shared += 1
    if shared == len(shorter) or (len(shorter) >= 5 and shared >= len(shorter) - 1):
        return True
    return shared >= 3 and longer[shared:] in ENDINGS and shorter[shared:] in ENDINGS


by_length = {n: np.array([i for i, w in enumerate(words) if len(w) == n]) for n in range(3, 11)}
alike = {}  # (length, first three letters) -> positions inside that length
for length, members in by_length.items():
    for n, i in enumerate(members):
        alike.setdefault((length, words[i][:3]), []).append(n)
reach = np.zeros(len(words), dtype=np.uint8)
reach[by_length[3]] = 100
suggestions = np.full((len(words), SUGGESTIONS), NONE, dtype=np.uint16)
for length in range(4, 11):
    following = by_length[length - 1]
    for i in by_length[length]:
        closeness = np.floor(np.clip(unit[following] @ unit[i], 0, 1) * 100)
        same = [n for n in alike.get((length - 1, words[i][:3]), []) if same_word(words[i], words[following[n]])]
        closeness[same] = 0
        path = np.minimum(closeness, reach[following])
        reach[i] = path.max()
        value = path - following / 600  # Prefers close, well-known words.
        value[closeness == 0] = -1000
        best = np.argsort(-value)[:SUGGESTIONS]
        best = best[value[best] > -1000]
        suggestions[i, :len(best)] = following[best]

encode = lambda array: base64.b64encode(array.tobytes()).decode()
OUTPUT.write_text(json.dumps({"words": " ".join(words), "size": vectors.shape[1], "vectors": encode(vectors),
                              "reach": encode(reach), "suggestions": encode(suggestions)}), encoding="utf-8")
print(f"{len(words)} words, {OUTPUT.stat().st_size // 1024} KB")

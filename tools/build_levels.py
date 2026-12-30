"""Chooses the levels and writes data/levels.json from level_words.txt and data/words.json.

Run it after changing level_words.txt or words.json:  python build_levels.py   (needs numpy)

Longer starting words make later chapters. Inside a chapter, levels with fewer possible answers come later.
Only common words count here, so every gold target can be reached without knowing rare words.
"""
import base64
import json
from pathlib import Path

import numpy as np

from word_forms import same_word

COMMON = 10000      # only words at least this common count as answers
PER_CHAPTER = 20
CHAPTERS = [        # letters in the starting word, gold links needed for the third star
    {"lengths": [5], "gold": 1},
    {"lengths": [6], "gold": 1},
    {"lengths": [7], "gold": 2},
    {"lengths": [8], "gold": 2},
    {"lengths": [9, 10], "gold": 3},
]
HERE = Path(__file__).resolve().parent
DATA = HERE.parent / "data"

data = json.loads((DATA / "words.json").read_text(encoding="utf-8"))
settings = json.loads((DATA / "settings.json").read_text(encoding="utf-8"))
words = data["words"].split()
index = {w: i for i, w in enumerate(words)}
vectors = np.frombuffer(base64.b64decode(data["vectors"]), np.int8).reshape(len(words), -1).astype(np.float32)
vectors /= np.linalg.norm(vectors, axis=1, keepdims=True)
common = {n: np.array([i for i in range(COMMON) if len(words[i]) == n]) for n in range(3, 11)}
answers, most_gold = {}, {}


def explore(word):
    """Finds the common answers after a word, and the most gold links on the way to three letters."""
    if word in answers:
        return
    if len(word) == 3:
        answers[word], most_gold[word] = [], 0
        return
    following = common[len(word) - 1]
    score = np.floor(vectors[following] @ vectors[index[word]] * 100)
    options = [words[j] for j in following[score >= settings["pass_score"]] if not same_word(word, words[j])]
    for option in options:
        explore(option)
    answers[word] = [w for w in options if most_gold[w] >= 0]
    most_gold[word] = max(((w[0] == word[-1]) + most_gold[w] for w in answers[word]), default=-1)


candidates = [w for w in (HERE / "level_words.txt").read_text(encoding="utf-8").split() if w in index]
chapters = []
for chapter in CHAPTERS:
    pool = []
    for word in dict.fromkeys(candidates):
        if len(word) in chapter["lengths"]:
            explore(word)
            if len(answers[word]) >= 3 and most_gold[word] >= chapter["gold"]:
                pool.append(word)
            else:
                print("Left out:", word, len(answers[word]), "answers,", most_gold[word], "gold at most")
    print(chapter["lengths"], len(pool), "usable")
    pool = pool[:PER_CHAPTER]
    pool.sort(key=lambda w: (len(w), -len(answers[w])))
    print("  ", ", ".join(f"{w} {len(answers[w])}/{most_gold[w]}" for w in pool))
    chapters.append({"letters": "–".join(map(str, chapter["lengths"])), "gold": chapter["gold"], "words": pool})
(DATA / "levels.json").write_text(json.dumps(chapters, ensure_ascii=False, indent="\t"), encoding="utf-8")

# WordCount

WordCount is a small word puzzle for phones, made with Godot 4. You start with a long word and work your way
down to three letters, one related word at a time.

![The level map, a round in progress, a refused guess and the win screen](docs/screenshots.png)

## How to play

Each new word has to be:

- **one letter shorter** than the word above it
- **close to it in meaning**

If it also starts with the last letter of the word above, the two tiles turn gold. That's a gold link.

> FOREST → TREES → SNOW → WET

### Levels and stars

There are 100 levels in five chapters. Each level can earn three stars: one for finishing, one for not using hints, and
one for making enough gold links.

| Chapter | Starting word | Words to find | Gold links for the third star |
|---|---|---|---|
| 1 | 5 letters | 2 | 1 |
| 2 | 6 letters | 3 | 1 |
| 3 | 7 letters | 4 | 2 |
| 4 | 8 letters | 5 | 2 |
| 5 | 9–10 letters | 6–7 | 3 |

A chapter opens once you have half of the stars from the chapters before it, so one hard word never blocks you. You can
hold up to three hints. Every new star gives one back, and you get a free one each day. Only your best result on a level
counts, so replaying an easy one doesn't earn anything extra.

The game remembers which words its hints pointed to. If you replay a level with one of them, you don't get the "no hints"
star, so you have to find an answer of your own.

## How the game knows two words are related

Every word in the game is stored as an embedding: a list of 300 numbers that describes how the word is used. You can
think of it as an arrow. If two arrows point in nearly the same direction, the words are similar. This is called cosine
similarity:

```
similarity = (A · B) / (length of A × length of B)
```

The game multiplies the result by 100 and treats anything below zero as 0. A guess needs 22 to be accepted.

| Pair | Score | Result |
|---|---|---|
| EARLY → LATE | 75 | accepted |
| CHESS → PAWN | 58 | accepted |
| SONG → GOO | 16 | "a little far" |
| PLANET → THING | 8 | "too far" |

### What "similar" means here

The embeddings come from ConceptNet Numberbatch, which combines two sources:

- **Text.** Words used in similar contexts get similar numbers. "Coffee" and "tea" both appear near "drink" and "cup".
- **A knowledge graph.** This is a large collection of everyday facts, such as a wheel being part of a car. It pulls
  connected words closer together.

So a high score means that two words are used in similar ways or linked by known facts, not that they mean the same thing.
That's why opposites like EARLY and LATE score so high.

### Running on the phone

This all happens on the phone. There is no server, no API and no internet connection, and checking a guess takes well
under a millisecond on a desktop computer.

Some of the work is done ahead of time by a Python script, `tools/build_words.py`:

- It shrinks the embeddings to one byte per number, so about 32,000 words fit in a 14 MB file.
- It works out which words can still lead to a three-letter word, so the game never lets you walk into a dead end.
- It picks good next words for the Hint button.

## What changed along the way

The first version was much stricter: the next word *had* to start with the last letter of the previous one. It sounded
good on paper but was frustrating to play. To find out why, I had the game save every guess it refused.

One session gave me 205 refused guesses. TRAIN alone had 31, because the only answer that led anywhere was NOUN. At
that point I was just trying random letters. Looking at the words I got stuck on, there was usually one common answer
or none at all.

I compared a few ways of loosening the rules. Allowing any shorter word barely helped. Dropping the first-letter
rule raised the typical number of answers from 1 to about 14, so the letter became a bonus instead of a requirement.
That's where the gold links come from.

The other big changes also came from playing:

- **A better word model.** The first set of embeddings thought PLANET and THING were related. I tested a second set on
  about 75 pairs of my own. It ranked a fair pair above an unfair one 94% of the time, compared with 70% before.
- **A bigger word list.** PAWN was refused after CHESS, which turned out to be a filtering mistake that had removed
  about 14,000 normal words.
- **Clearer feedback.** "Too far" became three different messages and a bar, so a near miss feels like one.
- **Honest bonuses.** The game now only offers a gold link when one exists, and tells you how many words would work.
- **Checked levels.** A script, `tools/build_levels.py`, searches the possible chains for every level. It makes sure each
  gold target can be reached with common words, and puts the levels with fewer possible answers later in the chapter.

## Running it

1. Install [Godot 4.8](https://godotengine.org/download) (the standard version).
2. In the Project Manager, choose **Import** and select `project.godot`.
3. Press **F5**. You can type on your keyboard or click the on-screen keys.

## Project structure

| Path | What it does |
|---|---|
| `main.tscn` | All the screens and their layout |
| `scripts/main.gd` | Connects the screens, the keyboard and the rounds |
| `scripts/progress.gd` | Stars, hints, unlocking and saving |
| `scripts/level_map.gd` | The level map |
| `scripts/word_rules.gd` | The rules and similarity scores, kept separate from the interface |
| `scripts/board.gd`, `scripts/tile.gd` | The rows of tiles and their animations |
| `scripts/meter.gd` | The far-to-close bar |
| `scripts/reject_log.gd` | Saves refused guesses for playtesting |
| `data/settings.json` | Difficulty and extra accepted pairs |
| `data/levels.json` | The chapters, their starting words and gold targets (generated) |
| `data/words.json` | The words and their embeddings (generated) |
| `tools/build_words.py` | Generates `words.json` from `tools/words.txt` |
| `tools/build_levels.py` | Generates `levels.json` from `tools/level_words.txt` |

You can change the difficulty without touching the code: raise or lower `pass_score` in `data/settings.json`.

To change the word list, edit `tools/words.txt` and run `tools/build_words.py`, then `tools/build_levels.py`. The setup steps are at the
top of the script.

## Limitations

Sometimes the game refuses a guess that makes perfect sense. There are two main reasons.

**Each word has only one embedding.** If a word has several meanings, they all get blended together. MESSENGER →
RECEIVER scores just 11, because the model mostly links "receiver" with radios and American football, not with someone
who gets a message. In a sentence, the other words would make the meaning clear. Here there are only two words to
compare, so the game can't tell which meaning the player had in mind.

**Similar is not the same as related.** Cosine similarity works best for words with similar meanings, like EARLY and
LATE. It's weaker for words that simply go together. WITCH → HUNT scores 12, even though "witch hunt" is a common phrase.

For now, I add important missing pairs by hand, under `extra_links` in `data/settings.json`. Two ways to improve this
would be:

- storing one embedding per meaning and using the best match
- adding word association data, which records what people think of when they see a word

A few other limits:

- The opposite also happens: some odd pairs still get through. The cutoff of 22 is a compromise between the two.
- The word list was filtered automatically, so a few normal words may be missing.
- The game is only in English.

## Credits

- **Word meanings:** [ConceptNet Numberbatch 17.06](https://github.com/commonsense/conceptnet-numberbatch) by Luminoso
  Technologies, Inc., CC BY-SA 4.0. Reduced to this game's word list and to one byte per number.
- **Word list:** [wordfreq](https://github.com/rspeer/wordfreq) by Robyn Speer, data under CC BY-SA 4.0. It includes
  the SUBTLEX word lists by Marc Brysbaert et al. and data from [OpenSubtitles](http://www.opensubtitles.org/),
  Wikipedia, ParaCrawl, the Leeds Internet Corpus and [Google Books Ngrams](http://books.google.com/ngrams).
- **Word checking:** WordNet 3.0, Copyright 2006 by Princeton University. All rights reserved.
- **Font:** Bricolage Grotesque, SIL Open Font License (`fonts/OFL.txt`).
- **Engine:** [Godot](https://godotengine.org), MIT License.

`data/words.json` and `tools/words.txt` are shared under
[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).

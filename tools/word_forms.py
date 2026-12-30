"""Decides when two words are too alike, such as TREES and TREE. Shared by the build scripts."""

ENDINGS = {"", "s", "es", "d", "ed", "r", "er", "ers", "ing", "ings"}


def same_word(longer, shorter):
    """Keep in step with is_same_word() in scripts/word_rules.gd."""
    shared = 0
    while shared < len(shorter) and longer[shared] == shorter[shared]:
        shared += 1
    if shared == len(shorter) or (len(shorter) >= 5 and shared >= len(shorter) - 1):
        return True
    return shared >= 3 and longer[shared:] in ENDINGS and shorter[shared:] in ENDINGS

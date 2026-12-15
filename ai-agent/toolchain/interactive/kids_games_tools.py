"""
kids_games_tools.py - Interactive Kids Games & Adaptive Voice Commentary Toolchain.

Modular barrel combining:
- kids_games_data.py: Static JSON loaders and puzzle/topic catalogs
- kids_board_games.py: Game state, curriculum tier, Tic-Tac-Toe, Memory Match
- kids_curriculum_tools.py: Maths tables, Varnamala, 1-100 counting, habits, quotes
- kids_media_and_phonics.py: Curiosity, riddles, roleplay, media, instruments, phonics
- kids_visual_quiz_games.py: Visual quiz, painting, character switching, topic rotation
- kids_puzzle_and_mastery_games.py: Jigsaw puzzle, photo memory, tracing, story, mastery
"""

from .kids_games_data import (
    CURIOSITY_BANK,
    RIDDLES_BANK,
    GOOD_HABITS,
    ROLEPLAY_MISSIONS,
    KIDS_VIDEOS,
    HINDI_VARNAMALA,
    VARNAMALA_LETTERS,
    COUNTING_1_TO_100,
    GOOD_AND_BAD_HABITS,
    DAILY_QUOTES_365,
    MUSICAL_DATASET,
    HINDI_READING_WORDS,
    ENGLISH_READING_WORDS,
    PRIMARY_CLASS2_VOCABULARY,
    JIGSAW_PUZZLES,
    PHOTO_MEMORY_ITEMS,
    TOPIC_ROTATION_CATALOG,
)
from .kids_board_games import KidsBoardGamesMixin
from .kids_curriculum_tools import KidsCurriculumToolsMixin
from .kids_media_and_phonics import KidsMediaAndPhonicsMixin
from .kids_visual_quiz_games import KidsVisualQuizGamesMixin
from .kids_puzzle_and_mastery_games import KidsPuzzleAndMasteryGamesMixin


class KidsGamesToolsMixin(
    KidsBoardGamesMixin,
    KidsCurriculumToolsMixin,
    KidsMediaAndPhonicsMixin,
    KidsVisualQuizGamesMixin,
    KidsPuzzleAndMasteryGamesMixin,
):
    """Interactive games and child-adaptive educational tools with live commentary."""

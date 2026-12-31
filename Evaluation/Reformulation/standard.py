"""Même variante avec GPT-5.4, exclusivement sur les 24 nouveaux cas fictifs scellés."""
from pathlib import Path
import sys

if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from trial import acquire
    acquire(paired=True, standard=True)

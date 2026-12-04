"""Build experiment 9 with the common Open Watcom module builder."""
import argparse
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
from build_advanced import build


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--watcom', required=True, type=Path)
    args = parser.parse_args()
    build('09_overflow_interrupt', args.watcom.resolve())

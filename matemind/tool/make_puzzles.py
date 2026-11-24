"""Picks a balanced set of puzzles from the Lichess puzzle database (CC0).

Download:  https://database.lichess.org/lichess_db_puzzle.csv.zst
Run:       python3 tool/make_puzzles.py path/to/lichess_db_puzzle.csv
Writes:    assets/puzzles/puzzles.csv  (id,fen,moves,rating,themes)
"""
import csv
import os
import random
import sys

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'puzzles', 'puzzles.csv')
PER_BUCKET = 150          # puzzles per 100 rating points
LOW, HIGH = 400, 2600

# Themes worth showing to players (others are dropped).
KEEP = {
    'mateIn1', 'mateIn2', 'mateIn3', 'mate', 'fork', 'pin', 'skewer', 'discoveredAttack',
    'doubleCheck', 'hangingPiece', 'trappedPiece', 'sacrifice', 'deflection', 'attraction',
    'backRankMate', 'smotheredMate', 'promotion', 'endgame', 'opening', 'middlegame',
    'defensiveMove', 'quietMove', 'zugzwang', 'xRayAttack', 'clearance', 'interference',
    'enPassant', 'castling', 'advancedPawn', 'kingsideAttack', 'queensideAttack',
    'exposedKing', 'capturingDefender', 'intermezzo',
}

buckets = {}
with open(SRC, newline='') as f:
    for row in csv.DictReader(f):
        try:
            rating = int(row['Rating'])
            if not (LOW <= rating < HIGH):
                continue
            if int(row['Popularity']) < 85 or int(row['NbPlays']) < 300:
                continue
            if int(row['RatingDeviation']) > 95:
                continue
            moves = row['Moves'].split()
            if len(moves) < 2 or len(moves) > 8:
                continue
        except (KeyError, ValueError):
            continue
        themes = [t for t in row['Themes'].split() if t in KEEP][:4]
        buckets.setdefault(rating // 100, []).append(
            (row['PuzzleId'], row['FEN'], row['Moves'], rating, ' '.join(themes)))

random.seed(42)
chosen = []
for b in sorted(buckets):
    items = buckets[b]
    random.shuffle(items)
    chosen.extend(items[:PER_BUCKET])
chosen.sort(key=lambda p: p[3])

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, 'w', newline='') as f:
    w = csv.writer(f)
    for p in chosen:
        w.writerow(p)
print(len(chosen), 'puzzles ->', os.path.abspath(OUT))
for b in sorted(buckets):
    print(b * 100, min(len(buckets[b]), PER_BUCKET), end=' | ')
print()

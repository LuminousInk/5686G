"""Compare live shoulder.tsv traces from a1476c2 and the revised checkout."""
import argparse
import csv
import math
from pathlib import Path


def trace(path):
    with path.open(encoding="utf-8") as stream:
        rows = list(csv.reader(stream, delimiter="\t"))
    if len(rows) != 3600:
        raise ValueError(f"{path} needs 3600 ticks")
    points = []
    for tick, (i, x, y, z, body, grounded) in enumerate(rows):
        p = float(x), float(y), float(z)
        expected = "i35Pavement" if tick < 107 else "Terrain3D"
        if int(i) != tick or grounded != "1" or body != expected or not all(map(math.isfinite, p)):
            raise ValueError(f"{path} lost ground or unexpected support at {tick}")
        if points and abs(points[-1][1] - p[1]) > .35:
            raise ValueError(f"{path} exceeded stock step at {tick}")
        points.append(p)
    return points


def horizontal(a, b):
    return math.dist(a[::2], b[::2])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original", type=Path)
    parser.add_argument("revised", type=Path)
    args = parser.parse_args()
    before, after = trace(args.original), trace(args.revised)
    if before[:641] != after[:641] or horizontal(before[0], before[640]) < 48:
        raise ValueError("protected 48 m approach changed")
    length = sum(horizontal(a, b) for a, b in zip(after, after[1:]))
    lateral = max(horizontal(a, b) for a, b in zip(before, after))
    rise = after[-1][1] - before[-1][1]
    if length < 265 or lateral > .01 or rise < 1:
        raise ValueError("did not follow the same path to the revised hill")
    print(f"WALK_COMPARE grounded=3600/3600 protected=exact length={length:.4f} "
          f"peak_xz_delta={lateral:.6f} final_rise={rise:.6f}")


if __name__ == "__main__":
    main()

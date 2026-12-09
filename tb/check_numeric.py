import argparse
import csv
import math
from pathlib import Path

ANGLES = (
    (16,),
    (10, 4),
    (3, 1),
    (1, 0.25),
    (0.25, 0.0625)
)

SCALE = 32768
ANGLE_SCALE = 1024


def coefficient(value):
    return max(-32768, min(32767, round(value * SCALE)))


def rotate(x, y, z, angles):

    candidates = [0]

    for angle in angles:
        for sign in (1, -1):
            candidates.append(
                sign * round(angle * ANGLE_SCALE)
            )

    step = min(
        candidates,
        key=lambda a: (abs(z - a), -abs(a))
    )

    if step == 0:
        return x, y, z

    radians = math.radians(step / ANGLE_SCALE)

    c = coefficient(math.cos(radians))
    s = coefficient(math.sin(abs(radians)))

    if step < 0:
        s = -s

    x_new = (x * c - y * s) >> 15
    y_new = (y * c + x * s) >> 15
    z_new = z - step

    return x_new, y_new, z_new


def cordic(theta):

    if not 0 <= theta < 360 or int(theta) != theta:
        raise ValueError("Invalid input angle")

    quadrant, alpha = divmod(theta, 90)

    if quadrant % 2:
        alpha = 90 - alpha

    swapped = alpha > 45

    if swapped:
        alpha = 90 - alpha

    # initialization
    if alpha > 22:
        x = 23170
        y = 23170
        z = (alpha - 45) * ANGLE_SCALE
    else:
        x = 32767
        y = 0
        z = alpha * ANGLE_SCALE

    # rotation stages
    for angles in ANGLES:
        x, y, z = rotate(x, y, z, angles)

    # quadrant correction
    if swapped:
        x, y = y, x

    if quadrant in (1, 2):
        x = -x

    if quadrant in (2, 3):
        y = -y

    x = max(-32768, min(32767, x))
    y = max(-32768, min(32767, y))

    return x, y


def metrics(rows):

    errors = []

    for theta, c, s in rows:

        angle = math.radians(theta)

        errors.append(c / SCALE - math.cos(angle))
        errors.append(s / SCALE - math.sin(angle))

    rmse = math.sqrt(
        sum(e * e for e in errors) / len(errors)
    )

    max_error = max(map(abs, errors))

    return rmse, max_error


def main():

    parser = argparse.ArgumentParser()

    parser.add_argument(
        "--write-vectors",
        type=Path,
        help="write reference csv"
    )

    parser.add_argument(
        "--rtl-csv",
        type=Path,
        help="compare rtl simulation results"
    )

    args = parser.parse_args()

    rows = [
        (theta, *cordic(theta))
        for theta in range(360)
    ]

    if args.write_vectors:

        with args.write_vectors.open("w", newline="") as f:

            writer = csv.writer(f)

            writer.writerow(("theta", "cos", "sin"))
            writer.writerows(rows)

    if args.rtl_csv:

        with args.rtl_csv.open(newline="") as f:

            actual = [
                (
                    int(r["theta"]),
                    int(r["cos"]),
                    int(r["sin"])
                )
                for r in csv.DictReader(f)
            ]

        assert actual == rows, "RTL and reference mismatch"

        print("RTL matches all 360 reference vectors")

    rmse, max_error = metrics(rows)

    print(f"RMSE: {rmse:.8g}")
    print(f"Maximum absolute error: {max_error:.8g}")

    assert rmse <= 4.8e-4, "RMSE exceeds target"
    assert max_error <= 1.5e-3, "Maximum error exceeds target"


if __name__ == "__main__":
    main()
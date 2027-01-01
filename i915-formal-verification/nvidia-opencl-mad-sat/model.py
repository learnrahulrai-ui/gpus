# Explains the numbers from the real chip: only the upper 64 bits of a * b + c are checked, for > 0 and < -1.
# Same 4096 inputs as in the test on the chip, which gave 122 wrong results.
import random

R = random.Random(5)
lo, hi = -2**63, 2**63 - 1
edge = [lo, hi, 0, 1, 3, hi // 2, hi // 3 + 1, -1, lo // 2]


def pick():
    return R.choice(edge) if R.random() < .3 else R.randint(lo, hi) >> R.choice([0, 0, 32, 56])


def right(a, b, c):
    return max(lo, min(hi, a * b + c))


def nvidia(a, b, c):
    s = a * b + c
    upper = s >> 64
    if upper > 0:
        return hi
    if upper < -1:
        return lo
    return (s + 2**63) % 2**64 - 2**63  # the sign of the lower 64 bits is not checked


a, b, c = ([pick() for _ in range(4096)] for _ in range(3))
print('wrong:', sum(nvidia(*t) != right(*t) for t in zip(a, b, c)), 'of 4096')
print('example:', nvidia(-3, 3978567776448916538, 25), 'right:', right(-3, 3978567776448916538, 25))

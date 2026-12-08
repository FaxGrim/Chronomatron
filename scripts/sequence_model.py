"""Authoritative Python reference for the 16-bit Verilog LFSR/permutation.

This algorithm is the shared contract of the FPGA, offline seed solver,
CLI, and test vectors. It is pseudorandom, not cryptographic randomness.
"""

FIXED_SEEDS = (0x1357, 0xBEEF, 0x369D, 0x47AF, 0x59C3, 0x6E21, 0x8B4D, 0xA7F1)
COLOR_NAMES = ("Red", "Blue", "Yellow", "Green", "Purple", "Orange", "Cyan", "Pink")
LEVEL_NAMES = ("Beginner", "Intermediate", "High", "Grand", "Supreme", "Transcendent", "Metaphysic", "Ultrasequencer")
COLOR_TIMES_MS = (1500, 1400, 1300, 1200, 1100, 1000, 800, 600)
INPUT_LIMITS_MS = (30000, 27000, 24000, 21000, 18000, 15000, 12000, 9000)


def lfsr_step(x: int) -> int:
    bit = ((x >> 15) ^ (x >> 13) ^ (x >> 12) ^ (x >> 10)) & 1
    return ((x << 1) & 0xFFFF) | bit


def generate(seed: int, level: int) -> tuple[int, ...]:
    """level is zero-based 0..7; seed is any 16-bit integer."""
    if not 0 <= seed <= 0xFFFF or not 0 <= level <= 7:
        raise ValueError("Seed must be 0..65535 and level must be 0..7")
    x = seed ^ ((0x9E37 * (level + 1)) & 0xFFFF)
    if x == 0:
        x = 1
    # Fisher-Yates shuffle. LFSR outputs are candidates for swaps; a value
    # above the current index is rejected. Only seven swaps are needed.
    result = list(range(8))
    for i in range(7, 0, -1):
        for _ in range(65535):
            j = x & 7
            x = lfsr_step(x)
            if j <= i:
                result[i], result[j] = result[j], result[i]
                break
        else:
            raise AssertionError("LFSR failed to choose a valid swap position")
    return tuple(result)


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description="Chronomatron deterministic seed solver")
    parser.add_argument("seed", type=lambda text: int(text, 0), help="16-bit seed, e.g. 0x1357")
    parser.add_argument("--level", type=int, default=1, choices=range(1, 9))
    args = parser.parse_args()
    seq = generate(args.seed, args.level - 1)
    print(f"Seed {args.seed:04X} - Level {args.level} ({LEVEL_NAMES[args.level-1]})")
    print(" -> ".join(f"SW{color} ({COLOR_NAMES[color]})" for color in seq))

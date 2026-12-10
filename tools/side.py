"""Put a render and a reference frame side by side, scaled to the same size.

    python tools/side.py shot.png out.png frame_0013.jpg [frame_0001.jpg ...]
"""
import subprocess
import sys
import os

FFMPEG = "ffmpeg"
W, H = 768, 432


def main() -> int:
    if len(sys.argv) < 4:
        print(__doc__)
        return 2
    shot, out, refs = sys.argv[1], sys.argv[2], sys.argv[3:]
    if not os.path.exists(shot):
        print("missing shot:", shot)
        return 1
    cmd = [FFMPEG, "-y", "-loglevel", "error", "-i", shot]
    for r in refs:
        cmd += ["-i", r]
    parts = []
    n = 1 + len(refs)
    for i in range(n):
        parts.append(f"[{i}:v]scale={W}:{H}:force_original_aspect_ratio=decrease,"
                     f"pad={W}:{H}:(ow-iw)/2:(oh-ih)/2:color=black[v{i}]")
    stack = "".join(f"[v{i}]" for i in range(n)) + f"hstack=inputs={n}[o]"
    cmd += ["-filter_complex", ";".join(parts + [stack]), "-map", "[o]", out]
    subprocess.run(cmd, check=True)
    print("wrote", out)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

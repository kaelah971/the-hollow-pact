"""Shrink the textures inside a .glb without touching its geometry.

Meshy hands back 2k PBR maps, and three of them make a 7-10 MB model - which is fine on a desktop and
painful in a browser. This rewrites the container: every embedded image is decoded, scaled down, and
re-encoded, then the binary chunk is rebuilt around the new bytes.

  python tools/glb_shrink.py assets/dragon/dragon.glb --max 1024 --quality 86

Geometry, materials and node structure are untouched; only the images change.
"""
import argparse
import io
import json
import os
import struct
import sys

try:
    from PIL import Image
except ImportError:
    sys.exit("Pillow is required: pip install pillow")


def read_glb(path):
    with open(path, "rb") as f:
        data = f.read()
    magic, version, length = struct.unpack_from("<III", data, 0)
    if magic != 0x46546C67:
        sys.exit("not a glb: %s" % path)
    off = 12
    js = None
    bin_chunk = b""
    while off < length:
        clen, ctype = struct.unpack_from("<II", data, off)
        body = data[off + 8: off + 8 + clen]
        if ctype == 0x4E4F534A:
            js = json.loads(body.decode("utf-8"))
        elif ctype == 0x004E4942:
            bin_chunk = body
        off += 8 + clen + ((4 - clen % 4) % 4 if clen % 4 else 0)
    return js, bin_chunk


def write_glb(path, js, bin_chunk):
    jsb = json.dumps(js, separators=(",", ":")).encode("utf-8")
    jsb += b" " * ((4 - len(jsb) % 4) % 4)
    bin_chunk = bin_chunk + b"\x00" * ((4 - len(bin_chunk) % 4) % 4)
    total = 12 + 8 + len(jsb) + (8 + len(bin_chunk) if bin_chunk else 0)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(jsb), 0x4E4F534A))
        f.write(jsb)
        if bin_chunk:
            f.write(struct.pack("<II", len(bin_chunk), 0x004E4942))
            f.write(bin_chunk)


def shrink_image(raw, max_side, quality):
    im = Image.open(io.BytesIO(raw))
    fmt = (im.format or "").upper()
    has_alpha = im.mode in ("RGBA", "LA") or (im.mode == "P" and "transparency" in im.info)
    w, h = im.size
    if max(w, h) <= max_side and len(raw) < 400_000:
        return raw, False
    scale = max_side / float(max(w, h))
    if scale < 1.0:
        im = im.resize((max(1, int(w * scale)), max(1, int(h * scale))), Image.LANCZOS)
    out = io.BytesIO()
    # a normal map must not be JPEG-crushed as hard, but it is still worth the trade
    if has_alpha:
        im.save(out, format="PNG", optimize=True)
    else:
        im.convert("RGB").save(out, format="JPEG", quality=quality, optimize=True, progressive=False)
    new = out.getvalue()
    return (new, True) if len(new) < len(raw) else (raw, False)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("glb")
    ap.add_argument("--max", type=int, default=1024)
    ap.add_argument("--quality", type=int, default=86)
    a = ap.parse_args()

    js, bin_chunk = read_glb(a.glb)
    views = js.get("bufferViews", [])
    images = js.get("images", [])
    before = os.path.getsize(a.glb)
    changed = 0

    # rebuild the binary chunk: every bufferView in order, images swapped for their smaller selves
    new_bin = bytearray()
    new_views = []
    for i, v in enumerate(views):
        start = v.get("byteOffset", 0)
        length = v["byteLength"]
        raw = bin_chunk[start:start + length]
        # is this bufferView an image?
        for img in images:
            if img.get("bufferView") == i:
                raw2, did = shrink_image(raw, a.max, a.quality)
                if did:
                    changed += 1
                    raw = raw2
                    img["mimeType"] = "image/png" if raw2[:4] == b"\x89PNG" else "image/jpeg"
                break
        while len(new_bin) % 4:
            new_bin.append(0)
        nv = dict(v)
        nv["byteOffset"] = len(new_bin)
        nv["byteLength"] = len(raw)
        new_bin.extend(raw)
        new_views.append(nv)

    while len(new_bin) % 4:
        new_bin.append(0)
    js["bufferViews"] = new_views
    if js.get("buffers"):
        js["buffers"][0]["byteLength"] = len(new_bin)

    write_glb(a.glb, js, bytes(new_bin))
    after = os.path.getsize(a.glb)
    print("%s: %d images rewritten, %.1f MB -> %.1f MB (%.0f%% smaller)"
          % (a.glb, changed, before / 1e6, after / 1e6, 100.0 * (1 - after / float(before))))


if __name__ == "__main__":
    main()

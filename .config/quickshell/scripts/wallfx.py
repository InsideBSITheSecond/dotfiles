#!/usr/bin/env -S uv run --quiet --script
# /// script
# requires-python = ">=3.11"
# dependencies = [
#   "rembg>=2.0.60",
#   "onnxruntime",
#   "opencv-python-headless",
#   "numpy",
#   "scipy",
#   "pillow",
# ]
# ///
"""wallfx: the per-wallpaper maps the outline transition reads.

The transition (shaders/wallfx.frag) draws the new wallpaper's subject as a
pen stroke, fills it in, then lets the rest of the image spread outwards from
it. *When* each pixel changes is decided here, once per image, and cached.

The subject is cut out with BiRefNet (rembg's birefnet-general-lite). The map
is an RGB PNG in the image's own space, long side <= 1280 px, no alpha (Qt
premultiplies alpha textures, which would corrupt the numbers):

  R  pen progress of the nearest outline point, 0 at the top of each shape,
     1 where its two pens meet underneath.
  G  arrival order. Inside the subject 0..0.5 (from the outline inwards),
     outside 0.5..1 (from the subject outwards, roughened with noise).
  B  signed distance to the outline, 0.5 on it, +-SD_RANGE map px across 0..1,
     positive outside.

Usage:
  wallfx.py map IMG    print the map's path; exit 1 if IMG has no clear subject
  wallfx.py warm DIR.. build the maps for every image under each DIR

The first run downloads the Python deps (uv) and the model (~200 MB).
"""
import hashlib
import os
import sys
from pathlib import Path

CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "wallfx"
MODEL = "birefnet-general-lite"
MAP_MAX = 1280
SD_RANGE = 12.0
MIN_COVER, MAX_COVER = 0.015, 0.80   # subject's share of the image
MIN_SHAPE = 0.004                    # shapes smaller than this share are dropped
EXTS = {".png", ".jpg", ".jpeg", ".webp", ".bmp", ".gif"}


def progress(value: float, label: str) -> None:
    """For the shell's progress bar: `@progress 0.42 label` on stderr."""
    print(f"@progress {value:.3f} {label}", file=sys.stderr, flush=True)


def cache_key(img: Path) -> str:
    st = img.stat()
    raw = f"{img.resolve()}|{st.st_size}|{int(st.st_mtime)}|v1"
    return hashlib.sha1(raw.encode()).hexdigest()[:20]


def smooth_noise(rng, h, w, cells):
    import cv2
    import numpy as np
    gh, gw = max(2, int(h / cells)), max(2, int(w / cells))
    n = rng.random((gh, gw)).astype(np.float32)
    return cv2.resize(n, (w, h), interpolation=cv2.INTER_CUBIC)


def normalise(v, sel):
    lo, hi = v[sel].min(), v[sel].max()
    out = (v - lo) / max(hi - lo, 1e-6)
    return out


def subject_mask(img_path: Path, size):
    """The subject's mask at `size` (w, h), or None if there is no clear one."""
    import numpy as np
    from PIL import Image
    from rembg import new_session, remove

    src = Image.open(img_path).convert("RGB")
    progress(0.10, "loading the cut-out model")
    session = new_session(MODEL)
    progress(0.20, "cutting out the subject")
    alpha = remove(src, session=session, only_mask=True)
    progress(0.70, "tracing the outline")
    alpha = np.asarray(alpha.resize(size, Image.BILINEAR), np.float32) / 255.0
    mask = alpha > 0.5

    import cv2
    n, labels, stats, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), 8)
    keep = np.zeros_like(mask)
    area = mask.size
    for i in range(1, n):
        if stats[i, cv2.CC_STAT_AREA] >= MIN_SHAPE * area:
            keep |= labels == i
    cover = keep.mean()
    if not (MIN_COVER <= cover <= MAX_COVER):
        return None
    # Fill holes so the pen draws only the silhouette, not every gap.
    holes = cv2.findContours(keep.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)[0]
    filled = np.zeros(keep.shape, np.uint8)
    cv2.drawContours(filled, holes, -1, 1, thickness=cv2.FILLED)
    return filled.astype(bool)


def build_map(img_path: Path, out: Path) -> bool:
    import cv2
    import numpy as np
    from PIL import Image
    from scipy import ndimage

    w0, h0 = Image.open(img_path).size
    k = min(1.0, MAP_MAX / max(w0, h0))
    w, h = max(2, round(w0 * k)), max(2, round(h0 * k))

    mask = subject_mask(img_path, (w, h))
    if mask is None:
        return False

    # The outline, as pen strokes: every shape gets two pens leaving its
    # topmost point in opposite directions and meeting underneath.
    contours = cv2.findContours(mask.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)[0]
    line = np.zeros((h, w), bool)
    pen = np.zeros((h, w), np.float32)
    for c in contours:
        pts = c[:, 0, :]
        if len(pts) < 8:
            continue
        pts = np.roll(pts, -int(np.argmin(pts[:, 1])), axis=0)
        seg = np.linalg.norm(np.diff(pts, axis=0, append=pts[:1]), axis=1)
        s = np.concatenate([[0.0], np.cumsum(seg)[:-1]]) / max(seg.sum(), 1e-6)
        p = 2.0 * np.minimum(s, 1.0 - s)
        line[pts[:, 1], pts[:, 0]] = True
        pen[pts[:, 1], pts[:, 0]] = p
    if not line.any():
        return False

    progress(0.80, "building the timing map")
    _, (iy, ix) = ndimage.distance_transform_edt(~line, return_indices=True)
    r = pen[iy, ix]

    d_out = ndimage.distance_transform_edt(~mask)
    d_in = ndimage.distance_transform_edt(mask)
    sd = (d_out - d_in).astype(np.float32)
    b = np.clip(0.5 + sd / (2.0 * SD_RANGE), 0.0, 1.0)

    rng = np.random.default_rng(int(cache_key(img_path)[:8], 16))
    inside = normalise(d_in + 0.10 * d_in.max() * smooth_noise(rng, h, w, 60), mask)
    outside = normalise(
        np.sqrt(d_out) + 0.18 * np.sqrt(d_out.max()) * smooth_noise(rng, h, w, 90), ~mask
    )
    g = np.where(mask, 0.5 * np.clip(inside, 0, 1), 0.5 + 0.5 * np.clip(outside, 0, 1))

    rgb = np.stack([r, g, b], axis=-1)
    rgb = np.clip(rgb * 255.0 + 0.5, 0, 255).astype(np.uint8)
    progress(0.95, "saving")
    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = out.with_suffix(".tmp.png")
    Image.fromarray(rgb, "RGB").save(tmp, optimize=False, compress_level=1)
    tmp.replace(out)
    return True


def map_for(img: Path) -> Path | None:
    key = cache_key(img)
    out, none = CACHE / f"{key}.png", CACHE / f"{key}.none"
    if out.exists():
        return out
    if none.exists():
        return None
    progress(0.02, "reading the image")
    if build_map(img, out):
        return out
    CACHE.mkdir(parents=True, exist_ok=True)
    none.touch()
    return None


def main(argv):
    if len(argv) == 3 and argv[1] == "map":
        found = map_for(Path(argv[2]).expanduser())
        if found is None:
            return 1
        print(found)
        return 0
    if len(argv) >= 3 and argv[1] == "warm":
        files = []
        for d in argv[2:]:
            d = Path(d).expanduser()
            if d.is_dir():
                files += [f for f in sorted(d.rglob("*")) if f.is_file() and f.suffix.lower() in EXTS]
        # Only the uncached ones count towards the bar; per-stage lines from
        # map_for are dropped (they would make it jump back and forth).
        def cached(f):
            k = cache_key(f)
            return (CACHE / f"{k}.png").exists() or (CACHE / f"{k}.none").exists()
        todo = [f for f in files if not cached(f)]
        global progress
        stage = progress
        progress = lambda *_: None
        for i, f in enumerate(todo):
            stage(i / len(todo), f"caching transitions {i + 1}/{len(todo)}: {f.name}")
            found = map_for(f)
            print(f"{f.name}: {found or 'no clear subject'}", flush=True)
        if todo:
            stage(1.0, f"cached {len(todo)} transitions")
        return 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))

#!/usr/bin/env python3
"""把一張生成的插圖做成白邊貼紙（die-cut sticker）PNG。

用法：
    python -I docs/make_sticker.py <輸入圖> <輸出圖> [選項]

做四件事：
  1. 取得透明背景：輸入本來就透明就直接用；不透明就把色鍵顏色（預設洋紅）去掉，
     邊緣那幾個像素會把混進去的色鍵顏色還原掉，不留色邊。
  2. 裁到主體的外接方框，等比例縮放後置中放進正方形。
  3. 沿主體輪廓往外擴一圈純白的邊（圓頭擴張，凹角補圓，放大幾倍算再縮回來所以邊是平滑的）。
  4. 輸出透明背景的正方形 PNG。貼紙本體含白邊、不含陰影，陰影交給頁面或 App 自己加。

只需要 Pillow 和 numpy。成就貼紙每一張都用同一組預設值跑，白邊寬度才會一致。
"""
from __future__ import annotations

import argparse
import sys

import numpy as np
from PIL import Image

# ───────── 預設參數（命令列可以蓋掉）─────────
OUT_SIZE = 1024        # 輸出邊長（像素）
BORDER = 0.045         # 白邊寬度，佔輸出邊長的比例（約 4%～5%）
MARGIN = 0.03          # 白邊外緣到圖片邊緣的留白，佔輸出邊長的比例
SMOOTH = 0.02          # 白邊凹角補圓的半徑，佔輸出邊長的比例；0 = 不補
SUPERSAMPLE = 2        # 先放大幾倍算輪廓再縮回來（邊緣反鋸齒）
ALPHA_CUT = 0.5        # 透明度高於這個值才算主體（決定輪廓與外接方框）
DESPECKLE = 0.004      # 小於這個半徑（佔輸入邊長比例）的零星碎點不算主體；0 = 不處理
KEY_COLOR = "FF00FF"   # 色鍵顏色（輸入不透明時才用）
KEY_TOL = 0.10         # 色鍵容差：跟色鍵顏色差這麼少以內算背景（0～1）
KEY_SOFT = 0.75        # 色鍵邊緣的漸變寬度（0～1），只作用在輪廓邊上那幾個像素
KEY_BAND = 0.003       # 色鍵邊緣帶的寬度，佔輸入邊長的比例；更裡面一律不透明
KEY_CHOKE = 1.0        # 色鍵去背後輪廓往內收幾個像素（輸入圖的像素）


# ───────── 形態學小工具（只用 numpy）─────────
def _disk_count(mask: np.ndarray, radius: float) -> tuple[np.ndarray, float]:
    """每個像素周圍半徑 radius 的圓裡有幾個 mask 像素（用 FFT 算，邊界會繞回，呼叫端要自己留邊）。"""
    h, w = mask.shape
    k = int(np.ceil(radius))
    yy, xx = np.ogrid[-k:k + 1, -k:k + 1]
    disk = (xx * xx + yy * yy <= radius * radius).astype(np.float64)
    kernel = np.zeros((h, w), np.float64)
    kernel[:2 * k + 1, :2 * k + 1] = disk
    kernel = np.roll(kernel, (-k, -k), (0, 1))
    spec = np.fft.rfft2(mask.astype(np.float64)) * np.fft.rfft2(kernel)
    return np.fft.irfft2(spec, s=(h, w)), float(disk.sum())


def dilate(mask: np.ndarray, radius: float) -> np.ndarray:
    """圓頭擴張。"""
    if radius < 0.5:
        return mask.copy()
    count, _ = _disk_count(mask, radius)
    return count > 0.5


def erode(mask: np.ndarray, radius: float) -> np.ndarray:
    """圓頭收縮。"""
    if radius < 0.5:
        return mask.copy()
    count, area = _disk_count(mask, radius)
    return count > area - 0.5


def pad(arr: np.ndarray, n: int) -> np.ndarray:
    return np.pad(arr, [(n, n), (n, n)] + [(0, 0)] * (arr.ndim - 2))


def fill_holes(mask: np.ndarray) -> np.ndarray:
    """把被主體包住的洞補起來（從四邊往內找得到的才算外面）。"""
    m = pad(mask, 1)
    free = ~m
    h, w = m.shape
    outside = np.zeros_like(m)
    outside[0, :] = outside[-1, :] = outside[:, 0] = outside[:, -1] = True

    def sweep(out: np.ndarray, blocked: np.ndarray, is_free: np.ndarray) -> np.ndarray:
        # 同一列裡連在一起的空白像素算一段；一段裡只要有一格是外面，整段都是外面
        hh, ww = blocked.shape
        run = np.cumsum(blocked, axis=1) + np.arange(hh)[:, None] * (ww + 1)
        ids = run[is_free]
        hit = np.bincount(ids, weights=out[is_free], minlength=hh * (ww + 1) + 1) > 0
        new = out.copy()
        new[is_free] = hit[ids]
        return new

    for _ in range(256):
        before = int(outside.sum())
        outside = sweep(outside, m, free)
        outside = sweep(outside.T, m.T, free.T).T
        if int(outside.sum()) == before:
            break
    return (m | (free & ~outside))[1:-1, 1:-1]


# ───────── 第一步：透明背景 ─────────
def parse_hex(text: str) -> np.ndarray:
    text = text.strip().lstrip("#")
    if len(text) != 6:
        raise argparse.ArgumentTypeError("顏色要寫成 6 碼十六進位，例如 FF00FF")
    return np.array([int(text[i:i + 2], 16) for i in (0, 2, 4)], np.float64) / 255.0


def border_ring(arr: np.ndarray, n: int = 4) -> np.ndarray:
    """圖片最外面一圈像素。"""
    return np.concatenate([arr[:n].reshape(-1, arr.shape[-1]), arr[-n:].reshape(-1, arr.shape[-1]),
                           arr[:, :n].reshape(-1, arr.shape[-1]), arr[:, -n:].reshape(-1, arr.shape[-1])])


def key_distance(rgb: np.ndarray, key: np.ndarray) -> np.ndarray:
    """每個像素最少要有多少比例「不是色鍵顏色」才混得出來（0 = 就是色鍵色，1 = 完全無關）。"""
    # 分母墊到 0.5：色鍵某一色接近 0 或 1 時，背景的一點雜訊才不會被放大成「不是背景」
    up = (rgb - key) / np.maximum(1.0 - key, 0.5)
    down = (key - rgb) / np.maximum(key, 0.5)
    return np.clip(np.where(rgb >= key, up, down).max(axis=2), 0.0, 1.0)


def chroma_key(rgb: np.ndarray, key: np.ndarray, tol: float, soft: float,
               band: float, choke: float) -> tuple[np.ndarray, np.ndarray]:
    """去掉色鍵背景。回傳（還原過邊緣顏色的 rgb, alpha）。"""
    # 模型畫出來的「純色」多半不是剛好那個色碼，用最外圈的中位數校正
    ring = np.median(border_ring(rgb), axis=0)
    if key_distance(ring[None, None, :], key)[0, 0] < 0.35:
        key = ring
    raw = key_distance(rgb, key)
    hard = raw > tol
    if choke >= 0.5:
        hard = erode(pad(hard, int(choke) + 2), choke)[int(choke) + 2:-(int(choke) + 2), int(choke) + 2:-(int(choke) + 2)]
    # 邊緣帶以內一律不透明：主體裡偏粉、偏紫的顏色不會被挖成半透明
    n = int(np.ceil(band)) + 2
    interior = erode(pad(hard, n), band)[n:-n, n:-n]
    soft_alpha = np.clip((raw - tol) / max(soft, 1e-6), 0.0, 1.0)
    alpha = np.where(interior, 1.0, soft_alpha) * hard
    # 邊緣半透明的像素：把混進去的色鍵顏色扣掉（不扣會留一圈色邊）
    part = (alpha > 0) & (alpha < 1)
    a = alpha[part][:, None]
    out = rgb.copy()
    out[part] = np.clip((rgb[part] - (1.0 - a) * key) / a, 0.0, 1.0)
    return out, alpha


def load_transparent(path: str, bg: str, key: np.ndarray, tol: float, soft: float,
                     band_frac: float, choke: float) -> tuple[np.ndarray, np.ndarray, str]:
    img = Image.open(path).convert("RGBA")
    data = np.asarray(img, np.float64) / 255.0
    rgb, alpha = data[..., :3].copy(), data[..., 3].copy()
    if bg == "auto":
        bg = "alpha" if border_ring(alpha[..., None]).mean() < 0.5 else "key"
    if bg == "key":
        rgb, alpha = chroma_key(rgb, key, tol, soft, band_frac * max(alpha.shape), choke)
    return rgb, alpha, bg


# ───────── 第二到四步：裁切、白邊、輸出 ─────────
def to_image(rgb: np.ndarray, alpha: np.ndarray) -> Image.Image:
    data = np.dstack([rgb, alpha[..., None]])
    return Image.fromarray(np.round(np.clip(data, 0, 1) * 255).astype(np.uint8), "RGBA")


def resize_rgba(img: Image.Image, size: tuple[int, int], method: int) -> Image.Image:
    """先乘上透明度再縮放，邊緣才不會帶出透明區的雜色。"""
    return img.convert("RGBa").resize(size, method).convert("RGBA")


def make_sticker(rgb: np.ndarray, alpha: np.ndarray, *, size: int, border: float, margin: float,
                 smooth: float, supersample: int, alpha_cut: float, despeckle: float) -> Image.Image:
    # 主體 = 夠不透明、而且不是零星碎點的像素
    solid = alpha > alpha_cut
    r = despeckle * max(alpha.shape)
    if r >= 0.5:
        n = int(np.ceil(r)) + 4
        core = erode(pad(solid, n), r)
        solid = solid & dilate(core, r + 2)[n:-n, n:-n]
        alpha = alpha * dilate(pad(solid, n), 3)[n:-n, n:-n]
    if not solid.any():
        raise SystemExit("找不到主體：整張圖都是透明或背景色")
    ys, xs = np.where(solid)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    crop = to_image(rgb[y0:y1, x0:x1], alpha[y0:y1, x0:x1])

    big = size * supersample                       # 放大後的畫布邊長
    b, m, s = border * big, margin * big, smooth * big
    inner = big - 2 * (b + m)                      # 主體能用的方框邊長
    if inner <= 8:
        raise SystemExit("白邊加留白太大，主體沒地方放")
    scale = inner / max(crop.size)
    tw, th = max(1, round(crop.size[0] * scale)), max(1, round(crop.size[1] * scale))
    art = resize_rgba(crop, (tw, th), Image.LANCZOS)

    extra = int(np.ceil(b + s)) + 8                # 算輪廓時四周多留的邊，算完裁掉
    work = big + 2 * extra
    canvas = Image.new("RGBA", (work, work), (0, 0, 0, 0))
    canvas.paste(art, ((work - tw) // 2, (work - th) // 2))
    data = np.asarray(canvas, np.float64) / 255.0
    art_rgb, art_a = data[..., :3], data[..., 3]

    # 白邊 = 補完洞的主體輪廓往外擴 b；多擴 s 再收回 s，凹角就會變圓
    shape = fill_holes(art_a > alpha_cut)
    sticker = fill_holes(erode(dilate(shape, b + s), s)).astype(np.float64)

    # 圖案底下墊純白；貼紙輪廓以外全部透明
    out_rgb = art_rgb * art_a[..., None] + (1.0 - art_a[..., None])
    full = to_image(out_rgb, sticker).crop((extra, extra, extra + big, extra + big))
    return resize_rgba(full, (size, size), Image.BOX)


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description="把插圖做成白邊貼紙 PNG（透明背景、正方形）")
    p.add_argument("src", help="輸入圖（透明背景 PNG，或純色色鍵背景）")
    p.add_argument("dst", help="輸出 PNG")
    p.add_argument("--size", type=int, default=OUT_SIZE, help=f"輸出邊長，預設 {OUT_SIZE}")
    p.add_argument("--border", type=float, default=BORDER, help=f"白邊寬度佔邊長比例，預設 {BORDER}")
    p.add_argument("--margin", type=float, default=MARGIN, help=f"白邊外的留白佔邊長比例，預設 {MARGIN}")
    p.add_argument("--smooth", type=float, default=SMOOTH, help=f"凹角補圓半徑佔邊長比例，預設 {SMOOTH}")
    p.add_argument("--supersample", type=int, default=SUPERSAMPLE, help=f"放大幾倍算輪廓，預設 {SUPERSAMPLE}")
    p.add_argument("--alpha-cut", type=float, default=ALPHA_CUT, help=f"主體的透明度門檻，預設 {ALPHA_CUT}")
    p.add_argument("--despeckle", type=float, default=DESPECKLE, help=f"去掉多小的碎點（佔邊長比例），預設 {DESPECKLE}")
    p.add_argument("--bg", choices=["auto", "alpha", "key"], default="auto",
                   help="背景怎麼來：auto 自動判斷、alpha 輸入已透明、key 去色鍵")
    p.add_argument("--key", type=parse_hex, default=parse_hex(KEY_COLOR), help=f"色鍵顏色，預設 {KEY_COLOR}")
    p.add_argument("--key-tol", type=float, default=KEY_TOL, help=f"色鍵容差，預設 {KEY_TOL}")
    p.add_argument("--key-soft", type=float, default=KEY_SOFT, help=f"色鍵邊緣漸變寬度，預設 {KEY_SOFT}")
    p.add_argument("--key-band", type=float, default=KEY_BAND, help=f"色鍵邊緣帶寬度佔邊長比例，預設 {KEY_BAND}")
    p.add_argument("--key-choke", type=float, default=KEY_CHOKE, help=f"去色鍵後輪廓內收幾個像素，預設 {KEY_CHOKE}")
    args = p.parse_args(argv)

    rgb, alpha, used = load_transparent(args.src, args.bg, args.key, args.key_tol, args.key_soft,
                                        args.key_band, args.key_choke)
    out = make_sticker(rgb, alpha, size=args.size, border=args.border, margin=args.margin,
                       smooth=args.smooth, supersample=max(1, args.supersample),
                       alpha_cut=args.alpha_cut, despeckle=args.despeckle)
    out.save(args.dst, "PNG", optimize=True)
    # 只印英數：這台的終端機編碼不一定印得出中文路徑
    print(f"ok bg={used} size={args.size} border={args.border} margin={args.margin} smooth={args.smooth}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

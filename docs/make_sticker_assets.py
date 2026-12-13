#!/usr/bin/env python3
"""把成就貼紙縮成 App 用的大小，放進 App/Assets.xcassets/Stickers/<代號>.imageset。

用法（在 repo 根目錄跑）：
    python -I docs/make_sticker_assets.py [邊長像素]

- 貼紙在 .uiux/成就貼紙/<代號>.png（1024px、透明、含白邊，make_sticker.py 做的），不改原檔；<代號>-v1.png 是舊版，不用。
- 預設縮成 640px（詳情頁大貼紙最大 260pt，以 3x 算約 780px，640 看起來夠清楚）；
  16 張加起來超過 4 MB 就依序改 512、480px 再做一次。
- Stickers 資料夾 provides-namespace，App 裡用 Image("Stickers/save1") 取圖。
- 代號跟 Core/Sources/CalendarCore/Achievements.swift 的 16 個成就一樣，少一張就停下來報錯。
"""
from __future__ import annotations

import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, ".uiux", "成就貼紙")
DST = os.path.join(ROOT, "App", "Assets.xcassets", "Stickers")
LIMIT = 4 * 1024 * 1024
IDS = ["save1", "save10", "save50", "save100", "pin", "shortName", "countdown1", "countdown3",
       "mode", "weather", "order", "category", "keyword", "days7", "days30", "days100"]


def write_json(path: str, data: dict) -> None:
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(data, ensure_ascii=False, indent=2) + "\n")


def build(size: int) -> int:
    os.makedirs(DST, exist_ok=True)
    write_json(
        os.path.join(DST, "Contents.json"),
        {"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": True}},
    )
    total = 0
    for code in IDS:
        folder = os.path.join(DST, f"{code}.imageset")
        os.makedirs(folder, exist_ok=True)
        image = Image.open(os.path.join(SRC, f"{code}.png")).convert("RGBA")
        image = image.resize((size, size), Image.LANCZOS)
        out = os.path.join(folder, f"{code}.png")
        image.save(out, format="PNG", optimize=True)
        write_json(
            os.path.join(folder, "Contents.json"),
            {"images": [{"filename": f"{code}.png", "idiom": "universal"}], "info": {"author": "xcode", "version": 1}},
        )
        total += os.path.getsize(out)
    return total


def main() -> None:
    first = int(sys.argv[1]) if len(sys.argv) > 1 else 640
    missing = [c for c in IDS if not os.path.exists(os.path.join(SRC, f"{c}.png"))]
    if missing:
        sys.exit(f"[make_sticker_assets] 少了這幾張：{missing}")
    for size in [s for s in (first, 512, 480) if s <= first]:
        total = build(size)
        if total <= LIMIT:
            break
        print(f"[make_sticker_assets] {size}px 共 {total / 1048576:.2f} MB，超過 4 MB，再縮一級")
    print(f"[make_sticker_assets] {len(IDS)} 張、{size}px、共 {total / 1048576:.2f} MB")


if __name__ == "__main__":
    main()

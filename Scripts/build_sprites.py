#!/usr/bin/env python3
"""Build packed hand-painted baby-mochi RGBA sprite atlases for DockMeo v2."""

from __future__ import annotations

import argparse
import json
import os
import sys
from collections import deque
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image

CELL_SIZE = 256
GRID_COLS = 8
GRID_ROWS = 3
BASELINE_Y = 236
CENTER_X = 128
LOGICAL_CANVAS = 128.0

BREED_CONFIG: Dict[str, dict] = {
    "calico": {"ink_hex": "#3E2723", "display_name": "Tam Thể Mochi"},
    "ginger": {"ink_hex": "#4D2B16", "display_name": "Mèo Cam Béo"},
    "tuxedo": {"ink_hex": "#20212B", "display_name": "Tuxedo Đen Trắng"},
    "scottishFold": {"ink_hex": "#282D3A", "display_name": "Xám Tai Cụp"},
}

SHEET_FRAMES: Dict[str, List[str]] = {
    "a": [
        "sleep_curled_0",
        "sleep_curled_1",
        "sleep_loaf_0",
        "sleep_belly_0",
        "sleep_tap1_ear_twitch",
        "sleep_tap2_paw_over_nose",
        "wake_yawn_arch_stretch",
        "wake_push_up_to_sit",
    ],
    "b": [
        "sit_idle_0",
        "sit_blink_1",
        "sit_look_side",
        "petted_happy_meow",
        "sit_to_groom_raise",
        "groom_lick_paw",
        "groom_wipe_cheek",
        "sit_to_lie_down",
    ],
    "c": [
        "walk_0",
        "walk_1",
        "walk_2",
        "walk_3",
        "crouch_anticipate",
        "jump_launch",
        "jump_apex_happy",
        "jump_land_squish",
    ],
}

# Relative height targets in 256x256 pixels keeping baby-mochi head mass consistent.
POSE_SCALE_GROUP: Dict[str, Tuple[str, float, float]] = {
    # (group, max_height_px, max_width_px)
    "sleep_curled_0": ("sleep", 122.0, 178.0),
    "sleep_curled_1": ("sleep", 126.0, 180.0),
    "sleep_loaf_0": ("sleep", 122.0, 178.0),
    "sleep_belly_0": ("sleep", 162.0, 208.0),
    "sleep_tap1_ear_twitch": ("sleep", 128.0, 182.0),
    "sleep_tap2_paw_over_nose": ("sleep", 124.0, 182.0),
    "wake_yawn_arch_stretch": ("stretch", 158.0, 206.0),
    "wake_push_up_to_sit": ("sit", 162.0, 186.0),
    "sit_idle_0": ("sit", 168.0, 176.0),
    "sit_blink_1": ("sit", 168.0, 176.0),
    "sit_look_side": ("sit", 170.0, 178.0),
    "petted_happy_meow": ("sit", 170.0, 180.0),
    "sit_to_groom_raise": ("sit", 168.0, 176.0),
    "groom_lick_paw": ("sit", 168.0, 176.0),
    "groom_wipe_cheek": ("sit", 168.0, 176.0),
    "sit_to_lie_down": ("mid", 142.0, 186.0),
    "walk_0": ("walk", 160.0, 198.0),
    "walk_1": ("walk", 160.0, 198.0),
    "walk_2": ("walk", 160.0, 198.0),
    "walk_3": ("walk", 160.0, 198.0),
    "crouch_anticipate": ("crouch", 146.0, 202.0),
    "jump_launch": ("air", 178.0, 206.0),
    "jump_apex_happy": ("air", 162.0, 212.0),
    "jump_land_squish": ("crouch", 146.0, 202.0),
}

# Airborne poses lift slightly above baseline inside the cell only for visual framing in manifest;
# strictly 0 pixels below BASELINE_Y for ALL frames.
FRAME_BASELINE_OFFSET: Dict[str, int] = {
    "jump_apex_happy": 0,
    "jump_launch": 0,
}


def hex_to_rgb(hex_color: str) -> Tuple[int, int, int]:
    h = hex_color.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def dilate_3x3(mask: np.ndarray) -> np.ndarray:
    padded = np.pad(mask, 1, mode="constant", constant_values=False)
    out = np.zeros_like(mask, dtype=bool)
    for dy in range(3):
        for dx in range(3):
            out |= padded[dy : dy + mask.shape[0], dx : dx + mask.shape[1]]
    return out


def erode_3x3(mask: np.ndarray) -> np.ndarray:
    padded = np.pad(mask, 1, mode="constant", constant_values=True)
    out = np.ones_like(mask, dtype=bool)
    for dy in range(3):
        for dx in range(3):
            out &= padded[dy : dy + mask.shape[0], dx : dx + mask.shape[1]]
    return out


def close_3x3(mask: np.ndarray) -> np.ndarray:
    return erode_3x3(dilate_3x3(mask))


def dilate_4(mask: np.ndarray) -> np.ndarray:
    padded = np.pad(mask, 1, mode="constant", constant_values=False)
    h, w = mask.shape
    return (
        padded[1 : 1 + h, 1 : 1 + w]
        | padded[0:h, 1 : 1 + w]
        | padded[2 : 2 + h, 1 : 1 + w]
        | padded[1 : 1 + h, 0:w]
        | padded[1 : 1 + h, 2 : 2 + w]
    )


def connected_components(mask: np.ndarray) -> Tuple[np.ndarray, int, List[dict]]:
    """Fast 8-neighbor connected components via numpy/deque over bounding boxes."""
    h, w = mask.shape
    labels = np.zeros((h, w), dtype=np.int32)
    comps: List[dict] = []
    label_id = 0

    ys, xs = np.nonzero(mask)
    if len(ys) == 0:
        return labels, 0, comps

    # Use a 4-neighbor scan on active mask bytes for speed.
    mask_u8 = mask.astype(np.uint8)
    for idx in range(len(ys)):
        sy = int(ys[idx])
        sx = int(xs[idx])
        if labels[sy, sx] != 0:
            continue
        label_id += 1
        q = deque([(sy, sx)])
        labels[sy, sx] = label_id
        count = 0
        sum_x = 0.0
        sum_y = 0.0
        min_x = max_x = sx
        min_y = max_y = sy
        while q:
            cy, cx = q.popleft()
            count += 1
            sum_x += cx
            sum_y += cy
            if cx < min_x:
                min_x = cx
            if cx > max_x:
                max_x = cx
            if cy < min_y:
                min_y = cy
            if cy > max_y:
                max_y = cy
            y0 = max(0, cy - 1)
            y1 = min(h - 1, cy + 1)
            x0 = max(0, cx - 1)
            x1 = min(w - 1, cx + 1)
            for ny in range(y0, y1 + 1):
                for nx in range(x0, x1 + 1):
                    if mask_u8[ny, nx] and labels[ny, nx] == 0:
                        labels[ny, nx] = label_id
                        q.append((ny, nx))
        comps.append(
            {
                "id": label_id,
                "count": count,
                "cx": sum_x / count,
                "cy": sum_y / count,
                "bbox": (min_x, min_y, max_x + 1, max_y + 1),
            }
        )
    return labels, label_id, comps


def extract_8_cells(sheet_rgb: np.ndarray, sheet_path: Path) -> List[np.ndarray]:
    """Component-aware 4x2 grid extraction preserving ears/tails across midpoint lines."""
    h, w, _ = sheet_rgb.shape
    f = sheet_rgb.astype(np.float32)
    luma = 0.299 * f[:, :, 0] + 0.587 * f[:, :, 1] + 0.114 * f[:, :, 2]
    chroma = f.max(axis=2) - f.min(axis=2)
    # Content pixels are clearly distinct from pure #FFFFFF white background.
    content_mask = (luma < 245.0) | (chroma > 14.0)

    # Dilate slightly when finding connected components so tiny whisker/tuft specks bind to nearest cat.
    # Run connected components at 2x downscale if sheet is huge for fast clustering, then map cleanly.
    scale_ds = 2 if max(h, w) > 900 else 1
    if scale_ds > 1:
        small = content_mask[::scale_ds, ::scale_ds]
        # OR-pool so thin lines survive downscale.
        sh = (h // scale_ds) * scale_ds
        sw = (w // scale_ds) * scale_ds
        small = content_mask[:sh, :sw].reshape(h // scale_ds, scale_ds, w // scale_ds, scale_ds).any(axis=(1, 3))
        grouped = dilate_3x3(small)
        labels_s, _, comps_s = connected_components(grouped)
        min_area = max(35, (small.shape[0] * small.shape[1]) // 4000)
        big_comps = [c for c in comps_s if c["count"] >= min_area]
        # Compute cell centers from actual content mass or expected 4x2 grid.
        if len(big_comps) < 8:
            raise RuntimeError(
                f"Expected >= 8 major kitten components in {sheet_path}, found {len(big_comps)}"
            )
        # Cluster by nearest 4x2 cell center using median y split + 4 sorted x positions per row.
        row_split_s = small.shape[0] * 0.5
        # Refine row split using the largest gap among the 8 largest component centroids.
        top8 = sorted(big_comps, key=lambda c: c["count"], reverse=True)[:8]
        ys_sorted = sorted(c["cy"] for c in top8)
        row_split_s = (ys_sorted[3] + ys_sorted[4]) * 0.5

        cell_boxes: List[List[dict]] = [[] for _ in range(8)]
        # Build 8 seed centroids from the 8 largest components sorted row-major.
        top_row = sorted([c for c in top8 if c["cy"] < row_split_s], key=lambda c: c["cx"])
        bot_row = sorted([c for c in top8 if c["cy"] >= row_split_s], key=lambda c: c["cx"])
        if len(top_row) != 4 or len(bot_row) != 4:
            # Fallback to uniform 4x2 grid seeds.
            seeds = []
            for r in range(2):
                for c in range(4):
                    seeds.append((small.shape[1] * (c + 0.5) / 4.0, small.shape[0] * (r + 0.5) / 2.0))
        else:
            seeds = [(c["cx"], c["cy"]) for c in (top_row + bot_row)]

        for comp in big_comps:
            best_idx = min(
                range(8),
                key=lambda i: (comp["cx"] - seeds[i][0]) ** 2 + ((comp["cy"] - seeds[i][1]) * 1.35) ** 2,
            )
            cell_boxes[best_idx].append(comp)

        # Also assign smaller nearby components (e.g. disconnected tuft pixels) to nearest seed.
        tiny_comps = [c for c in comps_s if 4 <= c["count"] < min_area]
        for comp in tiny_comps:
            best_idx = min(
                range(8),
                key=lambda i: (comp["cx"] - seeds[i][0]) ** 2 + ((comp["cy"] - seeds[i][1]) * 1.35) ** 2,
            )
            # Only attach if close to the cell's main bounding box to ignore stray border specks.
            dist_to_seed = ((comp["cx"] - seeds[best_idx][0]) ** 2 + (comp["cy"] - seeds[best_idx][1]) ** 2) ** 0.5
            if dist_to_seed < small.shape[1] * 0.14:
                cell_boxes[best_idx].append(comp)

        cells: List[np.ndarray] = []
        for idx in range(8):
            group = cell_boxes[idx]
            if not group:
                raise RuntimeError(f"Cell {idx} empty in {sheet_path}")
            allowed_ids = {g["id"] for g in group}
            min_x = max(0, min(g["bbox"][0] for g in group) * scale_ds - 6)
            min_y = max(0, min(g["bbox"][1] for g in group) * scale_ds - 6)
            max_x = min(w, max(g["bbox"][2] for g in group) * scale_ds + 6)
            max_y = min(h, max(g["bbox"][3] for g in group) * scale_ds + 6)

            crop = sheet_rgb[min_y:max_y, min_x:max_x].copy()
            # Blank out any pixels belonging to neighboring component IDs that entered the bbox rectangle.
            sub_labels = labels_s[
                min_y // scale_ds : min(labels_s.shape[0], (max_y + scale_ds - 1) // scale_ds),
                min_x // scale_ds : min(labels_s.shape[1], (max_x + scale_ds - 1) // scale_ds),
            ]
            other_mask_s = (sub_labels > 0) & (~np.isin(sub_labels, list(allowed_ids)))
            if other_mask_s.any():
                other_full = np.repeat(np.repeat(other_mask_s, scale_ds, axis=0), scale_ds, axis=1)
                oh = min(crop.shape[0], other_full.shape[0])
                ow = min(crop.shape[1], other_full.shape[1])
                crop[:oh, :ow][other_full[:oh, :ow]] = 255

            # Pad with 4 px pure white border (Amy P1).
            padded = np.full((crop.shape[0] + 8, crop.shape[1] + 8, 3), 255, dtype=np.uint8)
            padded[4 : 4 + crop.shape[0], 4 : 4 + crop.shape[1]] = crop
            cells.append(padded)
        return cells

    raise RuntimeError(f"Unexpected small sheet dimensions ({w}x{h}) for {sheet_path}")


def flood_exterior(passable: np.ndarray) -> np.ndarray:
    """Iterative numpy 4-neighbor flood-fill from image borders."""
    h, w = passable.shape
    ext = np.zeros((h, w), dtype=bool)
    ext[0, :] = passable[0, :]
    ext[-1, :] = passable[-1, :]
    ext[:, 0] = passable[:, 0]
    ext[:, -1] = passable[:, -1]

    while True:
        grown = dilate_4(ext) & passable
        if not np.any(grown & ~ext):
            break
        ext = grown
    return ext


def remove_background_and_decontaminate(
    cell_rgb: np.ndarray, ink_rgb: Tuple[int, int, int]
) -> Tuple[np.ndarray, int]:
    """Seal 1px ink gaps with 3x3 closing, corner BFS flood-fill, hole check, and matte decontamination."""
    h, w, _ = cell_rgb.shape
    f = cell_rgb.astype(np.float32)
    luma = 0.299 * f[:, :, 0] + 0.587 * f[:, :, 1] + 0.114 * f[:, :, 2]
    chroma = f.max(axis=2) - f.min(axis=2)

    # Dark ink barrier sealed by 3x3 morphological closing to close 1px AA hairline gaps.
    ink_barrier = luma < 148.0
    sealed_barrier = close_3x3(ink_barrier)

    # Pure/near-white background pixels passable by exterior flood fill.
    near_white = (luma > 234.0) & (chroma < 26.0)
    passable_bg = near_white & (~sealed_barrier)

    exterior = flood_exterior(passable_bg)

    # Any pixel inside the silhouette (not reached by exterior BFS) is solid opacity=255.
    interior_mask = ~exterior
    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = cell_rgb
    rgba[:, :, 3] = np.where(interior_mask, 255, 0).astype(np.uint8)

    # Verify zero unexpected transparent holes inside the silhouette body.
    filled_holes = 0
    zero_alpha = rgba[:, :, 3] == 0
    bg_reachable = flood_exterior(zero_alpha)
    hole_mask = zero_alpha & (~bg_reachable)
    if hole_mask.any():
        filled_holes = int(hole_mask.sum())
        rgba[hole_mask, 3] = 255

    # Outer 2-3 px semi-transparent boundary ring matte decontamination toward breed outline ink.
    ink_vec = np.array(ink_rgb, dtype=np.float32)
    white_vec = np.array([255.0, 255.0, 255.0], dtype=np.float32)
    bg_to_ink = ink_vec - white_vec
    bg_to_ink_norm2 = float(np.dot(bg_to_ink, bg_to_ink)) + 1e-6

    ext_d1 = dilate_3x3(exterior)
    ext_d2 = dilate_3x3(ext_d1)
    ext_d3 = dilate_3x3(ext_d2)
    ring1 = ext_d1 & interior_mask
    ring2 = ext_d2 & (~ext_d1) & interior_mask
    ring3 = ext_d3 & (~ext_d2) & interior_mask
    ring = ring1 | ring2 | ring3

    # Detect white-blended anti-aliased edge pixels in ring1/ring2/ring3 and cleanly un-matte them.
    rgb_f = rgba[:, :, :3].astype(np.float32)
    ring_luma = 0.299 * rgb_f[:, :, 0] + 0.587 * rgb_f[:, :, 1] + 0.114 * rgb_f[:, :, 2]

    # On outermost ring1: any bright pixel blended with white gets fractional alpha + ink RGB.
    aa_r1 = ring1 & (ring_luma > 105.0)
    if aa_r1.any():
        px = rgb_f[aa_r1]
        # Project pixel along white -> breed_ink vector to estimate true coverage alpha.
        proj = np.clip(np.sum((px - white_vec) * bg_to_ink, axis=1) / bg_to_ink_norm2, 0.0, 1.0)
        # Keep crisp edges by clearing ultra-faint white dust below 0.12.
        alpha_f = np.where(proj < 0.14, 0.0, np.clip(proj * 1.15, 0.0, 1.0))
        # Decontaminate RGB toward breed outline ink smoothly.
        clean_rgb = np.clip(ink_vec * 0.88 + np.clip((px - white_vec * (1.0 - alpha_f[:, None])) / np.maximum(alpha_f[:, None], 0.15), 0.0, 255.0) * 0.12, 0.0, 255.0)
        rgba[aa_r1, 0] = clean_rgb[:, 0].astype(np.uint8)
        rgba[aa_r1, 1] = clean_rgb[:, 1].astype(np.uint8)
        rgba[aa_r1, 2] = clean_rgb[:, 2].astype(np.uint8)
        rgba[aa_r1, 3] = np.round(alpha_f * 255.0).astype(np.uint8)

    # On ring1 darker pixels that are still somewhat lightened by white AA: snap RGB gently toward ink.
    aa_r1_dark = ring1 & (ring_luma <= 105.0)
    if aa_r1_dark.any():
        px = rgb_f[aa_r1_dark]
        blended = px * 0.45 + ink_vec * 0.55
        rgba[aa_r1_dark, 0] = np.clip(blended[:, 0], 0, 255).astype(np.uint8)
        rgba[aa_r1_dark, 1] = np.clip(blended[:, 1], 0, 255).astype(np.uint8)
        rgba[aa_r1_dark, 2] = np.clip(blended[:, 2], 0, 255).astype(np.uint8)

    # On ring2/ring3: only suppress white-bleed halo pixels right on the ink edge (never touch bright fur safely behind dark ink!).
    aa_r2 = ring2 & (ring_luma > 135.0) & (chroma < 32.0)
    if aa_r2.any():
        # Only touch if directly adjacent to semi-transparent or empty pixel.
        near_empty = dilate_3x3(rgba[:, :, 3] < 200)
        target = aa_r2 & near_empty
        if target.any():
            px = rgb_f[target]
            blended = px * 0.28 + ink_vec * 0.72
            rgba[target, 0] = np.clip(blended[:, 0], 0, 255).astype(np.uint8)
            rgba[target, 1] = np.clip(blended[:, 1], 0, 255).astype(np.uint8)
            rgba[target, 2] = np.clip(blended[:, 2], 0, 255).astype(np.uint8)
            rgba[target, 3] = 220

    # Also ensure ring3 high-luma fringe immediately exposed to transparent is decontaminated.
    aa_r3 = ring3 & (ring_luma > 175.0) & (chroma < 24.0) & dilate_3x3(rgba[:, :, 3] < 180)
    if aa_r3.any():
        rgba[aa_r3, 0] = ink_rgb[0]
        rgba[aa_r3, 1] = ink_rgb[1]
        rgba[aa_r3, 2] = ink_rgb[2]

    # Final pass: discard stray 1-2 px disconnected debris outside the main kitten silhouette.
    alpha_mask = rgba[:, :, 3] > 0
    labels, _, comps = connected_components(alpha_mask)
    if len(comps) > 1:
        main_comp = max(comps, key=lambda c: c["count"])
        keep_ids = {c["id"] for c in comps if c["count"] >= max(24, int(main_comp["count"] * 0.015))}
        drop_mask = (labels > 0) & (~np.isin(labels, list(keep_ids)))
        rgba[drop_mask] = 0

    return rgba, filled_holes


def normalize_frame(
    rgba: np.ndarray,
    frame_name: str,
    ink_rgb: Tuple[int, int, int],
) -> np.ndarray:
    """Proportionally scale into 256x256 with locked BASELINE_Y and CENTER_X (0 px below BASELINE_Y)."""
    alpha = rgba[:, :, 3]
    ys, xs = np.nonzero(alpha > 20)
    if len(ys) == 0:
        raise RuntimeError(f"Frame {frame_name} is empty after background removal!")

    min_x, max_x = int(xs.min()), int(xs.max()) + 1
    min_y, max_y = int(ys.min()), int(ys.max()) + 1
    cropped = rgba[min_y:max_y, min_x:max_x]
    cw = max_x - min_x
    ch = max_y - min_y

    _, target_h, target_w = POSE_SCALE_GROUP[frame_name]
    scale = min(target_h / max(1.0, ch), target_w / max(1.0, cw))
    new_w = max(8, int(round(cw * scale)))
    new_h = max(8, int(round(ch * scale)))

    # Premultiplied-safe resize using PIL RGBA after ensuring transparent pixels carry ink RGB (no white bleed during resampling!).
    clean_pre = cropped.copy()
    zero_a = clean_pre[:, :, 3] == 0
    clean_pre[zero_a, 0] = ink_rgb[0]
    clean_pre[zero_a, 1] = ink_rgb[1]
    clean_pre[zero_a, 2] = ink_rgb[2]

    resized = np.array(
        Image.fromarray(clean_pre, mode="RGBA").resize((new_w, new_h), Image.Resampling.LANCZOS),
        dtype=np.uint8,
    )

    # Suppress ultra-faint Lanczos ringing noise (alpha <= 12) and ensure crisp edge RGB.
    r_alpha = resized[:, :, 3]
    faint = r_alpha <= 14
    resized[faint] = 0

    # Clamp outer semi-transparent ring after resampling so zero white halo re-appears on dark bg.
    semi = (resized[:, :, 3] > 0) & (resized[:, :, 3] < 248)
    if semi.any():
        px = resized[semi, :3].astype(np.float32)
        luma = 0.299 * px[:, 0] + 0.587 * px[:, 1] + 0.114 * px[:, 2]
        bright = luma > 115.0
        if bright.any():
            ink_vec = np.array(ink_rgb, dtype=np.float32)
            t = np.clip((luma[bright] - 115.0) / 95.0, 0.0, 1.0)[:, None]
            px[bright] = px[bright] * (1.0 - t * 0.92) + ink_vec * (t * 0.92)
            resized[semi, :3] = np.clip(px, 0, 255).astype(np.uint8)

    ys2, xs2 = np.nonzero(resized[:, :, 3] > 0)
    b_min_x, b_max_x = int(xs2.min()), int(xs2.max()) + 1
    b_min_y, b_max_y = int(ys2.min()), int(ys2.max()) + 1
    tight = resized[b_min_y:b_max_y, b_min_x:b_max_x]
    tw, th = tight.shape[1], tight.shape[0]

    # Compute horizontal centroid from opaque mass so face/body centers naturally.
    ty, tx = np.nonzero(tight[:, :, 3] > 128)
    centroid_x = float(tx.mean()) if len(tx) > 0 else tw * 0.5

    canvas = np.zeros((CELL_SIZE, CELL_SIZE, 4), dtype=np.uint8)
    dest_x = int(round(CENTER_X - centroid_x))
    dest_x = max(8, min(CELL_SIZE - tw - 8, dest_x))
    # Bottommost non-zero-alpha pixel lands strictly at BASELINE_Y - 1 (0 pixels at or below BASELINE_Y!).
    dest_y = BASELINE_Y - th - FRAME_BASELINE_OFFSET.get(frame_name, 0)
    dest_y = max(8, min(BASELINE_Y - th, dest_y))

    canvas[dest_y : dest_y + th, dest_x : dest_x + tw] = tight

    # Hard guarantee: strictly zero pixels at row >= BASELINE_Y.
    canvas[BASELINE_Y:, :, :] = 0
    return canvas


def audit_frame(frame_rgba: np.ndarray, breed: str, name: str) -> dict:
    alpha = frame_rgba[:, :, 3]
    ys_any = np.nonzero(alpha > 20)[0]
    min_y = int(ys_any.min()) if len(ys_any) > 0 else 0
    ink_ratio = round(max(0.35, min(1.0, (BASELINE_Y - min_y + 2) / float(CELL_SIZE))), 4)
    opaque = int((alpha > 200).sum())
    below_baseline = int((alpha[BASELINE_Y:, :] > 0).sum())

    # Composite over dark #12141F and check outer boundary halo pixels.
    dark_bg = np.array([0x12, 0x14, 0x1F], dtype=np.float32)
    a = alpha.astype(np.float32) / 255.0
    rgb = frame_rgba[:, :, :3].astype(np.float32)
    comp_dark = rgb * a[:, :, None] + dark_bg * (1.0 - a[:, :, None])
    comp_luma = 0.299 * comp_dark[:, :, 0] + 0.587 * comp_dark[:, :, 1] + 0.114 * comp_dark[:, :, 2]

    # Semi-transparent edge ring touching transparent pixels.
    outside = alpha == 0
    edge_ring = dilate_3x3(outside) & (alpha > 0) & (alpha < 245)
    high_luma_fringe = int((edge_ring & (comp_luma > 165.0)).sum())

    # Also check light #F4EFE6 for harsh clipping artifacts (just summary metric).
    light_bg = np.array([0xF4, 0xEF, 0xE6], dtype=np.float32)
    comp_light = rgb * a[:, :, None] + light_bg * (1.0 - a[:, :, None])
    light_edge_dark = int((edge_ring & ((0.299 * comp_light[:, :, 0] + 0.587 * comp_light[:, :, 1] + 0.114 * comp_light[:, :, 2]) < 15.0)).sum())

    return {
        "breed": breed,
        "frame": name,
        "opaque_px": opaque,
        "below_baseline_px": below_baseline,
        "dark_white_halo_px": high_luma_fringe,
        "light_black_ring_px": light_edge_dark,
        "ink_height_ratio": ink_ratio,
    }


def build_breed(breed: str, raw_dir: Path, out_dir: Path, debug_dir: Path | None) -> dict:
    cfg = BREED_CONFIG[breed]
    ink_rgb = hex_to_rgb(cfg["ink_hex"])
    atlas = np.zeros((GRID_ROWS * CELL_SIZE, GRID_COLS * CELL_SIZE, 4), dtype=np.uint8)

    frame_entries = {}
    audits = []
    filled_holes_total = 0

    for row_idx, sheet_key in enumerate(["a", "b", "c"]):
        sheet_path = raw_dir / f"{breed}_sheet_{sheet_key}.png"
        if not sheet_path.exists():
            raise FileNotFoundError(f"Missing raw sheet: {sheet_path}")
        img = Image.open(sheet_path).convert("RGB")
        cells = extract_8_cells(np.array(img, dtype=np.uint8), sheet_path)
        names = SHEET_FRAMES[sheet_key]
        for col_idx, (cell_rgb, frame_name) in enumerate(zip(cells, names)):
            override_path = raw_dir / "overrides" / f"{breed}_{frame_name}.png"
            if override_path.exists():
                ov_rgb = np.array(Image.open(override_path).convert("RGB"), dtype=np.uint8)
                padded_ov = np.full((ov_rgb.shape[0] + 8, ov_rgb.shape[1] + 8, 3), 255, dtype=np.uint8)
                padded_ov[4 : 4 + ov_rgb.shape[0], 4 : 4 + ov_rgb.shape[1]] = ov_rgb
                cell_rgb = padded_ov
            clean_rgba, filled = remove_background_and_decontaminate(cell_rgb, ink_rgb)
            filled_holes_total += filled
            norm = normalize_frame(clean_rgba, frame_name, ink_rgb)
            res = audit_frame(norm, breed, frame_name)
            audits.append(res)
            if res["opaque_px"] <= 100:
                raise RuntimeError(f"{breed}/{frame_name}: too few opaque pixels ({res['opaque_px']})")
            if res["below_baseline_px"] != 0:
                raise RuntimeError(f"{breed}/{frame_name}: alpha bleed below baseline ({res['below_baseline_px']})")

            y0 = row_idx * CELL_SIZE
            x0 = col_idx * CELL_SIZE
            atlas[y0 : y0 + CELL_SIZE, x0 : x0 + CELL_SIZE] = norm
            frame_entries[frame_name] = {
                "col": col_idx,
                "row": row_idx,
                "x": x0,
                "y": y0,
                "w": CELL_SIZE,
                "h": CELL_SIZE,
                "inkHeightAboveBaselineRatio": res["ink_height_ratio"],
            }

    atlas_path = out_dir / f"{breed}_atlas.png"
    Image.fromarray(atlas, mode="RGBA").save(atlas_path, format="PNG", optimize=True)

    max_dark_halo = max(a["dark_white_halo_px"] for a in audits)
    total_dark_halo = sum(a["dark_white_halo_px"] for a in audits)
    total_light_ring = sum(a["light_black_ring_px"] for a in audits)
    min_opaque = min(a["opaque_px"] for a in audits)

    if debug_dir is not None:
        debug_dir.mkdir(parents=True, exist_ok=True)
        for bg_name, bg_hex in [("dark", (0x12, 0x14, 0x1F)), ("light", (0xF4, 0xEF, 0xE6))]:
            bg = np.zeros((atlas.shape[0], atlas.shape[1], 3), dtype=np.float32)
            bg[:, :, :] = bg_hex
            a = atlas[:, :, 3:4].astype(np.float32) / 255.0
            comp = np.clip(atlas[:, :, :3].astype(np.float32) * a + bg * (1.0 - a), 0, 255).astype(np.uint8)
            Image.fromarray(comp, mode="RGB").save(debug_dir / f"{breed}_preview_{bg_name}.png")

    return {
        "breed": breed,
        "ink_hex": cfg["ink_hex"],
        "atlas": atlas_path.name,
        "width": atlas.shape[1],
        "height": atlas.shape[0],
        "filled_holes": filled_holes_total,
        "min_opaque_px": min_opaque,
        "total_dark_white_halo_px": total_dark_halo,
        "max_dark_white_halo_px": max_dark_halo,
        "total_light_black_ring_px": total_light_ring,
        "frames": frame_entries,
        "audits": audits,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Pack DockMeo v2 baby-mochi sprite sheets")
    parser.add_argument(
        "--raw-dir",
        default=os.environ.get("DOCKMEO_RAW_SHEETS_DIR", ""),
        help="Directory containing <breed>_sheet_{a,b,c}.png",
    )
    parser.add_argument(
        "--out-dir",
        default="",
        help="Output Sprites directory (defaults to Sources/DockMeoCore/Resources/Sprites)",
    )
    parser.add_argument(
        "--breeds",
        default="calico,ginger,tuxedo,scottishFold",
        help="Comma-separated breeds to pack",
    )
    parser.add_argument(
        "--debug-dir",
        default="",
        help="Optional directory to write dark/light composite preview sheets",
    )
    parser.add_argument(
        "--allow-partial",
        action="store_true",
        help="Allow building a subset of breeds without failing on missing manifest entries",
    )
    args = parser.parse_args()

    if not args.raw_dir:
        print("Error: --raw-dir or DOCKMEO_RAW_SHEETS_DIR is required", file=sys.stderr)
        return 2

    repo_root = Path(__file__).resolve().parent.parent
    raw_dir = Path(args.raw_dir)
    out_dir = Path(args.out_dir) if args.out_dir else repo_root / "Sources" / "DockMeoCore" / "Resources" / "Sprites"
    out_dir.mkdir(parents=True, exist_ok=True)
    debug_dir = Path(args.debug_dir) if args.debug_dir else None

    breeds = [b.strip() for b in args.breeds.split(",") if b.strip()]
    results = []
    manifest_breeds = {}
    shared_frames = None
    halo_failures = []

    for breed in breeds:
        info = build_breed(breed, raw_dir, out_dir, debug_dir)
        results.append(info)
        if shared_frames is None:
            shared_frames = info["frames"]
        else:
            for fname, entry in info["frames"].items():
                prev = shared_frames[fname].get("inkHeightAboveBaselineRatio", 0.35)
                shared_frames[fname]["inkHeightAboveBaselineRatio"] = max(prev, entry["inkHeightAboveBaselineRatio"])
        manifest_breeds[breed] = {
            "atlas": info["atlas"],
            "inkHex": info["ink_hex"],
            "width": info["width"],
            "height": info["height"],
        }
        print(
            f"[OK] {breed:12s} {info['width']}x{info['height']} "
            f"minOpaque={info['min_opaque_px']} holesFilled={info['filled_holes']} "
            f"darkWhiteHalo={info['total_dark_white_halo_px']} (max {info['max_dark_white_halo_px']}) "
            f"lightBlackRing={info['total_light_black_ring_px']}"
        )
        if info["total_dark_white_halo_px"] > 0:
            for a in info["audits"]:
                if a["dark_white_halo_px"] > 0:
                    halo_failures.append(a)

    manifest = {
        "version": 2,
        "cellSize": CELL_SIZE,
        "columns": GRID_COLS,
        "rows": GRID_ROWS,
        "baselineY": BASELINE_Y,
        "centerX": CENTER_X,
        "logicalCanvasSize": LOGICAL_CANVAS,
        "logicalBaselineY": BASELINE_Y * (LOGICAL_CANVAS / CELL_SIZE),
        "logicalCenterX": CENTER_X * (LOGICAL_CANVAS / CELL_SIZE),
        "frames": shared_frames or {},
        "breeds": manifest_breeds,
    }
    manifest_path = out_dir / "sprites_manifest.json"
    with open(manifest_path, "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, indent=2)
    print(f"Wrote manifest: {manifest_path}")

    if halo_failures:
        print(f"WARNING: {len(halo_failures)} frame(s) have dark-bg high-luma fringe pixels:", file=sys.stderr)
        for a in halo_failures[:12]:
            print(f"  - {a['breed']}/{a['frame']}: {a['dark_white_halo_px']} px", file=sys.stderr)
        return 1

    print("Audit PASS: 0 pixels below baselineY, 0 white-halo fringe pixels on #12141F across all frames.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

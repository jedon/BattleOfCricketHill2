"""Convert fleet STLs to Godot OBJs (Y-up, length along Z)."""
from __future__ import annotations

from pathlib import Path

import numpy as np
from stl import mesh

ROOT = Path(r"G:\Programming\BattleOfCricketHill2")
OUT = ROOT / "assets" / "ships"


def load_raw(path: Path) -> np.ndarray:
    m = mesh.Mesh.from_file(str(path))
    return m.vectors.reshape(-1, 3).astype(np.float64)


def choose_remap(verts: np.ndarray) -> np.ndarray:
    """Remap so longest→length (Z), shortest→height (Y), middle→beam (X).

    Hull-only Age-of-Sail STLs are typically longer than they are wide, and
    wider than their freeboard — picking 'largest remaining' as height wrongly
    lays ships on their sides.
    """
    size = verts.max(0) - verts.min(0)
    order = list(np.argsort(size))  # shortest → longest
    height_i = order[0]
    beam_i = order[1]
    length_i = order[2]

    out = np.empty_like(verts)
    out[:, 0] = verts[:, beam_i]
    out[:, 1] = verts[:, height_i]
    out[:, 2] = -verts[:, length_i]
    return out


def center_keel(verts: np.ndarray) -> np.ndarray:
    mins = verts.min(0)
    maxs = verts.max(0)
    center = (mins + maxs) * 0.5
    out = verts.copy()
    out[:, 0] -= center[0]
    out[:, 2] -= center[2]
    out[:, 1] -= mins[1]
    return out


def scale_to_length(verts: np.ndarray, target_length: float) -> np.ndarray:
    size = verts.max(0) - verts.min(0)
    current = float(size[2])
    if current <= 1e-6:
        return verts
    return verts * (target_length / current)


def write_obj(path: Path, verts: np.ndarray, name: str, material: str) -> dict:
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write("mtllib materials.mtl\n")
        f.write(f"o {name}\n")
        f.write(f"usemtl {material}\n")
        for v in verts:
            f.write(f"v {v[0]:.6f} {v[1]:.6f} {v[2]:.6f}\n")
        for i in range(0, len(verts), 3):
            f.write(f"f {i + 1} {i + 2} {i + 3}\n")
    size = verts.max(0) - verts.min(0)
    return {
        "path": str(path),
        "size": size.tolist(),
        "height": float(size[1]),
        "length": float(size[2]),
        "beam": float(size[0]),
    }


def convert(stl: Path, out_obj: Path, target_length: float, material: str) -> dict:
    raw = load_raw(stl)
    verts = center_keel(choose_remap(raw))
    verts = scale_to_length(verts, target_length)
    verts = center_keel(verts)
    info = write_obj(out_obj, verts, out_obj.stem, material)
    print(f"{stl.name} -> {out_obj.name} L={info['length']:.2f} B={info['beam']:.2f} H={info['height']:.2f}")
    return info


def main() -> None:
    enterprise = (
        ROOT
        / "3dmodels/Ships/Enterprise-class sixth rate frigate (28 gun) 1775 - 1828 - 3668555/files"
        / "enterprise-class-20190602a-1-600.stl"
    )
    boat_med = (
        ROOT
        / "3dmodels/Ships/ships-boats-20200223a/boat-medium"
        / "boat-medium-complete-hull-20200221a.stl"
    )
    boat_small = (
        ROOT
        / "3dmodels/Ships/ships-boats-20200223a/boat-small"
        / "boat-small-complete-hull-20200221a.stl"
    )

    for folder in (OUT / "enterprise", OUT / "boats"):
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "materials.mtl").write_text(
            "newmtl wood_dark\nKd 0.30 0.20 0.12\n"
            "newmtl wood_boat\nKd 0.40 0.28 0.16\n",
            encoding="utf-8",
        )

    # Enterprise-class sixth rate ~36-38 m gundeck; use 38 m for readability.
    convert(enterprise, OUT / "enterprise" / "enterprise_hull.obj", 38.0, "wood_dark")
    convert(boat_med, OUT / "boats" / "boat_medium.obj", 9.0, "wood_boat")
    convert(boat_small, OUT / "boats" / "boat_small.obj", 6.0, "wood_boat")


if __name__ == "__main__":
    main()

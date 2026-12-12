"""Convert HMS Victory STLs to Godot OBJs (Y-up, length along Z, meters)."""
from pathlib import Path

import numpy as np
from stl import mesh

SRC = Path(
    r"G:\Programming\BattleOfCricketHill2\3dmodels\Ships"
    r"\Age of Sail Wargaming Miniatures - 2153911\files"
)
OUT = Path(r"G:\Programming\BattleOfCricketHill2\assets\ships\victory")
HULL_STL = "1st_Rate_104-gun_HMS_Victory_Hull_-_Open_gun_doors.stl"
SAILS_STL = "HMS_Victory_sails_1-1000.stl"


def remap_hull(v: np.ndarray) -> np.ndarray:
    o = np.empty_like(v)
    o[:, 0] = v[:, 0]
    o[:, 1] = v[:, 2]
    o[:, 2] = -v[:, 1]
    return o


def remap_sails(v: np.ndarray) -> np.ndarray:
    # Length along Z, upright +Y, beam along X. Flip so masts point skyward.
    o = np.empty_like(v)
    o[:, 0] = v[:, 1]
    o[:, 1] = -v[:, 2]
    o[:, 2] = -v[:, 0]
    return o


def center_keel(verts: np.ndarray) -> np.ndarray:
    mins = verts.min(axis=0)
    maxs = verts.max(axis=0)
    center = (mins + maxs) * 0.5
    out = verts.copy()
    out[:, 0] -= center[0]
    out[:, 2] -= center[2]
    out[:, 1] -= mins[1]
    return out


def write_obj(path: Path, verts: np.ndarray, name: str, material: str) -> None:
    with open(path, "w", encoding="utf-8") as f:
        f.write("mtllib victory.mtl\n")
        f.write(f"o {name}\n")
        f.write(f"usemtl {material}\n")
        for v in verts:
            f.write(f"v {v[0]:.6f} {v[1]:.6f} {v[2]:.6f}\n")
        for i in range(0, len(verts), 3):
            f.write(f"f {i + 1} {i + 2} {i + 3}\n")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    hull_mesh = mesh.Mesh.from_file(str(SRC / HULL_STL))
    sails_mesh = mesh.Mesh.from_file(str(SRC / SAILS_STL))
    hull = center_keel(remap_hull(hull_mesh.vectors.reshape(-1, 3)))
    sails = center_keel(remap_sails(sails_mesh.vectors.reshape(-1, 3)))

    hull_size = hull.max(axis=0) - hull.min(axis=0)
    sails_size = sails.max(axis=0) - sails.min(axis=0)
    scale_len = float(hull_size[2] / max(sails_size[2], 1e-6))
    scale_h = float((hull_size[1] * 2.8) / max(sails_size[1], 1e-6))
    scale = min(scale_len, scale_h)
    sails *= scale
    deck = float(hull_size[1] * 0.42)
    sails[:, 1] += deck - float(sails[:, 1].min())

    write_obj(OUT / "victory_hull.obj", hull, "victory_hull", "victory_hull_mat")
    write_obj(OUT / "victory_sails.obj", sails, "victory_sails", "victory_sails_mat")
    (OUT / "victory.mtl").write_text(
        "newmtl victory_hull_mat\nKd 0.28 0.18 0.10\n"
        "newmtl victory_sails_mat\nKd 0.85 0.82 0.74\n",
        encoding="utf-8",
    )
    print("hull size", hull_size, "sails scale", scale)


if __name__ == "__main__":
    main()

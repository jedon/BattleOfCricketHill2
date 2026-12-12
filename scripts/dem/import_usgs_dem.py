"""
Download USGS 3DEP for Cricket Hill / Gwynn's Island and bake a float32 heightmap
for Godot voxel sampling.

Output (default): assets/dem/cricket_hill/heightmap.f32 + dem_meta.json
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np

# Fort Cricket Hill (NRHP)
ORIGIN_LAT = 37.4875
ORIGIN_LON = -76.30611
# Wide crop: Mathews mainland + full Gwynn's Island (west, south, east, north)
BBOX = (-76.34, 37.46, -76.26, 37.53)
EXAGGERATION = 2.25
TARGET_RES_M = 10.0


def meters_per_deg(lat_deg: float) -> tuple[float, float]:
    lat = math.radians(lat_deg)
    m_per_deg_lat = 111132.92 - 559.82 * math.cos(2 * lat) + 1.175 * math.cos(4 * lat)
    m_per_deg_lon = 111412.84 * math.cos(lat) - 93.5 * math.cos(3 * lat)
    return m_per_deg_lon, m_per_deg_lat


def lonlat_to_local(lon: float, lat: float, origin_lon: float, origin_lat: float) -> tuple[float, float]:
    m_lon, m_lat = meters_per_deg(origin_lat)
    x = (lon - origin_lon) * m_lon  # east
    z = (lat - origin_lat) * m_lat  # north
    return x, z


def local_to_lonlat(x: float, z: float, origin_lon: float, origin_lat: float) -> tuple[float, float]:
    m_lon, m_lat = meters_per_deg(origin_lat)
    lon = origin_lon + x / m_lon
    lat = origin_lat + z / m_lat
    return lon, lat


def bilinear_sample(grid: np.ndarray, xs: np.ndarray, ys: np.ndarray, x: float, y: float) -> float:
    """Sample grid[y, x] with coords xs (lon), ys (lat) — both 1D ascending or descending."""
    # Normalize to index space
    def to_index(coord: float, axis: np.ndarray) -> float:
        if axis[0] < axis[-1]:
            return np.interp(coord, axis, np.arange(len(axis), dtype=np.float64))
        return np.interp(coord, axis[::-1], np.arange(len(axis) - 1, -1, -1, dtype=np.float64))

    fx = to_index(x, xs)
    fy = to_index(y, ys)
    if not (0 <= fx <= len(xs) - 1 and 0 <= fy <= len(ys) - 1):
        return float("nan")

    x0 = int(math.floor(fx))
    y0 = int(math.floor(fy))
    x1 = min(x0 + 1, len(xs) - 1)
    y1 = min(y0 + 1, len(ys) - 1)
    tx = fx - x0
    ty = fy - y0
    v00 = float(grid[y0, x0])
    v10 = float(grid[y0, x1])
    v01 = float(grid[y1, x0])
    v11 = float(grid[y1, x1])
    return (v00 * (1 - tx) * (1 - ty) + v10 * tx * (1 - ty) + v01 * (1 - tx) * ty + v11 * tx * ty)


def download_dem(work_dir: Path, bbox: tuple[float, float, float, float], res: int) -> np.ndarray:
    import seamless_3dep as s3dep

    work_dir.mkdir(parents=True, exist_ok=True)
    print(f"Downloading 3DEP DEM bbox={bbox} res={res}m ...")
    tiffs = s3dep.get_dem(bbox, work_dir, res=res)
    print(f"Got {len(tiffs)} tile(s); mosaicking ...")
    da = s3dep.tiffs_to_da(tiffs, bbox, crs=4326)
    # Expect dims with x=lon, y=lat
    return da


def bake(out_dir: Path, res_m: float = TARGET_RES_M, dem_res: int = 10) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    work = out_dir / "_raw"
    da = download_dem(work, BBOX, dem_res)

    # Identify coordinate names
    if "x" in da.coords and "y" in da.coords:
        lons = np.asarray(da["x"].values, dtype=np.float64)
        lats = np.asarray(da["y"].values, dtype=np.float64)
    elif "lon" in da.coords and "lat" in da.coords:
        lons = np.asarray(da["lon"].values, dtype=np.float64)
        lats = np.asarray(da["lat"].values, dtype=np.float64)
    else:
        raise RuntimeError(f"Unexpected DEM coords: {list(da.coords)}")

    grid = np.asarray(da.values, dtype=np.float64)
    if grid.ndim == 3:
        grid = grid[0]
    # Ensure shape is (lat, lon)
    if grid.shape != (len(lats), len(lons)):
        if grid.shape == (len(lons), len(lats)):
            grid = grid.T
        else:
            raise RuntimeError(f"Shape mismatch grid={grid.shape} lats={len(lats)} lons={len(lons)}")

    # Local extent of bbox corners
    corners = [
        lonlat_to_local(BBOX[0], BBOX[1], ORIGIN_LON, ORIGIN_LAT),
        lonlat_to_local(BBOX[2], BBOX[1], ORIGIN_LON, ORIGIN_LAT),
        lonlat_to_local(BBOX[0], BBOX[3], ORIGIN_LON, ORIGIN_LAT),
        lonlat_to_local(BBOX[2], BBOX[3], ORIGIN_LON, ORIGIN_LAT),
    ]
    xs_c = [c[0] for c in corners]
    zs_c = [c[1] for c in corners]
    min_x = math.floor(min(xs_c) / res_m) * res_m
    max_x = math.ceil(max(xs_c) / res_m) * res_m
    min_z = math.floor(min(zs_c) / res_m) * res_m
    max_z = math.ceil(max(zs_c) / res_m) * res_m

    width = int(round((max_x - min_x) / res_m)) + 1
    height = int(round((max_z - min_z) / res_m)) + 1
    print(f"Baking local grid {width}x{height} @ {res_m}m  X[{min_x},{max_x}] Z[{min_z},{max_z}]")

    out = np.empty((height, width), dtype=np.float32)
    for iz in range(height):
        z = min_z + iz * res_m
        for ix in range(width):
            x = min_x + ix * res_m
            lon, lat = local_to_lonlat(x, z, ORIGIN_LON, ORIGIN_LAT)
            v = bilinear_sample(grid, lons, lats, lon, lat)
            out[iz, ix] = v

    valid = out[np.isfinite(out)]
    if valid.size == 0:
        raise RuntimeError("No valid DEM samples")

    # Sea level: median of lowest 15% of valid samples (coastal flats / water)
    low = np.percentile(valid, 15)
    near_water = valid[valid <= low + 0.75]
    sea = float(np.median(near_water)) if near_water.size else float(np.percentile(valid, 5))
    print(f"Estimated sea_level_meters={sea:.3f}  elev range [{valid.min():.2f}, {valid.max():.2f}]")

    # Replace NaN with sea
    out = np.where(np.isfinite(out), out, sea).astype(np.float32)

    bin_path = out_dir / "heightmap.f32"
    out.tofile(bin_path)

    meta = {
        "origin_lat": ORIGIN_LAT,
        "origin_lon": ORIGIN_LON,
        "bbox_wgs84": list(BBOX),
        "meters_per_pixel_x": res_m,
        "meters_per_pixel_z": res_m,
        "min_x": min_x,
        "max_x": max_x,
        "min_z": min_z,
        "max_z": max_z,
        "width": width,
        "height": height,
        "h_min": float(valid.min()),
        "h_max": float(valid.max()),
        "sea_level_meters": sea,
        "exaggeration": EXAGGERATION,
        "image": "heightmap.f32",
        "format": "float32_row_major_z_then_x",
        "axes": "+X east meters, +Z north meters from Fort Cricket Hill",
        "attribution": "USGS 3DEP (public domain)",
    }
    meta_path = out_dir / "dem_meta.json"
    meta_path.write_text(json.dumps(meta, indent=2), encoding="utf-8")
    print(f"Wrote {bin_path} ({bin_path.stat().st_size} bytes)")
    print(f"Wrote {meta_path}")

    # Spot checks
    h00 = float(out[int(round((0 - min_z) / res_m)), int(round((0 - min_x) / res_m))])
    print(
        f"Raw height at origin (battery) ~ {h00:.2f} m NAVD; "
        f"exaggerated ~ {(h00 - sea) * EXAGGERATION:.2f} m"
    )


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--out", type=Path, required=True, help="Output directory for heightmap + meta")
    p.add_argument("--res", type=float, default=TARGET_RES_M, help="Output meters per pixel")
    p.add_argument("--dem-res", type=int, default=10, choices=(10, 30, 60))
    args = p.parse_args()
    try:
        bake(args.out, res_m=args.res, dem_res=args.dem_res)
    except Exception as e:
        print(f"ERROR: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env python3
"""Fetch the pinned CC0 Poly Haven asset set used by ARVINER.

The API requires a project-specific User-Agent and a visible Poly Haven credit.
Downloads are hash-checked against the MD5 values returned by the API.
"""
from __future__ import annotations

import hashlib
import json
import re
import sys
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCANNED = ROOT / "assets" / "scanned"
MODELS = ROOT / "assets" / "models" / "polyhaven"
API = "https://api.polyhaven.com"
UA = "ARVINER/0.2 (https://github.com/Portalrolls/Arviner; game asset pipeline)"

TEXTURES = [
    ("concrete_wall_009", "concrete"),
    ("rusty_metal_shutter", "metal_plate"),
    ("wood_planks", "wood"),
    ("asphalt_01", "asphalt"),
    ("brick_wall_001", "brick"),
]
MODEL_IDS = ["Barrel_02", "service_pistol", "bolt_action_rifle_7_62", "machete", "stick_grenade", "old_military_crate", "industrial_storage_cart", "flood_lights", "portable_generator", "security_camera_01", "old_gas_mask"]


def request_bytes(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=90) as response:
        return response.read()


def api_json(endpoint: str):
    data = json.loads(request_bytes(f"{API}/{endpoint}").decode("utf-8"))
    if isinstance(data, dict) and "data" in data and isinstance(data["data"], (dict, list)):
        data = data["data"]
    return data


def md5_file(path: Path) -> str:
    h = hashlib.md5()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def download_record(record: dict, destination: Path) -> None:
    url = record.get("url")
    if not url:
        raise RuntimeError(f"Poly Haven record has no URL for {destination}")
    expected_size = int(record.get("size", 0) or 0)
    expected_md5 = str(record.get("md5", "") or "").lower()
    if destination.exists():
        valid_size = not expected_size or destination.stat().st_size == expected_size
        valid_hash = not expected_md5 or md5_file(destination) == expected_md5
        if valid_size and valid_hash:
            return
    destination.parent.mkdir(parents=True, exist_ok=True)
    payload = request_bytes(url)
    if expected_size and len(payload) != expected_size:
        raise RuntimeError(f"Size mismatch for {url}: {len(payload)} != {expected_size}")
    actual_md5 = hashlib.md5(payload).hexdigest()
    if expected_md5 and actual_md5 != expected_md5:
        raise RuntimeError(f"MD5 mismatch for {url}: {actual_md5} != {expected_md5}")
    destination.write_bytes(payload)


def normal_key(value: str) -> str:
    return re.sub(r"[^a-z0-9]+", "", value.lower())


def file_records(node, path=()):
    if isinstance(node, dict):
        if isinstance(node.get("url"), str):
            yield path, node
        for key, value in node.items():
            if key not in {"url", "md5", "size"}:
                yield from file_records(value, path + (str(key),))
    elif isinstance(node, list):
        for index, value in enumerate(node):
            yield from file_records(value, path + (str(index),))


def texture_candidates(files: dict, target_map: str):
    # The legacy API is mostly keyed by 1k/2k/4k, but a few older assets
    # expose an extra wrapper. Walk the complete tree and rank by resolution.
    candidates = []
    for path, record in file_records(files):
        if len(path) < 2:
            continue
        normalized = [normal_key(part) for part in path]
        joined = "".join(normalized[:-1])
        fmt = normalized[-1]
        if target_map == "albedo":
            matched = "diffuse" in joined or "albedo" in joined
        elif target_map == "normal":
            matched = "norgl" in joined or "normalgl" in joined or ("normal" in joined and "dx" not in joined)
        else:
            matched = any(normal_key(part) in {"rough", "roughness"} for part in path[:-1])
        if not matched:
            continue
        if target_map == "normal" and ("directx" in joined or "normaldx" in joined):
            continue
        score = 0 if "2k" in normalized else 1 if "1k" in normalized else 2 if "4k" in normalized else 4
        score += 0 if fmt == "png" else 1 if fmt in {"jpg", "jpeg"} else 10
        if target_map == "normal" and ("gl" in joined or "norgl" in joined):
            score -= 2
        candidates.append((score, record))
    if not candidates:
        keys = ", ".join(str(k) for k in files.keys()) if isinstance(files, dict) else type(files).__name__
        raise RuntimeError(f"Could not locate {target_map} map in Poly Haven response; top-level keys: {keys}")
    candidates.sort(key=lambda item: item[0])
    return candidates[0][1]


def write_import_sidecar(dest: Path, map_type: str, md5: str) -> None:
    template_name = f"asphalt_{map_type}.png.import"
    template_path = ROOT / "assets" / "textures" / template_name
    if not template_path.exists():
        return
    text = template_path.read_text(encoding="utf-8")
    relative = f"assets/scanned/{dest.name}"
    imported = f"res://.godot/imported/{dest.name}-{md5}.s3tc.ctex"
    text = re.sub(r'^uid=.*\n', "", text, flags=re.MULTILINE)
    text = re.sub(r'^path\.s3tc=.*$', f'path.s3tc="{imported}"', text, flags=re.MULTILINE)
    text = re.sub(r'^dest_files=.*$', f'dest_files=["{imported}"]', text, flags=re.MULTILINE)
    text = re.sub(r'^source_file=.*$', f'source_file="res://{relative}"', text, flags=re.MULTILINE)
    dest.with_name(dest.name + ".import").write_text(text, encoding="utf-8")


def fetch_texture(asset_id: str, target: str) -> dict:
    info = api_json(f"info/{asset_id}")
    files = api_json(f"files/{asset_id}")
    SCANNED.mkdir(parents=True, exist_ok=True)
    result = {"source": f"https://polyhaven.com/a/{asset_id}", "license": "CC0 1.0", "author": info.get("authors", {})}
    for map_type in ("albedo", "normal", "rough"):
        record = texture_candidates(files, map_type)
        ext = Path(urllib.parse.urlparse(record["url"]).path).suffix.lower() or ".png"
        dest = SCANNED / f"{target}_{map_type}{ext}"
        download_record(record, dest)
        write_import_sidecar(dest, map_type, md5_file(dest))
        result[map_type] = str(dest.relative_to(ROOT)).replace("\\", "/")
    print(f"[ASSETS] texture {asset_id} -> {target}", flush=True)
    return result


def safe_relative_path(root: Path, name: str) -> Path:
    candidate = (root / name).resolve()
    if candidate != root.resolve() and root.resolve() not in candidate.parents:
        raise RuntimeError(f"Unsafe dependency path from asset manifest: {name}")
    return candidate


def fetch_model(asset_id: str) -> dict:
    info = api_json(f"info/{asset_id}")
    files = api_json(f"files/{asset_id}")
    gltf_root = next((v for k, v in files.items() if normal_key(k) == "gltf"), None)
    if not isinstance(gltf_root, dict):
        raise RuntimeError(f"{asset_id}: Poly Haven did not provide glTF files")
    tier = gltf_root.get("2k") or gltf_root.get("1k") or gltf_root.get("4k")
    if not isinstance(tier, dict):
        raise RuntimeError(f"{asset_id}: no glTF resolution tier found")
    main_record = next((v for k, v in tier.items() if normal_key(k) in {"gltf", "glb"} and isinstance(v, dict) and v.get("url")), None)
    if main_record is None:
        raise RuntimeError(f"{asset_id}: no glTF/GLB file found")
    source_ext = Path(urllib.parse.urlparse(main_record["url"]).path).suffix.lower()
    if source_ext not in {".gltf", ".glb"}:
        source_ext = ".gltf"
    model_dir = MODELS / asset_id
    model_dir.mkdir(parents=True, exist_ok=True)
    main_path = model_dir / f"model{source_ext}"
    download_record(main_record, main_path)

    downloaded = [str(main_path.relative_to(ROOT)).replace("\\", "/")]
    include = main_record.get("include", {})
    for path, record in file_records(include):
        if not isinstance(record.get("url"), str):
            continue
        relative_name = "/".join(path)
        if not relative_name or relative_name in {"include"}:
            relative_name = Path(urllib.parse.urlparse(record["url"]).path).name
        destination = safe_relative_path(model_dir, relative_name)
        download_record(record, destination)
        downloaded.append(str(destination.relative_to(ROOT)).replace("\\", "/"))

    print(f"[ASSETS] model {asset_id} -> {main_path.name} ({len(downloaded)} files)", flush=True)
    return {
        "scene": "res://" + str(main_path.relative_to(ROOT)).replace("\\", "/"),
        "source": f"https://polyhaven.com/a/{asset_id}",
        "license": "CC0 1.0",
        "author": info.get("authors", {}),
        "files": downloaded,
    }


def discover_rigged_models() -> None:
    try:
        catalog = api_json("assets?type=models")
        if not isinstance(catalog, dict):
            return
        terms = ("human", "person", "soldier", "character", "rigged", "gas_mask")
        found = []
        for slug, metadata in catalog.items():
            text = (str(slug) + " " + json.dumps(metadata, ensure_ascii=False)).lower()
            if (isinstance(metadata, dict) and metadata.get("rigged")) or any(term in text for term in terms):
                found.append(str(slug))
        print("[ASSET_CATALOG] possible character/rigged candidates: " + (", ".join(sorted(found)) if found else "none listed"), flush=True)
    except Exception as exc:
        # Discovery is advisory; pinned downloads remain deterministic.
        print(f"[ASSET_CATALOG] candidate scan skipped: {exc}", flush=True)


def main() -> int:
    discover_rigged_models()
    manifest = {"provider": "Poly Haven", "license": "CC0 1.0", "textures": {}, "models": {}}
    with ThreadPoolExecutor(max_workers=4) as pool:
        futures = {pool.submit(fetch_texture, asset_id, target): ("texture", asset_id) for asset_id, target in TEXTURES}
        futures.update({pool.submit(fetch_model, asset_id): ("model", asset_id) for asset_id in MODEL_IDS})
        for future in as_completed(futures):
            kind, asset_id = futures[future]
            try:
                value = future.result()
            except Exception as exc:
                print(f"[ASSETS] FAILED {asset_id}: {exc}", file=sys.stderr, flush=True)
                raise
            manifest["textures" if kind == "texture" else "models"][asset_id] = value
    MODELS.mkdir(parents=True, exist_ok=True)
    (MODELS / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print("[ASSETS] All pinned Poly Haven assets downloaded and verified.", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

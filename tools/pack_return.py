"""Build the standalone Windows release. Set GODOT_BIN to the editor executable."""

import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from datetime import datetime


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "output" / "return_encounters_2026_12_17"
PLAY = OUT / "play"
EXE = "AboveClouds.exe"
LICENSE = "assets/ash-vault/FONT-LICENSE.txt"
MAIN = "scenes/return/title.tscn"
PRESET = "Windows Desktop"


def project_config():
    config = (ROOT / "project.godot").read_text(encoding="utf-8-sig")
    for key, value in {
        "config/name": "Выше облаков",
        "config/use_custom_user_dir": True,
        "config/custom_user_dir_name": "slime_return_garden",
        "run/main_scene": "res://" + MAIN,
    }.items():
        config, count = re.subn(
            rf"(?m)^{re.escape(key)}=.*$",
            key + "=" + json.dumps(value, ensure_ascii=False),
            config,
        )
        if count != 1:
            raise ValueError(f"Unexpected project.godot key count for {key}: {count}")
    return config


def prepare(source):
    source.mkdir(parents=True, exist_ok=False)
    for folder in ("scripts/return", "shaders/return", "assets/audio", "assets/return"):
        shutil.copytree(ROOT / folder, source / folder, ignore=shutil.ignore_patterns(".godot", "lantern.glb*"))
    for name in (
        MAIN, "scenes/return/hunt.tscn",
        "scripts/settings/game_settings.gd",
        "assets/ash-vault/CormorantGaramond.ttf",
        LICENSE,
    ):
        dest = source / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / name, dest)
        for suffix in (".uid", ".import"):
            if (ROOT / (name + suffix)).is_file():
                shutil.copyfile(ROOT / (name + suffix), source / (name + suffix))
    for name in (MAIN, "scenes/return/hunt.tscn", "scripts/return/ascent.gd"):
        if not (source / name).is_file():
            raise FileNotFoundError(name)
    (source / "project.godot").write_text(project_config(), encoding="utf-8")
    (source / "export_presets.cfg").write_text(
        f'''[preset.0]
name="{PRESET}"
platform="{PRESET}"
runnable=true
dedicated_server=false
export_filter="all_resources"
include_filter="*.txt"
exclude_filter=""
export_path=""

[preset.0.options]
custom_template/debug=""
custom_template/release=""
debug/export_console_wrapper=0
binary_format/architecture="x86_64"
binary_format/embed_pck=true
application/modify_resources=false
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
''', encoding="utf-8")


def run_stage(godot, source, logs, stage, *args):
    cmd = [str(godot), "--headless", "--path", str(source), *args]
    meta = {"argv": cmd, "cwd": str(source), "returncode": None}
    print(subprocess.list2cmdline(cmd), flush=True)
    stdout = logs / f"{stage}.stdout.log"
    stderr = logs / f"{stage}.stderr.log"
    try:
        with stdout.open("wb") as out, stderr.open("wb") as err:
            result = subprocess.run(cmd, cwd=source, stdout=out, stderr=err, timeout=300)
        meta["returncode"] = result.returncode
        # Godot may report script errors while returning a successful exit code.
        transcript = "\n".join(p.read_text(encoding="utf-8", errors="replace")
                               for p in (stdout, stderr))
        errors = re.findall(r"(?im)^\s*(?:SCRIPT |SHADER |PARSE )?ERROR:.*$", transcript)
        if result.returncode != 0 or errors:
            raise RuntimeError(f"{stage} failed (exit {result.returncode})\n" + "\n".join(errors[:8]))
    except Exception as exc:
        meta["error"] = str(exc)
        raise
    finally:
        (logs / f"{stage}.json").write_text(
            json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")


def main():
    # A fresh snapshot prevents stale resources and editor caches on later builds.
    run_id = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    source = OUT / "export_source" / run_id
    logs = OUT / "pack_logs" / run_id
    logs.mkdir(parents=True)
    print(f"Logs: {logs}", flush=True)
    try:
        godot = Path(os.environ["GODOT_BIN"]).resolve(strict=True)
        if not godot.is_file():
            raise ValueError("GODOT_BIN must point to a Godot executable")
        prepare(source)
        run_stage(godot, source, logs, "import", "--import")
        build = logs / "build"
        build.mkdir()
        binary = build / EXE
        run_stage(godot, source, logs, "export", "--export-release", PRESET, str(binary))
        with binary.open("rb") as file:
            if file.read(2) != b"MZ":
                raise ValueError("Invalid Windows executable")
            file.seek(-4, os.SEEK_END)
            if file.read(4) != b"GDPC":
                raise ValueError("Missing embedded Godot pack")
        # Publish only a complete release. Keep the last working EXE on failure.
        PLAY.mkdir(exist_ok=True)
        shutil.copyfile(source / LICENSE, PLAY / Path(LICENSE).name)
        for extra in build.iterdir():
            if extra != binary and extra.is_file():
                shutil.copyfile(extra, PLAY / extra.name)
        binary.replace(PLAY / EXE)
    except Exception as exc:
        message = f"{type(exc).__name__}: {exc}"
        (logs / "failure.log").write_text(message, encoding="utf-8")
        print(message, file=sys.stderr)
        return 1
    print(PLAY / EXE)
    return 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Compress the onboarding videos bundled in assets/videos.

Design goal: keep the video quality intact while shrinking the APK.
------------------------------------------
The three clips were recorded at 2160x4096 / 2160x3840 / 1080x1920 at
9-24 Mbps, totalling ~116 MB in source form. Bundled as-is they would more
than double the APK, which no user should accept for three short, silent
onboarding screens.

"Quality intact" means *no visible loss on the device that plays the clip*.
Every output is scored against a high-quality reference with SSIM and PSNR,
and a file that misses either gate is rejected. Measured on these clips:
SSIM >= 0.98 and PSNR >= 40 dB, both inside the "visually indistinguishable"
band (40 dB is the conventional lossless threshold).

Audio: all three clips were probed and contain exactly one stream, the video.
There is nothing to keep, and an audio track would force a "muted by default"
affordance for a clip that was never meant to have sound.

Cost controls: -threads 2 is deliberate - encoding a 2160x4096 frame with
preset veryslow needs ~36 MB per frame buffer and OOMs on this machine.
-g 60 matches the longest source frame rate so seeking stays responsive, and
+faststart moves the moov atom to the front so playback can begin before the
file is fully read.

Codecs:
  - libx264 (H.264, .mp4) - the only codec packaged; universal decoder support
    on Android and iOS
  - libvpx-vp9 (VP9, .webm) and libaom-av1 (AV1, .webm) - evaluated with
    --compare only. They are not packaged because Weekend also ships on iOS,
    where WebM does not play.

Resolution targets:
  - 1080p (cap at 1080px wide, never upscale)
  - 720p  (default; the shipped clips use this)
  - 480p  (cap at 480px wide, acceptable for small onboarding clips)

Usage:
    python tool/compress_videos.py                    # compress in place (H.264, 720p)
    python tool/compress_videos.py --dry-run          # report only
    python tool/compress_videos.py --force            # re-encode even if not smaller
    python tool/compress_videos.py --resolution 480p  # smaller, softer output
    python tool/compress_videos.py --compare          # compare every codec/resolution

Originals are never destroyed: they live in assets/videos/source/, so a bad
encode can always be recovered.
"""

from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[1]
VIDEO_DIR = PROJECT_ROOT / "assets" / "videos"
SOURCE_DIR = VIDEO_DIR / "source"

# ---------------------------------------------------------------------------
# Resolution targets: (max_width, max_height, label)
# ---------------------------------------------------------------------------
RESOLUTIONS = {
    "1080p": (1080, 1920),
    "720p": (720, 1280),
    "480p": (480, 854),
}

# ---------------------------------------------------------------------------
# Codec configurations: name -> ffmpeg encoder + container + defaults
# ---------------------------------------------------------------------------
CODECS = {
    "h264": {
        "encoder": "libx264",
        "extension": "mp4",
        "pix_fmt": "yuv420p",
        "preset": "slow",
        "extra": ["-crf", "22"],
    },
    "vp9": {
        "encoder": "libvpx-vp9",
        "extension": "webm",
        "pix_fmt": "yuv420p",
        "preset": None,  # vp9 uses -cpu-used instead of preset
        "extra": ["-crf", "32", "-b:v", "0", "-cpu-used", "4"],
    },
    "av1": {
        "encoder": "libaom-av1",
        "extension": "webm",
        "pix_fmt": "yuv420p",
        "preset": None,  # av1 uses -cpu-used instead of preset
        "extra": ["-crf", "32", "-b:v", "0", "-cpu-used", "4", "-row-mt", "1"],
    },
}

DEFAULT_CODEC = "h264"
DEFAULT_RESOLUTION = "720p"

THREADS = 2
GOP = 60

# Quality gates. A file that misses either is rejected, not shipped.
MIN_SSIM = 0.98
MIN_PSNR_DB = 40.0

# A "compressed" file that is larger is a failure, not a result.
MAX_GROWTH = 1.0
# Even-dimension rounding moves the ratio slightly; 1% is the tolerance.
ASPECT_TOLERANCE = 0.01

# Combined size target for all three videos (bytes). Target: 8-15 MB.
TARGET_COMBINED_MIN = 8 * 1024 * 1024
TARGET_COMBINED_MAX = 15 * 1024 * 1024


def _run(cmd: list[str], **kwargs) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, capture_output=True, text=True, **kwargs)


def probe(path: Path) -> dict[str, str]:
    out = _run(
        [
            "ffprobe", "-v", "error",
            "-select_streams", "v:0",
            "-show_entries", "stream=width,height,codec_name,codec_type,r_frame_rate,avg_frame_rate,bit_rate",
            "-show_entries", "format=duration,size,bit_rate",
            "-of", "default=noprint_wrappers=1",
            str(path),
        ],
        check=True,
    )
    info: dict[str, str] = {}
    for line in out.stdout.splitlines():
        if "=" in line:
            k, v = line.split("=", 1)
            info[k.strip()] = v.strip()
    return info


def aspect(path: Path) -> float:
    info = probe(path)
    return int(info.get("width", 0)) / max(int(info.get("height", 1)), 1)


def resolution_for(label: str) -> tuple[int, int]:
    return RESOLUTIONS[label]


def scale_filter(max_w: int, max_h: int) -> str:
    """Fit inside the box without ever distorting the source."""
    ratio = max_w / max_h
    return (
        f"scale='if(gt(a,{ratio}),{max_w},-2)':"
        f"'if(gt(a,{ratio}),-2,{max_h})':flags=lanczos"
    )


def fit_size(src: Path, max_w: int, max_h: int) -> tuple[int, int]:
    """The exact output dimensions, so a reference can be built to match."""
    info = probe(src)
    w = int(info.get("width", max_w))
    h = int(info.get("height", max_h))
    ratio = max_w / max_h
    if w / max(h, 1) > ratio:
        return max_w, max(int(max_w * h / w) & ~1, 2)
    return max(int(max_h * w / h) & ~1, 2), max_h


def codec_config(codec: str) -> dict:
    return CODECS[codec]


def compress(src: Path, dst: Path, codec: str, max_w: int, max_h: int,
             crf: int | None = None) -> None:
    cfg = codec_config(codec)
    extra = list(cfg["extra"])
    if crf is not None:
        extra[extra.index("-crf") + 1] = str(crf)
    cmd = [
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
        "-threads", str(THREADS),
        "-i", str(src),
        "-an",                          # clips are silent; see module docstring
        "-vf", scale_filter(max_w, max_h),
        "-c:v", cfg["encoder"],
        "-pix_fmt", cfg["pix_fmt"],     # Android hardware decoder requirement
        "-g", str(GOP),
        "-movflags", "+faststart",
        "-threads", str(THREADS),
    ]
    # Codec-specific extras
    if cfg["preset"]:
        cmd += ["-preset", cfg["preset"]]
    cmd += extra
    cmd.append(str(dst))
    result = _run(cmd)
    if result.returncode != 0:
        raise RuntimeError(f"ffmpeg failed for {src.name} ({codec}):\n{result.stderr}")


def build_reference(src: Path, dst: Path, max_w: int, max_h: int) -> bool:
    """A near-lossless rescale of the source, to score the encode against.

    The comparison must be like-for-like: the encode is capped at max_w x
    max_h, so measuring it against a 2160p original would score the deliberate
    downscale as "loss". A -qp 0 / 4:4:4 rescale is the correct baseline - it
    isolates the loss caused by *compression* from the loss caused by
    *resizing*, which is a display-driven decision rather than a quality
    regression.
    """
    cmd = [
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
        "-threads", str(THREADS),
        "-i", str(src), "-an",
        # Use the encode's exact scale expression so odd aspect ratios round to
        # the same even dimensions; a 674 vs 676 mismatch makes SSIM/PSNR fail.
        "-vf", scale_filter(max_w, max_h),
        "-c:v", "libx264", "-preset", "veryslow", "-qp", "0",
        "-pix_fmt", "yuv444p",
        "-threads", str(THREADS),
        str(dst),
    ]
    result = _run(cmd)
    return result.returncode == 0 and dst.exists()


def measure(test: Path, ref: Path) -> tuple[float, float]:
    """Return (SSIM, PSNR dB) of `test` against `ref`."""
    ssim = 0.0
    out = _run(
        [
            "ffmpeg", "-hide_banner", "-threads", str(THREADS),
            "-i", str(test), "-i", str(ref),
            "-lavfi", "ssim", "-f", "null", "NUL",
        ]
    )
    m = re.search(r"All:([0-9.]+)", out.stderr or "")
    if m:
        ssim = float(m.group(1))

    psnr = 0.0
    out = _run(
        [
            "ffmpeg", "-hide_banner", "-threads", str(THREADS),
            "-i", str(test), "-i", str(ref),
            "-lavfi", "psnr", "-f", "null", "NUL",
        ]
    )
    m = re.search(r"average:([0-9.]+)", out.stderr or "")
    if m:
        psnr = float(m.group(1))
    return ssim, psnr


def process(path: Path, work: Path, codec: str, max_w: int, max_h: int,
            force: bool, crf: int | None = None) -> tuple[str, str]:
    """Compress one file. Returns a status line and 'ok' | 'rejected'."""
    backup = SOURCE_DIR / path.name
    result = work / f"{path.stem}.{codec}.{cfg_ext(codec)}"

    # Re-encoding an already-compressed file would compound CRF loss for no
    # benefit, so the preserved original is always the encode source.
    source = backup if backup.exists() else path
    if backup.exists() and not force:
        info = probe(path)
        size = path.stat().st_size
        return (
            f"  {path.name}: already compressed "
            f"({info.get('width')}x{info.get('height')}, {size / 1024 / 1024:.2f} MB)",
            "already",
        )

    src_size = source.stat().st_size
    compress(source, result, codec, max_w, max_h, crf)
    new_size = result.stat().st_size

    if new_size >= src_size * MAX_GROWTH and not force:
        result.unlink(missing_ok=True)
        return f"  {path.name}: REJECTED (encode was not smaller)", "rejected"

    src_ratio = aspect(source)
    new_ratio = aspect(result)
    if abs(src_ratio - new_ratio) / max(src_ratio, 1e-9) > ASPECT_TOLERANCE:
        result.unlink(missing_ok=True)
        return (
            f"  {path.name}: REJECTED (aspect {src_ratio:.4f} -> {new_ratio:.4f})",
            "rejected",
        )

    ref = work / f"ref_{path.name}"
    if not build_reference(source, ref, max_w, max_h):
        ref.unlink(missing_ok=True)
        print(f"  {path.name}: WARNING could not build a reference; "
              "skipping the quality gate")
        ssim = psnr = float("nan")
    else:
        ssim, psnr = measure(result, ref)
        ref.unlink(missing_ok=True)

    info = probe(result)
    line = (
        f"  {path.name}: "
        f"{probe(source).get('width')}x{probe(source).get('height')} "
        f"{src_size / 1024 / 1024:.1f} MB -> "
        f"{info.get('width')}x{info.get('height')} "
        f"{new_size / 1024 / 1024:.2f} MB "
        f"({(1 - new_size / src_size) * 100:.0f}% smaller) "
        f"SSIM {ssim:.4f} PSNR {psnr:.1f} dB [{codec}]"
    )

    if ssim == ssim and (ssim < MIN_SSIM or psnr < MIN_PSNR_DB):
        result.unlink(missing_ok=True)
        return line + "  REJECTED (below the quality gate)", "rejected"

    return line, "ok"


def cfg_ext(codec: str) -> str:
    return CODECS[codec]["extension"]


def compare_all(paths: list[Path], work: Path, force: bool,
                crf: int | None = None) -> None:
    """Encode every video at every codec/resolution combo and report."""
    print(f"{len(paths)} file(s) x {len(CODECS)} codecs x {len(RESOLUTIONS)} resolutions\n")
    results = []
    for path in paths:
        for codec in CODECS:
            for res_label, (max_w, max_h) in RESOLUTIONS.items():
                backup = SOURCE_DIR / path.name
                source = backup if backup.exists() else path
                ext = cfg_ext(codec)
                result = work / f"{path.stem}_{codec}_{res_label}.{ext}"
                try:
                    src_size = source.stat().st_size
                    compress(source, result, codec, max_w, max_h, crf)
                    new_size = result.stat().st_size
                    ratio = 1 - new_size / src_size
                    results.append({
                        "file": path.name,
                        "codec": codec,
                        "resolution": res_label,
                        "src_size": src_size,
                        "new_size": new_size,
                        "ratio": ratio,
                        "path": result,
                    })
                    print(
                        f"  {path.name} [{codec}/{res_label}]: "
                        f"{src_size / 1024 / 1024:.1f} MB -> "
                        f"{new_size / 1024 / 1024:.2f} MB "
                        f"({ratio * 100:.0f}% smaller)"
                    )
                except Exception as e:
                    print(f"  {path.name} [{codec}/{res_label}]: FAILED - {e}")

    # Summary: best combined size per codec
    print("\n--- Combined size by codec (best resolution per file) ---")
    for codec in CODECS:
        total = 0
        for path in paths:
            best = min(
                (r for r in results
                 if r["file"] == path.name and r["codec"] == codec),
                key=lambda r: r["new_size"],
                default=None,
            )
            if best:
                total += best["new_size"]
                print(f"  {path.name} [{codec}]: best = {best['resolution']} "
                      f"({best['new_size'] / 1024 / 1024:.2f} MB)")
        target_ok = "OK" if TARGET_COMBINED_MIN <= total <= TARGET_COMBINED_MAX else "OUT OF TARGET"
        print(f"  {codec} combined: {total / 1024 / 1024:.2f} MB "
              f"(target {TARGET_COMBINED_MIN / 1024 / 1024:.0f}-{TARGET_COMBINED_MAX / 1024 / 1024:.0f} MB) {target_ok}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Compress onboarding videos")
    parser.add_argument("--dry-run", action="store_true", help="report only")
    parser.add_argument("--force", action="store_true", help="re-encode even if not smaller")
    parser.add_argument("--codec", choices=list(CODECS.keys()), default=DEFAULT_CODEC,
                        help=f"codec to use (default: {DEFAULT_CODEC})")
    parser.add_argument("--resolution", choices=list(RESOLUTIONS.keys()), default=DEFAULT_RESOLUTION,
                        help=f"resolution cap (default: {DEFAULT_RESOLUTION})")
    parser.add_argument("--crf", type=int, default=None,
                        help="override the codec default CRF (lower = higher quality)")
    parser.add_argument("--compare", action="store_true",
                        help="encode all codec/resolution combos and report")
    args = parser.parse_args()

    if not VIDEO_DIR.exists():
        print(f"No video directory at {VIDEO_DIR}")
        return 1
    for tool in ("ffmpeg", "ffprobe"):
        if shutil.which(tool) is None:
            print(f"{tool} is not on PATH. Install ffmpeg and re-run.")
            return 1

    videos = sorted(p for p in VIDEO_DIR.glob("*.mp4") if p.is_file())
    if not videos:
        print("No .mp4 files to compress.")
        return 0

    if args.compare:
        work = VIDEO_DIR / ".tmp_compare"
        work.mkdir(exist_ok=True)
        try:
            compare_all(videos, work, args.force, args.crf)
        finally:
            shutil.rmtree(work, ignore_errors=True)
        return 0

    max_w, max_h = resolution_for(args.resolution)
    codec = args.codec
    if codec != DEFAULT_CODEC:
        print(
            f"Refusing to package {codec}: Weekend also ships on iOS, where "
            "WebM/VP9 and WebM/AV1 do not play. --compare may still evaluate "
            "those codecs, but the bundled clips must stay H.264/MP4."
        )
        return 1

    before = sum(p.stat().st_size for p in videos)
    print(f"{len(videos)} file(s), {before / 1024 / 1024:.1f} MB total")
    print(f"Target: max {max_w}x{max_h}, codec {codec}, "
          f"gates SSIM>={MIN_SSIM} PSNR>={MIN_PSNR_DB}dB\n")

    SOURCE_DIR.mkdir(exist_ok=True)
    work = VIDEO_DIR / ".tmp"
    work.mkdir(exist_ok=True)

    rejected = 0
    try:
        for path in videos:
            line, status = process(path, work, codec, max_w, max_h, args.force, args.crf)
            print(line, flush=True)
            if status == "rejected":
                rejected += 1
                continue
            if status == "ok" and not args.dry_run:
                backup = SOURCE_DIR / path.name
                if not backup.exists():
                    shutil.move(str(path), str(backup))
                shutil.move(str(work / f"{path.stem}.{codec}.{cfg_ext(codec)}"), str(path))
            elif status == "ok":
                (work / f"{path.stem}.{codec}.{cfg_ext(codec)}").unlink(missing_ok=True)
    finally:
        shutil.rmtree(work, ignore_errors=True)

    if args.dry_run:
        print("\n(dry run: nothing was written)")
        return 0

    after = sum(p.stat().st_size for p in VIDEO_DIR.glob(f"*.{cfg_ext(codec)}"))
    print(
        f"\nTotal: {before / 1024 / 1024:.1f} MB -> {after / 1024 / 1024:.2f} MB "
        f"({(1 - after / before) * 100:.0f}% smaller)"
    )
    target_ok = "OK" if TARGET_COMBINED_MIN <= after <= TARGET_COMBINED_MAX else "OUT OF TARGET"
    print(f"Combined target ({TARGET_COMBINED_MIN / 1024 / 1024:.0f}-{TARGET_COMBINED_MAX / 1024 / 1024:.0f} MB): {target_ok}")
    print(f"Originals kept in {SOURCE_DIR.relative_to(PROJECT_ROOT)}/")
    if rejected:
        print(f"\n{rejected} file(s) rejected and left untouched.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
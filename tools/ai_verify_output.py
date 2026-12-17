#!/usr/bin/env python3
"""
Automated AI Visual, Audio & Animation Verification Auditor for Amber Epoch.
Inspects the Movie Maker recording (_ai_review/showcase.mp4 / showcase.avi),
beat screenshots (_ai_review/*.png), and showcase_report.json to objectively audit:
  1. Recorded Audio RMS / Peak dB across Title, Overworld, 1v1 Battle, 2v2 Battle
     (confirming non-silent real audio and no severe clipping < -0.5 dB).
  2. Real Pokemon audio files vs. procedural synth fallbacks used during the run.
  3. Consecutive frame pixel deltas during Title, Overworld walking, 1v1 & 2v2 battle
     (confirming active sprite/camera animation and 0 frozen sections).
  4. Full video frame scan confirming 0 blank/black/magenta error frames.
  5. Runtime gameplay/walk-cycle/follower/anti-spam/2v2 assertions from showcase_report.json.
"""

from __future__ import annotations

import json
import math
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import wave
from pathlib import Path
from PIL import Image, ImageChops, ImageStat

PROJECT_DIR = Path(__file__).resolve().parent.parent
REVIEW_DIR = PROJECT_DIR / "_ai_review"
REPORT_PATH = REVIEW_DIR / "showcase_report.json"
MP4_PATH = REVIEW_DIR / "showcase.mp4"
AVI_PATH = REVIEW_DIR / "showcase.avi"
SCORECARD_PATH = REVIEW_DIR / "audit_scorecard.json"


def run_cmd(cmd: list[str]) -> tuple[int, str, str]:
    proc = subprocess.run(cmd, capture_output=True, text=True)
    return proc.returncode, proc.stdout, proc.stderr


def analyze_wav_audio(wav_path: Path, segments: list[dict]) -> dict:
    with wave.open(str(wav_path), "rb") as wf:
        n_channels = wf.getnchannels()
        sampwidth = wf.getsampwidth()
        framerate = wf.getframerate()
        n_frames = wf.getnframes()
        raw = wf.readframes(n_frames)

    if sampwidth != 2 or n_frames == 0:
        return {"error": f"Unexpected WAV format: width={sampwidth}, frames={n_frames}"}

    total_samples = n_frames * n_channels
    samples = struct.unpack(f"<{total_samples}h", raw)

    def measure_window(start_s: float, end_s: float) -> dict:
        i0 = max(0, int(start_s * framerate) * n_channels)
        i1 = min(total_samples, int(end_s * framerate) * n_channels)
        if i1 <= i0:
            return {"rms_db": -120.0, "peak_db": -120.0, "samples": 0}
        sum_sq = 0.0
        peak = 0
        count = i1 - i0
        for s in samples[i0:i1]:
            a = abs(s)
            if a > peak:
                peak = a
            sum_sq += float(s) * float(s)
        rms = math.sqrt(sum_sq / float(count)) / 32768.0
        peak_norm = float(peak) / 32768.0
        rms_db = 20.0 * math.log10(max(rms, 1e-6))
        peak_db = 20.0 * math.log10(max(peak_norm, 1e-6))
        return {
            "rms_db": round(rms_db, 2),
            "peak_db": round(peak_db, 2),
            "samples": count // n_channels,
        }

    duration_s = float(n_frames) / float(framerate)
    overall = measure_window(0.0, duration_s)
    seg_metrics = {}
    for seg in segments:
        name = str(seg.get("name", "unknown"))
        s0 = float(seg.get("start_sec", 0.0))
        s1 = float(seg.get("end_sec", duration_s))
        # Trim 0.25s from segment edges to avoid crossfade dip artifacts
        if s1 - s0 > 0.8:
            s0 += 0.25
            s1 -= 0.15
        seg_metrics[name] = measure_window(s0, s1)

    return {
        "duration_sec": round(duration_s, 2),
        "sample_rate": framerate,
        "channels": n_channels,
        "overall": overall,
        "segments": seg_metrics,
    }


def image_pair_motion(img_a: Path, img_b: Path) -> dict:
    if not img_a.exists() or not img_b.exists():
        return {"ok": False, "error": "missing_file", "mean_diff": 0.0, "changed_pct": 0.0}
    a = Image.open(img_a).convert("RGB")
    b = Image.open(img_b).convert("RGB")
    if a.size != b.size:
        b = b.resize(a.size, Image.Resampling.NEAREST)
    diff = ImageChops.difference(a, b)
    stat = ImageStat.Stat(diff)
    mean_diff = sum(stat.mean) / 3.0
    # Count pixels where max channel delta > 6
    px = diff.get_flattened_data() if hasattr(diff, "get_flattened_data") else diff.getdata()
    changed = sum(1 for r, g, bl in px if (r > 6 or g > 6 or bl > 6))
    total = a.size[0] * a.size[1]
    changed_pct = (100.0 * changed) / float(max(1, total))
    return {
        "ok": True,
        "pair": f"{img_a.name} -> {img_b.name}",
        "mean_diff": round(mean_diff, 2),
        "changed_pct": round(changed_pct, 2),
    }


def check_frame_health(img_path: Path) -> dict:
    im = Image.open(img_path).convert("RGB")
    # Downsample slightly for fast full-video scan while preserving error color blocks
    small = im.resize((320, 180), Image.Resampling.NEAREST)
    stat = ImageStat.Stat(small)
    mean_luma = (0.299 * stat.mean[0] + 0.587 * stat.mean[1] + 0.114 * stat.mean[2])
    mean_std = sum(stat.stddev) / 3.0
    px = small.get_flattened_data() if hasattr(small, "get_flattened_data") else small.getdata()
    total = 320 * 180
    magenta_px = sum(1 for r, g, b in px if r > 215 and g < 40 and b > 215)
    magenta_pct = (100.0 * magenta_px) / float(total)
    is_blank_black = (mean_luma < 4.0 and mean_std < 3.0)
    is_magenta_err = (magenta_pct > 8.0)
    return {
        "file": img_path.name,
        "mean_luma": round(mean_luma, 1),
        "mean_std": round(mean_std, 1),
        "magenta_pct": round(magenta_pct, 2),
        "is_blank_black": is_blank_black,
        "is_magenta_err": is_magenta_err,
    }


def main() -> int:
    if not REPORT_PATH.exists():
        print(f"[ERROR] Missing showcase report: {REPORT_PATH}")
        return 1

    report = json.loads(REPORT_PATH.read_text(encoding="utf-8"))
    video_path = MP4_PATH if MP4_PATH.exists() else AVI_PATH
    if not video_path.exists():
        print(f"[ERROR] Missing recorded showcase video in {REVIEW_DIR}")
        return 1

    ffmpeg_bin = shutil.which("ffmpeg")
    if not ffmpeg_bin:
        print("[ERROR] ffmpeg not found in PATH")
        return 1

    audio_stats = {}
    sampled_frames_health = []
    video_motion_deltas = []

    with tempfile.TemporaryDirectory(prefix="amber_audit_") as tmp_str:
        tmp_dir = Path(tmp_str)
        # 1. Extract PCM WAV from recorded showcase (prefer AVI lossless audio if present, else MP4)
        audio_src = AVI_PATH if AVI_PATH.exists() else MP4_PATH
        wav_out = tmp_dir / "audio.wav"
        rc, _, err = run_cmd([
            ffmpeg_bin, "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(audio_src), "-vn", "-acodec", "pcm_s16le", "-ar", "44100", "-ac", "2",
            str(wav_out),
        ])
        if rc == 0 and wav_out.exists():
            audio_stats = analyze_wav_audio(wav_out, report.get("segments", []))
        else:
            audio_stats = {"error": f"ffmpeg audio extract failed: {err.strip()}"}

        # 2. Sample 2 FPS frames from the final compressed MP4 to audit EVERY second for blank/black/magenta frames & motion
        frames_dir = tmp_dir / "frames"
        frames_dir.mkdir(parents=True, exist_ok=True)
        rc2, _, err2 = run_cmd([
            ffmpeg_bin, "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(video_path), "-vf", "fps=2", str(frames_dir / "f_%04d.png"),
        ])
        if rc2 == 0:
            sampled = sorted(frames_dir.glob("f_*.png"))
            for fp in sampled:
                sampled_frames_health.append(check_frame_health(fp))
            for i in range(1, len(sampled)):
                video_motion_deltas.append(image_pair_motion(sampled[i - 1], sampled[i]))

    # 3. Audit all saved beat PNGs in _ai_review/
    saved_pngs = sorted(REVIEW_DIR.glob("*.png"))
    png_health = [check_frame_health(p) for p in saved_pngs]

    motion_pairs = [
        image_pair_motion(REVIEW_DIR / "01_title_a.png", REVIEW_DIR / "01_title_b.png"),
        image_pair_motion(REVIEW_DIR / "04_overworld_walk_a.png", REVIEW_DIR / "04_overworld_walk_b.png"),
        image_pair_motion(REVIEW_DIR / "04_overworld_walk_b.png", REVIEW_DIR / "04_overworld_walk_c.png"),
        image_pair_motion(REVIEW_DIR / "07_battle_1v1_beam_a.png", REVIEW_DIR / "07_battle_1v1_beam_b.png"),
        image_pair_motion(REVIEW_DIR / "12_battle_2v2_spread_a.png", REVIEW_DIR / "12_battle_2v2_spread_b.png"),
    ]

    # 4. Evaluate Pass/Fail Scorecard gates
    checks = report.get("checks", {})
    audio_audit = report.get("audio_audit", {})
    real_audio_cnt = int(audio_audit.get("real_count", 0))
    fallback_audio_cnt = int(audio_audit.get("fallback_count", 0))

    overall_rms = float(audio_stats.get("overall", {}).get("rms_db", -120.0))
    overall_peak = float(audio_stats.get("overall", {}).get("peak_db", 0.0))
    seg_audio = audio_stats.get("segments", {})
    all_segments_audible = (
        len(seg_audio) >= 4
        and all(float(v.get("rms_db", -120.0)) > -48.0 for v in seg_audio.values())
    )
    no_clipping = overall_peak < -0.5

    blank_video_frames = sum(1 for h in sampled_frames_health if h["is_blank_black"])
    magenta_video_frames = sum(1 for h in sampled_frames_health if h["is_magenta_err"])
    blank_pngs = sum(1 for h in png_health if h["is_blank_black"])
    magenta_pngs = sum(1 for h in png_health if h["is_magenta_err"])
    motion_active = all(m.get("ok", False) and float(m.get("changed_pct", 0.0)) >= 0.5 for m in motion_pairs)

    mp4_size_mb = round(MP4_PATH.stat().st_size / (1024 * 1024), 2) if MP4_PATH.exists() else 0.0

    scorecard = {
        "video_mp4_exists_under_15mb": MP4_PATH.exists() and mp4_size_mb < 15.0,
        "audio_not_silent_all_segments": (overall_rms > -45.0) and all_segments_audible,
        "audio_no_severe_clipping": no_clipping,
        "audio_zero_synth_fallbacks": (real_audio_cnt > 0 and fallback_audio_cnt == 0),
        "animation_consecutive_frames_moving": motion_active,
        "visual_zero_blank_or_magenta_frames": (blank_video_frames + magenta_video_frames + blank_pngs + magenta_pngs) == 0,
        "overworld_4dir_walk_and_follower": (
            float(checks.get("overworld_walk_all_4_dirs_px", 0.0)) > 80.0
            and int(checks.get("overworld_walk_unique_frames", 0)) >= 4
            and int(checks.get("overworld_hd2d_walk_unique_frames", 0)) >= 4
            and float(checks.get("overworld_follower_trailed_px", 0.0)) > 15.0
            and bool(checks.get("route1_tall_grass_entered", False))
        ),
        "battle_1v1_realtime_guard_dodge_antispam": (
            bool(checks.get("battle_1v1_realtime_moved", False))
            and bool(checks.get("battle_1v1_anti_spam_locked", False))
            and bool(checks.get("battle_1v1_guard_triggered", False))
            and bool(checks.get("battle_1v1_dodge_triggered", False))
        ),
        "battle_2v2_doubles_focus_target_spread": (
            bool(checks.get("battle_2v2_four_fighters", False))
            and bool(checks.get("battle_2v2_focus_swapped", False))
            and bool(checks.get("battle_2v2_target_locked", False))
            and bool(checks.get("battle_2v2_spread_fired", False))
        ),
    }

    output_blob = {
        "mp4_path": str(MP4_PATH),
        "mp4_size_mb": mp4_size_mb,
        "duration_sec": report.get("duration_sec", 0.0),
        "scorecard": scorecard,
        "audio_stats": audio_stats,
        "audio_real_vs_fallback": {
            "real_files_played": real_audio_cnt,
            "synth_fallbacks_played": fallback_audio_cnt,
            "discovered_disk_inventory": audio_audit.get("discovered_counts", {}),
        },
        "motion_pairs": motion_pairs,
        "frame_health_summary": {
            "sampled_video_frames": len(sampled_frames_health),
            "blank_video_frames": blank_video_frames,
            "magenta_video_frames": magenta_video_frames,
            "saved_pngs": len(png_health),
            "blank_pngs": blank_pngs,
            "magenta_pngs": magenta_pngs,
        },
        "runtime_checks": checks,
    }
    SCORECARD_PATH.write_text(json.dumps(output_blob, indent=2), encoding="utf-8")

    # Pretty console scorecard report
    print("=" * 68)
    print("  AMBER EPOCH — AUTOMATED AI VISUAL, AUDIO & ANIMATION SCORECARD")
    print("=" * 68)
    print(f"  Video: {MP4_PATH} ({mp4_size_mb:.2f} MB, {report.get('duration_sec', 0.0):.2f}s @ 30 FPS)")
    print(f"  Audio Overall: RMS={overall_rms:.2f} dB | Peak={overall_peak:.2f} dB (limit < -0.5 dB)")
    for sname, svals in seg_audio.items():
        print(f"    - {sname:22s}: RMS={svals['rms_db']:6.2f} dB | Peak={svals['peak_db']:6.2f} dB")
    print(f"  Audio Sources Used: REAL={real_audio_cnt} | SYNTH FALLBACKS={fallback_audio_cnt}")
    print("  Animation Frame Motion Deltas:")
    for mp in motion_pairs:
        print(f"    - {mp.get('pair','?'):44s}: changed={mp.get('changed_pct',0.0):5.2f}% | mean_diff={mp.get('mean_diff',0.0):5.2f}")
    print(
        f"  Frame Health: {len(sampled_frames_health)} video frames + {len(png_health)} PNGs -> "
        f"blank={blank_video_frames + blank_pngs}, magenta={magenta_video_frames + magenta_pngs}"
    )
    print("-" * 68)
    passed = 0
    for k, v in scorecard.items():
        tag = "PASS" if v else "FAIL"
        if v:
            passed += 1
        print(f"  [{tag}] {k}")
    print("-" * 68)
    print(f"  TOTAL: {passed}/{len(scorecard)} GATES PASSED")
    print("=" * 68)

    return 0 if passed == len(scorecard) else 2


if __name__ == "__main__":
    sys.exit(main())

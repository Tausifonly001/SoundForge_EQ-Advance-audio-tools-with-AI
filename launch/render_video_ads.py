"""
SoundForge EQ — Zero-Budget Broadcast-Grade Video Ad Renderer (₹0, Zero Watermark).
Renders 3 upload-ready MP4 ads using:
  - Photorealistic studio IEM hero image (launch/ads/raw/hero_iems_dark.jpg)
  - Real Xiaomi Android 17 device screenshots (launch/assets/screenshots/*.png)
  - Exact SoundForge EQ vector-rendered logo (launch/assets/icon-512-rounded.png)
  - Original synthesized copyright-free studio ambient soundtrack (NumPy + SciPy)
  - Direct H.264 + AAC encoding via imageio_ffmpeg (1080x1920 & 1080x1080, 30 fps)
"""
from __future__ import annotations

import math
import subprocess
import tempfile
import wave
from pathlib import Path

import imageio_ffmpeg
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent
ADS = ROOT / "ads"
RAW = ADS / "raw"
SHOTS = ROOT / "assets" / "screenshots"
ICON_PATH = ROOT / "assets" / "icon-512-rounded.png"
ADS.mkdir(parents=True, exist_ok=True)

FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()
FPS = 30

# Brand palette (exact Cyan-Slate tokens)
BG_DARK = (9, 11, 16)
CARD_DARK = (17, 21, 32)
CYAN = (45, 212, 191)
SKY = (56, 189, 248)
INDIGO = (129, 140, 248)
WHITE = (241, 245, 249)
MUTED = (148, 163, 184)

FONT_BOLD = r"C:\Windows\Fonts\segoeuib.ttf"
FONT_SEMI = r"C:\Windows\Fonts\seguisb.ttf"
FONT_REG = r"C:\Windows\Fonts\segoeui.ttf"


def font(path: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(path, size)


def ease_out_cubic(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return 1.0 - (1.0 - t) ** 3


def ease_in_out(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def make_studio_audio(duration_sec: float, out_wav: Path, bpm: float = 112.0) -> None:
    """Synthesizes a clean, royalty-free, stereo electronic ambient pulse (44.1 kHz)."""
    sr = 44100
    n = int(sr * duration_sec)
    t = np.arange(n, dtype=np.float32) / sr
    beat = 60.0 / bpm

    # Smooth warm pad chord (A minor 9: A2, E3, G3, B3, C4) with slow breathing LFO
    lfo = 0.55 + 0.45 * np.sin(2 * np.pi * (t / (beat * 8.0)))
    freqs_l = [110.0, 164.81, 196.0, 246.94]
    freqs_r = [110.35, 165.15, 195.65, 261.63]
    pad_l = sum(np.sin(2 * np.pi * f * t) for f in freqs_l) / len(freqs_l) * 0.14 * lfo
    pad_r = sum(np.sin(2 * np.pi * f * t) for f in freqs_r) / len(freqs_r) * 0.14 * lfo

    # Clean sub-bass kick pulse on beats (punchy, audiophile warmth, no clipping)
    phase = np.mod(t, beat)
    kick_env = np.exp(-phase * 14.0) * (t < duration_sec - 0.8)
    kick_freq = 48.0 + 72.0 * np.exp(-phase * 28.0)
    kick = np.sin(2 * np.pi * np.cumsum(kick_freq) / sr) * kick_env * 0.34

    # Crisp subtle offbeat hat shimmer
    rng = np.random.default_rng(42)
    noise = rng.standard_normal(n).astype(np.float32)
    # simple high-pass diff
    hp = np.concatenate([[0.0], np.diff(noise)]) * 0.4
    hat_phase = np.mod(t + beat * 0.5, beat)
    hat_env = np.exp(-hat_phase * 55.0) * (t > 0.4) * (t < duration_sec - 1.2)
    hat = hp * hat_env * 0.08

    # Soft master fade-in / fade-out
    fade_in = np.clip(t / 0.4, 0.0, 1.0)
    fade_out = np.clip((duration_sec - t) / 1.1, 0.0, 1.0)
    env = fade_in * fade_out

    left = np.tanh((pad_l + kick + hat) * env * 1.15) * 0.72
    right = np.tanh((pad_r + kick + hat * 0.92) * env * 1.15) * 0.72
    stereo = np.stack([left, right], axis=1)
    pcm = (np.clip(stereo, -1.0, 1.0) * 32767.0).astype(np.int16)

    with wave.open(str(out_wav), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())


def make_gradient_bg(w: int, h: int) -> Image.Image:
    """Rich Cyan-Slate studio background with subtle grid & radial glows."""
    y = np.linspace(0, 1, h, dtype=np.float32)[:, None]
    x = np.linspace(0, 1, w, dtype=np.float32)[None, :]
    g1 = np.exp(-(((x - 0.18) ** 2) / 0.18 + ((y - 0.22) ** 2) / 0.18))
    g2 = np.exp(-(((x - 0.85) ** 2) / 0.20 + ((y - 0.78) ** 2) / 0.20))
    r = np.clip(BG_DARK[0] + g1 * 14 + g2 * 10 + (1 - y) * 8, 0, 255)
    g = np.clip(BG_DARK[1] + g1 * 58 + g2 * 40 + (1 - y) * 12, 0, 255)
    b = np.clip(BG_DARK[2] + g1 * 55 + g2 * 70 + (1 - y) * 20, 0, 255)
    arr = np.stack([r, g, b], axis=-1).astype(np.uint8)
    img = Image.fromarray(arr, mode="RGB")
    draw = ImageDraw.Draw(img, "RGBA")
    step = 64
    for gx in range(0, w, step):
        draw.line([(gx, 0), (gx, h)], fill=(56, 189, 248, 12), width=1)
    for gy in range(0, h, step):
        draw.line([(0, gy), (w, gy)], fill=(56, 189, 248, 12), width=1)
    return img


def make_phone_mockup(shot_path: Path, screen_h: int) -> Image.Image:
    """Wraps a REAL Android screenshot inside a clean dark anodized bezel with subtle cyan glow."""
    shot = Image.open(shot_path).convert("RGB")
    screen_w = int(round(shot.width * (screen_h / shot.height)))
    shot = shot.resize((screen_w, screen_h), Image.Resampling.LANCZOS)

    bezel = 16
    pad_glow = 36
    pw, ph = screen_w + bezel * 2, screen_h + bezel * 2
    canvas = Image.new("RGBA", (pw + pad_glow * 2, ph + pad_glow * 2), (0, 0, 0, 0))

    # Subtle outer cyan halo
    glow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.rounded_rectangle(
        [pad_glow - 6, pad_glow - 6, pad_glow + pw + 6, pad_glow + ph + 6],
        radius=58,
        fill=(45, 212, 191, 48),
    )
    glow = glow.filter(ImageFilter.GaussianBlur(22))
    canvas.alpha_composite(glow)

    # Outer metal frame
    d = ImageDraw.Draw(canvas)
    d.rounded_rectangle(
        [pad_glow, pad_glow, pad_glow + pw, pad_glow + ph],
        radius=50,
        fill=(14, 18, 28, 255),
        outline=(65, 84, 110, 220),
        width=3,
    )

    # Rounded clipped screen
    mask = Image.new("L", (screen_w, screen_h), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, screen_w, screen_h], radius=38, fill=255)
    canvas.paste(shot, (pad_glow + bezel, pad_glow + bezel), mask)
    return canvas


def draw_centered_text(draw: ImageDraw.ImageDraw, cx: int, y: int, text: str, fnt: ImageFont.FreeTypeFont, color, stroke_w=0):
    bbox = draw.textbbox((0, 0), text, font=fnt)
    tw = bbox[2] - bbox[0]
    draw.text((cx - tw // 2, y), text, font=fnt, fill=color, stroke_width=stroke_w, stroke_fill=(9, 11, 16))


def load_clean_rounded_icon(size: int) -> Image.Image:
    """Loads square icon-512.png and applies a razor-sharp transparent rounded-rect alpha mask."""
    sq = Image.open(ROOT / "assets" / "icon-512.png").convert("RGBA").resize((size, size), Image.Resampling.LANCZOS)
    mask = Image.new("L", (size, size), 0)
    radius = int(size * 0.22)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size - 1, size - 1], radius=radius, fill=255)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(sq, (0, 0), mask)
    ImageDraw.Draw(out).rounded_rectangle([1, 1, size - 2, size - 2], radius=radius, outline=(45, 212, 191, 120), width=max(2, size // 80))
    return out


def draw_pill(draw: ImageDraw.ImageDraw, cx: int, y: int, text: str, fnt: ImageFont.FreeTypeFont, border_rgb=CYAN, text_rgb=CYAN):
    bbox = draw.textbbox((0, 0), text, font=fnt)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    px, py = 28, 13
    x0, y0 = cx - tw // 2 - px, y
    x1, y1 = cx + tw // 2 + px, y + th + py * 2
    # Solid dark-tinted studio fill guarantees high contrast on every frame without alpha bugs
    tint_bg = (
        int(BG_DARK[0] * 0.80 + border_rgb[0] * 0.20),
        int(BG_DARK[1] * 0.80 + border_rgb[1] * 0.20),
        int(BG_DARK[2] * 0.80 + border_rgb[2] * 0.20),
        255,
    )
    draw.rounded_rectangle([x0, y0, x1, y1], radius=(y1 - y0) // 2, fill=tint_bg, outline=(*border_rgb, 235), width=3)
    draw.text((cx - tw // 2, y + py - bbox[1]), text, font=fnt, fill=(*text_rgb, 255))


def draw_eq_bars(draw: ImageDraw.ImageDraw, cx: int, cy: int, t: float, width: int = 340, max_h: int = 120, n: int = 15):
    gap = width // n
    start_x = cx - (n * gap) // 2 + gap // 2
    for i in range(n):
        phase = t * 5.2 + i * 0.55
        dist = abs(i - (n - 1) / 2.0) / ((n - 1) / 2.0)
        amp = (0.35 + 0.65 * (1.0 - dist * 0.55)) * (0.45 + 0.55 * abs(math.sin(phase)))
        bh = max(14, int(max_h * amp))
        col = CYAN if i % 3 == 1 else (SKY if i % 3 == 2 else WHITE)
        x = start_x + i * gap
        draw.line([(x, cy - bh // 2), (x, cy + bh // 2)], fill=(*col, 225), width=max(6, gap // 2))


def draw_progress_bar(draw: ImageDraw.ImageDraw, w: int, h: int, frac: float):
    margin = 48
    y = h - 54
    draw.rounded_rectangle([margin, y, w - margin, y + 6], radius=3, fill=(255, 255, 255, 38))
    x_end = margin + int((w - margin * 2) * max(0.0, min(1.0, frac)))
    if x_end > margin:
        draw.rounded_rectangle([margin, y, x_end, y + 6], radius=3, fill=(*CYAN, 235))


def open_ffmpeg_writer(out_mp4: Path, w: int, h: int, wav_path: Path):
    cmd = [
        FFMPEG, "-y",
        "-f", "rawvideo", "-vcodec", "rawvideo",
        "-s", f"{w}x{h}", "-pix_fmt", "rgb24", "-r", str(FPS),
        "-i", "-",
        "-i", str(wav_path),
        "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p",
        "-c:a", "aac", "-b:a", "192k", "-shortest",
        "-movflags", "+faststart",
        str(out_mp4),
    ]
    return subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def render_vertical_ad(out_mp4: Path, scenes: list[dict], hero_path: Path, cta_lines: tuple[str, str, str], bpm: float = 112.0):
    W, H = 1080, 1920
    total_sec = sum(s["dur"] for s in scenes)
    total_frames = int(round(total_sec * FPS))

    bg_base = make_gradient_bg(W, H)
    hero_src = Image.open(hero_path).convert("RGB")
    icon_img = load_clean_rounded_icon(240)

    # Pre-cache phone mockups for crisp speed
    phones = {}
    for s in scenes:
        if "shot" in s and s["shot"] not in phones:
            phones[s["shot"]] = make_phone_mockup(SHOTS / s["shot"], screen_h=1120)

    f_pill = font(FONT_BOLD, 28)
    f_h1 = font(FONT_BOLD, 70)
    f_h1_sm = font(FONT_BOLD, 60)
    f_sub = font(FONT_SEMI, 38)
    f_cta = font(FONT_BOLD, 80)
    f_cta_sub = font(FONT_SEMI, 36)
    f_small = font(FONT_SEMI, 30)

    with tempfile.TemporaryDirectory() as td:
        wav = Path(td) / "audio.wav"
        make_studio_audio(total_sec, wav, bpm=bpm)
        proc = open_ffmpeg_writer(out_mp4, W, H, wav)
        assert proc.stdin is not None

        cum = 0.0
        for s in scenes:
            s["_start"] = cum
            cum += s["dur"]
            s["_end"] = cum

        for fi in range(total_frames):
            t = fi / FPS
            scene = next((s for s in scenes if s["_start"] <= t < s["_end"]), scenes[-1])
            lt = t - scene["_start"]
            p = lt / scene["dur"]
            enter = ease_out_cubic(min(1.0, lt / 0.45))

            if scene["type"] == "hero":
                # Smooth Ken Burns zoom on real photorealistic IEM macro
                zoom = 1.0 + 0.09 * ease_in_out(p)
                crop_w = hero_src.width / zoom
                crop_h = hero_src.height / zoom
                cx0 = (hero_src.width - crop_w) / 2
                cy0 = (hero_src.height - crop_h) / 2
                frame = hero_src.crop((cx0, cy0, cx0 + crop_w, cy0 + crop_h)).resize((W, H), Image.Resampling.LANCZOS).convert("RGBA")
                # Dark top/bottom scrim for razor-sharp contrast
                ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
                od = ImageDraw.Draw(ov)
                od.rectangle([0, 0, W, 680], fill=(9, 11, 16, 175))
                od.rectangle([0, 1260, W, H], fill=(9, 11, 16, 195))
                frame.alpha_composite(ov)
                draw = ImageDraw.Draw(frame, "RGBA")
                y_off = int((1.0 - enter) * 40)
                draw_pill(draw, W // 2, 180 + y_off, scene["pill"], f_pill)
                draw_centered_text(draw, W // 2, 290 + y_off, scene["h1a"], f_h1, WHITE)
                draw_centered_text(draw, W // 2, 380 + y_off, scene["h1b"], f_h1, CYAN)
                draw_centered_text(draw, W // 2, 495 + y_off, scene["sub"], f_sub, MUTED)
                draw_eq_bars(draw, W // 2, 1450, t, width=520, max_h=140, n=19)
                draw_centered_text(draw, W // 2, 1590, scene["footer"], f_small, WHITE)

            elif scene["type"] == "phone":
                frame = bg_base.copy().convert("RGBA")
                draw = ImageDraw.Draw(frame, "RGBA")
                y_off = int((1.0 - enter) * 46)
                draw_pill(draw, W // 2, 110 + y_off, scene["pill"], f_pill, border_rgb=scene.get("accent", CYAN), text_rgb=scene.get("accent", CYAN))
                draw_centered_text(draw, W // 2, 200 + y_off, scene["h1"], f_h1_sm, WHITE)
                draw_centered_text(draw, W // 2, 286 + y_off, scene["sub"], f_sub, scene.get("accent", SKY))

                phone = phones[scene["shot"]]
                float_y = int(math.sin(t * 2.2) * 8)
                slide_y = int((1.0 - enter) * 140)
                # Subtle micro-zoom
                px = (W - phone.width) // 2
                py = 405 + slide_y + float_y
                frame.alpha_composite(phone, (px, py))

                # Bottom highlight badge
                draw.rounded_rectangle([96, 1690, W - 96, 1804], radius=28, fill=(17, 21, 32, 232), outline=(*CYAN, 115), width=2)
                draw_centered_text(draw, W // 2, 1723, scene["badge"], f_small, WHITE)

            elif scene["type"] == "cta":
                frame = bg_base.copy().convert("RGBA")
                draw = ImageDraw.Draw(frame, "RGBA")
                # Subtle breathing glow ring
                r_pulse = int(175 + math.sin(t * 4.0) * 14)
                draw.ellipse([W // 2 - r_pulse, 500 - r_pulse, W // 2 + r_pulse, 500 + r_pulse], outline=(*CYAN, 95), width=4)
                frame.alpha_composite(icon_img, (W // 2 - 120, 500 - 120))
                y_off = int((1.0 - enter) * 38)
                draw_centered_text(draw, W // 2, 700 + y_off, "SoundForge EQ", f_cta, WHITE)
                draw_pill(draw, W // 2, 825 + y_off, cta_lines[0], f_pill)
                draw_eq_bars(draw, W // 2, 1060, t, width=560, max_h=150, n=21)
                draw_centered_text(draw, W // 2, 1210, cta_lines[1], f_sub, SKY)
                # CTA button pill
                draw.rounded_rectangle([120, 1340, W - 120, 1468], radius=34, fill=(*CYAN, 255))
                draw_centered_text(draw, W // 2, 1378, cta_lines[2], font(FONT_BOLD, 42), BG_DARK)
                draw_centered_text(draw, W // 2, 1520, "Android 8.0+  •  Target API 36  •  SHA-256 Verified", f_small, MUTED)
                draw_centered_text(draw, W // 2, 1590, "tausifonly001.itch.io/soundforge-eq", font(FONT_SEMI, 28), WHITE)

            draw_progress_bar(draw, W, H, t / total_sec)
            proc.stdin.write(frame.convert("RGB").tobytes())

        proc.stdin.close()
        ret = proc.wait()
        if ret != 0:
            raise RuntimeError(f"ffmpeg failed with code {ret} for {out_mp4.name}")
    print(f"OK  {out_mp4.name} ({total_sec:.1f}s, {out_mp4.stat().st_size // 1024} KB)")


def render_square_ad(out_mp4: Path):
    """1080x1080 1:1 feed ad (X / LinkedIn / Instagram Feed / Product Hunt)."""
    W, H = 1080, 1080
    scenes = [
        {"dur": 3.5, "shot": "06-eq-active.png", "pill": "NO ROOT • NO ADS", "h1": "Studio EQ", "h2": "On Android", "sub": "PreEQ + PostEQ + Limiter\n7 / 10 / 12 / 31 / 35 Bands"},
        {"dur": 3.5, "shot": "03-dynamics-mbc.png", "pill": "HARDWARE DSP", "h1": "3-Band MBC", "h2": "& Limiter", "sub": "Tight sub-bass & zero clipping\nAndroid DynamicsProcessing"},
        {"dur": 3.5, "shot": "05-presets-autoeq.png", "pill": "18 BRANDS", "h1": "30 Offline", "h2": "AutoEQ", "sub": "Sony, KZ, Moondrop, OnePlus,\nJBL, Samsung, Realme & more"},
        {"dur": 4.0, "shot": "07-gaming-mode.png", "pill": "GAMING MODE", "h1": "Low-Latency", "h2": "5 / 10 / 20 ms", "sub": "Or Direct Zero-DSP Mode\nFREE • itch.io & GitHub"},
    ]
    total_sec = sum(s["dur"] for s in scenes)
    total_frames = int(round(total_sec * FPS))
    bg = make_gradient_bg(W, H)
    icon_sm = load_clean_rounded_icon(92)
    phones = {s["shot"]: make_phone_mockup(SHOTS / s["shot"], screen_h=840) for s in scenes}

    f_brand = font(FONT_BOLD, 34)
    f_pill = font(FONT_BOLD, 22)
    f_h1 = font(FONT_BOLD, 74)
    f_sub = font(FONT_SEMI, 28)
    f_cta = font(FONT_BOLD, 28)

    with tempfile.TemporaryDirectory() as td:
        wav = Path(td) / "sq.wav"
        make_studio_audio(total_sec, wav, bpm=110.0)
        proc = open_ffmpeg_writer(out_mp4, W, H, wav)
        assert proc.stdin is not None
        cum = 0.0
        for s in scenes:
            s["_start"], s["_end"] = cum, cum + s["dur"]
            cum += s["dur"]

        for fi in range(total_frames):
            t = fi / FPS
            s = next((x for x in scenes if x["_start"] <= t < x["_end"]), scenes[-1])
            lt = t - s["_start"]
            enter = ease_out_cubic(min(1.0, lt / 0.45))
            frame = bg.copy().convert("RGBA")
            frame.alpha_composite(icon_sm, (68, 72))
            draw = ImageDraw.Draw(frame, "RGBA")
            draw.text((178, 86), "SoundForge EQ", font=f_brand, fill=WHITE)
            draw.text((178, 128), "v1.0.0  •  Zero Trackers", font=font(FONT_REG, 22), fill=MUTED)

            # Pill left
            tx = 72
            py_off = int((1.0 - enter) * 28)
            bbox = draw.textbbox((0, 0), s["pill"], font=f_pill)
            pw = bbox[2] - bbox[0] + 36
            draw.rounded_rectangle([tx, 250 + py_off, tx + pw, 294 + py_off], radius=22, fill=(16, 51, 51, 255), outline=(*CYAN, 235), width=3)
            draw.text((tx + 18, 258 + py_off), s["pill"], font=f_pill, fill=(*CYAN, 255))

            draw.text((tx, 330 + py_off), s["h1"], font=f_h1, fill=WHITE)
            draw.text((tx, 412 + py_off), s["h2"], font=f_h1, fill=CYAN)
            draw.multiline_text((tx, 526 + py_off), s["sub"], font=f_sub, fill=MUTED, spacing=12)

            draw_eq_bars(draw, tx + 190, 725, t, width=360, max_h=78, n=13)

            draw.rounded_rectangle([tx, 845, tx + 430, 916], radius=22, fill=(*CYAN, 255))
            draw.text((tx + 34, 861), "FREE APK  •  SHA-256", font=f_cta, fill=BG_DARK)
            draw.text((tx, 940), "GitHub Releases  •  itch.io", font=font(FONT_SEMI, 24), fill=WHITE)

            # Right phone mockup
            phone = phones[s["shot"]]
            px = W - phone.width - 36 + int((1.0 - enter) * 90)
            py = (H - phone.height) // 2 + int(math.sin(t * 2.0) * 6)
            frame.alpha_composite(phone, (px, py))

            draw_progress_bar(draw, W, H, t / total_sec)
            proc.stdin.write(frame.convert("RGB").tobytes())

        proc.stdin.close()
        ret = proc.wait()
        if ret != 0:
            raise RuntimeError(f"ffmpeg failed with code {ret} for {out_mp4.name}")
    print(f"OK  {out_mp4.name} ({total_sec:.1f}s, {out_mp4.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    hero = RAW / "hero_iems_dark.jpg"

    ad1_scenes = [
        {"type": "hero", "dur": 3.2, "pill": "SOUND FORGE EQ v1.0.0", "h1a": "STOP PAYING FOR", "h1b": "AD-FILLED EQ APPS", "sub": "No Root  •  Zero Ads  •  Zero Trackers", "footer": "Studio-Grade Android Audio DSP"},
        {"type": "phone", "dur": 3.1, "shot": "06-eq-active.png", "pill": "SYSTEM-WIDE DSP", "accent": CYAN, "h1": "7 to 35 EQ Bands", "sub": "PreEQ • PostEQ • L/R Split • A/B", "badge": "Android DynamicsProcessing • Real App UI"},
        {"type": "phone", "dur": 2.9, "shot": "02-bass-console.png", "pill": "POWER & LOW END", "accent": SKY, "h1": "Bass Tuner Pro", "sub": "Sub Shelf & Punch Peak Shaping", "badge": "Independent -24 dB to +24 dB Control"},
        {"type": "phone", "dur": 2.8, "shot": "03-dynamics-mbc.png", "pill": "STUDIO PROTECTION", "accent": CYAN, "h1": "3-Band MBC + Limiter", "sub": "Adjustable Crossovers • Zero Clipping", "badge": "Safety Brickwall Limiter Ceiling"},
        {"type": "phone", "dur": 2.9, "shot": "05-presets-autoeq.png", "pill": "OFFLINE CATALOG", "accent": SKY, "h1": "30 AutoEQ Profiles", "sub": "Sony, KZ, Moondrop, OnePlus & More", "badge": "18 Brands  •  Backup & APO Export"},
        {"type": "phone", "dur": 2.7, "shot": "04-routes-diagnostics.png", "pill": "SMART & PRIVATE", "accent": INDIGO, "h1": "3 Themes + BYOK AI", "sub": "English & Hinglish • AES-256-GCM", "badge": "Route Auto-Switch • Zero Accounts"},
        {"type": "cta", "dur": 3.2},
    ]
    render_vertical_ad(
        ADS / "SoundForge_EQ_Ad1_Flagship_EN_1080x1920.mp4",
        ad1_scenes, hero,
        ("100% FREE  •  ZERO ADS", "GitHub Releases  •  itch.io  •  Web Studio", "DOWNLOAD NOW"),
        bpm=112.0,
    )

    ad2_scenes = [
        {"type": "hero", "dur": 3.0, "pill": "INDIA  •  ZERO BUDGET LAUNCH", "h1a": "SASTE EARBUDS", "h1b": "STUDIO SOUND!", "sub": "Bina Root  •  Zero Ads  •  Bilkul Free", "footer": "SoundForge EQ v1.0.0"},
        {"type": "phone", "dur": 3.2, "shot": "07-gaming-mode.png", "pill": "GAMING MODE", "accent": CYAN, "h1": "BGMI TWS Delay?", "sub": "5 / 10 / 20 ms Ya Direct Zero-DSP", "badge": "Bluetooth A2DP / LE Audio Inspector"},
        {"type": "phone", "dur": 3.0, "shot": "05-presets-autoeq.png", "pill": "30 OFFLINE PRESETS", "accent": SKY, "h1": "1-Tap AutoEQ", "sub": "KZ • Moondrop • Realme • OnePlus", "badge": "18 Brands • No Login Required"},
        {"type": "phone", "dur": 2.8, "shot": "02-bass-console.png", "pill": "CLEAN SUB-BASS", "accent": CYAN, "h1": "Tight Bass + Limiter", "sub": "No Clipping • Zero Trackers", "badge": "Hinglish BYOK AI Tuner Built In"},
        {"type": "cta", "dur": 3.0},
    ]
    render_vertical_ad(
        ADS / "SoundForge_EQ_Ad2_Gaming_Hinglish_1080x1920.mp4",
        ad2_scenes, hero,
        ("BILKUL FREE  •  NO ADS", "Comment apna earbud model next update ke liye!", "FREE DOWNLOAD"),
        bpm=118.0,
    )

    render_square_ad(ADS / "SoundForge_EQ_Ad3_Square_Feed_1080x1080.mp4")

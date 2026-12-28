"""
SoundForge EQ — Deterministic Zero-Cost Brand & Store Visual Asset Generator.
Uses headless Edge/Chrome to render pixel-crisp SVG/HTML graphics matching the
exact Android Cyan-Slate StudioPalette (#090B10, #111520, #171D2B, #2DD4BF, #38BDF8, #818CF8).
No invented UI screenshots — purely honest brand graphics & verified spec cards.
"""
import os
import subprocess
import tempfile
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent
ASSETS = ROOT / "assets"
SITE = ROOT / "site"
ASSETS.mkdir(parents=True, exist_ok=True)
SITE.mkdir(parents=True, exist_ok=True)

CHROME_CANDIDATES = [
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
]
BROWSER = next((p for p in CHROME_CANDIDATES if Path(p).exists()), None)
if not BROWSER:
    raise SystemExit("Neither Chrome nor Edge found.")

# Exact vector logo from mobile-app/android/app/src/main/res/drawable/ic_launcher_foreground.xml
LOGO_SVG = """
<svg viewBox="0 0 108 108" width="{size}" height="{size}" xmlns="http://www.w3.org/2000/svg">
  <circle cx="54" cy="54" r="31" fill="none" stroke="#2DD4BF" stroke-opacity="0.24" stroke-width="2.2"/>
  <line x1="34" y1="47" x2="34" y2="61" stroke="#F1F5F9" stroke-width="4.6" stroke-linecap="round"/>
  <line x1="44" y1="37" x2="44" y2="71" stroke="#38BDF8" stroke-width="4.6" stroke-linecap="round"/>
  <line x1="54" y1="31" x2="54" y2="77" stroke="#2DD4BF" stroke-width="5.2" stroke-linecap="round"/>
  <line x1="64" y1="41" x2="64" y2="67" stroke="#38BDF8" stroke-width="4.6" stroke-linecap="round"/>
  <line x1="74" y1="35" x2="74" y2="73" stroke="#F1F5F9" stroke-width="4.6" stroke-linecap="round"/>
</svg>
"""

BASE_STYLE = """
* { box-sizing: border-box; margin: 0; padding: 0; }
html, body {
  width: 100%; height: 100%; overflow: hidden;
  font-family: 'Segoe UI', system-ui, -apple-system, Roboto, sans-serif;
  background: #090B10; color: #F1F5F9;
}
.bg-glow {
  position: relative; width: 100%; height: 100%; overflow: hidden;
  background:
    radial-gradient(circle at 18% 22%, rgba(45,212,191,0.18), transparent 45%),
    radial-gradient(circle at 86% 78%, rgba(56,189,248,0.16), transparent 48%),
    radial-gradient(circle at 55% 12%, rgba(129,140,248,0.10), transparent 40%),
    linear-gradient(135deg, #171D2B 0%, #0F131C 45%, #090B10 100%);
}
.grid-lines {
  position: absolute; inset: 0; opacity: 0.08;
  background-image:
    linear-gradient(to right, #38BDF8 1px, transparent 1px),
    linear-gradient(to bottom, #38BDF8 1px, transparent 1px);
  background-size: 48px 48px;
}
.wave-svg { position: absolute; left: 0; right: 0; bottom: 0; width: 100%; }
"""


def render_html(html: str, width: int, height: int, out_path: Path):
    with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False, encoding="utf-8") as tf:
        tf.write(html)
        tmp_html = Path(tf.name)
    try:
        # Render slightly taller to avoid scrollbar clipping, then exact crop.
        cmd = [
            BROWSER,
            "--headless=new",
            "--disable-gpu",
            "--hide-scrollbars",
            f"--window-size={width},{height}",
            f"--screenshot={out_path}",
            tmp_html.as_uri(),
        ]
        subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        img = Image.open(out_path).convert("RGBA")
        if img.size != (width, height):
            img = img.crop((0, 0, width, height))
        img.save(out_path, optimize=True)
        print(f"OK  {out_path.name} ({img.size[0]}x{img.size[1]}, {out_path.stat().st_size // 1024} KB)")
    finally:
        tmp_html.unlink(missing_ok=True)


def make_icon(rounded: bool, out_path: Path):
    radius = "112px" if rounded else "0px"
    bg_color = "transparent" if rounded else "#090B10"
    html = f"""<!doctype html><html><head><style>
    * {{ margin:0; padding:0; box-sizing:border-box; }}
    html,body {{ width:512px; height:512px; background:{bg_color}; overflow:hidden; }}
    .wrap {{
      width:512px; height:512px; border-radius:{radius};
      background:
        radial-gradient(circle at 30% 20%, rgba(45,212,191,0.22), transparent 55%),
        radial-gradient(circle at 75% 85%, rgba(56,189,248,0.18), transparent 55%),
        linear-gradient(135deg, #171D2B 0%, #0F131C 50%, #090B10 100%);
      display:flex; align-items:center; justify-content:center;
      border: {'3px solid rgba(45,212,191,0.28)' if rounded else 'none'};
    }}
    </style></head><body><div class="wrap">{LOGO_SVG.format(size=420)}</div></body></html>"""
    render_html(html, 512, 512, out_path)


def make_banner(width: int, height: int, out_path: Path, eyebrow: str, title: str, subtitle: str, badges: list[str], compact=False):
    logo_sz = 190 if not compact else 145
    h1_sz = 62 if not compact else (44 if width <= 640 else 54)
    sub_sz = 24 if not compact else (18 if width <= 640 else 21)
    pad = 64 if not compact else (34 if width <= 640 else 50)
    badge_html = "".join(
        f'<span style="padding:8px 14px;border-radius:999px;font-size:{14 if compact else 16}px;'
        f'font-weight:700;background:rgba(45,212,191,0.12);border:1px solid rgba(45,212,191,0.35);'
        f'color:#2DD4BF;letter-spacing:0.03em;">{b}</span>'
        for b in badges
    )
    if width <= 700:
        # Stacked vertical layout for 630x500 itch cover
        inner = f"""
        <div style="position:relative;z-index:2;height:100%;padding:{pad}px;display:flex;flex-direction:column;justify-content:center;align-items:center;text-align:center;gap:16px;">
          <div style="width:{logo_sz}px;height:{logo_sz}px;border-radius:36px;background:rgba(17,21,32,0.85);border:2px solid rgba(45,212,191,0.35);display:flex;align-items:center;justify-content:center;box-shadow:0 20px 50px rgba(0,0,0,0.45);">
            {LOGO_SVG.format(size=int(logo_sz*0.86))}
          </div>
          <div style="font-size:13px;font-weight:800;letter-spacing:0.14em;color:#38BDF8;text-transform:uppercase;">{eyebrow}</div>
          <div style="font-size:{h1_sz}px;font-weight:850;letter-spacing:-0.03em;line-height:1.06;">{title}</div>
          <div style="font-size:{sub_sz}px;color:#94A3B8;max-width:520px;line-height:1.35;">{subtitle}</div>
          <div style="display:flex;flex-wrap:wrap;justify-content:center;gap:8px;margin-top:4px;">{badge_html}</div>
        </div>"""
    else:
        inner = f"""
        <div style="position:relative;z-index:2;height:100%;padding:{pad}px;display:flex;align-items:center;justify-content:space-between;gap:42px;">
          <div style="flex:1;display:flex;flex-direction:column;gap:16px;">
            <div style="font-size:{14 if compact else 16}px;font-weight:800;letter-spacing:0.15em;color:#38BDF8;text-transform:uppercase;">{eyebrow}</div>
            <div style="font-size:{h1_sz}px;font-weight:850;letter-spacing:-0.035em;line-height:1.06;">{title}</div>
            <div style="font-size:{sub_sz}px;color:#94A3B8;max-width:650px;line-height:1.38;">{subtitle}</div>
            <div style="display:flex;flex-wrap:wrap;gap:10px;margin-top:8px;">{badge_html}</div>
          </div>
          <div style="width:{logo_sz+46}px;height:{logo_sz+46}px;flex-shrink:0;border-radius:46px;background:rgba(17,21,32,0.88);border:2px solid rgba(45,212,191,0.38);display:flex;align-items:center;justify-content:center;box-shadow:0 26px 70px rgba(0,0,0,0.55);">
            {LOGO_SVG.format(size=logo_sz)}
          </div>
        </div>"""

    wave = """
    <svg class="wave-svg" height="170" viewBox="0 0 1200 170" preserveAspectRatio="none" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <linearGradient id="wg" x1="0%" y1="0%" x2="100%" y2="0%">
          <stop offset="0%" stop-color="#2DD4BF" stop-opacity="0.48"/>
          <stop offset="50%" stop-color="#38BDF8" stop-opacity="0.48"/>
          <stop offset="100%" stop-color="#818CF8" stop-opacity="0.48"/>
        </linearGradient>
      </defs>
      <path d="M0,120 C160,40 280,150 440,85 C600,20 740,145 920,70 C1050,20 1120,95 1200,55" fill="none" stroke="url(#wg)" stroke-width="4"/>
      <path d="M0,142 C180,82 320,162 520,110 C720,58 880,155 1200,90" fill="none" stroke="url(#wg)" stroke-width="2" stroke-opacity="0.5"/>
    </svg>"""
    html = f"<!doctype html><html><head><style>{BASE_STYLE}</style></head><body><div class='bg-glow'><div class='grid-lines'></div>{inner}{wave}</div></body></html>"
    render_html(html, width, height, out_path)


def make_feature_card(index: int, tag: str, title: str, subtitle: str, bullets: list[str], metric: str, metric_label: str, out_path: Path):
    bullet_html = "".join(
        f"""<div style="display:flex;align-items:flex-start;gap:18px;background:rgba(17,21,32,0.88);
        border:1px solid #232A3B;border-radius:22px;padding:24px 28px;">
        <div style="width:14px;height:14px;border-radius:50%;background:#2DD4BF;margin-top:10px;flex-shrink:0;"></div>
        <div style="font-size:29px;color:#E2E8F0;font-weight:600;line-height:1.35;">{b}</div></div>"""
        for b in bullets
    )
    html = f"""<!doctype html><html><head><style>{BASE_STYLE}</style></head><body>
    <div class="bg-glow"><div class="grid-lines"></div>
      <div style="position:relative;z-index:2;height:100%;padding:84px 72px;display:flex;flex-direction:column;justify-content:space-between;">
        <div style="display:flex;align-items:center;justify-content:space-between;">
          <div style="display:flex;align-items:center;gap:18px;">
            <div style="width:76px;height:76px;border-radius:20px;background:#111520;border:2px solid rgba(45,212,191,0.35);display:flex;align-items:center;justify-content:center;">
              {LOGO_SVG.format(size=60)}
            </div>
            <div>
              <div style="font-size:28px;font-weight:850;letter-spacing:-0.02em;">SoundForge EQ</div>
              <div style="font-size:19px;color:#94A3B8;font-weight:600;">Android Audio DSP • No Ads • No Trackers</div>
            </div>
          </div>
          <div style="font-size:22px;font-weight:800;color:#38BDF8;letter-spacing:0.1em;">0{index} / 04</div>
        </div>

        <div style="display:flex;flex-direction:column;gap:28px;">
          <div style="align-self:flex-start;padding:10px 22px;border-radius:999px;background:rgba(45,212,191,0.12);border:1px solid rgba(45,212,191,0.38);color:#2DD4BF;font-size:22px;font-weight:800;letter-spacing:0.1em;text-transform:uppercase;">{tag}</div>
          <div style="font-size:74px;font-weight:850;line-height:1.05;letter-spacing:-0.035em;">{title}</div>
          <div style="font-size:32px;color:#94A3B8;line-height:1.38;">{subtitle}</div>

          <div style="display:flex;flex-direction:column;gap:18px;margin-top:14px;">
            {bullet_html}
          </div>
        </div>

        <div style="display:flex;align-items:center;justify-content:space-between;background:linear-gradient(135deg,rgba(45,212,191,0.16),rgba(56,189,248,0.1));border:1px solid rgba(45,212,191,0.4);border-radius:28px;padding:34px 40px;">
          <div>
            <div style="font-size:66px;font-weight:850;color:#2DD4BF;letter-spacing:-0.03em;line-height:1;">{metric}</div>
            <div style="font-size:24px;color:#CBD5E1;font-weight:600;margin-top:8px;">{metric_label}</div>
          </div>
          <div style="text-align:right;font-size:22px;color:#94A3B8;font-weight:700;line-height:1.45;">
            Android 8.0+<br/>Free Forever
          </div>
        </div>
      </div>
    </div></body></html>"""
    render_html(html, 1080, 1920, out_path)


if __name__ == "__main__":
    # 1. App Icons
    make_icon(False, ASSETS / "icon-512.png")
    make_icon(True, ASSETS / "icon-512-rounded.png")
    # Copy for static site favicon/icon
    Image.open(ASSETS / "icon-512-rounded.png").save(SITE / "icon-512.png", optimize=True)

    # 2. Store Feature Graphic (1024x500)
    make_banner(
        1024, 500, ASSETS / "feature-graphic-1024x500.png",
        "No Root • Zero Ads • Zero Trackers",
        "SoundForge EQ",
        "System-wide Android DynamicsProcessing DSP, 30 AutoEQ profiles, Gaming Mode &amp; BYOK AI Sound Tuner.",
        ["Android 8.0+", "3-Band MBC", "AutoEQ", "BYOK AI"],
        compact=True,
    )

    # 3. itch.io Cover (630x500)
    make_banner(
        630, 500, ASSETS / "itch-cover-630x500.png",
        "Android Audio DSP Tool",
        "SoundForge EQ",
        "Studio-grade equalizer, AutoEQ, Gaming Mode &amp; encrypted BYOK AI. Free &amp; ad-free.",
        ["No Root", "Zero Ads", "30 AutoEQ"],
        compact=True,
    )

    # 4. Open Graph / Product Hunt / Social Banner (1200x630)
    make_banner(
        1200, 630, ASSETS / "og-banner-1200x630.png",
        "Free System-Wide Android DSP",
        "SoundForge EQ",
        "PreEQ + 3-Band MBC + PostEQ + Limiter, 30 offline AutoEQ profiles, Gaming Mode &amp; Hinglish/English BYOK AI.",
        ["No Root", "Zero Ads", "Zero Trackers", "AES-256-GCM BYOK"],
        compact=False,
    )
    Image.open(ASSETS / "og-banner-1200x630.png").save(SITE / "og-banner-1200x630.png", optimize=True)

    # 5. GitHub Social Preview (1280x640)
    make_banner(
        1280, 640, ASSETS / "github-social-preview-1280x640.png",
        "Android (Flutter + Kotlin) • 32-Bit Web DSP",
        "SoundForge EQ",
        "Turn everyday earphones, IEMs, TWS &amp; speakers into a studio-tuned system with zero ads and zero tracking.",
        ["DynamicsProcessing", "30 AutoEQ", "Gaming Mode", "BYOK AI"],
        compact=False,
    )

    # 6. Four Honest Promo Feature Cards (1080x1920 — graphic specs, NOT fake UI screenshots)
    make_feature_card(
        1, "System-Wide Hardware DSP", "Studio Rack in Your Pocket",
        "Native Android DynamicsProcessing pipeline with automatic fallback on Android 8.0+.",
        [
            "PreEQ, PostEQ, InputGain & protective Limiter",
            "3-Band Multiband Compressor (MBC) with adjustable crossovers",
            "7 / 10 / 12 & Custom (up to 35 parametric bands)",
            "Independent Left/Right channel editing & 25-step Undo/Redo",
        ],
        "Up to 35", "Parametric EQ Bands • Zero Root",
        ASSETS / "promo-card-01-dsp.png",
    )
    make_feature_card(
        2, "Offline Headphone Correction", "30 AutoEQ Profiles Built In",
        "Instant tuning presets for popular IEMs, TWS earbuds & over-ear headphones.",
        [
            "Sony, Sennheiser, Moondrop, KZ, 7Hz & Truthear",
            "AKG, Audio-Technica, Beyerdynamic, Bose & JBL",
            "Apple, Samsung, OnePlus, Nothing, Realme & Marshall",
            "Dual-stage PostEQ stack + guided L/R Ear Calibration wizard",
        ],
        "18 Brands", "Works 100% Offline • No Account Needed",
        ASSETS / "promo-card-02-autoeq.png",
    )
    make_feature_card(
        3, "Gaming Mode & Diagnostics", "Tighten Latency. Check Every Route.",
        "Switch DSP overhead down for competitive mobile gaming and inspect Bluetooth audio links.",
        [
            "Low-Latency DSP (5–20 ms frames) or Direct Zero-DSP passthrough",
            "Bluetooth A2DP & LE Audio (TMAP / GMAP) profile inspector",
            "Acoustic latency benchmark & Quick Settings Tile",
            "Pink Noise, Sine, 20 Hz–20 kHz Sweep & Polarity Check",
        ],
        "0 ms", "Added Delay in Direct Passthrough Mode",
        ASSETS / "promo-card-03-gaming.png",
    )
    make_feature_card(
        4, "Private BYOK AI Tuner", "Tune Sound in Hinglish or English",
        "Bring your own API key — zero developer proxy, zero ads, zero trackers.",
        [
            "Supports OpenRouter, Groq, Google Gemini, OpenCode & Custom APIs",
            "Multi-turn conversation memory + automatic model fallback",
            "API keys encrypted locally with AndroidKeyStore AES-256-GCM",
            "Zero analytics SDKs; .soundforge.json backups exclude API keys",
        ],
        "0 Trackers", "No Ads • No Paywalls • Source-Visible",
        ASSETS / "promo-card-04-ai-privacy.png",
    )

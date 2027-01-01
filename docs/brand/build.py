"""Makes every file of the brand kit, so that a changed colour or shape changes all of them.

Run: pip install playwright && playwright install chromium && python docs/brand/build.py
"""

import base64
import re
from pathlib import Path

from playwright.sync_api import sync_playwright

HERE = Path(__file__).parent
REPO = HERE.parents[1]
INK, PAGE, WHITE, PINK, NIGHT, CARD = "#20174f", "#b4bfff", "#ffffff", "#ff86b8", "#17113d", "#241b57"
LEVELS = [
    ("Good", "0 to 50", "#1e9e5a", "#3cc47c"), ("Satisfactory", "51 to 100", "#8dbf3f", "#a9d65c"),
    ("Moderate", "101 to 200", "#f0c419", "#f5d04a"), ("Poor", "201 to 300", "#f08a24", "#f79d45"),
    ("Very poor", "301 to 400", "#d93a2b", "#f0604f"), ("Severe", "401 and above", "#7e1f2f", "#b8475a"),
]
# The same letter shapes as the website's logo.
LETTERS = re.search(r'LETTERS = "([^"]+)"', (REPO / "site/components/Logo.js").read_text(encoding="utf-8"))[1]


def face(fur, eye, mood=0):
    line = f'stroke="{eye}" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round" fill="none"'
    eyes = [
        f'<circle cx="-17" cy="-4" r="3.4" fill="{eye}"/>', f'<circle cx="-17" cy="-4" r="3.4" fill="{eye}"/>',
        f'<path d="M-22 -4h9" {line}/>', f'<path d="M-23 -5l9 -3.5" {line}/><circle cx="-17" cy="0" r="2.6" fill="{eye}"/>',
        f'<path d="M-22 -8l8 4-8 4" {line}/>', f'<path d="M-22 -8l8 4-8 4" {line}/>',
    ][mood]
    ears = "".join(f'<circle cx="{x}" cy="-20" r="7.5" fill="{fur}"/><circle cx="{x}" cy="-23" r="3.2" fill="{PINK}"/>' for x in (-39, -24))
    head = f'<path d="M-30 -20C-14 -20 0 -8 0 2C0 12 -12 17 -30 17C-44 17 -50 8 -50 -2C-50 -13 -42 -20 -30 -20Z" fill="{fur}"/>'
    return f'{ears}{head}{eyes}<circle cx="-2" cy="1" r="4.4" fill="{PINK}"/>'


def mark(fur, eye):
    return (f'<path d="M30 42V61a14 14 0 0 0 28 0V53V61a14 14 0 0 0 28 0V38" fill="none" stroke="{fur}" stroke-width="17" '
            f'stroke-linejoin="round" stroke-linecap="round"/><path d="M86 38V35" stroke="{PINK}" stroke-width="17" stroke-linecap="round"/>'
            f'<g transform="translate(5 35) scale(-.7 .7)">{face(fur, eye)}</g>')


def svg(box, body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box}">{body}</svg>'


def logo(fur, eye):
    return svg("0 16 413 90", f'<g transform="translate(-3 10) scale(1.08)">{mark(fur, eye)}</g>'
                              f'<path d="{LETTERS}" transform="translate(5 0)" fill="{fur}"/>')


def bar(mood, width):
    """A weasel as a bar: tail, legs, body and face."""
    legs = "".join(f'<rect x="{x}" y="44" width="9" height="18" rx="4.5" fill="{WHITE}"/>' for x in (42, 56, width - 54, width - 40))
    puffs = f'<path d="M{width + 8} 20l9-5M{width + 10} 28h11M{width + 8} 36l9 5" stroke="{WHITE}" stroke-width="3.4" stroke-linecap="round"/>' if mood > 2 else ""
    return (f'<path d="M50 30C30 32 24 18 8 18" stroke="{WHITE}" stroke-width="11" fill="none" stroke-linecap="round"/>'
            f'<path d="M14 18.4C12 18 10 18 8 18" stroke="{PINK}" stroke-width="11" fill="none" stroke-linecap="round"/>'
            f'{legs}<rect x="34" y="10" width="{width - 60}" height="42" rx="21" fill="{WHITE}"/>'
            f'<g transform="translate({width} 28) scale(1.25)">{face(WHITE, INK, mood)}</g>{puffs}')


def data(path, kind):
    return f"data:{kind};base64,{base64.b64encode(path.read_bytes()).decode()}"


def main():
    fonts = "".join(
        f"@font-face{{font-family:Fredoka;font-weight:{w};src:url({data(REPO / f'app/assets/fonts/Fredoka-{w}.ttf', 'font/ttf')})}}"
        for w in (400, 500, 600))
    base = f"<style>{fonts}*{{box-sizing:border-box;margin:0}}body{{font:400 16px/1.4 Fredoka;color:{INK}}}svg{{display:block}}</style>"

    files = {
        "logo-dark": logo(INK, PAGE), "logo-light": logo(WHITE, INK),
        "mark-dark": svg("0 12 100 72", mark(INK, PAGE)), "mark-light": svg("0 12 100 72", mark(WHITE, INK)),
        "icon": svg("0 0 100 100", f'<rect width="100" height="100" rx="26" fill="{INK}"/>{mark(WHITE, INK)}'),
    }
    for mood, (name, *_) in enumerate(LEVELS):
        files[f"faces/{mood + 1}-{name.lower().replace(' ', '-')}"] = svg("-54 -32 60 54", face(WHITE, INK, mood))
    (HERE / "faces").mkdir(exist_ok=True)
    for name, text in files.items():
        (HERE / f"{name}.svg").write_text(text + "\n", encoding="utf-8")

    social = f"""{base}<style>
      body{{width:1280px;height:640px;background:{PAGE};position:relative;overflow:hidden}}
      body>*{{position:absolute}} .logo{{left:80px;top:66px;width:420px}}
      .body{{left:0;top:222px;width:960px;height:276px;background:{WHITE}}}
      h1{{left:80px;top:272px;font:600 74px/86px Fredoka;letter-spacing:-.01em}}
      p{{left:80px;top:536px;font-size:34px}} .face{{left:0;top:0;width:1280px;height:640px}}
    </style><div class="logo">{files['logo-dark']}</div>
    <div class="body"></div><svg class="face" viewBox="0 0 1280 640"><g transform="translate(1168 371.5) scale(7.45)">{face(WHITE, INK, 3)}</g></svg>
    <h1>The longer the weasel,<br>the worse the air</h1>
    <p>Air quality in India, city by city</p>"""

    swatch = lambda c, name, note, line="": f'<li><i style="background:{c};{line}"></i><b>{name}</b><span>{c}</span><span>{note}</span></li>'
    colours = "".join([
        swatch(PAGE, "Periwinkle", "Page"), swatch(INK, "Ink", "Text, buttons, icon"),
        swatch(WHITE, "Fur", "Weasels, cards", f"box-shadow:inset 0 0 0 2px {PAGE}"), swatch(PINK, "Nose pink", "Nose, ears, tail tip"),
        swatch(NIGHT, "Night", "Page, dark mode"), swatch(CARD, "Dusk", "Cards, dark mode")])
    levels = "".join(
        f'<li><div>{svg("-54 -32 60 54", face(WHITE, INK, n))}</div><b><i style="background:{light}"></i>{name}</b><span>{limits}</span>'
        f'<span>{light}</span><span>{dark} dark</span></li>' for n, (name, limits, light, dark) in enumerate(LEVELS))
    bars = "".join(f'<div>{svg(f"0 -8 {w + 30} 74", bar(mood, w)).replace("<svg", f"<svg width={(w + 30) * 1.3:.0f}")}</div>' for mood, w in ((1, 170), (3, 420), (5, 800)))
    sheet = f"""{base}<style>
      body{{width:1600px;background:#eceeff;padding:72px 80px 80px}} ul{{list-style:none;padding:0;display:grid;gap:20px}}
      h2{{font:600 30px/1.2 Fredoka;margin:56px 0 22px}} span{{display:block;font-size:17px;color:#4a4180}} b{{display:block;font-weight:600;font-size:20px}}
      .top{{display:flex;justify-content:space-between;align-items:center}} .top>div{{width:620px}} .top p{{font:500 34px/1.25 Fredoka;width:520px}}
      .pair{{display:grid;grid-template-columns:1fr 1fr 1fr;gap:20px}} .pair>div{{border-radius:36px;height:280px;display:grid;place-items:center}}
      .colours{{grid-template-columns:repeat(6,1fr)}} .colours i{{display:block;height:130px;border-radius:28px;margin-bottom:12px}}
      .levels{{grid-template-columns:repeat(6,1fr)}} .levels div{{background:{INK};border-radius:28px;padding:22px 40px;margin-bottom:12px}}
      .levels b i{{display:inline-block;width:16px;height:16px;border-radius:50%;margin-right:8px}}
      .bars{{background:{INK};border-radius:36px;padding:36px 40px;display:grid;gap:14px}}
      .type{{display:grid;grid-template-columns:auto 1fr;gap:60px;align-items:center}} .type>b{{font-size:150px;line-height:1}}
      .w4{{font:400 34px/1.35 Fredoka}} .w5{{font:500 34px/1.35 Fredoka}} .w6{{font:600 34px/1.35 Fredoka}}
    </style>
    <div class="top"><div>{files['logo-dark']}</div><p>The longer the weasel, the worse the air.</p></div>
    <h2>Logo and icon</h2><div class="pair">
      <div style="background:{WHITE}"><div style="width:330px">{logo(INK, WHITE)}</div></div>
      <div style="background:{INK}"><div style="width:330px">{files['logo-light']}</div></div>
      <div style="background:{PAGE};grid-template-columns:auto auto;gap:28px;align-content:center;justify-content:center"><div style="width:130px">{files['icon']}</div><img src="{data(HERE / 'weasel-3d.png', 'image/png')}" style="width:230px"></div></div>
    <h2>Colours</h2><ul class="colours">{colours}</ul>
    <h2>AQI levels</h2><ul class="levels">{levels}</ul>
    <h2>Length is the message</h2><div class="bars">{bars}</div>
    <h2>Type</h2><div class="type"><b>Aa 128</b><div><p class="w6">Fredoka SemiBold for headings and numbers</p>
      <p class="w5">Fredoka Medium for buttons and names</p><p class="w4">Fredoka Regular for everything else</p></div></div>"""

    with sync_playwright() as p:
        browser = p.chromium.launch()

        def shoot(html, name, width, height, scale=1, full=False):
            page = browser.new_page(viewport={"width": width, "height": height}, device_scale_factor=scale)
            page.set_content(html)
            page.evaluate("document.fonts.ready")
            page.screenshot(path=HERE / f"{name}.png", omit_background=True, full_page=full)
            page.close()

        shoot(social, "social-preview", 1280, 640)
        shoot(sheet, "brand-sheet", 1600, 900, full=True)
        for name, width, height in [("logo-dark", 1652, 360), ("logo-light", 1652, 360), ("mark-dark", 1000, 720), ("mark-light", 1000, 720), ("icon", 1024, 1024)]:
            shoot(f"<style>*{{margin:0}}svg{{display:block;width:100vw}}</style>{files[name]}", name, width, height)
        browser.close()


if __name__ == "__main__":
    main()

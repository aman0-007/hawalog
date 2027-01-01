"""Make every picture of the widget's 3D weasel, and the Android files that play them.

Run it only after changing weasel3d.js:
  npm install three esbuild && npx esbuild weasel3d.js --bundle --outfile=bundle.js
  pip install playwright pillow && playwright install chromium && python render.py
"""
import base64, io, pathlib
from concurrent.futures import ProcessPoolExecutor

from PIL import Image, ImageFilter

HERE = pathlib.Path(__file__).parent
RES = HERE.parents[1] / "android/app/src/main/res"
LENGTHS, FRAMES, EACH_MS, WAIT_MS = 20, 34, 70, 250  # one length for every 25 AQI points
ASPECT = {"small": 0.78, "wide": 17.6 / 10.2}  # width / height, for a 2 x 2 and a 4 x 2 widget
LIMITS = [50, 100, 200, 300, 400]  # CPCB's levels


def outline(picture):
    """A dark line around the weasel, so white fur also shows on a light wallpaper."""
    edge = picture.getchannel("A").filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(0.8))
    under = Image.new("RGBA", picture.size, "#20174f")
    under.putalpha(edge)
    under = Image.alpha_composite(under, picture)
    return under.resize((under.width // 2, under.height // 2), Image.LANCZOS)


def film(job):
    """All pictures of one length in one shape, and the files that play them."""
    from playwright.sync_api import sync_playwright
    shape, n = job
    length = n / (LENGTHS - 1)
    # Sizes in units; the head is about 2. The small picture grows with the weasel, so that it always fits.
    wide = max(8.9, 1.55 + length * 5.5 + 4.7) if shape == "small" else 17.6
    tall = wide / ASPECT[shape]
    name = f"weasel_{shape}_{n:02}"
    with sync_playwright() as p:
        browser = p.chromium.launch(args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader"])
        page = browser.new_page()
        page.goto((HERE / "page.html").resolve().as_uri())
        page.wait_for_function("window.ready")
        level = sum((n + 1) * 25 > limit for limit in LIMITS)
        items = []
        # The last frame is the first one again: standing still.
        for f in range(FRAMES - 1):
            data = page.evaluate("a => draw(...a)", [length, level, f / (FRAMES - 1), wide, tall])
            picture = outline(Image.open(io.BytesIO(base64.b64decode(data.split(",")[1]))).convert("RGBA"))
            # Keep only the part with the weasel, and remember where it was. This saves a lot of memory.
            box = picture.getchannel("A").getbbox()
            picture.crop(box).save(RES / f"drawable-nodpi/{name}_{f:02}.webp", quality=80, method=4)
            w, h = picture.size
            items.append((f, box[0] / w, box[1] / h, 1 - box[2] / w, 1 - box[3] / h))
    rest = round((1 - items[0][2]) * 1000)
    play = [(items[0], WAIT_MS)] + [(item, EACH_MS) for item in items[1:]] + [(items[0], EACH_MS)]
    lines = ['<animation-list xmlns:android="http://schemas.android.com/apk/res/android" android:oneshot="true">']
    for (f, left, top, right, bottom), ms in play:
        lines.append(f'    <item android:duration="{ms}"><inset android:drawable="@drawable/{name}_{f:02}" android:insetLeft="{left:.2%}"'
                     f' android:insetTop="{top:.2%}" android:insetRight="{right:.2%}" android:insetBottom="{bottom:.2%}"/></item>')
    (RES / f"drawable/{name}.xml").write_text("\n".join(lines + ["</animation-list>", ""]))
    (RES / f"layout/{name}.xml").write_text(
        '<ProgressBar xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    android:layout_width="match_parent"\n    android:layout_height="match_parent"\n'
        '    android:importantForAccessibility="no"\n    android:indeterminateOnly="true"\n'
        f'    android:indeterminateDrawable="@drawable/{name}"\n'
        '    android:indeterminateTint="@null" />\n')
    return rest


def main():
    for old in [*(RES / "drawable-nodpi").glob("weasel_*"), *(RES / "drawable").glob("weasel_*"), *(RES / "layout").glob("weasel_*")]:
        old.unlink()
    jobs = [(shape, n) for shape in ASPECT for n in range(LENGTHS)]
    with ProcessPoolExecutor() as workers:
        rest = dict(zip(jobs, workers.map(film, jobs)))
    out = ["<resources>"]
    for shape in ASPECT:
        out += [f'    <array name="weasels_{shape}">', *(f"        <item>@layout/weasel_{shape}_{n:02}</item>" for n in range(LENGTHS)), "    </array>"]
        out += ["    <!-- How much of the picture's height the standing weasel needs, in thousandths. -->",
                f'    <integer-array name="weasels_{shape}_height">', *(f"        <item>{rest[shape, n]}</item>" for n in range(LENGTHS)), "    </integer-array>"]
    (RES / "values/weasels.xml").write_text("\n".join(out + ["</resources>", ""]))


if __name__ == "__main__":
    main()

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
LENGTHS, FRAMES, EACH_MS, WAIT_MS = 20, 29, 75, 250  # one length for every 25 AQI points
LIMITS = [50, 100, 200, 300, 400]  # CPCB's levels


def outline(picture):
    """A dark line around the weasel, so white fur also shows on a light wallpaper."""
    edge = picture.getchannel("A").filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(0.8))
    under = Image.new("RGBA", picture.size, "#20174f")
    under.putalpha(edge)
    return Image.alpha_composite(under, picture).resize((540, 180), Image.LANCZOS)


def film(n):
    """All pictures of one length, and the files that play them."""
    from playwright.sync_api import sync_playwright
    with sync_playwright() as p:
        browser = p.chromium.launch(args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader"])
        page = browser.new_page()
        page.goto((HERE / "page.html").resolve().as_uri())
        page.wait_for_function("window.ready")
        level = sum((n + 1) * 25 > limit for limit in LIMITS)
        # The last frame is the first one again: standing still.
        for f in range(FRAMES - 1):
            data = page.evaluate("a => draw(...a)", [n / (LENGTHS - 1), level, f / (FRAMES - 1)])
            picture = Image.open(io.BytesIO(base64.b64decode(data.split(",")[1]))).convert("RGBA")
            outline(picture).save(RES / f"drawable-nodpi/weasel_{n:02}_{f:02}.webp", quality=80, method=4)
    steps = [(0, WAIT_MS)] + [(f, EACH_MS) for f in range(1, FRAMES - 1)] + [(0, EACH_MS)]
    (RES / f"drawable/weasel_{n:02}.xml").write_text(
        '<animation-list xmlns:android="http://schemas.android.com/apk/res/android" android:oneshot="true">\n'
        + "".join(f'    <item android:drawable="@drawable/weasel_{n:02}_{f:02}" android:duration="{ms}"/>\n' for f, ms in steps)
        + "</animation-list>\n")
    (RES / f"layout/weasel_{n:02}.xml").write_text(
        '<ProgressBar xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    android:layout_width="match_parent"\n    android:layout_height="match_parent"\n'
        '    android:importantForAccessibility="no"\n    android:indeterminateOnly="true"\n'
        f'    android:indeterminateDrawable="@drawable/weasel_{n:02}"\n'
        '    android:indeterminateTint="@null" />\n')


def main():
    for old in [*(RES / "drawable-nodpi").glob("weasel_*"), *(RES / "drawable").glob("weasel_*"), *(RES / "layout").glob("weasel_*")]:
        old.unlink()
    with ProcessPoolExecutor() as workers:
        list(workers.map(film, range(LENGTHS)))
    (RES / "values/weasels.xml").write_text(
        "<resources>\n    <array name=\"weasels\">\n"
        + "".join(f"        <item>@layout/weasel_{n:02}</item>\n" for n in range(LENGTHS)) + "    </array>\n</resources>\n")


if __name__ == "__main__":
    main()

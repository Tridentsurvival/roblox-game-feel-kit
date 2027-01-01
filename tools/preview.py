"""Draws the previews. Every size and place comes from src/GameFeel.luau itself.
python tools/preview.py [button window coins]   (needs pillow, ffmpeg and luau)"""
import os, subprocess, sys, tempfile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
R = Path(__file__).resolve().parent.parent; sys.path.insert(0, str(R/"tests"))
from run import run
FPS, S, W, H = 50, 3, 480, 270
BG, PANEL, LINE, RED, DARKRED, GOLD, DARKGOLD, WHITE, SOFT = "#262338", "#3A3654", "#4D4870", "#E8553A", "#A93722", "#F7C548", "#C17C24", "#FFF6E6", "#A7A1C7"
FONT = "/usr/share/fonts/truetype/google-fonts/Poppins-Bold.ttf"


def font(size): return ImageFont.truetype(FONT, round(size*S))


class Canvas:
    def __init__(s): s.im = Image.new("RGB", (W*S, H*S), BG); s.d = ImageDraw.Draw(s.im)
    def box(s, cx, cy, w, h, fill, r=12, edge=None, e=0):
        s.d.rounded_rectangle([(cx-w/2)*S, (cy-h/2)*S, (cx+w/2)*S, (cy+h/2)*S], r*S, fill, edge, round(e*S))
    def text(s, cx, cy, t, size, fill=WHITE, anchor="mm"): s.d.text((cx*S, cy*S), t, fill, font(size), anchor)
    def coin(s, cx, cy, size):
        if size <= 0: return
        for f, c in ((1, DARKGOLD), (.8, GOLD), (.5, DARKGOLD), (.36, GOLD)):
            r = size/2*f; s.d.ellipse([(cx-r)*S, (cy-r)*S, (cx+r)*S, (cy+r)*S], c)
    def done(s): return s.im.resize((W, H), Image.LANCZOS)


def button(c, cx, cy, k, t="BUY", w=150, h=58, lit=False):
    c.box(cx, cy+5*k, w*k, h*k, DARKRED, 14*k); c.box(cx, cy, w*k, h*k, "#F0694F" if lit else RED, 14*k); c.text(cx, cy, t, 24*k)


def pointer(c, x, y, down):
    k = .86 if down else 1; p = [(0, 0), (0, 21), (5, 16.5), (9, 25), (13, 23), (9, 15), (16, 15)]
    c.d.polygon([((x+a*k)*S, (y+b*k)*S) for a, b in p], WHITE, "#1A1828", round(1.6*S))


def spring_frames(kind, events, n, start=1):
    """Plays the real spring. events: {time: goal}"""
    goals = ", ".join(f"[{round(t*FPS)}] = {g}" for t, g in events.items())
    out = run(f"""
local N = Feel.Numbers local g = {{{goals}}} local s = N.spring({start}, N.{kind}.speed, N.{kind}.bounce)
for f = 0, {n-1} do if g[f] then s.goal = g[f] end print(N.step(s, 1/{FPS})) end""")
    return [float(x) for x in out.split()]


def make_button():
    n = 100; hover, press, up, leave = .36, .8, .96, 1.56
    k = spring_frames("button", {hover: 1.06, press: .9, up: 1.06, leave: 1}, n)
    for f in range(n):
        t = f/FPS; c = Canvas(); m = min(1, max(0, (t-.1)/.34)); m = m*m*(3-2*m); b = min(1, max(0, (t-1.46)/.34)); b = b*b*(3-2*b); m -= b
        over, down = hover <= t < leave, press <= t < up
        for x, size, name in ((132, 1, "without"), (348, k[f], "with Feel.button")):
            button(c, x, 120, size, lit=over); c.text(x, 196, name, 13, SOFT); pointer(c, x+64-44*m, 196-66*m, down)
        yield c.done()


def make_window():
    n = 110; a = .24; z = 1.5
    k = [None]*round(a*FPS) + spring_frames("window", {0: 1}, n, run("print(Feel.Numbers.window.from)").strip())
    from_, shut, fade = (float(x) for x in run("local w = Feel.Numbers.window print(w.closeTo, w.closeTime, w.fade)").split())
    for f in range(n):
        t = f/FPS; c = Canvas()
        for x, real, name in ((132, False, "without"), (348, True, "with Feel.open")):
            c.text(x, 250, name, 13, SOFT); show, size = a <= t < z, 1
            if real and t >= a:
                size = k[f]; show = t < z+shut
                if t >= z: u = (t-z)/shut; size = 1+(from_-1)*u*u
            if not show: continue
            base = c.done().resize((W*S, H*S)) if real else None
            p = Canvas(); p.im = c.im.copy(); p.d = ImageDraw.Draw(p.im); q = size
            p.box(x, 124, 184*q, 196*q, PANEL, 16*q, LINE, 2.5*q); p.text(x, 124-74*q, "DAILY GIFT", 17*q); p.coin(x, 124-8*q, 74*q); button(p, x, 124+66*q, q*.8, "TAKE", 150, 50)
            o = 1 if not real else min(1, (t-a)/fade) * (1 if t < z else 1-(t-z)/shut)
            c.im = Image.blend(c.im, p.im, max(0, o)); c.d = ImageDraw.Draw(c.im)
        yield c.done()


def make_coins():
    n, count, fx, fy, tx, ty, before, after, start = 110, 12, 240, 176, 352, 38, 120, 250, .3
    out = run(f"""
local N = Feel.Numbers local punch, shown, landed = N.spring(1, 34, 0.6), {before}, 0 local gone = {{}}
for f = 0, {n-1} do local t, row = f/{FPS} - {start}, {{}}
 for i = 1, {count} do if t >= 0 and not gone[i] then local x, y, s, d = N.coinAt(i, {count}, t, {fx}, {fy}, {tx}, {ty})
  if d then gone[i] = true landed += 1 punch.velocity = math.min(punch.velocity + 5, 8) else table.insert(row, x .. "," .. y .. "," .. s) end end end
 local goal = {before} + {after-before} * landed / {count} shown += (goal - shown) * (1 - math.exp(-22/{FPS}))
 if landed == {count} and math.abs(shown-goal) < 0.5 then shown = goal end
 print(math.floor(shown + 0.5), N.step(punch, 1/{FPS}), table.concat(row, ";")) end""")
    press = spring_frames("button", {start-.1: .9, start: 1}, n)
    for f, row in enumerate(out.rstrip("\n").split("\n")):
        num, k, coins = (row.split("\t")+[""])[:3]; k = float(k); c = Canvas()
        c.box(400, 38, 132, 44, PANEL, 22, LINE, 2.5); c.coin(352, 38, 32); c.text(416, 39, num, 22*k)
        button(c, fx, fy, press[f], "SELL", 150, 54)
        for s in coins.split(";"):
            if s: x, y, z = map(float, s.split(",")); c.coin(x, y, 30*z)
        yield c.done()


def gif(name, frames, fps=FPS):
    frames = list(frames)
    with tempfile.TemporaryDirectory() as d:
        for i, im in enumerate(frames): im.save(f"{d}/{i:03d}.png")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", str(fps), "-i", f"{d}/%03d.png", "-vf", "split[a][b];[a]palettegen=max_colors=96:stats_mode=full[p];[b][p]paletteuse=dither=none:diff_mode=rectangle", str(R/f"previews/{name}.gif")], check=True)
    pick = [frames[round(i*(len(frames)-1)/11)] for i in range(12)]; w, h = pick[0].width*2//3, pick[0].height*2//3
    sheet = Image.new("RGB", (w*4, h*3)); [sheet.paste(im.resize((w, h)), (i % 4*w, i//4*h)) for i, im in enumerate(pick)]
    sheet.save(Path(tempfile.gettempdir())/f"feel_{name}.png"); print("made", name)


if __name__ == "__main__":
    for n in sys.argv[1:] or ["button", "window", "coins"]: gif(n, globals()["make_"+n]())

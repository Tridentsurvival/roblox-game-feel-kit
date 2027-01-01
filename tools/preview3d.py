"""Draws the hit flash and the camera kick with a move from the Roblox Motion Library.
python tools/preview3d.py PATH/TO/roblox-motion-library   (needs bpy, pillow, ffmpeg and luau)"""
import math, sys, tempfile
from pathlib import Path
from PIL import Image
R = Path(__file__).resolve().parent.parent; LIB = Path(sys.argv[1]).resolve()
sys.path[:0] = [str(R/"tests"), str(R/"tools")]
from run import run
import preview as flat
sys.path.insert(0, str(LIB/"tools")); del sys.modules["preview"]
import bpy, numpy as np
from mathutils import Matrix
import preview as P
from motion import Move
FPS = 30


def scene(move, size=330):
    cam = {"yaw": 62, "pitch": 14, "distance": 16, "look": (0, -.9, -.4), "sun": 75, **move.data.get("camera", {})}
    return P.scene(size, 12, cam), P.build_r6()


def shot(s, d, i):
    s.render.filepath = f"{d}/{i:03d}.png"; bpy.ops.render.render(write_still=True); return Image.open(s.render.filepath).convert("RGB")


def flash(d):
    mv = Move.load(LIB/"moves/big_swing.json"); mv.data["camera"] = {"yaw": 62, "look": [0, -.8, -2.2], "distance": 19}; hit = .52; n = round((mv.length+.2)*FPS)
    see = [float(x) for x in run(f"for f = 0, {n-1} do print(f/{FPS} < {hit} and 1 or Feel.Numbers.flashAt(f/{FPS}-{hit}, 0.06, 0.16)) end").split()]
    s, me = scene(mv); dummy = P.build_r6(); stand = Move({"rig": "R6", "length": 1, "tracks": {}}).world(0); turn = np.diag([-1., 1., -1.])
    from check import corners  # noqa: F401  (makes sure the library is complete)
    white = []
    for part in dummy.values():
        for o in part.children:
            m = o.data.materials[0].copy(); o.data.materials[0] = m; b = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED"); b.inputs["Emission Color"].default_value = (1, 1, 1, 1); b.inputs["Emission Strength"].default_value = 0; white.append((b, tuple(b.inputs["Base Color"].default_value)))
    bpy.ops.object.empty_add(); bat = bpy.context.object; P.cylinder(.14, 1, "dark", (0, -.2, 0), bat, .04); P.cylinder(.3, 2, "wood", (0, -1.6, 0), bat, .12)
    for i in range(n):
        t = min(i/FPS, mv.length); w = mv.world(t)
        for k, (r, p) in w.items():
            if k in me: P.place(me[k], r, p)
        P.place(bat, *P.prop_position(mv, t))
        a = max(0, t-hit); back = .9*(1-math.exp(-9*a)); lean = math.radians(16)*math.exp(-5*a)*math.sin(min(a*14, math.pi)); L = np.array([[1, 0, 0], [0, math.cos(lean), math.sin(lean)], [0, -math.sin(lean), math.cos(lean)]])
        for k, (r, p) in stand.items():
            if k in dummy: q = L @ (turn @ p + [0, 3, 0]); P.place(dummy[k], L @ turn @ r, q + [0, -3, -4.6-back])
        for b, c in white:
            f = 1-see[i]; b.inputs["Base Color"].default_value = tuple(x+(1-x)*f for x in c[:3])+(1,); b.inputs["Emission Strength"].default_value = 1.1*f
        yield shot(s, d, i)


def kick(d):
    mv = Move.load(LIB/"moves/heavy_slam.json"); hit = mv.data["events"][0][0]; n = round((mv.length+.2)*FPS)
    rows = [[float(x) for x in l.split()] for l in run(f"for f = 0, {n-1} do local t = f/{FPS}-{hit} if t < 0 or t > Feel.Numbers.kickLength then print(0,0,0) else print(Feel.Numbers.kickAt(t, 1)) end end").splitlines()]
    s, me = scene(mv); c = s.camera; home = c.matrix_world.copy() if c.matrix_world != Matrix() else None
    bpy.context.view_layer.update(); home = c.matrix_world.copy(); c.data.lens_unit = "FOV"; fov = math.degrees(c.data.angle)
    for i, (up, side, zoom) in enumerate(rows):
        for k, (r, p) in mv.world(min(i/FPS, mv.length)).items():
            if k in me: P.place(me[k], r, p)
        # the preview camera sees about half as much as a Roblox camera (70 degrees), so halve the move too
        k = fov/70; c.matrix_world = home @ Matrix.Rotation(math.radians(side*k), 4, "Y") @ Matrix.Rotation(math.radians(up*k), 4, "X"); c.data.angle = math.radians(fov+zoom*k)
        yield shot(s, d, i)


for name in sys.argv[2:] or ["flash", "kick"]:
    with tempfile.TemporaryDirectory() as d: flat.gif(name, globals()[name](d), FPS)

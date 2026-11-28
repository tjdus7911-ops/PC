"""Shared animation set for every NPC rig (procedural keyframes, 24 fps).

Rotations are written in armature axes relative to the parent (see charkit.rot_local):
  character faces -Y · ex<0 swings a limb forward (thigh, upper arm, forearm) · ex>0 bends a knee
  back or leans the spine/head forward · ez turns the head · arm out to the side: L ey<0, R ey>0.

Loops (name ends without _once): idle, walk, talk, sit, sit_type, sit_eat, sit_call
One-shots: sit_down, stand_up, sit_nod, pay
"""
import math
import bpy
from charkit import apply_pose, key_all, blend, add

FPS = 24


def _ss(t):
    return t * t * (3 - 2 * t)


def stand(k, t=0.0):
    b = math.sin(t * 2 * math.pi)
    return {
        "spine": (0.6 * b, 0, 0), "chest": (1.2 * b, 0, 0), "neck": (-0.5 * b, 0, 0),
        "head": (2, 0, 3 * math.sin(t * 2 * math.pi * 0.5)),
        "upper_arm.L": (1.5, 3, 0), "upper_arm.R": (1.5, -3, 0),
        "forearm.L": (-9 - 1.5 * b, 0, 0), "forearm.R": (-9 - 1.5 * b, 0, 0),
        "hand.L": (0, 0, -10), "hand.R": (0, 0, 10),
        "shin.L": (2, 0, 0), "shin.R": (2, 0, 0), "thigh.L": (-1, 0, 0), "thigh.R": (-1, 0, 0),
        "hips_loc": (0, 0, -0.004 * k),
    }


def walk(k, t):
    p = t * 2 * math.pi
    s, c = math.sin(p), math.cos(p)
    th = 24.0
    return {
        "hips_loc": (0, 0, (0.012 * math.cos(2 * p) - 0.014) * k),
        "hips": (0, 0, 5 * s), "spine": (3, 0, -2.5 * s), "chest": (2, 0, -3 * s), "neck": (-3, 0, 1.5 * s), "head": (0, 0, 0),
        "thigh.L": (-th * s - 2, 0, 0), "thigh.R": (th * s - 2, 0, 0),
        "shin.L": (6 + 42 * max(0.0, c) ** 1.3, 0, 0), "shin.R": (6 + 42 * max(0.0, -c) ** 1.3, 0, 0),
        "foot.L": (-6 * s + 8 * max(0.0, c), 0, 0), "foot.R": (6 * s + 8 * max(0.0, -c), 0, 0),
        "upper_arm.L": (17 * s + 2, 3, 0), "upper_arm.R": (-17 * s + 2, -3, 0),
        "forearm.L": (-14 - 8 * max(0.0, -s), 0, 0), "forearm.R": (-14 - 8 * max(0.0, s), 0, 0),
        "hand.L": (0, 0, -12), "hand.R": (0, 0, 12),
    }


def sit_base(k):
    """Seated at a PC desk, hands on keyboard and mouse (feet stay at the rig origin)."""
    return {
        "hips_loc": (0, 0.42 * k, -0.42 * k), "spine": (3, 0, 0), "chest": (4, 0, 0), "neck": (2, 0, 0), "head": (6, 0, 0),
        "thigh.L": (-86, -2, 3), "thigh.R": (-86, 2, -3), "shin.L": (84, 0, 0), "shin.R": (84, 0, 0), "foot.L": (2, 0, 0), "foot.R": (2, 0, 0),
        "upper_arm.L": (-30, 9, 0), "upper_arm.R": (-30, -6, 0),
        "forearm.L": (-60, 0, 10), "forearm.R": (-58, 0, -4),
        "hand.L": (6, 0, -78), "hand.R": (6, 0, 80),
    }


def sit_idle(k, t):
    """Leaning back, hands on the lap, looking around now and then."""
    b = math.sin(t * 2 * math.pi)
    look = math.sin(t * 2 * math.pi) * 18 * _ss(max(0.0, math.sin(t * 4 * math.pi)))
    return add(sit_base(k), {
        "spine": (-9 + 0.8 * b, 0, 0), "chest": (-2 + 1.2 * b, 0, 0), "head": (-4, 0, look),
        "upper_arm.L": (18, -4, 0), "upper_arm.R": (18, 4, 0), "forearm.L": (-6, 0, -10), "forearm.R": (-8, 0, 4),
    })


def sit_type(k, t):
    p = t * 2 * math.pi
    tap = lambda ph: 2.5 * max(0.0, math.sin(p * 8 + ph)) ** 2
    mouse = 4 * math.sin(p * 2)
    return add(sit_base(k), {
        "forearm.L": (-tap(0), 0, 0), "forearm.R": (-tap(1.7) * 0.4, 0, mouse * 0.6), "hand.L": (-tap(2.2) * 1.5, 0, 0),
        "upper_arm.R": (0, mouse * 0.5, 0), "head": (math.sin(p) * 1.5, 0, math.sin(p * 2) * 3), "chest": (math.sin(p) * 0.8, 0, 0),
    })


def sit_eat(k, t):
    """Right hand brings food to the mouth once per cycle, head dips to meet it."""
    lift = _ss(max(0.0, math.sin(t * 2 * math.pi)))
    return add(sit_base(k), {
        "upper_arm.R": (-30 * lift, -34 * lift, 0), "forearm.R": (-60 * lift, 0, 18 * lift), "hand.R": (-25 * lift, 0, -50 * lift),
        "head": (6 * lift, 0, -4 * lift), "chest": (4 * lift, 0, 0),
    })


def sit_call(k, t):
    """Raises the right hand to call the staff, small wave."""
    w = math.sin(t * 2 * math.pi * 2)
    base = sit_base(k)
    base.update({"upper_arm.R": (-158, 14, 0), "forearm.R": (-22, 0, 0), "hand.R": (0, 0, 70 + 14 * w), "head": (-4, 0, -10)})
    return base


def sit_nod(k, t):
    n = math.sin(t * 2 * math.pi * 2) * (1 - t)
    return add(sit_base(k), {"head": (14 * max(0.0, n), 0, 0), "neck": (4 * max(0.0, n), 0, 0)})


def talk(k, t):
    p = t * 2 * math.pi
    g = _ss(max(0.0, math.sin(p)))
    return add(stand(k, t), {"upper_arm.R": (-14 * g, -4 * g, 0), "forearm.R": (-48 * g, 0, -10 * g), "hand.R": (0, 0, -30 * g),
                             "head": (2 * math.sin(p * 2), 0, 4 * math.sin(p))})


def pay(k, t):
    g = _ss(min(1.0, t * 1.6))
    return add(stand(k, 0), {"upper_arm.R": (-42 * g, 4 * g, 0), "forearm.R": (-46 * g, 0, 0), "hand.R": (-10 * g, 0, 60 * g), "head": (8 * g, 0, 0)})


def sit_down(k, t):
    e = _ss(t)
    pose = blend(stand(k, 0), sit_base(k), e)
    return add(pose, {"spine": (22 * math.sin(math.pi * t), 0, 0), "chest": (6 * math.sin(math.pi * t), 0, 0)})


def stand_up(k, t):
    return sit_down(k, 1.0 - t)


ANIMS = [
    ("idle", 72, lambda k, t: stand(k, t), True),
    ("walk", 26, walk, True),
    ("talk", 72, talk, True),
    ("pay", 30, pay, False),
    ("sit", 120, sit_idle, True),
    ("sit_type", 48, sit_type, True),
    ("sit_eat", 72, sit_eat, True),
    ("sit_call", 48, sit_call, True),
    ("sit_nod", 30, sit_nod, False),
    ("sit_down", 24, sit_down, False),
    ("stand_up", 24, stand_up, False),
]


def bake_all(rig, k):
    """Create one action per animation and park it on its own NLA track (exported by name)."""
    ad = rig.animation_data_create()
    for name, frames, fn, loop in ANIMS:
        act = bpy.data.actions.new(f"{rig.name}|{name}")
        ad.action = act
        for f in range(frames + 1):
            t = f / frames
            apply_pose(rig, fn(k, t))
            key_all(rig, f)
        tr = ad.nla_tracks.new()
        tr.name = name
        st = tr.strips.new(name, 0, act)
        st.name = name
        tr.mute = True
        ad.action = None
    apply_pose(rig, {})
    return [a[0] for a in ANIMS]

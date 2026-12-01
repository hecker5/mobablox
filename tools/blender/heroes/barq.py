"""Barq (برق), the lightning duelist: dark navy suit with glowing blue lines, a face mask, a
glowing blue headband with long ribbons, a ponytail, the sheath on his back and a glowing katana.
Reference: docs/HERO_REFERENCES.md (Barq turnaround)."""
import importlib
import os
import sys

REPO = os.environ.get("KAFU_REPO", r"C:\Users\xxtro\Documents\mobablox")
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import kafu_blender as K  # noqa: E402

importlib.reload(K)

PALETTE = {
    "skin": (170, 124, 90), "skin_shadow": (136, 96, 68), "eye_white": (236, 230, 220), "eye_dark": (25, 20, 18),
    "black": (20, 20, 24), "hair": (22, 22, 28), "navy": (34, 38, 70), "navy_dark": (24, 26, 44),
    "steel": (130, 134, 146), "glow": (80, 190, 255), "gold": (205, 160, 70), "blade": (196, 210, 225),
    "wrap": (40, 42, 52),
}

hero = K.Hero("Barq", PALETTE, os.path.join(REPO, "assets", "export"))
B = K.body(hero, {
    "skin": "skin", "width": 0.8, "depth": 0.78, "height": 1.0, "top": "navy", "top_trim": "navy_dark",
    "belt": "navy_dark", "belt_trim": "gold", "pants": "black", "boots": "black", "boots_trim": "wrap",
    "sleeves": "navy_dark", "forearms": "wrap", "gloves": None, "hair": "hair", "brows": "hair",
})
F, H = B["F"], B["H"]
S = F.shape

# Glowing lines down the chest and the sash
for sx in (1, -1):
    S("UpperTorso", "glow", "box", (0.32 * sx, -0.69, 4.05), (0.08, 0.05, 1.3), rot=(0, -6 * sx, 0))
    S("UpperTorso", "steel", "box", (0.95 * sx, 0, 4.88), (0.5, 1.0, 0.18), rot=(0, 15 * sx, 0), bevel=0.04)
S("UpperTorso", "black", "box", (0, -0.7, 4.3), (0.12, 0.05, 2.0), rot=(0, -40, 0))  # sheath strap
S("LowerTorso", "navy", "box", (0, -0.55, 2.55), (1.2, 0.08, 1.0), taper=(1.3, 1.0), bevel=0.03)

# Face mask over the nose and mouth
H.shape("Head", "black", "box", (0, -0.34, 5.28), (0.92, 0.36, 0.48), bevel=0.08)

# Ponytail
PT = "Ponytail"
H.shape(PT, "hair", "ball", (0, 0.55, 5.95), (0.3, 0.3, 0.3), seg=8, rings=5)
H.shape(PT, "hair", "cone", (0, 0.68, 5.65), (0.32, 0.3, 0.6), taper=(0.3, 0.3), rot=(-160, 0, 0), seg=8)
H.accessory(PT, "HairAttachment", (0, 0, 6.1))

# Glowing headband with two ribbons flowing back
HB = "HeadbandGlow"
H.shape(HB, "glow", "ring", (0, 0.02, 5.82), (1.08, 1.06, 0.13), seg=16, rings=4)
for k, sx in enumerate((1, -1)):
    H.shape(HB, "glow", "box", (0.22 * sx, 0.9, 5.72 - 0.1 * k), (0.06, 1.0, 0.1), rot=(-12, 0, 25 * sx))
H.accessory(HB, "HatAttachment", (0, 0, 6.1))

# Sheath across his back
SH = "Sheath"
S(SH, "black", "box", (0.1, 0.72, 3.9), (0.24, 0.14, 3.6), rot=(0, -40, 0), bevel=0.04)
S(SH, "gold", "box", (0.98, 0.72, 4.95), (0.28, 0.16, 0.14), rot=(0, -40, 0))
F.accessory(SH, "BodyBackAttachment", (0, 0.66, 4.1))

# Katana: handle up +Z from the grip, the edge faces forward (-Y)
W = 4.0
KA, KAG = "Katana", "KatanaGlow"
hero.shape(KA, "wrap", "cyl", (W, 0, 0), (0.26, 0.3, 1.1), seg=8)
hero.shape(KA, "gold", "cyl", (W, 0, 0.62), (0.8, 0.6, 0.1), seg=10)
hero.shape(KA, "gold", "cyl", (W, 0, -0.6), (0.3, 0.32, 0.18), seg=8)
hero.shape(KA, "blade", "box", (W, 0.02, 2.8), (0.1, 0.32, 4.2), taper=(1.0, 0.8))
hero.shape(KA, "blade", "cone", (W, -0.02, 5.05), (0.1, 0.26, 0.4), taper=(1.0, 0.05), seg=4, rot=(0, 0, 45))
hero.shape(KA, "glow", "box", (W + 0.12, 0, -1.05), (0.08, 0.1, 0.8), rot=(0, 15, 0))
hero.shape(KAG, "glow", "box", (W, -0.17, 2.8), (0.06, 0.06, 4.1))
for i in range(3):
    hero.shape(KAG, "glow", "box", (W, 0.05, 1.2 + i * 0.35), (0.11, 0.12, 0.18))
hero.weapon(KA, grip=(W, 0, 0), trail_a=(W, 0, 4.9), trail_b=(W, 0, 1.1), extra=(KAG,))

tris = hero.finish()
print({"tris": hero.triangles(), "per_part": tris})

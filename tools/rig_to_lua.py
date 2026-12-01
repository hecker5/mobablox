"""Turns a hero's rig JSON (from tools/blender) into the Luau data table that
tools/studio/setup_hero.luau reads in Roblox Studio.

    python tools/rig_to_lua.py assets/export/Tuwaiq_rig.json
"""
import json
import sys


def f(v):
    return "{%s}" % ",".join("%g" % round(x, 3) for x in v)


def main(path):
    r = json.load(open(path, encoding="utf-8"))
    parts = []
    for name, p in r["parts"].items():
        if "centre" not in p:
            continue
        atts = [a for a in r["attachments"] if a["part"] == name]
        at = ",".join('{"%s",%s,%s}' % (a["name"], f(a["pos"]), f(a["rot"])) for a in atts)
        extra = ""
        if p.get("glow"):
            extra += ",glow=%s" % f(p["glow"])
        if p.get("form"):
            extra += ',form="%s"' % p["form"]
        parts.append('%s={k="%s",a="%s",c=%s,t={%s}%s}' % (name, p["kind"], p.get("attach", ""), f(p["centre"]), at, extra))
    root = [a for a in r["attachments"] if a["part"] == "HumanoidRootPart"][0]["pos"]
    weapon = r.get("weapon") or {}
    print('local HERO="%s"' % r["hero"])
    print("local D={" + ",\n".join(parts) + "}")
    print("local ROOT=" + f(root))
    print('local WEAPON_MAIN="%s"' % weapon.get("main", ""))
    print("local DEFAULT_FORM=" + ('"%s"' % weapon["default_form"] if weapon.get("default_form") else "nil"))


if __name__ == "__main__":
    main(sys.argv[1])

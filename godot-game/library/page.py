"""The picture catalog of the library (see build.py): one page and one picture sheet per kit."""
import json, os
import numpy as np
from PIL import Image, ImageDraw


def _img(game, atl, cache, a):
    if a not in cache:
        cache[a] = Image.open(os.path.join(game, atl[a])).convert("RGBA")
    return cache[a]


def make(out, game, lib, items, atl, cells=(), styled=None):
    os.makedirs(out, exist_ok=True)
    cache, kits, drawn = {}, [], {}
    for d in cells:
        for f in sorted(os.listdir(d)):
            i = f.split(".")[0]
            if f.endswith(".npz") and "+" in i and "in_" + i.split("+")[1] in lib["kits"] and i != "town_cabin+dune" and (i not in items or i[:5] == "town_" and f.endswith(".sheet.npz") and i not in drawn):      # (a steep roof cannot carry plaster vaults)
                z = np.load(os.path.join(d, f), allow_pickle=False)
                c = z["col"].astype(float)
                if i.endswith("+dune"):
                    c[..., :3] *= .8                  # as layers.py packs it for the game
                im = Image.fromarray(c.astype("uint8")).convert("RGBA")
                im = im.crop(im.getbbox())
                if i in items:                        # the game's own picture of it is only the coat over a base: show the two together
                    drawn[i] = im
                    continue
                b = items.get(i.split("+")[0], {})
                items[i] = styled(i, b.get("uses", []), im.width * .06, b.get("tall_m", 0) or im.height * .05, "")
                drawn[i] = im
                lib["kits"]["in_" + i.split("+")[1]]["items"].append(i)

    def cut(i):
        if i in drawn:
            return drawn[i]
        x, y, w, h = items[i]["_r"]
        return _img(game, atl, cache, items[i]["_a"]).crop((x, y, x + w, y + h))
    S = 132
    for k, v in lib["kits"].items():
        ids = sorted(v["items"])
        if not ids:
            continue                              # (a style whose pieces are only drawn, when their cells are not given)
        cols = 6
        rows = -(-len(ids) // cols)
        sh = Image.new("RGBA", (cols * S, rows * S))
        for n, i in enumerate(ids):
            t = cut(i)
            s = (S - 12) / max(t.size)
            s = min(3, int(s)) if s >= 1 else s
            t = t.resize((max(1, round(t.width * s)), max(1, round(t.height * s))), Image.NEAREST if s >= 1 else Image.LANCZOS)
            sh.paste(t, (n % cols * S + (S - t.width) // 2, n // cols * S + S - 8 - t.height))
        sh.quantize(200).save(os.path.join(out, f"{k}.png"), optimize=True)
        kits.append({"id": k, "name": v["name"], "about": v["about"], "rows": rows, "items": [
            [items[i]["name"], items[i]["wide_m"], items[i]["tall_m"], items[i]["uses"], items[i]["walk_in"], items[i]["tech"], i] for i in ids]})
    # the poster: one scene put together only from library pieces, drawn at one scale
    W, H, m = 1240, 560, 0.06
    bg = Image.new("RGBA", (W, H), (201, 137, 88, 255))
    d = ImageDraw.Draw(bg)
    import random
    r = random.Random(7)
    for _ in range(900):
        x, y = r.randrange(W), r.randrange(H)
        c = r.choice([(194, 130, 82), (208, 145, 95), (188, 124, 78)])
        d.rectangle((x, y, x + r.randrange(4, 40), y + 1), fill=c)

    def put(i, x, y, im=None, k=None):
        t = im or cut(i)
        k = k or 1.0
        if k != 1.0:
            t = t.resize((max(1, round(t.width * k)), max(1, round(t.height * k))), Image.LANCZOS)
        w, h = t.size
        x0, y0 = int(x - w / 2), int(y - h)
        sd = Image.new("RGBA", (W, H))
        if w > 90:       # big things: their own lower outline, pushed away from the light
            dark = Image.new("RGBA", t.size, (70, 34, 30, 105))
            dark.putalpha(t.getchannel("A").point(lambda v: 105 if v > 90 else 0))
            dark.paste((0, 0, 0, 0), (0, 0, w, int(h * .45)))
            for q in range(0, int(w * .07)):
                sd.paste(dark, (x0 + q, y0 - q // 3), dark.getchannel("A").point(lambda v: 255 if v else 0))
        else:
            ax, ay = x0 + items[i]["_n"][0] * k, y0 + items[i]["_n"][1] * k
            r2 = min(w * .4, 16)
            ImageDraw.Draw(sd).ellipse((ax - r2 * .6, ay - r2 * .4, ax + r2 * 1.7, ay + r2 * .35), fill=(70, 34, 30, 100))
        bg.alpha_composite(sd)
        bg.alpha_composite(t, (x0, y0) if min(x0, y0) >= 0 else (max(0, x0), 0), (0, 0) if min(x0, y0) >= 0 else (max(0, -x0), max(0, -y0)))
    j = json.load(open(os.path.join(game, "pixel/rover/outrider_hd.json")))
    scene = [("nat_spike", 90, 130, 1.3), ("nat_hoodoo", 1170, 150, 1.3), ("town_hab", 330, 190, 1), ("town_cabin", 640, 175, 1), ("town_mast", 480, 200, 1),
             ("town_cantina", 940, 215, 1), ("inf_turbine", 190, 230, 1), ("dsr_ocotillo", 60, 290, 1.3), ("town_lamp", 790, 260, 1), ("mkt_stall_fruit", 560, 275, 1),
             ("mkt_stall_spice", 670, 285, 1), ("mule_landed", 330, 440, 1), ("town_conthome", 1090, 370, 1), ("mkt_foodcart", 800, 330, 1), ("st_bench", 900, 330, 1),
             ("pd2_bowser", 560, 420, 1), ("farm_windpump", 1190, 470, 1), ("rc_tent1", 830, 500, 35 / 60), ("rc_solar1", 960, 520, 35 / 60), ("prickly_pear", 1130, 530, 1.3), ("dsr_agave", 110, 530, 1.3), ("pd2_drums", 640, 500, 1)]
    for i, x, y, k in scene:
        if i in items:
            put(i, x, y, None, k)
        else:
            print("poster: no", i)
    bg.convert("RGB").save(os.path.join(out, "poster.jpg"), quality=86)
    mods = [{k: x[k] for k in ("id", "shelf", "state", "from", "name", "does", "todo")} for x in lib["modules"]]
    data = {"kits": kits, "mods": mods, "builds": lib["builds"], "recipes": lib["recipes"], "n": len(items)}
    t = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "page.html")).read()
    open(os.path.join(out, "index.html"), "w").write(t.replace("/*DATA*/null", json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")))

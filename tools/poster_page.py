#!/usr/bin/env python3
"""Put the movie poster on the web pages, so it shows from the first moment while the game loads.
usage: python3 tools/poster_page.py          (after changing pixel/ui/start/poster*.webp or the title's place)
Fills <!--POSTER--> ... <!--/POSTER--> in the test link's page and the offline app's page: both pictures and the title's
letter shapes go inside the page itself (about 220 KB), so there is no extra file to publish. The game draws the same poster
in the same place (pixel/ui/v3_welcome.gd: poster_rect, title_size) and calls hcPosterGone() once it has.
Needs: pip install fonttools"""
import base64, os, re
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
GAME = os.path.join(ROOT, "godot-game", "game")
PAGES = [os.path.join(GAME, "tools", "web_pixel_index.html"), os.path.join(ROOT, "tools", "offline_v3", "shell.html")]
HEAD = float(re.search(r"const HEAD := ([\d.]+)", open(os.path.join(GAME, "pixel/ui/v3_welcome.gd")).read()).group(1))


def letters(font, word, track=0.05):
    """one word as an svg path in font units, and its width in em"""
    gs, cmap, em = font.getGlyphSet(), font.getBestCmap(), font["head"].unitsPerEm
    out, x = [], 0
    for ch in word:
        g = cmap[ord(ch)]
        pen = SVGPathPen(gs, ntos=lambda v: "%d" % round(v))
        gs[g].draw(pen)
        out.append('<path transform="translate(%d 0)" d="%s"/>' % (round(x), pen.getCommands()))
        x += gs[g].width + track * em
    return "".join(out), (x - track * em) / em, em


def block():
    uri = lambda n: "data:image/webp;base64," + base64.b64encode(open(os.path.join(GAME, "pixel/ui/start", n), "rb").read()).decode()
    f = instantiateVariableFont(TTFont(os.path.join(GAME, "pixel/ui/fonts/Saira.ttf")), {"wght": 700, "wdth": 118})
    svg = []
    for w in ("HUMAN", "CITIZEN", "HUMAN CITIZEN"):
        p, wide, em = letters(f, w)
        svg.append('<svg viewBox="0 %d %d %d" data-w="%.4f" aria-hidden="true"><g transform="scale(1 -1)">%s</g></svg>' % (-em, round(wide * em), round(em * 1.2), wide, p))
    return """<!--POSTER-->
<style>
#hcp{position:absolute;inset:0;z-index:5;overflow:hidden;background:#2c1e42;transition:opacity .35s;pointer-events:none}
#hcp img{position:absolute;image-rendering:pixelated;max-width:none}
#hcp:before{content:"";position:absolute;z-index:1;inset:0 0 70%% 0;background:linear-gradient(rgba(7,9,18,.6),rgba(7,9,18,0))}
#hcp svg{position:absolute;z-index:2;fill:#f1ece1;overflow:visible;filter:drop-shadow(0 1px 7px rgba(25,8,18,.45))}
#hcp i{position:absolute;z-index:2;height:3px;border-radius:2px;background:rgba(241,236,225,.22);overflow:hidden}
#hcp i:after{content:"";position:absolute;inset:0;width:38%%;border-radius:2px;background:#f4ab3f;animation:hcp 1.5s ease-in-out infinite alternate}
@keyframes hcp{from{transform:translateX(-10%%)}to{transform:translateX(173%%)}}
</style>
<div id="hcp" role="img" aria-label="Human Citizen. The captain stands in front of the setting sun with the squad behind him.">
<img id="hcp-up" alt="" src="%s"><img id="hcp-wide" alt="" src="%s">
%s<i></i></div>
<script>
// The movie poster while the game loads (made by tools/poster_page.py; the game draws the same one in the same place).
(function(){
 var box = document.getElementById('hcp'), up = document.getElementById('hcp-up'), wide = document.getElementById('hcp-wide');
 var t = box.querySelectorAll('svg'), line = box.querySelector('i'), gone = false;
 function put(el, x, y, w, h){ el.style.display = 'block'; el.style.left = x + 'px'; el.style.top = y + 'px'; el.style.width = w + 'px'; el.style.height = h + 'px'; }
 function word(el, x, base, fs){ var w = +el.dataset.w * fs; put(el, x === null ? (innerWidth - w) / 2 : x, base - fs, w, fs * 1.2); }
 function lay(){
  if (gone) return;
  var W = innerWidth, H = innerHeight, side = W > H * 1.1, im = side ? wide : up, iw = side ? 852 : 393, ih = side ? 393 : 852;
  var k = Math.max(W / iw, H / ih), h = ih * k, fs = side ? 34 : Math.min(52, (W - 48) / 6.4);
  var y = side ? (H - h) * 0.15 : Math.min(0, Math.max(H - h, 34 + fs * 1.94 + 14 - %s * h));
  up.style.display = wide.style.display = t[0].style.display = t[1].style.display = t[2].style.display = 'none';
  put(im, (W - iw * k) / 2, y, iw * k, h);
  if (side) word(t[2], 24, 8 + 12 + fs, fs); else { word(t[0], null, 34 + fs, fs); word(t[1], null, 34 + fs * 1.94, fs); }
  var lw = Math.min(W - 48, 236);
  put(line, side ? 24 : (W - lw) / 2, H - (side ? 60 : 92), lw, 3);
 }
 lay(); addEventListener('resize', lay);
 // the game says when its own poster is drawn; whatever happens, this one never stays in the way
 window.hcPosterGone = function(){ if (gone) return; gone = true; box.style.opacity = 0; setTimeout(function(){ box.remove(); }, 400); };
 window.hcPosterStarted = function(){ setTimeout(window.hcPosterGone, 45000); };
 window.hcPosterStop = function(){ line.style.display = 'none'; };
})();
</script>
<!--/POSTER-->""" % (uri("poster.webp"), uri("poster_wide.webp"), "\n".join(svg), HEAD)


if __name__ == "__main__":
    b = block()
    for p in PAGES:
        s = open(p, encoding="utf-8").read()
        assert s.count("<!--POSTER-->") == 1 and s.count("<!--/POSTER-->") == 1, p
        s = re.sub(r"<!--POSTER-->.*<!--/POSTER-->", lambda m: b, s, flags=re.S)
        open(p, "w", encoding="utf-8").write(s)
        print(os.path.relpath(p, ROOT), len(s) // 1024, "KB")

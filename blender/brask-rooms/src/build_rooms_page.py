"""Page: Brask rooms with working doors. python build_rooms_page.py <rooms_out_dir> <page_dir>
Reads <room>/info.json + <room>_painted.png + doors/<id>_<k>/..._painted.png; writes webp images + index.html."""
import sys, os, json, math
from PIL import Image
src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst + '/img', exist_ok=True)
ORDER = ['corrU', 'galley', 'med', 'crew', 'cap', 'lobby', 'survey', 'wash', 'trunkU', 'arms', 'alcove', 'fd']
TYPE = dict(p='Pressure door', d='Cabin door', h='Escape hatch', c='Crawl hatch', b='Outer bay door')
NOTE = dict(galley='Muster point. Galley units and fold-down mess on the hull, two tables for eight, stores and the crew board on the aft wall.',
            med='Treatment bed under the porthole, med stores, first aid and sink on the aft wall. Escape hatches fore and aft.',
            crew='Three two-bunk cabins with portholes and sliding doors, each with its own lockers, around a commons table.',
            cap="Day cabin (desk, chart screen, table for four, safe), sleeping cabin with the respawn bed and porthole, private head.",
            lobby='Top stop of the lift. Suit lockers, rescue suits, bench and helmet hooks. Doors to the corridor, the captain and the flight deck.',
            survey='Scanner station, drone rack, sample bench and lockers, a drone on its cradle. The big outer door on the port hull drops out as a platform.',
            wash='Two heads, two showers, two sinks.',
            arms='Weapon rack, suit rack, gear lockers and the charging bench.',
            alcove='Open to the corridor: personal lockers, emergency locker, fire point.',
            trunkU='Mid-ship ladder through every level.',
            corrU='1.2 m wide on the near side so the captain is never hidden. Pressure doors split it into sections. Service panels all along.')
rooms = []
for rid in ORDER + sorted(set(os.listdir(src)) - set(ORDER) - {'deckU'}):
    d = os.path.join(src, rid)
    if not os.path.isfile(d + '/info.json'): continue
    info = json.load(open(d + '/info.json'))
    p = d + '/%s_painted.png' % rid
    if not os.path.exists(p): print('no paint', rid); continue
    im = Image.open(p).convert('RGBA'); im.save(dst + '/img/%s.webp' % rid, quality=84, method=5)
    doors = []
    for di in info.get('doors', []):
        fr = []
        for k in range(len(di['ts'])):
            fp = d + '/doors/%s_%d/%s_%s_%d_painted.png' % (di['id'], k, rid, di['id'], k)
            if os.path.exists(fp):
                Image.open(fp).convert('RGBA').save(dst + '/img/%s_%s_%d.webp' % (rid, di['id'], k), quality=86, method=5); fr.append(1)
            else: fr.append(0)
        doors.append(dict(id=di['id'], type=di['type'], name=TYPE.get(di['type'], 'Door'), crop=di['crop'], fr=fr, cut=di['cut']))
    x0, x1, y0, y1 = info['box']
    rooms.append(dict(id=rid, title=info.get('title', rid), w=info['w'], h=info['h'], o=info['origin_px'], doors=doors,
                      box=info['box'], note=NOTE.get(rid, ''), depth=-.579 * (x0 + x1) / 2 + .579 * (y0 + y1) / 2))
    print('room', rid, info['w'], info['h'], len(doors))
deck = None
dd = os.path.join(src, 'deckU')
if os.path.isfile(dd + '/deckU_painted.png'):
    di = json.load(open(dd + '/info.json'))
    Image.open(dd + '/deckU_painted.png').convert('RGBA').save(dst + '/img/deckU.webp', quality=84, method=5)
    deck = dict(w=di['w'], h=di['h'], rooms=di['rooms'])
data = json.dumps(dict(rooms=rooms, deck=deck))
html = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'rooms_page.html')).read().replace('__DATA__', data)
open(dst + '/index.html', 'w').write(html)
print('page', len(rooms), 'rooms')

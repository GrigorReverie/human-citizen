"""Page: Brask rooms with working doors. python build_rooms_page.py <rooms_out_dir> <page_dir>
Reads <room>/info.json + <room>_painted.png + doors/<id>_<k>/..._painted.png; writes webp images + index.html."""
import sys, os, json, math
from PIL import Image
src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst + '/img', exist_ok=True)
ORDER = ['corrU', 'galley', 'med', 'crew', 'cap', 'lobby', 'survey', 'wash', 'trunkU', 'arms', 'alcove', 'fd', 'gal',
         'hold', 'corrM', 'power', 'shop', 'grow', 'life', 'store', 'trunkM', 'prep', 'av', 'fuelP', 'fuelS', 'nose',
         'dflat', 'dcrawl', 'lock', 'holdU']
DECKS = [('up', 'deckU', 'Upper deck'), ('main', 'deckM', 'Main deck'), ('roof', 'deckR', 'Roof level')]
TYPE = dict(p='Pressure door', d='Cabin door', h='Escape hatch', c='Crawl hatch', b='Outer bay door', w='Wide hoist hatch', r='Cargo ramp')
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
            fd='Rebuilt from the kit: wraparound glass on the hull, dash, two pilot seats, the captain\'s chair behind them, systems desk, lockers, the floor hatch down to avionics.',
            gal='Inside the starboard blister: cooler 1, water tanks, fire bottles. The outer bay door drops out so a cooler can be swapped from outside.',
            hold='Double height, and the cargo floor is empty until you load it. Ship stairs run up the port wall to the landing grate by the forward gallery; the port catwalk stays open above them. Wall lockers, a shelf and a cargo net for ship stores. The stern ramp drops to the ground; the wide hatch forward lets the power plant out.',
            corrM='Same line as the upper corridor. Doors into power, workshop, grow room and life support; pressure doors split it; service panels along the wall.',
            power='Power plant on its skid, batteries, switchboard and the engineer console. The wide hatch aft is the plant\'s way out to the hold.',
            shop='Fabricator in the middle, material hoppers and the recycler on the hull, console, workbench and tool wall, the hover sled parked by the door.',
            grow='Grow racks on the hull, island bed under its lamp, seedling shelf, nutrient tanks and the potting bench.',
            life='Three CO2 scrubbers, the water recycler, oxygen tanks, air handler and the scrubber cartridge wall.',
            store='General stores along the corridor: material bins, parts racks, a shelf, crates, ore totes, scrap, bars and fuel cells.',
            trunkM='Main deck stop of the mid-ship ladder.',
            prep='Bottom stop of the lift. Six suit bays, bench, gear rack, helmet hooks, boot wash, rescue suit. Dust stops here.',
            av='Computer racks, flight computer, emergency batteries and the sensor desk, under the flight deck.',
            fuelP='Crawl-height blister: two fuel tanks, reached by the crawl hatch from the hold.',
            fuelS='Crawl-height blister: fuel tank and the quantum drive in its swap frame.',
            nose='Crawl only: nose sensors and their pumps, swapped through the chin panels.',
            dflat='Over the hold: shield generators A and B, cooler 2, coolant header and pump. Ladder down to the stern bridge, crawl hatch forward.',
            dcrawl='1.5 m crawlway along the spine with pipe runs and antenna gear, from the machinery flat to the roof airlock.',
            lock='Top stop of the lift under the docking collar: suit bay, emergency locker, fire point.',
            holdU='The hold\'s upper level: catwalks down both sides, the stern bridge and the forward gallery, all grating with railings. The ship stairs come up through the gap by the gallery.',
            corrU='1.2 m wide on the near side so the captain is never hidden. Pressure doors split it into sections. Service panels all along.')
rooms = []
for rid in ORDER + sorted(set(os.listdir(src)) - set(ORDER) - {'deckU', 'deckM', 'deckR', '_r2', '_r3', '_q', '_pack'}):
    d = os.path.join(src, rid)
    if not os.path.isfile(d + '/info.json'): continue
    info = json.load(open(d + '/info.json'))
    p = d + '/%s_painted.png' % rid
    if not os.path.exists(p): print('no paint', rid); continue
    im = Image.open(p).convert('RGBA'); im.save(dst + '/img/%s.webp' % rid, quality=84, method=5)
    pa = d + '/alert/%s_alert_painted.png' % rid
    alert = os.path.exists(pa)
    if alert: Image.open(pa).convert('RGBA').save(dst + '/img/%s_alert.webp' % rid, quality=80, method=5)
    pe = d + '/eng/%s_eng_painted.png' % rid
    eng = os.path.exists(pe)
    if eng: Image.open(pe).convert('RGBA').save(dst + '/img/%s_eng.webp' % rid, quality=80, method=5)
    doors = []
    for di in info.get('doors', []):
        fr = []; crops = []; sx = 0
        for k, fn in enumerate(di.get('frames', [])):
            fp = d + '/doors/%s/%s_%s_painted.png' % (fn, rid, fn)
            if not os.path.exists(fp): fr.append(0); continue
            fi = Image.open(fp).convert('RGBA'); bb = fi.getchannel('A').point(lambda a: 255 if a > 6 else 0).getbbox()
            if not bb: fr.append(0); continue
            crops.append(fi.crop(bb))
            fr.append([bb[0], bb[1], bb[2] - bb[0], bb[3] - bb[1], sx]); sx += bb[2] - bb[0] + 2
        if crops:  # one strip per door (artifact file limit): frames side by side, f[k][4] = x in strip
            st = Image.new('RGBA', (sx, max(c.size[1] for c in crops)), (0, 0, 0, 0))
            for c, f in zip(crops, [f for f in fr if f]): st.paste(c, (f[4], 0))
            st.save(dst + '/img/%s_%s.webp' % (rid, di['id']), quality=86, method=5)
        x0c, y0c = di['crop'][:2]
        doors.append(dict(id=di['id'], type=di['type'], name=TYPE.get(di['type'], 'Door'), crop=di['crop'], f=fr, cut=di['cut'],
                          so=di['seq_open'], sc=di['seq_close'], lamp=di.get('lamp'), c=di.get('c')))
    x0, x1, y0, y1 = info['box']
    rooms.append(dict(id=rid, title=info.get('title', rid), w=info['w'], h=info['h'], o=info['origin_px'], ppm=info['ppm'], doors=doors,
                      box=info['box'], alert=alert, note=NOTE.get(rid, ''), deck=info.get('deck', 'up'), depth=.579 * (x0 + x1) / 2 + .579 * (y0 + y1) / 2,   # far-ness for draw order (heading 0 camera from aft-port)
                      beacons=[[round(v, 1) for v in b] for b in info.get('beacons', [])], eng=eng))
    print('room', rid, info['w'], info['h'], len(doors))
decks = []
for (dk, name, label) in DECKS:
    dd = os.path.join(src, name)
    if os.path.isfile(dd + '/%s_painted.png' % name):
        di = json.load(open(dd + '/info.json'))
        Image.open(dd + '/%s_painted.png' % name).convert('RGBA').save(dst + '/img/%s.webp' % name, quality=84, method=5)
        pa = dd + '/alert/%s_alert_painted.png' % name
        if os.path.exists(pa): Image.open(pa).convert('RGBA').save(dst + '/img/%s_alert.webp' % name, quality=78, method=5)
        pe = dd + '/eng/%s_eng_painted.png' % name
        if os.path.exists(pe): Image.open(pe).convert('RGBA').save(dst + '/img/%s_eng.webp' % name, quality=78, method=5)
        decks.append(dict(id=dk, name=name, label=label, w=di['w'], h=di['h'], o=di['origin_px'], ppm=di['ppm'], R=di['R'], rooms=di['rooms'],
                          alert=os.path.exists(pa), eng=os.path.exists(pe)))
    else:
        decks.append(dict(id=dk, name=name, label=label, w=0, h=0, rooms=[]))
data = json.dumps(dict(rooms=rooms, decks=decks))
html = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'rooms_page.html')).read().replace('__DATA__', data)
dec = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'decisions.html')
html = html.replace('__DEC__', open(dec).read() if os.path.exists(dec) else '')
open(dst + '/index.html', 'w').write(html)
print('page', len(rooms), 'rooms')

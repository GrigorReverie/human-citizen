# Brask interior layout v3 (round-14 hull). Metres, ship frame: x stern -> nose, y port(-) -> starboard(+), z up (pre-lift).
F1, F2 = 2.4, 5.4

# kind: done (approved piece, reused) | todo (to design, red) | corr (circulation) | svc (service space, crawl or crouch)
# page: which room page the space belongs to
def R(id, deck, n, x0, x1, y0, y1, kind, sec, page, d, **k):
    return dict(id=id, deck=deck, n=n, x0=x0, x1=x1, y0=y0, y1=y1, kind=kind, sec=sec, page=page, d=d, **k)

ROOMS = [
 # ---------------- upper deck (floor 5.4 m)
 R('fd', 'up', 'Flight deck', 19, 28.3, -4.7, 4.7, 'done', 'F10', 'fd', "Two pilot seats at the windows, the captain's chair on a low dais behind them, systems desk, crew board. Safe haven: it seals, and it has its own emergency power in the avionics bay below."),
 R('lobby', 'up', 'Lift lobby', 14, 19, -5.6, 5.6, 'todo', 'F5', 'lobby', lab=[16.5,3.0], d="Top stop of the lift, suit lockers for the roof airlock, ladder up to the airlock. The door forward is the flight deck, the door aft is the captain's day cabin."),
 R('cap', 'up', "Captain's quarters", 9, 14, -2.3, 5.9, 'todo', 'F9', 'cap', "A real suite, 5 x 8 m: day cabin (desk, table for four, chart wall), sleeping cabin with the respawn bed and a porthole, private head. Ten steps from the captain's chair."),
 R('crew', 'up', 'Crew quarters', 1.2, 9, -2.3, 6.3, 'todo', 'F8', 'crew', "Three 2-bunk cabins on the hull with a porthole each (6 bunks, hot-bunked by watch), opening onto a shared commons with a table and lockers."),
 R('med', 'up', 'Med bay', -2, 1.2, -2.3, 6.4, 'done', 'F8', 'med', "Approved room, moved 2.8 m aft so its hatch meets the galley hatch. Treatment bed under the porthole, med stores, stretcher."),
 R('galley', 'up', 'Galley + mess', -12, -2, -2.3, 6.4, 'done', 'F7', 'galley', "Approved room, unchanged. Table for 8, galley units, fold-down mess, crew board. Muster point: everyone counts in at the crew board."),
 R('corrU', 'up', 'Upper corridor', -12, 14, -3.5, -2.3, 'corr', '', 'corr', "1.2 m wide, on the near side so the captain is never hidden. Pressure doors split it into four sections."),
 R('survey', 'up', 'Survey bay', -12, 1.2, -8.3, -3.5, 'todo', 'F7', 'survey', "The port side bay behind the big outer door: scanner station, drone rack, sample bench. The door opens to launch drones and doubles as an emergency way out."),
 R('wash', 'up', 'Washroom', 1.2, 5, -6.6, -3.5, 'todo', 'F8', 'crew', "Two heads, two showers, sinks. Across the corridor from the crew quarters."),
 R('trunkU', 'up', 'Ladder trunk', 5, 6.4, -6.4, -3.5, 'corr', '', 'corr', "Mid-ship ladder through every level: service void, main deck, upper deck, roof crawlway. Hatch at each level."),
 R('arms', 'up', 'Armoury', 6.4, 10.4, -6.3, -3.5, 'todo', 'F9', 'arms', "Locked room for weapons and field gear: weapon rack, gear lockers, a charging bench. Between the captain's quarters and the lift, so the away team kits up on the way out."),
 R('alcove', 'up', 'Locker alcove', 10.4, 14, -5.9, -3.5, 'corr', 'F9', 'corr', "Open to the corridor: eight personal lockers, an emergency locker, a fire station."),
 R('fwdgal', 'up', 'Forward gallery', -13.2, -12, -6.8, 6.8, 'corr', 'F1', 'hold', "Joins both catwalks along the galley bulkhead. Stairs down to the hold floor."),
 R('cwP', 'up', 'Catwalk port', -23, -13.2, -6.8, -4.4, 'corr', 'F1', 'hold', "Grated catwalk over the hold."),
 R('cwS', 'up', 'Catwalk starboard', -23, -13.2, 4.4, 6.8, 'corr', 'F1', 'hold', "Grated catwalk over the hold. Hatch at its forward end into the starboard service gallery."),
 R('bridge', 'up', 'Stern bridge', -23, -21.6, -4.4, 4.4, 'corr', 'F1', 'hold', "Joins the catwalks at the stern. Ladder up to the roof machinery flat."),
 R('gal', 'up', 'Starboard service gallery', -12.9, 1.0, 6.9, 8.3, 'svc', 'F11', 'svc', "Inside the starboard blister, 1.4 m wide: cooler 1, water tanks, fire bottles. The outer bay door opens for swaps."),
 # ---------------- main deck (floor 2.4 m)
 R('ramp', 'main', 'Ramp', -26.8, -23.4, -3.2, 3.2, 'done', 'F1', 'hold', "Rear ramp, 6.4 m wide. The rover and large parts leave here."),
 R('hold', 'main', 'Cargo hold', -23.4, -4.5, -6.6, 6.6, 'done', 'F1', 'hold', "19 m long, 11 m of flat floor, 13 m wide at shoulder height. Double height aft of the forward gallery, 2.7 m high under the galley. Starts empty: cargo and the rover are separate. Can be pumped down and used as a big airlock."),
 R('fuelP', 'main', 'Fuel bay port', -14.6, -7.4, -8.4, -6.9, 'svc', 'F11', 'svc', "Low blister, crawl hatch from the hold: fuel tank."),
 R('fuelS', 'main', 'Fuel bay starboard', -14.6, -7.4, 6.9, 8.4, 'svc', 'F11', 'svc', "Low blister, crawl hatch from the hold: fuel tank and the quantum drive."),
 R('corrM', 'main', 'Main corridor', -4.5, 14.2, -3.6, -2.4, 'corr', '', 'corr', "Same line as the upper corridor. Floor plates lift for the service void."),
 R('store', 'main', 'General stores', -4.5, 5, -6.6, -3.6, 'todo', 'F4', 'shop', "The ship's general storage, one long room between the hull frames: bins for mined, gathered and recycled materials aft, racks of parts and supplies forward. A loading door from the hold, a door across the corridor from the workshop. It runs down and gets restocked in port, or refilled from what you bring back."),
 R('trunkM', 'main', 'Ladder trunk', 5, 6.4, -6.3, -3.6, 'corr', '', 'corr', "Mid-ship ladder, main deck stop."),
 R('power', 'main', 'Power room', -4.5, 0.5, -2.0, 6.6, 'todo', 'F2', 'power', "Power plant, main switchboard, batteries. A 2.6 m hatch aft opens into the hold: the way out for the power plant on the ceiling hoist."),
 R('shop', 'main', 'Workshop + fabricator', 0.5, 6.0, -2.0, 6.4, 'todo', 'F4', 'shop', "One room for making and mending. The fabricator builds parts from hoppers of basic material, the recycler turns scrap, broken parts and raw finds back into feedstock, and the bench and tool wall are for fixing and finishing by hand. Its door faces the general stores across the corridor."),
 R('grow', 'main', 'Grow room', 6.0, 10.3, -2.0, 6.2, 'todo', 'F3', 'grow', "A small garden under grow lamps: racks along the hull, an island bed, seedling shelves. Fresh food that stretches the supplies, and plants that help the scrubbers next door. Someone has to tend it."),
 R('life', 'main', 'Life support', 10.3, 14.2, -2.0, 5.8, 'todo', 'F3', 'life', "Scrubbers, oxygen, water recycler, air handler. Shares its fire section and its water with the grow room next door, away from the power plant."),
 R('prep', 'main', 'Prep room', 14.2, 20.4, -5.6, 5.6, 'todo', 'F5', 'prep', lab=[16.5,3.0], d="Bottom stop of the lift from the ground. Suit lockers, expedition gear racks, boot wash. Dust stops here."),
 R('av', 'main', 'Avionics bay', 20.4, 24.4, -3.6, 3.6, 'todo', 'F6', 'av', "Under the flight deck, floor raised to 3.0 m: computer racks, flight computer, emergency batteries that keep the flight deck alive."),
 R('nose', 'main', 'Nose crawlspace', 24.4, 27.3, -1.6, 1.6, 'svc', 'F6', 'av', "Crawl only. Nose sensors, swapped through the chin panels outside."),
 # ---------------- roof level (floor 8.6 m)
 R('dflat', 'roof', 'Roof machinery flat', -23, -8, -4.3, 4.3, 'svc', 'F11', 'svc', "Over the hold, standing height (2.3 m): both shield generators, cooler 2 under the roof vents, coolant header tank."),
 R('dcrawl', 'roof', 'Roof crawlway', -8, 14.4, -1.2, 1.2, 'svc', 'F11', 'svc', "1.3 m high crawlway along the spine from the machinery flat to the airlock: cable and coolant trunk, antenna gear. A third way along the ship."),
 R('lock', 'roof', 'Roof airlock', 14.4, 18.9, -1.9, 1.9, 'todo', 'F5', 'lobby', "Top of the lift under the docking collar. The only proper spacewalk door."),
 # ---------------- service void (0.5 m, under the main deck)
 R('uf', 'under', 'Service void', -23, 20.4, -5.4, 5.4, 'svc', 'F11', 'svc', "0.5 m crawl space under the main deck: the main trunk of every run, ramp hydraulics, lift drive. Reached by lifting floor plates."),
]

# furniture: room -> [x0,y0,x1,y1,label,k]  k: 'k' kit part exists, 'n' new (to design)
FURN = {
 'galley': [[-11.6,5.5,-8.4,6.4,'Galley units','k'],[-7.3,5.4,-4.7,6.4,'Fold-down mess','k'],[-8.3,1.4,-5.7,2.4,'Table for 8','k'],[-12,0.2,-11.4,3.2,'Stores + water','k'],[-2.8,5.2,-2.1,6.3,'Locker','k'],[-2.4,2.6,-2.05,4.4,'Crew board','k']],
 'med': [[-1.5,5.3,0.7,6.3,'Med bed','k'],[0.7,1.6,1.15,3.2,'Med stores','k'],[-1.95,1.7,-1.55,3.9,'Stretcher','k'],[0.7,3.5,1.15,4.3,'Sink','k']],
 'fd': [[25.0,0.4,25.8,1.3,'Pilot','k'],[25.0,-1.3,25.8,-0.4,'Pilot','k'],[26.2,-2.2,26.8,2.2,'Dash','k'],[21.9,-0.55,22.9,0.55,'Captain','k'],[20.0,2.2,21.6,3.3,'Systems desk','k'],[19.2,-3.7,19.7,-1.6,'Lockers','k']],
 'crew': [[1.5,5.3,3.5,6.2,'Bunks x2','k'],[4.1,5.3,6.1,6.2,'Bunks x2','k'],[6.7,5.3,8.7,6.1,'Bunks x2','k'],[1.3,2.8,1.8,4.4,'Lockers','k'],[3.9,2.8,4.4,4.4,'Lockers','k'],[6.5,2.8,7.0,4.4,'Lockers','k'],
          [4.0,-0.7,6.2,0.3,'Table','k'],[3.4,-2.2,5.6,-1.6,'Bench seats','n'],[8.4,-2.1,8.9,0.2,'Screen wall','n']],
 'cap': [[9.6,-1.7,11.4,-0.8,'Desk','n'],[11.4,-0.1,13.2,1.2,'Table + chart','n'],[13.4,-2.1,13.9,-1.0,'Safe','k'],[9.3,4.3,11.4,5.8,'Bed (respawn)','n'],[9.1,2.2,9.6,3.8,'Wardrobe','k'],[12.5,3.8,13.9,5.8,'Head + shower','n']],
 'lobby': [[15.4,-1.1,17.6,1.1,'Lift','n'],[14.2,2.2,14.7,5.0,'Suit lockers x4','k'],[15.6,3.8,17.6,4.4,'Bench','n'],[17.7,-0.4,18.0,0.4,'Ladder','n'],[14.2,-5.2,14.7,-3.8,'Rescue suits','k']],
 'survey': [[-11.6,-8.0,-9.6,-7.0,'Scanner station','k'],[-8.6,-8.1,-4.6,-7.3,'Drone rack','n'],[-4.0,-8.0,-1.4,-7.1,'Sample bench','k'],[0.5,-7.4,1.1,-4.4,'Sample lockers','k'],[-7.2,-5.6,-5.6,-4.4,'Drone on cradle','k']],
 'wash': [[1.5,-6.4,3.1,-5.4,'Heads x2','n'],[3.3,-6.4,4.9,-5.4,'Showers x2','n'],[1.4,-4.2,2.6,-3.7,'Sinks','n']],
 'arms': [[6.7,-6.0,9.1,-5.3,'Weapon rack','n'],[9.5,-6.0,10.2,-4.3,'Gear lockers','k'],[6.6,-4.5,7.7,-3.9,'Charging bench','k']],
 'alcove': [[10.7,-5.6,13.8,-5.0,'Personal lockers x8','k']],
 'trunkU': [[5.3,-4.7,6.1,-3.9,'Ladder','n'],[5.2,-6.2,6.2,-5.2,'Linen','k']],
 'trunkM': [[5.3,-4.7,6.1,-3.9,'Ladder','n']],
 'hold': [[-16.8,-4.4,-13.2,-3.4,'Stairs up','n'],[-22.6,5.9,-21.8,6.4,'Ladder','k']],
 'power': [[-3.0,1.2,-0.6,3.6,'Power plant','k'],[0.0,-1.7,0.4,0.3,'Switchboard','k'],[-4.2,5.4,-1.8,6.4,'Batteries','k'],[-4.2,-1.8,-2.8,-1.1,'Console','n']],
 'shop': [[2.0,2.8,4.4,5.0,'Fabricator','n'],[0.8,5.4,2.8,6.2,'Material hoppers','n'],[3.1,5.4,4.9,6.2,'Recycler','n'],[0.7,-1.7,1.7,-1.0,'Fab console','n'],[5.1,2.0,5.8,4.6,'Workbench','k'],[5.7,-1.7,5.95,-0.1,'Tool wall','k'],[4.0,-1.7,5.5,-0.6,'Sled bay','k'],[0.7,2.2,1.7,3.6,'Spare on cradle','k']],
 'grow': [[6.5,5.0,9.8,5.9,'Grow racks','n'],[7.0,2.2,9.2,3.3,'Island grow bed','n'],[9.7,1.9,10.2,4.3,'Seedling shelves','n'],[6.2,-1.7,7.4,-0.9,'Nutrient tanks','k'],[8.9,-1.7,10.1,-1.0,'Potting bench','k']],
 'life': [[10.8,4.8,13.6,5.6,'Scrubbers x3','n'],[13.2,2.0,14.0,4.0,'Oxygen','k'],[11.2,2.2,12.6,3.4,'Water recycler','n'],[12.4,-1.7,13.8,-0.9,'Air handler','n']],
 'store': [[-3.4,-6.3,0.6,-5.3,'Material bins','n'],[1.0,-6.3,4.6,-5.3,'Parts + supplies racks','n']],
 'prep': [[15.4,-1.1,17.6,1.1,'Lift','n'],[14.4,1.8,14.9,4.8,'Suit lockers x6','k'],[17.6,-4.4,19.6,-3.8,'Gear racks','n'],[14.5,-5.0,15.6,-4.2,'Boot wash','n'],[15.6,3.9,17.6,4.5,'Bench','n']],
 'av': [[21.0,2.6,23.8,3.3,'Computer racks','n'],[23.2,-3.2,24.0,-2.6,'Flight computer','n'],[20.8,-3.3,22.2,-2.7,'Emergency batteries','k'],[22.0,-0.4,23.0,0.4,'Sensor desk','k']],
 'lock': [[15.4,-1.1,17.6,1.1,'Lift top','n'],[18.0,-1.5,18.6,-0.3,'Suits x2','k']],
}
# inner partitions: room -> [x0,y0,x1,y1]
WALLS = {
 'crew': [[1.2,2.6,2.0,2.6],[2.9,2.6,4.6,2.6],[5.5,2.6,7.2,2.6],[8.1,2.6,9,2.6],[3.8,2.6,3.8,6.3],[6.4,2.6,6.4,6.3]],
 'cap': [[9,2.0,10.4,2.0],[11.4,2.0,14,2.0],[12.3,3.6,14,3.6],[12.3,3.6,12.3,4.3],[12.3,5.2,12.3,5.9]],
}
# doors: deck, x, y, axis ('x' = in a wall across the ship at x, 'y' = in a wall along the ship at y), width, type
# type: d door | p pressure door | h escape hatch (normally shut) | c crawl hatch | w wide hatch
DOORS = [
 ['up',-12,-2.9,'x',1.1,'p'],['up',-3.3,-2.3,'y',1.1,'d'],['up',-2,0.95,'x',0.9,'h'],['up',-0.4,-2.3,'y',1.1,'d'],['up',1.2,0.95,'x',0.9,'h'],
 ['up',1.2,-2.9,'x',1.1,'p'],['up',2.4,-2.3,'y',1.1,'d'],['up',7.6,-2.3,'y',1.1,'d'],['up',9,0.95,'x',0.9,'h'],['up',9,-2.9,'x',1.1,'p'],
 ['up',10.2,-2.3,'y',1.1,'d'],['up',14,0.95,'x',1.0,'d'],['up',14,-2.9,'x',1.1,'p'],['up',19,0,'x',1.1,'p'],
 ['up',-9,-3.5,'y',1.4,'d'],['up',-1.5,-3.5,'y',1.4,'d'],['up',3.2,-3.5,'y',0.9,'d'],['up',8.4,-3.5,'y',0.9,'d'],['up',-12.5,6.85,'y',0.9,'c'],
 ['main',-23.4,0,'x',6.4,'w'],['main',-4.5,-3.0,'x',1.1,'p'],['main',-4.5,2.2,'x',2.6,'w'],['main',-1.6,-2.0,'y',1.4,'d'],['main',3.0,-2.0,'y',1.4,'d'],
 ['main',8.2,-2.0,'y',1.1,'d'],['main',11.6,-2.0,'y',1.1,'d'],['main',0.5,-3.0,'x',1.1,'p'],['main',10.3,-3.0,'x',1.1,'p'],['main',14.2,-3.0,'x',1.1,'p'],
 ['main',0.5,1.0,'x',0.9,'h'],['main',6.0,1.0,'x',0.9,'h'],['main',10.3,1.0,'x',0.9,'h'],['main',14.2,1.0,'x',0.9,'h'],
 ['main',-4.5,-4.5,'x',1.2,'p'],['main',3.0,-3.6,'y',1.4,'d'],['main',20.4,0,'x',1.1,'p'],['main',24.4,0,'x',0.9,'c'],
 ['main',-11,-6.75,'y',0.9,'c'],['main',-11,6.75,'y',0.9,'c'],
 ['roof',-8,0,'x',0.9,'c'],['roof',14.4,0,'x',0.9,'c'],
]
# ways between levels
VERT = [
 dict(n='Lift', x=16.5, y=0, decks=['main','up','roof'], d='Ground, main deck, upper deck, roof airlock. Rungs inside the shaft for power loss and zero g.'),
 dict(n='Ladder trunk', x=5.7, y=-4.3, decks=['under','main','up','roof'], d='Mid-ship ladder, hatch at every level.'),
 dict(n='Flight deck floor hatch', x=21.2, y=-1.6, decks=['main','up'], d='Ladder between the flight deck and the avionics bay: the second way off the flight deck.'),
 dict(n='Hold stairs', x=-15, y=-3.9, decks=['main','up'], d='Ship stairs from the hold floor to the forward gallery.'),
 dict(n='Stern ladder', x=-22.2, y=5.6, decks=['main','up'], d='Hold floor to the starboard catwalk.'),
 dict(n='Roof ladder', x=-22.3, y=2.6, decks=['up','roof'], d='Stern bridge up to the roof machinery flat.'),
]
# exits: deck, x, y, name, when, note
EXITS = [
 ['main',-25.2,0,'Rear ramp','ground + space','Main way out on the ground. In space the hold pumps down and works as a big airlock.'],
 ['main',16.5,0,'Belly lift','ground','Lift car lowers to the ground. Rungs in the shaft if power is out.'],
 ['roof',16.5,0,'Roof airlock','space + ground','Docking collar and spacewalk door. On the ground: roof hatch and a rope ladder.'],
 ['up',-5.5,-8.3,'Port bay door','emergency','Survey bay outer door. On the ground: descent line, 5 m down. In space: suits on, bay pumped down.'],
 ['up',-6,8.3,'Starboard bay door','last resort','Service gallery outer door, crawl. Ground only.'],
]
# emergency lockers: deck, x, y, where
EL = [
 ['up',19.5,-3.9,'Flight deck, aft wall'],['up',14.4,-4.6,'Lift lobby, by the corridor door'],['up',12.2,-3.9,'Locker alcove'],['up',1.6,-2.0,'Crew commons, by the door'],
 ['up',-1.2,-3.8,'Corridor at the med bay door'],['up',-11.5,-3.8,'Corridor at the hold door'],['up',-22.3,-3.6,'Stern bridge'],['up',-2.5,-1.9,'Mess, by the door'],
 ['main',-22.8,-5.9,'Hold, by the ramp'],['main',-5.1,-5.6,'Hold, by the corridor door'],['main',4.5,-3.45,'Corridor at the ladder trunk'],['main',13.7,-3.45,'Corridor at the prep room door'],
 ['main',19.8,3.4,'Prep room'],['main',20.8,3.2,'Avionics bay'],['roof',15.0,1.4,'Airlock'],
]
# fire stations: deck, x, y
FS = [
 ['up',-2.3,3.8],['up',0.9,-1.6],['up',19.6,3.6],['up',14.4,3.0],['up',9.3,-1.9],['up',8.7,-1.9],['up',-6,-3.7],['up',6.0,-2.5],['up',-12.6,0],['up',-21.8,0],
 ['main',-20,-6.3],['main',-5.0,6.2],['main',-4.2,-0.5],['main',0.9,-0.6],['main',6.4,0.2],['main',10.6,-1.6],['main',14.6,-3.6],['main',20.8,-2.2],['main',-0.3,-3.45],['main',9.9,-2.55],['main',4.7,-3.9],
]
# escape routes: deck -> polylines
ROUTES = {
 'up': [[[18.6,0],[17.8,0]],[[13.6,-2.9],[-12.6,-2.9],[-12.6,-3.9],[-14,-3.9]],[[13.4,0.95],[-3,0.95],[-3.3,-1.9]],[[5.7,-2.9],[5.7,-4.0]],[[14.4,-2.9],[15.2,-1.6]],[[-5.5,-4.2],[-5.5,-7.8]]],
 'main': [[[13.8,-3.0],[-4.2,-3.0],[-9,-3.0],[-22.6,0],[-25.6,0]],[[13.8,1.0],[-3.6,1.0],[-4.2,2.2],[-9,1.5]],[[14.6,-3.0],[15.3,-1.5]],[[3.0,-4.4],[3.0,-3.2]],[[5.7,-3.0],[5.7,-4.0]],[[20.0,0],[17.8,0]]],
 'roof': [[[-21.5,0],[14.0,0],[15.2,0]]],
}
# components: name, size, deck, x, y, w, d, room, route (how it leaves the ship)
C = lambda n,s,deck,x,y,w,d,room,out: dict(n=n,s=s,deck=deck,x=x,y=y,w=w,d=d,room=room,out=out)
COMP = [
 C('Power plant','L','main',-1.8,2.4,2.4,2.4,'power','Ceiling hoist through the wide hatch, across the hold, down the ramp.'),
 C('Switchboard','S','main',0.2,-0.7,0.4,2.0,'power','By hand.'),
 C('Batteries','S','main',-3.0,5.9,2.4,0.9,'power','By hand, one cell at a time.'),
 C('Fabricator','M','main',3.2,3.9,2.4,2.2,'shop','In two modules, on a sled along the corridor to the hold.'),
 C('Recycler','M','main',4.0,5.8,1.8,0.8,'shop','Sled along the corridor to the hold.'),
 C('Nutrient pump','S','main',6.8,-1.3,1.2,0.8,'grow','By hand.'),
 C('Material feed','S','main',0.9,-3.95,1.2,0.5,'store','By hand. The feed line runs under the corridor floor from the bins to the hoppers.'),
 C('Scrubbers x3','S','main',12.2,5.2,2.8,0.8,'life','By hand.'),
 C('Oxygen tanks','S','main',13.6,3.0,0.8,2.0,'life','By hand.'),
 C('Water recycler','M','main',11.9,2.8,1.4,1.2,'life','Sled along the corridor to the hold.'),
 C('Air handler','S','main',13.1,-1.3,1.4,0.8,'life','By hand.'),
 C('Emergency batteries','S','main',21.5,-3.0,1.4,0.6,'av','By hand.'),
 C('Flight computer','S','main',23.6,-2.9,0.8,0.6,'av','By hand.'),
 C('Computer racks','S','main',22.4,2.95,2.8,0.7,'av','By hand.'),
 C('Nose sensors','M','main',26.2,0,0.9,1.2,'nose','Chin panels, from outside.'),
 C('Fuel tank port','L','main',-11,-7.65,5.4,1.2,'fuelP','Outer hatch, from outside.'),
 C('Fuel tank starboard','L','main',-12,7.65,4.0,1.2,'fuelS','Outer hatch, from outside.'),
 C('Quantum drive','M','main',-8.6,7.65,1.6,1.2,'fuelS','Outer hatch, from outside.'),
 C('Cooler 1','M','up',-10.6,7.6,1.8,1.0,'gal','Starboard bay door, from outside.'),
 C('Water tanks','M','up',-6.2,7.6,3.6,1.0,'gal','Starboard bay door.'),
 C('Fire bottles','S','up',-1.5,7.6,2.0,1.0,'gal','By hand.'),
 C('Survey scanner','M','up',-10.6,-7.5,2.0,1.0,'survey','Port bay door.'),
 C('Shield generator A','M','roof',-18.2,2.4,1.6,1.6,'dflat','Roof panel, from outside.'),
 C('Shield generator B','M','roof',-18.2,-2.4,1.6,1.6,'dflat','Roof panel, from outside.'),
 C('Cooler 2','M','roof',-11.2,0,1.8,2.0,'dflat','Roof vents, from outside.'),
 C('Coolant header','S','roof',-14.4,0,1.4,1.2,'dflat','By hand.'),
 C('Antenna gear','S','roof',10,0,1.2,0.9,'dcrawl','By hand, crawl.'),
 C('Ramp hydraulics','M','under',-21.4,0,2.4,1.4,'uf','Hold floor plates lift out.'),
 C('Lift drive','M','under',16.5,2.2,1.2,0.8,'uf','Prep room floor plate.'),
 C('Hydraulic pump A','S','under',-2,0,1.0,0.8,'uf','Corridor floor plate.'),
 C('Hydraulic pump B','S','under',9,0,1.0,0.8,'uf','Corridor floor plate.'),
]
SYS = {'Power':'#f2b544','Coolant':'#6fd3ee','Fuel':'#ff6b5b','Hydraulics':'#7fd99a','Air':'#f4f4ee','Data':'#b9a2ff','Water':'#5aa0ff'}
# maintenance panels (open to fix small faults): deck, x, y, system, room
PANELS = [
 ['up',-10.5,-2.45,'Water','corrU'],['up',-7,-2.45,'Power','corrU'],['up',-4.6,-2.45,'Air','corrU'],['up',0.4,-2.45,'Data','corrU'],['up',3.6,-2.45,'Air','corrU'],['up',5.6,-2.45,'Power','corrU'],
 ['up',8.6,-2.45,'Water','corrU'],['up',11.4,-2.45,'Data','corrU'],['up',13.2,-2.45,'Power','corrU'],
 ['up',-9.2,6.25,'Water','galley'],['up',-3.6,6.25,'Power','galley'],['up',0.9,6.25,'Air','med'],['up',5.1,2.45,'Power','crew'],['up',8.85,4.6,'Air','crew'],['up',13.85,0.2,'Data','cap'],['up',11.8,5.75,'Water','cap'],
 ['up',18.8,-3.2,'Hydraulics','lobby'],['up',18.8,3.2,'Power','lobby'],['up',20.2,3.9,'Data','fd'],['up',20.2,-3.9,'Power','fd'],['up',23.6,3.3,'Air','fd'],
 ['up',-6,-8.1,'Data','survey'],['up',-11.8,-5.5,'Power','survey'],['up',3,-6.45,'Water','wash'],['up',9.3,-6.15,'Power','arms'],['up',-17,6.65,'Coolant','cwS'],['up',-17,-6.65,'Fuel','cwP'],['up',-3,8.15,'Coolant','gal'],
 ['main',-3.5,-2.25,'Power','corrM'],['main',-0.4,-2.25,'Coolant','corrM'],['main',1.4,-2.25,'Air','corrM'],['main',5.2,-2.25,'Water','corrM'],['main',7.0,-2.25,'Hydraulics','corrM'],['main',10.8,-2.25,'Power','corrM'],['main',12.6,-2.25,'Data','corrM'],
 ['main',-20,6.45,'Hydraulics','hold'],['main',-15.5,-6.45,'Fuel','hold'],['main',-15.5,6.45,'Fuel','hold'],['main',-8,6.45,'Power','hold'],['main',-8,-6.45,'Air','hold'],['main',-23.2,-5.0,'Hydraulics','hold'],
 ['main',0.2,6.45,'Coolant','power'],['main',-4.3,0.4,'Power','power'],['main',5.85,5.4,'Power','shop'],['main',0.65,4.4,'Data','shop'],['main',4.0,-3.75,'Data','store'],['main',-1.4,-6.45,'Power','store'],
 ['main',12.0,5.65,'Air','life'],['main',10.45,3.0,'Water','life'],['main',5.3,6.25,'Hydraulics','shop'],['main',8.0,6.05,'Water','grow'],['main',6.15,3.6,'Power','grow'],
 ['main',17,4.9,'Hydraulics','prep'],['main',14.4,5.1,'Air','prep'],['main',22.6,-3.45,'Data','av'],['main',24.25,1.6,'Power','av'],
 ['roof',-20,4.15,'Coolant','dflat'],['roof',-13,-4.15,'Power','dflat'],['roof',-2,1.05,'Data','dcrawl'],['roof',6,-1.05,'Coolant','dcrawl'],
 ['under',-12,0,'Power','uf'],['under',-6,2,'Fuel','uf'],['under',2,-2,'Hydraulics','uf'],['under',12,0,'Data','uf'],
]
# floor plates over the service void (main deck)
PLATES = [[-21,0],[-14,0],[-2,-3.0],[2.5,-3.0],[9,-3.0],[16.5,2.2]]
# stations: who works where
CREW = {'CAP':'Captain (you)','PIL':'Pilot','ENG':'Engineer','LDM':'Loadmaster','MED':'Medic','SRV':'Surveyor','DRV':'Driver-mechanic','FLD':'Field specialist'}
ST = [['PIL',25.4,0.85,'up'],['PIL',25.4,-0.85,'up'],['CAP',22.4,0,'up'],['MED',-0.4,2.6,'up'],['SRV',-10.6,-6.4,'up'],['ENG',-3.5,-0.6,'main'],['LDM',-7,-3,'main'],['DRV',-16,0.5,'main'],['FLD',18.6,-1.8,'main']]
FIRE = {'F1':'Hold, ramp, catwalks','F2':'Power room','F3':'Life support + grow room','F4':'Workshop + fabricator, general stores','F5':'Lift trunk: prep room, lobby, airlock','F6':'Avionics + nose','F7':'Galley + survey bay','F8':'Med bay + crew quarters','F9':"Captain's quarters + armoury",'F10':'Flight deck (safe haven)','F11':'Unmanned service spaces (auto suppression)'}
# long section boxes: name, x0, x1, z0, z1, kind
SECT = [
 ['Ramp',-26.8,-23.4,0.4,2.4,'done'],['Cargo hold',-23.4,-13.2,2.4,8.4,'done'],['Hold (low)',-13.2,-4.5,2.4,5.1,'done'],['Power room',-4.5,0.5,2.4,5.1,'todo'],['Workshop + fab',0.5,6.0,2.4,5.1,'todo'],
 ['Grow room',6.0,10.3,2.4,5.1,'todo'],['Life support',10.3,14.2,2.4,5.1,'todo'],['Prep room',14.2,20.4,2.4,5.1,'todo'],['Avionics',20.4,24.4,3.0,5.1,'todo'],['Nose',24.4,27.3,3.4,5.0,'svc'],
 ['Galley + mess',-12,-2,5.4,8.4,'done'],['Med',-2,1.2,5.4,8.4,'done'],['Crew quarters',1.2,9,5.4,8.4,'todo'],["Captain",9,14,5.4,8.4,'todo'],['Lobby',14,19,5.4,8.4,'todo'],['Flight deck',19,28.2,5.4,7.9,'done'],
 ['Roof machinery flat',-23,-8,8.6,10.9,'svc'],['Roof crawlway',-8,14.4,8.6,9.9,'svc'],['Airlock',14.4,18.9,9.0,10.9,'todo'],['Service void',-23,20.4,1.9,2.4,'svc'],
]
# room pages (one artifact each), in work order
PAGES = [
 dict(id='cap', n="Captain's quarters", status='todo'), dict(id='crew', n='Crew quarters', status='todo'), dict(id='lobby', n='Lift lobby + airlock', status='todo'), dict(id='arms', n='Armoury', status='todo'),
 dict(id='survey', n='Survey bay', status='todo'), dict(id='power', n='Power room', status='todo'), dict(id='life', n='Life support', status='todo'),
 dict(id='shop', n='Workshop, fabricator + general stores', status='todo'), dict(id='grow', n='Grow room', status='todo'), dict(id='prep', n='Prep room', status='todo'), dict(id='av', n='Avionics bay', status='todo'),
 dict(id='corr', n='Corridors + ladders', status='todo'), dict(id='svc', n='Service spaces', status='todo'),
 dict(id='galley', n='Galley + mess', status='done'), dict(id='med', n='Med bay', status='done'), dict(id='fd', n='Flight deck', status='done'), dict(id='hold', n='Cargo hold + ramp', status='done'),
]
# per page: what we already have (kit parts, approved pieces) and what needs designing
HAVE = {
 'cap': ['Locker (wardrobe, safe)','Ship wall lining, hatch, porthole, room panel, fire station','Wall lamp'],
 'crew': ['Bunk (x6)','Locker','Mess table','Ship wall lining, hatch, porthole, room panel, fire station'],
 'lobby': ['Suit locker','Helmet hook','Hatch','Room panel, fire station'],
 'arms': ['Locker (gear lockers)','Workbench (charging bench)','Tool wall','Room panel'],
 'survey': ['Scanner','Cradle','Workbench (Brask version)','Tool wall','Locker'],
 'power': ['Power plant','Fuse wall (switchboard)','Fuel cell (batteries)','Cradle + hoist'],
 'life': ['Tanks (oxygen)','Wall plate (access panel)'],
 'shop': ['Workbench + tool wall (Brask versions)','Spare cooler','Toolbox','Cradle, sled','Tanks (feedstock)','Ship wall lining, hatch, room panel, fire station'],
 'grow': ['Tanks (nutrient tanks)','Workbench (potting bench)','Wall lamp','Ship wall lining, hatch, room panel, fire station'],
 'prep': ['Suit locker (x6)','Helmet hook','Rope, straps'],
 'av': ['Fuel cell (batteries)','Scanner (sensor desk)'],
 'corr': ['Rib, wall plate, grating, cable tray','Hatch','Fire station, room panel','Locker'],
 'svc': ['Spare cooler (as cooler)','Tanks','Cradle'],
 'galley': ['Whole room approved (round 3b)'], 'med': ['Whole room built'], 'fd': ['Look-test flight deck, refit to the round-14 nose'], 'hold': ['Look-test hold','Catwalk','Hoist'],
}
NEED = {
 'cap': ["Captain's bed",'Desk','Table with chart','Head + shower unit'],
 'crew': ['Cabin partitions with sliding doors','Bench seats','Screen wall','Heads, showers, sinks (washroom)'],
 'arms': ['Weapon rack','Locking door'],
 'lobby': ['Lift car + shaft gate','Shaft and airlock ladders','Bench','Airlock inner door'],
 'survey': ['Drone rack + drones','Outer door mechanism seen from inside'],
 'power': ['Engineer console','Wide hatch to the hold'],
 'life': ['Scrubber units','Water recycler','Air handler'],
 'shop': ['Fabricator','Recycler','Material hoppers','Material bins','Fab console','Parts + supplies racks','Loading door from the hold'],
 'grow': ['Grow racks with lamps','Island grow bed','Seedling shelves'],
 'prep': ['Lift car + ground gate','Gear racks','Boot wash','Bench'],
 'av': ['Computer racks','Flight computer'],
 'corr': ['Ladder trunk with level hatches','Pressure door','Emergency locker','Hold stairs'],
 'svc': ['Shield generator','Quantum drive','Fuel tank','Coolant header'],
 'galley': [], 'med': ['Small change: the stretcher shifts along the aft wall to clear the galley hatch'], 'fd': ['Flying-state version later'], 'hold': ['Hold stairs','Forward gallery'],
}

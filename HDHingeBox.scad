/*
	HD Project Box Builder
	copyright 2026 by steve walker
	released under the GNU GPL v3

	Builds a heavy duty, 3D-printable project box with a hinged lid
	(or screw-down lid), magnet closers, and a simple table-driven
	system for adding cutouts (connectors, displays, buttons, vents)
	and addons (standoffs, board cages, rims).

	This file is a library: it draws nothing by itself.  In your
	project's own .scad file:

		include <HDHingeBox/HDHingeBox.scad>

		width   = 120;          // override any setting below
		cutouts = [ ... ];
		addons  = [ ... ];

		hdbox();

	The include must come first.  OpenSCAD keeps the last value given
	to a variable, so your settings replace the defaults here, and the
	derived values (radius, slope, ...) are worked out from yours.  Only
	set the options, not the derived values or constants.

	One catch: a setting that replaces a default here is worked out
	where the default is, so it can't use a new variable of your own
	defined after the include.  Put such helper variables before the
	include.  cutouts, addons and userParts have no default, so they
	can use anything.

	See README.md for a full description and examples/ for sample boxes.
*/

include <lib/hdbox-utils.scad>

$fa = 1;
$fs = ($preview) ? 1 : 0.1;
$fn = 30;

// ===============================================================
// display / build options
// ===============================================================

inplace       = false;  // true = show assembled, false = laid out for printing
showtop       = true;
showBase      = true;
showBasePlate = false;
showButtons   = true;   // include the print-in-place button caps

// ===============================================================
// major options
// ===============================================================

hinges          = true;
magHoles        = true;   // magnet closers (false = screw-down lid)
screwHoles      = false;
supports        = false;  // full height corner supports
taperedSupports = true;   // tapered corner supports (less material)
lipHeight       = 0;      // rain tight lip/seal around top edges
rims            = true;   // stiffening rim around the open end of each half
basePlate       = false;  // put all base/bottom addons onto a 1mm drop-in plate

/* example: hinged box with angled top
	magHoles = true;
	hinges   = true;
	angle    = 10;
*/

/* example: flat box with screw-down top
	magHoles   = false;
	screwHoles = true;
	hinges     = false;
	angle      = 0;
*/

// ===============================================================
// box dimensions (inside, mm)
// ===============================================================

angle      = 0;    // lid slope in degrees (the lid takes all of it, the base stays flat)
width      = 90;
depth      = 45;
topHeight  = 15;
baseHeight = 27;
height     = topHeight + baseHeight;   // derived, don't set

iradius  = 5;    // inside corner radius (>= supportRadius, 4.2 for 6mm magnets)
chamfer  = 0.5;    // outside edge chamfer
ichamfer = 0.5;    // inside edge chamfer

ws              = 4.8;  // wall size
topThickness    = 2;
bottomThickness = 1.2;

// hinges
numHinges  = 2;
hingeBore  = 3;
hingeDia   = hingeBore*2.5;
hingeWidth = 25/3;   // screw length / 3  (M3x25 screw)

// magnets / corner supports
magDia        = 6;   // set to the magnets you plan on using
supportBore   = (magHoles) ? magDia : 2.8;
supportWS     = 1.6;
supportDia    = supportBore + supportWS*2;
supportRadius = supportDia/2;
supportShift  = 0;
supportCollar = 8;   // how far the tapered support collar comes down
magPocket     = 3.2; // magnet pocket depth

// derived values - don't edit
radius     = iradius + ichamfer + ws;
ir         = radius - ws - ichamfer;
or         = ir + ws;
totalDepth = depth + (radius-iradius)*2 + hingeDia/2;
hingeY     = depth/2 + ws + hingeDia/2;   // y of the hinge axis
slope      = tan(angle) * totalDepth;     // how far the lid's open edge drops from hinge to front

// how far below topHeight the lid's open edge is at y (0 at the hinge)
function lidDrop(y) = tan(angle) * (hingeY - y);

/*
	The base has a flat top, so a point at y on the base's rim meets the
	lid at a distance (hingeY-y)/cos(angle) along the lid's sloped edge.
	lidY() is that point in the lid, used to line up the magnets, and
	lidShrink is how far the lid's front wall moves in so the lid's edge
	ends where the base's does.
*/
function lidY(y) = hingeY - (hingeY - y) * cos(angle);
lidShrink  = (hingeY + depth/2 + ws) * (1 - cos(angle));

// y of a front/back magnet in the base (yside = -1 front, 1 back)
function supportY(yside,shift=0) = yside * (depth/2 + ws - or - shift + ir - supportRadius);

/*
	Test part: intersect the box with a width x depth x height block
	around the center so you can print a small test piece.
*/
testPart   = false;
testWidth  = (testPart) ? 80  : width*2;
testDepth  = (testPart) ? 60  : depth*2;
testHeight = (testPart) ? 999 : (topHeight+baseHeight)*2;

// button defaults
buttonAngle       = 25;   // smaller angle = less gap, harder to print in place
buttonSize        = 15;   // diameter at the large end
buttonSides       = 4;    // 4 = square, 30 = roundish
buttonSwitchWidth = 7;    // 6x6 micro switches + wiggle room
buttonSwitchHeight= 7;    // fits 6x6x5 micro switches
buttonOffset      = 3.0;  // how far the button sticks up
buttonEFoot       = 0.2;  // enlarge frame hole for elephant foot

// ===============================================================
// sanity checks
// ===============================================================

assert(!hinges || lipHeight == 0, "hinges and lips are not compatible");
assert(baseHeight > bottomThickness, "baseHeight must be > bottomThickness");
assert(topHeight >= topThickness, "topHeight must be >= topThickness");
assert(topHeight-slope > topThickness, str("angle too sharp for topHeight: the lid drops ",slope,"mm, so topHeight must be > ",slope+topThickness));
assert(!showBasePlate || basePlate, "can not show basePlate if basePlate is false");

if(supportRadius > ir)
	echo("WARNING: supportRadius is larger than the inside corner radius: increase iradius");

// ===============================================================
// constants
// ===============================================================

// enable flags for cutout/addon entries
disable = 0;
enable  = 1;
debug   = 2;   // show with % (preview only, not rendered)

/*
	Side flags

	The box is two 5 sided boxes ("top" and "base") joined by a hinge.
	Parts are strings ("top"/"base"), sides are these numbers.  The open
	end of each half has no side, so sTop is an alias for sBottom: the
	"bottom" of the top half is the top of the finished box.

	These index the pos/rot arrays in locate(), so don't renumber them.
*/
sBottom = 0;
sTop    = sBottom;
sFront  = 1;
sBack   = 2;
sLeft   = 3;
sRight  = 4;

// part ids passed to process()
pBase  = 0;
pTop   = 1;
pPlate = 2;

// cutout/addon entry layout:
// [enable, part, side, x, y, rotate, "module", [args]]
indexEnable = 0;
indexPart   = 1;
indexSide   = 2;
indexWidth  = 3;
indexDepth  = 4;
indexRotate = 5;
indexModule = 6;
indexArgs   = 7;

// ===============================================================
// cutouts
// ===============================================================
/*
	Each entry: [enable, part, side, x, y, rotate, "module", [args]]

	enable - enable / disable / debug
	part   - "top" or "base"
	side   - sTop, sBottom, sFront, sBack, sLeft, sRight
	x, y   - position on that side (from its center)
	rotate - rotation about the wall normal
	module - one of the names handled in customCutouts()
	args   - module specific arguments

	There is no z: every module is centered on the wall.

	To develop a new module set testAllSides = enable and call your
	module from coTestModule() - it will be placed on every side.
*/

testAllSides = disable;

// put every cutout on every side (set testAllSides = enable)
testCutouts = [
	[testAllSides,"top", sTop,  0,  0,0,"testModule"],
	[testAllSides,"top", sFront,0,-10,0,"testModule"],
	[testAllSides,"top", sBack, 0,-10,0,"testModule"],
	[testAllSides,"top", sLeft, 0, -5,0,"testModule"],
	[testAllSides,"top", sRight,0, -5,0,"testModule"],
	[testAllSides,"base",sTop,  0,-10,0,"testModule"],
	[testAllSides,"base",sFront,0,-10,0,"testModule"],
	[testAllSides,"base",sBack, 0, -5,0,"testModule"],
	[testAllSides,"base",sLeft, 0, -5,0,"testModule"],
	[testAllSides,"base",sRight,0, -5,0,"testModule"],
];

/*
	Your box's cutouts: set cutouts = [ ... ]; in your own file.  It is
	deliberately not given a default here, so it can use helper
	variables you define in your file (see the note at the top).
*/
function boxCutouts() = is_undef(cutouts) ? [] : cutouts;

// ===============================================================
// addons
// ===============================================================

testAllSidesAO = disable;

// put every addon on every side (set testAllSidesAO = enable)
testAddons = [
	[testAllSidesAO,"top", sTop,  0,0,0,"testModule"],
	[testAllSidesAO,"top", sFront,0,0,0,"testModule"],
	[testAllSidesAO,"top", sBack, 0,0,0,"testModule"],
	[testAllSidesAO,"top", sLeft, 0,0,0,"testModule"],
	[testAllSidesAO,"top", sRight,0,0,0,"testModule"],
	[testAllSidesAO,"base",sTop,  0,0,0,"testModule"],
	[testAllSidesAO,"base",sFront,0,0,0,"testModule"],
	[testAllSidesAO,"base",sBack, 0,0,0,"testModule"],
	[testAllSidesAO,"base",sLeft, 0,0,0,"testModule"],
	[testAllSidesAO,"base",sRight,0,0,0,"testModule"],
];

// your box's addons: set addons = [ ... ]; in your own file (no default, like cutouts)
function boxAddons() = is_undef(addons) ? [] : addons;

// ===============================================================
// board presets for the pushcage / twistcage addons
// ===============================================================
/*
	["name", board width, board depth, board thickness]

	Use them by name or index, e.g.
	[enable,"base",sBottom,0,depth/2-40,0,"pushcage",["esp32-s3"]],

	Add your own boards in your file with userParts = [ ... ]; (same layout).
*/

parts = [
	["cccv-5a",             51.23, 26.21, 1.54],
	["mini560-3.3",         30.02, 18.48, 1.65],
	["relay-h/low",         50.25, 26.0,  1.1 ],
	["ac-transformer-lm358",51.78, 21.77, 1.56],
	["esp32-s3",            57.10, 28.06, 1.60],  // pushcage only
	["esp32-c3",            50.95, 20.98, 1.07],
	["promicro-usbc",       37,    18.21, 1.12],
	["h-bridge-dual",       21.04, 18.2,  1.54],
	["ina226",              21.2,  21.2,  1.61],
	["ina228",              25.3,  21.66, 1.66],
	["ads1256",             60.09, 35.00, 1.6 ],
	["mswitch",             34.10, 17.1,  1.2 ],
	["greenswitch",         46.5,  26,    1.2 ],
];

// ===============================================================
// build
// ===============================================================

rottopInplace = [-angle,180,0];
rottopPrint   = [0,0,0];
trtopInplace  = [0,-depth/2-ws-hingeDia/2,-topHeight];
trtopPrint    = [
	(width > depth) ? 0 : width+ws*2+5,
	(width > depth) ? depth/2+hingeDia/2+ws : -depth/2-ws-hingeDia/2,
	0
];

// builds the box from the settings above (and your overrides)
module hdbox() {
	if(showtop)
		rotate((inplace) ? rottopInplace : rottopPrint)
			translate((inplace) ? trtopInplace : trtopPrint)
				process(top=pTop);

	if(showBase)
		translate([0,-depth/2-ws-hingeDia/2,(inplace) ? -baseHeight : 0])
			process(top=pBase);

	if(showBasePlate)
		translate([0,-depth/2-ws-hingeDia/2,(inplace) ? -baseHeight+0.001 : bottomThickness+1])
			process(top=pPlate);
}

module process(top) {
	height = (top) ? topHeight : baseHeight;

	intersection() {
		roundedCube([testWidth,testDepth,testHeight],center=true);

		difference() {
			union() {
				if(top == pPlate) {
					roundedCube([width-ichamfer-1,depth-ichamfer-1,1],radius=iradius,center=true);

					translate([0,0,-bottomThickness/2-1/2])
						customAddons(top=pBase,bottomOnly=true);
				} else {
					boxHalf(top=top);
					boxHinges(top=top);

					if(!basePlate || top == pTop)
						customAddons(top=top);

					if(taperedSupports)
						taperedSupports(top=top);

					if(supports)
						supports(top=top);

					// the lid's open edge is sloped, so only the base gets a rim
					if(rims && (angle == 0 || top == pBase))
						aoRim(thickness=ws,top=top,height=height-((top) ? 0 : lipHeight));
				}
			}

			if(top != pPlate) {
				if(magHoles)
					magHoles(top=top);

				if(screwHoles)
					screwHoles(top=top);

				customCutouts(top=top);

				if(lipHeight)
					coLidLip(ws=ws,top=top);
			}
		}
	}
}

// ===============================================================
// cutout / addon dispatch
// ===============================================================
/*
	Adding a new module:
	1. set testAllSides (or testAllSidesAO) = enable
	2. write the module from a top down, centered perspective
	3. call it from coTestModule() / aoTestModule()
	4. once it works on every side of both halves, add a name for it
	   in customCutouts() or customAddons()
*/

// does a cutout/addon entry belong to the half we're building?
function forPart(entry,top) =
	(entry[indexPart] == "top"  && top == pTop) ||
	(entry[indexPart] == "base" && top == pBase);

// show children normally, or as a % ghost when the entry is in debug mode
module showAs(mode) {
	if(mode == debug)
		%children();
	else
		children();
}

// rotate & translate children onto the side given by entry
module locate(entry,top=0) {
	height = (top) ? topHeight : baseHeight;
	s = entry[indexSide];

	pos = [ [0,0,0],
	        [0,-depth/2-ws+((top == pTop) ? lidShrink : 0),height/2],
	        [0, depth/2+ws,height/2],
	        [-width/2-ws,0,height/2],
	        [ width/2+ws,0,height/2] ];

	rot  = [ [0,0,0], [90,0,180], [90,0,0], [0,90,0], [0,-90,0] ];
	rot2 = [ [0,0,0], [0,0,0],    [0,0,0],  [90,0,0], [90,0,0]  ];

	translate(pos[s])
		translate([
			(s == sLeft || s == sRight) ? 0 : entry[indexWidth],
			(s == sBottom) ? entry[indexDepth] :
				(s == sLeft || s == sRight) ? entry[indexWidth] : 0,
			(s == sBottom) ? 0 : entry[indexDepth]
		])
			rotate(rot2[s])
				rotate(rot[s])
					rotate([0,0,entry[indexRotate]])
						children();
}

/*
	Old cutout names, kept so existing box files still work.  Each one
	is mapped to its new name (and a NOTE is echoed).  Delete this list
	once every project uses the new names.
*/
legacyCutoutNames = [
	["display13",       "display-oled128x64-1.3in"],
	["display-encoder", "display-oled128x64-1.3in-encoder"],
	["display242",      "display-oled128x64-2.42in"],
	["display240",      "display-tft240x240round"],
	["display1602",     "display-lcd16x2"],
];

function newCutoutName(name) =
	let(i = search([name],legacyCutoutNames)[0])
	(is_num(i)) ? legacyCutoutNames[i][1] : name;

module customCutouts(top=0) {
	// wall thickness for each side
	thickness = [ (top) ? topThickness : bottomThickness, ws,ws,ws,ws ];

	for(entry = concat(testCutouts,boxCutouts()))
		if(entry[indexEnable] && forPart(entry,top))
			locate(entry,top)
				showAs(entry[indexEnable])
					cutoutByName(name=entry[indexModule],ws=thickness[entry[indexSide]],args=entry[indexArgs],top=top);
}

// draw one cutout by name, centered at the origin with the wall at z 0..ws
// (z=0 is the outside face). Legacy names are mapped to their new names.
module cutoutByName(name,ws,args=[],top=pTop) {
	if(newCutoutName(name) != name)
		echo(str("NOTE: cutout name \"",name,"\" is deprecated, use \"",newCutoutName(name),"\""));
	cutoutByNewName(name=newCutoutName(name),ws=ws,args=args,top=top);
}

module cutoutByNewName(name,ws,args,top) {
	a = args;
	if(name == "testModule")       coTestModule(ws=ws);

	// displays: display-TYPE WIDTHxHEIGHT OPTION
	else if(name == "display-oled128x64-1.3in")         coDisplay_oled128x64_1_3in(ws=ws);
	else if(name == "display-oled128x64-1.3in-encoder") coDisplay_oled128x64_1_3inEncoder(ws=ws);
	else if(name == "display-oled128x64-2.42in")        coDisplay_oled128x64_2_42in(ws=ws);
	else if(name == "display-tft240x240round")          coDisplay_tft240x240round(ws=ws);
	else if(name == "display-tft240x240rect")           coDisplay_tft240x240rect(ws=ws);
	else if(name == "display-tft320x240-2.0in-encoder") coDisplay_tft320x240_2_0inEncoder(ws=ws);
	else if(name == "display-oled128x64-1.3in-encoder-v2") coDisplay_oled128x64_1_3inEncoderV2(ws=ws);
	else if(name == "display-lcd16x2")                  coDisplay_lcd16x2(ws=ws);

	else if(name == "halo")        halo(ws=ws,w=a[0],d=a[1]);
	else if(name == "knockout")    knockout(ws=ws,rect=[a[0],a[1]],halo=a[2],spin=a[3],holes=a[4],hsize=a[5]);
	else if(name == "slots")       coSlots(ws=ws,dia=a[0],length=a[1],count=a[2],vertical=a[3]);
	else if(name == "xt60-male")   coXt60Male(ws=ws);
	else if(name == "xt60-female") coXt60Female(ws=ws);
	else if(name == "usbc")        coUsbC(ws=ws,halo=a[0]);
	else if(name == "zipcord")     coZipcord(ws=ws);
	else if(name == "powerbutton") coPowerButton(ws=ws);
	else if(name == "pot")         coPot(ws=ws);
	else if(name == "iec")         coIec(ws=ws);
	else if(name == "cylinder")    coCylinder(ws=ws,d=a[0],halo=a[1]);
	else if(name == "cube")        coCube(ws=ws,w=a[0],d=a[1],h=a[2],halo=a[3]);
	else if(name == "window")      coWindow(ws=ws,w=a[0],d=a[1],radius=a[2]);
	else if(name == "button")      coButtons(ws=ws,rows=a[0],cols=a[1],bSpan=a[2],bScale=a[3],bSides=a[4]);
	else if(name == "holes")       coHoles(ws=ws,size=a[0],width=a[1],depth=a[2],shift=a[3]);
	else if(name == "write")       coWrite(ws=ws,t=a[0],size=a[1],flip=a[2]);
	else userCutout(name=name,ws=ws,args=a,top=top);
}

// test coupon: a flat plate of thickness ws with one cutout in it, for
// checking fit before printing a whole box. Print it outside face down.
//   coupon(name="display-tft240x240rect",ws=2);
// margin is the plate border around the cutout's footprint.
module coupon(name,ws=ws,args=[],margin=5,top=pTop) {
	difference() {
		translate([0,0,0.001]) linear_extrude(ws-0.002)
			offset(delta=margin) hull() projection(cut=false)
				cutoutByName(name=name,ws=ws,args=args,top=top);
		cutoutByName(name=name,ws=ws,args=args,top=top);
	}
}

module customAddons(top=0,bottomOnly=false) {
	thickness = [ (top == pTop) ? topThickness : bottomThickness, ws,ws,ws,ws ];

	for(entry = concat(testAddons,boxAddons()))
		if(entry[indexEnable] && forPart(entry,top)
		   && (!bottomOnly || entry[indexSide] == sBottom)) {
			t    = thickness[entry[indexSide]];
			name = entry[indexModule];
			a    = entry[indexArgs];

			// an angled lid gets shallower toward the front, warn if an addon
			// on the lid's floor would stick out past its open edge
			if(top == pTop && angle && entry[indexSide] == sBottom
			   && (name == "standoffs" || name == "cube")) {
				ah     = (name == "standoffs") ? ((a[0]) ? a[0] : 5) : a[2];
				reach  = max([for(v = (name == "standoffs") ? [a[2],a[3]] : [a[0],a[1]]) is_num(v) ? v : 0]) / 2;
				room   = topHeight - topThickness - lidDrop(entry[indexDepth] - reach);
				if(ah > room)
					echo(str("WARNING: lid ",name," at y=",entry[indexDepth]," is ",ah,
					         "mm tall but the angled lid is only ",room,"mm deep there"));
			}

			locate(entry,top)
				showAs(entry[indexEnable]) {
					if(name == "testModule")      aoTestModule(ws=t);
					else if(name == "standoffs")  aoStandoffs(ws=t,height=a[0],holeSize=a[1],width=a[2],depth=a[3]);
					else if(name == "estandoffs") aoEStandoffs(ws=t,height=a[0],holeSize=a[1],width=a[2],depth=a[3]);
					else if(name == "twistcage")  aoTwistCage(ws=t,s=a[0]);
					else if(name == "pushcage")   aoPushCage(ws=t,s=a[0],clearance=a[1]);
					else if(name == "cube")       aoCube(ws=t,w=a[0],d=a[1],h=a[2]);
					else if(name == "rim")        aoRim(thickness=t,top=top,size=a[0],height=a[1]);
					else userAddon(name=name,ws=t,args=a,top=top);
				}
		}
}

/*
	All cutout (co) and addon (ao) modules take ws (wall size) with no
	default so it can't be forgotten.  customCutouts/customAddons pass
	the correct thickness for the side being used.
*/

/*
	Your own cutout/addon modules

	Any module name the library doesn't know is passed to userCutout() or
	userAddon().  Define either one in your own file (after the include)
	to add project specific modules without editing the library:

	module userCutout(name,ws,args,top) {
		if(name == "myDisplay") myDisplay(ws=ws);
		else unknownModule(name);
	}
*/
module userCutout(name,ws,args,top) { unknownModule(name); }
module userAddon(name,ws,args,top)  { unknownModule(name); }

module unknownModule(name) {
	echo(str("WARNING: unknown cutout/addon module \"",name,"\""));
}

module coTestModule(ws) {
	coIec(ws=ws);
}

module aoTestModule(ws) {
	aoStandoffs(ws,width=30,depth=10,height=10,holeSize=2.8);
}

// ===============================================================
// addon modules
// ===============================================================

/*
	Board cages

	pushCage  - push the board straight in; handles irregular boards
	            (e.g. esp32-s3 with dual usb and overhanging antenna).
	            Use on the top/bottom only.
	twistCage - twist the board in to lock it; regular rectangular
	            boards only, but can be printed on side walls.
*/

function allParts() = concat(parts, is_undef(userParts) ? [] : userParts);

function partIndex(s) =
	is_string(s) ? search([s],allParts())[0] : s;

module aoTwistCage(ws,s) {
	i = partIndex(s);
	assert(is_num(i) && i >= 0 && i < len(allParts()),str("unknown part: ",s));

	twistCage(ws=ws,width=allParts()[i][1],depth=allParts()[i][2],boardThickness=allParts()[i][3]);

	translate([0,0,ws])
		%text(allParts()[i][0],size=3,halign="center",valign="center");
}

// clearance - room under the board (default 2, more for a board mounted face down)
module aoPushCage(ws,s,clearance) {
	i = partIndex(s);
	assert(is_num(i) && i >= 0 && i < len(allParts()),str("unknown part: ",s));

	pushCage(ws=ws,width=allParts()[i][1],depth=allParts()[i][2],boardThickness=allParts()[i][3],
	         clearance=(clearance) ? clearance : 2);

	translate([0,0,ws])
		%text(allParts()[i][0],size=3,halign="center",valign="center");
}

module pushCage(ws,width,depth,boardThickness,clearance=2) {
	w = width;
	d = depth;
	h = 6;
	angle = 60;
	stepHeight = boardThickness/4;
	slop = 0.5;

	// more clearance than the normal 2mm: the same cage, raised on straight
	// posts, with straight inner sides to make room for parts under the board
	lift = max(clearance-2,0);
	z0   = ws + lift;

	difference() {
		union() {
			translate([0,0,z0])
				taperedCube([w+tan(angle)*h+1, d+tan(angle)*h+1, h],angle=angle,center=false);

			if(lift)
				translate([0,0,ws+lift/2])
					cube([w+tan(angle)*h+1, d+tan(angle)*h+1, lift+0.01],center=true);
		}

		// teeth that grip the board as it's pushed in
		for(z=[0:stepHeight:h])
			translate([0,0,z0+z+stepHeight/2+2+0.1])
				taperedCube([w, d-0.5+z*1.75/h, stepHeight],center=true,flip=true,sides=[0,1],angle=angle);

		if(lift) {
			// cut out depth-wise and width-wise
			translate([0,0,ws+(h+lift)/2]) {
				cube([w-4.8, d*2.5, h+lift+0.1],center=true);
				cube([w*2.5, d-5, h+lift+0.1],center=true);
			}
		} else {
			// cut out depth-wise
			translate([0,0,ws+h/2])
				taperedCube([w-4.8, d*2.5, h+0.1],flip=true,angle=angle);

			// cut out width-wise
			translate([0,0,ws+h/2])
				taperedCube([w*2.5, d-5, h+0.1],flip=true,angle=angle);
		}

		// slot the board snaps into
		translate([0,0,z0+2+boardThickness/2])
			cube([w+slop, d+slop, boardThickness+0.2],center=true);
	}
}

module taperedCube(dims,angle=30,flip=false,sides=[1,1],center=true) {
	w = dims[0];
	d = dims[1];
	h = dims[2];
	inset = tan(angle) * h;

	translate([0,0,(center) ? 0 : h/2])
		rotate([0,(flip) ? 180 : 0,0])
			hull() {
				translate([0,0,h/2-0.001])
					cube([w-((sides[0]) ? inset : 0), d-((sides[1]) ? inset : 0), 0.01],center=true);
				translate([0,0,-h/2+0.001])
					cube([w,d,0.01],center=true);
			}
}

module twistCage(ws,width,depth,boardThickness) {
	clearance  = 3.8;   // room under the board for through hole pins
	bumpHeight = 0.8;   // size of the bumps that snap the board in
	h = 9;              // fixed - a lot of things change if this changes
	slop = 0.5;

	difference() {
		aoStandoffs(ws=ws,height=h,holeSize=2,width=width+slop,depth=depth+slop,bore=false);

		for(a=[0:1:15])
			translate([0,0,ws+boardThickness/2+clearance])
				rotate([0,0,a])
					cube([width+slop, depth+slop, boardThickness+bumpHeight+0.4],center=true);
	}

	// TODO: snap bumps.  The original called grid() without cols/rows so
	// they never rendered.  To try them, add 4 spheres (r=bumpHeight) at
	// [±(width+slop-6)/2, ±(depth+slop)/2+bumpHeight, ws+clearance-bumpHeight/2]
}

/*
	standoffs - 2 or 4 tapered screw mounts (e.g. for a circuit board).
	Tapered so they don't snap off at layer lines and so they can be
	printed on side walls without supports.
*/
module aoStandoffs(ws,height,holeSize,width,depth,bore=true) {
	h  = (height)   ? height   : 5;
	hs = (holeSize) ? holeSize : 2.8;
	t  = tan(30) * (h+hs+2);

	translate([0,0,ws-0.001])
		difference() {
			holes(width=width,depth=depth,size=hs+2,taper=-t,height=h,center=false);

			if(bore)
				holes(width=width,depth=depth,size=hs,height=h+0.01,center=false);
		}
}

// external standoffs - only works on side walls
module aoEStandoffs(ws,width,depth,height,holeSize) {
	translate([0,0,ws+0.1])
		rotate([0,180,0])
			aoStandoffs(ws=ws,height=height,holeSize=holeSize,width=width,depth=depth);
}

module aoCube(ws,w,d,h) {
	translate([0,0,ws+h/2])
		cube([w,d,h],center=true);
}

// stiffening rim around the outside of a box half
module aoRim(thickness,top,size,height) {
	assert(angle == 0 || top == pBase,"can not use rims on an angled lid");

	s = (size) ? size : ws*3;
	h = (height) ? height : (top == pTop) ? topHeight : baseHeight;
	rangle = 60;
	adj = (s/2) * tan(90-rangle);

	translate([0,0,h-s/2])
		difference() {
			hull() {
				for(side=[-1,1])
					translate([0,0,(s/2-0.1)*side])
						roundedCube([width+ws*2, depth+ws*2, 0.2],radius=radius-ichamfer,center=true);

				roundedCube([width+ws*2+adj*2, depth+ws*2+adj*2, 0.2],radius=radius-ichamfer,center=true);
			}

			// a rim at the open end would block the hinges
			if(hinges && ((top == pTop  && h == topHeight) ||
			              (top == pBase && h == baseHeight)))
				translate([0,0,s/2])
					hingeReserve();

			cube([width,depth,s*3],center=true);
		}
}

module hingeReserve() {
	for(i=[-(numHinges-1)/2:(numHinges-1)/2])
		translate([width/numHinges*i, depth/2+ws+hingeDia/2, 0])
			rotate([0,90,0])
				cylinder(h=hingeWidth*3+1,d=hingeDia+1,center=true);
}

// ===============================================================
// buttons (print-in-place, for 6x6 micro switches)
// ===============================================================

function pointsToMM(x) = 2.54*x;

buttonPoints = round(buttonSize / pointsToMM(1));
buttonSpan   = pointsToMM(buttonPoints);   // closest spacing that still lines up on 0.1" perfboard

/*
	tapered button
	w      - width at the large end
	h      - height (wall size)
	angle  - taper of the sides
	sides  - $fn of the button
	inside - true = the button itself, false = the hole in the frame
*/
module tButton(w,h,angle,sides,inside=false) {
	os = (inside) ? buttonOffset : 0;
	buttonGap   = tan(buttonAngle) * os;
	buttonWidth = w - buttonGap;
	hh = buttonSwitchHeight - os;

	difference() {
		rotate([0,0,180/sides-90])
			// enlarge the bottom of the frame hole to allow for elephant foot
			cylinder(h=h,d2=buttonWidth,d1=buttonWidth-tan(angle)*h+((inside) ? 0 : 0.3),$fn=sides,center=true);

		if(os)
			translate([0,0,h/2-hh/2])
				cube([buttonSwitchWidth,buttonSwitchWidth,hh+0.001],center=true);
	}
}

module coButtons(ws,rows,cols,bSpan,bScale,bSides) {
	r     = (rows)   ? rows   : 1;
	c     = (cols)   ? cols   : 1;
	bs    = (bScale) ? bScale : 1;
	sides = (bSides) ? bSides : buttonSides;
	s     = buttonSpan;

	xmid = (c*s)/2 - s/2;
	ymid = (r*s)/2 - s/2;

	// don't allow buttons so small they fall through the frame
	bottom1   = buttonSize - tan(buttonAngle)*ws;
	buttonGap = tan(buttonAngle) * buttonOffset;
	top2      = buttonSize - buttonGap;
	assert(bottom1+0.80 < top2,"button too small for hole. Try increasing topThickness or adjusting buttonAngle/buttonOffset");

	for(x=[0:c-1], y=[0:r-1])
		translate([x*s-xmid, y*s-ymid, ws/2])
			difference() {
				scale([bs,1,1])
					tButton(w=buttonSize,h=ws+0.001,angle=buttonAngle,sides=sides);

				if(showButtons)
					scale([bs,1,1])
						tButton(w=buttonSize,h=ws+0.001,angle=buttonAngle,sides=sides,inside=true);
			}
}

// ===============================================================
// cutout modules
// ===============================================================

module coLidLip(ws,top) {
	height = (top) ? topHeight : baseHeight;
	r = ws + ichamfer + iradius;
	slop = 0.2;

	translate([0,0,height-lipHeight+0.001])
		if(top)
			hull()
				roundedBox([width+slop-ws, depth+slop-ws, lipHeight],center=false,radius=r,ws=ws,
				           outside=false,bottom=0,chamfer=0,ichamfer=ichamfer,chamfertop=false);
		else
			difference() {
				roundedBox([width+0.001, depth+0.001, lipHeight],center=false,radius=r,ws=ws,
				           outside=false,bottom=0,chamfer=0,ichamfer=ichamfer,chamfertop=false);
				roundedBox([width-ws, depth-ws, lipHeight],center=false,radius=r,ws=ws,
				           outside=false,bottom=0,chamfer=0,ichamfer=ichamfer,chamfertop=false);
			}
}

module coHoles(ws,width,depth,shift,size) {
	translate([0,0,ws/2+((shift) ? shift : 0)])
		holes(width=width, depth=depth, size=size, height=ws+0.1);
}

module coCylinder(ws,d,halo) {
	cylinder(h=ws*2.1,d=d,center=true);
//    if(halo)
//        roundHalo(ws=ws,d=d+halo);
}

module coCube(ws,w,d,h,halo) {
	cube([w,d,h],center=true);

	if(halo)
		halo(ws=ws,w=w+halo,d=d+halo);
}

module coWindow(ws,w,d,radius) {
	r = (radius) ? radius : max(w,d)/10;

	translate([0,0,ws/2])
		roundedCube([w*0.95, d*0.95, ws+0.001],radius=r,center=true);

	translate([0,0,ws])
		cube([w,d,ws],center=true);
}

module coPowerButton(ws) {
	cylinder(h=ws*2.1,d=7,center=true);
	halo(ws=ws,w=9,d=15,radius=3);
}

module coWrite(ws,t="t me!",size=8,height=2,flip=true) {
	linear_extrude(height=height,center=true)
		rotate([0,(flip) ? 180 : 0])
			text(t,size=size,halign="center",valign="center",font="DejaVu Sans:style=Condensed Bold Oblique");
}

module coPot(ws,halo=15,spin=0,notches=1) {
	rotate([0,0,spin]) {
		cylinder(h=ws*2.1,d=7.4,center=true);

		if(halo)
			halo(ws=ws,w=7.4+halo,d=7+halo,radius=10);

		if(notches)
			for(a=[0:notches])
				rotate([0,0,360/notches*a])
					arch(a=20,r1=18/2,r2=18/2,h=ws*2.1,t=3,flip=0,center=true);
	}
}

module coXt60Male(ws,halo=5) {
	cube([16,9,ws*2.1],center=true);
	holes(width=20.5,size=2.8,height=ws*2.1);
    
    if(ws > 3)
        translate([0,0,ws/2])
            halo(ws=ws,w=29,d=14);
}

module coXt60Female(ws,halo=13) {
	cube([19.5,12.5,ws*2.1],center=true);
	holes(width=25,size=3,height=ws*2.1);
	//halo(ws=ws,w=19+halo,d=12+halo);
}

module coZipcord(ws,halo=3) {
	hull()
		holes(depth=3,size=4,height=ws+0.1);

	if(halo)
		halo(ws=ws,w=4+halo,d=7+halo,radius=3);
}

module coUsbC(ws,halo=1) {
	hull()
		holes(width=5.7,size=3.5,height=ws*2.1);

	if(halo)
		halo(ws=ws,w=23,d=8,radius=3);
}

module coIec(ws) {
	roundedCube([27,19,ws*2.1],center=true,radius=2);
	holes(width=40.5,size=2.8,height=ws*2.1);
}

//coupon("display-oled128x64-1.3in",2);

// 1.3" 128x64 oled
module coDisplay_oled128x64_1_3in(ws) {

    // the display is offset on the board
    translate([0,-0.5,0])
        knockout(ws=ws,rect=[35.5,23.75],r=0,halo=0);
    
    // i2c wire holes
    translate([0,-2,1]) 
        knockout(ws=ws,rect=[13,32],r=2,halo=0);
        
    // there is a very thin glass ledge that will break with any pressure    
    translate([0,23/2,1])
        knockout(ws=ws,rect=[35.5,5],r=0,halo=0);
        
    // screw holes (don't tighten / use hot glue)
	holes(width=30.5,depth=28.5,size=3,height=ws+10);
}

// 2.42" 128x64 oled
module coDisplay_oled128x64_2_42in(ws) {
	knockout(ws=ws,rect=[63,40.3],r=2,halo=0);
	translate([0,9,ws/2])
		knockout(ws=ws,rect=[25,40],r=2,halo=0);
	translate([0,1,ws/2+0.6])
		holes(width=67,depth=39.5,size=2.3,height=ws);
}

// 1.54" 240x240 round-ish tft
module coDisplay_tft240x240round(ws,halo=8) {
	hull() {
		cylinder(h=ws*2,d=37,center=true);
		translate([0,-36/2+1,0])
			roundedCube([14,8,ws*2],radius=2,center=true);
	}

	if(halo)
		translate([0,0,ws])
			cylinder(h=ws,d=37+halo,center=true);

	translate([0,-36/2+1,ws])
		roundedCube([24,23,ws],radius=2,center=true);

	translate([0,-36/2-3,0])
		holes(width=19,size=3.2,height=ws+0.1);
}

//coupon(name="display-tft240x240rect",ws=3);

// rectangular 240x240 tft (measurements not test printed yet)
module coDisplay_tft240x240rect(ws,halo=8) {
	knockout(ws=ws,rect=[30,27],r=0,halo=0);
    
    shift = 6;
    translate([shift/2-1.5,0,ws-1.7])
        knockout(ws=ws,rect=[30+shift,18],r=0,halo=0);
        
	translate([0,0,ws/2])
		holes(width=34,depth=23,size=2.3,height=ws);
}

// 16x2 character lcd
module coDisplay_lcd16x2(ws) {
	knockout(ws=ws,rect=[72.5,25.5],r=3,halo=10);
	holes(width=75,depth=31,size=3.5,height=ws+10);
}

/*
	A row of slots, spaced dia*3 apart.
	vertical = true:  slots run along y, the row runs along x
	vertical = false: slots run along x, the row runs along y
*/
module coSlots(ws,dia,length,count,vertical=true) {
	for(i=[1:count]) {
		offset = -(count*dia*3)/2 + i*dia*3 - (dia*3)/2;

		translate([(vertical) ? offset : 0, (vertical) ? 0 : offset, ws/2])
			hull()
				if(vertical)
					holes(depth=length,size=dia,height=ws+0.1,fn=4);
				else
					holes(width=length,size=dia,height=ws+0.1,fn=4);
	}
}

/*
	1.3" oled + encoder board
	Print-in-place buttons only work when this is on the top/bottom.
*/
module coDisplay_oled128x64_1_3inEncoder(ws,throughHole=false,withButtons=true) {
	w = 65;
	d = 35.59;
	encoderBaseHeight = 4.59;

	assert(ws >= 5.2,"ws must be >= 5.2 for the display-oled128x64-1.3in-encoder cutout");

	translate([0,0,ws/2]) {
		// countersink the entire board
		translate([0,0,ws-2.5])
			difference() {
				roundedCube([w+1,d+1,ws],radius=3,center=true);

				holes(width=59,depth=29,size=4.8,height=ws+10);

				for(side=[-1,1])
					translate([-w/2+7/2+8,side*12,0])
						scale([1.5,1,1])
							rotate([0,0,45])
								cylinder(h=ws+0.1,d=9,center=true,$fn=4);
			}

		// display window
		translate([w/2-35.5/2-3.5,0])
			difference() {
				roundedCube([35.5,24.5,ws+0.001],radius=0.5,center=true);

				translate([0,-24.5/2,-ws/2+1.2/2])
					cube([100,8,1.2],center=true);
			}

		translate([-w/2+7/2+8,0,0]) {
			// encoder shaft
			cylinder(h=ws+0.1,d=8,center=true);

			// encoder base
			translate([0,0,ws/2-encoderBaseHeight/2])
				roundedCube([18,14,encoderBaseHeight],radius=0.5,center=true);

			// two buttons
			for(side=[-1,1])
				translate([0,side*12,0]) {
					size = 10;
					gap  = 1.4;

					difference() {
						scale([1.5,1,1])
							rotate([0,0,45])
								cylinder(h=ws+0.1,d1=size/1.25,d2=size,center=true,$fn=4);

						if(withButtons)
							scale([1.5,1,1])
								rotate([0,0,45])
									cylinder(h=ws+0.1,d1=size/1.25-gap,d2=size-gap,center=true,$fn=4);
					}
				}
		}

		if(throughHole)
			holes(width=59,depth=29,size=3.5,height=ws+10);
		else
			translate([0,0,0.6])
				holes(width=59,depth=29,size=2.8,height=ws);
	}
}

/*
	2.0" 320x240 tft (ST7789) + encoder + button board, 59.5 x 69.2mm

	Rotate 0 puts the screen toward the back of the lid and the knob and
	button toward the front.  Use it on the top/bottom only.

	The board screws to four posts that end level with the inside of the
	wall, so the front of the pcb is at z=ws and everything on it reaches
	into the wall.  The part heights are measured from the front of the pcb.

	The knob goes through the wall, so it can stay on the encoder.

*/

//coupon(name="display-tft320x240-2.0in-encoder",ws=6,margin=3);

module coDisplay_tft320x240_2_0inEncoder(ws,withButtons=showButtons,
		screenHeight=3.5,encoderHeight=4.6,buttonHeight=5.0) {
	w = 59.5;
	d = 69.2;
	screwW = 53.5;     // mounting hole spacing
	screwD = 63;
	knobHole = 15;   // the knob is 13.5

	// the part furthest into the wall is the button
	assert(ws >= buttonHeight+0.8,"ws is too thin for the display-tft320x240-2.0in-encoder cutout");

	// centers, as seen from the front of the board
	panel   = [ -0.25,   9.55];   // the whole tft panel
	glass   = [ -3.5,    9.5 ];   // the part of it that lights up
	encoder = [ -9.3,  -24.45];
	button  = [  9.65, -24.45];

	/*
		x is mirrored above, because this is drawn from the inside of the
		wall: the encoder is right of the button seen from the front.
	*/

	// room for the small parts and solder joints, around the four posts
	translate([0,0,ws-2.5])
		difference() {
			translate([0,0,ws/2])
				roundedCube([w+1,d+1,ws],radius=3,center=true);

			holes(width=screwW,depth=screwD,size=5,height=ws*3);
		}

	// tft panel, and a window that opens up toward the outside
	translate([panel[0],panel[1],ws-screenHeight])
		roundedCube([53.2,37.6,ws],radius=0.5,center=false);

	translate([glass[0],glass[1],0])
		hull() {
			translate([0,0,ws-screenHeight])
				roundedCube([42.6,33,0.02],radius=0.5,center=true);
			translate([0,0,-0.01])
				roundedCube([42.6+3,33+3,0.02],radius=1.5,center=true);
		}

	// encoder: body and side tabs, then the knob
	translate([encoder[0],encoder[1],0]) {
		translate([0,0,ws-encoderHeight])
			roundedCube([18,14.5,ws],radius=0.5,center=false);

		cylinder(h=ws*3,d=knobHole,center=true);
	}

	/*
		12x12 switch, and a print-in-place cap that presses its plunger.
		Measured: the plunger is 6.8 across, its top is buttonHeight (5.0)
		from the pcb, it stands 1.8 above the square frame, and it clicks
		after 0.4 of travel.  The cap rests on the plunger and stands proud
		of the wall by `proud`, so it clicks before it's pushed flush.
		With the frame 1.8 down a flat cap can't reach it, so the nub is
		off (0) by default.
		The cap is a straight plug with a small 45 degree lip at the back,
		so it can't fall out of the front.  A wide 45 degree flare curled
		up when printed, so the lip only sticks out past the hole in front
		of it by hold mm (it has to clear the gap too).
	*/
	translate([button[0],button[1],0]) {
		ledge = ws - buttonHeight;   // wall left in front of the switch
		capD  = 9.2;                 // cap diameter on the outside
		proud = 0.6;                 // the click is at 0.4, so it clicks 0.2 before flush
		capH  = ledge + proud;       // the back of the cap, resting on the plunger
		nub   = 0;                   // a narrower nub on the back, if ever needed
		nubD  = 5.5;
		gap   = 0.6;
		hold  = 0.4;                 // how far the lip overlaps the hole in front of it
		lip   = gap + hold;          // how far the lip sticks out of the plug, all round
		lipZ  = max(capH - nub - lip,0.2);  // where the lip starts

		difference() {
			union() {
				translate([0,0,ledge])
					roundedCube([13.6,13.6,ws],radius=0.5,center=false);

				// the well: straight, then opening at 45 degrees for the lip
				translate([0,0,-0.01])
					cylinder(h=lipZ+0.02,d=capD+gap*2);
				translate([0,0,lipZ])
					cylinder(h=lip,d1=capD+gap*2,d2=capD+gap*2+lip*2);
				translate([0,0,lipZ+lip-0.01])
					cylinder(h=max(ledge-lipZ-lip,0)+0.02,d=capD+gap*2+lip*2);
			}

			if(withButtons)
				union() {
					translate([0,0,-0.02])
						cylinder(h=lipZ+0.02,d=capD);
					translate([0,0,lipZ])
						cylinder(h=lip,d1=capD,d2=capD+lip*2);

					// the nub: the only part that reaches the plunger
					if(nub > 0)
						cylinder(h=capH,d=nubD);
				}
		}
	}

	// self tapping holes for M3 screws
	translate([0,0,1.2])
		holes(width=screwW,depth=screwD,size=2.8,height=ws*2,center=false);
}

/*
	1.3" oled (SH1106) + encoder + CONFIRM/BACK button board, 35.25 x 65mm.
	The same board as display-oled128x64-1.3in-encoder, drawn the way the
	2.0" tft one is: board on four posts, part heights from the pcb.

	Rotate 0 puts the screen toward the back of the lid and the knob and
	buttons toward the front.  Use it on the top/bottom only.

	The board screws to four posts that end level with the inside of the
	wall, so the front of the pcb is at z=ws and everything on it reaches
	into the wall.  The part heights are measured from the front of the pcb.

	The hole spacing is from the older cutout.  The part positions were
	worked out from a photo and the heights are typical values, so print
	the coupon and check them first.
*/

//coupon(name="display-oled128x64-1.3in-encoder-v2",ws=6,margin=3);

module coDisplay_oled128x64_1_3inEncoderV2(ws,withButtons=showButtons,
		screenHeight=2.6,encoderHeight=4.6,switchHeight=2.5,plungerHeight=4.3) {
	w = 35.25;
	d = 65;
	screwW = 29;     // mounting hole spacing
	screwD = 59;
	knobHole = 15;   // the knob is 13.5

	// the plunger reaches furthest into the wall
	assert(ws >= plungerHeight+1.2,"ws is too thin for the display-oled128x64-1.3in-encoder-v2 cutout");

	/*
		centers.  x is mirrored, because this is drawn from the inside of
		the wall: seen from the front, CONFIRM is on the left and BACK on
		the right.
	*/
	panel   = [  0.8,  11.6];   // the whole oled glass
	glass   = [ -1.2,  11.6];   // the part of it that lights up
	encoder = [  1.0, -20.4];
	confirm = [ 13.0, -20.8];
	back    = [-11.8, -20.8];

	// room for the small parts and solder joints, around the four posts
	translate([0,0,ws-2.5])
		difference() {
			translate([0,0,ws/2])
				roundedCube([w+1,d+1,ws],radius=3,center=true);

			holes(width=screwW,depth=screwD,size=5,height=ws*3);
		}

	// oled glass, and a window that opens up toward the outside
	translate([panel[0],panel[1],ws-screenHeight])
		roundedCube([23.6,34.0,ws],radius=0.5,center=false);

	translate([glass[0],glass[1],0])
		hull() {
			translate([0,0,ws-screenHeight])
				roundedCube([16,31,0.02],radius=0.5,center=true);
			translate([0,0,-0.01])
				roundedCube([16+3,31+3,0.02],radius=1.5,center=true);
		}

	// encoder: body and side tabs, then the knob
	translate([encoder[0],encoder[1],0]) {
		translate([0,0,ws-encoderHeight])
			roundedCube([17,14.5,ws],radius=0.5,center=false);

		cylinder(h=ws*3,d=knobHole,center=true);
	}

	// 3x6mm switches, each with a print-in-place cap that rests just short
	// of its plunger
	for(b = [confirm,back])
		translate([b[0],b[1],0]) {
			ledge = ws - switchHeight - 0.3;   // the wall ends just short of the switch body
			capH  = ws - plungerHeight - 0.3;  // the cap ends just short of the plunger
			capD  = 5.0;                       // cap diameter on the outside
			maxD  = 6.4;
			gap   = 0.45;

			difference() {
				union() {
					// switch body
					translate([0,0,ledge])
						roundedCube([4.4,7.2,ws],radius=0.5,center=false);

					// cap well, 45 degree sides so the cap can't fall out of the front
					translate([0,0,-0.01])
						cylinder(h=ledge+0.02,d1=capD+gap*2,d2=min(capD+gap*2+ledge*2,maxD+gap*2));
				}

				if(withButtons)
					translate([0,0,-0.02])
						cylinder(h=capH,d1=capD,d2=min(capD+capH*2,maxD));
			}
		}

	// self tapping holes for M3 screws
	translate([0,0,1.2])
		holes(width=screwW,depth=screwD,size=2.8,height=ws*2,center=false);
}

// generic rectangular knockout with optional halo and corner holes
module knockout(ws,rect=[10,10],r=0.8,halo=10,spin=0,holes=0,hsize=2.8) {
	translate([0,0,ws/2])
		rotate([0,0,spin]) {
			roundedCube([rect[0],rect[1],ws+0.1],radius=r,center=true);

			if(halo)
				halo(ws=ws,w=rect[0]+halo,d=rect[1]+halo,radius=3);

			if(holes)
				holes(width=rect[0]+holes,depth=rect[1]+holes,size=hsize,height=ws*2);
		}
}

/*
	halo - thins the wall around a cutout, e.g. so a toggle switch made
	for a <=3mm panel can click into a thicker wall
*/
module halo(ws,w=20,d=20,radius=3) {
//	translate([0,0,1.6])
		roundedCube([w,d,ws],radius=radius,center=false);
}

module roundHalo(ws,d) {
	translate([0,0,1.6])
		cylinder(h=ws-1.59,d=d,center=true);
}

// ===============================================================
// box building modules
// ===============================================================

module boxHalf(top=0) {
	height = (top) ? topHeight : baseHeight;
	shrink = (top == pTop) ? lidShrink : 0;   // angled lid: front wall moves in

	difference() {
		translate([0,shrink/2,0])
		roundedBox([width,depth-shrink,height],center=false,radius=ws+ichamfer+iradius,ws=ws,outside=false,
		           bottom=(top) ? topThickness : bottomThickness,chamfer=chamfer,ichamfer=ichamfer,chamfertop=false);

		if(angle)
			angleWedge(top=top);
	}
}

// the slope is cut from the lid only; the base keeps a flat top
module angleWedge(top=0) {
	height = topHeight;

	if(top == pTop)
	translate([0,hingeY,height+0.01])
		rotate([90,0,-90])
			linear_extrude(width*2,center=true)
				polygon([ [0,0], [totalDepth,0], [totalDepth,-slope] ]);
}

module boxHinges(top=0) {
	height = (top) ? topHeight : baseHeight;

	for(i=[-(numHinges-1)/2:(numHinges-1)/2])
		// small gap so the lid sits flat
		translate([width/numHinges*i, depth/2+ws+hingeDia/2, height+0.2])
			rotate([0,(top) ? 180 : 0,0])
				hinge(1,hingeWidth,hingeDia,bore=hingeBore,top=(top) ? true : false,bottom=(top) ? false : true);
}

module hinge(num,width,dia,bore,top=true,bottom=true,gap=0.4) {
	thickness = (top) ? topHeight-chamfer : baseHeight-chamfer;

	// how far down the hinge base goes - never below the box height - chamfer
	z = (dia*1.5 > thickness) ? thickness : dia*1.5;

	if(hinges)
		difference() {
			for(x=[-num:num])
				if((x%2 == 0 && top) || (x%2 != 0 && bottom))
					translate([x*width,0,0])
						rotate([0,90,0])
							hull() {
								ccylinder(chamfer=0.5,h=width-gap,d=dia,center=true,$fn=15);

								translate([(x%2) ? z : -z, -dia/2-0.1, 0])
									cylinder(h=width-gap,d=0.001,center=true,$fn=30);
							}

			rotate([0,90,0])
				cylinder(h=hingeWidth*3+1,d=bore,center=true,$fn=60);
		}
}

// corner screw holes for a screw-down lid (not for angled tops)
module screwHoles(top) {
	h = (top) ? topHeight : baseHeight;
	thickness = (top) ? topThickness : bottomThickness;
	dia = supportBore * 3.5;
	maxSupportHeight = h - thickness;
	supportHeight = (taperedSupports) ? min(tan(45)*dia/2, maxSupportHeight) : maxSupportHeight;
	shift = ir - supportRadius;

	assert(ir+ws >= 3.2/2,"screwHoles need inside radius + ws >= 1.6");

	corners(shift=supportShift,top=top)
		translate([$x*shift, $y*shift, h-supportHeight])
			cylinder(h=(taperedSupports) ? supportHeight+0.001 : maxSupportHeight,
			         d=(top) ? 3.2 : 2.8, center=false);
}

// magnet holes for the lid closers
module magHoles(top) {
	h = (top) ? topHeight : baseHeight;
	shift = ir - supportRadius;

	dd = magDepth(top);

	corners(shift=supportShift,top=top)
		if(top == pTop)
			// lid: square to the sloped edge, placed to meet the base magnet
			let(drop = lidDrop(magnetY(top)))
				assert(h - drop - magDrop(top) > topThickness,
				       "lid too shallow at the front for the magnets, increase topHeight")
				translate([$x*shift, magnetDY(top), h-drop])
					rotate([angle,0,0])
						translate([0,0,-dd])
							cylinder(h=h,d=magDia);
		else
			translate([$x*shift, $y*shift, h-dd])
				cylinder(h=h,d=magDia);
}

// full height corner supports
module supports(top) {
	thickness = (top) ? topThickness : bottomThickness;
	h = (top) ? topHeight : baseHeight;
	shift = ir - supportRadius;
	dia = supportDia;

	difference() {
		corners(top=top) {
			translate([$x*shift, magnetDY(top) + collarDY(top), 0])
				cylinder(h=h,r=collarRadius(top),center=false);

			intersection() {
				translate([$x*(dia/3+shift), $y*(dia/3+shift), h/2+thickness])
					cube([dia,dia,h],center=true);

				cylinder(h=h,r=or);
			}
		}

		if(angle)
			angleWedge(top=top);
	}
}

// an angled lid's front corners follow its front wall in
function cornerDY(yside,top) = (top == pTop && yside < 0) ? lidShrink : 0;

/*
	y of a magnet/support center from its corner (call inside corners()).
	In an angled lid it is moved so it meets the magnet in the base.
*/
function magnetDY(top) = $y*(ir - supportRadius) +
	((top == pTop) ? lidY(supportY($y,supportShift)) - supportY($y,supportShift) - cornerDY($y,top) : 0);

// y of a magnet center in the half's own coordinates
function magnetY(top) =
	(top == pTop) ? lidY(supportY($y,supportShift)) : supportY($y,supportShift);

/*
	An angled lid's magnet pocket is square to the sloped edge, so it
	leans toward the hinge by the lid angle while its support collar
	stays upright.  Left alone the pocket's bottom eats into the side of
	the collar (only ~0.5mm left at 15 degrees, none at 30).  So the
	collar is moved toward the lean and grown just enough to keep at
	least supportWS of wall all round the pocket, at any angle.
*/
function magDepth(top) = magPocket + ((top) ? lipHeight : 0);
function magTilt(top)  = (magHoles && top == pTop) ? angle : 0;

// y offset of the collar from the magnet center: half the pocket's lean
function collarDY(top) = magDepth(top)*sin(magTilt(top))/2;

function collarRadius(top) = max(supportRadius,
	magDia/2*cos(magTilt(top)) + collarDY(top) + supportWS);

// how far the pocket's lowest point is below where its center meets the edge
function magDrop(top) = magDepth(top)*cos(magTilt(top)) + magDia/2*sin(magTilt(top));

/*
	place children at each corner that gets a support.
	With hinges only the front two corners are used.
	Sets $x, $y (-1 or 1) for the corner.
*/
module corners(shift=0,outside=false,top=pBase) {
	w = (outside) ? width : width + ws*2;
	d = (outside) ? depth : depth + ws*2;

	for(x=[-1,1], y=(hinges) ? [-1] : [-1,1])
		translate([x*(w/2-or-shift), y*(d/2-or-shift) + cornerDY(y,top), 0]) {
			$x = x;
			$y = y;
			$shift = shift;
			children();
		}
}

// one tapered corner support
//   cy     - y of the collar center from the corner (default $y*shift)
//   collar - collar height
//   dia    - collar diameter
module tCorner(h,cy,collar=supportCollar,dia=supportDia) {
	shift = ir - supportRadius;

	hull() {
		translate([0,0,-collar])
			hull() {
				translate([$x*shift, is_undef(cy) ? $y*shift : cy, 0])
					cylinder(h=collar,d=dia);

				// fill the small gap left by the radius difference
				intersection() {
					translate([$x*dia/2, $y*dia/2, collar/2])
						cube([dia,dia,collar],center=true);

					cylinder(h=collar,r=or);
				}
			}

		if((h-collar) >= dia)
			translate([cos(45)*ir*$x, sin(45)*ir*$y, -h])
				cylinder(h=0.001,r=0.001);
		else
			translate([0,0,-h])
				cylinder(h=0.001,d=dia-(h-collar));
	}
}

module taperedSupports(top) {
	h = (top) ? topHeight : baseHeight;
	thickness = (top) ? topThickness : bottomThickness;
	dia = supportBore + supportWS;

	translate([0,0,h])
		difference() {
			corners(top=top)
				// on an angled lid, raise the support so its highest point (the
				// edge nearest the hinge) meets the sloped edge; the wedge cut
				// below then trims its top flush with the open end of the lid
				let(backY = ($y < 0) ? magnetY(top) + collarDY(top) + collarRadius(top)
				                     : $y*(depth/2+ws-or) + cornerDY($y,top) + or,
				    drop = (top == pTop) ? lidDrop(backY) : 0,
				    // the collar must reach below the bottom of the magnet pocket
				    pocket = (magHoles) ? ((top == pTop) ? lidDrop(magnetY(top)) : 0) - drop
				                          + magDrop(top) + supportWS : 0,
				    supportHeight = min(tan(60)*(dia+supportCollar), h-thickness-drop))
					translate([0,0,-drop])
						tCorner(h=supportHeight,cy=magnetDY(top) + collarDY(top),
						        collar=min(max(supportCollar,pocket),supportHeight),
						        dia=collarRadius(top)*2);

			if(angle)
				translate([0,0,-h])
					angleWedge(top=top);
		}
}

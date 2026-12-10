/*
	Default example box: hinged lid, magnet closers, 1.3" OLED in the
	lid and XT60 ports on both ends.

	Copy this file into your own project to start a new box.  With the
	library installed in your OpenSCAD library folder (see README.md)
	use

		include <HDHingeBox/HDHingeBox.scad>

	instead of the relative include below.
*/

include <../HDHingeBox.scad>

// any setting from HDHingeBox.scad can be overridden here, e.g.
// width      = 90;
// depth      = 45;
// topHeight  = 15;
// baseHeight = 27;
// angle      = 0;

span = 70;   // layout helper used to keep entries in sync

// [enable, part, side, x, y, rotate, "module", [args]]
cutouts = [
	/* more examples:
	[enable,"top", sTop, -width/2+20,0,0,"display-oled128x64-1.3in-encoder"],
	[enable,"base",sBack,0,-baseHeight/2+bottomThickness+2+5.3,0,"usbc",[true]],
	[enable,"base",sBack,0,2,90,"powerbutton"],
	[enable,"base",sFront,10,-5,0,"usbc"],
	[enable,"top", sTop,0,-20,0,"cylinder",[40,4]],
	[enable,"top", sTop,0,30,0,"display-oled128x64-2.42in"],
	[enable,"top", sTop,span/2,-15,0,"button",[2,2,1,1,6]],
	[enable,"top", sTop,span/2-24,-8,0,"write",["3.3V",5,true]],
	*/

	// 1.3" oled
	[enable, "top",sTop,-width/2+26,0,0,"display-oled128x64-1.3in"],

	// 128x32 display
	[disable,"top",sTop,-20,9,0,"cube",[32,12,99]],

	// buttons / encoder
	[disable,"top",sTop,-20,-depth/2+12,0,"holes",[12,18]],
	[disable,"top",sTop,0,0,0,"display-oled128x64-1.3in-encoder"],
	[disable,"top",sTop,0,-10,0,"cylinder",[7,99]],
	[disable,"top",sTop,0,-10,0,"holes",[7,45]],

	// power
	[disable,"base",sBack, -30,0,0,"xt60-female"],
	[enable, "base",sLeft,   0,0,0,"xt60-male"],
	[enable, "base",sRight,  0,0,0,"xt60-male"],
	[disable,"base",sLeft,  0,ws,0,"cube",[2,baseHeight,10]],

	// usb to mcu
	[enable,"top",sRight,0,-1,0,"cube",[12,7,21]],

	// 80mm fan hole + mounts
	[disable,"top",sTop,0,0,0,"holes",[4.5,fanHoleSpacing(80),fanHoleSpacing(80)]],
	[disable,"top",sTop,0,0,0,"cylinder",[75,4]],

	// row of xt60 ports on the back
	for(x=[0])
		[disable,"base",sBack,x,0,0,"xt60-male"],

	// labels for xt60 ports
	for(x=[-2:2])
		[disable,"base",sBack,width/5*x,-11,0,"write",[
			(x == 0) ? "PWR" : (x < 0) ? str(x+3) : str(x+2), 5, true]],

	// back wire slots
	for(x=[1,2])
		[disable,"base",sBack,width/6*x,-4,90,"usbc"],

	// front vents
	for(x=[-width/2+10:10:width/2-10])
		[disable,"base",sFront,x,-8,90,"usbc"],

	// side vents
	for(x=[-depth/2+10:10:depth/2-10])
		[disable,"base",sLeft,-x,-8,90,"usbc"],
	for(x=[-depth/2+10:10:depth/2-10])
		[disable,"base",sRight,-x,-8,90,"usbc"],
];

addons = [
	[disable,"base",sBottom,0,depth/2-1,0,"standoffs",[4,2.8,15.8]],   // usb-c female red board
	[disable,"base",sBottom,-width/2+32,-depth/2+20,0,"pushcage",["relay-h/low"]],
	[disable,"base",sBottom, width/2-32,-depth/2+20,0,"pushcage",["relay-h/low"]],

	// extra stiffening rims can go anywhere
	[disable,"base",sBottom,0,0,0,"rim",[2,baseHeight]],
	[disable,"top", sBottom,0,0,0,"rim",[2,topHeight]],

	// button pref-board standoffs
	[disable,"top",sTop,-span/2,-15,0,"standoffs",[2,2.8,44.5,32]],
	[disable,"top",sTop, span/2,-15,0,"standoffs",[2,2.8,44.5,32]],

	[disable,"base",sBottom,0,-20,90,"pushcage",["esp32-s3"]],
	[disable,"base",sBottom,0,depth/2-30,0,"pushcage",["mini560-3.3"]],

	// cages for switch modules
	for(x=[-1.5:1.5])
		[disable,"base",sBottom,x*35,-20,90,"pushcage",["greenswitch"]],
];

hdbox();

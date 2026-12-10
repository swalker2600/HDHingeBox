#!/usr/bin/env bash
# Renders the example pictures used in README.md.
# Each example starts from examples/default.scad and overrides settings with -D.
# Needs OpenSCAD 2025 or newer (for --backend=manifold). On a machine
# without a display, run it under xvfb-run.
#
#   cd images && ./render-examples.sh

set -euo pipefail
cd "$(dirname "$0")"
SCAD=../examples/default.scad
SIZE=1200,900
SCHEME="Tomorrow"

render() {
	local name=$1; shift
	echo "rendering $name"
	openscad --backend=manifold --render --autocenter --viewall \
		--imgsize=$SIZE --colorscheme="$SCHEME" \
		-o "$name.png" "$@" "$SCAD"
	# trim the empty background, leaving a small margin
	if command -v mogrify >/dev/null; then
		mogrify -trim +repage -bordercolor "#f8f8f8" -border 30 "$name.png"
	fi
}

FRONT=--camera=0,0,0,60,0,30,0

# 1. the default box from HDHingeBox.scad, laid out for printing
render default

# 2. the same box, closed (inplace = true)
render default-closed -D 'inplace=true' $FRONT

# 3. sloped lid with display + encoder, USB-C and vents.
#    The lid takes the whole slope, so it is the taller half.
render sloped-controller -D 'inplace=true' $FRONT \
	-D 'angle=15' -D 'rims=false' -D 'width=100' -D 'depth=70' -D 'topHeight=30' -D 'baseHeight=20' \
	-D 'topThickness=5.2' \
	-D 'cutouts=[
		[enable,"top", sTop,0,0,0,"display-oled128x64-1.3in-encoder"],
		[enable,"base",sBack,0,-5,0,"usbc",[true]],
		[enable,"base",sBack,30,2,90,"powerbutton"],
		for(x=[-width/2+15:10:width/2-15]) [enable,"base",sFront,x,-6,90,"usbc"]
	]' \
	-D 'addons=[]'

# 4. power distribution box: row of labelled XT60 ports, side vents, lid slots
render power-distribution -D 'inplace=true' $FRONT \
	-D 'width=140' -D 'depth=60' -D 'topHeight=15' -D 'baseHeight=30' \
	-D 'cutouts=[
		for(x=[-2:2]) [enable,"base",sFront,width/5*x,0,0,"xt60-male"],
		for(x=[-2:2]) [enable,"base",sFront,width/5*x,-11,0,"write",[
			(x == 0) ? "PWR" : (x < 0) ? str(x+3) : str(x+2), 5, true]],
		for(x=[-depth/2+12:8:depth/2-12]) [enable,"base",sLeft,-x,-6,90,"usbc"],
		for(x=[-depth/2+12:8:depth/2-12]) [enable,"base",sRight,-x,-6,90,"usbc"],
		[enable,"top",sTop,0,0,0,"slots",[3,80,5,false]]
	]' \
	-D 'addons=[]'

# 5. button panel: 2.42" OLED and print-in-place buttons
render button-panel -D 'inplace=true' $FRONT \
	-D 'width=110' -D 'depth=60' -D 'topHeight=15' -D 'baseHeight=25' -D 'topThickness=5' \
	-D 'cutouts=[
		[enable,"top",sTop,-22,0,0,"display-oled128x64-2.42in"],
		[enable,"top",sTop,32,0,0,"button",[2,2,1,1,4]],
		[enable,"base",sBack,0,0,0,"usbc"]
	]' \
	-D 'addons=[]'

# 6. board cages and standoffs inside the base
render board-cages \
	-D 'width=130' -D 'depth=80' -D 'topHeight=15' -D 'baseHeight=30' \
	-D 'showtop=false' \
	-D 'cutouts=[
		[enable,"base",sLeft,0,0,0,"xt60-male"],
		[enable,"base",sRight,0,0,0,"usbc"]
	]' \
	-D 'addons=[
		[enable,"base",sBottom,-width/2+38,0,90,"pushcage",["esp32-s3"]],
		[enable,"base",sBottom,15,depth/2-18,0,"pushcage",["mini560-3.3"]],
		[enable,"base",sBottom,width/2-34,-depth/2+20,0,"pushcage",["relay-h/low"]],
		[enable,"base",sBottom,28,-5,0,"standoffs",[4,2.8,15.8]]
	]' \
	--camera=0,0,0,50,0,20,0

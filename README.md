# HDHingeBox

A heavy duty, 3D-printable project box builder for OpenSCAD.

Set the inside width, depth and height, the corner radius and chamfers, and you get a two-part box with a hinged lid that snaps shut with magnets. Then list the cutouts and addons you need, one line each: a USB-C port on the back, a display and encoder on top, XT60 power on the side, a row of vents, standoffs or snap-in cages for your boards. Set `angle` for a sloped lid that makes displays easier to read.

![license](https://img.shields.io/badge/license-GPLv3-blue)

## Examples

| | |
|---|---|
| ![Default box laid out for printing](images/default.png) | ![Default box closed](images/default-closed.png) |
| **Default settings**, laid out for printing: hinged lid, magnet closers, 1.3" OLED in the lid, XT60 ports on both ends. | **The same box closed** (`inplace = true`). |
| ![Sloped controller box](images/sloped-controller.png) | ![Power distribution box](images/power-distribution.png) |
| **Sloped controller**: 15° lid (`angle = 15`) with an OLED + encoder cutout, front vents, USB-C and a power button on the back. | **Power distribution**: a `for` loop makes a row of labelled XT60 ports, with side vents and lid slots. |
| ![Button panel box](images/button-panel.png) | ![Board cages inside the base](images/board-cages.png) |
| **Button panel**: 2.42" OLED and a 2x2 grid of print-in-place buttons for 6x6 micro switches. | **Board cages**: push-in cages for an ESP32-S3, a buck converter and a relay board, plus standoffs. |

The settings for each example are in [`images/render-examples.sh`](images/render-examples.sh), which also regenerates the pictures.

## Quick start

1. Install [OpenSCAD](https://openscad.org/) (2021.01 or newer).
2. Clone this repo and open `HDHingeBox.scad`.
3. Edit the **box dimensions** and **major options** near the top.
4. Edit the `cutouts` and `addons` tables.
5. Preview (F5), render (F6), and export STL.

`lib/hdbox-utils.scad` holds the shared helper modules and is included automatically.

## Options

| Variable | What it does |
|---|---|
| `inplace` | `true` shows the box assembled, `false` lays the halves out for printing |
| `showtop`, `showBase`, `showBasePlate`, `showButtons` | choose what to render |
| `hinges` | hinged lid (uses M3 screws as hinge pins) |
| `magHoles` / `screwHoles` | magnet closers or a screw-down lid |
| `taperedSupports` / `supports` | tapered or full height corner supports |
| `rims` | stiffening rim around the open end of each half |
| `lipHeight` | rain-tight lip (not compatible with hinges) |
| `basePlate` | put all floor addons on a separate drop-in plate |
| `angle` | slope of the lid in degrees |
| `width`, `depth`, `topHeight`, `baseHeight` | inside dimensions (mm) |
| `ws`, `topThickness`, `bottomThickness` | wall, lid and floor thickness |
| `numHinges`, `hingeWidth`, `hingeBore` | hinge layout (`hingeWidth = screwLength/3`) |
| `magDia` | magnet diameter |
| `testPart` | cut out a small section to test-print |

## Cutouts and addons

Each entry in the `cutouts` or `addons` table looks like this:

```
[enable, part, side, x, y, rotate, "module", [args]]
```

- **enable**: `enable`, `disable`, or `debug` (shown as a `%` ghost in preview only, so you can reserve space while laying things out)
- **part**: `"top"` or `"base"`
- **side**: `sTop`/`sBottom`, `sFront`, `sBack`, `sLeft`, `sRight`
- **x, y**: position measured from the center of that side
- **rotate**: rotation about the wall normal

Every module is centered on the wall, so the same entry works on any side. Entries can be generated with `for` loops, for example a row of vents:

```
for(x=[-width/2+10:10:width/2-10])
    [enable,"base",sFront,x,-8,90,"usbc"],
```

### Cutout modules

| Name | Args |
|---|---|
| `usbc` | `[halo]` |
| `xt60-male`, `xt60-female` | none |
| `iec` | none (IEC power inlet) |
| `powerbutton` | none |
| `zipcord`, `pot` | none |
| `display13` | none (1.3" 128x64 OLED) |
| `display242` | none (2.42" OLED) |
| `display240` | none (240x240 TFT) |
| `display1602` | none (16x2 LCD) |
| `display-encoder` | none (OLED + encoder board, needs a wall of 5.2 mm or more) |
| `button` | `[rows, cols, span, scale, sides]`: print-in-place buttons for 6x6 micro switches |
| `holes` | `[size, width, depth, shift]`: 1 hole (no width/depth), 2 holes (width or depth), or 4 holes (both) |
| `cylinder` | `[diameter, halo]` |
| `cube` | `[w, d, h, halo]` |
| `window` | `[w, d, radius]` |
| `slots` | `[dia, length, count, vertical]` |
| `knockout` | `[w, d, halo, spin, holes, hsize]` |
| `halo` | `[w, d]`: thin the wall (e.g. so a toggle switch can click in) |
| `write` | `[text, size, flip]` |

### Addon modules

| Name | Args |
|---|---|
| `standoffs` | `[height, holeSize, width, depth]`: tapered, printable on side walls |
| `estandoffs` | `[height, holeSize, width, depth]`: external standoffs (side walls only) |
| `pushcage` | `["part name"]`: push-in board cage (top/bottom only, handles odd shaped boards) |
| `twistcage` | `["part name"]`: twist-lock board cage (works on side walls) |
| `cube` | `[w, d, h]` |
| `rim` | `[size, height]` |

Board sizes for the cages live in the `parts` table. Add your own as `["name", width, depth, thickness]`.

### Adding your own module

1. Set `testAllSides = enable` (or `testAllSidesAO` for addons).
2. Write your module from a top-down, centered point of view. It must take `ws` (wall size).
3. Call it from `coTestModule()` / `aoTestModule()` and check it on every side.
4. Give it a name in `customCutouts()` or `customAddons()`.

## Printing tips

- Thick walls (4.8 mm or more) printed with 1.2 mm perimeters and infill are stiffer than thin solid walls.
- The lid prints upside down, so the top of the box comes out smooth.
- Hinges, magnet and screw supports, and standoffs are tapered, so most boxes print without supports.
- Buttons on a side wall must be printed separately. Set `showButtons = false` for the box, then `true`, export, and use your slicer's "split into parts" to keep only the buttons. Cura needs the *Mesh Tools* plugin for this.

## Known limitations

- You can't add things to the outside of the lid or floor, since those faces sit on the print bed. Cut mounting holes and print feet separately instead.
- Addons are added before cutouts are cut, so a cutout can cut into an addon.
- Rims can't be used with an angled lid.
- Hinges and a lid lip can't be combined.

## License

GNU GPL v3. Copyright 2026 Steve Walker.

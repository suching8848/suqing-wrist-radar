# SuQing's Wrist Radar

[简体中文](README.md) · [English](README.en.md)

## B42.23.0 · 2026-12-15

[3844397797 · 0.3.1+b42.23.0](https://steamcommunity.com/sharedfiles/filedetails/?id=3844397797) · [SHA-256](publishing/42.23.0-3844397797.json)

Adds a 42.23.0 branch with the existing Mod IDs and keeps previous builds. Updates watch radar layout and counting.Version selection, Lua and configuration were checked offline. In-game checks are pending.

The [branch manifest](publishing/branches-42.23.0.json) lists Workshop file hashes. Install the complete release from the original Workshop page linked above. Some assets and compiled files are distributed in the Workshop package only.

---

Independent single-player mod for B42.22.2. Version 0.3.1. Mod ID `SuQingWristRadar`. You can craft and use the radar with this mod enabled on its own. Cover B, Rooftop Watch, was selected for this release.

## Setup

1. Search for **Assemble wrist radar module** in the handcrafting menu. Craft one module from one motion sensor and one electronics scrap.
2. Carry the module, a working screwdriver and a digital wristwatch. Right-click the watch and choose **Fit wrist radar module**. Fitting consumes the module and keeps your watch and screwdriver. The watch retains the upgrade when you change wrists.
3. Right-click the fitted watch and choose **Turn wrist radar on**. Wear it or keep it in a carried bag. The radar shuts off if you die or move the watch into an external container.

## Reading the display

The default compact HUD is 208 pixels wide with a baseline height of 224 pixels and a 188-pixel plot. North is up. The outlined white arrow follows the survivor's facing direction. Zombies targeting you have solid yellow markers. Their floor colors return when they lose you. The footer shows the horizontal distance, compass bearing and floor of the nearest same-floor contact, falling back to another floor when needed. Long readouts and large text wrap at field boundaries. The range is at the top left and the contact count at the top right. The scan covers loaded zombies.

Right-click the panel, or right-click a fitted watch and choose **Radar display settings**. Choose 10, 25 or 50 tiles, filter floors, or switch views. Each view remembers nine settings: coordinates, contact count, nearest readout, bearing, floor, plot, hover details, range label and close-threat warning. Coordinates start hidden in compact view and visible in expanded view. With hover details enabled, hover over the header for the legend or over a contact for its distance and bearing.

Characters using the 0.2 defaults move to the compact map on upgrade. Customized profiles retain their active mode and display choices.

A living zombie targeting your character on the same floor within three horizontal tiles (inclusive) triggers a silent pulse on the rim (or the panel border when the plot is hidden) at about one cycle per second. The warning emits no audio or world noise. Crowd size alone does not trigger it.

Each eligible zombie gets one marker at its actual position, at every crowd size. Markers span 7, 5 and 3 pixels at 10, 25 and 50 tiles respectively. Squares mark the same floor. Upward and downward triangles mark other floors. Closely spaced markers can overlap; a shorter range spreads nearby contacts across more of the plot.

The character retains the active watch, switch, window position, floor filter, range and HUD mode. Coordinates are live and no position or entry history is recorded.

## Migration and testing

Disable `SuQingPortableVirusDetector_4222` and enable `SuQingWristRadar`. MFS can remain enabled for other gameplay. Previously upgraded watches are recognized. On the first load the independent radar can inherit the selected old watch and HUD position without copying entry history. If both radar IDs are active, the standalone radar yields its menu and startup callbacks.

In an isolated game, craft and fit the module. Compare an unaware nearby zombie with one targeting the character within three tiles on the same floor. Check floor changes, rotation and individual markers across ranges. Watch dense crowds enter and leave the scan range, then move the panel, switch to compact view, save and reload. Live gameplay and frame rate await player testing.

[`tools/verify.py`](tools/verify.py) runs Lua 5.1, the game’s Kahlua VM, native recipe and equipment serialization checks and an isolated one-mod load. It also verifies every file in the frozen ZIP. [`tools/render_preview.py`](tools/render_preview.py) draws an offline layout preview from the Lua panel callbacks.

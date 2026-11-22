# SuQing's Wrist Radar

Independent single-player mod for B42.22.2. Version 0.3.1. Mod ID `SuQingWristRadar`. Cover B, Rooftop Watch, was selected for this release.

## Setup

Craft **Assemble wrist radar module** by hand using one motion sensor and one electronics scrap. Carry a working screwdriver, the module and a digital wristwatch. Right-click the watch to fit the module, then use **Turn wrist radar on**. The fitting action consumes the module, keeps your watch and screwdriver, and preserves the upgrade when changing wrists. The radar shuts off on death or if its watch leaves the character's inventory.

## Reading the display

The default compact HUD is 208 pixels wide with a baseline height of 224 pixels and a 188-pixel plot. North is up. The outlined white arrow follows the survivor's facing direction. Zombies targeting you have solid yellow markers. Their floor colors return when they lose you. The footer shows the horizontal distance, compass bearing and floor of the nearest same-floor contact, falling back to another floor when needed. Large text wraps at field boundaries. The scan covers loaded zombies.

Right-click the panel, or right-click a fitted watch and choose **Radar display settings**. Choose 10, 25 or 50 tiles, filter floors, or switch views. Each view remembers nine settings: coordinates, contact count, nearest readout, bearing, floor, plot, hover details, range label and close-threat warning. Coordinates start hidden in compact view and visible in expanded view. Hover over the header for the legend or over a contact for details, including its relative bearing.

Characters using the original defaults move to the compact map on upgrade. Customized profiles retain their active mode and display choices.

A living zombie targeting your character on the same floor within three horizontal tiles (inclusive) triggers a silent pulse on the rim (or the panel border when the plot is hidden) at about one cycle per second. The warning emits no audio or world noise.

Each eligible zombie gets one marker at its actual position, at every crowd size. Markers span 7, 5 and 3 pixels at 10, 25 and 50 tiles respectively. Squares mark the same floor. Upward and downward triangles mark other floors. Closely spaced markers can overlap; a shorter range spreads nearby contacts across more of the plot.

The character retains the active watch, switch, window position, floor filter, range and HUD mode. Coordinates are live and no position or entry history is recorded.

## Migration and testing

Disable `SuQingPortableVirusDetector_4222` and enable `SuQingWristRadar`. MFS can remain enabled for other gameplay. Previously upgraded watches are recognized. On the first load the independent radar can inherit the selected old watch and HUD position without copying entry history. If both radar IDs are active the standalone radar yields its callbacks.

In an isolated game, craft and fit the module. Compare an unaware nearby zombie with one targeting the character within three tiles on the same floor. Check floor changes, rotation, individual markers across ranges and crowd sizes and save/reload in compact mode. Live gameplay and frame rate await player testing. The verification tool uses Lua 5.1, the game’s Kahlua VM, native recipe and inventory checks and an isolated one-mod list. The layout tool draws a preview from the Lua panel callbacks.

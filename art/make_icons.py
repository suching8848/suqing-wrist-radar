"""Render original watch and sensor-board pixel icons for the mod list and crafting panel."""
from pathlib import Path
from PIL import Image, ImageDraw
root = Path(__file__).resolve().parents[1] / "Contents/mods/SuQingWristRadar/42"
frame, silver, deep, mint, gold = "#302c45", "#d4cced", "#0f3136", "#8bffcb", "#f9bf6c"
im = Image.new("RGBA", (64, 64))
d = ImageDraw.Draw(im)
d.rounded_rectangle((21,1,43,62), radius=5, fill=frame, outline=silver, width=2)
for y in (5,9,54,58): d.line((24,y,40,y), fill="#716c95",width=2)
d.rounded_rectangle((9,11,54,52),radius=9,fill=silver,outline=frame,width=3)
d.rounded_rectangle((14,15,49,48),radius=6,fill=deep,outline="#63818b",width=2)
for box in [(18,18,45,45),(24,24,39,39)]: d.ellipse(box,outline="#488a77",width=1)
d.line((31,31,39,22),fill=mint,width=2)
d.rectangle((30,30,33,33),fill="white")
d.rectangle((21,24,24,27),fill=gold)
im.resize((128,128),Image.Resampling.NEAREST).save(root/"icon.png")
im = Image.new("RGBA",(32,32))
d = ImageDraw.Draw(im)
d.rounded_rectangle((3,5,28,26),radius=3,fill=deep,outline=silver,width=2)
for x in (7,12,17,22): d.rectangle((x,26,x+2,29),fill=gold)
d.ellipse((6,7,21,22),fill=frame,outline=mint,width=2)
d.line((13,15,17,10),fill=mint,width=2)
d.rectangle((22,9,25,12),fill=gold)
d.line((21,19,25,19,25,23),fill="#7f95a9",width=2)
dest=root/"media/textures/Item_SQWR_Module.png"
dest.parent.mkdir(parents=True,exist_ok=True)
im.save(dest)

"""Draw the actual Lua panel callbacks against a local font and deterministic offline contacts."""
import argparse
import json
import math
import re
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from lupa.lua51 import LuaRuntime
from verify import MOD, LUA, suite

def render(game, out, font_path):
    textures={p.name:Image.open(p).convert("RGBA") for p in (MOD/"42/media/ui/SuQingWristRadar").glob("*.png")}
    output={}
    for lang in ("CN","EN"):
        strings=json.loads((LUA/f"shared/Translate/{lang}/UI.json").read_bytes())
        for size in (14,20,26):
            vm=LuaRuntime()
            vm.execute(suite(game,strings))
            fnt=ImageFont.truetype(str(font_path),size)
            g=vm.globals()
            g.translate=lambda k,*v: re.sub(r"%(\d)",lambda m:str(v[int(m[1])-1]),strings[k])
            g.measure=lambda s: math.ceil(fnt.getlength(s))
            g.fh=sum(fnt.getmetrics())
            def rgb(r,g,b,a=1):
                return tuple(round(255*v) for v in (r,g,b,a))
            def box(outline,x,y,w,h,a,r,g,b):
                fill=rgb(r,g,b,a)
                draw.rectangle((x,y,x+w-1,y+h-1), **({"outline":fill} if outline else {"fill":fill}))
            def line(x,y,u,v,thick,a,r,g,b):
                draw.line((x,y,u,v), fill=rgb(r,g,b,a), width=int(thick))
            def text(align,s,x,y,r,g,b,zoom=1):
                length=fnt.getlength(s)*zoom
                x -= {"left":0,"right":length,"center":length/2}[align]
                assert x >= -1 and x+length <= im.width+1 and y>=0 and y+g_height <= im.height+1,(lang,size,s,im.size,x,y)
                draw.text((x,y),s,font=fnt if zoom==1 else ImageFont.truetype(str(font_path),max(1,round(size*zoom))),fill=rgb(r,g,b),anchor="lt")
                labels.append((s,x,x+length,y))
            def texture_at(path,x,y,w,h,a,r,g,b):
                sprite=textures[path.rsplit("/",1)[-1]].resize((round(w),round(h)),Image.Resampling.LANCZOS)
                if min(a,r,g,b)<1:
                    sprite=Image.merge("RGBA",tuple(ch.point(lambda val:round(val*factor)) for ch,factor in zip(sprite.split(),(r,g,b,a))))
                im.alpha_composite(sprite,(round(x),round(y)))
            def polygon(x1,y1,x2,y2,x3,y3,x4,y4,r,g,b,a):
                draw.polygon([(x1,y1),(x2,y2),(x3,y3),(x4,y4)],fill=rgb(r,g,b,a))
            g_height=g.fh
            g.label=text
            g.box=box
            g.line=line
            g.textureAt=texture_at
            g.polygon=polygon
            vm.execute("""
local panel=RadarTestPreview(5,false)
local radar=require("SuQingWristRadar/Radar")
local player,watch=panel.character,panel.watch
radar.close()
getText=function(k,...) return translate(k,...) end
getTextManager=function() return {getFontHeight=function() return fh end,MeasureStringX=function(_,_,s) return measure(s) end} end
ISPanel.drawRect=function(_,x,y,w,h,a,r,g,b) box(false,x,y,w,h,a,r,g,b) end
ISPanel.drawRectBorder=function(_,x,y,w,h,a,r,g,b) box(true,x,y,w,h,a,r,g,b) end
ISPanel.drawText=function(_,s,x,y,r,g,b) label("left",s,x,y,r,g,b) end
ISPanel.drawTextRight=function(_,s,x,y,r,g,b) label("right",s,x,y,r,g,b) end
ISPanel.drawTextCentre=function(_,s,x,y,r,g,b) label("center",s,x,y,r,g,b) end
ISPanel.drawTextZoomed=function(_,s,x,y,z,r,g,b) label("left",s,x,y,r,g,b,z) end
ISPanel.drawPolygon=function(_,_,...) polygon(...) end
ISPanel.drawTextureScaled=function(_,...) textureAt(...) end
radar.open(player,watch)
""")
            layouts=[("sparse",5,False,50),("dense",10000,False,50),("compact",40,True,50)]
            if lang=="CN" and size==14:
                layouts.extend((str(n),3,True,n) for n in (10,25,50))
            for name,count,compact,radius in layouts:
                panel=g.RadarTestPreview(count,compact,radius)
                im=Image.new("RGBA",(int(panel.width),int(panel.height)),(10,18,20,255))
                draw=ImageDraw.Draw(im)
                draw.rectangle((0,0,im.width-1,im.height-1),outline=(67,109,104))
                labels=[]
                panel.render(panel)
                assert im.width==208
                for idx,(_,x1,x2,y1) in enumerate(labels):
                    for _,u1,u2,y2 in labels[:idx]:
                        assert min(x2,u2)-max(x1,u1)<1 or abs(y1-y2)>=g_height-1,("text overlap",lang,size,labels)
                if size==14: output[lang,name]=im.convert("RGB")
    sheet=Image.new("RGB",(208*3+32,max(im.height for im in output.values())*2+24),(25,33,32))
    for iy,lang in enumerate(("CN","EN")):
        for ix,name in enumerate(("compact","sparse","dense")):
            sheet.paste(output[lang,name],(8+ix*216,8+iy*(sheet.height//2)))
    sheet.save(out/"radar-preview.png")
    scale_sheet=Image.new("RGB",(208*3+32,output["CN","10"].height+16),(25,33,32))
    for ix,n in enumerate((10,25,50)):
        scale_sheet.paste(output["CN",str(n)],(8+ix*216,8))
    scale_sheet.save(out/"radar-scales.png")
    print("PASS 21 layouts; 10000 individual contacts and all three marker sizes")

if __name__=="__main__":
    p=argparse.ArgumentParser()
    for k in ("game","out","font"): p.add_argument("--"+k,required=True,type=Path)
    args=p.parse_args()
    render(args.game,args.out,args.font)

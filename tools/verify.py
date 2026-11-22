"""Validate the B42 single-player package without starting a game or opening a world."""
import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import zipfile
from pathlib import Path
from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
ID = "SuQingWristRadar"
MOD = ROOT / "Contents/mods" / ID
LUA = MOD / "42/media/lua"
TEST = ROOT / "tests"

def literal(s):
    eq = "="
    while "]"+eq+"]" in s:
        eq += "="
    return "["+eq+"["+s+"]"+eq+"]"

def suite(game, strings, clean=None):
    inv = (clean or game) / "media/lua/client/ISUI/ISInventoryPane.lua"
    original = inv.read_text(encoding="utf-8-sig")
    def extract(name):
        return re.search(r"(?ms)^(?:local )?function " + name + r"\(.*?^end\b", original)[0]
    selection = extract(r"ISInventoryPane\.getActualItems")
    if clean:
        selection = extract("CleanUI_getStackActualStartIndex") + "\n" + selection
    sources = {"Selection": selection, "Menu": (LUA/"client/SuQingWristRadarMenu.lua").read_text(encoding="utf8")}
    ctxpath = Path("media/lua/client/ISUI/ISContextMenu.lua")
    ctx = ((clean/ctxpath) if clean and (clean/ctxpath).exists() else game/ctxpath).read_text(encoding="utf-8-sig")
    sources["Context"] = "\n".join(re.search(r"(?ms)^function ISContextMenu:" + method + r"\(.*?^end\b", ctx)[0]
        for method in ("allocOption", "addOption", "addSubMenu", "setOptionChecked", "getOptionFromName"))
    for key in ["Core","Memory","Scan","Radar"]:
        side="shared" if key=="Core" else "client"
        sources[ID+"/"+key]=(LUA/side/ID/(key+".lua")).read_text(encoding="utf8")
    keys="\n".join(f"[{json.dumps(k)}] = true," for k in strings)
    modules="\n".join(f"[{json.dumps(k)}] = {literal(v)}," for k,v in sources.items())
    return ("TRANSLATIONS = {\n"+keys+"\n}\nSOURCES = {\n"+modules+"\n}\n"
            +(TEST/"regression.lua").read_text(encoding="utf8")+(TEST/"scenarios.lua").read_text(encoding="utf8"))

def validate(game,javac,out,clean):
    out.mkdir(parents=True,exist_ok=False)
    data=out/"isolated/data"
    shutil.copytree(MOD,data/"mods"/ID)
    (data/"mods/default.txt").write_text("VERSION = 1,\n\nmods\n{\n    mod = "+ID+",\n}\n\nmaps\n{\n}\n",encoding="ascii")
    (data/"mods/reset-mods-42_00.txt").write_text("Preserve this isolated B42 enabled list.\n",encoding="ascii")
    languages={}
    for lang in ("CN","EN"):
        languages[lang]={p.name:json.loads(p.read_bytes()) for p in sorted((LUA/"shared/Translate"/lang).glob("*.json"))}
    assert set(languages["CN"])==set(languages["EN"])
    for name,cn in languages["CN"].items():
        en=languages["EN"][name]
        assert cn.keys()==en.keys()
        for key in cn:
            assert sorted(re.findall(r"%\d",cn[key]))==sorted(re.findall(r"%\d",en[key]))
    runtime=game/"jre64/bin/java.exe"
    jar=game/"projectzomboid.jar"
    home=out/"home"
    temp=out/"tmp"
    home.mkdir()
    temp.mkdir()
    def run(label,args,cwd=out):
        env={**os.environ,"USERPROFILE":str(home),"TEMP":str(temp),"TMP":str(temp)}
        result=subprocess.run(list(map(str,args)),cwd=cwd,env=env,capture_output=True,timeout=120)
        log=result.stdout+result.stderr
        (out/(label+".log")).write_bytes(log)
        if result.returncode:
            raise RuntimeError(log.decode("utf8","replace")[-4500:])
        return log.decode("utf8","replace")
    run("compile",[javac,"--release","25","-encoding","UTF-8","-cp",jar,"-d",out,*sorted(TEST.glob("*.java"))])
    for filename in ["stdlib.lua","stdlib.lbc"]:
        shutil.copyfile(game/filename,out/filename)
    args=[runtime,"-XX:-UsePerfData","-Djava.awt.headless=true","-Dfile.encoding=UTF-8",
          f"-Duser.home={home}",f"-Djava.io.tmpdir={temp}","-cp",str(jar)+os.pathsep+str(out)]
    results={}
    for key,provider in [("vanilla",None),("cleanui",clean)]:
        if key=="cleanui" and not provider: continue
        s=suite(game,languages["EN"]["UI.json"],provider)
        path=out/(key+".lua")
        path.write_text(s,encoding="utf8")
        result=LuaRuntime().execute(s)
        report=run(key,[*args,"KahluaValidation",path])
        assert result.startswith("PASS ") and "[true, "+result+"]" in report
        results[key]=result
    report=run("native-inventory",[*args,"NativeRadarAudit",game,MOD/"42/media/scripts/SuQingWristRadar.txt",
        LUA/"shared"/ID/"Core.lua",LUA/"client"/ID/"Memory.lua"])
    assert "NATIVE_WRIST_RADAR PASS" in report
    report=run("native-install",[*args,"NativeInstallAudit",data],game)
    assert "NATIVE_STANDALONE_PASS" in report
    files={p.relative_to(MOD.parent).as_posix():p for p in sorted(MOD.rglob("*")) if p.is_file()}
    version=re.search(r"(?m)^modversion=(.+)$",(MOD/"42/mod.info").read_text(encoding="utf8"))[1].strip()
    archive=out/(ID+"-"+version+".zip")
    with zipfile.ZipFile(archive,"x",compression=zipfile.ZIP_DEFLATED) as z:
        for name,p in files.items(): z.write(p,name)
    with zipfile.ZipFile(archive) as z:
        assert z.testzip() is None and set(z.namelist())==set(files)
        for name,p in files.items(): assert z.read(name)==p.read_bytes()==(data/"mods"/name).read_bytes()
    receipt=dict(version=version,lua51_and_kahlua=results,sole_enabled_mod=ID,native_offline=True,gameplay=False,
        individually_drawn=[8,32,40,128,512,2000,10000],marker_pixels_by_range={10:7,25:5,50:3},
        zip_sha256=hashlib.sha256(archive.read_bytes()).hexdigest(),
        runtime_sha256={name:hashlib.sha256(p.read_bytes()).hexdigest() for name,p in files.items()})
    (out/"verification.json").write_text(json.dumps(receipt,indent=2),encoding="utf8")
    print(results, archive)
if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    for key in ["game","javac","output","cleanui"]:
        parser.add_argument("--"+key,type=Path,required=key!="cleanui")
    a=parser.parse_args()
    validate(a.game.resolve(),a.javac.resolve(),a.output.resolve(),a.cleanui)

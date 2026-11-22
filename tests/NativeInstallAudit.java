import java.nio.file.*;
import java.util.List;
import zombie.ZomboidFileSystem;
import zombie.core.Core;
import zombie.gameStates.ChooseGameInfo;
import zombie.modding.ActiveMods;
import zombie.modding.ActiveModsFile;
import zombie.scripting.ScriptParser;
import zombie.scripting.entity.components.crafting.CraftRecipe;
import zombie.scripting.objects.ScriptModule;

public class NativeInstallAudit {
    static void check(boolean ok, String label) {
        if (!ok) throw new AssertionError(label);
        System.out.println("PASS " + label);
    }
    public static void main(String[] args) throws Exception {
        String id = "SuQingWristRadar";
        Path data = Path.of(args[0]);
        Path mod = data.resolve("mods").resolve(id).resolve("42");
        var fs = ZomboidFileSystem.instance;
        fs.setCacheDir(data.toString());
        fs.init();
        fs.setModFoldersOrder("mods");
        check("42.22.2".equals(Core.getInstance().getGameAndBuildVersion()), "42.22.2 runtime");
        var file = data.resolve("mods/default.txt");
        byte[] before = Files.readAllBytes(file);
        fs.resetDefaultModsForNewRelease("42_00");
        check(java.util.Arrays.equals(before, Files.readAllBytes(file)), "first start keeps mod list");
        var active = ActiveMods.getById("wrist-radar-standalone");
        check(new ActiveModsFile().read(file.toString(), active) && active.getMods().equals(List.of(id)), "sole selected mod");
        var details = ChooseGameInfo.getAvailableModDetails(id);
        check(details != null && details.isAvailable() && (details.getRequire() == null || details.getRequire().isEmpty()), "available with zero mod dependencies");
        check(Path.of(details.getVersionDir()).toRealPath().equals(mod.toRealPath()), "private B42 branch");
        fs.loadMods(active.getMods());
        check(fs.getModIDs().equals(List.of(id)), "loaded only standalone mod");
        for (String rel : List.of("media/scripts/SuQingWristRadar.txt", "media/lua/client/SuQingWristRadarMenu.lua",
              "media/lua/shared/SuQingWristRadar/Core.lua","media/lua/client/SuQingWristRadar/Memory.lua",
              "media/lua/client/SuQingWristRadar/Scan.lua","media/lua/client/SuQingWristRadar/Radar.lua",
              "media/ui/SuQingWristRadar/RangeGrid.png","media/ui/SuQingWristRadar/AlertRing.png","media/textures/Item_SQWR_Module.png")) {
            check(Files.isSameFile(Path.of(fs.getString(rel)), mod.resolve(rel)), "resource " + rel);
        }
        var parsed = ScriptParser.parse(Files.readString(mod.resolve("media/scripts/SuQingWristRadar.txt")));
        var module = new ScriptModule();
        module.name = id;
        var block = parsed.children.getFirst();
        var recipeBlock = block.children.stream().filter(b -> "craftRecipe".equals(b.type)).findFirst().orElseThrow();
        check(id.equals(block.id) && "SQWR_AssembleModule".equals(recipeBlock.id), "native recipe registration IDs");
        var recipe = new CraftRecipe();
        recipe.setModule(module);
        // Supply the same owner the script loader sets before initializing each file.
        var owner = zombie.scripting.ScriptManager.class.getDeclaredField("currentLoadFileMod");
        owner.setAccessible(true);
        owner.set(null, id);
        recipe.InitLoadPP(recipeBlock.id);
        recipe.Load(recipeBlock.id, recipeBlock);
        check(recipe.getInputCount()==2 && recipe.getOutputCount()==1 && recipe.getTime()==60, "two inputs and one output");
        int i = 0;
        for (String material : List.of("Base.MotionSensor","Base.ElectronicsScrap")) {
            var input = recipe.getInputs().get(i++);
            check(input.getItems().equals(List.of(material)) && input.getAmount()==1 && input.isDestroy(), "uses one " + material);
        }
        var output = recipe.getOutputs().getFirst();
        check(output.getAmount()==1 && output.getOriginalLine().contains("SuQingWristRadar.RadarModule"), "outputs one standalone module");
        System.out.println("NATIVE_STANDALONE_PASS");
    }
}

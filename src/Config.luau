-- ReplicatedStorage.Shared.Config: all tunable numbers for the Pixel Depths prototype (Game Spec v1.2).
local C = {}

-- World (2026-11-08 v2, the user: "the lobby where you upgrade is a 3rd person birdseye, slightly behind the player,
-- once they enter the mine it switches to first person"). Each player owns a plot: the camp on the surface and a 3D
-- voxel mine under it. Only the rock surfaces you can see from the open cave around you exist as Parts (flood fill).
C.B = 4 -- block size in studs
C.MINE_W = 20 -- mine footprint in blocks (x and z)
C.LAYER_ROWS = 60 -- rows per layer
C.CRUST = 2 -- unbreakable ground rows under the camp; the mine starts below them
C.PLOT_GAP = 240 -- studs between two players' mines
C.MINE_X0 = 3000 -- the mines sit far from the shared hub (hub at the origin); the lift moves you between them
C.ENTRY = { 10, 10 } -- column and depth of the 2x2 entrance hole (cells c..c+1, d..d+1)
C.ENTRY_DROP = 3 -- open rows under the hole before the first (tutorial) block
C.VIEW_R, C.VIEW_UP, C.VIEW_DOWN = 9, 7, 9 -- flood-fill render box around the player, in blocks
C.VIEW_MAX = 3200 -- open cells visited at most per render pass
C.CAVE_START = 11 -- first mine row where natural caves can open near the entrance

-- Layers: name, subtitle, wall colour, ores {name, colour, hp multiplier, value}; ore 1 is the base block
C.LAYERS = {
	{ "Rootholm", "Root Hollow", Color3.fromRGB(46, 30, 22), {
		{ "Rootflint", Color3.fromRGB(128, 86, 54), 1, 1 }, { "Ashcoal", Color3.fromRGB(58, 54, 62), 2, 2 }, { "Kobold-copper", Color3.fromRGB(226, 128, 62), 2, 4 } } },
	{ "Titan's Rest", "Clay Caves", Color3.fromRGB(70, 32, 24), {
		{ "Titan clay", Color3.fromRGB(188, 94, 62), 1, 1 }, { "Bog-iron", Color3.fromRGB(122, 98, 86), 2, 2 }, { "Rune-tin", Color3.fromRGB(214, 214, 200), 2, 4 } } },
	{ "Glitterhall", "The Glittering Hall", Color3.fromRGB(16, 20, 46), {
		{ "Frostquartz", Color3.fromRGB(62, 82, 142), 1, 1 }, { "Bard's amethyst", Color3.fromRGB(156, 92, 206), 2, 2 }, { "Valkyrie sapphire", Color3.fromRGB(70, 146, 255), 2, 4 } } },
	{ "Muspell", "Realm of Fire", Color3.fromRGB(40, 8, 8), {
		{ "Surt shard", Color3.fromRGB(124, 32, 26), 1, 1 }, { "Fireglass", Color3.fromRGB(42, 22, 32), 2, 2 }, { "Muspell ruby", Color3.fromRGB(236, 44, 64), 2, 4 } } },
	{ "Mimir's Well", "Well of Wisdom", Color3.fromRGB(8, 36, 42), {
		{ "Mimir's pearl", Color3.fromRGB(42, 124, 134), 1, 1 }, { "Norn coral", Color3.fromRGB(242, 124, 144), 2, 2 }, { "Fatestone", Color3.fromRGB(224, 232, 242), 2, 4 } } },
	{ "Alfglow", "Home of the Dark Elves", Color3.fromRGB(28, 14, 40), {
		{ "Glowcap", Color3.fromRGB(84, 52, 114), 1, 1 }, { "Elf-jade", Color3.fromRGB(124, 224, 92), 2, 2 }, { "Spore-opal", Color3.fromRGB(244, 144, 224), 2, 4 } } },
	{ "The Great Gap", "The Yawning Void", Color3.fromRGB(6, 2, 12), {
		{ "Gap-dust", Color3.fromRGB(34, 22, 44), 1, 1 }, { "Voidcrystal", Color3.fromRGB(184, 42, 206), 2, 2 }, { "Worldheart", Color3.fromRGB(255, 222, 124), 2, 4 } } },
}
C.ORE2_CHANCE, C.ORE3_CHANCE = 0.18, 0.10
C.GILDED_CHANCE = 0.012 -- mutation chance per ore block below the start area
C.GILD_MULT = 5
C.GILD_COLOR = Color3.fromRGB(255, 208, 64)
C.EGG_CHANCE = 0.004
C.EGG_COLOR = Color3.fromRGB(240, 226, 190)

-- Scripted first-30-seconds blocks under the entrance hole: [step row] = kind for all four cells of the 2x2 column
-- (step row 1 = the first block row under the open drop). kinds: base, ore2, ore3, gild (Gilded ore3), egg
C.START_ROWS = 6
C.START = { "base", "base", "ore3", "gild", "base", "egg" }
C.PREFILL = 4 -- endowed progress: the backpack starts 4/10

-- Digging
C.DIG_COOLDOWN = 0.26 -- seconds between player hits (server enforced); the owner, 2026-11-17: slower, heavier mining (was 0.18)
C.REACH = 13 -- studs from the character's head to a block centre
-- Pixel textures (art/pd_roblox.py, 32 px art upscaled to 256 px, uploaded 2026-11-08)
C.TEX = {
	alfglow_base0 = "rbxassetid://115448677967942",
	alfglow_base1 = "rbxassetid://116137791322669",
	alfglow_cave = "rbxassetid://119731660691538",
	alfglow_ore2 = "rbxassetid://78671331929628",
	alfglow_ore3 = "rbxassetid://122569762912059",
	alfglow_wall = "rbxassetid://124606952204558",
	amber_egg = "rbxassetid://137275619825022",
	egg = "rbxassetid://133159489355843",
	gap_base0 = "rbxassetid://86263487399020",
	gap_base1 = "rbxassetid://115434686248068",
	gap_cave = "rbxassetid://84549082803895",
	gap_ore2 = "rbxassetid://91042989913114",
	gap_ore3 = "rbxassetid://104676267101288",
	gap_wall = "rbxassetid://113995212761456",
	geode = "rbxassetid://78363054348832",
	gilded = "rbxassetid://104834810775012",
	glitter_base0 = "rbxassetid://108229779387007",
	glitter_base1 = "rbxassetid://102371739818038",
	glitter_cave = "rbxassetid://78267242360414",
	glitter_ore2 = "rbxassetid://137203044287926",
	glitter_ore3 = "rbxassetid://136573985203323",
	glitter_wall = "rbxassetid://73545759491045",
	grass = "rbxassetid://92381973212663",
	mimir_base0 = "rbxassetid://88310716788544",
	mimir_base1 = "rbxassetid://109364233169915",
	mimir_cave = "rbxassetid://103318361919949",
	mimir_ore2 = "rbxassetid://104529713147357",
	mimir_ore3 = "rbxassetid://82077890386388",
	mimir_wall = "rbxassetid://110152055952088",
	muspell_base0 = "rbxassetid://131239051548805",
	muspell_base1 = "rbxassetid://82241285691013",
	muspell_cave = "rbxassetid://106022458176030",
	muspell_ore2 = "rbxassetid://86207315038924",
	muspell_ore3 = "rbxassetid://126610860277549",
	muspell_wall = "rbxassetid://110526095462296",
	rootholm_base0 = "rbxassetid://100643173961275",
	rootholm_base1 = "rbxassetid://107682120131175",
	rootholm_cave = "rbxassetid://101267996849412",
	rootholm_ore2 = "rbxassetid://92245197400696",
	rootholm_ore3 = "rbxassetid://77865950981893",
	rootholm_wall = "rbxassetid://125225384058070",
	titan_base0 = "rbxassetid://134513044302817",
	titan_base1 = "rbxassetid://94581744877286",
	titan_cave = "rbxassetid://112349192772371",
	titan_ore2 = "rbxassetid://129226927260437",
	titan_ore3 = "rbxassetid://81273911948508",
	titan_wall = "rbxassetid://134779103740583",
	-- 3D world (art/pd_world3d.py, uploaded 2026-11-08)
	grass_top = "rbxassetid://133229924509191",
	moss_top = "rbxassetid://105099584389807",
	water_top = "rbxassetid://102263231288805",
	crack1 = "rbxassetid://132940257759186",
	crack2 = "rbxassetid://109599158075303",
	crack3 = "rbxassetid://88354204027901",
}
C.LAYER_TEX = { "rootholm", "titan", "glitter", "muspell", "mimir", "alfglow", "gap" }
C.LANTERN = { count = 3, gems = 5 } -- the lost Lamplighter lanterns at the cave shrines (one each, found once ever)
C.SHRINE_ROWS = { 22, 84, 146, 208, 270, 332, 394 } -- one hidden shrine room per layer (rows of the mine, 5x3x5 cells)

-- Caves (3D noise): caverns where the cave field is high, winding tunnels where two fields both cross zero
C.CAVE_SCALE = { 9, 6 } -- horizontal and vertical noise scale in blocks
C.CAVE_LEVEL = 0.32 -- cavern threshold (higher = fewer caverns)
C.WORM_WIDTH = 0.085 -- tunnel thickness in noise units
C.WATER_CHANCE = 0.5 -- share of cave floors in a wet zone that hold a pool
C.DECO = { mushroom = 0.16, crystal = 0.05, drip = 0.22, moss = 0.6 } -- per eligible cave cell
C.PASTEL = {
	Color3.fromRGB(255, 157, 176), Color3.fromRGB(140, 227, 192), Color3.fromRGB(201, 184, 242), Color3.fromRGB(255, 224, 138),
}

-- Pickaxe ladder v3 (the user, 2026-11-08 night): World 1 has four basecamps of six pickaxes each (Root Hollow, Clay Caves,
-- Glitterhall, Muspell), the sixth of each camp is its key pickaxe; then the five sky pickaxes are the ultra endgame.
-- Brainstorm and art lines: vault Briefs/Pickaxe Progression (2026-11-08).md, section "World 1 ladder v3". Models live in
-- ServerStorage.Pickaxes by model name; a tier without its model yet falls back to the part-built pick.
C.PICKS = {
	{ name = "Wood Pickaxe", power = 1, cost = 0, model = "WoodPickaxe" }, -- Common; Camp 1 Root Hollow
	{ name = "Stone Pickaxe", power = 2, cost = 20, model = "StonePickaxe" }, -- Common; Camp 1 Root Hollow
	{ name = "Ashcoal Pickaxe", power = 3, cost = 60, model = "AshcoalPickaxe" }, -- Common; Camp 1 Root Hollow
	{ name = "Kobold-Copper Pickaxe", power = 4, cost = 150, model = "CopperPickaxe" }, -- Common; Camp 1 Root Hollow
	{ name = "Bog-Iron Pickaxe", power = 6, cost = 350, model = "BogIronPickaxe" }, -- Common; Camp 1 Root Hollow
	{ name = "Rootheart Pickaxe", power = 8, cost = 800, model = "RootheartPickaxe" }, -- Rare; Camp 1 Root Hollow
	{ name = "Mossback Pickaxe", power = 11, cost = 1200, model = "MossbackPickaxe" }, -- Common; Camp 2 Clay Caves
	{ name = "Kiln Pickaxe", power = 14, cost = 1900, model = "KilnPickaxe" }, -- Common; Camp 2 Clay Caves
	{ name = "Rune-Tin Pickaxe", power = 18, cost = 3000, model = "RuneTinPickaxe" }, -- Rare; Camp 2 Clay Caves
	{ name = "Geode Pickaxe", power = 23, cost = 4600, model = "GeodePickaxe" }, -- Rare; Camp 2 Clay Caves
	{ name = "Fossil Pickaxe", power = 29, cost = 7200, model = "FossilPickaxe" }, -- Rare; Camp 2 Clay Caves
	{ name = "Titan Hammer Pickaxe", power = 36, cost = 11000, model = "TitanHammerPickaxe" }, -- Epic; Camp 2 Clay Caves
	{ name = "Frostquartz Pickaxe", power = 45, cost = 14000, model = "FrostquartzPickaxe" }, -- Rare; Camp 3 Glitterhall
	{ name = "Amethyst Pickaxe", power = 56, cost = 18000, model = "AmethystPickaxe" }, -- Rare; Camp 3 Glitterhall
	{ name = "Songcrystal Pickaxe", power = 70, cost = 24000, model = "SongcrystalPickaxe" }, -- Rare; Camp 3 Glitterhall
	{ name = "Sapphire Pickaxe", power = 88, cost = 31000, model = "SapphirePickaxe" }, -- Epic; Camp 3 Glitterhall
	{ name = "Prism Pickaxe", power = 110, cost = 41000, model = "PrismPickaxe" }, -- Epic; Camp 3 Glitterhall
	{ name = "Aurora Pickaxe", power = 140, cost = 54000, model = "AuroraPickaxe" }, -- Epic; Camp 3 Glitterhall
	{ name = "Surtshard Pickaxe", power = 175, cost = 71000, model = "SurtshardPickaxe" }, -- Epic; Camp 4 Muspell
	{ name = "Fireglass Pickaxe", power = 220, cost = 93000, model = "FireglassPickaxe" }, -- Epic; Camp 4 Muspell
	{ name = "Ember Pickaxe", power = 275, cost = 120000, model = "EmberPickaxe" }, -- Epic; Camp 4 Muspell
	{ name = "Ruby Pickaxe", power = 345, cost = 160000, model = "RubyPickaxe" }, -- Legendary; Camp 4 Muspell
	{ name = "Phoenix Pickaxe", power = 430, cost = 210000, model = "PhoenixPickaxe" }, -- Legendary; Camp 4 Muspell
	{ name = "Sunforge Pickaxe", power = 540, cost = 280000, model = "SunforgePickaxe" }, -- Legendary; Camp 4 Muspell
	{ name = "Starlight Pickaxe", power = 700, cost = 370000, model = "StarlightPickaxe" }, -- Legendary; Sky (ultra endgame)
	{ name = "Moonlit Pickaxe", power = 900, cost = 480000, model = "MoonlitPickaxe" }, -- Legendary; Sky (ultra endgame)
	{ name = "Galaxy Pickaxe", power = 1150, cost = 630000, model = "GalaxyPickaxe" }, -- Mythic; Sky (ultra endgame)
	{ name = "Royal Heart Pickaxe", power = 1500, cost = 830000, model = "RoyalHeartPickaxe" }, -- Mythic; Sky (ultra endgame)
	{ name = "Silver Wing Pickaxe", power = 2000, cost = 1100000, model = "SilverWingPickaxe" }, -- Secret; Sky (ultra endgame)
}
C.PICK_SCALE = 0.75 -- the 3.6-stud forge models shrunk to fit the miner's hand
-- Forge v2 (2026-11-08): coins buy the next pickaxe, gems level an owned one (LV 1 to 10). In the caves the equipped pickaxe
-- multiplies the gold value of every ore it extracts (square root of its dig power); each level adds 10% value and widens the
-- Perfect Strike gold zone by 2 degrees. Rarity per pickaxe indexes C.RARITIES (card rims, gem cost scale).
C.FORGE = { maxLv = 10, gems = { 3, 4, 6, 8, 11, 15, 20, 26, 34 }, lvValue = 0.1, lvArc = 2 }
C.PICK_RARITY = { 1, 1, 1, 1, 1, 2, 1, 1, 2, 2, 2, 3, 2, 2, 2, 3, 3, 3, 3, 3, 3, 4, 4, 4, 4, 4, 5, 5, 6 }
-- Progression and Boss Fight Overhaul / Town and Mine Map Overhaul 3.2 (2026-11-27): the 866-hour economy. The pickaxe's value grows
-- with power^0.62 (was its square root) and each layer's ore is worth C.LAYER_MULT times layer 1's (was 3^(L-1) in four places).
-- Costs: 1.55x a tier through Camp 2 (T7-T12), 1.75x after: with the 5x-per-layer ore the brief's flat 1.55x put the last pickaxe
-- at about 6 hours, under its own 15-25 h target. The pacing model (vault Pickaxe Pacing Model, 2026-11-27 update) now gives Camp 1
-- in 0.5 h, Camp 2's key (T12) at 1.4 h and the Silver Wing at about 18 h of pure mining (was 866 h).
C.LAYER_MULT = { 1, 5, 25, 120, 600, 3000, 15000 }
-- Finish Pass (2026-12-04, vault Briefs/Finish Pass): World 1 ships with two cave layers (Rootholm, the Clay Caves); layer 3's
-- ore grows only in Rootholm's mushroom branch (C.DEPOSIT.layer.mush). Pickaxes T13 to T29 cost 1.31x a step from T12 and
-- their recipes use layer 1 to 3 ore, so the Silver Wing is about 19 h of layer-2 mining (vault Pickaxe Pacing Model).
C.OPEN_LAYERS = 3 -- layers whose ore can be found in the built caves: the Codex counts only these
function C.layerValueMult(L) return C.LAYER_MULT[math.clamp(math.floor(L or 1), 1, #C.LAYER_MULT)] end
function C.pickValue(tier, lv) -- ore value multiplier in the caves
	return (C.PICKS[tier].power ^ 0.62) * (1 + C.FORGE.lvValue * ((lv or 1) - 1))
end
-- Forge Temper (2026-11-27): the gem levels are one account-wide temper that every pickaxe uses (the server keeps s.temper and
-- copies it to each owned pickaxe's level), so the cost no longer depends on which pickaxe is held
function C.upgradeCost(tier, lv) -- gems to go from lv to lv + 1, nil at the max level
	return C.FORGE.gems[lv or 1]
end
function C.strikeArc(lv) -- the Perfect Strike gold zone in degrees
	return C.DEPOSIT.arc + C.FORGE.lvArc * ((lv or 1) - 1)
end

-- Hit-timing crit (spec 5.1): a ring closes on the block every CRIT_PERIOD seconds; a deliberate tap while it is closed crits.
-- The server checks the phase on its own clock; hits less than CRIT_GAP apart (spam or hold) never crit.
C.CRIT_PERIOD = 0.9
C.CRIT_FROM = 0.75 -- phase 0.75..1 counts, plus CRIT_LATE seconds after closing (network delay)
C.CRIT_LATE = 0.1
C.CRIT_GAP = 0.3
C.CRIT_MULT = 2

-- Charms (2026-11-17 night, directive v10 "auto-sell and magnet upgrades"): one-off gold buys in the forge's CHARMS tab, kept
-- for good (saved field "charms"). Costs are first guesses against the packs (Rucksack 300, Ore Cart 2000). CHARMS_ON = false
-- puts the tab back to "coming soon" and the server ignores any charm.
C.CHARMS_ON = true
C.CHARMS = {
	{ id = "magnet", name = "Ore Magnet", cost = 800, effect = "Mine twice as far", detail = "Start a deposit from 2x the distance" },
	{ id = "courier", name = "Ore Courier", cost = 2500, effect = "Banks a full bag", detail = "A full bag in the caves goes to the bank (10% fee)" },
}
C.COURIER_FEE = 0.1

C.PACKS = {
	{ name = "Pouch", cap = 10, cost = 0 },
	{ name = "Satchel", cap = 25, cost = 40 },
	{ name = "Rucksack", cap = 60, cost = 300 },
	{ name = "Ore Cart", cap = 150, cost = 2000 },
	{ name = "Dwarf Vault", cap = 400, cost = 15000 },
}

-- Mutation frenzy
C.FRENZY_TIME = 10
C.COMBO_STEP = 0.25 -- value multiplier gained per block in a frenzy

-- Eggs and crew (odds in percent, shown on the odds panel; free eggs only in the prototype)
C.RARITIES = {
	{ "Common", 60, Color3.fromRGB(190, 190, 200) },
	{ "Rare", 25, Color3.fromRGB(70, 150, 255) },
	{ "Epic", 10, Color3.fromRGB(170, 90, 240) },
	{ "Legendary", 4, Color3.fromRGB(255, 196, 40) },
	{ "Mythic", 0.9, Color3.fromRGB(255, 70, 110) },
	{ "Secret", 0.1, Color3.fromRGB(255, 255, 255) },
}
-- rarity, role, power (damage per dig), every (seconds), body colour, accent colour
C.PETS = {
	Tosk = { "Common", "Hauler", 1, 1.6, Color3.fromRGB(176, 96, 44), Color3.fromRGB(120, 255, 200) },
	Kobold = { "Common", "Digger", 1, 1.2, Color3.fromRGB(110, 128, 70), Color3.fromRGB(236, 140, 60) },
	["Kepri Scarab"] = { "Common", "Fast digger", 1, 0.9, Color3.fromRGB(70, 60, 30), Color3.fromRGB(255, 210, 80) },
	Shinemane = { "Rare", "Light", 2, 1.2, Color3.fromRGB(240, 240, 250), Color3.fromRGB(255, 240, 150) },
	Goldbristle = { "Rare", "Lucky", 2, 1.2, Color3.fromRGB(214, 160, 50), Color3.fromRGB(255, 230, 110) },
	Pixiu = { "Rare", "Hauler", 2, 1.2, Color3.fromRGB(60, 150, 110), Color3.fromRGB(255, 210, 90) },
	Glimwisp = { "Epic", "Light", 3, 1.0, Color3.fromRGB(60, 200, 170), Color3.fromRGB(180, 255, 240) },
	Selkie = { "Epic", "Oxygen", 3, 1.0, Color3.fromRGB(70, 80, 120), Color3.fromRGB(200, 220, 255) },
	Zharbird = { "Epic", "Heat-proof", 3, 1.0, Color3.fromRGB(230, 90, 30), Color3.fromRGB(255, 220, 80) },
	Fafnir = { "Legendary", "Cave-in armour", 5, 0.9, Color3.fromRGB(70, 120, 70), Color3.fromRGB(255, 200, 60) },
	Kirin = { "Legendary", "Cleanser", 5, 0.9, Color3.fromRGB(90, 160, 200), Color3.fromRGB(255, 150, 60) },
	Ouro = { "Mythic", "All-rounder", 8, 0.8, Color3.fromRGB(40, 30, 60), Color3.fromRGB(255, 90, 140) },
	Ninering = { "Secret", "Ore copier", 12, 0.7, Color3.fromRGB(240, 220, 140), Color3.fromRGB(255, 255, 255) },
}
C.PITY = 40 -- eggs without Legendary or better before the next one is guaranteed (shown on the odds panel)
C.FIRST_PET = "Kobold" -- the free tutorial egg always hatches this (strong, visible digger)
C.MAX_PETS = 3
C.PET_SCALE = 1.5 -- the crew's size following you in town and the caves (the owner 2026-11-18: upscale 2 to 3x; v16 2026-11-24: the plate pets are built 3 to 8 studs tall, so 1.5 makes them much bigger than the old voxel pets at 2.5)
C.PET_SCALE_MINE = 0.65 -- in the mine's narrow tunnels
C.HATCH_TIME = 5 -- seconds of the hatch show before the pet starts digging

-- Saving (ProfileStore; Studio without API access uses its mock store)
C.SAVE_STORE = "PixelDepths_v2" -- v2 (the user, 2026-11-08): test saves wiped for the new pickaxe ladder, gems and forge levels
-- Forging costs ore as well as coins (the user's yes, 2026-11-08; Briefs/Pickaxe Progression "Materials and the ore bank").
-- Banking at camp (or selling in town) still pays coins AND keeps each chunk in a per-ore bank; keys are "layer.ore" into
-- C.LAYERS (1.1 Rootflint, 1.2 Ashcoal, 1.3 Kobold-copper, 2.1 Titan clay, 2.2 Bog-iron, 2.3 Rune-tin, 3.x Glitterhall ...).
-- About half the ore you mine while saving the coins, so coins stay the usual last gate.
C.PICK_ORE = {
	[2] = { ["1.1"] = 4 }, -- Stone (playtest 2: the first upgrade teaches that pickaxes need ore). Was 8: measured 2026-11-10, only two Rootflint deposits lie within 100 studs of camp and one gives 3 to 6, so 8 meant a long walk (about 3 min); 4 is one deposit with one PERFECT, and the 20 coins take the three nearest deposits (about 2 min with both lift rides)
	[3] = { ["1.1"] = 6, ["1.2"] = 4 }, -- Ashcoal
	[4] = { ["1.2"] = 8, ["1.3"] = 3 }, -- Kobold-Copper
	[5] = { ["2.1"] = 8, ["2.2"] = 5 }, -- Bog-Iron (chasm and grotto ore)
	[6] = { ["1.3"] = 8, ["2.2"] = 8, ["2.3"] = 3 }, -- Rootheart, Camp 1's key
	[7] = { ["2.1"] = 20, ["2.2"] = 10 }, [8] = { ["2.1"] = 30, ["2.3"] = 6 }, [9] = { ["2.2"] = 20, ["2.3"] = 12 },
	[10] = { ["2.3"] = 15, ["3.1"] = 20 }, [11] = { ["2.1"] = 60, ["3.2"] = 12 }, [12] = { ["2.3"] = 30, ["3.2"] = 20, ["3.3"] = 6 },
	[13] = { ["3.1"] = 60, ["3.2"] = 20 }, [14] = { ["3.1"] = 60, ["3.2"] = 40 }, [15] = { ["3.2"] = 60, ["3.3"] = 15 },
	[16] = { ["3.1"] = 120, ["3.3"] = 30 }, [17] = { ["2.3"] = 20, ["3.1"] = 15 }, [18] = { ["2.2"] = 45, ["3.3"] = 5 },
	[19] = { ["2.1"] = 75, ["1.3"] = 5 }, [20] = { ["2.3"] = 25, ["3.2"] = 15 }, [21] = { ["2.2"] = 65, ["1.3"] = 10, ["3.3"] = 10 },
	[22] = { ["2.1"] = 110, ["2.3"] = 35 }, [23] = { ["2.3"] = 40, ["3.1"] = 35 }, [24] = { ["2.2"] = 95, ["3.2"] = 30, ["3.3"] = 15 },
	[25] = { ["2.3"] = 55, ["1.3"] = 15 }, [26] = { ["2.1"] = 180, ["3.3"] = 15 }, [27] = { ["2.3"] = 65, ["3.2"] = 40 },
	[28] = { ["2.2"] = 155, ["2.3"] = 75, ["3.3"] = 20 }, [29] = { ["2.3"] = 85, ["3.3"] = 25, ["1.3"] = 25 },
}
-- Deposit hardness gates (Town and Mine Map Overhaul 3.1, 2026-11-27): each layer's base, mid and rare ore needs at least this
-- pickaxe tier; a weaker pickaxe bounces off with sparks and the prompt names the tier. The wanted ladder is clamped so every
-- pickaxe recipe stays possible: an ore a recipe needs never asks for that pickaxe or a later one.
C.MIN_TIER_WANT = { { 1, 2, 4 }, { 6, 8, 10 }, { 12, 14, 16 }, { 18, 20, 22 }, { 24, 25, 26 }, { 26, 27, 28 }, { 28, 29, 29 } }
C.MIN_TIER = {}
for L, row in C.MIN_TIER_WANT do
	C.MIN_TIER[L] = {}
	for o, t in row do
		local cap = t
		for i, need in C.PICK_ORE do if need[L .. "." .. o] then cap = math.min(cap, i - 1) end end
		C.MIN_TIER[L][o] = math.max(1, cap)
	end
end
function C.minTier(L, o) local r = C.MIN_TIER[tonumber(L) or 1] return r and r[tonumber(o) or 1] or 1 end
-- ore icons for the forge's have/need chips (art/icons_soft, ChatGPT via Codex imagegen, 2026-11-09)
C.ORE_ICON = { ["1.1"] = "rbxassetid://75783670652886", ["1.2"] = "rbxassetid://78471713808749", ["1.3"] = "rbxassetid://87100596939076", ["2.1"] = "rbxassetid://100049353460587", ["2.2"] = "rbxassetid://138271387658933", ["2.3"] = "rbxassetid://84304854874096", ["3.1"] = "rbxassetid://105789721830747", ["3.2"] = "rbxassetid://105263817138186", ["3.3"] = "rbxassetid://139140232453040" }
function C.oreName(key) -- "1.2" -> "Ashcoal"
	local L, i = string.match(key, "^(%d+)%.(%d+)$")
	local layer = C.LAYERS[tonumber(L)]
	local o = layer and layer[4][tonumber(i)]
	return o and o[1] or key
end
C.SAVE_TEMPLATE = { opts = {}, gift = {}, refine = 0, refineN = 0, crewDay = 0, rare = {}, codex = { ore = {}, pet = {} }, gold = 0, gems = 0, lv = {}, equip = 0, tips = {}, ores = {}, pick = 1, pack = 1, pets = {}, best = 0, hatched = 0, pity = 0, step = 1, eggs = 0, lastSeen = 0, deepest = 0, escapes = 0, soul = { shards = 0, nodes = {} }, chestDay = 0, streak = 0 }

-- Layer hazards. Layer 2, Titan's Stir: after you dig, the block above may shake loose and drop one row.
-- Standing under it stuns you briefly and spills part of the bag (no damage, kid friendly).
C.STIR_LAYER = 2
C.STIR_CHANCE = 0.18
C.STIR_WARN = 1.0 -- seconds of shaking before it drops
C.STIR_STUN = 0.8
C.STIR_LOSS = 0.2 -- share of the bag spilled

-- Daily relic chest (Miro board: non-punitive, pick 1 of 3, 24 h; a missed day only pauses the streak)
C.CHEST_GOLD = 40 -- gold per chest, times the streak (capped at 7)
-- Gems (feedback batch phase 3, 2026-11-08): the second currency. Earned in play, the server decides every grant:
-- a rare deposit, a perfect grade (Perfect Strike 3/3, FLAWLESS Vein Rush) and the daily chest (gems x streak day).
-- Spent on forge levels (C.FORGE) and on egg rolls when you have no egg.
C.GEMS = { rare = 2, perfect = 1, chest = 2 }
C.EGG_GEMS = 10 -- one egg roll with gems
-- HUD pill icons (playtest 2: "remake the icons in the bottom left to be higher quality and of the same theme"; art/icons_soft/hud_*,
-- Codex imagegen in the soft kit style, ids in art/icons_soft/asset_ids.json)
C.HUD_ICON = {
	-- 2026-11-12: Field Notebook set (art/icons_notebook): the face is a miner's lantern whose flame shrinks with fear; the soft-kit ids are in art/icons_soft/asset_ids.json
	heart = "rbxassetid://107022845042825", torch = "rbxassetid://125552730003959", flare = "rbxassetid://82298098853202",
	calm = "rbxassetid://80792023358751", uneasy = "rbxassetid://130742072901296", scared = "rbxassetid://133618194231677",
}
-- UI kit switch (directive v8, 2026-11-12: back to frosted and cut glass). "glass" = the cut-glass kit (art/ui_cutglass, pd_ui_cutglass.py);
-- "notebook" = the Field Notebook kit (art/ui_notebook). Same sizes and 9-slice centres, so only image ids, fonts and a few tints change.
C.UI_KIT = "glass"
C.JELLY = { pink = "rbxassetid://85739250111728", white = "rbxassetid://96308516759180", gold = "rbxassetid://91957949410373", cyan = "rbxassetid://121204845426940", violet = "rbxassetid://122703295815465", mint = "rbxassetid://90912439822978" } -- 2026-11-17: back to the jelly font (the owner: one font that MOVES like slime, not a slime look; the slime atlases are in art/slime_*) -- atlases (Shared.JellyText; art/jelly_pink, art/jelly_white): white is tinted in the game
C.LOADING = { on = true, min = 3.8, fx = false, letters = { D = "rbxassetid://119229846658625", E = "rbxassetid://88990076140337", H = "rbxassetid://98463907893983", I = "rbxassetid://82999861599275", L = "rbxassetid://89334471615650", P = "rbxassetid://85810091721243", T = "rbxassetid://73466841626359", X = "rbxassetid://108569620578777" }, hot = { D = "rbxassetid://125445417585785", E = "rbxassetid://91606480238315", H = "rbxassetid://138133095659007", I = "rbxassetid://92663232761308", L = "rbxassetid://95212088310660", P = "rbxassetid://124844649926614", T = "rbxassetid://128425479289808", X = "rbxassetid://116475036727772" } } -- hot: the same letters in white, flashed over a letter as it lands (art/logo_white); letters: 3D jelly glass renders (art/logo_jelly, pd_logo_jelly.py); without them the screen draws blocky text; -- the neon logo screen (Shared.LoadingScreen): min = shortest time on screen, seconds
C.UI_GLASS = {
	skin = { panel = "rbxassetid://107362333346895", card = "rbxassetid://97918344127708", pill = "rbxassetid://100785510032276", dark = "rbxassetid://70950595988467", mint = "rbxassetid://93925321885220", pink = "rbxassetid://140273862199761", lilac = "rbxassetid://96564495859233", butter = "rbxassetid://119994477827781", sky = "rbxassetid://94891314200016", off = "rbxassetid://106098829622052", keycap = "rbxassetid://129609675881651", keycapDown = "rbxassetid://115458790332683", slot = "rbxassetid://86709658545679", tab = "rbxassetid://92640545104927", tabOn = "rbxassetid://115853552123041", ribbonPink = "rbxassetid://133120868888767", ribbonLilac = "rbxassetid://79353846907539", pillButter = "rbxassetid://116635405340383", pillLilac = "rbxassetid://128414825736563", pillMint = "rbxassetid://127653818797462", pillPink = "rbxassetid://119409823878812" },
	close = "rbxassetid://82947845510250", grid = "rbxassetid://138644514798393", ring = "rbxassetid://123134463370335", hex = "rbxassetid://96355459042389", hexOn = "rbxassetid://122116468937327", orbShell = "rbxassetid://110981679928997", orbLiquid = "rbxassetid://125297458947768",
	-- jelly glass icons (the user, 2026-11-12: "Remake all the icons so that they match" the jelly text): art/pd_icons_jelly.py, art/icons_jelly
	icon = { coin = "rbxassetid://92196422676011", gem = "rbxassetid://77790718651885", pick = "rbxassetid://100221251854996", bag = "rbxassetid://134315760920522", crew = "rbxassetid://115446778425417", surface = "rbxassetid://98558665254202", egg = "rbxassetid://75953715071502", star = "rbxassetid://96812548290936", dice = "rbxassetid://76722776808431", map = "rbxassetid://125063838536732", camp = "rbxassetid://74690957099951", chisel = "rbxassetid://116850157212580", hammer = "rbxassetid://123229214686905", lock = "rbxassetid://114345234007487", sonar = "rbxassetid://101967365317925", gear = "rbxassetid://90869371194922", shirt = "rbxassetid://113921980477914", pin = "rbxassetid://126971834287625", smile = "rbxassetid://96153527806074", chest = "rbxassetid://73255467314034", book = "rbxassetid://110279504694374", kiln = "rbxassetid://98109433476999", root = "rbxassetid://99811442154311", gift = "rbxassetid://109149036966379", home = "rbxassetid://105710167267015", trophy = "rbxassetid://104941326835882", stopwatch = "rbxassetid://121865265475226", cart = "rbxassetid://139471423477276", skull = "rbxassetid://100995778909610", spore = "rbxassetid://84908508282691", scroll = "rbxassetid://82632472015102", pouch = "rbxassetid://112799668553176", check = "rbxassetid://89311916019457", boot = "rbxassetid://111127056616885" }, -- 2026-11-18 icon pass: art/icons_jelly2 (coin, gem redone; the rest new)
	hud = { heart = "rbxassetid://71406730559168", torch = "rbxassetid://119604364931459", flare = "rbxassetid://119541594341245", calm = "rbxassetid://127238433319735", uneasy = "rbxassetid://89369816172315", scared = "rbxassetid://90983754050435" },
}
-- Dark smoked glass (the owner, 2026-11-13: "Try dark smoked glass kit"): the kit's surfaces (panel, card, pills, slot, tabs, key
-- caps) as dark glass (art/ui_smoked, pd_ui_smoked.py); PixelClient then turns dark text pale. false = the milky faces again.
C.UI_SMOKED = true
-- Jelly glass panels (directive v10, Gemini: "flat opaque plum slabs"): every big panel lets the blurred world show through
-- (`alpha` = how clear the panel image is), with a white gloss band on top (`gloss` = its clearness at the top edge) and a
-- violet glow at the bottom. nil = the solid smoked panels again.
C.UI_PANEL_GLASS = { alpha = 0.13, gloss = 0.7, card = 0.3, sheet = 0.4, -- card: clearness of cards inside a panel; sheet: of the forge and Soul Tree blueprint sheet
	 glow = Color3.fromRGB(190, 40, 220), glowAlpha = 0.55, edge = Color3.fromRGB(0, 240, 255) } -- edge: a thin cyan line of light along the bottom
-- Pet faces (plan phase A, 2026-11-13): eight jelly expressions shown on the front of a pet's head (art/icons_jelly/face_*.png, Shared.PetCompanion)
C.PET_FACE = { calm = "rbxassetid://80743924975214", curious = "rbxassetid://79722727461569", greedy = "rbxassetid://106422452389394", happy = "rbxassetid://94477177000895", hurt = "rbxassetid://113243353108898", proud = "rbxassetid://112309918157706", scared = "rbxassetid://136327735390863", sleepy = "rbxassetid://96201833706333" }
-- Playtime gifts (ServerScriptService.Retention; directive v9): seconds played today, what, how many. The ladder starts again each day (UTC).
C.GIFTS = { { 300, "coins", 150 }, { 600, "flares", 2 }, { 1200, "gems", 10 }, { 1800, "coins", 600 }, { 2700, "egg", 1 }, { 3600, "gems", 30 }, { 5400, "gems", 75 } }
-- Lantern Tether (the friends boost): with a friend in the server ore is worth `value` more; within `reach` studs of a friend in the caves
-- the torch burns `torch` slower; at most `max` friends count.
-- The Surface Refinery (ServerScriptService.Retention; directive v9): a furnace in town cracks one geode in the background in `secs`
-- seconds and pays the gems and coins a geode cracked by hand pays (C.CLAY.geodeGems, geodeGold). One job at a time.
C.HEAT = { secs = 2.4, period = 1.2, band = 0.09, late = 0.25, rebate = 0.05, life = 25 } -- v15 HEAT & BLOW at the forge: the gauge runs secs; a press is judged over the last `late` s; PERFECT pays rebate x the pickaxe's price; the token dies `life` s after the purchase (12 was too short: the story scenes reach their beat about 13 s in)
function C.heatAt(t) return 0.5 - 0.48 * math.cos(t * 2 * math.pi / C.HEAT.period) end -- the heat needle, 0..1, from cold (t = 0) through the gold middle twice a sweep
C.REFINE = { secs = 300, first = 45, stir = 5 } -- first: a player's first job only (saved count refineN), so the idle option is shown working in the first minutes (four tour grades flagged the 5 min wait)
C.TETHER = { value = 0.15, reach = 15, torch = 0.25, max = 5, luck = 0.1 }
-- Friends luck on eggs (the owner, 2026-11-14): each friend in the server makes Epic and better `luck` more likely (5 friends at
-- most); what those tiers gain, Common loses, so the six still add up to 100. The server rolls from this table and the odds
-- panel shows this same table for the friends who are here, so the odds a player reads are always the odds they get.
-- The Codex (Shared.CodexUI; directive v10): every ore banked and every pet hatched is kept for good (saved: profile field
-- `codex` = { ore = set of "layer.ore" keys, pet = set of names }; the directive's ask is taken as the owner's yes). Finding
-- `at` shares of all of them gives `luck` more Epic-and-better egg luck, added to the friends luck in C.eggOdds.
C.CODEX = { at = { 0.25, 0.5, 1 }, luck = { 0.05, 0.1, 0.2 } }
C.WEAK = { minOre = 2, period = 2.4, on = 0.9, aim = 9 } -- directive v13: weak-point glints on the better Perfect Strike veins (Shared.WeakPoint; the server checks the window, PixelServer). minOre 2: ore 3 veins play the Vein Rush, not the strike (Codex 2026-11-20)
-- Cave audio (directive v13 phase 2): our own synthesised sounds (audio/pd_cave_sfx.py, measured by audio/pd_audit.py), uploaded
-- 2026-11-20 (ids also in audio/sfx/cave/asset_ids.json and tools/uploads.json). Played by Shared.AudioManager.
C.CAVE_SFX = { basalt_flint = 84921392667065, clay_kiln_hum = 123955158842161, clay_scrape = 92154171621548, clay_squelch = 140158703989906, clink = 101209098651241, crystal_chime = 74127620664540, crystal_rift = 125624086521282, escape_drum = 134697388949994, glitter_shimmer = 117900817712827, golden_vein = 97252130730503, kiln_surge = 99815605558253, muspell_rumble = 126810641992799, root_thock = 130787438556087, rootholm_wind = 126857845349216, spore_storm = 103245606354260, stalker_skitter = 99162786453967, thump = 107950798985988, town_hearth = 101322104755967 }
function C.codexTotal()
	local n = 0
	for L = 1, C.OPEN_LAYERS do n += #C.LAYERS[L][4] end
	for _ in C.PETS do n += 1 end
	return n
end
function C.codexLuck(found)
	local share, luck = (tonumber(found) or 0) / C.codexTotal(), 0
	for i, a in C.CODEX.at do
		if share >= a then luck = C.CODEX.luck[i] end
	end
	return luck
end
function C.eggOdds(friends, extra) -- extra: more luck as a share (the Codex)
	local n = math.clamp(math.floor(tonumber(friends) or 0), 0, C.TETHER.max)
	local m, out, gain = 1 + C.TETHER.luck * n + math.clamp(tonumber(extra) or 0, 0, 1), {}, 0
	for i, t in C.RARITIES do
		local p = i >= 3 and t[2] * m or t[2]
		gain += p - t[2]
		out[i] = { t[1], p, t[3] }
	end
	out[1][2] -= gain
	return out
end
C.HOME = { hold = 3, cool = 300, still = 8 } -- the hearthstone: seconds to hold, seconds of cooldown, studs you may drift during the hold (ServerScriptService.Travel)
C.WHISTLE = { reach = 40, show = 8, cool = 30 } -- the pet whistle: studs it looks, seconds the pet marks the deposit, seconds until the next whistle
C.UI_GLASS.smoked = { card = "rbxassetid://123788880833023", keycap = "rbxassetid://95835076020654", keycapDown = "rbxassetid://89815334963402", panel = "rbxassetid://72244447259148", pill = "rbxassetid://114478649651852", pillButter = "rbxassetid://129725898810075", pillLilac = "rbxassetid://88609351576923", pillMint = "rbxassetid://116432339584212", pillPink = "rbxassetid://122269924739998", slot = "rbxassetid://120185081422888", tab = "rbxassetid://109809759223194", tabOn = "rbxassetid://118797628367631" }
-- Jelly and shine pieces (directive v9, 2026-11-13; art/pd_ui_jelly.py): buttons, currency pills and hex slots as glossy jelly with a dome shine.
-- UI_JELLY = false brings the cut-glass and smoked ones back.
C.UI_JELLY = true
-- Gumdrop (2026-11-18): our own small-text font, an image atlas (art/pd_gum_font.py, Shared.GumText). on = false gives the plain fonts back.
-- 2026-11-29 (vault Briefs/Native Typography and UI Layout Overhaul): off. The sprite letters rounded each glyph to whole pixels
-- (baseline jitter), had no kerning and painted outside their boxes; Shared.UiType draws every screen in native vector fonts now.
C.GUM = { on = false, body = "rbxassetid://102284460186875", gloss = "rbxassetid://94855332318137", flat = "rbxassetid://75055810101070" }
-- UI text look (2026-11-24, the owner: "rework UI and HUD to be a little more generic, use the font without the 3D effects"):
-- "jelly" = 3D jelly headlines, Gumdrop with its bevel and gloss, jelly bevel and dome shine on buttons;
-- "flat"  = Gumdrop flat everywhere (art/pd_gum_font.py --flat: a plain fill in a dark rim), headlines included, no button shine;
-- In Studio the workspace attribute DevUIText overrides it for A/B captures (spike/ui_text_ab.py).
-- "native" = real Roblox vector fonts in three roles (Shared.UiType: FredokaOne display, Nunito body, RobotoMono numbers); the
--            jelly words keep their API but draw as native text (2026-11-29, the native typography brief).
C.UI_TEXT = "native" -- was "flat", shipped 2026-11-24 after a counterbalanced blind A/B (spike/ui_text_ab.py, vault brief Generic UI Text AB)
function C.uiText()
	local v = game:GetService("RunService"):IsStudio() and workspace:GetAttribute("DevUIText")
	return (v == "jelly" or v == "flat" or v == "native") and v or C.UI_TEXT
end
C.UI_GLASS.jelly = { orbShell = "rbxassetid://91481062363506", butter = "rbxassetid://82722958965216", hex = "rbxassetid://87686358893136", hexOn = "rbxassetid://75293938644821", lilac = "rbxassetid://83610146800339", mint = "rbxassetid://80108985332313", off = "rbxassetid://134880782343072", pill = "rbxassetid://127721842367915", pillButter = "rbxassetid://99208125217300", pillLilac = "rbxassetid://123145393975518", pillMint = "rbxassetid://135134308692883", pillPink = "rbxassetid://77519248895436", pink = "rbxassetid://130777996955576", sky = "rbxassetid://106257324109473" } -- 2026-11-18: the lit gel skins v2 (art/pd_ui_gel.py, art/ui_gel); v1 ids in art/ui_jelly/asset_ids.json
-- Matte skins (2026-11-24, the owner chose "matte skins" for a more generic HUD; art/pd_ui_gel.py --matte): the same shapes and sizes
-- without the gel lighting. UI_SKIN = "gel" brings the lit gel back; in Studio the workspace attribute DevUISkin overrides it.
C.UI_GLASS.matte = { butter = "rbxassetid://136414650799475", hex = "rbxassetid://74680033100001", hexOn = "rbxassetid://106432657926747", lilac = "rbxassetid://122051332561298", mint = "rbxassetid://139076334891726", off = "rbxassetid://90498895482853", pill = "rbxassetid://100818639608952", pillButter = "rbxassetid://77045514903242", pillLilac = "rbxassetid://86437460178660", pillMint = "rbxassetid://86959798934109", pillPink = "rbxassetid://132395294439907", pink = "rbxassetid://75266121371292", sky = "rbxassetid://94086720527672" }
-- Explorer's Brass kit (Master Design Overhaul v2, Phase 1, 2026-12-01; board art/design_v2/ui_v2_board.html, sprites art/pd_ui_v2.py
-- -> art/ui_brass and art/ui_v2, ids in their asset_ids.json): riveted brass bezels round carved slate, the same kinds, pixel sizes
-- and slices as the matte kit, so every pill, button, panel, card, tab, ribbon, key cap and tool slot changes with no layout code.
-- UI_BRASS holds the new pieces (astrolabe, strike ring, needle, hub, lantern, flame, faceted heart) that BrassHUD and DiegeticHUD use.
C.UI_GLASS.brass = { butter = "rbxassetid://110453650935063", card = "rbxassetid://72321960655326", close = "rbxassetid://116846037587228", dark = "rbxassetid://87050418437367", hex = "rbxassetid://130445535031087", hexOn = "rbxassetid://109908798141463", keycap = "rbxassetid://127568902267938", keycapDown = "rbxassetid://81846176122069", lilac = "rbxassetid://138104222970499", mint = "rbxassetid://133094205459539", off = "rbxassetid://81912243985308", panel = "rbxassetid://121684799821310", pill = "rbxassetid://76979850314877", pillButter = "rbxassetid://79177920636964", pillLilac = "rbxassetid://92799774555965", pillMint = "rbxassetid://85310362835301", pillPink = "rbxassetid://122261705073018", pink = "rbxassetid://131585011225367", ribbonLilac = "rbxassetid://118468211114106", ribbonPink = "rbxassetid://129687167024661", sky = "rbxassetid://112195273486403", slot = "rbxassetid://78029259349630", tab = "rbxassetid://91630468457440", tabOn = "rbxassetid://119154518898716" }
C.UI_BRASS = { astrolabe = "rbxassetid://86969874319067", badge = "rbxassetid://124551685930303", flame = "rbxassetid://82054082611408", glow = "rbxassetid://109990209638440", heartEmpty = "rbxassetid://100480875134098", heartFull = "rbxassetid://84518711869262", heartRim = "rbxassetid://136900001564545", hub = "rbxassetid://85983275740665", lantern = "rbxassetid://139134064103790", needle = "rbxassetid://80558534636015", page = "rbxassetid://123062810737427", rivet = "rbxassetid://81964920040682", seal = "rbxassetid://120308345886653", strikeRing = "rbxassetid://94066782651508" }
C.UI_BRASS.glint, C.UI_BRASS.starfield = "rbxassetid://85399935707177", "rbxassetid://115350785523238" -- the ore glint star and the Soul Tree sky (art/pd_ui_cracks.py)
C.UI_BRASS.crack = { left = "rbxassetid://81295236841006", right = "rbxassetid://129685432332115", top = "rbxassetid://98013559175845", bottom = "rbxassetid://70913220467367" } -- the death screen's glass cracks, one sprite per edge (art/pd_ui_cracks.py)
-- World decals and textures that replace part-built surface detail (Roblox Build Conventions 2026-12-01; art/pd_world_decals.py,
-- ids in art/world_decals/asset_ids.json): the camp safe ring, the shrine murals, the Chronicle runes, the lake grate, tent stripes, banner hearts
C.WORLD_DECAL = { campRing = "rbxassetid://103095666320346", mural = { "rbxassetid://91889851914161", "rbxassetid://81674671516898", "rbxassetid://109523392597696" }, chronicleRunes = "rbxassetid://98465540319037", grate = "rbxassetid://128994906560409", tentStripes = "rbxassetid://105529444557645", bannerHeart = "rbxassetid://102722303154093", bulbs = "rbxassetid://132516910587093" }
-- the Phase 2 loading diorama (Master Design Overhaul v2, 2026-12-01; art/pd_loading.py -> art/loading, ids in its asset_ids.json):
-- LoadingScreen stacks these images behind the logo and the ore cart on the rail is the progress; nil = the plain plum backdrop
C.LOADING.diorama = { back = "rbxassetid://100806213757034", cart = "rbxassetid://82668293262825", chain = "rbxassetid://110142288026929", crystalAmethyst = "rbxassetid://74589437277034", crystalCyan = "rbxassetid://85087832784142", crystalMint = "rbxassetid://108310820419994", miner = "rbxassetid://100569729076713", pet = "rbxassetid://114543621222155", roots = "rbxassetid://84204916384603", strata = "rbxassetid://100539029524690", lantern = C.UI_BRASS.lantern, flame = C.UI_BRASS.flame, glow = C.UI_BRASS.glow }
C.LOADING.mine = false -- the diorama's cart does the mining now
-- the Field Atlas look (overhaul v2 Phase 1): every big panel is a leather-bound page with brass corner guards (art/pd_ui_v2.py
-- atlas_page, same 200 px slot and slice as the panel skin); the riveted brass plate stays for HUD trays (UI_BRASS.plate)
C.UI_BRASS.plate, C.UI_GLASS.brass.panel = C.UI_GLASS.brass.panel, "rbxassetid://82376738196429"
C.UI_SKIN = "brass"
function C.uiSkin()
	local v = game:GetService("RunService"):IsStudio() and workspace:GetAttribute("DevUISkin")
	return (v == "gel" or v == "matte" or v == "brass") and v or C.UI_SKIN
end
if C.uiSkin() == "matte" then for k, v in C.UI_GLASS.matte do C.UI_GLASS.jelly[k] = v end end
if C.uiSkin() == "brass" then -- the brass skins win in every table the client reads (skin, then smoked, then jelly); panels are solid again
	for _, t in { C.UI_GLASS.skin, C.UI_GLASS.smoked, C.UI_GLASS.jelly } do
		for k, v in C.UI_GLASS.brass do t[k] = v end
	end
	C.UI_GLASS.close, C.UI_GLASS.hex, C.UI_GLASS.hexOn, C.UI_GLASS.ring = C.UI_GLASS.brass.close, C.UI_GLASS.brass.hex, C.UI_GLASS.brass.hexOn, C.UI_BRASS.astrolabe
	C.UI_PANEL_GLASS, C.UI_DEEP = nil, Color3.fromRGB(14, 10, 20)
end -- every reader takes the skins from UI_GLASS.jelly
-- Unified matte icons (Master Directive v16 phase 2, art/pd_icons_matte.py -> art/icons_matte, ids in art/icons_matte/asset_ids.json):
-- one keyline, one 4-step value ramp, tools at 45 degrees; they replace the jelly icons, HUD pills and pet faces while ICON_SET is
-- "matte" ("jelly" brings the 2026-11-18 set back)
C.ICON_SET = "matte"
C.ICON_MATTE = { icon = { coin = "rbxassetid://105532739077656", gem = "rbxassetid://79663005989471", pick = "rbxassetid://86631147206904", bag = "rbxassetid://109651047798158", crew = "rbxassetid://91951067864461", surface = "rbxassetid://81139909075473", egg = "rbxassetid://140345950361916", star = "rbxassetid://122434372175753", dice = "rbxassetid://127978032339376", map = "rbxassetid://106344220016818", camp = "rbxassetid://137894197513048", chisel = "rbxassetid://86735302163326", hammer = "rbxassetid://82817415789775", lock = "rbxassetid://123841022220164", sonar = "rbxassetid://139739679871684", gear = "rbxassetid://123856712629620", shirt = "rbxassetid://130656678351423", pin = "rbxassetid://76202967760240", smile = "rbxassetid://71649086560274", chest = "rbxassetid://113676869372368", book = "rbxassetid://120442288479722", kiln = "rbxassetid://80687272988182", root = "rbxassetid://128320875887546", gift = "rbxassetid://89810476427570", home = "rbxassetid://137829421790853", trophy = "rbxassetid://129735078248570", stopwatch = "rbxassetid://125790390306214", cart = "rbxassetid://88812753725191", skull = "rbxassetid://88828910604162", spore = "rbxassetid://106763473059364", scroll = "rbxassetid://117305947523559", pouch = "rbxassetid://99548908728342", check = "rbxassetid://106737904177853", boot = "rbxassetid://130627660599590" },
	hud = { heart = "rbxassetid://127651030665786", torch = "rbxassetid://104396515617632", flare = "rbxassetid://78186969269588", calm = "rbxassetid://82411694778689", uneasy = "rbxassetid://103143715944201", scared = "rbxassetid://131296092816447" },
	face = { calm = "rbxassetid://107281201136805", curious = "rbxassetid://137644286675755", greedy = "rbxassetid://107639445738846", happy = "rbxassetid://71649086560274", hurt = "rbxassetid://72459226858482", proud = "rbxassetid://109002983843172", scared = "rbxassetid://136207295975778", sleepy = "rbxassetid://109546011182281" } }
if C.ICON_SET == "matte" then
	for k, v in C.ICON_MATTE.icon do C.UI_GLASS.icon[k] = v end
	for k, v in C.ICON_MATTE.hud do C.UI_GLASS.hud[k] = v; C.HUD_ICON[k] = v end
	for k, v in C.ICON_MATTE.face do C.PET_FACE[k] = v end
end
if C.UI_KIT == "glass" then for k, v in C.UI_GLASS.hud do C.HUD_ICON[k] = v end end
C.EGG_COINS = 75
-- the Egg Altar in the caves (playtest 2: "rarer ones should be found in caves ... players will need to roll for them"; board PT2_Eggs).
-- Coins only, odds shown on the altar; each egg hatches on the spot from its rarity up. Guaranteed Obsidian within `pity` rolls.
C.ALTAR = { cost = 150, pity = 10, eggs = {
	{ "Crystal", 60, 2, Color3.fromRGB(150, 210, 245) }, -- name, odds %, lowest rarity index it can hatch (C.RARITIES), colour
	{ "Gold", 30, 3, Color3.fromRGB(255, 205, 80) },
	{ "Obsidian", 10, 4, Color3.fromRGB(80, 62, 110) },
} } -- a starter egg from Maribel's stall (playtest 2: cheap eggs in town, rarer ones in the caves)
-- gem packs for Robux (ServerScriptService.Shop): id = the Developer Product id from the Creator Dashboard; 0 = not created yet
-- (the pack shows SOON). Prices are a proposal for the owner to set.
C.GEM_PACKS = { { gems = 40, robux = 49, id = 0 }, { gems = 120, robux = 129, id = 0 }, { gems = 320, robux = 299, id = 0 } }

-- Night Shaft (spec 5.7): your crew keeps digging while you are away; a report waits when you come back
C.NIGHT_CAP = 8 * 3600 -- seconds counted at most
C.NIGHT_MIN = 120 -- no report for shorter breaks
C.NIGHT_RATE = 0.5 -- gold per minute for each point of crew dig power per second

-- Cameras: bird's-eye follow camera in the camp, first person in the mine
C.CAM_FOV = 50
C.CAM_DIST = 46 -- studs from the player
C.CAM_PITCH = math.rad(52) -- looking down
C.CAM_YAW = 0 -- fixed: the camera sits south of the player looking north (toward the stations)
C.FP_FOV = 80



-- Caves (cave exploration rework; vault Projects/Pixel-_/Briefs/Cave Exploration Rework.md and Cave Rework Reference Board)
C.CAVES_ON = true -- the lift goes to the shared caves; false brings back the private block mines
C.TORCH = { time = 300, range = 38, minRange = 16 } -- range 32 to 38 in directive v14 (tour grade: past 10-15 studs the cave went muddy); -- minRange 8 to 16 on 2026-11-11: a Gemini A/B of the burnt-out torch (Overnight/judge/torch_ab.jpg) gave 8 studs readability 3 and mood 7, 16 studs readability 6 and mood 7, 22 studs readability 8 and mood 3.
-- full light to the dimmest glow in 5 minutes (the user, 2026-11-08); wooden torch radius 18 studs (LGT-02). range 26 to 32 on 2026-11-10 night: the light now hangs 2.5 studs behind the head, and Gemini could not read the far end of the bridge
-- the minecart escape on the ride up (MinecartEscape): track length (studs), base speed (studs/s), coin bonus range;
-- the server pays only when the run took at least dist / (speed * 1.6) seconds (every boost stacked the whole way)
C.ESCAPE = { dist = 1050, speed = 30, top = 1.45, bonus = { 10, 40 } } -- top: the speed wave's peak multiplier (playtest 2 runner redesign); the server's time check uses it
-- The town's arrival fill (Shared.TownFill): the engine needs seconds to build the lamps' light after a join or a return from
-- the caves; until then a warm ambient of this colour stands in. joinHold / hold: seconds at full strength after a join / a
-- return; fade: seconds to fade out.
C.TOWN_FILL = { color = Color3.fromRGB(210, 158, 110), cave = Color3.fromRGB(175, 180, 150), joinHold = 16, hold = 8, fade = 5 } -- cave: the same for the caves
-- Crystal Resonance Chimes in the Clay Caves hall (Shared.CrystalChimes, server in ClayCaves; directive v10): strike the three
-- crystals in the order the server shows within `secs` seconds for `gold` coins; then they are still for `every` seconds
-- (10 s after a wrong crystal).
C.CHIMES = { gold = 90, every = 600, secs = 10 }
-- Geode Timing Crack (Shared.GeodeCrack, server in Retention; directive v10): a geode on Bolt's anvil in town, a ring that
-- closes in on its seam, one press. The ring waits `open` seconds, then shrinks from the full size to nothing in `shrink`
-- seconds; the seam is at `seam` of the full size. The server judges the press on its own clock: within `perfect` seconds of
-- the seam pays the top of a geode's gems plus one, within `good` a geode's usual pay, anything else (or no press in `till`
-- seconds) one gem and half the coins. `late`: seconds of lag a press may have.
C.CRACK = { open = 0.5, shrink = 1.4, seam = 0.3, perfect = 0.12, good = 0.3, late = 0.14, till = 3 }
function C.crackAt(t0) return t0 + C.CRACK.open + C.CRACK.shrink * (1 - C.CRACK.seam) end -- the server time the ring is on the seam
-- Trophy cases at the Trophy House (Shared.Trophies; vault Briefs/Trophy Cases (2026-11-14)): key, the name on the plaque, how
-- to earn it. The boss keys are the saved tips a boss win already sets (gate1, gate2); a pet key is a Mythic or Secret pet
-- this player has ever hatched (saved: profile field `rare`, a set of pet names; the owner's yes, 2026-11-14).
C.TROPHIES = { { "gate1", "ROOT WARDEN", "BEAT THE ROOT WARDEN" }, { "gate2", "KILN GOLEM", "BEAT THE KILN GOLEM" }, { "Ouro", "OURO", "HATCH A MYTHIC PET" }, { "Ninering", "NINERING", "HATCH A SECRET PET" } }
-- The crew ride (vault Briefs/Group Cart Escape (2026-11-14 plan), step 1): up to `max` players board Camp 1's cart within `wait`
-- seconds and ride up together; the driver (seat 1) plays the escape, the others watch it from their seats. mult[n]: the bonus
-- of a crew of n, paid to each rider. seats: x and z of each seat in the cart (studs; the front is -z).
C.CREW = { wait = 20, max = 4, mult = { 1, 1.25, 1.5, 1.75 }, seats = { { 0, -0.5 }, { -0.75, 0.8 }, { 0.75, 0.8 }, { 0, 1.6 } } }
-- Step 2, jobs by seat for a crew of 2, 3 and 4. The driver leans. A lookout's jump and duck move the whole cart (the driver
-- then only leans). A stoker presses when a needle that sweeps a bar is inside a gold zone: each hit adds `hit` steam (0 to 1),
-- a miss takes `miss`, steam leaks `decay` a second, and the cart runs at `slow` of its speed with no steam and `fast` with
-- full steam. The server judges every press on its own clock (the needle and the zone are the same sums on both sides):
-- period = seconds for the needle to cross and come back, zone = its width (the bar is 1 wide), late = seconds of lag a
-- press may have, cool = least seconds between two presses.
C.CREW.jobs = { [2] = { "driver", "stoker" }, [3] = { "driver", "lookout", "stoker" }, [4] = { "driver", "lookout", "stoker", "tail" } }
C.CREW.stoke = { period = 2, zone = 0.24, late = 0.14, cool = 0.35, hit = 0.25, miss = 0.1, decay = 0.07, slow = 0.9, fast = 1.12 }
-- Step 3. Flares: the tail seat (the stoker when there is no tail) throws them at the Gloom: `stock` a run, `cool` seconds
-- apart, each pushes the Gloom back by `push` of the gap (a BONK lets it gain 0.35, so two flares answer one BONK); with a crew
-- the Gloom falls back by itself at only `slowGloom` of its solo rate. Crew moments: at these shares of the way the driver's
-- cart calls a move for ALL riders (lean left, lean right or duck); everyone has `window` seconds (+ `late` of lag); all in
-- time gives `boost` boosts and `coins` more bonus, one late rider only a wobble.
-- Step 4: the first crew ride of a day pays `gem` gems to each rider (saved: profile field crewDay, the day it was last paid;
-- the owner's yes, 2026-11-14).
C.CREW.gem = 1
C.CREW.flare = { stock = 8, cool = 1.5, push = 0.175, slowGloom = 0.5, creep = 0.04 } -- creep: a crew's Gloom also gains this share a second, so its meter moves and flares matter (Gemini full1122d: frozen at 30 m)
C.CREW.beads = { n = 8, first = 4, every = 3.5 } -- directive v13: the tail's gold beads hang on this schedule of ride seconds; the server takes each bead id once near its time (Codex 2026-11-20)
C.CREW.moment = { at = { 0.35, 0.75 }, window = 1.6, late = 0.25, boost = 2, coins = 3 }
function C.stokeAt(t0, t) -- where the needle is (0 to 1) at server time t in a run that began at t0
	local u = ((t - t0) / C.CREW.stoke.period) % 1
	return u < 0.5 and u * 2 or 2 - u * 2
end
function C.stokeZone(seed, hits) -- the left edge of the gold zone after `hits` hits: it moves with every hit
	return Random.new(seed + hits * 7919):NextNumber(0.05, 0.95 - C.CREW.stoke.zone)
end
-- swimming in the grotto lake (CaveSwim): seconds of air, seconds to refill, swim / rise / sink speeds (studs/s), and the share of
-- the unbanked ore lost when you pass out (the same rule as a gloomling catch)
C.SWIM = { air = 14, refill = 2.5, speed = 12, rise = 9, sink = 1.2, loss = 0.25 }
-- cave mining loops (vault Briefs/Cave Mining Loops (2026-11-19)): echo taps on walls, vein chains, the Root Pulse
C.ECHO = { reach = 10, radius = 26, cool = 0.6, show = 4 } -- client only: studs to the tapped wall, studs counted round it, seconds
C.VEIN = { radius = 16, max = 4, chunks = 2 } -- a flawless extraction pops up to max same-ore deposits within radius, chunks ore each
C.PULSE = { on = true, every = 180, warn = 15, loss = 0.15, safe = 40, glow = 6 } -- seconds, share of unbanked ore lost, studs from a camp landing that are safe
-- the Gloom (ServerScriptService.Gloom): HP, damage per BONK, share of unbanked ore lost when caught, golden shield seconds, flares
-- per dive and their reach, creep speed at UNEASY and SCARED (studs/s; you walk 16), BONK reach, daze after a BONK, seconds
-- between spawns
-- the Root Warden at Camp 1's Deep Gate (ServerScriptService.Boss): the pickaxe tier you must hold (6 = Rootheart), knots to
-- crack, the knots' Perfect Strike (zone degrees, needle period, PERFECTs out of 3 to crack one), the slam (wind-up seconds,
-- reach in studs, HP it costs), how far you may walk off, and the reward
C.BOSS = { needTier = 6, knots = 3, zone = 13, period = 0.85, perfects = 2, windup = 1.1, slamReach = 22, slamHit = 45, leash = 34, gold = 500, gems = 15 } -- slam and reward as the user's directive of 2026-11-10 set them (were 34 HP, 25 gems)
-- the Kiln Golem in the Clay Caves hall (boss 2, same fight; needs tier 12, the Titan Hammer)
-- the bosses' floor attacks (ServerScriptService.Boss): the sweep lane's width, warning time and damage; the rings' radii from the boss, band width,
-- warning time, seconds between rings and damage. Safe from the rings: closer than 5.5, 8.5 to 12.5, 15.5 to 19.5, beyond 22.5 studs.
C.BOSS_ATK = { sweepW = 8, sweepWind = 1.5, sweepHit = 30, rings = { 7, 14, 21 }, ringW = 3, ringWind = 1.6, ringGap = 0.7, ringHit = 30 }
C.BOSS2 = { needTier = 12, knots = 3, zone = 11, period = 0.75, perfects = 2, windup = 1.0, slamReach = 24, slamHit = 45, leash = 40, gold = 1500, gems = 30 }
C.GLOOM = { clay = { speed = 11, cone = 0.45, see = 80 }, hp = 100, hit = 34, loss = 0.25, shield = 5, flares = 2, flareRange = 30, speed = { 5.5, 8 }, reach = 2.8, stun = 1.5, spawnGap = 6, grab = 3, warn = 0.8 }
-- cave events (ServerScriptService.CaveEvents): the roots' warning time, the first spore storm after server start, the gap
-- between storms, a storm's length (all seconds) and what a flawless extraction pays during one
C.EVENTS = { rootsWarn = 120, sporeFirst = 240, sporeEvery = 600, sporeLen = 180, sporeMult = 1.5, surgeFirst = 420, surgeEvery = 900, surgeLen = 120, goldFirst = 480, goldEvery = 1800, goldLen = 300, goldZone = 2, riftFirst = 660, riftEvery = 1200, riftLen = 600, riftValue = 3 } -- rift*: the Crystal Rift: every 20 minutes for 10, ore mined in the Clay Caves is worth 3 times as much -- gold*: the Golden Vein Surge: every 30 minutes for 5, the Perfect Strike zone is twice as wide -- surge*: the Kiln Surge of the Clay Caves (CaveEvents) -- directive v13: the first Golden Vein Surge at 8:00 and the first Crystal Rift at 11:00, inside a first 10-minute session (Roblox Creator Rewards count 10 minutes)
-- the Clay Caves hall (ServerScriptService.ClayCaves, Shared.ClayClient): the two mesa heights in studs, a jar's cooldown per
-- player (s), its coins, the odds of a relic shard, the least seconds a fossil takes to brush and its gems (once ever), the
-- steam launch speed (studs/s; 150 rises about 57 studs) and the glide's fall speed
C.CLAY = { mesa = { 40, 50 }, jarEvery = 600, jarGold = { 15, 40 }, shardOdds = 0.3, brushMin = 4, fossilGems = 3, launch = 150, glideFall = 14, eggCost = 120, echoTaps = 4, echoGold = { 20, 12 }, echoEvery = 600, geodeOdds = 0.2, geodeGems = { 2, 4 }, geodeGold = 30 } -- eggCost: the Kiln Keeper's egg (the altar in the caves rolls for 150)
C.SECRET_GEMS = 10 -- the chest on the secret ledge under the chasm bridge (once per player, ever)
-- Cave rock: false = Roblox's plain Slate, true = the glossy mottled "PixelCaveRock" variant of the glass pass. Off since
-- 2026-11-10 night: in a Gemini A/B of the same view the variant scored readability 3, mood 4, style fit 2 and plain Slate
-- 6, 7, 5 (the blotches read as false edges; Overnight/agy/20261110_222035_floor_ab.md). Set true to get the old look back.
C.CAVE_ROCK_VARIANT = false
-- Boon shrines (ServerScriptService.BoonShrine, Shared.BoonUI): the rune of a hidden cave shrine offers two of these, once per
-- shrine per dive; nothing is saved. shield = seconds of golden shield. list: name, the line on the card.
C.BOON = { shield = 30, order = { "flare", "shield", "wind" }, list = {
	flare = { "Spare Flare", "One more flare for this dive" },
	shield = { "Golden Shield", "The Gloom cannot touch you" }, -- the card's tag already says 30 SECONDS (Gemini v14p1_r2)
	wind = { "Second Wind", "Full hearts and a fresh torch" },
} }
-- Soul Tree (ServerScriptService.SoulTree, Shared.SoulTreeUI; brief: vault Briefs/Soul Tree (2026-11-11).md): gloomlings
-- flattened by a flare drop Gloom Shards (at most perHour an hour); at Camp 1's campfire they buy ranks. each = the gain per rank.
-- on = false since it was built (2026-11-11): the feature adds a saved field (profile.Data.soul). While false, nothing is read,
-- written or shown. Turn it on only together with the decision to keep that field.
C.SOUL_TREE = { on = true, perHour = 12, order = { "hide", "flare", "shield" }, nodes = {
	hide = { name = "Thick Hide", text = "Gloomlings hit 8 softer", max = 3, cost = { 3, 6, 10 }, each = 8, unit = " HP softer" },
	flare = { name = "Spare Flare", text = "+1 flare each dive", max = 2, cost = { 4, 9 }, each = 1, unit = " more" },
	shield = { name = "Long Shield", text = "+2 s golden shield", max = 3, cost = { 3, 6, 10 }, each = 2, unit = " s longer" },
} }
C.CAVE_FLOOR_RIMS = false -- soft peach rims on floor edges that drop away (CaveBuilder). Built and tested 2026-11-11; Gemini: do not ship as built (too many rims, a wall outline). Set true to see them.
C.CAMP_RING = 8.6 * 4 -- Camp 1's safe ring radius in studs (CaveBuilder ringR): inside it the torch relights and fear clears
C.CAVE_ORIGIN = Vector3.new(-3000, 0, 0) -- far from the hub and the old mines, above FallenPartsDestroyHeight (-500)
C.CAVE2_ORIGIN = Vector3.new(-3000, 0, 1200) -- Camp 2 (Clay Caves), clear of Camp 1's caves (z -56..252); the camp is not built yet
-- Cave v2 (2026-11-18, ServerScriptService.CaveV2: layer 1 as a real cave). false: preview only, built on demand at CAVE_V2_ORIGIN; the live caves stay CaveBuilder.
C.CAVE_V2, C.CAVE_V2_ORIGIN = true, Vector3.new(-3000, 0, -1300)
C.CAVE_WEDGES = true -- overhaul v2 Phase 4: CaveV2's macro rock wedges over the voxel walls of layer 1, with the grove shaft and the cathedral rimstone (the loose root piece was the roots builder, fixed 2026-12-01)
C.CAVE_V2_L2 = true -- in progress (2026-11-19): Cave v2 layer 2 carved round the Clay Caves hall, doors in its side walls
C.CAMPS = { { origin = C.CAVE_ORIGIN, ring = C.CAMP_RING }, { origin = C.CAVE2_ORIGIN, ring = C.CAMP_RING } }
function C.campAt(pos) -- which camp's safe ring holds this position (1 or 2), or nil
	for i, c in C.CAMPS do
		if Vector2.new(pos.X - c.origin.X, pos.Z - c.origin.Z).Magnitude < c.ring and math.abs(pos.Y - c.origin.Y) < 30 then return i end
	end
	return nil
end
C.RADAR_HEADING_UP = true -- true: the cave radar turns with you (ahead is up, N rides the rim); false: north is always up. Gemini A/B 2026-11-11 (same view, facing south): heading-up 8, 7, 6 against north-up 3, 3, 5 for turning toward camp, matching the tunnels and clutter
C.MAP_VIEW = 160 -- studs across the cave minimap (HUD-01); floors show once your torchlight reaches them (fog of war)
-- Ore deposits (stage 4, refs ORE-01/02, EXT-01/02, board artboard CaveUI): crystal clusters hidden against cave walls,
-- a starburst glint every `glint` seconds. The cave piece sets the layer (deeper pieces hold later layers), depth raises
-- the rare odds. Common and uncommon ore play Perfect Strike, rare ore plays Vein Rush. The server decides all loot.
C.DEEP_RUN = { minLayer = 2, steps = { { 3, 1.1 }, { 6, 1.25 }, { 10, 1.5 } } } -- deep-run streak (overnight directive 2026-12-01, P2.3): deposits in a row below layer 1 without banking, and the ore multiplier they earn; a bank or a loss resets it
function C.deepRunMult(n) local m = 1 for _, st in C.DEEP_RUN.steps do if n >= st[1] then m = st[2] end end return m end
C.DEPOSIT = {
	layer = { tunnel = 1, squeeze = 1, chasm = 2, grotto = 2, mush = 3 }, -- C.LAYERS index per cave theme
	rare = 0.16, rareDeep = 0.2, uncommon = 0.34, -- ore3 chance (+rareDeep at 40 studs down), then ore2 chance
	spacing = 18, max = 40, reach = 10, glint = 3, -- studs apart, per cave, prompt distance, seconds between glints
	strikes = 3, chunks = 1, bonus = 1, strikePeriod = 1.0, arc = 15, -- Perfect Strike: swings, ore per swing, extra ore per PERFECT, needle turn (s), gold arc (deg)
	rush = { 8, 12 }, rushChunks = 4, rushBeat = 1.0, -- Vein Rush: beats, base ore, seconds per beat
	regrow = 420, -- seconds until a deposit you mined grows back for you (roadmap i75: inside the hour)
	shrines = { count = 3, minDist = 90, regrow = 3600, gold = 60, gems = 2 }, -- hidden shrines: how many, studs from camp at least, per-player regrow, coins (x3 per layer), gems
	coop = { window = 20, mult = 1.5 }, -- two players on the same deposit within 20 s: both get x1.5 ore
	nests = { count = 3, minDist = 60, regrow = 3600 }, -- egg nests in quiet nooks (playtest 2): free, once an hour per player
	gilded = { count = 2, every = 300, mult = 2, gems = 1 }, -- gilded veins: how many at a time, seconds between picks, ore x, extra gems
	frenzy = { deposits = 3, window = 60, time = 20, mult = 1.5 }, -- three deposits inside a minute: x1.5 ore for 20 s
	grades = { { "FLAWLESS", 0, 2, 3 }, { "PRISTINE", 1, 1.5, 2 }, { "STANDARD", 3, 1, 1 }, { "CHIPPED", math.huge, 0.5, 0 } }, -- name, most slips, ore multiplier, stars
}
-- Cave lighting preset, applied by the client on entering the caves and undone at camp. From the lighting video the user sent
-- (https://www.youtube.com/watch?v=adgCWET34rU): realistic style, tinted ambient so shadows keep colour, low diffuse, punchy
-- contrast with a subtle tint, a small low-threshold bloom so glows read as colour, a light depth of field for big halls.
C.CAVE_LIGHT = {
	Lighting = { LightingStyle = Enum.LightingStyle.Realistic, Ambient = Color3.fromRGB(40, 32, 60), OutdoorAmbient = Color3.fromRGB(34, 27, 54), Brightness = 0, EnvironmentDiffuseScale = 0.13, EnvironmentSpecularScale = 1, ExposureCompensation = 0.2, ShadowSoftness = 0.15 }, -- specular 0.85: the wet rock and glass ores reflect (glass pass) -- playtest 2: was 40,30,64 / 36,28,60 / 0.15 / 0.25, too bright for a cave; 2026-11-10: 28,22,40 / 24,18,36 / 0.08 / 0.05 left the tunnels and gloomlings black outside the torch (loop review), lifted part of the way back; 50,39,74 / 0.32 / fog 0.37 graded as a flat lavender room (Gemini), do not go there
	Atmosphere = { Density = 0.42, Offset = 0, Color = Color3.fromRGB(52, 36, 86), Decay = Color3.fromRGB(26, 16, 46), Glare = 0, Haze = 0.8 },
	Bloom = { Intensity = 0.55, Size = 22, Threshold = 0.95 }, -- was 0.7 / 30: neon and lit floors smeared into glare (VFX note 2026-11-08)
	ColorCorrection = { Brightness = 0.03, Contrast = 0.2, Saturation = 0.12, TintColor = Color3.fromRGB(240, 230, 255) },
	DepthOfField = { FarIntensity = 0.22, FocusDistance = 36, InFocusRadius = 40, NearIntensity = 0 },
}

return C

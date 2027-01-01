-- spts.lua (SPTS Unified Hub)
-- Self-caching bootstrap: compiles and runs the embedded source, and only
-- then refreshes spts_cache.lua / SPTS_Source, so a broken build can never
-- poison the re-exec cache.
local __SPTS_SRC = [===[
-- Section: 00-bootstrap - bootstrap gate, service handles, LocalPlayer wait
if not game:IsLoaded() then game.Loaded:Wait() end
local TARGET_PLACE_ID = 2202352383
local env = (type(getgenv) == "function" and getgenv()) or _G
if type(env) ~= "table" then env = _G end
if type(env.SPTS_Cleanup) == "function" then
 local okCleanup, cleanupErr = pcall(env.SPTS_Cleanup, true)
 if not okCleanup then warn("[SPTS] Previous instance cleanup failed:", cleanupErr) end
 env.SPTS_Cleanup = nil
end
env.SPTS_DataModel = game
env.SPTS_LoadGen = (tonumber(env.SPTS_LoadGen) or 0) + 1
if game.PlaceId ~= TARGET_PLACE_ID then return end
local Svc = {
 Players = game:GetService("Players"),
 ReplicatedStorage = game:GetService("ReplicatedStorage"),
 HttpService = game:GetService("HttpService"),
 TeleportService = game:GetService("TeleportService"),
 UserInputService = game:GetService("UserInputService"),
 RunService = game:GetService("RunService"),
 GuiService = game:GetService("GuiService"),
 StarterGui = game:GetService("StarterGui"),
 VirtualUser = game:GetService("VirtualUser"),
 Lighting = game:GetService("Lighting"),
 CoreGui = game:GetService("CoreGui"),
 Workspace = game:GetService("Workspace"),
 CollectionService = game:GetService("CollectionService"),
}
pcall(function() Svc.VirtualInputManager = game:GetService("VirtualInputManager") end)
local LocalPlayer = Svc.Players.LocalPlayer
while not LocalPlayer do task.wait(0.05); LocalPlayer = Svc.Players.LocalPlayer end
local loadStartTick = os.clock()
-- Section: 01-constants - target place constants, stat/monster config, suffix tables
local Const = {
 FLOAT_SPEED = 4320,
 FLIGHT_SPEED_MULT = 4,
 HOVER_CLEARANCE = 32,
 SAFE_RADII = { 2400, 3200, 4500 },
 MAP_EDGE_BOUNDS = { minX = -4500, maxX = 2550, minZ = -3850, maxZ = 3350, safeY = 600, skyY = 16300 },
 CONFIG_FILE = "spts_config.json",
 WEBHOOK_FILE = "spts_webhook.txt",
 REMOTE_FILE = "spts_discord_remote.json",
 HOP_FILE = "NotSameServers.json",
 BV_NAME = "SPTS_FloatBV",
 GUI_NAME = "SPTS_UnifiedGui",
 DEFAULT_REEXEC_URL = "", -- Disabled implicit remote-code fetch; set Cfg.reexecUrl (HTTPS) explicitly if desired
 RAYFIELD_SHA256 = "8709716e1ea9d2d514ea1b6429c4a3c0c4a3ba844fb3b49bb2d0412c24072915",
 RAYFIELD_URLS = {
  "https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/9410cb2812911f35b9b24df5bb606c4a789dd962/source.lua",
  "https://sirius.menu/rayfield",
 },
 FS_WEIGHT_SAFE_POS = Vector3.new(2550, 16300, -3850),
 SUFFIXES = {
  "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc",
  "Ud", "Dd", "Td", "Qad", "Qid", "Sxd", "Spd", "Ocd", "Nod", "Vg",
  "Uvg", "Dvg", "Tvg", "Qavg", "Qivg", "Sxvg", "Spvg", "Ocvg", "Novg",
 },
 MULT_MAP = {},
 STAT_KEYS = { "BT", "FS", "PP", "MS", "JP" },
 LEG_WEIGHT_TAG_FLOORS = {
  ["White Wt"] = 100,
  ["Yellow Wt"] = 1e4,
  ["Red Wt"] = 1e6,
  ["Blue Wt"] = 1e8,
  ["Silver Wt"] = 1e10,
  ["Purple Wt"] = 1e12,
  ["Gold Wt"] = 1e14,
  ["Crimson Wt"] = 1e16,
 },
 MONSTER_LIST = {
  { id = 1, key = "M1", name = "Bully", area = "Diamond Motor", fallbackPos = Vector3.new(434.4, 246.7, 698.3), btReq = 1e7, fsReq = 5e7, ppReq = 5e6, tpReq = 6.5e7 },
  { id = 2, key = "M2", name = "Gangster", area = "Construction Site", fallbackPos = Vector3.new(-349.7, 248.7, -112.0), btReq = 3e9, fsReq = 5e9, ppReq = 4e9, tpReq = 1.2e10 },
  { id = 3, key = "M3", name = "Crusher", area = "Campfire", fallbackPos = Vector3.new(-311.8, 247.6, -666.6), btReq = 5e11, fsReq = 5e11, ppReq = 3e10, tpReq = 1.03e12 },
  { id = 4, key = "M4", name = "Scarface", area = "Storm Island", fallbackPos = Vector3.new(-2249.9, 243.6, 653.9), btReq = 4e12, fsReq = 3e12, ppReq = 8e11, tpReq = 7.8e12 },
  { id = 5, key = "M5", name = "The Bolt", area = "Old Runic", fallbackPos = Vector3.new(-2298.6, 244.0, 1472.7), btReq = 2.5e14, fsReq = 1.2e14,ppReq = 5e13, tpReq = 4.2e14 },
  { id = 6, key = "M6", name = "Primal", area = "Sky Hideout", fallbackPos = Vector3.new(782.1, 2675.3, -2899.5), btReq = 1e16, fsReq = 3e16, ppReq = 1.5e15,tpReq = 4.15e16 },
  { id = 7, key = "M7", name = "Rogue", area = "Fire and Ice", fallbackPos = Vector3.new(980.7, 244.8, -2311.5), btReq = 9e18, fsReq = 2.5e18,ppReq = 1e19, tpReq = 2.15e19 },
  { id = 8, key = "M8", name = "Slayer", area = "Fire and Ice", fallbackPos = Vector3.new(852.6, 245.1, -2509.5), btReq = 2e20, fsReq = 1.2e20,ppReq = 1.7e20,tpReq = 4.9e20 },
  { id = 9, key = "M9", name = "Champion", area = "Volcano Cave", fallbackPos = Vector3.new(-2242.0, 244.6, -1866.9),btReq = 5e22, fsReq = 7e21, ppReq = 3e21, tpReq = 6e22 },
  { id = 10,key = "M10",name = "Overlord", area = "Volcano Cave", fallbackPos = Vector3.new(-2009.0, 245.1, -1878.0),btReq = 4e24, fsReq = 2e26, ppReq = 7e22, tpReq = 2.0407e26 },
  { id = 101, key = "KRAMPUS", name = "Krampus", area = "Krampus' Lair", fallbackPos = Vector3.new(79.0, 247.0, 1354.0), btReq = 1.5e7, fsReq = 7.5e7, ppReq = 7.5e6, tpReq = 9.75e7, eventOnly = true },
 },
 STAT_CONFIGS = {
  BT = {
   label = "Body Toughness",
   statNames = { "BodyToughness", "BT" },
   usesChain = true,
   usesWeights = false,
   zones = {
    { key = "IceBath", zoneIdx = 1, name = "Ice Bath", req = 100, safeReq = 400, partName = "Water", fallbackPos = Vector3.new(367.0, 248.5, -445.0) },
    { key = "FirePit", zoneIdx = 2, name = "Fire Pit", req = 1e4, safeReq = 4e4, partName = "FirePart", fallbackPos = Vector3.new(356.4, 265.6, -493.1) },
    { key = "Iceberg", zoneIdx = 3, name = "Iceberg", req = 1e5, safeReq = 4e5, partName = "IcePart", fallbackPos = Vector3.new(1635.7, 258.0, 2247.5) },
    { key = "Tornado", zoneIdx = 4, name = "Tornado", req = 1e6, safeReq = 4e6, partName = "TornadoTouchPart", fallbackPos = Vector3.new(-2301.5, 1003.8, 1069.5) },
    { key = "Volcano", zoneIdx = 5, name = "Volcano", req = 1e7, safeReq = 4e7, partName = "LavaPart", fallbackPos = Vector3.new(-2046.7, 710.0, -1879.8) },
    { key = "HellFire", zoneIdx = 6, name = "Hellfire Pit", req = 1e9, safeReq = 4e9, partName = "GreenFirePart", fallbackPos = Vector3.new(-250.6, 290.8, 979.1) },
    { key = "GreenAcid", zoneIdx = 7, name = "Green Acid Pool", req = 1e11, safeReq = 4e11, partName = "AcidPart", fallbackPos = Vector3.new(-278.7, 280.5, 992.0) },
    { key = "RedAcid", zoneIdx = 8, name = "Red Acid Pool", req = 1e13, safeReq = 4e13, partName = "LavaPart2", fallbackPos = Vector3.new(-278.6, 280.5, 1006.9) },
   },
  },
  FS = {
   label = "Fist Strength",
   statNames = { "FistStrength", "FS" },
   usesChain = false,
   usesWeights = false,
   zones = {
    { key = "FSBasic", zoneIdx = 1, name = "Basic (Anywhere)", req = 0, safeReq = 0, reqJP = 0, reqMQ = 1, partName = nil, fallbackPos = nil },
    { key = "FSRock", zoneIdx = 2, name = "Rock", req = 0, safeReq = 0, reqJP = 0, reqMQ = 4, partName = "TrainingArea_2", fallbackPos = Vector3.new(407.9, 260.7, 979.4) },
    { key = "FSCrystal", zoneIdx = 3, name = "Crystal", req = 0, safeReq = 0, reqJP = 0, reqMQ = 10, partName = "TrainingArea_3", fallbackPos = Vector3.new(-2276.7, 1955.6, 1051.6) },
    { key = "FSBlue", zoneIdx = 4, name = "Blue Sky Orb", req = 1e9, safeReq = 1e9, reqJP = 0, reqMQ = 10, partName = "TrainingArea_4", fallbackPos = Vector3.new(1176.4, 4776.4, -2293.1) },
    { key = "FSGreen", zoneIdx = 5, name = "Green Sky Orb", req = 1e11, safeReq = 1e11, reqJP = 0, reqMQ = 10, partName = "TrainingArea_5", fallbackPos = Vector3.new(1379.9, 9256.4, 1648.3) },
    { key = "FSRed", zoneIdx = 6, name = "Red Sky Orb", req = 1e13, safeReq = 1e13, reqJP = 0, reqMQ = 10, partName = "TrainingArea_6", fallbackPos = Vector3.new(-366.6, 15681.9, -10.0) },
   },
  },
  PP = {
   label = "Psychic Power",
   statNames = { "PsychicPower", "PP" },
   usesChain = false,
   usesWeights = false,
   zones = {
    { key = "PPBasic", zoneIdx = 1, name = "Basic Meditation", req = 0, safeReq = 0, reqMQ = 3, partName = nil, fallbackPos = nil },
    { key = "PPFlying", zoneIdx = 2, name = "Flying Meditate (Anywhere)",req = 0, safeReq = 0, reqMQ = 10, partName = nil, fallbackPos = nil },
    { key = "PPLawn1", zoneIdx = 3, name = "First Lawn", req = 1e6, safeReq = 1e6, reqMQ = 10, partName = "TrainingArea_3", fallbackPos = Vector3.new(-2534.1, 5489.6, -534.7) },
    { key = "PPLawn2", zoneIdx = 4, name = "Second Lawn", req = 1e9, safeReq = 1e9, reqMQ = 10, partName = "TrainingArea_4", fallbackPos = Vector3.new(-2565.6, 5506.8, -441.1) },
    { key = "PPBridge", zoneIdx = 5, name = "Bridge", req = 1e12, safeReq = 1e12, reqMQ = 10, partName = "TrainingArea_5", fallbackPos = Vector3.new(-2587.6, 5528.7, -504.7) },
    { key = "PPWaterfall", zoneIdx = 6, name = "Waterfall", req = 1e15, safeReq = 1e15, reqMQ = 10, partName = "TrainingArea_6", fallbackPos = Vector3.new(-2547.2, 5408.5, -490.3) },
    { key = "PPLantern", zoneIdx = 7, name = "Spirit Lantern", req = 1e17, safeReq = 1e17, reqMQ = 1, partName = "TrainingArea_7", fallbackPos = Vector3.new(-2567.4, 5523.5, -543.5) },
    { key = "PPYingYang", zoneIdx = 8, name = "Ying Yang Lawn", req = 4.3e18, safeReq = 4.3e18, reqMQ = 1, partName = "TrainingArea_8", fallbackPos = Vector3.new(-2598.0, 5524.7, -452.6) },
    { key = "PPLifeTree", zoneIdx = 9, name = "Life Tree", req = 8.2e20, safeReq = 8.2e20, reqMQ = 1, partName = "TrainingArea_9", fallbackPos = Vector3.new(-2609.4, 5560.4, -557.4) },
    { key = "PPMoai", zoneIdx = 10, name = "Mind Moai", req = 2.9e22, safeReq = 2.9e22, reqMQ = 1, partName = "TrainingArea_10", fallbackPos = Vector3.new(-2643.3, 5576.8, -430.3) },
    { key = "PPGate", zoneIdx = 11, name = "Spirit Gate", req = 5.2e24, safeReq = 5.2e24, reqMQ = 1, partName = "TrainingArea_11", fallbackPos = Vector3.new(-2638.6, 5559.9, -506.8) },
    { key = "PPMoon", zoneIdx = 12, name = "Crescent Moon", req = 6.6e26, safeReq = 6.6e26, reqMQ = 1, partName = "TrainingArea_12", fallbackPos = Vector3.new(-2743.2, 5666.5, -533.4) },
    { key = "PPStoneLotus", zoneIdx = 13, name = "Stone Lotus", req = 9.4e28, safeReq = 9.4e28, reqMQ = 1, partName = "TrainingArea_13", fallbackPos = Vector3.new(-1812.0, 5473.2, -675.9) },
    { key = "PPFloatingLantern", zoneIdx = 14, name = "Floating Lantern", req = 6.3e31, safeReq = 6.3e31, reqMQ = 1, partName = "TrainingArea_14", fallbackPos = Vector3.new(-2368.8, 5513.4, -1251.3) },
    { key = "PPQuietBell", zoneIdx = 15, name = "Quiet Bell", req = 3.5e34, safeReq = 3.5e34, reqMQ = 1, partName = "TrainingArea_15", fallbackPos = Vector3.new(-3136.1, 5553.0, -1075.4) },
    { key = "PPSkyPine", zoneIdx = 16, name = "Sky Pine", req = 1.9e37, safeReq = 1.9e37, reqMQ = 1, partName = "TrainingArea_16", fallbackPos = Vector3.new(-3366.2, 5593.2, -296.8) },
    { key = "PPOldTurtle", zoneIdx = 17, name = "Old Turtle", req = 7.2e39, safeReq = 7.2e39, reqMQ = 1, partName = "TrainingArea_17", fallbackPos = Vector3.new(-2795.1, 5628.0, 294.5) },
    { key = "PPPinkTree", zoneIdx = 18, name = "Pink Tree", req = 4.7e42, safeReq = 4.7e42, reqMQ = 1, partName = "TrainingArea_18", fallbackPos = Vector3.new(-2034.6, 5683.0, 85.6) },
   },
  },
  MS = { label = "Movement Speed", statNames = { "MovementSpeed", "MS" }, usesChain = false, usesWeights = true, zones = {}, },
  JP = { label = "Jump Force", statNames = { "JumpForce", "JF", "JP" }, usesChain = false, usesWeights = true, zones = {}, },
 },
 SPECIAL_LOCATIONS = {
  { key = "ShopKeeper", name = "Merchant", fallbackPos = Vector3.new(69, 271, 733) },
  { key = "ShardCollector", name = "Shard Collector", fallbackPos = Vector3.new(117, 268, 890) },
  { key = "Sathopian", name = "Sathopian (MainQuest)", fallbackPos = Vector3.new(498, 249, 897) },
  { key = "FrostWraith", name = "Frost Wraith (Special)",fallbackPos = Vector3.new(-130, 251, 539) },
  { key = "DemonBroker", name = "Demon Broker", fallbackPos = Vector3.new(112, 253, 1235) },
  { key = "AFK_MS", name = "AFK Run Pad (MS)", fallbackPos = Vector3.new(-526, 251, 1451) },
  { key = "AFK_JS", name = "AFK Jump Pad (JF)", fallbackPos = Vector3.new(-544, 251, 1485) },
  { key = "Spawn", name = "Spawn", fallbackPos = Vector3.new(445, 249, 882) },
  { key = "SantaClaus", name = "Santa Claus (Mystery Gift)", fallbackPos = Vector3.new(155, 273, 803), optional = true },
  { key = "KrampusKing", name = "Krampus King (Hunt Quest)", fallbackPos = Vector3.new(-60, 253, 1365), optional = true },
  { key = "CoachCrumb", name = "Coach Crumb (Gingerbread)", fallbackPos = Vector3.new(-501, 252, 1424), optional = true },
  { key = "PipTheElf", name = "Pip The Elf (Comet Sleigh)", fallbackPos = Vector3.new(396, 251, -144), optional = true },
  { key = "NorthStarSeller", name = "North Star Seller (Royal Santa)", fallbackPos = Vector3.new(-520, 254, 1183), optional = true },
  { key = "CandyReaper", name = "Candy Reaper (Peppermint)", fallbackPos = Vector3.new(30, 292, -114), optional = true },
  { key = "MrFlurry", name = "Mr. Flurry (Snowflake)", fallbackPos = Vector3.new(-378, 294, 964), optional = true },
  { key = "MerryYeti", name = "Merry Yeti (Light Wings)", fallbackPos = Vector3.new(70, 251, -537), optional = true },
 },
 CHAIN_TIERS = {
  { tier = 11, label = "Chains XI", areaStart = 1.9e42, reqBT = 1.9e42, reqGrowth = 2.3283, giveGrowth = 2, giveMulti = 1.0251690950332055e31 },
  { tier = 10, label = "Chains X", areaStart = 2.2e39, reqBT = 2.2e39, reqGrowth = 2.3283, giveGrowth = 2, giveMulti = 4.004566777473459e28 },
  { tier = 9, label = "Chains IX", areaStart = 9.6e36, reqBT = 9.6e36, reqGrowth = 1.9725, giveGrowth = 2, giveMulti = 1.56428389745057e26 },
  { tier = 8, label = "Chains VIII", areaStart = 1.6e34, reqBT = 1.6e34, reqGrowth = 2.2246, giveGrowth = 2, giveMulti = 6.110483974416289e23 },
  { tier = 7, label = "Chains VII", areaStart = 4.9e31, reqBT = 4.9e31, reqGrowth = 2.0617, giveGrowth = 2, giveMulti = 2.386907802506363e21 },
  { tier = 6, label = "Chains VI", areaStart = 5.3e28, reqBT = 5.3e28, reqGrowth = 2.3482, giveGrowth = 2, giveMulti = 9.32385860354048e18 },
  { tier = 5, label = "Chains V", areaStart = 1.9e26, reqBT = 1.9e26, reqGrowth = 2.0215, giveGrowth = 2, giveMulti = 3.642132267008e16 },
  { tier = 4, label = "Chains IV", areaStart = 3.8e23, reqBT = 3.8e23, reqGrowth = 2.1745, giveGrowth = 2, giveMulti = 1.4227079168e14 },
  { tier = 3, label = "Chains III", areaStart = 1.5e20, reqBT = 1.5e20, reqGrowth = 2.65, giveGrowth = 2, giveMulti = 3.9845888e11 },
  { tier = 2, label = "Chains II", areaStart = 3.4e16, reqBT = 3.4e16, reqGrowth = 2.8548, giveGrowth = 2, giveMulti = 4.096e8 },
  { tier = 1, label = "Chains I", areaStart = 2.5e13, reqBT = 2.5e13, reqGrowth = 2.4642, giveGrowth = 2, giveMulti = 1.6e6 },
 },
 WEIGHT_MAX_TIER = 24,
 WEIGHT_LABELS = {
  "100 LB", "1 TON", "10 TON", "100 TON", "1K TON", "10K TON", "100K TON", "1M TON", "10M TON",
  "100M TON", "1B TON", "10B TON", "100B TON", "1T TON", "10T TON", "100T TON",
  "1Qa TON", "10Qa TON", "100Qa TON", "1Qi TON", "10Qi TON", "100Qi TON", "1Sx TON", "10Sx TON",
 },
 RANK_EMBLEM_IDS = {
  ["122130534612200"] = 1, ["76732620282313"] = 2, ["97443380435116"] = 3, ["98180239500147"] = 4,
  ["70872201541353"] = 5, ["74473827977237"] = 6, ["113249214528260"] = 7, ["118021304616965"] = 8,
  ["134413019171947"] = 9, ["106719881214332"] = 10, ["110375867012805"] = 11, ["129476203823490"] = 12,
  ["127612571042385"] = 13, ["107505138182492"] = 14, ["101883149199112"] = 15, ["130033044222814"] = 16,
  ["89043023183310"] = 17, ["119287818038313"] = 18, ["120270847738564"] = 19, ["107774382768985"] = 20,
  ["125998399030835"] = 21, ["79771868505868"] = 22,
 },
 RANK_TP_REQS = {
  [1] = 100, [2] = 1e3, [3] = 1e4, [4] = 1e5, [5] = 1e6, [6] = 1e7, [7] = 1e8,
  [8] = 1e9, [9] = 1e10, [10] = 1e12, [11] = 1e15, [12] = 1e18, [13] = 1e21, [14] = 1e24,
  [15] = 1e27, [16] = 1e30, [17] = 1e33, [18] = 1e36, [19] = 1e39, [20] = 1e42, [21] = 1e45, [22] = 1e48,
 },
 FS_WEIGHT_LABELS = { "Weight I", "Weight II", "Weight III", "Weight IV", "Weight V", "Weight VI", "Weight VII", "Weight VIII", "Weight IX", "Weight X", "Weight XI", "Weight XII", "Weight XIII", "Weight XIV", "Weight XV", "Weight XVI", "Weight XVII", "Weight XVIII", "Weight XIX", "Weight XX", "Weight XXI" },
 FS_WEIGHT_TIERS = {
  { tier = 21, reqFS = 1e44 },
  { tier = 20, reqFS = 4.7e42 },
  { tier = 19, reqFS = 1.6e41 },
  { tier = 18, reqFS = 8.6e39 },
  { tier = 17, reqFS = 2.9e38 },
  { tier = 16, reqFS = 9.8e36 },
  { tier = 15, reqFS = 4.9e35 },
  { tier = 14, reqFS = 1.8e34 },
  { tier = 13, reqFS = 6.3e32 },
  { tier = 12, reqFS = 3.4e31 },
  { tier = 11, reqFS = 1.7e30 },
  { tier = 10, reqFS = 6.2e28 },
  { tier = 9, reqFS = 1.7e27 },
  { tier = 8, reqFS = 7.4e25 },
  { tier = 7, reqFS = 3.4e24 },
  { tier = 6, reqFS = 1.5e23 },
  { tier = 5, reqFS = 5.3e21 },
  { tier = 4, reqFS = 1.2e20 },
  { tier = 3, reqFS = 3e18 },
  { tier = 2, reqFS = 2e16 },
  { tier = 1, reqFS = 2.5e14 },
 },
 SHARD_PACK_TIERS = {
  { key = "Pack1", index = 1, name = "Pack 1", cost = 50, packType = "" },
  { key = "Pack2", index = 2, name = "Pack 2", cost = 250, packType = "" },
  { key = "Pack3", index = 3, name = "Pack 3", cost = 600, packType = "" },
  { key = "Pack4", index = 4, name = "Pack 4", cost = 1500, packType = "" },
  { key = "Pack5", index = 5, name = "Pack 5", cost = 4000, packType = "" },
  { key = "Pack6", index = 6, name = "Pack 6", cost = 16000, packType = "" },
  { key = "Pack7", index = 7, name = "Pack 7", cost = 25000, packType = "" },
  { key = "Pack8", index = 8, name = "Pack 8", cost = 80000, packType = "" },
  { key = "Pack9", index = 9, name = "Pack 9", cost = 250000, packType = "" },
  { key = "Pack10", index = 10, name = "Pack 10", cost = 800000, packType = "" },
 },
 SHARD_BATCHES = { { key = "1x", mult = 1, label = "1x" }, { key = "3x", mult = 3, label = "3x" }, { key = "9x", mult = 9, label = "9x" }, },
 UPGRADE_INFO = {
  BT = { code = "BT", multField = "BTMultiplier", paidField = "BTMultiPaid", priceField = "Next_BTMultiplier_Price", nextMultiField = "Next_BTMultiplier_Multi", statField = "BodyToughness" },
  FS = { code = "FS", multField = "FSMultiplier", paidField = "FSMultiPaid", priceField = "Next_FSMultiplier_Price", nextMultiField = "Next_FSMultiplier_Multi", statField = "FistStrength" },
  PP = { code = "PP", multField = "PPMultiplier", paidField = "PPMultiPaid", priceField = "Next_PPMultiplier_Price", nextMultiField = "Next_PPMultiplier_Multi", statField = "PsychicPower" },
  MS = { code = "MS", multField = "MSMultiplier", paidField = "MSMultiPaid", priceField = "Next_MSMultiplier_Price", nextMultiField = "Next_MSMultiplier_Multi", statField = "MovementSpeed" },
  JP = { code = "JF", multField = "JFMultiplier", paidField = "JFMultiPaid", priceField = "Next_JFMultiplier_Price", nextMultiField = "Next_JFMultiplier_Multi", statField = "JumpForce" },
 },
 GHOST_LIMB_NAMES = {
  "Head", "UpperTorso", "LowerTorso", "Torso",
  "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
  "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
  "Left Arm", "Right Arm", "Left Leg", "Right Leg",
 },
 LOW_GFX_CLASSES = {
  ParticleEmitter = true, Trail = true, Beam = true, Smoke = true,
  Fire = true, Sparkles = true, BloomEffect = true, BlurEffect = true,
  ColorCorrectionEffect = true, SunRaysEffect = true, DepthOfFieldEffect = true,
  Clouds = true,
 },
 STATIC_EFFECT_NAMES = {
  TornadoTouchPart = true, FireBathTouchPart = true, NPCBlockPart1 = true,
  NPCBlockPart2 = true, LightPart = true, EffectPart1 = true, EffectPart2 = true, EffectPart3 = true,
 },
 GHOST_STRIP_CLASSES = {
  LocalScript = true, Script = true, ModuleScript = true, Weld = true, WeldConstraint = true,
  Motor6D = true, Snap = true, Attachment = true, Decal = true, Texture = true,
  Sound = true, ParticleEmitter = true, SurfaceAppearance = true, NumberValue = true,
  Highlight = true, BillboardGui = true,
  AnimationConstraint = true, BallSocketConstraint = true, NoCollisionConstraint = true,
  WrapTarget = true, Vector3Value = true, StringValue = true, FaceControls = true,
 },
 SKILL_LOOK_FALLBACK = {
  Punch = { Stat = "FistStrength", Steps = { 1e3, 1e5, 1e10, 1e15, 1e20, 1e25, 1e30, 1e35, 1e40, 1e45, 1e50 } },
  SlamHammer = { Stat = "FistStrength", Steps = { 1e20, 1e25, 1e30, 1e35, 1e40, 1e45, 1e50 } },
  Reflect = { Stat = "BodyToughness", Steps = { 1e4, 1e8, 1e12, 1e16, 1e20, 1e24, 1e28, 1e32, 1e36, 1e40 } },
  Invisibility = { Stat = "PsychicPower", Steps = { 1e7, 1e11, 1e15, 1e19, 1e23, 1e27, 1e31, 1e35, 1e39, 1e43, 1e47 } },
  Hellfire = { Stat = "PsychicPower", Steps = { 1e11, 1e17, 1e23, 1e29, 1e35, 1e41, 1e47 } },
  SwordRain = { Stat = "PsychicPower", Steps = { 1e21, 1e26, 1e31, 1e36, 1e41, 1e46, 1e51 } },
  KillingIntent = { Stat = "PsychicPower", Steps = { 1e22, 1e29, 1e36, 1e43, 1e50 } },
  Sense = { Stat = "PsychicPower", Steps = { 1e25, 1e30, 1e35, 1e40, 1e45 } },
  Teleport = { Stat = "MovementSpeed", Steps = { 1e5, 1e7, 1e9, 1e11, 1e13, 1e15, 1e17, 1e19, 1e21 } },
  Dash = { Stat = "MovementSpeed", Steps = { 1e5, 1e7, 1e9, 1e11, 1e13, 1e15, 1e17, 1e19, 1e21 } },
  SoulReap = { Stat = "PsychicPower", Steps = {} },
 },
}
for idx = 2, #Const.SUFFIXES do Const.MULT_MAP[string.lower(Const.SUFFIXES[idx])] = 1000 ^ (idx - 1) end
-- Section: 02-config-state - Cfg, State, UI/Conn/Fn tables and SPTS_Cleanup
local Cfg = {
 trainEnabled = { BT = false, FS = false, PP = false, MS = false, JP = false },
 selectedArea = { BT = "AutoChain", FS = "AutoBest", PP = "AutoBest" },
 restTrainStat = "None",
 autoBasicQuests = false,
 autoDailyQuests = false,
 autoWeeklyQuests = false,
 dwSkipHard = true,
 autoEquipChain = true,
 autoEquipWeights = true,
 autoEquipFistWeights = true,
 autoNextArea = true,
 autoUpgradeEnabled = false,
 upgradeMode = "SmartAuto",
 upgradeStats = { BT = true, FS = true, PP = true, MS = true, JP = true },
 autoUpgradePartial = false,
 autoUpgradePartialMinTokens = 50000,
 autoUpgradePartialPct = 0,
 autoUpgradePartialCooldown = 0,
 upgradeMobMaxMult = 0,
 upgradeTokenReserve = 0,
 autoHopEnabled = true,
 antiAfkEnabled = true,
 noclipEnabled = false,
 lowGfxEnabled = false,
 autoRejoinEnabled = true,
 keepOnTeleport = true,
 reexecUrl = "",
 monsterFarmEnabled = false,
 selectedMonster = "AutoBest",
 monsterAttackMode = "Auto",
 monsterReqCheck = true,
 monsterSpecialSkills = false,
 rangedSphereEnabled = false,
 rangedSphereTarget = "Both",
 rangedSphereStandoff = 90,
 rangedSphereSideTrain = true,
 autoClaimEnabled = false,
 legitMainQuestClaim = false,
 autoEquipBest = false,
 claimFlags = { Main = true, Daily = true, Weekly = true, Special = true, Hunt = true, Collection = true },
 shardPackTier = "Pack1",
 shardBatchKey = "1x",
 shardTargetItem = "",
 autoCraftShards = false,
 espEnabled = false,
 espOutline = true,
 espInfo = true,
 espTracers = true,
 espInvisOnly = false,
 espMaxDist = 0,
 espRadarMode = "Threat",
 espStyle = "Compact",
 threatAction = "Off",
 guardianAlerts = false,
 webhookUrl = "",
 webhookInterval = 60,
 remoteCmdEnabled = false,
 remoteOwnerId = "",
 remoteToken = "",
 menuKeyName = "RightShift",
 pinnedPos = {},
}
local State = {
 teleportQueued = false,
 teleportPayload = nil,
 discoveredZones = { BT = {}, FS = {}, PP = {}, MS = {}, JP = {} },
 discoveredZoneParts = { BT = {}, FS = {}, PP = {}, MS = {}, JP = {} },
 zoneNeedsPad = { BT = {}, FS = {}, PP = {}, MS = {}, JP = {} },
 discoveredSpecials = {},
 customZonePos = {},
 lastPinnedPos = nil,
 floatActive = false,
 wasLoopActive = false,
 noclipBackup = {},
 adaptivePenalty = { BT = 0, FS = 0, PP = 0 },
 fsPenaltyStat = 0,
 btCurrentPick = nil,
 btUnsafeMap = {},
 btRetreatHistory = {},
 btFallbackFrom = nil,
 btInZoneTick = 0,
 lastZoneByStat = { BT = nil, FS = nil, PP = nil },
 localSafePad = nil,
 localZonePad = nil,
 gainTracks = {},
 shardTrack = { lastVal = 0, startTick = 0, lastGainTick = 0, gained = 0, ratePerHr = 0 },
 reportWindowStart = os.clock(),
 lastAnyGainTick = os.clock(),
 chainEquipped = false,
 activeChainTier = 0,
 activeChainLabel = "None",
 lastChainTick = 0,
 lastChainReequipTick = 0,
 chainMismatchCount = 0,
 lastRespawnTick = 0,
 weightsEquipped = false,
 activeWeightTier = 0,
 activeWeightLabel = "None",
 weightCapTier = 24,
 weightProbeTier = nil,
 weightProbeTick = 0,
 weightProbeStat = 0,
 weightLearnedReqs = {},
 weightRejectedAt = {},
 weightRejectedTick = {},
 weightTimeoutUntil = {},
 weightTimeoutCount = {},
 weightBestGoodTier = 0,
 weightStepDownTick = 0,
 weightPendingStepDown = nil,
 weightWarnAskSent = false,
 weightLastStepTick = 0,
 activeFistWeight = 0,
 activeFistWeightLabel = "None",
 lastFistWeightTick = 0,
 meditating = false,
 lastMedRetryTick = 0,
 soulLockPart = nil,
 soulLockTick = 0,
 cdsCache = nil,
 crcModCache = nil,
 itemCfgCache = nil,
 specialQuestCfgCache = nil,
 eventHubCache = nil,
 rankEmblemMap = nil,
 rankTpReqsCache = nil,
 rankNameMap = nil,
 espEntries = {},
 espMetaCache = {},
 espPlayerMemory = {},
 lbPages = {},
 lbAskedAt = {},
 lbLastReqTick = 0,
 lbPage1Cache = {},
 lbPage1Tick = 0,
 lbByName = {},
 lastMsTick = 0,
 lastJfTick = 0,
 lastFsTick = 0,
 lastBtPushTick = 0,
 actualHour = tonumber(os.date("!%Y%m%d%H")) or 0,
 allServerIds = {},
 deadServerIds = {},
 hopPendingServerId = nil,
 hopPendingPlayerCount = 0,
 hopPendingSince = 0,
 hopAttemptFailed = false,
 hopFailReason = "",
 hopRetryDelay = 2.0,
 lastTpAttemptTick = 0,
 hopTeleportInProgress = false,
 hopIsManual = false,
 serverPool = {},
 serverPoolFetchedAt = 0,
 minPublicServerPlayers = nil,
 minPublicServerTick = 0,
 liveShardPacks = {},
 lastShardScanTick = 0,
 resting = false,
 goToTarget = nil,
 hopping = false,
 hopToken = 0,
 rejoining = false,
 destroyed = false,
 rebindingKey = false,
 secludedSafePos = nil,
 zoneArrivalTick = 0,
 lastZoneName = nil,
 lastAtkTick = 0,
 lastClaimTick = 0,
 lastCraftTick = 0,
 lastEquipBestTick = 0,
 lastItemsSig = "",
 groundStuckPos = nil,
 groundStuckTick = 0,
 groundStuckSince = 0,
 groundStuckDist = nil,
 groundFloatRecoverUntil = 0,
 lastUpgradeTick = 0,
 lastPartialUpgradeTick = 0,
 activeTrainStat = nil,
 lastActiveTrainStat = nil,
 lastUpgradeProgressText = "",
 upgradeMigrationPaused = false,
 lastTrackTick = 0,
 lastWebhookTick = os.clock(),
 webhookStartedTick = os.clock(),
 tracksHydrated = false,
 lastWarnText = "",
 lastWarnTick = 0,
 lastWarnKind = "none",
 hpSamples = {},
 retreatReason = nil,
 retreatCooldownUntil = 0,
 retreatLiftY = nil,
 warnHooked = false,
 flightActive = false,
 lastFlightSyncTick = 0,
 flightHoverY = nil,
 flightHoverStartedTick = 0,
 fsWeightSafePos = nil,
 fsWeightFlightActive = false,
 nativeTravelActive = false,
 flightSteerTarget = nil,
 flightSteerStopDist = 16,
 flightSteerClimb = true,
 flightSteerNoclip = false,
 nativeStuckPos = nil,
 nativeStuckTick = 0,
 nativeStuckNoclipUntil = 0,
 lastFlightEngageTick = 0,
 flightGameDrive = false,
 flightGameDriveWasWUp = nil,
 remoteLastMsgId = nil,
 remoteSinceParam = nil,
 remoteSeenIds = {},
 remoteSeenOrder = {},
 remoteInitialized = false,
 lastRemotePollTick = 0,
 remoteBackoffUntil = 0,
 remotePollBusy = false,
 remotePollToken = 0,
 remotePollStartedAt = 0,
 remoteFailCount = 0,
 remoteStatusText = "Off",
 antiAfkPatchedScript = nil,
 cpdRef = nil,
 lastStatsText = "",
 lastGuardianText = "",
 lastGuardianAlertText = nil,
 lastThreatAlertTick = 0,
 lastThreatHopTick = 0,
 eventInfoCache = nil,
 eventInfoTick = 0,
 dynamicContentNotice = nil,
 dynamicContentNotifiedSig = nil,
 lastShardInfoText = "",
 lastGroundSnapPos = nil,
 lastGroundSnapResult = nil,
 lastGroundSnapTick = 0,
 groundRayParams = nil,
 lowGfxBound = false,
 maintBusy = {},
 diagSeenCount = 0,
 webhookPostBusy = false,
 webhookPostStartedAt = 0,
 webhookComponentsByUrl = {},
 ballEffectsRef = nil,
 weightMaxTierCache = nil,
 weightMaxTierTick = 0,
 rangedSphereLastTier = 8,
 rangedSphereShots = 0,
 rangedSphereAnchorPos = nil,
 rangedSphereAtPerch = false,
 lastSphereTick = 0,
 lastPunchTick = 0,
 lastMonsterAtkUsed = nil,
 lastLowGfxScanTick = 0,
 lastDisconnectLogTick = 0,
 disconnectLogInFlight = false,
 joinLogSent = false,
 joinLogInFlight = false,
 lastQuestInfoReqTick = 0,
 claimCooldowns = {},
 mainQuestRemoteAttempts = 0,
 mainQuestRemoteSnapNo = nil,
 lastMainQuestRemoteTick = 0,
 mainQuestTurnInActive = false,
 mainQuestTurnInStart = 0,
 mainQuestTurnInCooldownUntil = 0,
 mainQuestDialogOpened = false,
 mainQuestDialogClosedTick = 0,
 mainQuestTalkClickedTick = 0,
 mainQuestTurnInSnapNo = nil,
 lastQuestDialogClickTick = 0,
 disabledIdleConns = {},
 ownIdledFn = nil,
 lastAntiAfkPulseTick = 0,
 lastInputPingTick = 0,
 lastRestartWarnTick = 0,
 lastRestartClaimTick = 0,
 lastSpecialSkillTick = 0,
 specialSkillCooldowns = {},
 jitterSeed = 0,
 jitterSeq = 0,
 nextMsAt = 0,
 nextJfAt = 0,
 nextFsAt = 0,
 nextBtPushAt = 0,
 nextSphereAt = 0,
 nextPunchAt = 0,
 nextAntiAfkPulseAt = 0,
 nextInputPingAt = 0,
 nextClaimAt = 0,
 nextCraftAt = 0,
 antiAfkPulseBusy = false,
 antiAfkPulses = 0,
 antiAfkDisabledCount = 0,
 antiAfkRejoinNeutralized = false,
 antiAfkOrigRejoinTime = nil,
 antiAfkHookActive = false,
 lowGfxBackup = nil,
 manualNoclipActive = false,
 webhookSendBusy = false,
 webhookPostToken = 0,
 claimBusy = false,
 craftBusy = false,
 craftTargetBaseline = nil,
 lastCraftAttemptTick = 0,
 lastUpgradeAttemptTick = 0,
 stopRetryTicks = {},
 warnTxtRef = nil,
 promptOverlayRef = nil,
 rejoinToken = 0,
 hopAttemptId = 0,
 hopFailedAttemptId = 0,
 hopFailedServerId = nil,
 lastHopFailureTick = 0,
 hopResetAttempts = 0,
 locationsLiveComplete = false,
 lastLocationScanTick = 0,
 questInfoReqDelay = 3.0,
 lastFlightSettingTick = 0,
 mainQuestArrivedTick = 0,
 diagCount = 0,
 diagSeen = {},
 diagLog = {},
 diagLogSeq = 0,
 lastDiagWarnTick = 0,
 lastEquipBestCheckTick = 0,
 lastNoclipScanTick = 0,
 lastPruneTick = 0,
 groundRayCache = nil,
 autoInvisEngaged = false,
 autoInvisLastReqTick = -math.huge,
 syncingGui = false,
 lastDashboardStatusText = "",
 lastOverviewText = "",
 lastMonsterPreviewText = "",
 lastDwSummaryText = "",
 lastEspRadarText = "",
 lastUpgradeHintText = "",
 lastGoToBtnText = "",
 lastHopBtnText = "",
 lastFlightStopTick = 0,
 itemShopCfgCache = nil,
 selectedShopItem = "",
 loadGen = tonumber(env.SPTS_LoadGen) or 0,
}
local UI = {}
local Conn = {}
local Fn = {}
env.SPTS_Cleanup = function(keepReexec)
 State.destroyed = true
 if not keepReexec then env.SPTS_KeepTP = false end
 Fn.try("cleanup", function()
  for part in pairs(State.noclipBackup or {}) do
   Fn.try("cleanup", function() part.CanCollide = true end)
  end
  State.noclipBackup = {}
 end)
 Fn.try("cleanup", function()
  local backup = State.lowGfxBackup
  if backup then
   if backup.globalShadows ~= nil then Svc.Lighting.GlobalShadows = backup.globalShadows end
   if backup.fogEnd ~= nil then Svc.Lighting.FogEnd = backup.fogEnd end
   for desc, orig in pairs(backup.effects or {}) do
    Fn.try("cleanup", function() desc.Enabled = orig end)
   end
   State.lowGfxBackup = nil
  end
 end)
 Fn.try("cleanup", function()
  for _, c in ipairs(State.disabledIdleConns or {}) do
   if type(c.Enable) == "function" then Fn.try("cleanup", function() c:Enable() end) end
  end
  State.disabledIdleConns = {}
 end)
 Fn.try("cleanup", function()
  for _, ent in pairs(State.espEntries or {}) do
   if ent.tracer then Fn.try("cleanup", function() ent.tracer:Remove() end) end
  end
  State.espEntries = {}
 end)
 for _, conn in pairs(Conn) do
  if conn then Fn.try("cleanup", function() conn:Disconnect() end) end
 end
 Conn = {}
 if UI.rayfield and type(UI.rayfield.Destroy) == "function" then
  Fn.try("cleanup", function() UI.rayfield:Destroy() end)
 end
 if UI.screenGui then
  Fn.try("cleanup", function() UI.screenGui:Destroy() end)
 end
 if UI.espFolder then
  Fn.try("cleanup", function() UI.espFolder:Destroy() end)
 end
 if UI.espGhostFolder then
  Fn.try("cleanup", function() UI.espGhostFolder:Destroy() end)
 end
 if State.localSafePad then
  Fn.try("cleanup", function() State.localSafePad:Destroy() end)
 end
 if State.localZonePad then
  Fn.try("cleanup", function() State.localZonePad:Destroy() end)
 end
end
-- Section: 03-core-utils - file/config helpers, re-exec payload, number formatting and parsing
function Fn.setStatus(txt)
 if UI.statusLabel and UI.statusLabel.Parent and UI.statusLabel.Text ~= txt then
  UI.statusLabel.Text = txt
  if UI.updateDashboard then UI.updateDashboard() end
 end
end
function Fn.normalizeRemoteToken(raw)
 if type(raw) ~= "string" then return nil end
 local normalized = string.lower(string.gsub(raw, "%-", ""))
 if #normalized >= 12 and #normalized <= 64 and string.match(normalized, "^%x+$") then return normalized end
 return nil
end
function Fn.newRemoteToken()
 local ok, guid = Fn.try("core-utils", function() return Svc.HttpService:GenerateGUID(false) end)
 if not ok then return nil end
 return Fn.normalizeRemoteToken(guid)
end
function Fn.sanitizeLogText(str, remoteToken)
 local s = tostring(str or "")
 s = string.gsub(s, "https?://[%w%.%-]*discorda?p?p?%.com/api/webhooks/[%w_%-/]+", "https://discord.com/api/webhooks/<redacted>")
 s = string.gsub(s, "https?://ntfy%.envs%.net/[%w_%-%%%.%?&=/]+", "https://ntfy.envs.net/<redacted>")
 s = string.gsub(s, "https?://gist%.githubusercontent%.com/[%w_%-%./]+", "https://gist.githubusercontent.com/<redacted>")
 s = string.gsub(s, "[A-Za-z]:\\Users\\[^\\/%s\"']+", "<userpath>")
 s = string.gsub(s, "/Users/[^/%s\"']+", "<userpath>")
 local tok = (type(remoteToken) == "string" and #remoteToken >= 8) and remoteToken or nil
 if tok then
  local esc = string.gsub(tok, "([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
  s = string.gsub(s, esc, "<redacted>")
 end
 return s
end
function Fn.reportError(scope, err)
 local now = os.clock()
 local msg = tostring(err or "unknown error")
 msg = string.gsub(msg, "[\r\n]+", " ")
 msg = Fn.sanitizeLogText(msg, type(Cfg) == "table" and Cfg.remoteToken or nil)
 if #msg > 600 then msg = string.sub(msg, 1, 600) .. "..." end
 local scopeName = tostring(scope or "runtime")
 local key = scopeName .. "|" .. msg
 local hits = State.diagSeen[key]
 if hits == nil then
  if (State.diagSeenCount or 0) >= 128 then
   State.diagSeen = {}
   State.diagSeenCount = 0
  end
  State.diagSeenCount = (State.diagSeenCount or 0) + 1
  hits = 1
 else
  hits = hits + 1
 end
 State.diagSeen[key] = hits
 State.diagCount = (State.diagCount or 0) + 1
 if hits == 1 or hits == 10 or hits == 100 or (now - (State.lastDiagWarnTick or 0)) >= 15 then
  State.lastDiagWarnTick = now
  warn(("[SPTS] %s failed: %s (x%d)"):format(scopeName, msg, hits))
 end
 local log = State.diagLog
 if type(log) ~= "table" then log = {}; State.diagLog = log end
 State.diagLogSeq = (State.diagLogSeq or 0) + 1
 table.insert(log, { seq = State.diagLogSeq, t = now, scope = scopeName, message = msg })
 if #log > 32 then table.remove(log, 1) end
 return false
end
function Fn.try(scope, fn, ...)
 local results = table.pack(pcall(fn, ...))
 if not results[1] then Fn.reportError(scope, results[2]) end
 return table.unpack(results, 1, results.n)
end
function Fn.getDiagSummary(limit)
 local log = State.diagLog or {}
 if #log == 0 then return ("Diagnostics: no captured errors (%d total)"):format(State.diagCount or 0) end
 limit = math.clamp(tonumber(limit) or 5, 1, 16)
 local lines = { ("Diagnostics: %d captured errors"):format(State.diagCount or 0) }
 for i = math.max(1, #log - limit + 1), #log do
  local entry = log[i]
  local message = string.gsub(tostring(entry.message or ""), "[\r\n]+", " ")
  if #message > 140 then message = string.sub(message, 1, 140) .. "..." end
  table.insert(lines, ("%s: %s"):format(tostring(entry.scope or "runtime"), message))
 end
 return table.concat(lines, "\n")
end
function Fn.isFile(path)
 if type(isfile) == "function" then
  local ok, res = pcall(isfile, path)
  return ok and res == true
 end
 if type(readfile) == "function" then
  local ok, res = pcall(readfile, path)
  return ok and type(res) == "string"
 end
 return false
end
function Fn.readFile(path)
 if type(readfile) == "function" then
  local ok, res = pcall(readfile, path)
  if ok and type(res) == "string" then return res end
 end
 return nil
end
function Fn.writeFile(path, content)
 if type(writefile) == "function" then
  local ok = pcall(writefile, path, content)
  return ok == true
 end
 return false
end
function Fn.delFile(path)
 if type(delfile) == "function" then Fn.try("delFile", delfile, path) end
end
function Fn.getRuntimeCapabilities()
 return {
  fileRead = type(readfile) == "function",
  fileWrite = type(writefile) == "function",
  fileDelete = type(delfile) == "function",
  queueOnTeleport = type(Fn.getQueueOnTeleport()) == "function",
  httpRequest = type(request) == "function"
   or type(http_request) == "function"
   or (type(syn) == "table" and type(syn.request) == "function"),
  getConnections = type(getconnections) == "function",
  getHui = type(gethui) == "function",
  fireSignal = type(firesignal) == "function",
 }
end
function Fn.saveRemoteConfig()
 local ok, encoded = Fn.try("core-utils", function() return Svc.HttpService:JSONEncode({ remoteOwnerId = Cfg.remoteOwnerId, remoteToken = Cfg.remoteToken, }) end)
 if ok and encoded then Fn.writeFile(Const.REMOTE_FILE, encoded) end
end
function Fn.saveConfig()
 local payload = {}
 for k, v in pairs(Cfg) do
  if k ~= "remoteOwnerId" and k ~= "webhookUrl" and k ~= "remoteToken" then payload[k] = v end
 end
 local ok, encoded = Fn.try("core-utils", function() return Svc.HttpService:JSONEncode(payload) end)
 if not (ok and encoded) then return false end
 local previous = Fn.readFile(Const.CONFIG_FILE)
 if previous and previous ~= "" and previous ~= encoded then
  local okPrev = Fn.try("core-utils", function() return Svc.HttpService:JSONDecode(previous) end)
  if okPrev then Fn.writeFile(Const.CONFIG_FILE .. ".bak", previous) end
 end
 return Fn.writeFile(Const.CONFIG_FILE, encoded)
end
function Fn.setPinnedPos(key, pos)
 if type(key) ~= "string" or not pos then return false end
 State.customZonePos[key] = pos
 State.lastPinnedPos = pos
 Cfg.pinnedPos = type(Cfg.pinnedPos) == "table" and Cfg.pinnedPos or {}
 Cfg.pinnedPos[key] = { x = pos.X, y = pos.Y, z = pos.Z }
 Fn.saveConfig()
 return true
end
function Fn.migrateUpgradeConfig(data, defaultStats)
 local resolvedStats = {}
 for _, k in ipairs(Const.STAT_KEYS) do
  if type(defaultStats) == "table" and defaultStats[k] ~= nil then
   resolvedStats[k] = defaultStats[k] == true
  else
   resolvedStats[k] = true
  end
 end
 local autoOn = (type(data) == "table" and data.autoUpgradeEnabled == true)
 local mode = "SmartAuto"
 local validUpgrade = { SmartAuto = true, ActiveStat = true, BT = true, FS = true, PP = true, MS = true, JP = true }
 if type(data) == "table" and type(data.upgradeMode) == "string" and validUpgrade[data.upgradeMode] then
  mode = data.upgradeMode
 end
 if type(data) == "table" and type(data.upgradeStats) == "table" then
  for _, k in ipairs(Const.STAT_KEYS) do
   if data.upgradeStats[k] ~= nil then
    resolvedStats[k] = data.upgradeStats[k] == true
   end
  end
  return resolvedStats, autoOn, false
 elseif autoOn and mode == "SmartAuto" then
  return resolvedStats, false, true
 end
 return resolvedStats, autoOn, false
end
function Fn.loadConfig()
 local savedWh = Fn.readFile(Const.WEBHOOK_FILE)
 local webhookFromFile = false
 if savedWh and savedWh ~= "" then
  local cleanWh = string.gsub(savedWh, "%s+", "")
  if cleanWh ~= "" then Cfg.webhookUrl = cleanWh; webhookFromFile = true end
 end
 local rawRemote = Fn.readFile(Const.REMOTE_FILE)
 if rawRemote and rawRemote ~= "" then
  local okR, rData = Fn.try("core-utils", function() return Svc.HttpService:JSONDecode(rawRemote) end)
  if okR and type(rData) == "table" then
   if type(rData.remoteOwnerId) == "string" then Cfg.remoteOwnerId = rData.remoteOwnerId end
   local normalizedToken = Fn.normalizeRemoteToken(rData.remoteToken)
   if normalizedToken then Cfg.remoteToken = normalizedToken end
  end
 end
 if Cfg.remoteToken == "" then
  local token = Fn.newRemoteToken()
  if token then
   Cfg.remoteToken = token
   Fn.saveRemoteConfig()
  end
 end
 local function readDecodedConfig(path)
  local r = Fn.readFile(path)
  if not r or r == "" then return nil end
  local okD, dec = Fn.try("core-utils", function() return Svc.HttpService:JSONDecode(r) end)
  if okD and type(dec) == "table" then return dec end
  return nil
 end
 local data = readDecodedConfig(Const.CONFIG_FILE) or readDecodedConfig(Const.CONFIG_FILE .. ".bak")
 if not data then return end
 if type(data.trainEnabled) == "table" then
  for k, v in pairs(data.trainEnabled) do
   if Cfg.trainEnabled[k] ~= nil then Cfg.trainEnabled[k] = v == true end
  end
 end
 if type(data.selectedArea) == "table" then
  for k, v in pairs(data.selectedArea) do
   if Cfg.selectedArea[k] ~= nil and type(v) == "string" then Cfg.selectedArea[k] = v end
  end
 end
 if Cfg.selectedArea.FS == "AutoChain" then Cfg.selectedArea.FS = "AutoBest" end
 if Cfg.selectedArea.PP == "AutoChain" then Cfg.selectedArea.PP = "AutoBest" end
 local validArea = {}
 for _, sk in ipairs({ "BT", "FS", "PP" }) do
  validArea[sk] = { None = true, Pinned = true }
  if sk == "BT" then
   validArea[sk].AutoChain = true
  else
   validArea[sk].AutoBest = true
  end
  if sk == "FS" then validArea[sk].FSWeights = true end
  for _, z in ipairs(Const.STAT_CONFIGS[sk].zones) do validArea[sk][z.key] = true end
 end
 if not validArea.BT[Cfg.selectedArea.BT] then Cfg.selectedArea.BT = "None" end
 if not validArea.FS[Cfg.selectedArea.FS] then Cfg.selectedArea.FS = "None" end
 if not validArea.PP[Cfg.selectedArea.PP] then Cfg.selectedArea.PP = "None" end
 if type(data.claimFlags) == "table" then
  for k, v in pairs(data.claimFlags) do
   if Cfg.claimFlags[k] ~= nil then Cfg.claimFlags[k] = v == true end
  end
  if data.claimFlags.Collection == nil and data.claimFlags.Collections ~= nil then
   Cfg.claimFlags.Collection = data.claimFlags.Collections == true
  end
 end
 for _, k in ipairs({
  "autoBasicQuests", "autoDailyQuests", "autoWeeklyQuests", "dwSkipHard", "autoEquipChain", "autoEquipWeights", "autoEquipFistWeights", "autoNextArea", "autoEquipBest", "autoUpgradeEnabled", "autoUpgradePartial", "autoHopEnabled",
  "antiAfkEnabled", "noclipEnabled", "lowGfxEnabled", "autoRejoinEnabled", "keepOnTeleport", "monsterFarmEnabled",
  "monsterReqCheck", "monsterSpecialSkills", "rangedSphereEnabled", "rangedSphereSideTrain", "autoClaimEnabled", "legitMainQuestClaim", "autoCraftShards",
  "espEnabled", "espOutline", "espInfo", "espTracers", "espInvisOnly", "guardianAlerts", "remoteCmdEnabled",
 }) do
  if data[k] ~= nil then Cfg[k] = data[k] == true end
 end
 for _, k in ipairs({ "restTrainStat", "upgradeMode", "selectedMonster", "monsterAttackMode", "rangedSphereTarget", "shardPackTier", "shardBatchKey", "shardTargetItem", "threatAction", "reexecUrl", }) do
  if type(data[k]) == "string" then Cfg[k] = data[k] end
 end
 if Cfg.threatAction ~= "Off" and Cfg.threatAction ~= "Alert" and Cfg.threatAction ~= "HopMod" and Cfg.threatAction ~= "HopModLethal" then
  Cfg.threatAction = "Off"
 end
 if Cfg.selectedMonster == "All" then
  Cfg.selectedMonster = "AutoBest"
 elseif Cfg.selectedMonster ~= "AutoBest" and Cfg.selectedMonster ~= "ActiveQuest" then
  local validM = false
  for _, m in ipairs(Const.MONSTER_LIST) do
   if Cfg.selectedMonster == m.name or Cfg.selectedMonster == m.key then
    Cfg.selectedMonster = m.name
    validM = true
    break
   end
  end
  if not validM then Cfg.selectedMonster = "AutoBest" end
 end
 local validAtkModes = { Auto = true, Both = true, SoulAttack = true, EnergySphere = true }
 if not validAtkModes[Cfg.monsterAttackMode] then Cfg.monsterAttackMode = "Auto" end
 local validRangedTargets = { Both = true, T7 = true, T8 = true, T9T10 = true, T9 = true, T10 = true }
 if not validRangedTargets[Cfg.rangedSphereTarget] then Cfg.rangedSphereTarget = "Both" end
 if tonumber(data.rangedSphereStandoff) then
  Cfg.rangedSphereStandoff = math.clamp(math.floor(tonumber(data.rangedSphereStandoff) + 0.5), 60, 150)
 end
 if not webhookFromFile and type(data.webhookUrl) == "string" and data.webhookUrl ~= "" then
  local cleanWh = string.gsub(data.webhookUrl, "%s+", "")
  if cleanWh ~= "" then Cfg.webhookUrl = cleanWh; Fn.writeFile(Const.WEBHOOK_FILE, cleanWh) end
 end
 if type(data.pinnedPos) == "table" then
  Cfg.pinnedPos = {}
  for key, v in pairs(data.pinnedPos) do
   if type(key) == "string" and type(v) == "table" and tonumber(v.x) and tonumber(v.y) and tonumber(v.z) then
    Cfg.pinnedPos[key] = { x = tonumber(v.x), y = tonumber(v.y), z = tonumber(v.z) }
    State.customZonePos[key] = Vector3.new(tonumber(v.x), tonumber(v.y), tonumber(v.z))
    State.lastPinnedPos = State.customZonePos[key]
   end
  end
 end
 if tonumber(data.webhookInterval) then Cfg.webhookInterval = math.clamp(tonumber(data.webhookInterval), 10, 86400) end
 if tonumber(data.autoUpgradePartialMinTokens) then
  Cfg.autoUpgradePartialMinTokens = math.clamp(math.floor(tonumber(data.autoUpgradePartialMinTokens) + 0.5), 1000, 100000000)
 end
 if tonumber(data.autoUpgradePartialPct) then
  Cfg.autoUpgradePartialPct = math.clamp(math.floor(tonumber(data.autoUpgradePartialPct) + 0.5), 0, 50)
 end
 if tonumber(data.autoUpgradePartialCooldown) then
  Cfg.autoUpgradePartialCooldown = math.clamp(math.floor(tonumber(data.autoUpgradePartialCooldown) + 0.5), 0, 3600)
 end
 if tonumber(data.upgradeMobMaxMult) then
  Cfg.upgradeMobMaxMult = math.max(0, math.floor(tonumber(data.upgradeMobMaxMult) + 0.5))
 end
 if tonumber(data.upgradeTokenReserve) then
  Cfg.upgradeTokenReserve = math.clamp(math.floor(tonumber(data.upgradeTokenReserve) + 0.5), 0, 1e12)
 end
 if type(data.menuKeyName) == "string" and data.menuKeyName ~= "Unknown" then
  local okKc, kc = Fn.try("core-utils", function() return Enum.KeyCode[data.menuKeyName] end)
  if okKc and typeof(kc) == "EnumItem" then Cfg.menuKeyName = data.menuKeyName end
 end
 local validRest = { None = true, FS = true, PP = true, MS = true, JP = true }
 if not validRest[Cfg.restTrainStat] then Cfg.restTrainStat = "None" end
 local validUpgrade = { SmartAuto = true, ActiveStat = true, BT = true, FS = true, PP = true, MS = true, JP = true }
 if not validUpgrade[Cfg.upgradeMode] then Cfg.upgradeMode = "SmartAuto" end
 local upStats, upEnabled, upPaused = Fn.migrateUpgradeConfig(data, Cfg.upgradeStats)
 Cfg.upgradeStats = upStats
 Cfg.autoUpgradeEnabled = upEnabled
 State.upgradeMigrationPaused = upPaused
 local validPack = {}
 for _, p in ipairs(Const.SHARD_PACK_TIERS) do validPack[p.key] = true end
 if not validPack[Cfg.shardPackTier] then Cfg.shardPackTier = "Pack1" end
 local validBatch = {}
 for _, b in ipairs(Const.SHARD_BATCHES) do validBatch[b.key] = true end
 if not validBatch[Cfg.shardBatchKey] then Cfg.shardBatchKey = "1x" end
 local validEspMaxDist = { [0] = true, [500] = true, [1500] = true, [3000] = true }
 local rawEspDist = tonumber(data.espMaxDist)
 if rawEspDist ~= nil and validEspMaxDist[rawEspDist] then
  Cfg.espMaxDist = rawEspDist
 else
  Cfg.espMaxDist = 0
 end
 local validEspRadarMode = { Threat = true, Dist = true, HighOnly = true }
 if type(data.espRadarMode) == "string" and validEspRadarMode[data.espRadarMode] then
  Cfg.espRadarMode = data.espRadarMode
 else
  Cfg.espRadarMode = "Threat"
 end
 local validEspStyle = { Compact = true, Detailed = true }
 if type(data.espStyle) == "string" and validEspStyle[data.espStyle] then
  Cfg.espStyle = data.espStyle
 else
  Cfg.espStyle = "Compact"
 end
 if type(Cfg.reexecUrl) == "string" then
  Cfg.reexecUrl = string.gsub(Cfg.reexecUrl, "%s+", "")
  if Cfg.reexecUrl ~= "" and not string.match(Cfg.reexecUrl, "^https://") then Cfg.reexecUrl = "" end
 else
  Cfg.reexecUrl = ""
 end
end
function Fn.sanitizeModeConflicts()
 if Cfg.trainEnabled.FS and Cfg.trainEnabled.PP then
  Cfg.trainEnabled.PP = false
 end
 if Cfg.autoDailyQuests or Cfg.autoWeeklyQuests or Cfg.autoBasicQuests then
  Cfg.monsterFarmEnabled = false
  Cfg.rangedSphereEnabled = false
 elseif Cfg.monsterFarmEnabled and Cfg.rangedSphereEnabled then
  Cfg.rangedSphereEnabled = false
 end
 if Cfg.monsterFarmEnabled or Cfg.rangedSphereEnabled then
  Cfg.trainEnabled.BT = false
  Cfg.trainEnabled.PP = false
 end
end
Fn.loadConfig()
Fn.sanitizeModeConflicts()
function Fn.getQueueOnTeleport()
 local candidates = {}
 local function add(candidate)
  if type(candidate) == "function" then table.insert(candidates, candidate) end
 end
 add(queue_on_teleport)
 add(queueonteleport)
 local holders = { syn, fluxus, krnl }
 for i = 1, 3 do
  local holder = holders[i]
  if type(holder) == "table" then add(holder.queue_on_teleport) end
 end
 for _, candidate in ipairs(candidates) do
  if type(candidate) == "function" then return candidate end
 end
 return nil
end
function Fn.buildReexecPayload()
 local hasUrl = type(Cfg.reexecUrl) == "string" and Cfg.reexecUrl ~= ""
 local defaultUrl = (type(Const.DEFAULT_REEXEC_URL) == "string" and Const.DEFAULT_REEXEC_URL ~= "" and Const.DEFAULT_REEXEC_URL ~= Cfg.reexecUrl) and Const.DEFAULT_REEXEC_URL or nil
 local files = { "spts_fixed.lua", "spts_cache.lua", "spts.lua" }
 local fileList = "{"
 for _, f in ipairs(files) do fileList = fileList .. string.format("%q,", f) end
 fileList = fileList .. "}"
 local payload = table.concat({
  ("if not game:IsLoaded() then game.Loaded:Wait() end"),
  ("if game.PlaceId ~= %d then return end"):format(TARGET_PLACE_ID),
  "local __e=(type(getgenv)=='function' and getgenv()) or _G",
  "if type(__e)=='table' and __e.SPTS_KeepTP==false then return end",
  "if type(__e)=='table' then if __e.SPTS_DataModel==game and __e.SPTS_LastExecJobId==game.JobId and (os.clock()-(__e.SPTS_LastExecAt or 0))<30 then return end __e.SPTS_DataModel=game; __e.SPTS_LastExecJobId=game.JobId; __e.SPTS_LastExecAt=os.clock() end",
  "local function __rd(__p)",
  "    if type(isfile)~='function' or type(readfile)~='function' then return nil end",
  "    local __okIs,__ex=pcall(isfile,__p)",
  "    if not (__okIs and __ex) then return nil end",
  "    local __okRd,__s=pcall(readfile,__p)",
  "    return (__okRd and type(__s)=='string' and __s~='') and __s or nil",
  "end",
  ("local __cfg=__rd(%q)"):format(Const.CONFIG_FILE),
  "if __cfg and string.match(__cfg,'\"keepOnTeleport\"%s*:%s*false') then return end",
  "local function __try(__src,__tag)",
  "    if type(__src)~='string' or __src=='' or type(loadstring)~='function' then return false end",
  "    local __f,__cerr=loadstring(__src)",
  "    if type(__f)~='function' then warn('[SPTS Re-exec] compile '..tostring(__tag)..':',__cerr); return false end",
  "    local __ok,__rerr=pcall(__f)",
  "    if __ok then if type(__e)=='table' then __e.SPTS_Source=__src; __e.SPTS_KeepTP=true end else warn('[SPTS Re-exec] run '..tostring(__tag)..':',__rerr) end",
  "    return __ok==true",
  "end",
 }, "\n") .. "\n"
 if hasUrl then
  payload = payload .. ("local __okUrl,__urlSrc=pcall(function() return game:HttpGet(%q) end)\nif __okUrl and __try(__urlSrc,'url') then return end\n"):format(Cfg.reexecUrl)
 end
 payload = payload .. ("for _,__f in ipairs(%s) do\n" .. "    local __src=__rd(__f)\n" .. "    if __src and __try(__src,__f) then return end\n" .. "end\n"):format(fileList)
 if defaultUrl then
  payload = payload .. ("local __okDef,__defSrc=pcall(function() return game:HttpGet(%q) end)\nif __okDef and __try(__defSrc,'default-url') then return end\n"):format(defaultUrl)
 end
 return payload
end
function Fn.clearReexecQueueFlags()
 State.teleportQueued = false
 State.teleportPayload = nil
 env.SPTS_QueuedTeleportPayload = nil
 env.SPTS_QueuedTeleportJob = nil
end
function Fn.queueReexec()
 if State.destroyed or not Cfg.keepOnTeleport then return false end
 Fn.saveConfig()
 if not Fn.isFile("spts_cache.lua") and type(env.SPTS_Source) == "string" and #env.SPTS_Source > 1000 then
  Fn.writeFile("spts_cache.lua", env.SPTS_Source)
 end
 local qFn = Fn.getQueueOnTeleport()
 if type(qFn) ~= "function" then return false end
 local payload = Fn.buildReexecPayload()
 if not payload then return false end
 if State.teleportQueued and State.teleportPayload == payload then return true end
 if env.SPTS_QueuedTeleportPayload == payload and env.SPTS_QueuedTeleportJob == game.JobId then
  State.teleportQueued = true
  State.teleportPayload = payload
  return true
 end
 env.SPTS_KeepTP = true
 local ok = Fn.try("teleport-queue", qFn, payload)
 if ok then
  State.teleportQueued = true
  State.teleportPayload = payload
  env.SPTS_QueuedTeleportPayload = payload
  env.SPTS_QueuedTeleportJob = game.JobId
  if UI.updateMiscHint then UI.updateMiscHint() end
  return true
 end
 return false
end
function Fn.formatNum(n)
 n = tonumber(n) or 0
 if n ~= n then return "0" end
 if n == math.huge then return "inf" end
 if n == -math.huge then return "-inf" end
 local sign = ""
 if n < 0 then sign = "-"; n = -n end
 local idx = 1
 while n >= 1000 and idx < #Const.SUFFIXES do n = n / 1000; idx = idx + 1 end
 if idx == 1 then return sign .. tostring(math.floor(n)) end
 return sign .. string.format("%.2f%s", n, Const.SUFFIXES[idx])
end
function Fn.parseStatText(str)
 if type(str) ~= "string" then return nil end
 local clean = string.gsub(str, ",", "")
 local sci = string.match(clean, "([%-]?%d*%.?%d+[eE][%-+]?%d+)")
 if sci then return tonumber(sci) end
 local unknownAttachedSuffix = false
 for numStr, space, suffix in string.gmatch(clean, "([%-]?%d*%.?%d+)(%s*)([A-Za-z]+)") do
  local mult = Const.MULT_MAP[string.lower(suffix)]
  if mult then
   return (tonumber(numStr) or 0) * mult
  elseif space == "" and #suffix <= 3 then
   unknownAttachedSuffix = true
  end
 end
 if unknownAttachedSuffix then return nil end
 local numStr = string.match(clean, "([%-]?%d*%.?%d+)")
 return tonumber(numStr)
end
function Fn.sha256Hex(msg)
 if type(msg) ~= "string" then return nil end
 local band, bxor, bnot, rrot, rsh = bit32.band, bit32.bxor, bit32.bnot, bit32.rrotate, bit32.rshift
 local k = {
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
 }
 local len = #msg
 local bitLen = len * 8
 local padLen = (55 - len) % 64
 local hi = math.floor(bitLen / 4294967296)
 local lo = bitLen % 4294967296
 local padded = msg .. string.char(128) .. string.rep("\0", padLen) .. string.char(
  band(rsh(hi, 24), 255), band(rsh(hi, 16), 255), band(rsh(hi, 8), 255), band(hi, 255),
  band(rsh(lo, 24), 255), band(rsh(lo, 16), 255), band(rsh(lo, 8), 255), band(lo, 255)
 )
 local h0, h1, h2, h3 = 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a
 local h4, h5, h6, h7 = 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
 local w = table.create(64, 0)
 for blk = 1, #padded, 64 do
  for i = 1, 16 do
   local o = blk + (i - 1) * 4
   local b1, b2, b3, b4 = string.byte(padded, o, o + 3)
   w[i] = ((b1 * 256 + b2) * 256 + b3) * 256 + b4
  end
  for i = 17, 64 do
   local w15, w2 = w[i - 15], w[i - 2]
   local s0 = bxor(rrot(w15, 7), rrot(w15, 18), rsh(w15, 3))
   local s1 = bxor(rrot(w2, 17), rrot(w2, 19), rsh(w2, 10))
   w[i] = band(w[i - 16] + s0 + w[i - 7] + s1, 0xffffffff)
  end
  local a, b, c, d, e, f, g, h = h0, h1, h2, h3, h4, h5, h6, h7
  for i = 1, 64 do
   local s1 = bxor(rrot(e, 6), rrot(e, 11), rrot(e, 25))
   local ch = bxor(band(e, f), band(bnot(e), g))
   local t1 = band(h + s1 + ch + k[i] + w[i], 0xffffffff)
   local s0 = bxor(rrot(a, 2), rrot(a, 13), rrot(a, 22))
   local maj = bxor(band(a, b), band(a, c), band(b, c))
   local t2 = band(s0 + maj, 0xffffffff)
   h = g; g = f; f = e; e = band(d + t1, 0xffffffff)
   d = c; c = b; b = a; a = band(t1 + t2, 0xffffffff)
  end
  h0 = band(h0 + a, 0xffffffff); h1 = band(h1 + b, 0xffffffff)
  h2 = band(h2 + c, 0xffffffff); h3 = band(h3 + d, 0xffffffff)
  h4 = band(h4 + e, 0xffffffff); h5 = band(h5 + f, 0xffffffff)
  h6 = band(h6 + g, 0xffffffff); h7 = band(h7 + h, 0xffffffff)
 end
 return string.format("%08x%08x%08x%08x%08x%08x%08x%08x", h0, h1, h2, h3, h4, h5, h6, h7)
end
function Fn.jitterInterval(baseSecs, pct, seed)
 local base = tonumber(baseSecs) or 0
 if base <= 0 then return 0 end
 local p = math.clamp(tonumber(pct) or 0, 0, 0.5)
 if p <= 0 then return base end
 local x = bit32.band(math.floor(tonumber(seed) or 1), 0xffffffff)
 if x == 0 then x = 0x6d2b79f5 end
 x = bit32.bxor(x, bit32.lshift(x, 13))
 x = bit32.bxor(x, bit32.rshift(x, 17))
 x = bit32.bxor(x, bit32.lshift(x, 5))
 x = bit32.bxor(x, bit32.lshift(x, 13))
 x = bit32.bxor(x, bit32.rshift(x, 17))
 x = bit32.bxor(x, bit32.lshift(x, 5))
 local unit = (bit32.band(x, 0xffff) / 65535) * 2 - 1
 return base * (1 + unit * p)
end
function Fn.nextJitteredDelay(baseSecs, pct)
 if State.jitterSeed == 0 then
  local s = math.floor((os.clock() * 100000) % 2147483647)
  local jid = tostring(game and game.JobId or "")
  for i = 1, #jid do
   s = bit32.band(s * 33 + string.byte(jid, i), 0x7fffffff)
  end
  State.jitterSeed = (s == 0) and 0x51a7beef or s
 end
 State.jitterSeq = (State.jitterSeq or 0) + 1
 return Fn.jitterInterval(baseSecs, pct, State.jitterSeed + State.jitterSeq)
end
-- Section: 04-client-data - client data, location scans and stat accessors
function Fn.snapToGround(pos)
 if typeof(pos) ~= "Vector3" then return pos end
 local now = os.clock()
 if State.lastGroundSnapPos and (pos - State.lastGroundSnapPos).Magnitude < 1.0 and (now - (State.lastGroundSnapTick or 0)) < 0.25 and State.lastGroundSnapResult then
  return State.lastGroundSnapResult
 end
 local params = State.groundRayParams
 if not params then
  params = RaycastParams.new()
  params.FilterType = Enum.RaycastFilterType.Exclude
  Fn.try("client-data", function() params.RespectCanCollide = true end)
  State.groundRayParams = params
 end
 local ignore = {}
 if LocalPlayer.Character then table.insert(ignore, LocalPlayer.Character) end
 local monstersFolder = Svc.Workspace:FindFirstChild("Monsters")
 if monstersFolder then table.insert(ignore, monstersFolder) end
 local monsterSpawns = Svc.Workspace:FindFirstChild("MonsterSpawns")
 if monsterSpawns then table.insert(ignore, monsterSpawns) end
 local map = Svc.Workspace:FindFirstChild("Map")
 local cols = map and map:FindFirstChild("Training_Collisions")
 if cols then table.insert(ignore, cols) end
 if State.localZonePad then table.insert(ignore, State.localZonePad) end
 if State.localSafePad then table.insert(ignore, State.localSafePad) end
 for _, plr in ipairs(Svc.Players:GetPlayers()) do
  if plr.Character then table.insert(ignore, plr.Character) end
 end
 params.FilterDescendantsInstances = ignore
 local result = Svc.Workspace:Raycast(pos + Vector3.new(0, 12, 0), Vector3.new(0, -60, 0), params)
 local out = (result and result.Position) and (result.Position + Vector3.new(0, 3, 0)) or pos
 State.lastGroundSnapPos = pos
 State.lastGroundSnapResult = out
 State.lastGroundSnapTick = now
 return out
end
function Fn.getClientData()
 local cpd = nil
 if type(getrenv) == "function" then
  local ok, renv = pcall(getrenv)
  if ok and type(renv) == "table" and type(renv._G) == "table" and type(renv._G.ClientPlrData) == "table" then
   cpd = renv._G.ClientPlrData
  end
 end
 if not cpd and type(_G) == "table" and type(_G.ClientPlrData) == "table" then cpd = _G.ClientPlrData end
 if type(cpd) == "table" then State.cpdRef = cpd end
 return cpd
end
function Fn.getTrainingFloorMinNormal(statKey, partName)
 if statKey == "FS" and partName == "TrainingArea_3" then return 0.50 end
 return 0.85
end
function Fn.getCDS()
 if State.cdsCache then return State.cdsCache end
 local mods = Svc.ReplicatedStorage:FindFirstChild("Modules")
 local mod = mods and mods:FindFirstChild("ClientDataStorage_Module")
 if mod then
  local ok, res = pcall(require, mod)
  if ok and type(res) == "table" then
   if type(res.BT_Training) == "table" or type(res.Quest_INFO) == "table" then State.cdsCache = res end
   return res
  end
 end
 return nil
end
function Fn.getCRCMod()
 if State.crcModCache then return State.crcModCache end
 local ps = LocalPlayer and LocalPlayer:FindFirstChild("PlayerScripts")
 local ls = ps and ps:FindFirstChild("LocalScript")
 local mod = ls and ls:FindFirstChild("ClientRemoteController_Module")
 if mod then
  local ok, res = pcall(require, mod)
  if ok and type(res) == "table" then
   if type(res.DataStorage) == "table" or type(res.Quest_INFO) == "table" then State.crcModCache = res end
   return res
  end
 end
 return nil
end
function Fn.getItemConfig()
 if State.itemCfgCache then return State.itemCfgCache end
 local mods = Svc.ReplicatedStorage:FindFirstChild("Modules")
 local mod = mods and mods:FindFirstChild("ItemConfig")
 if mod then
  local ok, res = pcall(require, mod)
  if ok and type(res) == "table" then
   if type(res.Items) == "table" then State.itemCfgCache = res end
   return res
  end
 end
 return nil
end
function Fn.getItemShopConfig()
 if State.itemShopCfgCache then return State.itemShopCfgCache end
 local mods = Svc.ReplicatedStorage:FindFirstChild("Modules")
 local mod = mods and mods:FindFirstChild("ItemShopConfig")
 if mod then
  local res = nil
  local ok = Fn.try("client-data", function() res = require(mod) end)
  if ok and type(res) == "table" then
   if type(res.GetAllShopItems) == "function" then State.itemShopCfgCache = res end
   return res
  end
 end
 return nil
end
function Fn.getSpecialQuestCfg()
 if State.specialQuestCfgCache then return State.specialQuestCfgCache end
 local mods = Svc.ReplicatedStorage:FindFirstChild("Modules")
 local sq = mods and mods:FindFirstChild("SpecialQuest")
 local mod = sq and sq:FindFirstChild("SpecialQuestConfig")
 if mod then
  local ok, res = pcall(require, mod)
  if ok and type(res) == "table" then
   if type(res.Quests) == "table" then State.specialQuestCfgCache = res end
   return res
  end
 end
 return nil
end
function Fn.getEventHub()
 if State.eventHubCache then return State.eventHubCache end
 local mods = Svc.ReplicatedStorage:FindFirstChild("Modules")
 local mod = mods and mods:FindFirstChild("EventHub")
 if mod then
  local res = nil
  local ok = Fn.try("client-data", function() res = require(mod) end)
  if ok and type(res) == "table" then
   if type(res.Sets) == "table" then State.eventHubCache = res end
   return res
  end
 end
 return nil
end
function Fn.scorePpSpotCandidate(skyClear, topMargin, distFromCenter)
 local skyBonus = (skyClear == true) and 100 or 0
 local tm = math.min(math.max(0, tonumber(topMargin) or 0), 15)
 local dc = math.max(0, tonumber(distFromCenter) or 0)
 return skyBonus + tm * 5 - dc * 0.35
end
function Fn.buildDynamicZoneEntry(statKey, idx, rawEntry, partName, pos)
 local re = type(rawEntry) == "table" and rawEntry or {}
 local req = type(re.Req) == "table" and re.Req or {}
 local reqVal, safeReqVal, reqMqVal = 0, 0, nil
 if statKey == "BT" then
  reqVal = (tonumber(re.Damage) and (tonumber(re.Damage) * 2)) or 0
  safeReqVal = reqVal * 4
 elseif statKey == "PP" then
  reqVal = tonumber(req.PsychicPower) or 0
  safeReqVal = reqVal
  reqMqVal = tonumber(req.MainQuest) or 1
 elseif statKey == "FS" then
  reqVal = tonumber(req.FistStrength) or 0
  safeReqVal = reqVal
  reqMqVal = tonumber(req.MainQuest) or 10
 end
 local nm = (type(re.name) == "string" and re.name ~= "") and re.name or (tostring(statKey) .. " Zone " .. tostring(idx))
 return {
  key = tostring(statKey) .. "_Dyn" .. tostring(idx),
  zoneIdx = idx,
  name = nm,
  req = reqVal,
  safeReq = safeReqVal,
  reqMQ = reqMqVal,
  partName = partName,
  fallbackPos = pos,
  dynamic = true,
 }
end
function Fn.diffNewGameContent(liveCounts, baseCounts)
 local lc = type(liveCounts) == "table" and liveCounts or {}
 local bc = type(baseCounts) == "table" and baseCounts or { btZones = 8, btChains = 11, ppZones = 18, fsZones = 6, fsWeights = 21, monsters = 10, ranks = 22 }
 local parts = {}
 local specs = {
  { "btZones", "BT zones" },
  { "btChains", "BT chains" },
  { "ppZones", "PP zones" },
  { "fsZones", "FS zones" },
  { "fsWeights", "FS weights" },
  { "monsters", "monsters" },
  { "ranks", "ranks" },
 }
 for _, sp in ipairs(specs) do
  local d = (tonumber(lc[sp[1]]) or 0) - (tonumber(bc[sp[1]]) or 0)
  if d > 0 then table.insert(parts, ("+%d %s"):format(math.floor(d), sp[2])) end
 end
 return (#parts > 0) and table.concat(parts, " · ") or nil
end
function Fn.syncDynamicGameMetadata()
 local cds = Fn.getCDS()
 local addedZones = {}
 local addedMonsters = false
 if type(cds) == "table" then
  local trainKeys = { BT = "BT_Training", PP = "PP_Training", FS = "FS_Training" }
  for sk, cdsKey in pairs(trainKeys) do
   local tbl = cds[cdsKey]
   local cfg = Const.STAT_CONFIGS[sk]
   if type(tbl) == "table" and cfg and type(cfg.zones) == "table" and #tbl > #cfg.zones then
    for idx = #cfg.zones + 1, #tbl do
     local entry = asTable(tbl[idx])
     if entry then
      local bip = type(entry.Req) == "table" and entry.Req.BeInPart or nil
      local pName = (typeof(bip) == "Instance") and bip.Name or nil
      local pPos = (typeof(bip) == "Instance" and bip:IsA("BasePart")) and bip.Position or nil
      table.insert(cfg.zones, Fn.buildDynamicZoneEntry(sk, idx, entry, pName, pPos))
      addedZones[sk] = true
     end
    end
   end
  end
 end
 local ms = Svc.Workspace:FindFirstChild("MonsterSpawns")
 if ms then
  local knownIds = {}
  for _, m in ipairs(Const.MONSTER_LIST) do knownIds[m.id] = true end
  for _, child in ipairs(ms:GetChildren()) do
   local id = tonumber(child.Name)
   if id and id > 10 and id < 100 and not knownIds[id] then
    knownIds[id] = true
    local nm = tostring(child:GetAttribute("MonsterName") or child:GetAttribute("Name") or ("Monster " .. tostring(id)))
    local area = tostring(child:GetAttribute("Area") or "New Area")
    local btR = tonumber(child:GetAttribute("BTReq")) or 0
    local fsR = tonumber(child:GetAttribute("FSReq")) or 0
    local ppR = tonumber(child:GetAttribute("PPReq")) or 0
    local pos = child:IsA("BasePart") and child.Position or (child:IsA("Model") and child:GetPivot().Position or nil)
    table.insert(Const.MONSTER_LIST, {
     id = id, key = "M" .. tostring(id), name = nm, area = area, fallbackPos = pos,
     btReq = btR, fsReq = fsR, ppReq = ppR, tpReq = btR + fsR + ppR, dynamic = true,
    })
    addedMonsters = true
   end
  end
 end
 local nonEventMonsters = 0
 for _, m in ipairs(Const.MONSTER_LIST) do
  if not m.eventOnly then nonEventMonsters = nonEventMonsters + 1 end
 end
 local crc = Fn.getCRCMod()
 local ri = crc and crc.DataStorage and crc.DataStorage.Rank_INFO
 local diffStr = Fn.diffNewGameContent({
  btZones = (type(cds) == "table" and type(cds.BT_Training) == "table") and #cds.BT_Training or #Const.STAT_CONFIGS.BT.zones,
  btChains = (type(cds) == "table" and type(cds.BT_Weight) == "table") and #cds.BT_Weight or #Const.CHAIN_TIERS,
  ppZones = (type(cds) == "table" and type(cds.PP_Training) == "table") and #cds.PP_Training or #Const.STAT_CONFIGS.PP.zones,
  fsZones = (type(cds) == "table" and type(cds.FS_Training) == "table") and #cds.FS_Training or #Const.STAT_CONFIGS.FS.zones,
  fsWeights = (type(cds) == "table" and type(cds.FS_Weight) == "table") and #cds.FS_Weight or #Const.FS_WEIGHT_TIERS,
  monsters = nonEventMonsters,
  ranks = (type(ri) == "table") and #ri or #Const.RANK_TP_REQS,
 }, nil)
 State.dynamicContentNotice = diffStr
 if diffStr and State.dynamicContentNotifiedSig ~= diffStr then
  State.dynamicContentNotifiedSig = diffStr
  if Fn.notifyUi then Fn.notifyUi("New SPTS Content Auto-Loaded", diffStr, 6, "sparkles") end
 end
 if UI.areaDropdowns and Fn.buildZoneDropdownSpec then
  for sk in pairs(addedZones) do
   local dd = UI.areaDropdowns[sk]
   if dd and type(dd.Refresh) == "function" then
    local spec = Fn.buildZoneDropdownSpec(sk)
    UI.optionMaps.zones[sk] = spec
    Fn.try("client-data", function() dd:Refresh(spec.options) end)
   end
  end
 end
 if addedMonsters and UI.monsterDropdown and type(UI.monsterDropdown.Refresh) == "function" and Fn.buildMonsterDropdownSpec then
  local mSpec = Fn.buildMonsterDropdownSpec()
  UI.optionMaps.monsters = mSpec
  Fn.try("client-data", function() UI.monsterDropdown:Refresh(mSpec.options) end)
 end
end
function Fn.scanAllLocations()
 State.lastLocationScanTick = os.clock()
 Fn.syncDynamicGameMetadata()
 local liveComplete = true
 State.discoveredZones = State.discoveredZones or { BT = {}, FS = {}, PP = {}, MS = {}, JP = {} }
 State.discoveredZoneParts = State.discoveredZoneParts or { BT = {}, FS = {}, PP = {}, MS = {}, JP = {} }
 State.zoneNeedsPad = State.zoneNeedsPad or { BT = {}, FS = {}, PP = {}, MS = {}, JP = {} }
 State.discoveredSpecials = State.discoveredSpecials or {}
 local map = Svc.Workspace:FindFirstChild("Map")
 local cols = map and map:FindFirstChild("Training_Collisions")
 local rayParams = RaycastParams.new()
 rayParams.FilterType = Enum.RaycastFilterType.Exclude
 Fn.try("client-data", function() rayParams.RespectCanCollide = true end)
 local rayIgnore = {}
 if LocalPlayer and LocalPlayer.Character then table.insert(rayIgnore, LocalPlayer.Character) end
 if State.localSafePad then table.insert(rayIgnore, State.localSafePad) end
 if State.localZonePad then table.insert(rayIgnore, State.localZonePad) end
 local monstersFolder = Svc.Workspace:FindFirstChild("Monsters")
 if monstersFolder then table.insert(rayIgnore, monstersFolder) end
 if cols then table.insert(rayIgnore, cols) end
 for _, plr in ipairs(Svc.Players:GetPlayers()) do
  if plr.Character then table.insert(rayIgnore, plr.Character) end
 end
 rayParams.FilterDescendantsInstances = rayIgnore
 local function resolveTrainingPartPos(part, statKey)
  local center = part.Position
  local half = part.Size * 0.5
  local minY = center.Y - half.Y
  local maxY = center.Y + half.Y
  local isFsOrb = (statKey == "FS") and (part.Name == "TrainingArea_4" or part.Name == "TrainingArea_5" or part.Name == "TrainingArea_6")
  if isFsOrb then
   local orbHit = Svc.Workspace:Raycast(Vector3.new(center.X, maxY + 12, center.Z), Vector3.new(0, -(part.Size.Y + 30), 0), rayParams)
   if orbHit and orbHit.Instance and orbHit.Instance.CanCollide then
    return Vector3.new(center.X, math.min(maxY - 1.5, orbHit.Position.Y + 3.0), center.Z), false
   end
   return center, true
  end
  if statKey == "PP" then
   local marginXZ = math.min(3.0, math.min(half.X, half.Z) * 0.25)
   local minTopM = math.min(5.0, half.Y * 0.45)
   local stepX = math.max(3.5, (part.Size.X - marginXZ * 2) / 8)
   local stepZ = math.max(3.5, (part.Size.Z - marginXZ * 2) / 8)
   local bestPos, bestScore = nil, -1e9
   for lx = -(half.X - marginXZ), (half.X - marginXZ), stepX do
    for lz = -(half.Z - marginXZ), (half.Z - marginXZ), stepZ do
     local wpTop = part.CFrame:PointToWorldSpace(Vector3.new(lx, half.Y - 0.5, lz))
     local hit = Svc.Workspace:Raycast(wpTop, Vector3.new(0, -(part.Size.Y + 6), 0), rayParams)
     if hit and hit.Instance and hit.Instance.CanCollide and hit.Normal.Y >= 0.85 then
      local standPos = Vector3.new(hit.Position.X, hit.Position.Y + 3.0, hit.Position.Z)
      local loc = part.CFrame:PointToObjectSpace(standPos)
      local topM = half.Y - loc.Y
      if math.abs(loc.X) <= (half.X - 1.5) and math.abs(loc.Z) <= (half.Z - 1.5)
       and loc.Y >= (-half.Y + 0.5) and topM >= minTopM then
       local torso = standPos + Vector3.new(0, 1.0, 0)
       local cramped = false
       for _, dir in ipairs({ Vector3.new(2.2, 0, 0), Vector3.new(-2.2, 0, 0), Vector3.new(0, 0, 2.2), Vector3.new(0, 0, -2.2) }) do
        if Svc.Workspace:Raycast(torso, dir, rayParams) then cramped = true; break end
       end
       if not cramped then
        local skyClear = Svc.Workspace:Raycast(standPos + Vector3.new(0, 1.5, 0), Vector3.new(0, 40, 0), rayParams) == nil
        local sc = Fn.scorePpSpotCandidate(skyClear, topM, math.sqrt(lx * lx + lz * lz))
        if sc > bestScore then
         bestScore = sc
         bestPos = standPos
        end
       end
      end
     end
    end
   end
   if bestPos then return bestPos, false end
   return center, true
  end
  local function rayFloor(x, z, startY)
   local hit = Svc.Workspace:Raycast(Vector3.new(x, startY, z), Vector3.new(0, -(startY - minY + 18), 0), rayParams)
   if not hit or not hit.Instance or not hit.Instance.CanCollide then return nil end
   local standY = hit.Position.Y + 3.0
   if standY >= (minY - 2) and standY <= (maxY + 3) then return hit end
   return nil
  end
 local startY = math.min(maxY - 0.5, center.Y + math.min(half.Y * 0.6, 8))
 local minFloorNormal = Fn.getTrainingFloorMinNormal(statKey, part.Name)
  local centerHit = rayFloor(center.X, center.Z, startY) or rayFloor(center.X, center.Z, maxY + 2)
 if centerHit and centerHit.Normal.Y >= minFloorNormal then
   return Vector3.new(center.X, centerHit.Position.Y + 3.0, center.Z), false
  end
  local rx = math.max(2, math.min(half.X * 0.5, 6))
  local rz = math.max(2, math.min(half.Z * 0.5, 6))
  for _, off in ipairs({
   Vector3.new(rx, 0, 0), Vector3.new(-rx, 0, 0),
   Vector3.new(0, 0, rz), Vector3.new(0, 0, -rz),
  }) do
   local h = rayFloor(center.X + off.X, center.Z + off.Z, startY)
  if h and h.Normal.Y >= minFloorNormal then
    return Vector3.new(center.X + off.X, h.Position.Y + 3.0, center.Z + off.Z), false
   end
  end
  if centerHit then
   return Vector3.new(center.X, centerHit.Position.Y + 3.0, center.Z), false
  end
  return center, true
 end
 local colFolders = {
  BT = cols and cols:FindFirstChild("BodyToughness"),
  FS = cols and cols:FindFirstChild("FistStrength"),
  PP = cols and cols:FindFirstChild("PsychicPower"),
 }
 for statKey, cfg in pairs(Const.STAT_CONFIGS) do
  local folder = colFolders[statKey]
  for idx, tier in ipairs(cfg.zones) do
   local pos, needsPad = nil, false
   if folder and tier.partName then
    local part = folder:FindFirstChild(tier.partName)
    if part and part:IsA("BasePart") then State.discoveredZoneParts[statKey][idx] = part; pos, needsPad = resolveTrainingPartPos(part, statKey) end
   end
   if pos then
    State.discoveredZones[statKey][idx] = pos
    State.zoneNeedsPad[statKey][idx] = needsPad
   else
    if tier.partName then liveComplete = false end
    if not State.discoveredZones[statKey][idx] and tier.fallbackPos then
     State.discoveredZones[statKey][idx] = tier.fallbackPos
     State.zoneNeedsPad[statKey][idx] = false
    end
   end
  end
 end
 local function modelOrPartPos(inst, snap)
  if not inst then return nil end
  local p = nil
  if inst:IsA("BasePart") then
   p = inst.Position
  elseif inst:IsA("Model") then
   p = inst:GetPivot().Position
  end
  if p then return snap and Fn.snapToGround(p + Vector3.new(0, 2, 0)) or p end
  return nil
 end
 local questNpc = map and map:FindFirstChild("QuestNPC")
 local specNpc = Svc.Workspace:FindFirstChild("SpecialNpcs")
 local afkMs = map and map:FindFirstChild("AFK_MS")
 local afkJs = map and map:FindFirstChild("AFK_JS")
 local liveSpecialMap = {
  ShopKeeper = questNpc and questNpc:FindFirstChild("ShopKeeper"),
  ShardCollector = questNpc and questNpc:FindFirstChild("Shard Collector"),
  Sathopian = (questNpc and questNpc:FindFirstChild("Sathopian")) or Svc.ReplicatedStorage:FindFirstChild("SathPart"),
  FrostWraith = specNpc and specNpc:FindFirstChild("FrostWraith"),
  DemonBroker = specNpc and specNpc:FindFirstChild("DemonBroker"),
  AFK_MS = afkMs and afkMs:FindFirstChild("AFK_Run"),
  AFK_JS = afkJs and afkJs:FindFirstChild("AFK_Jump"),
  Spawn = (map and map:FindFirstChild("SpawnLocation")) or Svc.Workspace:FindFirstChildOfClass("SpawnLocation"),
 }
 for _, sp in ipairs(Const.SPECIAL_LOCATIONS) do
  local inst = liveSpecialMap[sp.key] or (specNpc and specNpc:FindFirstChild(sp.key))
  local p = modelOrPartPos(inst, true)
  if p then
   State.discoveredSpecials[sp.key] = p
  else
   if not sp.optional then liveComplete = false end
   if not State.discoveredSpecials[sp.key] then State.discoveredSpecials[sp.key] = sp.fallbackPos end
  end
 end
 State.locationsLiveComplete = liveComplete
end
Fn.scanAllLocations()
function Fn.getCharParts()
 if not LocalPlayer then
  LocalPlayer = Svc.Players.LocalPlayer
  if not LocalPlayer then return nil, nil, nil end
 end
 local char = LocalPlayer.Character
 if not char or not char.Parent then return nil, nil, nil end
 local hum = char:FindFirstChildOfClass("Humanoid")
 local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
 if not hum or not root or hum.Health <= 0 then return nil, nil, nil end
 return char, hum, root
end
function Fn.getStatValueOrNil(statKey)
 local cfg = Const.STAT_CONFIGS[statKey]
 if not cfg then return nil end
 local cpd = Fn.getClientData()
 if type(cpd) == "table" then
  for _, name in ipairs(cfg.statNames) do
   local v = tonumber(cpd[name])
   if v then return v end
  end
 end
 local stats = LocalPlayer and (LocalPlayer:FindFirstChild("PrivateStats") or LocalPlayer:FindFirstChild("leaderstats"))
 if stats then
  for _, name in ipairs(cfg.statNames) do
   local obj = stats:FindFirstChild(name)
   if obj and tonumber(obj.Value) then return tonumber(obj.Value) end
  end
 end
 return nil
end
function Fn.getStatValue(statKey)
 return Fn.getStatValueOrNil(statKey) or 0
end
function Fn.getExtraStatOrNil(names)
 if type(names) ~= "table" then return nil end
 local cpd = Fn.getClientData()
 local wantShard, wantToken = false, false
 for _, name in ipairs(names) do
  local low = string.lower(tostring(name))
  if string.find(low, "shard", 1, true) then wantShard = true end
  if string.find(low, "token", 1, true) then wantToken = true end
 end
 if type(cpd) == "table" then
  if wantShard then
   if type(cpd.Items) == "table" and tonumber(cpd.Items.Shard) then return tonumber(cpd.Items.Shard) end
   if tonumber(cpd.Shard) then return tonumber(cpd.Shard) end
  end
  if wantToken and tonumber(cpd.Token) then return tonumber(cpd.Token) end
 end
 local sg = Fn.getScreenGui()
 if sg then
  if wantShard then
   local cf = sg:FindFirstChild("CraftFrame")
   local amt = cf and cf:FindFirstChild("Amount_txt")
   if amt and amt:IsA("TextLabel") then
    local parsed = Fn.parseStatText(amt.Text)
    if parsed then return parsed end
   end
  end
  if wantToken then
   local gemBtn = sg:FindFirstChild("CurrentGemImgBtn")
   local amt = gemBtn and gemBtn:FindFirstChild("AmountTxtBtn")
   if amt and (amt:IsA("TextButton") or amt:IsA("TextLabel")) then
    local parsed = Fn.parseStatText(amt.Text)
    if parsed then return parsed end
   end
  end
 end
 return nil
end
function Fn.getExtraStat(names)
 return Fn.getExtraStatOrNil(names) or 0
end
function Fn.getScreenGui()
 local pGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
 return pGui and pGui:FindFirstChild("ScreenGui")
end
-- Section: 05-ui-primitives - GUI constructors, remote helpers, gain tracking, upgrade helpers
function Fn.mk(cls, props, parent, radius, strokeCol)
 local inst = Instance.new(cls)
 if type(props) == "table" then
  for k, v in pairs(props) do inst[k] = v end
 end
 if radius then
  local c = Instance.new("UICorner")
  c.CornerRadius = UDim.new(0, radius)
  c.Parent = inst
 end
 if strokeCol then
  local s = Instance.new("UIStroke")
  s.Color = strokeCol
  s.Thickness = 1
  s.Parent = inst
 end
 if parent then inst.Parent = parent end
 return inst
end
function Fn.pickDropdownFirst(val)
 if type(val) == "table" then return val[1] end
 return val
end
function Fn.isValidRayfieldSource(src, expectedSha)
 if type(src) ~= "string" or #src < 50000 then return false end
 local head = string.lower(string.sub(src, 1, 256))
 if string.find(head, "<!doctype", 1, true) or string.find(head, "<html", 1, true) then return false end
 if string.find(src, "Rayfield", 1, true) == nil or string.find(src, "CreateWindow", 1, true) == nil then return false end
 if type(expectedSha) == "string" and expectedSha ~= "" then
  return Fn.sha256Hex(src) == string.lower(expectedSha)
 end
 return true
end
function Fn.dropdownSelectionSet(val)
 local set = {}
 if type(val) == "table" then
  for _, v in ipairs(val) do
   if type(v) == "string" then set[v] = true end
  end
 elseif type(val) == "string" then
  set[val] = true
 end
 return set
end
function Fn.flagsToOptionList(flagMap, orderedSpecs)
 local out = {}
 if type(flagMap) ~= "table" or type(orderedSpecs) ~= "table" then return out end
 for _, spec in ipairs(orderedSpecs) do
  if flagMap[spec.key] == true then table.insert(out, spec.label) end
 end
 return out
end
function Fn.optionListToFlags(selectedOpts, orderedSpecs)
 local chosen = Fn.dropdownSelectionSet(selectedOpts)
 local out = {}
 if type(orderedSpecs) ~= "table" then return out end
 for _, spec in ipairs(orderedSpecs) do
  out[spec.key] = chosen[spec.label] == true
 end
 return out
end
function Fn.setParagraphIfChanged(paraObj, cacheKey, title, content)
 if not paraObj or type(paraObj.Set) ~= "function" then return false end
 local tStr = tostring(title or "")
 local cStr = tostring(content or "")
 local sig = tStr .. "\n" .. cStr
 if cacheKey and State[cacheKey] == sig then return false end
 if cacheKey then State[cacheKey] = sig end
 Fn.try("ui", function() paraObj:Set({ Title = tStr, Content = cStr }) end)
 return true
end
function Fn.stopAllAutomation()
 for _, sk in ipairs(Const.STAT_KEYS) do Cfg.trainEnabled[sk] = false end
 Cfg.autoBasicQuests = false
 Cfg.autoDailyQuests = false
 Cfg.autoWeeklyQuests = false
 Cfg.monsterFarmEnabled = false
 Cfg.rangedSphereEnabled = false
 State.rangedSphereAtPerch = false
 State.mainQuestTurnInActive = false
 State.mainQuestArrivedTick = 0
 State.mainQuestDialogOpened = false
 State.mainQuestDialogClosedTick = 0
 State.mainQuestTalkClickedTick = 0
 State.mainQuestTurnInSnapNo = nil
 if Fn.cancelGoTo then Fn.cancelGoTo() end
 State.resting = false
 State.retreatReason = nil
 State.retreatLiftY = nil
 State.retreatCooldownUntil = 0
 State.lastActiveTrainStat = nil
 State.lastZoneName = nil
 State.zoneArrivalTick = 0
 State.btInZoneTick = 0
 State.btCurrentPick = nil
 State.hpSamples = {}
 State.activeFistWeight = 0
 Fn.stopMeditation(true)
 Fn.stopSoulAttack(true)
 Fn.unequipChain(true)
 Fn.unequipWeights(true)
 Fn.unequipFistWeights(true)
 Fn.setFlightState(false, os.clock())
 Fn.unequipToolsIfHolding({ "Fist Training", "Fist Training2", "Push Up" })
 if Fn.syncAllGuiVisuals then Fn.syncAllGuiVisuals() end
 Fn.saveConfig()
end
function Fn.getRemoteEvent()
 return Svc.ReplicatedStorage:FindFirstChild("RemoteEvent")
end
function Fn.fireRemote(arg)
 local remote = Fn.getRemoteEvent()
 if remote and remote:IsA("RemoteEvent") then
  return Fn.try("ui-primitives", function()
   remote:FireServer(arg) end)
 end
 return false
end
function Fn.resetSingleTrack(statKey, curVal, now)
 State.gainTracks[statKey] = { baseVal = curVal, lastVal = curVal, startTick = now, lastGainTick = now, gained = 0, ratePerHr = 0, }
end
function Fn.resetShardTrack(curShards, now)
 State.shardTrack = { lastVal = curShards, startTick = now, lastGainTick = now, gained = 0, ratePerHr = 0, }
end
function Fn.resetAllGainTracks(now)
 for _, k in ipairs(Const.STAT_KEYS) do Fn.resetSingleTrack(k, Fn.getStatValueOrNil(k), now) end
 Fn.resetShardTrack(Fn.getExtraStatOrNil({ "Shards", "Shard" }), now)
 State.reportWindowStart = now
 State.lastAnyGainTick = now
end
Fn.resetAllGainTracks(os.clock())
function Fn.hasAnyTrackedGain()
 if (State.shardTrack and State.shardTrack.gained or 0) > 0 then return true end
 for _, k in ipairs(Const.STAT_KEYS) do
  local t = State.gainTracks[k]
  if t and t.gained > 0 then return true end
 end
 return false
end
function Fn.updateGainTracks(now)
 local cpd = Fn.getClientData()
 if not State.tracksHydrated then
  local hydrated = (type(cpd) == "table" and cpd.Finished_SetUpGuiInfo == true and (now - loadStartTick) >= 2.5)
   or (now - loadStartTick) >= 20
  if hydrated then
   State.tracksHydrated = true
   Fn.resetAllGainTracks(now)
   State.lastWebhookTick = now
   State.webhookStartedTick = now
  end
  return
 end
 local useIdleReset = (type(Cfg.webhookUrl) ~= "string" or Cfg.webhookUrl == "")
 for _, k in ipairs(Const.STAT_KEYS) do
  local cur = Fn.getStatValueOrNil(k)
  local t = State.gainTracks[k]
  if cur ~= nil and t then
   if t.lastVal == nil then
    t.baseVal = cur
    t.lastVal = cur
    t.startTick = now
    t.lastGainTick = now
   else
    local elapsed = math.max(30, now - (useIdleReset and (t.startTick or now) or (State.reportWindowStart or now)))
    if cur > t.lastVal then
     if t.gained == 0 then
      t.startTick = useIdleReset and now or (State.reportWindowStart or now)
      t.baseVal = t.lastVal
      elapsed = math.max(30, now - t.startTick)
     end
     t.gained = cur - (t.baseVal or cur)
     t.lastVal = cur
     t.lastGainTick = now
     State.lastAnyGainTick = now
     t.ratePerHr = (t.gained / elapsed) * 3600
    elseif cur < t.lastVal then
     Fn.resetSingleTrack(k, cur, now)
    elseif t.gained > 0 then
     t.ratePerHr = (t.gained / elapsed) * 3600
     if useIdleReset and (now - t.lastGainTick) > 120 then Fn.resetSingleTrack(k, cur, now) end
    end
   end
  end
 end
 local curShards = Fn.getExtraStatOrNil({ "Shards", "Shard" })
 local st = State.shardTrack
 if curShards ~= nil and st then
  if st.lastVal == nil then
   st.lastVal = curShards
   st.startTick = now
   st.lastGainTick = now
  else
   local stElapsed = math.max(30, now - (useIdleReset and (st.startTick or now) or (State.reportWindowStart or now)))
   if curShards > st.lastVal then
    if st.gained == 0 then
     st.startTick = useIdleReset and now or (State.reportWindowStart or now)
     stElapsed = math.max(30, now - st.startTick)
    end
    st.gained = st.gained + (curShards - st.lastVal)
    st.lastVal = curShards
    st.lastGainTick = now
    State.lastAnyGainTick = now
    st.ratePerHr = (st.gained / stElapsed) * 3600
   elseif curShards < st.lastVal then
    st.lastVal = curShards
   elseif st.gained > 0 then
    st.ratePerHr = (st.gained / stElapsed) * 3600
    if useIdleReset and (now - st.lastGainTick) > 120 then Fn.resetShardTrack(curShards, now) end
   end
  end
 end
 if useIdleReset and (now - State.lastAnyGainTick) > 120 then
  if Fn.hasAnyTrackedGain() then
   Fn.resetAllGainTracks(now)
  else
   State.lastAnyGainTick = now
   State.reportWindowStart = now
  end
 end
end
function Fn.computeStatMultiState(baseMult, nextMult, fullPrice, paid)
 local base = math.max(1, tonumber(baseMult) or 1)
 local nextM = tonumber(nextMult) or 0
 local full = tonumber(fullPrice) or 0
 local p = math.max(0, tonumber(paid) or 0)
 if p > 0 and full > 0 and full < math.huge and base < nextM then
  local frac = math.min(p / full, 1)
  local eff = base + (nextM - base) * frac
  local rem = math.max(0, full - p)
  local pct = math.clamp(frac * 100, 0, 100)
  return {
   effective = eff,
   base = base,
   nextMulti = nextM,
   fullPrice = full,
   paid = p,
   remaining = rem,
   pct = pct,
   isPartial = (p > 0 and rem > 0),
  }
 end
 local validFull = (full > 0 and full < math.huge) and full or nil
 return {
  effective = base,
  base = base,
  nextMulti = nextM,
  fullPrice = validFull,
  paid = 0,
  remaining = validFull,
  pct = 0,
  isPartial = false,
 }
end
function Fn.getStatMultiState(statKey)
 local info = Const.UPGRADE_INFO[statKey]
 if not info then return Fn.computeStatMultiState(1, 0, nil, 0) end
 local cpd = Fn.getClientData()
 if type(cpd) ~= "table" then return Fn.computeStatMultiState(1, 0, nil, 0) end
 local inv = type(cpd.Inventory) == "table" and cpd.Inventory or nil
 local base = inv and inv[info.multField] or 1
 local paid = (inv and info.paidField) and inv[info.paidField] or 0
 local fullPrice = cpd[info.priceField]
 local nextMulti = info.nextMultiField and cpd[info.nextMultiField] or 0
 return Fn.computeStatMultiState(base, nextMulti, fullPrice, paid)
end
function Fn.getStatMultiplier(statKey)
 return Fn.getStatMultiState(statKey).effective
end
function Fn.getNextUpgradePrice(statKey)
 return Fn.getStatMultiState(statKey).remaining
end
function Fn.formatStatMultiTagFromState(st)
 local eff = (type(st) == "table" and tonumber(st.effective)) or 1
 local baseTxt
 if eff ~= eff or eff == math.huge or eff == -math.huge or math.abs(eff) >= 1e15 then
  baseTxt = "x" .. Fn.formatNum(eff)
 else
  local rounded = math.floor(eff * 100 + 0.5) / 100
  local intPart = math.floor(rounded)
  local fracPart = rounded - intPart
  local intStr = string.format("%.0f", intPart)
  local rev = string.reverse(intStr)
  rev = string.gsub(rev, "(%d%d%d)", "%1,")
  intStr = string.gsub(string.reverse(rev), "^,", "")
  if fracPart > 1e-6 then
   local dec = string.gsub(string.gsub(string.format("%.2f", fracPart), "^0", ""), "0+$", "")
   if dec ~= "." then intStr = intStr .. dec end
  end
  baseTxt = "x" .. intStr
 end
 if type(st) == "table" and st.isPartial == true and (tonumber(st.pct) or 0) > 0 then
  local pct = tonumber(st.pct) or 0
  local pctTxt
  if pct >= 1 then
   pctTxt = "+" .. tostring(math.min(math.floor(pct), 99)) .. "%"
  else
   pctTxt = "+" .. string.format("%.1f", math.max(math.floor(pct * 10) / 10, 0.1)) .. "%"
  end
  return baseTxt .. " (" .. pctTxt .. ")"
 end
 return baseTxt
end
function Fn.formatStatMultiTag(statKey)
 return Fn.formatStatMultiTagFromState(Fn.getStatMultiState(statKey))
end
function Fn.parseGuardianUiText(guardedByVis, guardedByTxt, guardBtnVis, guardBtnTxt)
 local parts = {}
 local function trim(s)
  if type(s) ~= "string" then return "" end
  return string.match(s, "^%s*(.-)%s*$") or ""
 end
 local gTxt = trim(guardedByTxt)
 if guardedByVis == true and gTxt ~= "" then
  table.insert(parts, gTxt)
 end
 local bTxt = trim(guardBtnTxt)
 if guardBtnVis == true and bTxt ~= "" and string.lower(bTxt) ~= "guard" then
  table.insert(parts, bTxt)
 end
 return (#parts > 0) and table.concat(parts, " · ") or nil
end
function Fn.detectActiveEventFromMeta(eventBuyMulti, hasEventBoss, hasEventNpc, tokenRateText)
 local bm = tonumber(eventBuyMulti) or 1
 local txtMulti = (type(tokenRateText) == "string") and tonumber(string.match(tokenRateText, "x(%d+)")) or nil
 local effMulti = math.max(bm, txtMulti or 1)
 local active = (effMulti > 1) or (hasEventBoss == true) or (hasEventNpc == true)
 if not active then return { active = false, multi = 1, label = nil } end
 local lbl = (effMulti > 1) and ("x" .. tostring(math.floor(effMulti)) .. " Event Active") or "Event Active"
 return { active = true, multi = effMulti, label = lbl }
end
function Fn.getActiveEventInfo(forceRefresh)
 local now = os.clock()
 if not forceRefresh and type(State.eventInfoCache) == "table" and (now - (State.eventInfoTick or 0)) < 15.0 then
  return State.eventInfoCache
 end
 local bm = 1
 Fn.try("ui-primitives", function()
  local v = Svc.ReplicatedStorage:GetAttribute("EventBuyMulti")
  if tonumber(v) then bm = tonumber(v) end
 end)
 local ms = Svc.Workspace:FindFirstChild("MonsterSpawns")
 local hasBoss = (ms ~= nil) and (ms:FindFirstChild("101") ~= nil)
 local specNpc = Svc.Workspace:FindFirstChild("SpecialNpcs")
 local hasNpc = false
 if specNpc then
  for _, sp in ipairs(Const.SPECIAL_LOCATIONS) do
   if sp.optional == true and specNpc:FindFirstChild(sp.key) ~= nil then
    hasNpc = true
    break
   end
  end
 end
 local rateTxt = (Fn.getTokenRateText and Fn.getTokenRateText()) or nil
 local info = Fn.detectActiveEventFromMeta(bm, hasBoss, hasNpc, rateTxt)
 State.eventInfoCache = info
 State.eventInfoTick = now
 return info
end
function Fn.parseGuardianNames(guardedByTxt)
 if type(guardedByTxt) ~= "string" then return {} end
 local body = string.match(guardedByTxt, "^%s*[Gg]uarded%s+[Bb]y%s*:?%s*(.+)$")
 if not body or body == "" then return {} end
 local names = {}
 for tok in string.gmatch(body, "[^,]+") do
  local nm = string.match(tok, "^%s*(.-)%s*$") or ""
  if nm ~= "" then table.insert(names, nm) end
 end
 return names
end
function Fn.dismissGuardians()
 local sg = Fn.getScreenGui()
 if not sg then return false, "ScreenGui unavailable" end
 local dismissed = 0
 local gb = sg:FindFirstChild("GuardedBy_Txt")
 if gb and gb:IsA("GuiObject") and gb.Visible == true and gb:IsA("TextLabel") then
  local names = Fn.parseGuardianNames(gb.Text)
  if #names > 0 then
   local players = Svc.Players:GetPlayers()
   for _, nm in ipairs(names) do
    local nl = string.lower(nm)
    for _, plr in ipairs(players) do
     if plr ~= LocalPlayer and (string.lower(plr.DisplayName) == nl or string.lower(plr.Name) == nl) then
      if Fn.fireRemote({ "Guardian_Request", { "Dismiss", plr } }) then
       dismissed = dismissed + 1
      end
      break
     end
    end
   end
  end
 end
 local btn = sg:FindFirstChild("Guardian_Btn")
 if btn and btn:IsA("GuiObject") and btn.Visible == true and (btn:IsA("TextButton") or btn:IsA("TextLabel")) then
  local bt = string.lower(string.match(btn.Text or "", "^%s*(.-)%s*$") or "")
  if bt ~= "" and bt ~= "guard" then
   if Fn.fireRemote({ "Guardian_Request" }) then
    dismissed = dismissed + 1
   end
  end
 end
 if dismissed > 0 then
  return true, ("Sent %d guardian dismiss/stop request(s)."):format(dismissed)
 end
 return false, "No active guardian to dismiss."
end
function Fn.formatNextRankSummary(rank, nextNick, curTp, reqTp, tpPerHr, aliveMins, reqAliveMins)
 local r = tonumber(rank) or 0
 local rTp = tonumber(reqTp)
 local rAl = tonumber(reqAliveMins)
 if (not rTp or rTp <= 0) and (not rAl or rAl <= 0) then
  return ("Rank %d (Max)"):format(math.floor(r))
 end
 local tpPart = "TP Ready"
 if rTp and rTp > 0 then
  local cTp = tonumber(curTp) or 0
  if cTp < rTp then
   local pct = math.min(99.9, (cTp / rTp) * 100)
   local rate = tonumber(tpPerHr) or 0
   if rate > 0 then
    local etaMins = ((rTp - cTp) / rate) * 60
    tpPart = ("TP %.1f%% (~%s)"):format(pct, Fn.formatDurationMins(etaMins))
   else
    tpPart = ("TP %.1f%%"):format(pct)
   end
  end
 end
 local alivePart = "Alive Ready"
 if rAl and rAl > 0 then
  local rem = math.max(0, rAl - (tonumber(aliveMins) or 0))
  if rem > 0 then
   alivePart = "Alive " .. Fn.formatDurationMins(rem)
  end
 end
 local lbl = (type(nextNick) == "string" and nextNick ~= "") and nextNick or ("R" .. tostring(math.floor(r) + 1))
 return ("Next Rank (%s): %s · %s"):format(lbl, tpPart, alivePart)
end
function Fn.getNextRankSummary()
 local alive = Fn.getAliveTimeInfo and Fn.getAliveTimeInfo() or nil
 if type(alive) ~= "table" then return nil end
 local r = tonumber(alive.rank) or 0
 local crc = Fn.getCRCMod()
 local ri = crc and crc.DataStorage and crc.DataStorage.Rank_INFO
 local curEntry = (type(ri) == "table" and type(ri[r]) == "table") and ri[r] or nil
 local nextEntry = (type(ri) == "table" and type(ri[r + 1]) == "table") and ri[r + 1] or nil
 local reqTp = (curEntry and type(curEntry.NextRankReq) == "table" and tonumber(curEntry.NextRankReq.TotalPower)) or Const.RANK_TP_REQS[r]
 local nextNick = (nextEntry and type(nextEntry.Nickname) == "string" and nextEntry.Nickname ~= "") and nextEntry.Nickname or nil
 local curTp, tpPerHr = 0, 0
 for _, sk in ipairs(Const.STAT_KEYS) do
  curTp = curTp + (Fn.getStatValue(sk) or 0)
  local gt = State.gainTracks and State.gainTracks[sk]
  if gt and tonumber(gt.ratePerHr) and gt.ratePerHr > 0 then tpPerHr = tpPerHr + gt.ratePerHr end
 end
 return Fn.formatNextRankSummary(r, nextNick, curTp, reqTp, tpPerHr, alive.aliveMins, alive.reqMins)
end
function Fn.getGuardianStatusText()
 local sg = Fn.getScreenGui()
 if not sg then return nil end
 local gb = sg:FindFirstChild("GuardedBy_Txt")
 local btn = sg:FindFirstChild("Guardian_Btn")
 local gbVis = gb and gb:IsA("GuiObject") and gb.Visible or false
 local gbTxt = (gb and gb:IsA("TextLabel")) and gb.Text or ""
 local btnVis = btn and btn:IsA("GuiObject") and btn.Visible or false
 local btnTxt = (btn and (btn:IsA("TextButton") or btn:IsA("TextLabel"))) and btn.Text or ""
 return Fn.parseGuardianUiText(gbVis, gbTxt, btnVis, btnTxt)
end
function Fn.getQuestStatMap()
 return { BodyToughness = "BT", FistStrength = "FS", PsychicPower = "PP", MovementSpeed = "MS", JumpForce = "JP", }
end
function Fn.getQuestInfoList()
 local crc = Fn.getCRCMod()
 if crc and type(crc.Quest_INFO) == "table" and #crc.Quest_INFO > 0 then
  State.questInfoReqDelay = 3.0
  return crc.Quest_INFO
 end
 local cds = Fn.getCDS()
 if cds and type(cds.Quest_INFO) == "table" and #cds.Quest_INFO > 0 then
  State.questInfoReqDelay = 3.0
  return cds.Quest_INFO
 end
 local now = os.clock()
 if (now - (State.lastQuestInfoReqTick or 0)) >= (State.questInfoReqDelay or 3.0) then
  State.lastQuestInfoReqTick = now
  State.questInfoReqDelay = math.min(60, (State.questInfoReqDelay or 3.0) * 2)
  Fn.fireRemote({ "RequestQuestInfo" })
 end
 return nil
end
local function asTable(v)
 return type(v) == "table" and v or nil
end
local function mainQuestOf(cpd)
 local qData = asTable(cpd and cpd.QuestData)
 return asTable(qData and qData.MainQuest), qData
end
function Fn.resolveMainQuestState(cpd, qList)
 if type(cpd) ~= "table" then return 0, false, nil, false end
 local mq = mainQuestOf(cpd)
 local completedNo = math.max((type(qList) == "table" and #qList > 0) and #qList or 31, 31)
 local rawNo = mq and tonumber(mq.No) or nil
 local done = (mq and mq.Done == true) or false
 if rawNo ~= nil and type(qList) == "table" and #qList > 0 and rawNo >= #qList then
  return math.max(rawNo, completedNo), true, rawNo, true
 end
 local skills = asTable(cpd.Skill) or asTable(cpd.Skills)
 local function skillUnlocked(k)
  local v = skills and skills[k]
  if type(v) == "number" then return v > 0 end
  if type(v) == "boolean" then return v end
  return type(v) == "table"
 end
 local mqEmpty = (mq == nil) or (next(mq) == nil) or (rawNo == nil)
 if mqEmpty then
  local explicitDone = (mq ~= nil) and (mq.Completed == true or mq.AllDone == true or mq.Finished == true)
  if not explicitDone and mq ~= nil and type(mq.No) == "string" then
   local lowNo = string.lower(mq.No)
   if lowNo == "done" or lowNo == "completed" or lowNo == "complete" or lowNo == "none" then explicitDone = true end
  end
  local rank = tonumber(cpd.Rank) or 0
  local bt = tonumber(cpd.BodyToughness) or 0
  local fs = tonumber(cpd.FistStrength) or 0
  local pp = tonumber(cpd.PsychicPower) or 0
  local tp = tonumber(cpd.TotalPower) or (bt + fs + pp)
  local hasSkill = skillUnlocked("KillingIntent") or skillUnlocked("SoulAttack") or skillUnlocked("Fly")
   or skillUnlocked("SpherePunch") or skillUnlocked("BulletPunch") or skillUnlocked("Invisible")
  local hasProg = explicitDone or rank >= 2 or bt >= 1e5 or fs >= 1e5 or pp >= 1e5 or tp >= 1e6 or hasSkill
  if hasProg then return completedNo, true, rawNo, true end
  return 0, false, rawNo, false
 end
 if rawNo == 0 and skillUnlocked("KillingIntent") then
  return completedNo, true, rawNo, true
 end
 return rawNo, false, rawNo, done
end
function Fn.getEffectiveMainQuestNo(cpd)
 local effNo = Fn.resolveMainQuestState(cpd or Fn.getClientData(), Fn.getQuestInfoList())
 return effNo
end
function Fn.isOwnedItem(val)
 if type(val) == "number" then return val > 0 end
 if type(val) == "boolean" then return val end
 if type(val) == "table" then return true end
 return false
end
function Fn.scanMainQuestDeficits()
 local deficits = {}
 local cpd = Fn.getClientData()
 local qList = Fn.getQuestInfoList()
 local qNo, allComplete, _, done = Fn.resolveMainQuestState(cpd, qList)
 if allComplete or done or not qList then return deficits end
 local qInfo = asTable(qList[qNo + 1])
 if not qInfo or type(qInfo.Req) ~= "table" then return deficits end
 local fieldMap = Fn.getQuestStatMap()
 for _, reqItem in ipairs(qInfo.Req) do
  if type(reqItem) == "table" then
   for fieldName, statKey in pairs(fieldMap) do
    local targetVal = tonumber(reqItem[fieldName])
    if targetVal and targetVal > 0 then
     local curVal = Fn.getStatValue(statKey)
     if targetVal > curVal then
      local existing = deficits[statKey]
      if not existing or targetVal > existing.target then
       deficits[statKey] = { statKey = statKey, target = targetVal, current = curVal, remaining = targetVal - curVal, }
      end
     end
    end
   end
  end
 end
 return deficits
end
function Fn.getMonsterById(tierId)
 local tid = tonumber(tierId)
 if not tid then return nil end
 for _, m in ipairs(Const.MONSTER_LIST) do
  if m.id == tid then return m end
 end
 return nil
end
function Fn.getMonsterSpawnAttrs(tierId)
 local base = Fn.getMonsterById(tierId)
 local pos = base and base.fallbackPos or nil
 local btReq = base and base.btReq or 0
 local fsReq = base and base.fsReq or 0
 local ppReq = base and base.ppReq or 0
 local tpReq = base and base.tpReq or 0
 local name = base and base.name or ("Monster " .. tostring(tierId))
 local ms = Svc.Workspace:FindFirstChild("MonsterSpawns")
 local folder = ms and ms:FindFirstChild(tostring(tierId))
 local cp = folder and folder:FindFirstChild("CenterPart")
 if cp and cp:IsA("BasePart") then
  pos = cp.Position
  btReq = tonumber(cp:GetAttribute("BT")) or btReq
  fsReq = tonumber(cp:GetAttribute("FS")) or fsReq
  ppReq = tonumber(cp:GetAttribute("PP")) or ppReq
  tpReq = tonumber(cp:GetAttribute("TP")) or tpReq
 end
 local cds = Fn.getCDS()
 local areaInfo = cds and type(cds.NPC_Area_INFO) == "table" and asTable(cds.NPC_Area_INFO[tierId]) or nil
 local areaName = (areaInfo and type(areaInfo.Name) == "string" and areaInfo.Name ~= "") and areaInfo.Name or (base and base.area or "")
 return { id = tierId, name = name, area = areaName, pos = pos, btReq = btReq, fsReq = fsReq, ppReq = ppReq, tpReq = tpReq, eventOnly = base and base.eventOnly == true or false, }
end
function Fn.scanActiveMonsterQuests()
 local cpd = Fn.getClientData()
 local qList = Fn.getQuestInfoList()
 local qNo, allComplete, _, done = Fn.resolveMainQuestState(cpd, qList)
 if allComplete or done or not qList then return nil end
 local _, qData = mainQuestOf(cpd)
 local qInfo = asTable(qList[qNo + 1])
 if not qInfo or type(qInfo.Req) ~= "table" then return nil end
 local extra = asTable(qData and qData.ExtraQuest) or {}
 for _, reqItem in ipairs(qInfo.Req) do
  if type(reqItem) == "table" then
   for _, m in ipairs(Const.MONSTER_LIST) do
    local reqKills = tonumber(reqItem[m.key])
    if reqKills and reqKills > 0 then
     local curKills = tonumber(extra[m.key]) or 0
     if curKills < reqKills then
      return { tierId = m.id, questKey = m.key, targetName = m.name, current = curKills, required = reqKills, }
     end
    end
   end
  end
 end
 return nil
end
function Fn.scanDailyWeeklyDeficitsFromData(dwInfo, qData, includeDaily, includeWeekly)
 local deficits = {}
 local claimable = {}
 local summary = { dailyDone = 0, dailyTotal = 0, weeklyDone = 0, weeklyTotal = 0, claimableCount = 0 }
 if type(dwInfo) ~= "table" or type(qData) ~= "table" then
  return deficits, claimable, summary
 end
 local catMap = { BT = "BT", FS = "FS", PP = "PP", MS = "MS", JF = "JP", MK = "MK", AL = "AL" }
 local pools = {
  { enabled = includeDaily == true, key = "DailyQuest", scope = "Daily", code = "DLQ", frame = "DailyQuestFrame" },
  { enabled = includeWeekly == true, key = "WeeklyQuest", scope = "Weekly", code = "WLQ", frame = "WeeklyQuestFrame" },
 }
 for catKey, catTbl in pairs(dwInfo) do
  local statKey = catMap[catKey]
  if statKey and type(catTbl) == "table" then
   for _, pool in ipairs(pools) do
    local pDef = catTbl[pool.key]
    local pState = qData[pool.key]
    if type(pDef) == "table" and type(pState) == "table" then
     for qKey, qInfo in pairs(pDef) do
      local req = type(qInfo) == "table" and (tonumber(qInfo.req or qInfo.Req) or 0) or 0
      if req > 0 then
       local st = pState[qKey]
       local claimed = type(st) == "table" and st.Claim == true
       local prog = (type(st) == "table" and tonumber(st.Progress)) or 0
       if pool.scope == "Daily" then
        summary.dailyTotal = summary.dailyTotal + 1
        if claimed then summary.dailyDone = summary.dailyDone + 1 end
       else
        summary.weeklyTotal = summary.weeklyTotal + 1
        if claimed then summary.weeklyDone = summary.weeklyDone + 1 end
       end
       if pool.enabled and not claimed then
        if prog >= req then
         summary.claimableCount = summary.claimableCount + 1
         table.insert(claimable, {
          scope = pool.scope, code = pool.code, frame = pool.frame, qKey = tostring(qKey),
          statKey = statKey, req = req, progress = prog, layoutIndex = qInfo.layoutIndex,
         })
        elseif statKey ~= "AL" then
         local rem = req - prog
         local prev = deficits[statKey]
         local count = (prev and prev.count or 0) + 1
         local takeNew = false
         if not prev then
          takeNew = true
         elseif rem < prev.remaining then
          takeNew = true
         elseif rem == prev.remaining then
          if pool.scope == "Daily" and prev.scope ~= "Daily" then
           takeNew = true
          elseif pool.scope == prev.scope and req < prev.target then
           takeNew = true
          elseif pool.scope == prev.scope and req == prev.target and tostring(qKey) < prev.qKey then
           takeNew = true
          end
         end
         if takeNew then
          deficits[statKey] = {
           statKey = statKey, scope = pool.scope, qKey = tostring(qKey),
           target = req, current = prog, remaining = rem, count = count,
          }
         else
          prev.count = count
         end
        end
       end
      end
     end
    end
   end
  end
 end
 table.sort(claimable, function(a, b)
  if a.scope ~= b.scope then return a.scope < b.scope end
  return a.qKey < b.qKey
 end)
 return deficits, claimable, summary
end
function Fn.scanDailyWeeklyDeficits(includeDaily, includeWeekly)
 local cds = Fn.getCDS()
 local cpd = Fn.getClientData()
 return Fn.scanDailyWeeklyDeficitsFromData(cds and cds.DailyandWeekliQuest_INFO, cpd and cpd.QuestData, includeDaily, includeWeekly)
end
function Fn.pickMainQuestStep(deficits, stats, btUnchained)
 local dMap = type(deficits) == "table" and deficits or {}
 local sMap = type(stats) == "table" and stats or {}
 local needMS = dMap.MS ~= nil
 local needJP = dMap.JP ~= nil
 local bestKey, bestRatio = nil, math.huge
 for _, sk in ipairs({ "BT", "FS", "PP" }) do
  local d = dMap[sk]
  if d then
   local cur = math.max(tonumber(sMap[sk]) or 0, 1)
   local ratio = (tonumber(d.remaining) or math.huge) / cur
   if bestKey == nil or ratio < bestRatio then
    bestKey, bestRatio = sk, ratio
   end
  end
 end
 if dMap.BT and btUnchained == true and (dMap.PP or dMap.FS) then
  if bestKey ~= nil and bestKey ~= "BT" and bestRatio <= 0.02 then
   return bestKey, needMS, needJP
  end
  return "BT", needMS, needJP
 end
 if bestKey == "PP" and (needMS or needJP) then
  local mobRatio = math.huge
  for _, sk in ipairs({ "MS", "JP" }) do
   local d = dMap[sk]
   if d then
    local cur = math.max(tonumber(sMap[sk]) or 0, 1)
    mobRatio = math.min(mobRatio, (tonumber(d.remaining) or math.huge) / cur)
   end
  end
  if mobRatio < bestRatio then
   return nil, needMS, needJP
  end
 end
 return bestKey, needMS, needJP
end
function Fn.getDailyWeeklyRatioCap(statVal, scope, baseMaxRatio)
 if type(baseMaxRatio) ~= "number" or baseMaxRatio <= 0 then return nil end
 local sv = tonumber(statVal) or 0
 if sv < 1e6 then return nil end
 local isWeekly = (scope == "Weekly")
 if sv >= 1e18 then
  return math.min(baseMaxRatio, isWeekly and 20 or 5)
 elseif sv >= 1e12 then
  return math.min(baseMaxRatio, isWeekly and 150 or 50)
 end
 return baseMaxRatio
end
function Fn.pickDailyWeeklyStep(deficits, stats, btUnchained, maxRatio)
 local dMap = type(deficits) == "table" and deficits or {}
 local sMap = type(stats) == "table" and stats or {}
 local filterOn = (type(maxRatio) == "number" and maxRatio > 0)
 local skippedHard = 0
 local eligible = {}
 for _, sk in ipairs(Const.STAT_KEYS) do
  local d = dMap[sk]
  if d then
   local sv = tonumber(sMap[sk]) or 0
   local rem = tonumber(d.remaining) or math.huge
   local cap = filterOn and Fn.getDailyWeeklyRatioCap(sv, d.scope, maxRatio) or nil
   if cap and sv > 0 and (rem / sv) > cap then
    skippedHard = skippedHard + 1
   else
    eligible[sk] = d
   end
  end
 end
 local needMS = eligible.MS ~= nil
 local needJP = eligible.JP ~= nil
 local bestKey, bestRatio = nil, math.huge
 for _, sk in ipairs({ "BT", "FS", "PP" }) do
  local d = eligible[sk]
  if d then
   local cur = math.max(tonumber(sMap[sk]) or 0, 1)
   local ratio = (tonumber(d.remaining) or math.huge) / cur
   if bestKey == nil or ratio < bestRatio then
    bestKey, bestRatio = sk, ratio
   end
  end
 end
 if eligible.BT and btUnchained == true and (eligible.PP or eligible.FS) then
  if bestKey ~= nil and bestKey ~= "BT" and bestRatio <= 0.02 then
   return bestKey, needMS, needJP, skippedHard
  end
  return "BT", needMS, needJP, skippedHard
 end
 if bestKey == "PP" and (needMS or needJP) then
  local mobRatio = math.huge
  for _, sk in ipairs({ "MS", "JP" }) do
   local d = eligible[sk]
   if d then
    local cur = math.max(tonumber(sMap[sk]) or 0, 1)
    mobRatio = math.min(mobRatio, (tonumber(d.remaining) or math.huge) / cur)
   end
  end
  if mobRatio < bestRatio then
   return nil, needMS, needJP, skippedHard
  end
 end
 return bestKey, needMS, needJP, skippedHard
end
function Fn.formatDailyWeeklySummary(summary, nextDef, skippedHard)
 local s = type(summary) == "table" and summary or {}
 local dDone = tonumber(s.dailyDone) or 0
 local dTot = tonumber(s.dailyTotal) or 0
 local wDone = tonumber(s.weeklyDone) or 0
 local wTot = tonumber(s.weeklyTotal) or 0
 local rdy = tonumber(s.claimableCount) or 0
 if dTot == 0 and wTot == 0 then
  return "Daily/Weekly data loading..."
 end
 local base = ("Daily: %d/%d · Weekly: %d/%d"):format(dDone, dTot, wDone, wTot)
 if rdy > 0 then base = ("%s · %d ready"):format(base, rdy) end
 if type(nextDef) == "table" and nextDef.qKey then
  base = ("%s · Next: %s"):format(base, tostring(nextDef.qKey))
 end
 if (tonumber(skippedHard) or 0) > 0 then
  base = ("%s · %d skipped"):format(base, math.floor(tonumber(skippedHard)))
 end
 return base
end
function Fn.formatCheckedUpgradeStats(upgradeStats)
 local list = {}
 local tbl = type(upgradeStats) == "table" and upgradeStats or {}
 for _, k in ipairs(Const.STAT_KEYS) do
  if tbl[k] == true then table.insert(list, k) end
 end
 if #list == #Const.STAT_KEYS then return "All" end
 if #list == 0 then return "None" end
 return table.concat(list, "/")
end
function Fn.parseTokenRateNumber(rawTxt)
 if type(rawTxt) ~= "string" or rawTxt == "" then return nil end
 local plain = string.gsub(rawTxt, "<[^>]+>", "")
 local amt = string.match(plain, "([%+%-]?[%d,%.]+[A-Za-z]*)%s+every%s+minute")
 if not amt or amt == "" then return nil end
 local val = Fn.parseStatText(amt)
 if val and val > 0 then return val end
 return nil
end
function Fn.getTokenRatePerMin()
 local out = nil
 Fn.try("upgrade", function()
  local sg = Fn.getScreenGui()
  local btn = sg and sg:FindFirstChild("CurrentGemImgBtn")
  local info = btn and btn:FindFirstChild("InfoTxt")
  if info and info:IsA("TextLabel") and type(info.Text) == "string" then
   out = Fn.parseTokenRateNumber(info.Text)
  end
 end)
 if out and out > 0 then return out end
 local cpd = Fn.getClientData()
 local earned = type(cpd) == "table" and tonumber(cpd.TokenEarned) or nil
 if earned and earned > 0 then return earned end
 return nil
end
function Fn.resolveActiveTrainingStat(activeHint, trainEnabled, upgradeStats, mobMaxMult, mults, prices)
 local enabled = type(upgradeStats) == "table" and upgradeStats or {}
 local tEn = type(trainEnabled) == "table" and trainEnabled or {}
 local m = type(mults) == "table" and mults or {}
 local p = type(prices) == "table" and prices or {}
 local mobCap = math.max(0, tonumber(mobMaxMult) or 0)
 local function canPick(k)
  if not k or not Const.UPGRADE_INFO[k] then return false end
  if enabled[k] ~= true then return false end
  local pr = tonumber(p[k])
  if not pr or pr <= 0 or pr >= math.huge then return false end
  if (k == "MS" or k == "JP") and mobCap > 0 and (tonumber(m[k]) or 1) >= mobCap then return false end
  return true
 end
 if type(activeHint) == "string" and canPick(activeHint) then
  return activeHint
 end
 for _, k in ipairs({ "PP", "BT", "FS", "MS", "JP" }) do
  if tEn[k] == true and canPick(k) then
   return k
  end
 end
 return nil
end
function Fn.formatUpgradeProgressLine(statKey, st, tokens, tokensPerMin, reserve)
 if type(statKey) ~= "string" or type(st) ~= "table" then return nil end
 local rem = tonumber(st.remaining)
 if not rem or rem <= 0 or rem >= math.huge then return nil end
 local res = math.max(0, tonumber(reserve) or 0)
 local tok = math.max(0, tonumber(tokens) or 0)
 local stillNeed = math.max(0, (rem + res) - tok)
 local curTag = Fn.formatStatMultiTagFromState(st)
 local nxtVal = tonumber(st.nextMulti) or 0
 local nxtTag = (nxtVal > 0) and Fn.formatStatMultiTagFromState({ effective = nxtVal, isPartial = false, pct = 0 }) or "?"
 local full = tonumber(st.fullPrice)
 local leftPart = (st.isPartial == true and full and full > 0) and ("%s/%s left"):format(Fn.formatNum(rem), Fn.formatNum(full)) or ("%s tier"):format(Fn.formatNum(rem))
 local function fmtEta(mins)
  if mins < 1 then return "<1m" end
  if mins < 60 then return ("%dm"):format(math.ceil(mins)) end
  if mins < 1440 then return ("%dh %dm"):format(math.floor(mins / 60), math.floor(mins % 60)) end
  return ("%dd %dh"):format(math.floor(mins / 1440), math.floor((mins % 1440) / 60))
 end
 local etaPart
 if stillNeed <= 0 then
  etaPart = "Ready!"
 elseif (tonumber(tokensPerMin) or 0) > 0 then
  etaPart = "ETA ~" .. fmtEta(stillNeed / tonumber(tokensPerMin))
 else
  etaPart = "Need " .. Fn.formatNum(stillNeed)
 end
 return ("Next: %s %s -> %s · %s · %s"):format(statKey, curTag, nxtTag, leftPart, etaPart)
end
function Fn.formatUpgradeSummary(autoEnabled, upgradeMode, upgradeStats, migrationPaused, partialEnabled, partialMinTokens, partialPct, partialCooldown, mobMaxMult, tokenReserve)
 local mode = (type(upgradeMode) == "string" and upgradeMode ~= "") and upgradeMode or "SmartAuto"
 local statsTag = Fn.formatCheckedUpgradeStats(upgradeStats)
 if autoEnabled == true then
  local base
  if mode == "SmartAuto" then
   base = ("ON · SmartAuto (%s)"):format(statsTag)
  elseif mode == "ActiveStat" then
   base = ("ON · ActiveStat (%s)"):format(statsTag)
  else
   base = ("ON · %s"):format(mode)
  end
  local mobCap = math.max(0, math.floor(tonumber(mobMaxMult) or 0))
  if mobCap > 0 then
   base = base .. (" · MS/JP<=x%d"):format(mobCap)
  end
  local res = math.max(0, tonumber(tokenReserve) or 0)
  if res > 0 then
   base = base .. (" · Res %s"):format(Fn.formatNum(res))
  end
  if partialEnabled == true then
   if res > 0 then
    base = base .. " · Partial paused (Reserve)"
   else
    local pct = math.max(0, math.floor(tonumber(partialPct) or 0))
    local threshTag = (pct > 0) and ("%d%%"):format(pct) or Fn.formatNum(tonumber(partialMinTokens) or 50000)
    local cd = math.max(0, math.floor(tonumber(partialCooldown) or 0))
    local cdTag = (cd > 0) and ("/%dm"):format(math.max(1, math.floor(cd / 60))) or ""
    base = base .. (" · Partial >=%s%s"):format(threshTag, cdTag)
   end
  end
  return base
 end
 if migrationPaused == true then
  return ("PAUSED (legacy config) · %s (%s)"):format(mode, statsTag)
 end
 return nil
end
function Fn.pickUpgradeStatFromData(upgradeStats, deficits, hasMonsterQuest, mults, prices, mobMaxMult)
 local enabled = type(upgradeStats) == "table" and upgradeStats or {}
 local m = type(mults) == "table" and mults or {}
 local p = type(prices) == "table" and prices or {}
 local mobCap = math.max(0, tonumber(mobMaxMult) or 0)
 local function notCapped(k)
  if (k == "MS" or k == "JP") and mobCap > 0 then
   return (tonumber(m[k]) or 1) < mobCap
  end
  return true
 end
 local anyPriced = false
 for _, k in ipairs(Const.STAT_KEYS) do
  local pr = tonumber(p[k])
  if enabled[k] == true and notCapped(k) and pr and pr > 0 and pr < math.huge then
   anyPriced = true
   break
  end
 end
 local function isEligible(k)
  if enabled[k] ~= true then return false end
  if not notCapped(k) then return false end
  if not anyPriced then return true end
  local pr = tonumber(p[k])
  return pr ~= nil and pr > 0 and pr < math.huge
 end
 local corePool, mobPool = {}, {}
 local minCoreMult, minMobMult = math.huge, math.huge
 for _, k in ipairs({ "BT", "FS", "PP" }) do
  if isEligible(k) then
   table.insert(corePool, k)
   local mv = math.max(1, tonumber(m[k]) or 1)
   if mv < minCoreMult then minCoreMult = mv end
  end
 end
 for _, k in ipairs({ "MS", "JP" }) do
  if isEligible(k) then
   table.insert(mobPool, k)
   local mv = math.max(1, tonumber(m[k]) or 1)
   if mv < minMobMult then minMobMult = mv end
  end
 end
 if #corePool == 0 and #mobPool == 0 then return nil, (mobCap > 0 and "No uncapped stats checked" or "No stats checked") end
 local isCore = { BT = true, FS = true, PP = true }
 local function isOverSkewed(k)
  local mv = math.max(1, tonumber(m[k]) or 1)
  if isCore[k] then return (#corePool > 1) and (mv >= minCoreMult * 4) end
  return (#mobPool > 1) and (mv >= minMobMult * 4)
 end
 local function pickBestFrom(list, deficitMap)
  local bestKey, bestMult, bestPrice, bestScore = nil, math.huge, math.huge, -1
  for _, k in ipairs(list) do
   local mv = math.max(1, tonumber(m[k]) or 1)
   local pr = tonumber(p[k])
   if not pr or pr <= 0 then pr = math.huge end
   local d = deficitMap and deficitMap[k] or nil
   local sc = (d and tonumber(d.remaining)) and (tonumber(d.remaining) / mv) or -1
   local better = false
   if bestKey == nil then better = true
   elseif mv < bestMult then better = true
   elseif mv == bestMult and pr < bestPrice then better = true
   elseif mv == bestMult and pr == bestPrice and sc > bestScore then better = true end
   if better then bestKey, bestMult, bestPrice, bestScore = k, mv, pr, sc end
  end
  return bestKey
 end
 local questCands = {}
 local questUnskewed = {}
 local hasQuestCore, hasQuestMob = false, false
 if type(deficits) == "table" then
  for _, k in ipairs(Const.STAT_KEYS) do
   if isEligible(k) and deficits[k] then
    table.insert(questCands, k)
    if isCore[k] then hasQuestCore = true else hasQuestMob = true end
    if not isOverSkewed(k) then table.insert(questUnskewed, k) end
   end
  end
 end
 if #questCands > 0 then
  if #questUnskewed > 0 then
   local pick = pickBestFrom(questUnskewed, deficits)
   return pick, "MainQuest:" .. pick
  end
  local lagPool = {}
  if hasQuestCore then
   for _, k in ipairs(corePool) do table.insert(lagPool, k) end
  end
  if hasQuestMob then
   for _, k in ipairs(mobPool) do table.insert(lagPool, k) end
  end
  local lagPick = pickBestFrom(lagPool, deficits)
  return lagPick, "BalanceLag:" .. lagPick
 end
 if hasMonsterQuest then
  local mqUnskewed = {}
  for _, k in ipairs(corePool) do
   if not isOverSkewed(k) then table.insert(mqUnskewed, k) end
  end
  local mqPool = (#mqUnskewed > 0) and mqUnskewed or corePool
  if #mqPool > 0 then
   local pick = pickBestFrom(mqPool, nil)
   return pick, "MonsterQuest:" .. pick
  end
 end
 if #corePool > 0 and #mobPool > 0 and minCoreMult >= minMobMult * 4 then
  local pick = pickBestFrom(mobPool, nil)
  return pick, "MobLag:" .. pick
 end
 local finalPool = (#corePool > 0) and corePool or mobPool
 local pick = pickBestFrom(finalPool, nil)
 return pick, "Balanced:" .. pick
end
function Fn.evaluateAutoUpgradeAction(tokens, remaining, partialEnabled, partialMinTokens, fullPrice, partialPct, partialCooldown, elapsedSincePartial, tokenReserve)
 local rem = tonumber(remaining)
 if not rem or rem <= 0 or rem >= math.huge then return false, "price_unknown", nil end
 local tok = tonumber(tokens)
 if tok == nil or tok < 0 then return false, "tokens_unknown", nil end
 local reserve = math.max(0, tonumber(tokenReserve) or 0)
 if tok >= (rem + reserve) then return true, "full", rem end
 if reserve > 0 then return false, "wait_reserve", rem + reserve end
 if partialEnabled == true then
  local pct = math.max(0, tonumber(partialPct) or 0)
  local full = tonumber(fullPrice) or rem
  local minBatch
  if pct > 0 and full > 0 and full < math.huge then
   minBatch = math.max(1, math.floor(full * (pct / 100) + 0.5))
  else
   minBatch = math.max(1, math.floor(tonumber(partialMinTokens) or 50000))
  end
  local cd = math.max(0, tonumber(partialCooldown) or 0)
  local elapsed = tonumber(elapsedSincePartial)
  if cd > 0 and elapsed ~= nil and elapsed < cd then
   return false, "wait_partial_cd", math.ceil(cd - elapsed)
  end
  local payAmt = math.floor(tok)
  if payAmt >= minBatch then return true, "partial", payAmt end
  return false, "wait_partial", minBatch
 end
 return false, "wait_full", rem
end
function Fn.pickNextUpgradeStat()
 local mults, prices = {}, {}
 for _, k in ipairs(Const.STAT_KEYS) do
  local st = Fn.getStatMultiState(k)
  mults[k] = st.base
  prices[k] = st.remaining
 end
 if Cfg.upgradeMode == "ActiveStat" then
  local actKey = Fn.resolveActiveTrainingStat(State.activeTrainStat, Cfg.trainEnabled, Cfg.upgradeStats, Cfg.upgradeMobMaxMult, mults, prices)
  if actKey then return actKey, "Active:" .. actKey end
 end
 local deficits = Fn.scanMainQuestDeficits()
 local hasMQ = Fn.scanActiveMonsterQuests() ~= nil
 return Fn.pickUpgradeStatFromData(Cfg.upgradeStats, deficits, hasMQ, mults, prices, Cfg.upgradeMobMaxMult)
end
function Fn.getUpgradeTargetPreview()
 local targetStat, reason
 if Cfg.upgradeMode ~= "SmartAuto" and Cfg.upgradeMode ~= "ActiveStat" and Const.UPGRADE_INFO[Cfg.upgradeMode] then
  targetStat, reason = Cfg.upgradeMode, "Manual:" .. Cfg.upgradeMode
 else
  targetStat, reason = Fn.pickNextUpgradeStat()
 end
 if not targetStat then return nil, reason or "No stats checked", nil end
 local st = Fn.getStatMultiState(targetStat)
 local tokens = Fn.getExtraStatOrNil({ "Token" })
 local prog = Fn.formatUpgradeProgressLine(targetStat, st, tokens, Fn.getTokenRatePerMin(), Cfg.upgradeTokenReserve)
 return targetStat, reason, prog
end
function Fn.tryAutoUpgrade(forcedStat)
 if State.destroyed then return nil end
 local targetStat, reason
 if forcedStat and Const.UPGRADE_INFO[forcedStat] then
  targetStat, reason = forcedStat, "Manual:" .. forcedStat
 elseif Cfg.upgradeMode ~= "SmartAuto" and Cfg.upgradeMode ~= "ActiveStat" and Const.UPGRADE_INFO[Cfg.upgradeMode] then
  targetStat, reason = Cfg.upgradeMode, "Manual:" .. Cfg.upgradeMode
 else
  targetStat, reason = Fn.pickNextUpgradeStat()
 end
 local info = targetStat and Const.UPGRADE_INFO[targetStat] or nil
 if not info then return reason or "No stats checked" end
 local now = os.clock()
 if (now - (State.lastUpgradeAttemptTick or 0)) < 2.0 then return reason .. " (Cooldown)" end
 local st = Fn.getStatMultiState(targetStat)
 local price = st.remaining
 if not price or price <= 0 then return reason .. " (Price unknown)" end
 local tokens = Fn.getExtraStatOrNil({ "Token" })
 if tokens == nil then return reason .. " (Tokens unknown)" end
 local elapsedPartial = (State.lastPartialUpgradeTick and State.lastPartialUpgradeTick > 0) and (now - State.lastPartialUpgradeTick) or math.huge
 local canFire, action, amt = Fn.evaluateAutoUpgradeAction(
  tokens, price, Cfg.autoUpgradePartial == true, Cfg.autoUpgradePartialMinTokens,
  st.fullPrice, Cfg.autoUpgradePartialPct, Cfg.autoUpgradePartialCooldown, elapsedPartial, Cfg.upgradeTokenReserve
 )
 if not canFire then
  if action == "wait_reserve" then
   return reason .. " (Reserve: need " .. Fn.formatNum(amt) .. ")"
  elseif action == "wait_partial_cd" then
   return reason .. " (Partial CD " .. tostring(amt) .. "s)"
  elseif action == "wait_partial" then
   return reason .. " (Need " .. Fn.formatNum(amt) .. " for partial, " .. Fn.formatNum(price) .. " left)"
  end
  return reason .. " (Need " .. Fn.formatNum(price) .. ")"
 end
 State.lastUpgradeAttemptTick = now
 local ok = Fn.fireRemote({ "StatMultiplier", info.code })
 if not ok then return reason .. " (Remote failed)" end
 if action == "partial" then
  State.lastPartialUpgradeTick = now
  return reason .. " (Partial +" .. Fn.formatNum(amt) .. ")"
 end
 return reason
end
-- Section: 06-tools-and-state - tool handling, flight, warnings, HP samples, meditation, chain metadata
function Fn.findTool(name)
 local char = LocalPlayer and LocalPlayer.Character
 if char then
  local t = char:FindFirstChild(name)
  if t and t:IsA("Tool") then return t, true end
 end
 local bp = LocalPlayer and LocalPlayer:FindFirstChild("Backpack")
 if bp then
  local t = bp:FindFirstChild(name)
  if t and t:IsA("Tool") then return t, false end
 end
 return nil, false
end
function Fn.equipToolByName(name)
 local char, hum = Fn.getCharParts()
 if not char or not hum then return nil end
 local tool, inChar = Fn.findTool(name)
 if not tool then return nil end
 if not inChar then
  Fn.try("tools", function() hum:EquipTool(tool) end)
 end
 if tool.Parent ~= char then return nil end
 return tool
end
function Fn.unequipToolsIfHolding(nameList)
 local char, hum = Fn.getCharParts()
 if not char or not hum then return end
 for _, name in ipairs(nameList) do
  if char:FindFirstChild(name) then
   Fn.try("tools", function() hum:UnequipTools() end)
   return
  end
 end
end
function Fn.getSkillMeta(skillKey)
 local cds = Fn.getCDS()
 local cpd = Fn.getClientData()
 local info = cds and type(cds.Unlocked_INFO) == "table" and asTable(cds.Unlocked_INFO[skillKey]) or nil
 local warnMsg = cds and type(cds.WarnMsg) == "table" and cds.WarnMsg or nil
 local levels = type(cpd) == "table" and type(cpd.Skill_LVLs) == "table" and cpd.Skill_LVLs or nil
 local defaultQuests = { SpherePunch = 5, BulletPunch = 11, SoulAttack = 12, Fly = 10, Teleport = 9 }
 local defaultReqs = { SpherePunch = 1000, BulletPunch = 100000, SoulAttack = 0, Fly = 10000, Teleport = 10000 }
 local warnKeys = { SpherePunch = "SpherePunchFS", BulletPunch = "BulletPunchFS", Fly = "FlyJP", Teleport = "TeleportMS" }
 local questNo = (info and tonumber(info.QuestNo)) or defaultQuests[skillKey] or 0
 local statReq = defaultReqs[skillKey] or 0
 local wk = warnKeys[skillKey]
 if wk and warnMsg and type(warnMsg[wk]) == "string" then
  local parsed = Fn.parseStatText(warnMsg[wk])
  if parsed and parsed > 0 then statReq = parsed end
 end
 local lvl = levels and tonumber(levels[skillKey]) or 0
 local name = (info and type(info.name) == "string" and info.name ~= "") and info.name or skillKey
 return { questNo = questNo, statReq = statReq, level = lvl, name = name }
end
function Fn.isFlightUnlocked()
 local cpd = Fn.getClientData()
 if type(cpd) ~= "table" then return false end
 local mqNo = Fn.getEffectiveMainQuestNo(cpd)
 local jf = tonumber(cpd.JumpForce) or 0
 local pp = tonumber(cpd.PsychicPower) or 0
 local flyMeta = Fn.getSkillMeta("Fly")
 return mqNo >= flyMeta.questNo and jf >= flyMeta.statReq and pp >= 50
end
function Fn.setFlightState(enable, now)
 now = now or os.clock()
 local want = (enable == true)
 if want and not Fn.isFlightUnlocked() then want = false end
 local okRenv, renv = false, nil
 if type(getrenv) == "function" then okRenv, renv = pcall(getrenv) end
 if okRenv and type(renv) == "table" and type(renv._G) == "table" then renv._G.Flying = want end
 if type(_G) == "table" then _G.Flying = want end
 if want then
  local cpd = Fn.getClientData()
  if type(cpd) == "table" and type(cpd.Settings) == "table" and cpd.Settings.ToggleFlight == false
   and (now - (State.lastFlightSettingTick or 0)) >= 5.0 then
   State.lastFlightSettingTick = now
   Fn.fireRemote({ "Setting", "ToggleFlight", true })
  end
 else
  State.flightHoverY = nil
 end
 if State.flightActive ~= want or (now - State.lastFlightSyncTick) >= 1.5 then
  if State.flightActive ~= want or want then
   local ok = Fn.fireRemote({ "Update_Flying_Status", want })
   if ok then State.flightActive = want end
   State.lastFlightSyncTick = now
  end
 end
end
function Fn.getLocalFlyEnv()
 if type(getsenv) ~= "function" then return nil end
 local ps = LocalPlayer and LocalPlayer:FindFirstChild("PlayerScripts")
 local ls = ps and ps:FindFirstChild("LocalScript")
 if not ls then return nil end
 local ok, senv = Fn.try("flight", getsenv, ls)
 if ok and type(senv) == "table" and type(senv.onJumpRequest) == "function" then return senv end
 return nil
end
function Fn.getLegitFlySpeed()
 local spd = nil
 local crc = Fn.getCRCMod()
 if crc and type(crc.Storage) == "table" then spd = tonumber(crc.Storage.FlySpeed) end
 if not spd or spd <= 0 then
  local cpd = Fn.getClientData()
  if type(cpd) == "table" then spd = tonumber(cpd.FlySpeed) end
 end
 return math.max(40, spd or 120)
end
function Fn.hasGameFlightDriver(senv)
 return type(senv) == "table" and type(senv.FlyFunc) == "function"
  and type(senv.onJumpRequest) == "function"
end
function Fn.ensureNativeFlight(char, hum, root, now)
 now = now or os.clock()
 if not hum or not root or not Fn.isFlightUnlocked() then return false, nil, nil end
 local senv = Fn.getLocalFlyEnv()
 local hasSetupvalue = type(debug) == "table" and type(debug.setupvalue) == "function"
 if not Fn.hasGameFlightDriver(senv) or not hasSetupvalue then
  for _, child in ipairs(root:GetChildren()) do
   if (child.Name == "FlyBodyVel" or child.Name == "FlyBodyGyro") and child:IsA("BodyMover") then
    Fn.try("flight", function() child:Destroy() end)
   end
  end
  return false, nil, nil
 end
 if State.floatActive or root:FindFirstChild(Const.BV_NAME) then Fn.clearFloatMover(hum, root, false, true) end
 local cpd = Fn.getClientData()
 if type(cpd) == "table" and type(cpd.Settings) == "table" and cpd.Settings.ToggleFlight == false
  and (now - (State.lastFlightSettingTick or 0)) >= 5.0 then
  State.lastFlightSettingTick = now
  Fn.fireRemote({ "Setting", "ToggleFlight", true })
 end
 local fbv = root:FindFirstChild("FlyBodyVel")
 local fbg = root:FindFirstChild("FlyBodyGyro")
 if fbv and fbv:IsA("BodyVelocity") and fbg and fbg:IsA("BodyGyro") and senv.Flying == true then
  Fn.setFlightState(true, now)
  return true, fbv, fbg
 end
 Fn.unequipToolsIfHolding({ "Push Up" })
 if (now - (State.lastFlightEngageTick or 0)) >= 0.45 then
  State.lastFlightEngageTick = now
  for _, child in ipairs(root:GetChildren()) do
   if (child.Name == "FlyBodyVel" or child.Name == "FlyBodyGyro") and child:IsA("BodyMover") then
    Fn.try("flight", function() child:Destroy() end)
   end
  end
  Fn.try("flight", function()
   root.AssemblyLinearVelocity = Vector3.zero
   root.AssemblyAngularVelocity = Vector3.zero
  end)
  senv.CanFly = true
  senv.Landed = false
  senv.Flying = false
  task.spawn(function() Fn.try("flight", senv.onJumpRequest) end)
  Fn.setFlightState(true, now)
 end
 fbv = root:FindFirstChild("FlyBodyVel")
 fbg = root:FindFirstChild("FlyBodyGyro")
 return (senv.Flying == true and fbv ~= nil and fbv:IsA("BodyVelocity")), fbv, fbg
end
function Fn.driveNativeFlightInput(root)
 local target = State.flightSteerTarget
 if not target or not root then return false end
 local senv = Fn.getLocalFlyEnv()
 if not Fn.hasGameFlightDriver(senv) or senv.Flying ~= true then return false end
 local delta = target - root.Position
 local dist = delta.Magnitude
 if not (dist >= 0.01) then return false end
 local legSpd = Fn.getLegitFlySpeed()
 local brakeDist = math.max(28, legSpd * 0.06)
 if dist <= brakeDist then
  Fn.releaseGameFlightDrive()
  local dir = delta.Unit
  local spd = math.min(legSpd, math.max(18, dist * 5.5))
  local gyroCf = CFrame.lookAt(root.Position, root.Position + dir)
  for _, c in ipairs(root:GetChildren()) do
   if c.Name == "FlyBodyVel" and c:IsA("BodyVelocity") then
    c.Velocity = dir * spd
   elseif c.Name == "FlyBodyGyro" and c:IsA("BodyGyro") then
    c.CFrame = gyroCf
   end
  end
  return true
 end
 local cam = Svc.Workspace.CurrentCamera
 if not cam then return false end
 local localDir = cam.CFrame:VectorToObjectSpace(delta.Unit)
 if not State.flightGameDrive then
  State.flightGameDrive = true
  State.flightGameDriveWasWUp = senv.wUp
 end
 local ok = Fn.try("flight", function()
  debug.setupvalue(senv.FlyFunc, 1, localDir.Y * 100)
  debug.setupvalue(senv.FlyFunc, 2, localDir.X * 100)
  debug.setupvalue(senv.FlyFunc, 3, localDir.Z * 100)
  senv.wUp = false
 end)
 if not ok then Fn.releaseGameFlightDrive(); return false end
 return true
end
function Fn.releaseGameFlightDrive()
 if not State.flightGameDrive then return end
 State.flightGameDrive = false
 local senv = Fn.getLocalFlyEnv()
 if senv and type(senv.FlyFunc) == "function" and type(debug) == "table" and type(debug.setupvalue) == "function" then
  Fn.try("flight", function()
   debug.setupvalue(senv.FlyFunc, 1, 0)
   debug.setupvalue(senv.FlyFunc, 2, 0)
   debug.setupvalue(senv.FlyFunc, 3, 0)
   senv.wUp = State.flightGameDriveWasWUp
  end)
 end
 State.flightGameDriveWasWUp = nil
end
function Fn.stopNativeFlight(char, hum, root, now)
 now = now or os.clock()
 Fn.releaseGameFlightDrive()
 State.flightSteerTarget = nil
 State.fsWeightFlightActive = false
 State.nativeTravelActive = false
 State.flightSteerStopDist = 16
 State.flightSteerClimb = true
 State.flightSteerNoclip = false
 State.nativeStuckPos = nil
 State.nativeStuckTick = 0
 State.nativeStuckNoclipUntil = 0
 local senv = Fn.getLocalFlyEnv()
 local hasFlyMover = root and (root:FindFirstChild("FlyBodyVel") ~= nil or root:FindFirstChild("FlyBodyGyro") ~= nil)
 if hasFlyMover or (senv and senv.Flying == true) then
  if char and char:FindFirstChild("Meditate") then
   Fn.unequipToolsIfHolding({ "Meditate" })
  end
  if senv and senv.Flying == true and not (char and char:FindFirstChild("Meditate")) then
   if (now - (State.lastFlightStopTick or 0)) >= 0.35 then
    State.lastFlightStopTick = now
    Fn.try("flight", senv.onJumpRequest)
   end
   senv.Flying = false
   senv.Landed = true
  end
  if root then
   for _, child in ipairs(root:GetChildren()) do
    if (child.Name == "FlyBodyVel" or child.Name == "FlyBodyGyro") and child:IsA("BodyMover") then
     Fn.try("flight", function() child:Destroy() end)
    end
   end
   if hasFlyMover then
    Fn.try("flight", function()
     root.AssemblyLinearVelocity = Vector3.zero
     root.AssemblyAngularVelocity = Vector3.zero end)
   end
  end
  if hum then
   Fn.try("flight", function()
    hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
    hum:SetStateEnabled(Enum.HumanoidStateType.Landed, true)
    hum:SetStateEnabled(Enum.HumanoidStateType.Running, true)
   end)
  end
 end
 if not Cfg.noclipEnabled then Fn.setCharNoclip(char, false) end
 Fn.setFlightState(false, now)
end
function Fn.recordWarnText(txt)
 if type(txt) ~= "string" or txt == "" then return end
 local low = string.lower(txt)
 State.lastWarnText = txt
 State.lastWarnTick = os.clock()
 if string.find(low, "safe zone", 1, true) then
  State.lastWarnKind = "safe"
 elseif string.find(low, "too heavy", 1, true) or string.find(low, "leg weight", 1, true)
  or string.find(low, "this weight needs", 1, true) then
  State.lastWarnKind = "weight"
 elseif string.find(low, "attack", 1, true) or string.find(low, "damage", 1, true)
  or string.find(low, "kill", 1, true) or string.find(low, "danger", 1, true)
  or string.find(low, "hostile", 1, true) or string.find(low, "pvp", 1, true) then
  State.lastWarnKind = "danger"
 else
  State.lastWarnKind = "info"
 end
end
function Fn.ensureWarnHook()
 if State.warnHooked and State.warnTxtRef and State.warnTxtRef.Parent then return end
 State.warnHooked = false
 Fn.try("tools", function()
  local sg = Fn.getScreenGui()
  local wt = sg and sg:FindFirstChild("WarnTxt")
  if wt and wt:IsA("TextLabel") then
   if Conn.warnTextConn then Fn.try("tools", function() Conn.warnTextConn:Disconnect() end) end
   if Conn.warnVisConn then Fn.try("tools", function() Conn.warnVisConn:Disconnect() end) end
   Conn.warnTextConn = wt:GetPropertyChangedSignal("Text"):Connect(function()
    if wt.Visible and wt.Text ~= "" then Fn.recordWarnText(wt.Text) end end)
   Conn.warnVisConn = wt:GetPropertyChangedSignal("Visible"):Connect(function()
    if wt.Visible and wt.Text ~= "" then Fn.recordWarnText(wt.Text) end end)
   State.warnTxtRef = wt
   State.warnHooked = true
  end end)
end
function Fn.clearGlobalActionFlags()
 if type(getrenv) == "function" then
  Fn.try("state", function()
   local renv = getrenv()
   if type(renv) == "table" and type(renv._G) == "table" then
    renv._G.Meditating = false
    renv._G.Flying = false
   end
  end)
 end
 if type(_G) == "table" then
  _G.Meditating = false
  _G.Flying = false
 end
end
function Fn.updateHpSamples(now, hpRatio)
 if type(hpRatio) ~= "number" or hpRatio ~= hpRatio or hpRatio == math.huge or hpRatio == -math.huge then return 0 end
 hpRatio = math.clamp(hpRatio, 0, 1)
 local samples = State.hpSamples
 local last = samples[#samples]
 if not last or last.t ~= now or last.r ~= hpRatio then
  table.insert(samples, { t = now, r = hpRatio })
 end
 local maxR = hpRatio
 local writeIdx = 1
 for i = 1, #samples do
  local s = samples[i]
  if (now - s.t) <= 1.05 then
   samples[writeIdx] = s
   writeIdx = writeIdx + 1
   if s.r > maxR then maxR = s.r end
  end
 end
 for i = writeIdx, #samples do samples[i] = nil end
 return math.max(0, maxR - hpRatio)
end
local function stopRetryReady(key, force)
 if force then return true end
 local now = os.clock()
 if (now - (State.stopRetryTicks[key] or 0)) < 1.0 then return false end
 State.stopRetryTicks[key] = now
 return true
end
function Fn.isActuallyMeditating(char)
 local medFlag = false
 if type(getrenv) == "function" then
  local okR, renv = pcall(getrenv)
  if okR and type(renv) == "table" and type(renv._G) == "table" then medFlag = (renv._G.Meditating == true) end
 end
 if not medFlag and type(_G) == "table" then medFlag = (_G.Meditating == true) end
 if not medFlag then return false end
 local c = char or (LocalPlayer and LocalPlayer.Character)
 return c ~= nil and c:FindFirstChild("Meditate") ~= nil
end
function Fn.startMeditation()
 local now = os.clock()
 if Fn.isActuallyMeditating() then
  State.meditating = true
  return true
 end
 if State.meditating then State.meditating = false end
 if (now - (State.lastMedRetryTick or 0)) < 0.8 then return false end
 State.lastMedRetryTick = now
 if type(getrenv) == "function" then
  local okR, renv = pcall(getrenv)
  if okR and type(renv) == "table" and type(renv._G) == "table" then renv._G.Meditating = true end
 end
 if type(_G) == "table" then _G.Meditating = true end
 local ok = Fn.fireRemote({ "Meditation_Request", true })
 if ok then State.meditating = true end
 return ok
end
function Fn.stopMeditation(force, keepFlight)
 local actualMed = Fn.isActuallyMeditating()
 local shouldUnequip = false
 if (State.meditating or actualMed) and stopRetryReady("meditation", force) then
  if type(getrenv) == "function" then
   local okR, renv = pcall(getrenv)
   if okR and type(renv) == "table" and type(renv._G) == "table" then renv._G.Meditating = false end
  end
  if type(_G) == "table" then _G.Meditating = false end
  local ok = Fn.fireRemote({ "Meditation_Request", false })
  if ok then State.meditating = false end
  shouldUnequip = ok == true
 elseif not State.meditating and not actualMed then
  State.meditating = false
  shouldUnequip = true
 end
 if State.flightActive and not keepFlight then Fn.setFlightState(false, os.clock()) end
 if shouldUnequip then Fn.unequipToolsIfHolding({ "Meditate" }) end
end
function Fn.stopSoulAttack(force)
 if State.soulLockPart and stopRetryReady("soul", force) then
  local ok = Fn.fireRemote({ "Skill_SoulAttack_End" })
  if ok then State.soulLockPart = nil end
 end
end
function Fn.toRomanNumeral(n)
 local num = math.floor(tonumber(n) or 0)
 if num <= 0 or num > 50 then return tostring(num) end
 local map = { { 50, "L" }, { 40, "XL" }, { 10, "X" }, { 9, "IX" }, { 5, "V" }, { 4, "IV" }, { 1, "I" } }
 local out = ""
 for _, pair in ipairs(map) do
  while num >= pair[1] do
   out = out .. pair[2]
   num = num - pair[1]
  end
 end
 return out
end
function Fn.getChainLabel(tier)
 if not tier or tier <= 0 then return "None" end
 local lbl = nil
 Fn.try("tools", function()
  local sg = Fn.getScreenGui()
  local btwf = sg and sg:FindFirstChild("BTWeightFrame")
  local btn = btwf and btwf:FindFirstChild("TxtBtn" .. tostring(tier + 1))
  if btn and btn:IsA("TextButton") and btn.Text ~= "" then lbl = btn.Text end end)
 if lbl then return lbl end
 for _, c in ipairs(Const.CHAIN_TIERS) do
  if c.tier == tier then return c.label end
 end
 return "Chains " .. Fn.toRomanNumeral(tier)
end
function Fn.getChainTiers()
 local cds = Fn.getCDS()
 if cds and type(cds.BT_Weight) == "table" and #cds.BT_Weight > 0 then
  local list = {}
  for t = #cds.BT_Weight, 1, -1 do
   local entry = asTable(cds.BT_Weight[t])
   local areaStart = entry and tonumber(entry.AreaStartBT)
   if areaStart and areaStart > 0 then
    table.insert(list, { tier = t, label = Fn.getChainLabel(t), areaStart = areaStart })
   end
  end
  if #list > 0 then return list end
 end
 return Const.CHAIN_TIERS
end
function Fn.getChainAreaStart(chainTier)
 if chainTier <= 0 then return 0 end
 local cds = Fn.getCDS()
 local entry = cds and type(cds.BT_Weight) == "table" and asTable(cds.BT_Weight[chainTier]) or nil
 if entry then
  local v = tonumber(entry.AreaStartBT)
  if v and v > 0 then return v end
 end
 for _, c in ipairs(Const.CHAIN_TIERS) do
  if c.tier == chainTier then return c.areaStart end
 end
 return 0
end
function Fn.getBtZoneReq(chainTier, zoneIdx)
 if chainTier and chainTier > 0 then
  local cds = Fn.getCDS()
  local entry = cds and type(cds.BT_Weight) == "table" and asTable(cds.BT_Weight[chainTier]) or nil
  local fbEntry = nil
  for _, c in ipairs(Const.CHAIN_TIERS) do
   if c.tier == chainTier then fbEntry = c; break end
  end
  local growth = (entry and tonumber(entry.ReqGrowth)) or (fbEntry and tonumber(fbEntry.reqGrowth)) or 2.65
  local areaStart = Fn.getChainAreaStart(chainTier)
  return areaStart * (growth ^ (zoneIdx - 1))
 end
 local cds = Fn.getCDS()
 local btT = cds and type(cds.BT_Training) == "table" and asTable(cds.BT_Training[zoneIdx]) or nil
 if btT and tonumber(btT.Damage) then return tonumber(btT.Damage) * 2 end
 local z = Const.STAT_CONFIGS.BT.zones[zoneIdx]
 return z and z.req or 0
end
function Fn.getBtZoneGive(chainTier, zoneIdx)
 local cds = Fn.getCDS()
 if chainTier and chainTier > 0 then
  local btw = cds and type(cds.BT_Weight) == "table" and asTable(cds.BT_Weight[chainTier]) or nil
  local fbEntry = nil
  for _, c in ipairs(Const.CHAIN_TIERS) do
   if c.tier == chainTier then fbEntry = c; break end
  end
  local gm = (btw and tonumber(btw.GiveMulti)) or (fbEntry and tonumber(fbEntry.giveMulti))
  if not gm then gm = 1.6e6 * (256 ^ (chainTier - 1)) end
  local giveGrowth = (btw and tonumber(btw.GiveGrowth)) or (fbEntry and tonumber(fbEntry.giveGrowth)) or 2.0
  return gm * (giveGrowth ^ (zoneIdx - 1))
 end
 local btT = cds and type(cds.BT_Training) == "table" and asTable(cds.BT_Training[zoneIdx]) or nil
 if btT and tonumber(btT.Give) then return tonumber(btT.Give) end
 return 2 ^ (zoneIdx - 1)
end
function Fn.getFistWeightLabel(tier)
 if not tier or tier <= 0 then return "None" end
 local lbl = nil
 Fn.try("tools", function()
  local sg = Fn.getScreenGui()
  local fwf = sg and sg:FindFirstChild("FistUpgradeFrame")
  local btn = fwf and fwf:FindFirstChild("TxtBtn" .. tostring(tier + 1))
  if btn and btn:IsA("TextButton") and btn.Text ~= "" then lbl = btn.Text end end)
 return lbl or (Const.FS_WEIGHT_LABELS and Const.FS_WEIGHT_LABELS[tier]) or ("Weight " .. Fn.toRomanNumeral(tier))
end
function Fn.getBestFistWeightTier(fsVal)
 fsVal = tonumber(fsVal) or 0
 local cpd = Fn.getClientData()
 local mqNo = Fn.getEffectiveMainQuestNo(cpd)
 local cds = Fn.getCDS()
 if cds and type(cds.FS_Weight) == "table" then
  local sawValid = false
  local maxFsTier = math.max(#cds.FS_Weight, 21)
  for t = maxFsTier, 1, -1 do
   local fw = asTable(cds.FS_Weight[t])
   if fw and type(fw.Req) == "table" then
    sawValid = true
    local ok = true
    local reqMq = tonumber(fw.Req.MainQuest)
    local reqFs = tonumber(fw.Req.FistStrength)
    if fw.Req.MainQuest ~= nil and (not reqMq or mqNo < reqMq) then ok = false end
    if ok and fw.Req.FistStrength ~= nil and (not reqFs or fsVal < reqFs) then ok = false end
    if ok then return t end
   end
  end
  if sawValid then return 0 end
 end
 if mqNo < 10 then return 0 end
 for _, fw in ipairs(Const.FS_WEIGHT_TIERS) do
  if fsVal >= fw.reqFS then return fw.tier end
 end
 return 0
end
-- Section: 07-weights-and-chains - chain and leg-weight equipment management
function Fn.unequipFistWeights(force)
 local _, inChar = Fn.findTool("Fist Training2")
 if not force and State.activeFistWeight == 0 and not inChar then return end
 if not stopRetryReady("fistWeight", force) then return end
 local ok = Fn.fireRemote({ "FistWeight_Request", 0 })
 if inChar then Fn.unequipToolsIfHolding({ "Fist Training2" }) end
 if ok then State.activeFistWeight = 0; State.activeFistWeightLabel = "None" end
end
function Fn.equipBestFistWeight(fsVal, forceManual)
 if not forceManual and not Cfg.autoEquipFistWeights then return 0 end
 local bestFw = Fn.getBestFistWeightTier(fsVal)
 if bestFw <= 0 then
  if State.activeFistWeight > 0 then Fn.unequipFistWeights() end
  return 0
 end
 local char, hum = Fn.getCharParts()
 if not char or not hum then return 0 end
 local ft2 = Fn.findTool("Fist Training2")
 if not ft2 then return 0 end
 if ft2.Parent ~= char then
  Fn.try("weights", function() hum:EquipTool(ft2) end)
  if ft2.Parent ~= char then return 0 end
 end
 local now = os.clock()
 if State.activeFistWeight ~= bestFw and (now - (State.lastFistWeightTick or 0)) < 1.0 then return bestFw end
 if State.activeFistWeight ~= bestFw or (now - (State.lastFistWeightTick or 0)) >= 4.0 then
  State.lastFistWeightTick = now
  local ok = Fn.fireRemote({ "FistWeight_Request", bestFw })
  if ok then State.activeFistWeight = bestFw; State.activeFistWeightLabel = Fn.getFistWeightLabel(bestFw) end
 end
 return bestFw
end
function Fn.getServerConfirmedChainTier()
 local rawNum = nil
 Fn.try("weights", function()
  local map = Svc.Workspace:FindFirstChild("Map")
  local warnRoot = map and map:FindFirstChild("Training_WarnBbGuis")
  local btf = warnRoot and warnRoot:FindFirstChild("BodyToughness")
  local water = btf and btf:FindFirstChild("Water")
  local gui = water and water:FindFirstChild("WarnBBGui")
  local lbl = gui and gui:FindFirstChild("TextLabel")
  if lbl then rawNum = lbl:GetAttribute("NumRaw") end
 end)
 return Fn.resolveLiveEquippedChainTier(rawNum, Fn.getChainTiers())
end
function Fn.unequipChain(force)
 local _, inChar = Fn.findTool("BTWeight")
 if not force and not State.chainEquipped and State.activeChainTier == 0 and not inChar then return end
 if not stopRetryReady("chain", force) then return end
 local ok = Fn.fireRemote({ "BTWeight_Request", 0 })
 if inChar then Fn.unequipToolsIfHolding({ "BTWeight" }) end
 if force or ok then
  State.chainEquipped = false
  State.activeChainTier = 0
  State.activeChainLabel = "None"
  State.chainMismatchCount = 0
 end
end
function Fn.onLeaveBtTraining(targetStat)
 Fn.unequipChain(true)
 Fn.unequipToolsIfHolding({ "Push Up" })
 State.lastZoneName = nil
 State.zoneArrivalTick = 0
 State.btInZoneTick = 0
 State.btCurrentPick = nil
 State.chainMismatchCount = 0
 State.hpSamples = {}
 local _, hum = Fn.getCharParts()
 local hpRatio = (hum and hum.MaxHealth and hum.MaxHealth > 0) and (hum.Health / hum.MaxHealth) or 1
 if Fn.shouldClearRestOnStatSwitch(State.resting, State.retreatReason, targetStat, hpRatio) then
  State.resting = false
  State.retreatReason = nil
  State.retreatLiftY = nil
  State.retreatCooldownUntil = 0
 end
end
function Fn.onEnterBtTraining()
 State.lastZoneName = nil
 State.zoneArrivalTick = 0
 State.btInZoneTick = 0
 State.btCurrentPick = nil
 State.hpSamples = {}
 local _, hum = Fn.getCharParts()
 local hpRatio = (hum and hum.MaxHealth and hum.MaxHealth > 0) and (hum.Health / hum.MaxHealth) or 1
 if Fn.shouldClearRestOnStatSwitch(State.resting, State.retreatReason, "BT", hpRatio) then
  State.resting = false
  State.retreatReason = nil
  State.retreatLiftY = nil
  State.retreatCooldownUntil = 0
 end
end
function Fn.equipChainTier(tier, forceManual)
 if not forceManual and not Cfg.autoEquipChain then return end
 if not tier or tier <= 0 then
  Fn.unequipChain()
  return
 end
 local function hideBtWeightUi()
  Fn.try("weights", function()
   local sg = Fn.getScreenGui()
   local btwf = sg and sg:FindFirstChild("BTWeightFrame")
   if btwf then btwf.Visible = false end end)
 end
 Fn.setFlightState(false, os.clock())
 local _, wasInChar = Fn.findTool("BTWeight")
 if not wasInChar then
  State.chainEquipped = false
  State.activeChainTier = 0
  State.activeChainLabel = "None"
 end
 local btTool = Fn.equipToolByName("BTWeight")
 if not btTool then return end
 local now = os.clock()
 if wasInChar and not forceManual and State.chainEquipped and State.activeChainTier == tier and (now - (State.lastChainTick or 0)) >= 1.2 then
  local liveTier = Fn.getServerConfirmedChainTier()
  if liveTier ~= nil and liveTier ~= tier then
   State.chainEquipped = false
   State.activeChainTier = liveTier
   State.chainMismatchCount = (State.chainMismatchCount or 0) + 1
  elseif liveTier == tier then
   State.chainMismatchCount = 0
  end
 end
 if not Fn.shouldFireChainEquipRemote(wasInChar, State.chainEquipped, State.activeChainTier, tier, now, State.lastChainTick, State.lastChainReequipTick, forceManual) then
  if not wasInChar then hideBtWeightUi(); task.defer(hideBtWeightUi) end
  return
 end
 if wasInChar and not forceManual and not stopRetryReady("chainEquip", false) then return end
 local fireOk = Fn.fireRemote({ "BTWeight_Request", tier })
 if not fireOk then
  State.lastChainTick = now
  return
 end
 hideBtWeightUi()
 task.defer(hideBtWeightUi)
 if not wasInChar then State.lastChainReequipTick = now end
 State.chainEquipped = true
 State.activeChainTier = tier
 State.activeChainLabel = Fn.getChainLabel(tier)
 State.lastChainTick = now
end
function Fn.equipBestChain(bt, forceManual)
 bt = tonumber(bt) or 0
 if not forceManual and not Cfg.autoEquipChain then return end
 local btTool = Fn.findTool("BTWeight")
 if not btTool then return end
 local chosenTier = 0
 for _, c in ipairs(Fn.getChainTiers()) do
  if bt >= Fn.getChainAreaStart(c.tier) then
   chosenTier = c.tier
   break
  end
 end
 if chosenTier == 0 and forceManual then chosenTier = 1 end
 if chosenTier > 0 then
  Fn.equipChainTier(chosenTier, forceManual)
 elseif not forceManual and State.chainEquipped then
  Fn.unequipChain()
 end
end
function Fn.getWeightMaxTier()
 if State.weightMaxTierCache and (os.clock() - (State.weightMaxTierTick or 0)) < 5.0 then
  return State.weightMaxTierCache
 end
 local maxTier = Const.WEIGHT_MAX_TIER
 Fn.try("weights", function()
  local sg = Fn.getScreenGui()
  local wf = sg and sg:FindFirstChild("WeightFrame")
  if wf then
   for _, ch in ipairs(wf:GetChildren()) do
    if ch:IsA("TextButton") then
     local btnNum = tonumber(string.match(ch.Name, "^TxtBtn(%d+)$"))
     if btnNum and btnNum >= 2 then
      local t = btnNum - 1
      if t > maxTier then maxTier = t end
     end
    end
   end
  end end)
 State.weightMaxTierCache = maxTier
 State.weightMaxTierTick = os.clock()
 return maxTier
end
function Fn.getWeightLabel(tier)
 if not tier or tier <= 0 then return "None" end
 local lbl = nil
 Fn.try("weights", function()
  local sg = Fn.getScreenGui()
  local wf = sg and sg:FindFirstChild("WeightFrame")
  local btn = wf and wf:FindFirstChild("TxtBtn" .. tostring(tier + 1))
  if btn and btn:IsA("TextButton") and btn.Text ~= "" then lbl = btn.Text end end)
 return lbl or Const.WEIGHT_LABELS[tier] or ("Weight #" .. tostring(tier))
end
function Fn.unequipWeights(force)
 local cpd = Fn.getClientData()
 local eq = (type(cpd) == "table" and tonumber(cpd.EquippedWeight)) or 0
 local hadProbe = State.weightProbeTier ~= nil
 if not force and not hadProbe and not State.weightsEquipped and eq == 0 then
  State.weightPendingStepDown = nil
  State.weightWarnAskSent = false
  return
 end
 if not stopRetryReady("weights", force) then return end
 State.weightProbeTier = nil
 State.weightPendingStepDown = nil
 State.weightWarnAskSent = false
 local ok = Fn.fireRemote({ "EquipWeight_Request", 0 })
 if ok then
  State.weightsEquipped = false
  State.activeWeightTier = 0
  State.activeWeightLabel = "None"
  State.weightLastStepTick = os.clock()
 end
end
function Fn.equipBestWeights(ms, jp, wantMS, wantJP, forceManual)
 if not forceManual and not Cfg.autoEquipWeights then return end
 if not wantMS and not wantJP and not forceManual then return end
 ms = tonumber(ms) or 0
 jp = tonumber(jp) or 0
 local now = os.clock()
 -- SPTS leg weights always require BOTH JumpForce and MovementSpeed
 local checkStat = math.min(ms, jp)
 local cpd = Fn.getClientData()
 local eq = tonumber(cpd and cpd.EquippedWeight) or 0
 local ws = tonumber(cpd and cpd.WalkSpeed) or 16
 local jpw = tonumber(cpd and cpd.JumpPower) or 50
 local crcMod = Fn.getCRCMod()
 local warnTier, warnUntil = nil, 0
 local function isWarnUntilActive(untilVal, nowTick)
  local v = tonumber(untilVal)
  if not v or v <= 0 then return false end
  if v > 1e9 then return os.time() < v end
  return nowTick < v
 end
 if crcMod and type(crcMod.Storage) == "table" then
  warnUntil = tonumber(crcMod.Storage.LegWeightNeedUntil) or 0
  warnTier = tonumber(crcMod.Storage.LegWeightNeedTier)
  local needText = crcMod.Storage.LegWeightNeedText
  if type(needText) == "string" and needText ~= "" then
   local parsedReq = Fn.parseStatText(needText)
   local wt = (warnTier and warnTier > 0) and warnTier or (isWarnUntilActive(warnUntil, now) and (State.weightProbeTier or eq) or nil)
   if wt and wt > 0 and parsedReq and parsedReq > 0 then
    State.weightLearnedReqs[wt] = math.max(State.weightLearnedReqs[wt] or 0, parsedReq)
   end
  end
 end
 if State.weightPendingStepDown ~= nil then
  if eq == State.weightPendingStepDown or (now - (State.weightStepDownTick or 0)) >= 1.5 then
   State.weightPendingStepDown = nil
  else
   return
  end
 end
 local activeWarn = isWarnUntilActive(warnUntil, now) and warnTier and (warnTier == eq) and ((now - (State.weightStepDownTick or 0)) >= 1.5)
 local tooHeavy = (eq > 0) and ((ws <= 9) or (jpw <= 9) or activeWarn)
 if tooHeavy then
  State.weightRejectedAt[eq] = math.max(State.weightRejectedAt[eq] or 0, checkStat)
  State.weightRejectedTick[eq] = now
  if (State.weightBestGoodTier or 0) >= eq then State.weightBestGoodTier = math.max(0, eq - 1) end
  local sinceStep = now - (State.weightLastStepTick or 0)
  if State.weightLearnedReqs[eq] == nil and sinceStep < 0.45 then
   if sinceStep >= 0.22 and not State.weightWarnAskSent then
    State.weightWarnAskSent = true
    Fn.fireRemote({ wantMS and "Add_MS_Request" or "Add_JF_Request" })
   end
   return
  end
  State.weightProbeTier = nil
  State.weightWarnAskSent = false
  local stepDown = math.max(0, eq - 1)
  State.weightLastStepTick = now
  State.weightStepDownTick = now
  State.weightPendingStepDown = stepDown
  if Fn.fireRemote({ "EquipWeight_Request", stepDown }) then
   State.weightsEquipped = (stepDown > 0)
   State.activeWeightTier = stepDown
   State.activeWeightLabel = (stepDown > 0) and Fn.getWeightLabel(stepDown) or "None"
  end
  return
 end
 if State.weightProbeTier then
  local pTier = State.weightProbeTier
  local elapsedProbe = now - (State.weightProbeTick or now)
  if eq == pTier and elapsedProbe >= 0.35 then
   State.weightsEquipped = true
   State.activeWeightTier = eq
   State.activeWeightLabel = Fn.getWeightLabel(eq)
   State.weightBestGoodTier = math.max(State.weightBestGoodTier or 0, eq)
   State.weightCapTier = math.max(State.weightCapTier, eq)
   State.weightTimeoutCount[pTier] = 0
   State.weightTimeoutUntil[pTier] = nil
   State.weightProbeTier = nil
   State.weightWarnAskSent = false
   State.weightLastStepTick = now
  elseif elapsedProbe >= 1.5 then
   local cnt = (State.weightTimeoutCount[pTier] or 0) + 1
   State.weightTimeoutCount[pTier] = cnt
   local backoff = (pTier <= 1) and math.min(15.0, 4.0 * cnt) or ((cnt >= 2) and 120.0 or 20.0)
   State.weightTimeoutUntil[pTier] = now + backoff
   State.weightsEquipped = (eq > 0)
   State.activeWeightTier = eq
   State.activeWeightLabel = (eq > 0) and Fn.getWeightLabel(eq) or "None"
   State.weightProbeTier = nil
   State.weightWarnAskSent = false
   State.weightLastStepTick = now
  end
  return
 end
 if eq > 0 then
  State.weightsEquipped = true
  State.activeWeightTier = eq
  State.activeWeightLabel = Fn.getWeightLabel(eq)
  State.weightBestGoodTier = math.max(State.weightBestGoodTier or 0, eq)
  State.weightTimeoutCount[eq] = 0
  State.weightTimeoutUntil[eq] = nil
 else
  State.weightsEquipped = false
  State.activeWeightTier = 0
  State.activeWeightLabel = "None"
  if not forceManual and (now - State.weightLastStepTick) < 0.8 then return end
 end
 local nextTier
 local best = State.weightBestGoodTier or 0
 if eq == 0 and best > 0 then
  local bLearn = State.weightLearnedReqs[best]
  local bRej = State.weightRejectedAt[best]
  if (not bLearn or checkStat >= bLearn)
   and (not bRej or checkStat > bRej)
   and now >= (State.weightTimeoutUntil[best] or 0) then
   nextTier = best
  else
   nextTier = 1
  end
 else
  nextTier = eq + 1
 end
 if nextTier <= Fn.getWeightMaxTier() then
  local learned = State.weightLearnedReqs[nextTier]
  local rej = State.weightRejectedAt[nextTier]
  local rejTick = State.weightRejectedTick[nextTier] or 0
  local tUntil = State.weightTimeoutUntil[nextTier] or 0
  local eligible
  if forceManual then
   eligible = true
  elseif now < tUntil then
   eligible = false
  elseif learned then
   if rej and rej >= learned then
    eligible = (checkStat >= math.max(learned, rej * 1.5)) and ((now - rejTick) >= 30.0)
   else
    eligible = (checkStat >= learned)
   end
  elseif rej then
   eligible = (checkStat >= rej * 2.5) and ((now - rejTick) >= 30.0)
  else
   eligible = true
  end
  if eligible and (forceManual or (now - State.weightLastStepTick) >= 0.75) then
   State.weightLastStepTick = now
   State.weightWarnAskSent = false
   if Fn.fireRemote({ "EquipWeight_Request", nextTier }) then
    if forceManual then
     State.weightProbeTier = nil
    else
     State.weightProbeTier = nextTier
     State.weightProbeTick = now
     State.weightProbeStat = checkStat
    end
   end
  end
 end
end
-- Section: 08-movement - safe position search, noclip, float/ground movement, retreat, zone requirements
function Fn.findSecludedSafePos()
 if State.localSafePad then
  Fn.try("movement", function() State.localSafePad:Destroy() end)
  State.localSafePad = nil
 end
 local straySafe = Svc.Workspace:FindFirstChild("SPTS_SafeGround")
 if straySafe then Fn.try("movement", function() straySafe:Destroy() end) end
 local b = Const.MAP_EDGE_BOUNDS
 local function minPlrDist(pos)
  local best = math.huge
  for _, plr in ipairs(Svc.Players:GetPlayers()) do
   if plr ~= LocalPlayer and plr.Character then
    local pRoot = plr.Character:FindFirstChild("HumanoidRootPart")
    if pRoot then best = math.min(best, (pRoot.Position - pos).Magnitude) end
   end
  end
  return best
 end
 if Fn.isFlightUnlocked() then
  local midX = (b.minX + b.maxX) * 0.5
  local midZ = (b.minZ + b.maxZ) * 0.5
  local y = b.safeY
  local edgeCands = {
   Vector3.new(b.maxX, y, b.minZ),
   Vector3.new(b.maxX, y, b.maxZ),
   Vector3.new(b.minX, y, b.minZ),
   Vector3.new(b.minX, y, b.maxZ),
   Vector3.new(b.maxX, y, midZ),
   Vector3.new(b.minX, y, midZ),
   Vector3.new(midX, y, b.minZ),
   Vector3.new(midX, y, b.maxZ),
  }
  local bestPos, bestMinDist = edgeCands[1], -1
  for _, cand in ipairs(edgeCands) do
   local d = minPlrDist(cand)
   if d > bestMinDist then bestMinDist, bestPos = d, cand end
  end
  return bestPos
 end
 local params = RaycastParams.new()
 params.FilterType = Enum.RaycastFilterType.Exclude
 local ignore = {}
 if LocalPlayer and LocalPlayer.Character then table.insert(ignore, LocalPlayer.Character) end
 if State.localSafePad then table.insert(ignore, State.localSafePad) end
 local monstersFolder = Svc.Workspace:FindFirstChild("Monsters")
 if monstersFolder then table.insert(ignore, monstersFolder) end
 for _, plr in ipairs(Svc.Players:GetPlayers()) do
  if plr.Character then table.insert(ignore, plr.Character) end
 end
 params.FilterDescendantsInstances = ignore
 local btZoneParts = (State.discoveredZoneParts and State.discoveredZoneParts.BT) or {}
 local bestPos, bestMinDist, bestHasGround = Vector3.new(b.maxX, 60, b.maxZ), -1, false
 for _, radius in ipairs(Const.SAFE_RADII) do
  for i = 0, 7 do
   local angle = (math.pi * 2 / 8) * i
   local cx = math.clamp(math.cos(angle) * radius, b.minX, b.maxX)
   local cz = math.clamp(math.sin(angle) * radius, b.minZ, b.maxZ)
   local ray = Svc.Workspace:Raycast(Vector3.new(cx, 1500, cz), Vector3.new(0, -2200, 0), params)
   local cand = ray and (ray.Position + Vector3.new(0, 3, 0)) or Vector3.new(cx, 60, cz)
   local inHazard = false
   for _, zp in pairs(btZoneParts) do
    if Fn.isInsideZonePart(cand, zp) then inHazard = true; break end
   end
   if not inHazard then
    local hasGround = (ray ~= nil) and (ray.Instance ~= nil) and (ray.Instance.Name ~= "Water") and (ray.Normal.Y >= 0.85)
    local minDist = minPlrDist(cand)
    if (hasGround and not bestHasGround) or (hasGround == bestHasGround and minDist > bestMinDist) then
     bestMinDist, bestPos, bestHasGround = minDist, cand, hasGround
    end
   end
  end
 end
 return bestPos
end
function Fn.getFsWeightSafePos()
 local b = Const.MAP_EDGE_BOUNDS
 local cur = State.fsWeightSafePos or Const.FS_WEIGHT_SAFE_POS
 local function minPlrDist(pos)
  local best = math.huge
  for _, plr in ipairs(Svc.Players:GetPlayers()) do
   if plr ~= LocalPlayer and plr.Character then
    local pRoot = plr.Character:FindFirstChild("HumanoidRootPart")
    if pRoot then best = math.min(best, (pRoot.Position - pos).Magnitude) end
   end
  end
  return best
 end
 if minPlrDist(cur) >= 800 then
  State.fsWeightSafePos = cur
  return cur
 end
 local midX = (b.minX + b.maxX) * 0.5
 local midZ = (b.minZ + b.maxZ) * 0.5
 local skyY = b.skyY
 local cands = {
  Vector3.new(b.maxX, skyY, b.minZ),
  Vector3.new(b.maxX, skyY, b.maxZ),
  Vector3.new(b.minX, skyY, b.minZ),
  Vector3.new(b.minX, skyY, b.maxZ),
  Vector3.new(b.maxX, skyY, midZ),
  Vector3.new(b.minX, skyY, midZ),
  Vector3.new(midX, skyY, b.minZ),
  Vector3.new(midX, skyY, b.maxZ),
 }
 local bestPos, bestDist = cur, minPlrDist(cur)
 for _, cand in ipairs(cands) do
  local d = minPlrDist(cand)
  if d > bestDist then bestDist, bestPos = d, cand end
 end
 State.fsWeightSafePos = bestPos
 return bestPos
end
function Fn.stepNativeFlightTowards(char, hum, root, targetPos, stopRadius, now)
 stopRadius = stopRadius or 24
 now = now or os.clock()
 local flying, fbv = Fn.ensureNativeFlight(char, hum, root, now)
 if not flying or not fbv then
  State.flightSteerTarget = nil
  return false, "Engaging Flight"
 end
 local dist = (targetPos - root.Position).Magnitude
 if dist <= stopRadius then
  State.flightSteerTarget = nil
  for _, c in ipairs(root:GetChildren()) do
   if c.Name == "FlyBodyVel" and c:IsA("BodyVelocity") then c.Velocity = Vector3.zero end
  end
  return true, "Hovering"
 end
 State.flightSteerStopDist = stopRadius
 State.flightSteerClimb = true
 State.flightSteerTarget = targetPos
 return false, ("Flying %dm"):format(math.floor(dist))
end
function Fn.setCharNoclip(char, enabled)
 if enabled then
  if not char then return end
  for _, part in ipairs(char:GetDescendants()) do
   if part:IsA("BasePart") and part.CanCollide then
    if State.noclipBackup[part] == nil then State.noclipBackup[part] = true end
    part.CanCollide = false
   end
  end
 else
  for part, orig in pairs(State.noclipBackup) do
   if part and part.Parent and part:IsA("BasePart") then
    Fn.try("movement", function() part.CanCollide = orig end)
   end
  end
  State.noclipBackup = {}
 end
end
function Fn.isGameInvisible()
 return LocalPlayer ~= nil and LocalPlayer:GetAttribute("SPTS_Invisible") ~= nil
end
function Fn.canUseInvisibilitySkill()
 local char, hum = Fn.getCharParts()
 if not char or not hum then return false end
 if Fn.getStatValue("PP") < 20 then return false end
 local cpd = Fn.getClientData()
 local questNo = Fn.getEffectiveMainQuestNo(cpd)
 return questNo >= 4
end
function Fn.shouldDisableAutofarmInvisibility(now)
 now = tonumber(now) or 0
 return (Cfg.monsterFarmEnabled == true) or (Cfg.rangedSphereEnabled == true)
  or (State.soulLockPart ~= nil) or ((now - (State.lastAtkTick or 0)) < 1.5)
end
function Fn.wantsAutofarmInvisibility(now)
 local train = Cfg.trainEnabled
 local autoTraining = (train.BT or train.FS or train.PP or train.MS or train.JP or Cfg.autoBasicQuests or Cfg.autoDailyQuests or Cfg.autoWeeklyQuests) == true
 return autoTraining and not Fn.shouldDisableAutofarmInvisibility(now)
end
function Fn.nextAutofarmInvisibility(want, current, engaged, sinceRequest, now, canUse)
 if want then
  engaged = true
  if current then return false, true end
  if (now - sinceRequest) < 5.0 or not canUse then return false, true end
  return true, true
 end
 if not engaged then return false, false end
 if not current then return false, false end
 if (now - sinceRequest) < 5.0 or not canUse then return false, true end
 return true, false
end
function Fn.updateAutofarmInvisibility(now)
 now = now or os.clock()
 local want = Fn.wantsAutofarmInvisibility(now)
 if not want and not Fn.shouldDisableAutofarmInvisibility(now) then
  State.autoInvisEngaged = false
  return
 end
 local current = Fn.isGameInvisible()
 local toggle, engaged = Fn.nextAutofarmInvisibility(want, current, State.autoInvisEngaged,
  State.autoInvisLastReqTick or 0, now, Fn.canUseInvisibilitySkill())
 State.autoInvisEngaged = engaged
 if toggle then
  State.autoInvisLastReqTick = now
  Fn.fireRemote({ "Skill_Invisible" })
 end
end
function Fn.releaseAutofarmInvisibility()
 if not State.autoInvisEngaged then return end
 State.autoInvisEngaged = false
 if Fn.isGameInvisible() then Fn.fireRemote({ "Skill_Invisible" }) end
end
function Fn.ensureFloatMover(hum, root)
 if not root or not root.Parent then return nil end
 if hum and hum.Sit then hum.Sit = false end
 local bv = root:FindFirstChild(Const.BV_NAME)
 if bv and not bv:IsA("BodyVelocity") then
  Fn.try("movement", function() bv:Destroy() end)
  bv = nil
 end
 if not bv then bv = Instance.new("BodyVelocity"); bv.Name = Const.BV_NAME; bv.Parent = root end
 bv.MaxForce = Vector3.new(1e6, 1e6, 1e6)
 bv.P = 12500
 if bv.Velocity == nil then bv.Velocity = Vector3.zero end
 State.floatActive = true
 return bv
end
function Fn.clearFloatMover(hum, root, forceRestoreNoclip, keepNative)
 if not keepNative and State.nativeTravelActive then
  Fn.stopNativeFlight(root and root.Parent or (LocalPlayer and LocalPlayer.Character), hum, root, os.clock())
 end
 local hasBv = false
 if root then
  for _, ch in ipairs(root:GetChildren()) do
   if ch.Name == Const.BV_NAME then
    hasBv = true
    Fn.try("movement", function() ch:Destroy() end)
   end
  end
 end
 local hadFloat = State.floatActive or hasBv
 if not hadFloat and next(State.noclipBackup) == nil then return end
 if root and hadFloat then
  Fn.try("movement", function()
   root.AssemblyLinearVelocity = Vector3.zero
   root.AssemblyAngularVelocity = Vector3.zero end)
 end
 if forceRestoreNoclip or not Cfg.noclipEnabled then Fn.setCharNoclip(root and root.Parent or nil, false) end
 State.floatActive = false
 State.flightHoverY = nil
 if hum and hadFloat then
  Fn.try("movement", function()
   if hum.PlatformStand then hum.PlatformStand = false end
   local st = hum:GetState()
   if st == Enum.HumanoidStateType.PlatformStanding or st == Enum.HumanoidStateType.Physics then
    hum:ChangeState(Enum.HumanoidStateType.Running)
   end end)
 end
end
function Fn.stopActiveActions(now, includePushUp, keepNativeFlight)
 now = now or os.clock()
 Fn.stopMeditation(nil, keepNativeFlight)
 Fn.stopSoulAttack()
 if not keepNativeFlight then
  if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget then
   local char, hum, root = Fn.getCharParts()
   Fn.stopNativeFlight(char, hum, root, now)
  else
   Fn.setFlightState(false, now)
  end
  State.flightSteerTarget = nil
 end
 Fn.unequipChain()
 Fn.unequipWeights()
 Fn.unequipFistWeights()
 Fn.unequipToolsIfHolding(includePushUp and { "Push Up", "Fist Training" } or { "Fist Training" })
end
function Fn.clearZonePad()
 if State.localZonePad then
  Fn.try("movement", function() State.localZonePad:Destroy() end)
  State.localZonePad = nil
 end
 local stray = Svc.Workspace:FindFirstChild("SPTS_ZonePad")
 if stray then Fn.try("movement", function() stray:Destroy() end) end
end
function Fn.isPointStrictlyInBox(localPos, boxSize, marginXZ, marginY)
 if not localPos or not boxSize or localPos.X == nil or boxSize.X == nil then return false end
 local hx, hy, hz = boxSize.X * 0.5, boxSize.Y * 0.5, boxSize.Z * 0.5
 local mXZ = math.max(0, tonumber(marginXZ) or 0.25)
 local mY = math.max(0, tonumber(marginY) or 0.25)
 return math.abs(localPos.X) <= math.max(0.25, hx - mXZ)
  and math.abs(localPos.Z) <= math.max(0.25, hz - mXZ)
  and math.abs(localPos.Y) <= math.max(0.25, hy - mY)
end
function Fn.getZoneInBoxMarginY(zoneSizeY, needsPad)
 if needsPad == true then return 0.25 end
 local sy = tonumber(zoneSizeY) or 0
 if sy > 0 and sy <= 12 then return 0 end
 return 0.25
end
function Fn.computeFlightSteerStopDist(hasZonePart, inZone, stopRadius)
 if hasZonePart == true then
  return (inZone == true) and 1.2 or 0.35
 end
 return math.min(tonumber(stopRadius) or 5, 3.5)
end
function Fn.isStrictlyInsideZonePart(pos, zonePart, marginXZ, marginY)
 if typeof(pos) ~= "Vector3" or not zonePart or not zonePart.Parent or not zonePart:IsA("BasePart") then return false end
 local ok, loc = Fn.try("movement", function() return zonePart.CFrame:PointToObjectSpace(pos) end)
 if not ok or typeof(loc) ~= "Vector3" then return false end
 return Fn.isPointStrictlyInBox(loc, zonePart.Size, marginXZ, marginY)
end
function Fn.isInsideZonePart(pos, zonePart)
 if typeof(pos) ~= "Vector3" or not zonePart or not zonePart.Parent or not zonePart:IsA("BasePart") then return false end
 local ok, loc = Fn.try("movement", function() return zonePart.CFrame:PointToObjectSpace(pos) end)
 if not ok or typeof(loc) ~= "Vector3" then return false end
 local half = zonePart.Size * 0.5
 return math.abs(loc.X) <= (half.X + 0.5) and math.abs(loc.Z) <= (half.Z + 0.5) and loc.Y >= -(half.Y + 4) and loc.Y <= (half.Y + 8)
end
function Fn.hasSolidGroundUnder(pos, maxDrop)
 if typeof(pos) ~= "Vector3" then return false end
 maxDrop = maxDrop or 16
 local now = os.clock()
 local cache = State.groundRayCache
 if cache and cache.maxDrop == maxDrop and (now - cache.tick) < 0.2
  and (cache.pos - pos).Magnitude < 0.05 then return cache.hit end
 local params = RaycastParams.new()
 params.FilterType = Enum.RaycastFilterType.Exclude
 Fn.try("movement", function() params.RespectCanCollide = true end)
 local ignore = {}
 if LocalPlayer and LocalPlayer.Character then table.insert(ignore, LocalPlayer.Character) end
 if State.localZonePad then table.insert(ignore, State.localZonePad) end
 local monstersFolder = Svc.Workspace:FindFirstChild("Monsters")
 if monstersFolder then table.insert(ignore, monstersFolder) end
 local map = Svc.Workspace:FindFirstChild("Map")
 local cols = map and map:FindFirstChild("Training_Collisions")
 if cols then table.insert(ignore, cols) end
 for _, plr in ipairs(Svc.Players:GetPlayers()) do
  if plr.Character then table.insert(ignore, plr.Character) end
 end
 params.FilterDescendantsInstances = ignore
 local res = Svc.Workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -maxDrop, 0), params)
 local hit = res ~= nil
 State.groundRayCache = { pos = pos, maxDrop = maxDrop, tick = now, hit = hit }
 return hit
end
function Fn.stepFloatTowards(hum, root, targetPos, stopRadius, zonePart, needsPad, preserveChains)
 stopRadius = tonumber(stopRadius) or 5
 if not root or not root.Parent or typeof(targetPos) ~= "Vector3" then
  Fn.clearFloatMover(hum, root)
  return true
 end
 local offset = targetPos - root.Position
 local dist = offset.Magnitude
 local horizDist = Vector3.new(offset.X, 0, offset.Z).Magnitude
 local vertDist = math.abs(offset.Y)
 local marginY = zonePart and Fn.getZoneInBoxMarginY(zonePart.Size.Y, needsPad) or 0.25
 local inZone = zonePart and Fn.isStrictlyInsideZonePart(root.Position, zonePart, 0.25, marginY)
 local tightR = math.min(stopRadius, 3.5)
 local arrivedNow = false
 local isMoving = State.floatActive or State.nativeTravelActive
 if not isMoving then
  if needsPad then
   arrivedNow = (horizDist <= 9.5 and vertDist <= 7 and (not zonePart or inZone))
  elseif zonePart then
   arrivedNow = inZone and ((dist <= stopRadius + 4) or (horizDist <= stopRadius + 4 and vertDist <= math.max(stopRadius + 8, 12))
    or Fn.hasSolidGroundUnder(root.Position, 16))
  else
   arrivedNow = (dist <= stopRadius + 4) or (horizDist <= stopRadius + 4 and vertDist <= math.max(stopRadius + 8, 12))
  end
 else
  if zonePart then
   arrivedNow = inZone and horizDist <= tightR and vertDist <= 4.0
  else
   arrivedNow = dist <= stopRadius or (horizDist <= stopRadius and vertDist <= math.max(stopRadius, 6))
  end
 end
 if arrivedNow then
  State.nativeStuckPos = nil
  State.nativeStuckTick = 0
  State.nativeStuckNoclipUntil = 0
  State.flightSteerNoclip = false
  Fn.clearZonePad()
  if needsPad and Fn.isFlightUnlocked() then
   State.flightSteerTarget = nil
   State.nativeTravelActive = false
   Fn.releaseGameFlightDrive()
   if not Cfg.noclipEnabled and root.Parent then Fn.setCharNoclip(root.Parent, false) end
   for _, c in ipairs(root:GetChildren()) do
    if c.Name == "FlyBodyVel" and c:IsA("BodyVelocity") then c.Velocity = Vector3.zero end
   end
   return true
  end
  State.flightSteerTarget = nil
  State.nativeTravelActive = false
  Fn.releaseGameFlightDrive()
  local senvArr = Fn.getLocalFlyEnv()
  if State.flightActive or (senvArr and senvArr.Flying == true)
   or root:FindFirstChild("FlyBodyVel") ~= nil or root:FindFirstChild("FlyBodyGyro") ~= nil then
   Fn.stopNativeFlight(root.Parent, hum, root, os.clock())
  end
  Fn.clearFloatMover(hum, root)
  if zonePart and zonePart.Name == "TornadoTouchPart" and horizDist > 4 then
   Fn.try("movement", function()
    local v = root.AssemblyLinearVelocity
    root.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
   end)
  end
  return true
 end
 Fn.clearZonePad()
 local useNative = Fn.isFlightUnlocked()
 local now = os.clock()
 if Fn.shouldPreserveChainDuringMove(preserveChains, inZone, dist, State.btCurrentPick and State.btCurrentPick.chain or 0, State.activeChainTier) then
  Fn.stopMeditation(nil, useNative)
  Fn.stopSoulAttack()
  if not useNative then Fn.setFlightState(false, now) end
  Fn.unequipToolsIfHolding({ "Push Up", "Fist Training" })
 else
  Fn.stopActiveActions(now, true, useNative)
 end
 State.lastFsTick = math.max(State.lastFsTick or 0, now - 0.08)
 local blockedToTarget = false
 local roofAbove = false
 if root.Parent and (dist > 2.5 and dist <= 90 or (useNative and horizDist > 10)) then
  local losParams = RaycastParams.new()
  losParams.FilterType = Enum.RaycastFilterType.Exclude
  Fn.try("movement", function() losParams.RespectCanCollide = true end)
  local losIgn = { root.Parent }
  if State.localZonePad then table.insert(losIgn, State.localZonePad) end
  local map = Svc.Workspace:FindFirstChild("Map")
  local cols = map and map:FindFirstChild("Training_Collisions")
  if cols then table.insert(losIgn, cols) end
  for _, plr in ipairs(Svc.Players:GetPlayers()) do
   if plr.Character then table.insert(losIgn, plr.Character) end
  end
  losParams.FilterDescendantsInstances = losIgn
  if dist > 2.5 and dist <= 90 then
   local hit = Svc.Workspace:Raycast(root.Position, offset.Unit * math.max(0.5, dist - 2.0), losParams)
   blockedToTarget = hit ~= nil
  end
  if useNative then
   roofAbove = Svc.Workspace:Raycast(root.Position, Vector3.new(0, 18, 0), losParams) ~= nil
  end
 end
 if useNative then
  local char = root.Parent
  if State.nativeTravelActive then
   if not State.nativeStuckPos then
    State.nativeStuckPos = root.Position
    State.nativeStuckTick = now
   elseif (now - (State.nativeStuckTick or 0)) >= 0.55 then
    if (root.Position - State.nativeStuckPos).Magnitude < 3.0 then
     State.nativeStuckNoclipUntil = now + 1.6
    end
    State.nativeStuckPos = root.Position
    State.nativeStuckTick = now
   end
  else
   State.nativeStuckPos = root.Position
   State.nativeStuckTick = now
  end
  local stuckNoclip = now < (State.nativeStuckNoclipUntil or 0)
  local indoorEntry = blockedToTarget and (horizDist <= 45 or dist <= 65)
  local indoorExit = roofAbove and (horizDist > 10 or targetPos.Y > root.Position.Y + 4)
  local needEntryNoclip = indoorEntry or indoorExit or stuckNoclip
  local aimPos = targetPos
  if State.resting and State.retreatLiftY then
   if root.Position.Y < State.retreatLiftY - 2 then
    aimPos = Vector3.new(root.Position.X, State.retreatLiftY + 8, root.Position.Z)
   else
    State.retreatLiftY = nil
   end
  elseif indoorExit then
   aimPos = Vector3.new(targetPos.X, math.max(targetPos.Y + 42, root.Position.Y + 24), targetPos.Z)
  elseif horizDist > 20 and not indoorEntry then
   local clearScale = math.clamp((horizDist - 20) / 40, 0, 1)
   local cruiseY = targetPos.Y + math.max(Const.HOVER_CLEARANCE, 42) * clearScale
   if root.Position.Y < cruiseY then aimPos = Vector3.new(targetPos.X, cruiseY, targetPos.Z) end
  end
  local flying = Fn.ensureNativeFlight(char, hum, root, now)
  if flying then
   State.nativeTravelActive = true
   State.flightSteerNoclip = needEntryNoclip
   if char then
    if needEntryNoclip then
     Fn.setCharNoclip(char, true)
    elseif not Cfg.noclipEnabled then
     Fn.setCharNoclip(char, false)
    end
   end
   State.flightSteerClimb = (horizDist > 45) and (not needEntryNoclip)
   State.flightSteerStopDist = Fn.computeFlightSteerStopDist(zonePart ~= nil, inZone == true, stopRadius)
   State.flightSteerTarget = aimPos
   return false
  end
  State.nativeTravelActive = false
  State.flightSteerTarget = nil
  State.flightSteerNoclip = false
  Fn.releaseGameFlightDrive()
  if Fn.hasGameFlightDriver(Fn.getLocalFlyEnv()) and (now - (State.lastFlightEngageTick or 0)) < 0.55 then
   return false
  end
 end
 local aimPos = targetPos
 if State.resting and State.retreatLiftY then
  if root.Position.Y < State.retreatLiftY - 2 then
   aimPos = Vector3.new(root.Position.X, State.retreatLiftY + 8, root.Position.Z)
  else
   State.retreatLiftY = nil
  end
 elseif horizDist > 20 then
  local clearScale = math.clamp((horizDist - 20) / 40, 0, 1)
  local cruiseY = targetPos.Y + Const.HOVER_CLEARANCE * clearScale
  if root.Position.Y < cruiseY then aimPos = Vector3.new(targetPos.X, cruiseY, targetPos.Z) end
 end
 if root.Parent then
  if dist > 4.5 or root.Position.Y < targetPos.Y - 1 or blockedToTarget then
   Fn.setCharNoclip(root.Parent, true)
  elseif not Cfg.noclipEnabled then
   Fn.setCharNoclip(root.Parent, false)
  end
 end
 local bv = Fn.ensureFloatMover(hum, root)
 if not bv then return true end
 local dir = aimPos - root.Position
 if dir.Magnitude > 0.01 then
  bv.Velocity = dir.Unit * math.min(Const.FLOAT_SPEED, math.max(24, dir.Magnitude * 6))
 else
  bv.Velocity = Vector3.zero
 end
 return false
end
function Fn.triggerEmergencyRetreat(reason, stepDownStat, statVal, btIsLethal)
 local now = os.clock()
 Fn.unequipChain(true)
 Fn.unequipFistWeights(true)
 Fn.stopMeditation(true)
 Fn.stopSoulAttack(true)
 local _, hum, root = Fn.getCharParts()
 local char = LocalPlayer and LocalPlayer.Character
 if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget
  or (root and (root:FindFirstChild("FlyBodyVel") ~= nil or root:FindFirstChild("FlyBodyGyro") ~= nil)) then
  Fn.stopNativeFlight(char, hum, root, now)
 else
  Fn.setFlightState(false, now)
 end
 State.flightSteerTarget = nil
 Fn.unequipWeights(true)
 Fn.unequipToolsIfHolding({ "BTWeight", "Push Up", "Fist Training", "Fist Training2", "Meditate" })
 Fn.clearZonePad()
 State.retreatLiftY = (root and (root.Position.Y + 32)) or nil
 State.resting = true
 State.retreatReason = reason
 State.retreatCooldownUntil = now + 4.0
 State.secludedSafePos = Fn.findSecludedSafePos()
 if stepDownStat == "BT" then
  Fn.recordBtRetreat(statVal or Fn.getStatValue("BT"), now, btIsLethal == true, reason)
 elseif stepDownStat == "FS" then
  State.adaptivePenalty.FS = math.min(#Const.STAT_CONFIGS.FS.zones, (State.adaptivePenalty.FS or 0) + 1)
  State.fsPenaltyStat = statVal or Fn.getStatValue("FS")
 end
 State.zoneArrivalTick = 0
 State.btInZoneTick = 0
end
function Fn.stepGroundMoveTowards(hum, root, targetPos, stopRadius, preserveWeights)
 stopRadius = tonumber(stopRadius) or 5
 if not hum or not root or not root.Parent or typeof(targetPos) ~= "Vector3" then
  Fn.clearZonePad()
  Fn.clearFloatMover(hum, root)
  State.groundStuckPos = nil
  State.groundStuckSince = 0
  State.groundFloatRecoverUntil = 0
  State.groundStuckDist = nil
  return true
 end
 local horizDist = Vector3.new(targetPos.X - root.Position.X, 0, targetPos.Z - root.Position.Z).Magnitude
 local vertDist = math.abs(targetPos.Y - root.Position.Y)
 if horizDist <= stopRadius and vertDist <= 12 then
  Fn.clearZonePad()
  State.flightSteerTarget = nil
  State.nativeTravelActive = false
  Fn.releaseGameFlightDrive()
  local senvArr = Fn.getLocalFlyEnv()
  if State.flightActive or (senvArr and senvArr.Flying == true)
   or root:FindFirstChild("FlyBodyVel") ~= nil or root:FindFirstChild("FlyBodyGyro") ~= nil then
   Fn.stopNativeFlight(root.Parent, hum, root, os.clock())
  end
  Fn.clearFloatMover(hum, root)
  Fn.try("movement", function() hum:MoveTo(root.Position) end)
  State.groundStuckPos = nil
  State.groundStuckSince = 0
  State.groundFloatRecoverUntil = 0
  return true
 end
 local now = os.clock()
 if now < (State.groundFloatRecoverUntil or 0) then return Fn.stepFloatTowards(hum, root, targetPos, stopRadius) end
 if horizDist > 55 or vertDist > 40 then
  State.groundStuckPos = nil
  State.groundStuckSince = 0
  local flyStop = (vertDist > 40) and math.min(stopRadius, 10) or math.max(stopRadius, 24)
  return Fn.stepFloatTowards(hum, root, targetPos, flyStop)
 end
 if preserveWeights then
  Fn.stopMeditation()
  if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget then
   Fn.stopNativeFlight(root.Parent, hum, root, now)
  else
   Fn.setFlightState(false, now)
  end
  Fn.unequipChain()
  Fn.unequipToolsIfHolding({ "Push Up" })
 else
  Fn.stopActiveActions(now, true)
 end
 Fn.clearZonePad()
 Fn.clearFloatMover(hum, root)
 Fn.try("movement", function() hum:MoveTo(targetPos) end)
 if not State.groundStuckPos then
  State.groundStuckPos = root.Position
  State.groundStuckTick = now
  State.groundStuckSince = now
  State.groundStuckDist = horizDist
 elseif (now - State.groundStuckTick) >= 0.65 then
  local progress = (State.groundStuckDist or horizDist) - horizDist
  if progress < 1.5 then
   Fn.try("movement", function() hum.Jump = true end)
   if (now - (State.groundStuckSince or now)) >= 2.0 then
    State.groundStuckSince = now
    State.groundFloatRecoverUntil = now + 1.25
    return Fn.stepFloatTowards(hum, root, targetPos, stopRadius)
   end
  else
   State.groundStuckSince = now
  end
  State.groundStuckPos = root.Position
  State.groundStuckTick = now
  State.groundStuckDist = horizDist
 end
 return false
end
function Fn.getLiveZoneReq(statKey, tier)
 if type(tier) ~= "table" then return 0, nil end
 local req = tonumber(tier.req) or 0
 local reqMQ = tonumber(tier.reqMQ)
 local cds = Fn.getCDS()
 if cds and tier.zoneIdx then
  local tbl = (statKey == "FS") and asTable(cds.FS_Training) or ((statKey == "PP") and asTable(cds.PP_Training) or nil)
  local entry = tbl and asTable(tbl[tier.zoneIdx]) or nil
  if entry and type(entry.Req) == "table" then
   local statField = (statKey == "FS") and "FistStrength" or "PsychicPower"
   if tonumber(entry.Req[statField]) then req = tonumber(entry.Req[statField]) end
   if tonumber(entry.Req.MainQuest) then reqMQ = tonumber(entry.Req.MainQuest) end
  end
 end
 return req, reqMQ
end
function Fn.meetsZoneReqs(tier, statVal, chainTier, statKey)
 if type(tier) ~= "table" then return false, "Unknown zone" end
 statVal = tonumber(statVal) or 0
 local cpd = Fn.getClientData()
 local mqNo = Fn.getEffectiveMainQuestNo(cpd)
 local reqPrimary, reqMQ = tier.req or 0, tier.reqMQ
 if statKey == "FS" or statKey == "PP" then reqPrimary, reqMQ = Fn.getLiveZoneReq(statKey, tier) end
 if reqMQ and mqNo < reqMQ then return false, ("Need MainQuest #%d"):format(reqMQ) end
 if chainTier and chainTier > 0 then reqPrimary = Fn.getBtZoneReq(chainTier, tier.zoneIdx or 1) end
 if statVal < reqPrimary then return false, ("Need %s"):format(Fn.formatNum(reqPrimary)) end
 if tier.reqJP and tier.reqJP > 0 and Fn.getStatValue("JP") < tier.reqJP then
  return false, ("Need %s JF (Fly)"):format(Fn.formatNum(tier.reqJP))
 end
 if statKey == "PP" and tier.key == "PPFlying" and not Fn.isFlightUnlocked() then
  return false, "Need Fly (10K JF & 50 PP)"
 end
 return true, nil
end
-- Section: 09-zone-monsters - zone selection, monster targeting and attacks, equipment clicks
function Fn.btCandKey(chain, idx)
 return ("%d:%d"):format(chain or 0, idx or 0)
end
function Fn.shouldClearRestOnStatSwitch(resting, retreatReason, targetStat, hpRatio)
 if not resting then return false end
 if targetStat == nil then return true end
 local r = tostring(retreatReason or "")
 local isBtReason = (r == "Chained BT Drain" or r == "Lethal Chained BT" or r == "Lethal BT Zone" or r == "Low HP" or r == "Quest Low HP" or string.find(r, "BT", 1, true) ~= nil)
 local hp = tonumber(hpRatio) or 1
 if targetStat == "MS" or targetStat == "JP" then return isBtReason and hp >= 0.35 end
 if targetStat == "FS" or targetStat == "PP" or targetStat == "Monster" or targetStat == "Sphere" then return isBtReason and hp >= 0.40 end
 if targetStat == "BT" then return (not isBtReason) and hp >= 0.45 end
 return false
end
function Fn.shouldFireChainEquipRemote(wasInChar, chainEquipped, activeChainTier, targetTier, now, lastChainTick, lastChainReequipTick, forceManual)
 if not targetTier or targetTier <= 0 then return false end
 if forceManual == true then return true end
 if not wasInChar then return (now - (lastChainReequipTick or 0)) >= 0.35 end
 if chainEquipped and activeChainTier == targetTier and (now - (lastChainTick or 0)) < 3.0 then return false end
 return true
end
function Fn.resolveLiveEquippedChainTier(waterNumRaw, chainTiers)
 local v = tonumber(waterNumRaw)
 if not v then return nil end
 if v <= 1000 then return 0 end
 local tiers = (type(chainTiers) == "table" and #chainTiers > 0) and chainTiers or Const.CHAIN_TIERS
 for _, c in ipairs(tiers) do
  local a = tonumber(c.areaStart)
  if a and a > 0 and math.abs(v - a) <= math.max(1, a * 0.01) then
   return c.tier
  end
 end
 return nil
end
function Fn.shouldHoldForBtWeightReplication(hasBtTool, mqNo, btVal, now, lastRespawnTick)
 if hasBtTool then return false end
 local rTick = tonumber(lastRespawnTick) or 0
 if rTick <= 0 or ((tonumber(now) or 0) - rTick) >= 3.0 then return false end
 return (tonumber(mqNo) or 0) >= 23 and (tonumber(btVal) or 0) >= 25e12
end
function Fn.isBtChainedRetreatLethal(zoneArrivalTick, now, hpRatio, hpDrop1s, recentDangerWarn)
 if recentDangerWarn == true then return true end
 local drop = tonumber(hpDrop1s) or 0
 if drop >= 0.25 then return true end
 local arr = tonumber(zoneArrivalTick) or 0
 if arr <= 0 then return false end
 local dwell = (tonumber(now) or 0) - arr
 local hp = tonumber(hpRatio) or 1
 if dwell < 4.5 and drop >= 0.16 then return true end
 if dwell < 8.0 and hp < 0.25 then return true end
 return false
end
function Fn.shouldPreserveChainDuringMove(preserveChains, inZone, dist, targetChainTier, activeChainTier)
 if preserveChains ~= true then return false end
 local d = tonumber(dist) or math.huge
 if inZone == true and d <= 18 then return true end
 local tCh = tonumber(targetChainTier) or 0
 local aCh = tonumber(activeChainTier) or 0
 return d <= 10 and tCh > 0 and tCh == aCh
end
function Fn.countBtUnsafe()
 local n = 0
 if type(State.btUnsafeMap) == "table" then
  for _ in pairs(State.btUnsafeMap) do n = n + 1 end
 end
 return n
end
function Fn.resetBtFallback()
 State.btUnsafeMap = {}
 State.btRetreatHistory = {}
 State.btFallbackFrom = nil
 State.btCurrentPick = nil
 State.btInZoneTick = 0
 State.adaptivePenalty.BT = 0
end
function Fn.isBtDrainConfirmed(count)
 return (tonumber(count) or 0) >= 2
end
function Fn.getBtRetreatPolicy(chain, severity, fails, req, btVal)
 chain = tonumber(chain) or 0
 fails = math.max(1, tonumber(fails) or 1)
 req = math.max(0, tonumber(req) or 0)
 btVal = math.max(0, tonumber(btVal) or 0)
 local step = math.min(fails - 1, 3)
 local retryBt, cooldown
 if severity == "death" or severity == "lethal" then
  if chain > 0 then
   retryBt = math.max(req * (1.25 + 0.15 * step), btVal * (1.45 + 0.15 * step))
   cooldown = 90 * math.min(fails, 4)
  elseif severity == "death" then
   retryBt = math.max(req * 1.25, btVal * (1.60 + 0.25 * step))
   cooldown = 120 * math.min(fails, 4)
  else
   retryBt = math.max(req * 1.10, btVal * (1.40 + 0.20 * step))
   cooldown = 75 * math.min(fails, 4)
  end
 else
  if chain > 0 then
   -- a single chain drain is transient; return to the best area quickly
   retryBt = math.max(req * (1.03 + 0.04 * step), btVal * (1.12 + 0.06 * step))
   cooldown = 30 * math.min(fails, 3)
  else
   retryBt = math.max(req * 1.05, btVal * (1.25 + 0.15 * step))
   cooldown = 60 * math.min(fails, 4)
  end
 end
 return retryBt, cooldown
end
function Fn.isBtCandidateUnsafe(chain, idx, btVal, now)
 local key = Fn.btCandKey(chain, idx)
 local rec = State.btUnsafeMap and State.btUnsafeMap[key]
 if not rec then return false, nil end
 now = now or os.clock()
 if now >= (rec.untilTick or 0) and (tonumber(btVal) or 0) >= (rec.retryBt or 0) then
  State.btUnsafeMap[key] = nil
  State.adaptivePenalty.BT = Fn.countBtUnsafe()
  return false, nil
 end
 return true, rec
end
function Fn.markBtCandidateUnsafe(pick, btVal, severity, reason)
 if type(pick) ~= "table" or not pick.idx then return false end
 local now = os.clock()
 local chain = pick.chain or 0
 local idx = pick.idx
 local zIdx = (pick.zone and pick.zone.zoneIdx) or idx
 local key = Fn.btCandKey(chain, idx)
 local req = Fn.getBtZoneReq(chain, zIdx)
 btVal = tonumber(btVal) or Fn.getStatValue("BT")
 local prev = State.btUnsafeMap and State.btUnsafeMap[key]
 local fails = (prev and prev.count or 0) + 1
 local retryBt, cooldown = Fn.getBtRetreatPolicy(chain, severity, fails, req, btVal)
 State.btUnsafeMap = State.btUnsafeMap or {}
 State.btUnsafeMap[key] = {
  failBt = btVal,
  retryBt = retryBt,
  untilTick = now + cooldown,
  reason = reason or severity,
  severity = severity,
  count = fails,
 }
 State.adaptivePenalty.BT = Fn.countBtUnsafe()
 State.btInZoneTick = 0
 return true
end
function Fn.recordBtRetreat(btVal, now, isLethal, reason)
 now = now or os.clock()
 local pick = State.btCurrentPick
 if type(pick) ~= "table" or not pick.idx then return false end
 local inZone = (State.zoneArrivalTick > 0) or (State.btInZoneTick > 0 and (now - State.btInZoneTick) <= 6.0)
 if not inZone then return false end
 local chain = pick.chain or 0
 if chain > 0 and isLethal then
  return Fn.markBtCandidateUnsafe(pick, btVal, "lethal", reason)
 elseif chain > 0 then
  State.btRetreatHistory = State.btRetreatHistory or {}
  local key = Fn.btCandKey(chain, pick.idx)
  local hist = State.btRetreatHistory[key]
  if hist and (now - (hist.lastTick or 0)) <= 180.0 then
   hist.count = (hist.count or 1) + 1
   hist.lastTick = now
  else
   hist = { count = 1, lastTick = now }
   State.btRetreatHistory[key] = hist
  end
  if Fn.isBtDrainConfirmed(hist.count) then
   State.btRetreatHistory[key] = nil
   return Fn.markBtCandidateUnsafe(pick, btVal, "drain", reason)
  end
  return false
 end
 local dwell = (State.zoneArrivalTick > 0) and (now - State.zoneArrivalTick) or 0
 if isLethal or dwell < 10.0 then
  return Fn.markBtCandidateUnsafe(pick, btVal, "lethal", reason)
 end
 State.btRetreatHistory = State.btRetreatHistory or {}
 local key = Fn.btCandKey(chain, pick.idx)
 local hist = State.btRetreatHistory[key]
 if hist and (now - (hist.lastTick or 0)) <= 75.0 then
  hist.count = (hist.count or 1) + 1
  hist.lastTick = now
 else
  hist = { count = 1, lastTick = now }
  State.btRetreatHistory[key] = hist
 end
 if hist.count >= 2 then
  State.btRetreatHistory[key] = nil
  return Fn.markBtCandidateUnsafe(pick, btVal, "drain", "Repeated BT Drain")
 end
 return false
end
function Fn.recordBtDeath(now)
 now = now or os.clock()
 if not Cfg.trainEnabled.BT and not Cfg.autoBasicQuests and not Cfg.autoDailyQuests and not Cfg.autoWeeklyQuests then return false end
 local pick = State.btCurrentPick
 if type(pick) ~= "table" or not pick.idx then return false end
 if State.btInZoneTick > 0 and (now - State.btInZoneTick) <= 8.0 then
  return Fn.markBtCandidateUnsafe(pick, Fn.getStatValue("BT"), "death", "Died in BT Zone")
 end
 return false
end
function Fn.resolveStatZone(statKey, overrideSelKey)
 local cfg = Const.STAT_CONFIGS[statKey]
 if not cfg then return statKey, nil, 0, 0, nil end
 local statVal = Fn.getStatValue(statKey)
 local zoneMap = State.discoveredZones[statKey] or {}
 local zoneParts = State.discoveredZoneParts[statKey] or {}
 local zonePads = State.zoneNeedsPad[statKey] or {}
 local selKey = overrideSelKey or Cfg.selectedArea[statKey] or "None"
 if statKey == "MS" or statKey == "JP" then return statKey, nil, 0, 0, nil end
 if selKey == "None" then
  if statKey == "BT" then
   State.btFallbackFrom = nil
   State.btCurrentPick = nil
  end
  if statKey == "FS" and Cfg.autoEquipFistWeights then
   local fw = Fn.getBestFistWeightTier(statVal)
   if fw > 0 then return ("Fist Weights (%s)"):format(Fn.getFistWeightLabel(fw)), nil, 0, 0, nil end
  end
  local basicLabel = (statKey == "BT" and "Basic (Push Up)") or (statKey == "FS" and "Basic (Fist Training)" or "Basic (Meditate)")
  return basicLabel, nil, 0, 0, nil
 end
 if statKey == "FS" and selKey == "FSWeights" then
  local fw = Fn.getBestFistWeightTier(statVal)
  if fw > 0 then return ("Fist Weights (%s)"):format(Fn.getFistWeightLabel(fw)), nil, 0, 0, nil end
  local cdsFw = Fn.getCDS()
  local fw1 = cdsFw and type(cdsFw.FS_Weight) == "table" and asTable(cdsFw.FS_Weight[1]) or nil
  local fw1Req = Fn.getFsWeightReq(1)
  local fw1Mq = (fw1 and type(fw1.Req) == "table" and tonumber(fw1.Req.MainQuest)) or 10
  return "Fist Weights", nil, fw1Req, 0, ("Need %s FS & MQ %d"):format(Fn.formatNum(fw1Req), fw1Mq)
 end
 if statKey == "FS" and (State.adaptivePenalty.FS or 0) > 0 and State.fsPenaltyStat > 0
  and (statVal >= State.fsPenaltyStat * 1.15 or Fn.getStatValue("BT") >= State.fsPenaltyStat * 1.15) then
  State.adaptivePenalty.FS = 0
  State.fsPenaltyStat = 0
 end
 if selKey == "Pinned" then
  local chainTier = 0
  if statKey == "BT" then
   State.btFallbackFrom = nil
   State.btCurrentPick = nil
   if Cfg.autoEquipChain and Fn.findTool("BTWeight") then
    for _, c in ipairs(Fn.getChainTiers()) do
     if statVal >= Fn.getChainAreaStart(c.tier) then
      chainTier = c.tier
      break
     end
    end
   end
  end
  local pinPos = State.customZonePos[statKey]
  if not pinPos then return "Pinned Pos", nil, 0, chainTier, "No pinned position for " .. statKey end
  return "Pinned Pos", pinPos, 0, chainTier, nil
 end
 if statKey == "BT" then
  local now = os.clock()
  local cpd = Fn.getClientData()
  local mqNo = Fn.getEffectiveMainQuestNo(cpd)
  local hasBTWeight = Cfg.autoEquipChain and (Fn.findTool("BTWeight") ~= nil)
  if Cfg.autoEquipChain and Fn.shouldHoldForBtWeightReplication(hasBTWeight, mqNo, statVal, now, State.lastRespawnTick) then
   return "Waiting for BTWeight...", nil, 0, 0, nil
  end
  if next(zoneMap) == nil then
   State.btCurrentPick = nil
   State.btFallbackFrom = nil
   return "Push Up (No BT Area)", nil, 0, 0, nil
  end
  local function fmtBtLabel(zone, ch)
   return (ch and ch > 0) and ("%s [C%d]"):format(zone.name, ch) or zone.name
  end
  local function getBtCandidates(unchainedFactor)
   local cands = {}
   if mqNo < 1 then return cands end
   local maxChain = hasBTWeight and #(Fn.getChainTiers()) or 0
   for idx, z in ipairs(cfg.zones) do
    if zoneMap[idx] then
     for ch = 0, maxChain do
      local zIdx = z.zoneIdx or idx
      local req = Fn.getBtZoneReq(ch, zIdx)
      local eligible
      if ch > 0 then
       eligible = (statVal >= req) and (statVal >= Fn.getChainAreaStart(ch))
      elseif idx == 1 then
       eligible = (statVal >= req)
      else
       eligible = (statVal >= (req * unchainedFactor))
      end
      if eligible then table.insert(cands, { idx = idx, zone = z, chain = ch, req = req, give = Fn.getBtZoneGive(ch, zIdx), }) end
     end
    end
   end
   table.sort(cands, function(a, b)
    if a.give ~= b.give then return a.give > b.give end
    return a.req < b.req end)
   return cands
  end
  local function pickBestSafe(cands, maxGiveExclusive)
   local skippedLabel = nil
   for _, cand in ipairs(cands) do
    if not (maxGiveExclusive and cand.give >= maxGiveExclusive) then
     if Fn.isBtCandidateUnsafe(cand.chain, cand.idx, statVal, now) then
      if not skippedLabel then skippedLabel = fmtBtLabel(cand.zone, cand.chain) end
     else
      return cand, skippedLabel
     end
    end
   end
   return nil, skippedLabel
  end
  local function commitBtPick(pick, skippedLabel)
   if pick then
    local lbl = fmtBtLabel(pick.zone, pick.chain)
    State.btCurrentPick = {
     key = Fn.btCandKey(pick.chain, pick.idx),
     idx = pick.idx,
     zone = pick.zone,
     chain = pick.chain,
     req = pick.req,
     give = pick.give,
     label = lbl,
    }
    State.btFallbackFrom = skippedLabel
    return lbl, zoneMap[pick.idx], pick.req, pick.chain, nil, zoneParts[pick.idx], zonePads[pick.idx] == true
   end
   State.btCurrentPick = nil
   State.btFallbackFrom = skippedLabel
   return (skippedLabel and "Push Up (Safe Fallback)" or "Push Up (Basic)"), nil, 0, 0, nil
  end
  if selKey == "AutoChain" then
   local cands = getBtCandidates(0.80)
   local pick, skippedLabel = pickBestSafe(cands, nil)
   return commitBtPick(pick, skippedLabel)
  end
  for idx, tier in ipairs(cfg.zones) do
   if tier.key == selKey then
    if mqNo < 1 or (idx == 1 and statVal < tier.req) then
     State.btCurrentPick = nil
     State.btFallbackFrom = nil
     return "Push Up (Need Q1 & 100 BT)", nil, tier.req, 0, nil
    end
    local bestChainForZone = 0
    local zIdx = tier.zoneIdx or idx
    if hasBTWeight then
     for _, c in ipairs(Fn.getChainTiers()) do
      if statVal >= Fn.getBtZoneReq(c.tier, zIdx) and statVal >= Fn.getChainAreaStart(c.tier) then
       bestChainForZone = c.tier
       break
      end
     end
    end
    local baseReq = Fn.getBtZoneReq(bestChainForZone, zIdx)
    local curGive = Fn.getBtZoneGive(bestChainForZone, zIdx)
    local fullCands = getBtCandidates(1.0)
    local bestFull = fullCands[1]
    if statVal < baseReq then
     if Cfg.autoNextArea and bestFull then
      local pick, skippedLabel = pickBestSafe(fullCands, nil)
      return commitBtPick(pick, skippedLabel)
     end
     State.btCurrentPick = nil
     State.btFallbackFrom = nil
     return tier.name, nil, baseReq, 0, ("Need %s BT"):format(Fn.formatNum(baseReq))
    end
    if Cfg.autoNextArea and bestFull and bestFull.give > curGive then
     local pick, skippedLabel = pickBestSafe(fullCands, nil)
     return commitBtPick(pick, skippedLabel)
    end
    local manualLabel = fmtBtLabel(tier, bestChainForZone)
    if not Fn.isBtCandidateUnsafe(bestChainForZone, idx, statVal, now) then
     return commitBtPick({ idx = idx, zone = tier, chain = bestChainForZone, req = baseReq, give = curGive }, nil)
    end
    local pick = pickBestSafe(fullCands, curGive)
    return commitBtPick(pick, manualLabel)
   end
  end
  State.btCurrentPick = nil
  State.btFallbackFrom = nil
  return "Push Up (Basic)", nil, 0, 0, nil
 end
 if selKey == "AutoBest" then
  if statKey == "FS" and Cfg.autoEquipFistWeights then
   local fw = Fn.getBestFistWeightTier(statVal)
   if fw > 0 then return ("Fist Weights (%s)"):format(Fn.getFistWeightLabel(fw)), nil, 0, 0, nil end
  end
  local elig = {}
  for idx = #cfg.zones, 1, -1 do
   local z = cfg.zones[idx]
   if (zoneMap[idx] or not z.partName) and Fn.meetsZoneReqs(z, statVal, 0, statKey) then
    table.insert(elig, { idx = idx, tier = z })
   end
  end
  local pen = (statKey == "FS") and (State.adaptivePenalty.FS or 0) or 0
  local chosen = elig[math.min(#elig, 1 + pen)] or elig[#elig]
  local chosenIdx = chosen and chosen.idx or 1
  local chosenTier = chosen and chosen.tier or cfg.zones[1]
  local okReq, reason = Fn.meetsZoneReqs(chosenTier, statVal, 0, statKey)
  local req = Fn.getLiveZoneReq(statKey, chosenTier)
  if not okReq then
   if statKey == "PP" then return "Basic (Meditate)", nil, 0, 0, nil end
   if statKey == "FS" then return "Basic (Fist Training)", nil, 0, 0, nil end
   return chosenTier.name, nil, req, 0, reason
  end
  return chosenTier.name, zoneMap[chosenIdx], req, 0, nil, zoneParts[chosenIdx], zonePads[chosenIdx] == true
 end
 for idx, tier in ipairs(cfg.zones) do
  if tier.key == selKey then
   if statKey == "FS" and (State.adaptivePenalty.FS or 0) > 0 then
    local elig = {}
    for hi = #cfg.zones, 1, -1 do
     local hz = cfg.zones[hi]
     if (zoneMap[hi] or not hz.partName) and Fn.meetsZoneReqs(hz, statVal, 0, "FS") then
      table.insert(elig, { idx = hi, tier = hz })
     end
    end
    local pick = elig[math.min(#elig, 1 + (State.adaptivePenalty.FS or 0))] or elig[#elig]
    if pick then
     return pick.tier.name, zoneMap[pick.idx], Fn.getLiveZoneReq("FS", pick.tier), 0, nil, zoneParts[pick.idx], zonePads[pick.idx] == true
    end
   end
   if Cfg.autoNextArea then
    if statKey == "FS" and Cfg.autoEquipFistWeights and Fn.getBestFistWeightTier(statVal) > 0 then
     Cfg.selectedArea.FS = "FSWeights"
     if Fn.syncAllGuiVisuals then Fn.syncAllGuiVisuals() end
     Fn.saveConfig()
     local fw = Fn.getBestFistWeightTier(statVal)
     return ("Fist Weights (%s)"):format(Fn.getFistWeightLabel(fw)), nil, 0, 0, nil
    end
    local nextIdx, nextTier = nil, nil
    for hi = #cfg.zones, idx + 1, -1 do
     local hz = cfg.zones[hi]
     if (zoneMap[hi] or not hz.partName) and Fn.meetsZoneReqs(hz, statVal, 0, statKey) then
      nextIdx, nextTier = hi, hz
      break
     end
    end
    if nextTier then
     Cfg.selectedArea[statKey] = nextTier.key
     if Fn.syncAllGuiVisuals then Fn.syncAllGuiVisuals() end
     Fn.saveConfig()
     local req = Fn.getLiveZoneReq(statKey, nextTier)
     return nextTier.name, zoneMap[nextIdx], req, 0, nil, zoneParts[nextIdx], zonePads[nextIdx] == true
    end
   end
   local okReq, reason = Fn.meetsZoneReqs(tier, statVal, 0, statKey)
   local req = Fn.getLiveZoneReq(statKey, tier)
   if not okReq then
    if Cfg.autoNextArea then
     for hi = #cfg.zones, 1, -1 do
      local hz = cfg.zones[hi]
      if (zoneMap[hi] or not hz.partName) and Fn.meetsZoneReqs(hz, statVal, 0, statKey) then
       return hz.name, zoneMap[hi], Fn.getLiveZoneReq(statKey, hz), 0, nil, zoneParts[hi], zonePads[hi] == true
      end
     end
     if statKey == "PP" then return "Basic (Meditate)", nil, 0, 0, nil end
     if statKey == "FS" then return "Basic (Fist Training)", nil, 0, 0, nil end
    end
    return tier.name, nil, req, 0, reason
   end
   return tier.name, zoneMap[idx], req, 0, nil, zoneParts[idx], zonePads[idx] == true
  end
 end
 local first = cfg.zones[1]
 return first and first.name or statKey, zoneMap[1], first and first.req or 0, 0, nil, zoneParts[1], zonePads[1] == true
end
function Fn.shouldFallbackEventMonster(isEventOnly, spawnExists)
 return (isEventOnly == true) and (spawnExists == false)
end
function Fn.evaluateMonsterSafety(bt, fs, pp, mqNo, info, attackMode, soulReqMq)
 bt = tonumber(bt) or 0
 fs = tonumber(fs) or 0
 pp = tonumber(pp) or 0
 mqNo = tonumber(mqNo) or 0
 local reqBt = tonumber(info and info.btReq) or 0
 local reqFs = tonumber(info and info.fsReq) or 0
 local reqPp = tonumber(info and info.ppReq) or 0
 local reqSoulMq = tonumber(soulReqMq) or 12
 local name = (info and info.name) or "Monster"
 if bt < reqBt then
  return false, ("%s: Low BT (need %s)"):format(name, Fn.formatNum(reqBt))
 end
 local canFS = fs >= reqFs
 local canPP = (mqNo >= reqSoulMq) and (pp >= reqPp)
 local mode = attackMode or "Auto"
 local hasOffense
 if mode == "EnergySphere" then
  hasOffense = canFS
 elseif mode == "SoulAttack" then
  hasOffense = canPP
 else
  hasOffense = canFS or canPP
 end
 if not hasOffense then
  if mode == "EnergySphere" then
   return false, ("%s: Low FS (need %s)"):format(name, Fn.formatNum(reqFs))
  elseif mode == "SoulAttack" then
   return false, ("%s: Low PP (need MQ%d & %s PP)"):format(name, reqSoulMq, Fn.formatNum(reqPp))
  end
  return false, ("%s: Low FS/PP (need %s FS or MQ%d & %s PP)"):format(name, Fn.formatNum(reqFs), reqSoulMq, Fn.formatNum(reqPp))
 end
 return true, nil
end
function Fn.isMonsterTierSafe(tierId, attackMode)
 local info = Fn.getMonsterSpawnAttrs(tierId)
 local cpd = Fn.getClientData()
 local mqNo = Fn.getEffectiveMainQuestNo(cpd)
 local soulMeta = Fn.getSkillMeta("SoulAttack")
 return Fn.evaluateMonsterSafety(
  Fn.getStatValue("BT"), Fn.getStatValue("FS"), Fn.getStatValue("PP"),
  mqNo, info, attackMode or Cfg.monsterAttackMode, soulMeta.questNo
 )
end
function Fn.pickFastestKillMonsterTier(btVal, fsVal, ppVal, mqNo, attackMode, soulReqMq)
 for _, m in ipairs(Const.MONSTER_LIST) do
  if not m.eventOnly then
   local safe = Fn.evaluateMonsterSafety(btVal, fsVal, ppVal, mqNo, m, attackMode, soulReqMq)
   if safe then return m.id end
  end
 end
 return nil
end
function Fn.resolveMonsterTargetTier(selectedMonster)
 if selectedMonster == "ActiveQuest" then
  local activeMQ = Fn.scanActiveMonsterQuests()
  if not activeMQ then return nil, "No active monster quest", nil end
  if Cfg.monsterReqCheck then
   local safe, reason = Fn.isMonsterTierSafe(activeMQ.tierId, Cfg.monsterAttackMode)
   if not safe then return nil, reason, activeMQ end
  end
  return activeMQ.tierId, nil, activeMQ
 elseif selectedMonster == "AutoBest" or selectedMonster == "All" then
  if Cfg.monsterReqCheck then
   for i = #Const.MONSTER_LIST, 1, -1 do
    local m = Const.MONSTER_LIST[i]
    if not m.eventOnly then
     local tierId = m.id
     local safe = Fn.isMonsterTierSafe(tierId, Cfg.monsterAttackMode)
     if safe then return tierId, nil, nil end
    end
   end
   local _, firstReason = Fn.isMonsterTierSafe(1, Cfg.monsterAttackMode)
   return nil, firstReason or "Stats too low for Bully", nil
  else
   local bt = Fn.getStatValue("BT")
   local fs = Fn.getStatValue("FS")
   local pp = Fn.getStatValue("PP")
   local cpd = Fn.getClientData()
   local mqNo = Fn.getEffectiveMainQuestNo(cpd)
   local soulReqMq = Fn.getSkillMeta("SoulAttack").questNo
   local atkMode = Cfg.monsterAttackMode
   for i = #Const.MONSTER_LIST, 1, -1 do
    local m = Const.MONSTER_LIST[i]
    if not m.eventOnly then
     local tierId = m.id
     local info = Fn.getMonsterSpawnAttrs(tierId)
     local btReady = bt >= (info.btReq * 0.5)
     local fsReady = fs >= (info.fsReq * 0.5)
     local ppReady = (mqNo >= soulReqMq) and (pp >= (info.ppReq * 0.5))
     if btReady then
      if atkMode == "SoulAttack" then
       if ppReady then return tierId, nil, nil end
      elseif atkMode == "EnergySphere" then
       if fsReady then return tierId, nil, nil end
      else
       if ppReady or fsReady then return tierId, nil, nil end
      end
     end
    end
   end
   return 1, nil, nil
  end
 else
  local chosenId, chosenEntry = nil, nil
  local selLow = string.lower(tostring(selectedMonster))
  for _, m in ipairs(Const.MONSTER_LIST) do
   if string.lower(m.name) == selLow or string.lower(m.key) == selLow or tostring(m.id) == selLow then
    chosenId = m.id
    chosenEntry = m
    break
   end
  end
  if not chosenId then return nil, "Unknown monster: " .. tostring(selectedMonster), nil end
  if chosenEntry and chosenEntry.eventOnly == true then
   local msFolder = Svc.Workspace:FindFirstChild("MonsterSpawns")
   local spawnExists = (msFolder ~= nil) and (msFolder:FindFirstChild(tostring(chosenEntry.id)) ~= nil)
   if Fn.shouldFallbackEventMonster(true, spawnExists) then
    return Fn.resolveMonsterTargetTier("AutoBest")
   end
  end
  if Cfg.monsterReqCheck then
   local safe, reason = Fn.isMonsterTierSafe(chosenId, Cfg.monsterAttackMode)
   if not safe then return nil, reason, nil end
  end
  return chosenId, nil, nil
 end
end
function Fn.findAliveMonsterAtCamp(tierId, fromPos)
 local info = Fn.getMonsterSpawnAttrs(tierId)
 local campPos = info.pos
 local monstersFolder = Svc.Workspace:FindFirstChild("Monsters")
 if not monstersFolder or not campPos or typeof(fromPos) ~= "Vector3" then return nil, nil, nil, info end
 local campPositions = {}
 for _, cm in ipairs(Const.MONSTER_LIST) do campPositions[cm.id] = Fn.getMonsterSpawnAttrs(cm.id).pos end
 local bestModel, bestRoot, bestHum, bestDist = nil, nil, nil, math.huge
 for _, m in ipairs(monstersFolder:GetChildren()) do
  if m:IsA("Model") then
   local hum = m:FindFirstChildOfClass("Humanoid")
   local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
   if hum and root and hum.Health > 0 then
    if root.Position.Y > (campPos.Y - 120) and (root.Position - campPos).Magnitude <= 340 then
     local closestCampId, closestCampDist = nil, math.huge
     for _, cm in ipairs(Const.MONSTER_LIST) do
      local cId = cm.id
      local cPos = campPositions[cId]
      if cPos then
       local cd = (root.Position - cPos).Magnitude
       if cd < closestCampDist then closestCampDist, closestCampId = cd, cId end
      end
     end
     if closestCampId == tierId then
      local d = (root.Position - fromPos).Magnitude
      if d < bestDist then bestDist, bestModel, bestRoot, bestHum = d, m, root, hum end
     end
    end
   end
  end
 end
 return bestModel, bestRoot, bestHum, info
end
function Fn.isMonsterOneShotThreat(btVal, monsterInfo)
 local bt = tonumber(btVal) or 0
 local reqBt = tonumber(monsterInfo and monsterInfo.btReq) or 0
 return reqBt > 0 and bt < reqBt
end
function Fn.pickReadySpecialSkill(inv, dist, now, lastGlobalTick, perSkillTicks, skipFrostReap)
 if type(inv) ~= "table" then return nil, nil end
 local d = tonumber(dist)
 local t = tonumber(now) or 0
 if not d or d < 0 then return nil, nil end
 if (t - (tonumber(lastGlobalTick) or -math.huge)) < 0.45 then return nil, nil end
 local cdMap = (type(perSkillTicks) == "table") and perSkillTicks or {}
 local specs = {
  { id = "FrostWraithSkill", aim = "part", range = 195, cd = 1.2 },
  { id = "NutcrackerSkill", aim = "pos", range = 145, cd = 4.2 },
  { id = "MysteryGiftSkill", aim = "part", range = 580, cd = 6.2 },
  { id = "InfernalChainSkill", aim = "part", range = 195, cd = 3.2 },
  { id = "GingerbreadSkill", aim = "none", range = 28, cd = 4.2 },
 }
 for _, sp in ipairs(specs) do
  if not (skipFrostReap == true and sp.id == "FrostWraithSkill") then
   if inv[sp.id] == true and d <= sp.range and (t - (tonumber(cdMap[sp.id]) or -math.huge)) >= sp.cd then
    return sp.id, sp.aim
   end
  end
 end
 return nil, nil
end
function Fn.tryCastSpecialSkillOnMonster(mRoot, tierId)
 if State.destroyed or not Cfg.monsterSpecialSkills or not mRoot or not mRoot.Parent then return nil end
 local char, _, root = Fn.getCharParts()
 if not char or not root then return nil end
 if char:FindFirstChildOfClass("ForceField") then return nil end
 local cpd = Fn.getClientData()
 local inv = type(cpd) == "table" and asTable(cpd.Inventory) or nil
 if not inv then return nil end
 local now = os.clock()
 local dist = (mRoot.Position - root.Position).Magnitude
 local skipFrost = false
 if tierId ~= nil then
  skipFrost = Fn.isMonsterOneShotThreat(Fn.getStatValue("BT"), Fn.getMonsterSpawnAttrs(tierId))
 end
 local skillId, aimType = Fn.pickReadySpecialSkill(inv, dist, now, State.lastSpecialSkillTick, State.specialSkillCooldowns, skipFrost)
 if not skillId then return nil end
 local arg = (aimType == "part") and mRoot or ((aimType == "pos") and mRoot.Position or nil)
 if Fn.fireRemote({ "Skill_Special", skillId, arg }) then
  State.lastSpecialSkillTick = now
  State.specialSkillCooldowns[skillId] = now
  return skillId
 end
 return nil
end
function Fn.executeMonsterAttack(attackMode, mRoot, tierId)
 if not mRoot or not mRoot.Parent then
  Fn.stopSoulAttack()
  return "NoTarget"
 end
 local cpd = Fn.getClientData()
 local mqNo = Fn.getEffectiveMainQuestNo(cpd)
 local ppVal = Fn.getStatValue("PP")
 local fsVal = Fn.getStatValue("FS")
 local info = Fn.getMonsterSpawnAttrs(tierId or 1)
 local method = attackMode
 if method == "Auto" then
  local soulMeta = Fn.getSkillMeta("SoulAttack")
  local sphereMeta = Fn.getSkillMeta("SpherePunch")
  local canSoul = (mqNo >= soulMeta.questNo) and (ppVal >= info.ppReq)
  local canSphere = (mqNo >= sphereMeta.questNo) and (fsVal >= sphereMeta.statReq)
  if canSoul and (not canSphere or (ppVal / math.max(info.ppReq, 1)) >= (fsVal / math.max(info.fsReq, 1))) then
   method = "SoulAttack"
  elseif canSphere then
   method = "EnergySphere"
  else
   method = "Punch"
  end
 end
 if method == "Both" then
  if State.soulLockPart ~= mRoot or (os.clock() - State.soulLockTick) >= 2.0 then
   if State.soulLockPart and State.soulLockPart ~= mRoot then Fn.fireRemote({ "Skill_SoulAttack_End" }) end
   if Fn.fireRemote({ "Skill_SoulAttack_NPC", mRoot }) then
    State.soulLockPart = mRoot
    State.soulLockTick = os.clock()
   else
    State.soulLockTick = os.clock() - 1.5
   end
  end
  if (os.clock() - (State.lastSphereTick or 0)) >= 0 and os.clock() >= (State.nextSphereAt or 0) then
   local nowS = os.clock()
   State.lastSphereTick = nowS
   State.nextSphereAt = nowS + Fn.nextJitteredDelay(0.15, 0.12)
   Fn.fireRemote({ "Skill_SpherePunch", mRoot.Position })
  end
  Fn.tryCastSpecialSkillOnMonster(mRoot, tierId)
  return "FS+PP"
 elseif method == "SoulAttack" then
  if State.soulLockPart ~= mRoot or (os.clock() - State.soulLockTick) >= 2.0 then
   if State.soulLockPart and State.soulLockPart ~= mRoot then Fn.fireRemote({ "Skill_SoulAttack_End" }) end
   if Fn.fireRemote({ "Skill_SoulAttack_NPC", mRoot }) then
    State.soulLockPart = mRoot
    State.soulLockTick = os.clock()
   else
    State.soulLockTick = os.clock() - 1.5
   end
  end
  Fn.tryCastSpecialSkillOnMonster(mRoot, tierId)
 elseif method == "EnergySphere" then
  Fn.stopSoulAttack()
  local nowS = os.clock()
  if nowS >= (State.nextSphereAt or 0) then
   State.lastSphereTick = nowS
   State.nextSphereAt = nowS + Fn.nextJitteredDelay(0.15, 0.12)
   Fn.fireRemote({ "Skill_SpherePunch", mRoot.Position })
  end
  Fn.tryCastSpecialSkillOnMonster(mRoot, tierId)
 elseif method == "Punch" then
  Fn.stopSoulAttack()
  local nowP = os.clock()
  if nowP >= (State.nextPunchAt or 0) then
   State.lastPunchTick = nowP
   State.nextPunchAt = nowP + Fn.nextJitteredDelay(0.15, 0.12)
   Fn.fireRemote({ "Skill_Punch", (math.floor(nowP * 4) % 2 == 0) and "Left" or "Right" })
  end
  Fn.tryCastSpecialSkillOnMonster(mRoot, tierId)
 else
  Fn.stopSoulAttack()
  return "InvalidMode"
 end
 return method
end
function Fn.getItemsSignature()
 local cpd = Fn.getClientData()
 local items = type(cpd) == "table" and asTable(cpd.Items) or nil
 if not items then return "" end
 local keys = {}
 for k, v in pairs(items) do
  if k ~= "Shard" and Fn.isOwnedItem(v) then table.insert(keys, tostring(k)) end
 end
 table.sort(keys)
 local hash = 5381
 for _, k in ipairs(keys) do
  local qty = tonumber(items[k]) or 1
  local token = k .. "=" .. tostring(qty) .. ";"
  for i = 1, #token do hash = (hash * 33 + string.byte(token, i)) % 4294967296 end
 end
 return tostring(#keys) .. ":" .. tostring(hash)
end
function Fn.equipBestEquipment()
 if State.destroyed then return false end
 local ok = Fn.fireRemote({ "InvRequest", "EquipBestEquipment_Request" })
 if ok then State.lastEquipBestTick = os.clock(); State.lastItemsSig = Fn.getItemsSignature() end
 return ok
end
function Fn.clickButtonInstance(btn)
 if not btn or not btn:IsA("GuiButton") then return false end
 if type(getconnections) == "function" then
  for _, sigName in ipairs({ "Activated", "MouseButton1Click" }) do
   local ok, conns = Fn.try("zones", function() return getconnections(btn[sigName]) end)
   if ok and type(conns) == "table" and #conns > 0 then
    local firedAny = false
    for _, c in ipairs(conns) do
     if c.Enabled ~= false then
      if type(c.Function) == "function" then
       local fn = c.Function
       task.spawn(fn)
       firedAny = true
      else
       task.spawn(function() Fn.try("zones", function() c:Fire() end) end)
       firedAny = true
      end
     end
    end
    if firedAny then return true end
   end
  end
 end
 if type(firesignal) == "function" then
  task.spawn(function()
   if not pcall(firesignal, btn.Activated) then
    pcall(firesignal, btn.MouseButton1Click)
   end
  end)
  return true
 end
 return false
end
function Fn.getRangedSphereConfig(targetMode)
 if targetMode == "T9T10" then
  return { mode = "T9T10", tierA = 9, tierB = 10, singleTier = nil, maxHover = 150, pairLabel = "T9/T10", minFsWarn = 2e26, minFsLabel = "200Sp" }
 elseif targetMode == "T9" then
  return { mode = "T9", tierA = 9, tierB = 10, singleTier = 9, maxHover = 138, pairLabel = "T9/T10", minFsWarn = 7e21, minFsLabel = "7Sx" }
 elseif targetMode == "T10" then
  return { mode = "T10", tierA = 9, tierB = 10, singleTier = 10, maxHover = 150, pairLabel = "T9/T10", minFsWarn = 2e26, minFsLabel = "200Sp" }
 elseif targetMode == "T7" then
  return { mode = "T7", tierA = 7, tierB = 8, singleTier = 7, maxHover = 150, pairLabel = "T7/T8", minFsWarn = 1e21, minFsLabel = "1Sx" }
 elseif targetMode == "T8" then
  return { mode = "T8", tierA = 7, tierB = 8, singleTier = 8, maxHover = 150, pairLabel = "T7/T8", minFsWarn = 1e21, minFsLabel = "1Sx" }
 end
 return { mode = "Both", tierA = 7, tierB = 8, singleTier = nil, maxHover = 150, pairLabel = "T7/T8", minFsWarn = 1e21, minFsLabel = "1Sx" }
end
function Fn.getRangedSpherePerch(posA, posB, targetMode, hoverHeight)
 local spCfg = Fn.getRangedSphereConfig(targetMode)
 local h = math.clamp(tonumber(hoverHeight) or 90, 60, spCfg.maxHover)
 local base
 if spCfg.singleTier == spCfg.tierA then
  base = posA or posB
 elseif spCfg.singleTier == spCfg.tierB then
  base = posB or posA
 else
  if posA and posB then
   base = Vector3.new((posA.X + posB.X) * 0.5, math.max(posA.Y, posB.Y), (posA.Z + posB.Z) * 0.5)
  else
   base = posA or posB
  end
 end
 if not base then return nil end
 return Vector3.new(base.X, base.Y + h, base.Z)
end
function Fn.pickRangedSphereTarget(targetMode, lastTier, rootA, rootB)
 local spCfg = Fn.getRangedSphereConfig(targetMode)
 if spCfg.singleTier == spCfg.tierA then return rootA and spCfg.tierA or nil, rootA end
 if spCfg.singleTier == spCfg.tierB then return rootB and spCfg.tierB or nil, rootB end
 if rootA and rootB then
  if lastTier == spCfg.tierA then return spCfg.tierB, rootB end
  return spCfg.tierA, rootA
 elseif rootA then
  return spCfg.tierA, rootA
 elseif rootB then
  return spCfg.tierB, rootB
 end
 return nil, nil
end
function Fn.stepRangedSphereFarm(now, char, hum, root, fsVal, msVal, jpVal, hpPct)
 local spCfg = Fn.getRangedSphereConfig(Cfg.rangedSphereTarget)
 local infoA = Fn.getMonsterSpawnAttrs(spCfg.tierA)
 local infoB = Fn.getMonsterSpawnAttrs(spCfg.tierB)
 local hoverH = math.clamp(tonumber(Cfg.rangedSphereStandoff) or 90, 60, spCfg.maxHover)
 local perchPos = Fn.getRangedSpherePerch(infoA.pos, infoB.pos, spCfg.mode, hoverH)
 State.rangedSphereAnchorPos = perchPos
 if not perchPos then
  Fn.setStatus(("Status: Ranged sphere missing %s camp | HP: %d%%"):format(spCfg.pairLabel, hpPct))
  return
 end
 local arrived
 if Fn.isFlightUnlocked() then
  if State.nativeTravelActive then
   State.nativeTravelActive = false
   Fn.releaseGameFlightDrive()
  end
  local stopR = State.rangedSphereAtPerch and 12 or 6
  arrived = Fn.stepNativeFlightTowards(char, hum, root, perchPos, stopR, now)
  State.rangedSphereAtPerch = arrived
 else
  State.rangedSphereAtPerch = false
  arrived = Fn.stepFloatTowards(hum, root, perchPos, 6, nil, true)
 end
 local wantSide = Cfg.rangedSphereSideTrain == true
 local wantFsW = wantSide and (Cfg.autoEquipFistWeights ~= false) and (Fn.getBestFistWeightTier(fsVal) > 0) and (Fn.findTool("Fist Training2") ~= nil)
 local sideTags = {}
 if wantFsW then table.insert(sideTags, "FSW") end
 if wantSide then table.insert(sideTags, "MS"); table.insert(sideTags, "JP") end
 local sideSuffix = (#sideTags > 0) and (" [+" .. table.concat(sideTags, "+") .. "]") or ""
 Fn.stopSoulAttack()
 if wantSide then
  Fn.runStationaryTraining({
   allowFS = wantFsW, fsWeightsOnly = true, allowPP = false,
   keepFlight = true, keepMover = true, forceMS = true, forceJP = true,
  }, now, char, hum, root, msVal, jpVal, fsVal)
 elseif State.activeFistWeight > 0 then
  Fn.unequipFistWeights()
 end
 local cpd = Fn.getClientData()
 local mqNo = Fn.getEffectiveMainQuestNo(cpd)
 local sphereMeta = Fn.getSkillMeta("SpherePunch")
 local canSphere = (mqNo >= sphereMeta.questNo) and (fsVal >= sphereMeta.statReq)
 local fsWarn = (fsVal < spCfg.minFsWarn) and (" [FS<" .. spCfg.minFsLabel .. "]") or ""
 local rootA, rootB = nil, nil
 if spCfg.singleTier ~= spCfg.tierB then
  local _, rA = Fn.findAliveMonsterAtCamp(spCfg.tierA, perchPos)
  rootA = rA
 end
 if spCfg.singleTier ~= spCfg.tierA then
  local _, rB = Fn.findAliveMonsterAtCamp(spCfg.tierB, perchPos)
  rootB = rB
 end
 local pickTier, pickRoot = Fn.pickRangedSphereTarget(spCfg.mode, State.rangedSphereLastTier, rootA, rootB)
 if not arrived then
  Fn.setStatus(("Status: %s -> Sphere perch (%dm)%s%s | HP: %d%%"):format(Fn.isFlightUnlocked() and "Flying" or "Floating", hoverH, sideSuffix, fsWarn, hpPct))
  return
 end
 if not canSphere then
  Fn.setStatus(("Status: Sphere locked (MQ%d/%s FS)%s | HP: %d%%"):format(sphereMeta.questNo, Fn.formatNum(sphereMeta.statReq), sideSuffix, hpPct))
  return
 end
 if pickTier and pickRoot and pickRoot.Parent then
  local mObj = Fn.getMonsterById(pickTier)
  local tName = ("T%d %s"):format(pickTier, mObj and mObj.name or "Monster")
  local dist = math.floor((root.Position - pickRoot.Position).Magnitude + 0.5)
  if now >= (State.nextSphereAt or 0) then
   State.lastSphereTick = now
   State.nextSphereAt = now + Fn.nextJitteredDelay(0.28, 0.12)
   State.rangedSphereLastTier = pickTier
   if Fn.fireRemote({ "Skill_SpherePunch", pickRoot.Position }) then
    State.rangedSphereShots = (State.rangedSphereShots or 0) + 1
   end
  end
  Fn.tryCastSpecialSkillOnMonster(pickRoot, pickTier)
  Fn.setStatus(("Status: Sphere %s (%dm)%s%s | HP: %d%%"):format(tName, dist, sideSuffix, fsWarn, hpPct))
 else
  Fn.setStatus(("Status: Waiting %s spawn (%dm)%s%s | HP: %d%%"):format(spCfg.pairLabel, hoverH, sideSuffix, fsWarn, hpPct))
 end
end
-- Section: 10-quests-and-shards - main quest turn-in, daily/weekly/collection rewards, shard crafting
function Fn.isMainQuestTurnInReady()
 local cpd = Fn.getClientData()
 local qList = Fn.getQuestInfoList()
 local mqNo, allComplete, rawNo, done = Fn.resolveMainQuestState(cpd, qList)
 if allComplete then return false end
 if rawNo == nil and not done then return false end
 return mqNo == 0 or done
end
function Fn.tryClaimMainQuestRemote(now)
 now = now or os.clock()
 if not Fn.isMainQuestTurnInReady() then
  State.mainQuestRemoteAttempts = 0
  State.mainQuestRemoteSnapNo = nil
  return false
 end
 if State.mainQuestTurnInActive or now < (State.mainQuestTurnInCooldownUntil or 0) then
  return false
 end
 local cpd = Fn.getClientData()
 local mqNo = Fn.getEffectiveMainQuestNo(cpd)
 if State.mainQuestRemoteSnapNo ~= mqNo then
  State.mainQuestRemoteSnapNo = mqNo
  State.mainQuestRemoteAttempts = 0
 end
 if Cfg.legitMainQuestClaim ~= true then
  if (now - (State.lastMainQuestRemoteTick or 0)) < 2.5 then return false end
  if (State.mainQuestRemoteAttempts or 0) < 3 then
   State.lastMainQuestRemoteTick = now
   State.mainQuestRemoteAttempts = (State.mainQuestRemoteAttempts or 0) + 1
   Fn.fireRemote({ "QuestTalkStart" })
   task.delay(0.15, function()
    if not State.destroyed then Fn.fireRemote({ "QuestTalkEnd", "Sath" }) end
   end)
   task.delay(0.65, function()
    if State.destroyed then return end
    Fn.try("quests", function()
     local sg = Fn.getScreenGui()
     local qMsg = sg and sg:FindFirstChild("QuestMsgFrame")
     local cam = Svc.Workspace.CurrentCamera
     if (not qMsg or not qMsg.Visible) and cam and cam.CameraType == Enum.CameraType.Scriptable then
      cam.CameraType = Enum.CameraType.Custom
     end end)
   end)
   return true
  end
 end
 Fn.cancelGoTo()
 Fn.unequipToolsIfHolding({ "Push Up", "Fist Training", "Fist Training2", "Meditate", "BTWeight" })
 Fn.unequipChain(true)
 Fn.unequipFistWeights(true)
 Fn.stopMeditation(true)
 Fn.stopSoulAttack(true)
 Fn.clearZonePad()
 State.mainQuestTurnInActive = true
 State.mainQuestTurnInStart = now
 State.mainQuestArrivedTick = 0
 State.mainQuestDialogOpened = false
 State.mainQuestDialogClosedTick = 0
 State.mainQuestTalkClickedTick = 0
 State.mainQuestTurnInSnapNo = mqNo
 State.lastMainQuestRemoteTick = now
 State.mainQuestRemoteSnapNo = mqNo
 State.mainQuestRemoteAttempts = math.max(1, State.mainQuestRemoteAttempts or 0)
 return true
end
function Fn.stepMainQuestTurnIn(hum, root, now)
 if not State.mainQuestTurnInActive then return false end
 Fn.unequipToolsIfHolding({ "Push Up", "Fist Training", "Fist Training2", "Meditate", "BTWeight" })
 Fn.stopMeditation()
 Fn.unequipChain()
 Fn.stopSoulAttack()
 if not Fn.isFlightUnlocked() then Fn.setFlightState(false, now) end
 local sg = Fn.getScreenGui()
 local qMsg = sg and sg:FindFirstChild("QuestMsgFrame")
 local qTalk = sg and sg:FindFirstChild("QuestTalkBtn")
 local dialogVisible = (qMsg and qMsg.Visible) == true
 local cpd = Fn.getClientData()
 local mq = mainQuestOf(cpd)
 local mqNo = tonumber(mq and mq.No)
 local advanced = (State.mainQuestTurnInSnapNo ~= nil and mqNo ~= nil and mqNo ~= State.mainQuestTurnInSnapNo)
 if advanced or (not Fn.isMainQuestTurnInReady() and not dialogVisible) then
  State.mainQuestTurnInActive = false
  State.mainQuestArrivedTick = 0
  State.mainQuestDialogOpened = false
  State.mainQuestDialogClosedTick = 0
  State.mainQuestTalkClickedTick = 0
  State.mainQuestTurnInSnapNo = nil
  State.mainQuestRemoteAttempts = 0
  State.mainQuestTurnInCooldownUntil = now + 1.5
  Fn.clearFloatMover(hum, root)
  Fn.try("quests", function()
   if Svc.Workspace.CurrentCamera and Svc.Workspace.CurrentCamera.CameraType == Enum.CameraType.Scriptable then
    Svc.Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
   end end)
  return false
 end
 if dialogVisible then
  State.mainQuestTalkClickedTick = 0
  State.mainQuestDialogOpened = true
  State.mainQuestDialogClosedTick = 0
 elseif State.mainQuestDialogOpened then
  if (State.mainQuestDialogClosedTick or 0) == 0 then
   State.mainQuestDialogClosedTick = now
  end
  if (now - State.mainQuestDialogClosedTick) < 3.0 then
   Fn.clearFloatMover(hum, root)
   if State.flightActive or State.fsWeightFlightActive or State.nativeTravelActive or State.flightSteerTarget or (root and root:FindFirstChild("FlyBodyVel") ~= nil) then
    Fn.stopNativeFlight(root and root.Parent or (LocalPlayer and LocalPlayer.Character), hum, root, now)
   elseif Fn.isFlightUnlocked() then
    Fn.setFlightState(false, now)
   end
   Fn.setStatus("Status: Finalizing Main Quest (Sath)")
   return true
  end
  State.mainQuestDialogOpened = false
  State.mainQuestDialogClosedTick = 0
 elseif (State.mainQuestTalkClickedTick or 0) > 0 then
  if (now - State.mainQuestTalkClickedTick) < 2.2 then
   Fn.clearFloatMover(hum, root)
   if State.flightActive or State.fsWeightFlightActive or State.nativeTravelActive or State.flightSteerTarget or (root and root:FindFirstChild("FlyBodyVel") ~= nil) then
    Fn.stopNativeFlight(root and root.Parent or (LocalPlayer and LocalPlayer.Character), hum, root, now)
   elseif Fn.isFlightUnlocked() then
    Fn.setFlightState(false, now)
   end
   Fn.setStatus("Status: Opening Sath Dialog...")
   return true
  end
  State.mainQuestTalkClickedTick = 0
 end
 local travelTimedOut = (now - (State.mainQuestTurnInStart or 0)) > 45.0
 local dialogTimedOut = (State.mainQuestArrivedTick or 0) > 0 and (now - State.mainQuestArrivedTick) > 25.0
 if travelTimedOut or dialogTimedOut then
  State.mainQuestTurnInActive = false
  State.mainQuestArrivedTick = 0
  State.mainQuestDialogOpened = false
  State.mainQuestDialogClosedTick = 0
  State.mainQuestTalkClickedTick = 0
  State.mainQuestTurnInSnapNo = nil
  State.mainQuestRemoteAttempts = 0
  State.mainQuestTurnInCooldownUntil = now + 10.0
  Fn.clearFloatMover(hum, root)
  Fn.try("quests", function()
   if Svc.Workspace.CurrentCamera and Svc.Workspace.CurrentCamera.CameraType == Enum.CameraType.Scriptable then
    Svc.Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
   end end)
  return false
 end
 local sathPart = Svc.ReplicatedStorage:FindFirstChild("SathPart")
 local sathPos = (sathPart and sathPart:IsA("BasePart") and sathPart.Position) or State.discoveredSpecials.Sathopian
 if not sathPos then Fn.scanAllLocations(); sathPos = State.discoveredSpecials.Sathopian or Vector3.new(498, 249, 897) end
 local arrived = Fn.stepFloatTowards(hum, root, sathPos, 10)
 if not arrived then
  Fn.setStatus(("Status: %s -> Sath (Quest)"):format(Fn.isFlightUnlocked() and "Flying" or "Floating"))
  return true
 end
 Fn.clearFloatMover(hum, root)
 if State.flightActive or State.fsWeightFlightActive or State.nativeTravelActive or State.flightSteerTarget or (root and root:FindFirstChild("FlyBodyVel") ~= nil) then
  Fn.stopNativeFlight(root and root.Parent or (LocalPlayer and LocalPlayer.Character), hum, root, now)
 elseif Fn.isFlightUnlocked() then
  Fn.setFlightState(false, now)
 end
 if (State.mainQuestArrivedTick or 0) == 0 then State.mainQuestArrivedTick = now end
 if (now - (State.lastQuestDialogClickTick or 0)) >= 0.22 then
  State.lastQuestDialogClickTick = now
  local npcVal = qTalk and qTalk:FindFirstChild("Npc")
  if dialogVisible then
   local msgBtn = qMsg:FindFirstChild("Btn")
   local clicked = msgBtn and Fn.clickButtonInstance(msgBtn) or false
   if not clicked then
    for _, d in ipairs(qMsg:GetDescendants()) do
     if d:IsA("TextButton") and d.Visible then
      clicked = Fn.clickButtonInstance(d)
      if clicked then break end
     end
    end
   end
  elseif qTalk and qTalk.Visible and (not npcVal or npcVal.Value == "" or npcVal.Value == "Sath") then
   State.mainQuestTalkClickedTick = now
   Fn.clickButtonInstance(qTalk)
  else
   Fn.try("quests", function() hum:MoveTo(sathPos) end)
   if (root.Position - sathPos).Magnitude < 22 and (now - State.mainQuestArrivedTick) >= 2.0
    and (now - (State.lastMainQuestRemoteTick or 0)) >= 3.0 then
    State.lastMainQuestRemoteTick = now
    Fn.fireRemote({ "QuestTalkStart" })
    task.delay(0.15, function()
     if not State.destroyed and State.mainQuestTurnInActive then
      Fn.fireRemote({ "QuestTalkEnd", "Sath" })
     end
    end)
   end
  end
 end
 Fn.setStatus("Status: Claiming Main Quest (Sath)")
 return true
end
function Fn.claimEnabledRewardsInternal()
 local cpd = Fn.getClientData()
 local cds = Fn.getCDS()
 if type(cpd) ~= "table" then return 0 end
 local qData = asTable(cpd.QuestData) or {}
 local now = os.clock()
 local claimedCount = 0
 local CLAIM_BUDGET = 12
 local specialTalkUsed = false
 local function canClaimKey(k, cdSecs)
  if claimedCount >= CLAIM_BUDGET then return false end
  local untilTick = State.claimCooldowns[k] or 0
  return now >= untilTick
 end
 local function markClaimKey(k, cdSecs)
  State.claimCooldowns[k] = os.clock() + (cdSecs or 6.0)
 end
 if cds and type(cds.DailyandWeekliQuest_INFO) == "table" then
  local sg = Fn.getScreenGui()
  for _, spec in ipairs({
   { flag = "Daily", key = "DailyQuest", frame = "DailyQuestFrame", code = "DLQ" },
   { flag = "Weekly", key = "WeeklyQuest", frame = "WeeklyQuestFrame", code = "WLQ" },
  }) do
   if Cfg.claimFlags[spec.flag] and type(qData[spec.key]) == "table" then
    local qf = sg and sg:FindFirstChild(spec.frame)
    for _, catTbl in pairs(cds.DailyandWeekliQuest_INFO) do
     if type(catTbl) == "table" and type(catTbl[spec.key]) == "table" then
      for qKey, qInfo in pairs(catTbl[spec.key]) do
       local st = qData[spec.key][qKey]
       local reqVal = type(qInfo) == "table" and tonumber(qInfo.req or qInfo.Req)
       local cKey = spec.code .. ":" .. tostring(qKey)
       if type(st) == "table" and st.Claim ~= true and tonumber(st.Progress) and reqVal and tonumber(st.Progress) >= reqVal and canClaimKey(cKey, 6.0) then
        local claimOk = Fn.fireRemote({ spec.code, qKey, "Claim" })
        if claimOk then markClaimKey(cKey, 6.0); claimedCount = claimedCount + 1 end
        Fn.try("quests", function()
         local mf = qf and qInfo.layoutIndex and qf:FindFirstChild("MaxFrame" .. tostring(qInfo.layoutIndex))
         local cb = mf and mf:FindFirstChild("ClaimBtn")
         if cb and cb:IsA("TextButton") then
          cb.Text = "Done"
          cb.BackgroundColor3 = Color3.fromRGB(255, 252, 144)
         end end)
       end
      end
     end
    end
   end
  end
 end
 if Cfg.claimFlags.Collection and type(cpd.Items) == "table" then
  local itemIdx = (type(cpd.UnlocksLog) == "table" and type(cpd.UnlocksLog.ItemIndex) == "table") and cpd.UnlocksLog.ItemIndex or {}
  local itemCfg = Fn.getItemConfig()
  local cfgItems = (type(itemCfg) == "table" and asTable(itemCfg.Items)) or {}
  local claimedKeys = {}
  for itemKey, rawOwned in pairs(cpd.Items) do
   if itemKey ~= "Shard" and Fn.isOwnedItem(rawOwned) then
    local meta = cfgItems[itemKey]
    if type(meta) == "table" and not meta.NotCollectable then
     if meta.Type == "Wing" and meta.ItemGroup and cfgItems[meta.ItemGroup] then
      local grp = meta.ItemGroup
      if not itemIdx[grp] and not claimedKeys[grp] and canClaimKey("COL:" .. tostring(grp), 6.0) then
       local claimOk
       if Fn.isOwnedItem(cpd.Items[grp]) then
        claimOk = Fn.fireRemote({ "Claim_Collection_Reward", grp })
       else
        claimOk = Fn.fireRemote({ "Claim_Collection_Reward", grp, itemKey })
       end
       claimedKeys[grp] = true
       if claimOk then markClaimKey("COL:" .. tostring(grp), 6.0); claimedCount = claimedCount + 1 end
      end
     elseif not itemIdx[itemKey] and not claimedKeys[itemKey] and canClaimKey("COL:" .. tostring(itemKey), 6.0) then
      local claimOk = Fn.fireRemote({ "Claim_Collection_Reward", itemKey })
      claimedKeys[itemKey] = true
      if claimOk then markClaimKey("COL:" .. tostring(itemKey), 6.0); claimedCount = claimedCount + 1 end
     end
    end
   end
  end
 end
 if Cfg.claimFlags.Hunt and type(cpd.Items) == "table" then
  local setLog = (type(cpd.UnlocksLog) == "table" and type(cpd.UnlocksLog.SetItemLog) == "table") and cpd.UnlocksLog.SetItemLog or {}
  local function tryClaimSetTable(setTable)
   if type(setTable) ~= "table" then return end
   for setId, setInfo in pairs(setTable) do
    local sidStr = tostring(setId)
    local sidNum = tonumber(setId) or setId
    if not setLog[sidStr] and not setLog[sidNum] and type(setInfo) == "table" and type(setInfo.SetItems) == "table" and #setInfo.SetItems > 0 then
     local allOwned = true
     for _, reqItem in ipairs(setInfo.SetItems) do
      if not Fn.isOwnedItem(cpd.Items[reqItem]) then
       allOwned = false
       break
      end
     end
     if allOwned and canClaimKey("HUNT:" .. sidStr, 6.0) then
      if Fn.fireRemote({ "Claim_SetItem_Reward", sidNum }) then markClaimKey("HUNT:" .. sidStr, 6.0); claimedCount = claimedCount + 1 end
     end
    end
   end
  end
  if cds and type(cds.Set_INFO) == "table" then tryClaimSetTable(cds.Set_INFO) end
  local eventHub = Fn.getEventHub()
  if eventHub and type(eventHub.Sets) == "table" then tryClaimSetTable(eventHub.Sets) end
 end
 if Cfg.claimFlags.Main and not State.mainQuestTurnInActive and Fn.isMainQuestTurnInReady() then
  if Fn.tryClaimMainQuestRemote(now) then claimedCount = claimedCount + 1 end
 end
 if Cfg.claimFlags.Special and type(qData.SpecialQuest) == "table" then
  local sqCfg = Fn.getSpecialQuestCfg()
  local mods = Svc.ReplicatedStorage:FindFirstChild("Modules")
  local sNpcFolder = mods and mods:FindFirstChild("SpecialNpc")
  local sRem = sNpcFolder and sNpcFolder:FindFirstChild("SpecialNpcRemote")
  local snCfgMod = sNpcFolder and sNpcFolder:FindFirstChild("SpecialNpcConfig")
  local okSn, snCfg = false, nil
  if snCfgMod then okSn, snCfg = pcall(require, snCfgMod) end
  if sqCfg and type(sqCfg.Quests) == "table" and sRem and sRem:IsA("RemoteEvent") then
   local npcByQuest = { FrostWraithQuest = "FrostWraith", Xmas2026Step3Quest = "KrampusKing" }
   if okSn and type(snCfg) == "table" and type(snCfg.Npcs) == "table" then
    for npcKey, npcDef in pairs(snCfg.Npcs) do
     if type(npcDef) == "table" and npcDef.Kind == "Quest" and npcDef.Quest then npcByQuest[npcDef.Quest] = npcKey end
    end
   end
   local function fireSpecialTalk(tag, npcKey, cdSecs)
    specialTalkUsed = true
    local talkOk = Fn.try("quests", function() sRem:FireServer({ "Talk", npcKey }) end)
    if talkOk then markClaimKey(tag, cdSecs); claimedCount = claimedCount + 1 end
    task.delay(0.2, function()
     if not State.destroyed then Fn.try("quests", function() sRem:FireServer({ "TalkEnd", npcKey }) end) end end)
    task.delay(0.8, function()
     if State.destroyed then return end
     Fn.try("quests", function()
      local sg = Fn.getScreenGui()
      local qMsg = sg and sg:FindFirstChild("QuestMsgFrame")
      local cam = Svc.Workspace.CurrentCamera
      if (not qMsg or not qMsg.Visible) and cam and cam.CameraType == Enum.CameraType.Scriptable then
       cam.CameraType = Enum.CameraType.Custom
      end end) end)
   end
   local statMap = Fn.getQuestStatMap()
   for qKey, qDef in pairs(sqCfg.Quests) do
    local st = qData.SpecialQuest[qKey]
    local npcKey = npcByQuest[qKey]
    if type(st) == "table" and npcKey and not st.Done then
     local qNo = tonumber(st.No) or 0
     if qNo == 0 then
      local tag = "SQ_START:" .. tostring(qKey)
      if not specialTalkUsed and canClaimKey(tag, 15.0) then fireSpecialTalk(tag, npcKey, 15.0) end
     elseif qNo >= 1 and type(qDef) == "table" and type(qDef.Goals) == "table" and #qDef.Goals > 0 then
      local allReady = true
      local counts = asTable(st.Count) or {}
      local defeats = asTable(st.Defeats) or {}
      for _, g in ipairs(qDef.Goals) do
       local targetAmt = type(g) == "table" and tonumber(g.Amount)
       if not targetAmt then allReady = false; break end
       local cur = nil
       if g.Type == "Stat" then
        local sk = statMap[g.Stat]
        cur = tonumber(counts[g.Stat]) or (sk and Fn.getStatValue(sk) or nil)
       elseif g.Type == "Kills" then
        cur = tonumber(counts[g.Stat] or counts.Kills or counts[g.Key]) or 0
       elseif g.Type == "Monster" then
        cur = tonumber(defeats[g.Monster] or defeats[g.Name] or counts[g.Monster] or counts[g.Name]) or 0
       end
       if cur == nil or cur < targetAmt then allReady = false; break end
      end
      local tag = "SQ_CLAIM:" .. tostring(qKey)
      if allReady and not specialTalkUsed and canClaimKey(tag, 6.0) then fireSpecialTalk(tag, npcKey, 6.0) end
     end
    end
   end
  end
 end
 return claimedCount
end
function Fn.claimEnabledRewards()
 if State.destroyed or State.claimBusy then return 0 end
 State.claimBusy = true
 local ok, result = pcall(Fn.claimEnabledRewardsInternal)
 State.claimBusy = false
 if not ok then
  warn("[SPTS] Claim pass failed:", result)
  return 0
 end
 return tonumber(result) or 0
end
function Fn.refreshLiveShardPacks()
 local packs = {}
 local cds = Fn.getCDS()
 for _, p in ipairs(Const.SHARD_PACK_TIERS) do
  local livePrice = cds and type(cds.RollRNGPrice) == "table" and tonumber(cds.RollRNGPrice[p.index]) or nil
  local price = (livePrice and livePrice > 0) and livePrice or p.cost
  local nameEntry = cds and type(cds.Lootbox_Name) == "table" and asTable(cds.Lootbox_Name[p.index]) or nil
  local name = (nameEntry and type(nameEntry.Name) == "string" and nameEntry.Name ~= "" and nameEntry.Name) or p.name
  packs[p.index] = { key = p.key, index = p.index, craftId = tostring(p.index), name = name, cost = price, packType = p.packType or "", }
 end
 local sg = Fn.getScreenGui()
 local cf = sg and sg:FindFirstChild("CraftFrame")
 if cf then
  for _, desc in ipairs(cf:GetDescendants()) do
   if (desc:IsA("ImageButton") or desc:IsA("Frame")) and desc:FindFirstChild("Craft_x1_Btn") then
    local idxNum = tonumber(desc.Name)
    if idxNum and packs[idxNum] then
     packs[idxNum].craftId = desc.Name
     local tAttr = desc:GetAttribute("Type")
     if type(tAttr) == "string" then packs[idxNum].packType = tAttr end
     local infoLbl = desc:FindFirstChild("Info_txt")
     if infoLbl and infoLbl:IsA("TextLabel") and infoLbl.Text ~= "" then packs[idxNum].name = infoLbl.Text end
    end
   end
  end
 end
 State.liveShardPacks = packs
 State.lastShardScanTick = os.clock()
 return packs
end
Fn.refreshLiveShardPacks()
function Fn.getShardPackByKey(key)
 for _, pack in ipairs(State.liveShardPacks) do
  if pack.key == key then return pack end
 end
 return State.liveShardPacks[1] or Const.SHARD_PACK_TIERS[1]
end
function Fn.getShardBatchByKey(key)
 for _, b in ipairs(Const.SHARD_BATCHES) do
  if b.key == key then return b end
 end
 return Const.SHARD_BATCHES[1]
end
function Fn.getOwnedItemQty(itemsMap, unlocksIndex, itemKey)
 if type(itemKey) ~= "string" or itemKey == "" then return 0, false end
 local items = type(itemsMap) == "table" and itemsMap or {}
 local raw = items[itemKey]
 if type(raw) == "number" then
  return math.max(0, raw), false
 elseif type(raw) == "table" then
  local cnt = tonumber(raw.Amount or raw.Count or raw.Qty)
  return (cnt and cnt > 0) and cnt or 1, false
 elseif raw == true then
  return 1, true
 end
 local idx = type(unlocksIndex) == "table" and unlocksIndex or {}
 if idx[itemKey] == true then return 1, true end
 return 0, false
end
function Fn.evaluateCraftTarget(targetKey, itemsMap, unlocksIndex, baselineQty)
 if type(targetKey) ~= "string" or targetKey == "" then return false, 0, "Continuous" end
 local curQty, isBoolOnly = Fn.getOwnedItemQty(itemsMap, unlocksIndex, targetKey)
 local base = tonumber(baselineQty) or 0
 if base <= 0 then
  if curQty >= 1 then return true, curQty, "Achieved" end
  return false, curQty, "Hunting"
 end
 if isBoolOnly and curQty >= 1 then return true, curQty, "Already owned" end
 if curQty > base then return true, curQty, "Achieved (+1)" end
 return false, curQty, "Hunting (+1)"
end
function Fn.getCraftTargetDisplayName(itemKey)
 if type(itemKey) ~= "string" or itemKey == "" then return "Continuous" end
 local ic = Fn.getItemConfig()
 local meta = ic and type(ic.Items) == "table" and asTable(ic.Items[itemKey]) or nil
 if meta and type(meta.Name) == "string" and meta.Name ~= "" then return meta.Name end
 return itemKey
end
function Fn.getCraftTargetOptions()
 local opts = { { key = "", label = "None (craft continuously)", btnText = "Target: Continuous" } }
 local ic = Fn.getItemConfig()
 local cfgItems = (ic and type(ic.Items) == "table") and ic.Items or nil
 if not cfgItems then return opts end
 local cpd = Fn.getClientData()
 local itemsMap = type(cpd) == "table" and asTable(cpd.Items) or {}
 local unlocksIdx = type(cpd) == "table" and type(cpd.UnlocksLog) == "table" and asTable(cpd.UnlocksLog.ItemIndex) or {}
 local rows = {}
 for k, meta in pairs(cfgItems) do
  if k ~= "Shard" and type(meta) == "table" and not meta.NotCollectable then
   local name = (type(meta.Name) == "string" and meta.Name ~= "") and meta.Name or tostring(k)
   local qty = Fn.getOwnedItemQty(itemsMap, unlocksIdx, tostring(k))
   local owned = qty > 0
   local rTag = (type(meta.Rarity) == "string" and meta.Rarity ~= "") and (" · " .. meta.Rarity) or ""
   table.insert(rows, {
    key = tostring(k),
    name = name,
    owned = owned,
    label = ("%s %s%s"):format(owned and "[Owned]" or "[Unowned]", name, rTag),
    btnText = "Target: " .. name,
   })
  end
 end
 table.sort(rows, function(a, b)
  if a.owned ~= b.owned then return not a.owned end
  return a.name < b.name
 end)
 for i = 1, math.min(#rows, 150) do table.insert(opts, rows[i]) end
 return opts
end
function Fn.captureCraftTargetBaseline()
 local key = Cfg.shardTargetItem
 if type(key) ~= "string" or key == "" then
  State.craftTargetBaseline = nil
  return
 end
 local cpd = Fn.getClientData()
 local itemsMap = type(cpd) == "table" and asTable(cpd.Items) or {}
 local unlocksIdx = type(cpd) == "table" and type(cpd.UnlocksLog) == "table" and asTable(cpd.UnlocksLog.ItemIndex) or {}
 local curQty = Fn.getOwnedItemQty(itemsMap, unlocksIdx, key)
 State.craftTargetBaseline = { key = key, qty = curQty }
end
function Fn.checkCraftTargetAchieved()
 local key = Cfg.shardTargetItem
 if type(key) ~= "string" or key == "" then return false, nil end
 local cpd = Fn.getClientData()
 if type(cpd) ~= "table" then return false, nil end
 local itemsMap = asTable(cpd.Items) or {}
 local unlocksIdx = type(cpd.UnlocksLog) == "table" and asTable(cpd.UnlocksLog.ItemIndex) or {}
 local baseQty = (State.craftTargetBaseline and State.craftTargetBaseline.key == key) and State.craftTargetBaseline.qty or 0
 local achieved, _, reason = Fn.evaluateCraftTarget(key, itemsMap, unlocksIdx, baseQty)
 if not achieved then return false, nil end
 local itemName = Fn.getCraftTargetDisplayName(key)
 Cfg.autoCraftShards = false
 State.craftTargetBaseline = nil
 if Cfg.autoEquipBest then Fn.equipBestEquipment() end
 Fn.syncAllGuiVisuals()
 Fn.saveConfig()
 Fn.setStatus(("Status: Target %s (%s)"):format(itemName, reason))
 if type(Cfg.webhookUrl) == "string" and Cfg.webhookUrl ~= "" then
  task.spawn(function()
   Fn.sendDiscordReply("SPTS Craft Target Achieved", ("Crafted target item **%s** (`%s`) — %s. Auto-craft stopped."):format(itemName, key, reason), 3066993)
  end)
 end
 return true, itemName
end
function Fn.craftSelectedShardPack()
 if State.destroyed then return false, "Destroyed" end
 if Cfg.autoCraftShards and type(Cfg.shardTargetItem) == "string" and Cfg.shardTargetItem ~= "" then
  local hit, nm = Fn.checkCraftTargetAchieved()
  if hit then return false, ("Achieved: %s"):format(tostring(nm or Cfg.shardTargetItem)) end
 end
 local now = os.clock()
 if State.craftBusy or (now - (State.lastCraftAttemptTick or 0)) < 0.75 then return false, "Craft already in progress" end
 if State.lastShardScanTick == 0 then Fn.refreshLiveShardPacks() end
 local pack = Fn.getShardPackByKey(Cfg.shardPackTier)
 local batch = Fn.getShardBatchByKey(Cfg.shardBatchKey)
 if not pack or pack.key ~= Cfg.shardPackTier or not batch or batch.key ~= Cfg.shardBatchKey then
  return false, "Unknown pack/batch selection"
 end
 local packCost = tonumber(pack.cost)
 local batchMult = tonumber(batch.mult)
 if not packCost or packCost <= 0 or not batchMult or batchMult <= 0 then return false, "Invalid pack price" end
 local totalCost = packCost * batchMult
 local shards = Fn.getExtraStatOrNil({ "Shards", "Shard" })
 if shards == nil then return false, "Shard balance unknown" end
 if shards < totalCost then return false, ("Need %s shards"):format(Fn.formatNum(totalCost)) end
 State.craftBusy = true
 State.lastCraftAttemptTick = now
 local craftIdStr = tostring(pack.craftId or pack.index)
 local pType = pack.packType or ""
 local clickedLive = false
 Fn.try("quests", function()
  local sg = Fn.getScreenGui()
  local cf = sg and sg:FindFirstChild("CraftFrame")
  if cf and cf.Visible then
   for _, d in ipairs(cf:GetDescendants()) do
    if d.Name == craftIdStr and d:FindFirstChild("Craft_x1_Btn") then
     local attr = d:GetAttribute("Type")
     if type(attr) == "string" then pType = attr end
     local btnName = (batchMult == 9 and "Craft_x9_Btn") or (batchMult == 3 and "Craft_x3_Btn" or "Craft_x1_Btn")
     local btn = d:FindFirstChild(btnName)
     if btn then clickedLive = Fn.clickButtonInstance(btn) end
     break
    end
   end
  end end)
 local dispatched = clickedLive
 if not clickedLive then
  local reqPayload = { craftID = craftIdStr, Type = pType, }
  if batchMult > 1 then reqPayload.MultipleRoll = batchMult end
  dispatched = Fn.fireRemote({ "Craft_Request", reqPayload })
 end
 State.craftBusy = false
 if not dispatched then return false, "Craft request failed" end
 if Cfg.autoEquipBest then
  task.delay(0.8, function()
   if not State.destroyed and Cfg.autoEquipBest then Fn.equipBestEquipment() end end)
 end
 if Cfg.autoCraftShards and type(Cfg.shardTargetItem) == "string" and Cfg.shardTargetItem ~= "" then
  task.delay(0.85, function()
   if not State.destroyed and Cfg.autoCraftShards and Cfg.shardTargetItem ~= "" then
    Fn.checkCraftTargetAchieved()
   end
  end)
 end
 return true, ("Crafted %s (%s)"):format(pack.name, batch.key)
end
function Fn.formatPackDropOdds(lootTable, itemItemsMap, targetItemKey)
 if type(lootTable) ~= "table" or #lootTable == 0 then return "" end
 local total = 0
 for _, e in ipairs(lootTable) do
  if type(e) == "table" then total = total + (tonumber(e.chance) or 0) end
 end
 if total <= 0 then return "" end
 local items = type(itemItemsMap) == "table" and itemItemsMap or {}
 local function fmtPct(p)
  if math.abs(p - math.floor(p + 0.5)) < 0.05 then
   return ("%d%%"):format(math.floor(p + 0.5))
  end
  return ("%.1f%%"):format(p)
 end
 local rows = {}
 local targetRow = nil
 for _, e in ipairs(lootTable) do
  if type(e) == "table" and type(e.itemName) == "string" then
   local ch = tonumber(e.chance) or 0
   if ch > 0 then
    local meta = type(items[e.itemName]) == "table" and items[e.itemName] or nil
    local nm = (meta and type(meta.Name) == "string" and meta.Name ~= "") and meta.Name or e.itemName
    local pct = (ch / total) * 100
    local r = { key = e.itemName, name = nm, pct = pct }
    table.insert(rows, r)
    if type(targetItemKey) == "string" and targetItemKey ~= "" and e.itemName == targetItemKey then
     targetRow = r
    end
   end
  end
 end
 if #rows == 0 then return "" end
 table.sort(rows, function(a, b)
  if a.pct ~= b.pct then return a.pct < b.pct end
  return a.name < b.name
 end)
 local top = {}
 for i = 1, math.min(3, #rows) do
  table.insert(top, ("%s %s"):format(rows[i].name, fmtPct(rows[i].pct)))
 end
 local rarestStr = table.concat(top, " · ")
 if type(targetItemKey) == "string" and targetItemKey ~= "" then
  if targetRow then
   local expRolls = math.max(1, math.floor(100 / targetRow.pct + 0.5))
   return ("Target %s: %s (~%d rolls) | %s"):format(targetRow.name, fmtPct(targetRow.pct), expRolls, rarestStr)
  end
  return ("Target not in pack | %s"):format(rarestStr)
 end
 return "Odds: " .. rarestStr
end
function Fn.getSelectedPackOddsSummary()
 local pack = Fn.getShardPackByKey(Cfg.shardPackTier)
 if not pack or not pack.index then return "" end
 local cds = Fn.getCDS()
 local loot = cds and type(cds.Lootbox_INFO) == "table" and cds.Lootbox_INFO[pack.index] or nil
 local ic = Fn.getItemConfig()
 return Fn.formatPackDropOdds(loot, ic and ic.Items, Cfg.shardTargetItem)
end
function Fn.formatSpecialAndGrimSummary(sqCfgQuests, questData, stats)
 local qd = type(questData) == "table" and questData or {}
 local sMap = type(stats) == "table" and stats or {}
 local parts = {}
 local statMap = { FistStrength = "FS", BodyToughness = "BT", PsychicPower = "PP", MovementSpeed = "MS", JumpForce = "JP" }
 local spState = type(qd.SpecialQuest) == "table" and qd.SpecialQuest or {}
 if type(sqCfgQuests) == "table" then
  local qKeys = {}
  for k in pairs(sqCfgQuests) do table.insert(qKeys, tostring(k)) end
  table.sort(qKeys)
  for _, qKey in ipairs(qKeys) do
   local def = sqCfgQuests[qKey]
   local st = type(spState[qKey]) == "table" and spState[qKey] or {}
   local nm = (type(def) == "table" and type(def.Name) == "string" and def.Name ~= "") and def.Name or qKey
   if st.Done == true then
   elseif type(def) == "table" and type(def.Goals) == "table" and #def.Goals > 0 then
    local met = 0
    local extra = nil
    for _, g in ipairs(def.Goals) do
     if type(g) == "table" then
      local need = tonumber(g.Amount) or 0
      if g.Type == "Stat" then
       local sk = statMap[g.Stat] or g.Stat
       local cur = tonumber(sMap[sk]) or 0
       if cur >= need then met = met + 1 end
      elseif g.Type == "Monster" then
       local defeats = type(st.Defeats) == "table" and st.Defeats or {}
       local cur = tonumber(defeats[g.Monster]) or 0
       if cur >= need then
        met = met + 1
       else
        extra = ("%s %d/%d"):format(tostring(g.Name or g.Monster), math.floor(cur), math.floor(need))
       end
      end
     end
    end
    local tag = ("%s: %d/%d"):format(nm, met, #def.Goals)
    if met == #def.Goals and (tonumber(st.No) or 0) > 0 then
     tag = tag .. " (READY)"
    elseif extra then
     tag = tag .. " (" .. extra .. ")"
    end
    table.insert(parts, tag)
   end
  end
 end
 local gq = type(qd.GrimQuest) == "table" and qd.GrimQuest or nil
 if gq and gq.Done ~= true and (tonumber(gq.No) or 0) > 0 then
  table.insert(parts, ("Grim: #%d"):format(math.floor(tonumber(gq.No) or 0)))
 end
 return (#parts > 0) and ("Special: " .. table.concat(parts, " · ")) or ""
end
function Fn.getShardShopOptions()
 local shop = Fn.getItemShopConfig()
 if not shop or type(shop.GetAllShopItems) ~= "function" then return {} end
 local ok, allItems = Fn.try("quests", shop.GetAllShopItems)
 if not ok or type(allItems) ~= "table" then return {} end
 local cpd = Fn.getClientData()
 local itemsMap = type(cpd) == "table" and asTable(cpd.Items) or {}
 local unlocksIdx = type(cpd) == "table" and type(cpd.UnlocksLog) == "table" and asTable(cpd.UnlocksLog.ItemIndex) or {}
 local shortStat = { BodyToughness = "BT", FistStrength = "FS", PsychicPower = "PP", MovementSpeed = "MS", JumpForce = "JP", MaxHealth = "HP", Damage = "DMG" }
 local rows = {}
 for _, entry in ipairs(allItems) do
  local id = type(entry) == "table" and tostring(entry.ItemID or "") or ""
  local info = type(entry) == "table" and asTable(entry.Info) or nil
  local price = info and tonumber(info.ShardPrice) or nil
  if id ~= "" and info and price and price > 0 then
   local name = (type(info.Name) == "string" and info.Name ~= "") and info.Name or id
   local qty = Fn.getOwnedItemQty(itemsMap, unlocksIdx, id)
   local owned = qty > 0
   local statParts = {}
   if type(info.Stat) == "table" then
    local sks = {}
    for sk in pairs(info.Stat) do table.insert(sks, sk) end
    table.sort(sks)
    for _, sk in ipairs(sks) do
     local v = tonumber(info.Stat[sk])
     if v and v > 0 then
      table.insert(statParts, ("+%s%%%s"):format(tostring(v), shortStat[sk] or sk))
     end
    end
   end
   local sTxt = (#statParts > 0) and (" (" .. table.concat(statParts, "/") .. ")") or ""
   table.insert(rows, {
    key = id,
    price = price,
    owned = owned,
    label = ("%s %s · %s Shards%s"):format(owned and "[Owned]" or "[Unowned]", name, Fn.formatNum(price), sTxt),
   })
  end
 end
 table.sort(rows, function(a, b)
  if a.owned ~= b.owned then return not a.owned end
  if a.price ~= b.price then return a.price < b.price end
  return a.label < b.label
 end)
 return rows
end
function Fn.buyShardShopItem(itemKey)
 if State.destroyed then return false, "Destroyed" end
 if type(itemKey) ~= "string" or itemKey == "" then return false, "No shop item selected" end
 local shop = Fn.getItemShopConfig()
 if not shop or type(shop.GetShopItem) ~= "function" then return false, "Shop config unavailable" end
 local okMeta, info = Fn.try("quests", shop.GetShopItem, itemKey)
 if not okMeta or type(info) ~= "table" then return false, "Unknown shop item" end
 local cpd = Fn.getClientData()
 local itemsMap = type(cpd) == "table" and asTable(cpd.Items) or {}
 local unlocksIdx = type(cpd) == "table" and type(cpd.UnlocksLog) == "table" and asTable(cpd.UnlocksLog.ItemIndex) or {}
 if Fn.getOwnedItemQty(itemsMap, unlocksIdx, itemKey) > 0 then
  return false, "Already owned"
 end
 local price = tonumber(info.ShardPrice)
 if not price or price <= 0 then return false, "Invalid price" end
 local shards = Fn.getExtraStatOrNil({ "Shards", "Shard" })
 if shards == nil then return false, "Shard balance unknown" end
 if shards < price then return false, ("Need %s shards"):format(Fn.formatNum(price)) end
 local ok = Fn.fireRemote({ "ShopRequest", "BuyShard", { ItemID = itemKey } })
 if not ok then return false, "Shop purchase failed" end
 if Cfg.autoEquipBest then
  task.delay(0.8, function()
   if not State.destroyed and Cfg.autoEquipBest then Fn.equipBestEquipment() end
  end)
 end
 return true, ("Bought %s (%s Shards)"):format(tostring(info.Name or itemKey), Fn.formatNum(price))
end
-- Section: 11-remote-controls - remote control links, selector menus and URL builders
function Fn.formatDurationMins(mins)
 mins = math.max(0, math.floor(tonumber(mins) or 0))
 local d = math.floor(mins / 1440)
 local h = math.floor((mins - d * 1440) / 60)
 local m = mins - d * 1440 - h * 60
 local parts = {}
 if d > 0 then table.insert(parts, d .. "d") end
 if h > 0 then table.insert(parts, h .. "h") end
 if m > 0 or #parts == 0 then table.insert(parts, m .. "m") end
 return table.concat(parts, " ")
end
function Fn.parseDurationMins(str)
 if type(str) ~= "string" or str == "" then return nil end
 local d = tonumber(string.match(str, "(%d+)%s*d")) or 0
 local h = tonumber(string.match(str, "(%d+)%s*h")) or 0
 local m = tonumber(string.match(str, "(%d+)%s*m")) or 0
 local total = d * 1440 + h * 60 + m
 return (total > 0) and total or nil
end
function Fn.getAliveTimeInfo()
 local cpd = Fn.getClientData()
 local aliveMins = (cpd and tonumber(cpd.AliveTime)) or 0
 local rank = (cpd and tonumber(cpd.Rank)) or 0
 local reqMins, progText = nil, nil
 Fn.try("remote-controls", function()
  local sg = Fn.getScreenGui()
  local rBtn = sg and sg:FindFirstChild("RankImgBtn")
  local rFrame = rBtn and rBtn:FindFirstChild("Frame")
  local mf3 = rFrame and rFrame:FindFirstChild("MaxFrame3")
  if mf3 and mf3.Visible then
   local qt = mf3:FindFirstChild("QuestTxt")
   local pt = mf3:FindFirstChild("ProgTxt")
   local qStr = (qt and qt:IsA("TextLabel")) and qt.Text or ""
   local pStr = (pt and pt:IsA("TextLabel")) and pt.Text or ""
   if string.find(string.lower(qStr), "stay alive", 1, true) then
    reqMins = Fn.parseDurationMins(qStr)
    if not reqMins and pStr ~= "" then
     local rhs = string.match(pStr, "/%s*(.+)$") or pStr
     reqMins = Fn.parseDurationMins(rhs)
    end
    progText = pStr
   end
  end end)
 local aliveText = Fn.formatDurationMins(aliveMins)
 local reqText = reqMins and Fn.formatDurationMins(reqMins) or nil
 local remMins = reqMins and math.max(0, reqMins - aliveMins) or nil
 local remText = remMins and Fn.formatDurationMins(remMins) or nil
 local pct = reqMins and math.min(100, (aliveMins / reqMins) * 100) or nil
 return {
  rank = rank,
  aliveMins = aliveMins,
  aliveText = aliveText,
  reqMins = reqMins,
  reqText = reqText,
  remMins = remMins,
  remText = remText,
  pct = pct,
  progText = progText,
 }
end
function Fn.getHttpRequestFn()
 if type(request) == "function" then return request end
 if type(http_request) == "function" then return http_request end
 if type(syn) == "table" and type(syn.request) == "function" then return syn.request end
 return nil
end
function Fn.getWebhookRemoteTopic()
 local url = Cfg.webhookUrl
 if type(url) ~= "string" or url == "" then return nil end
 local h1, h2 = 5381, 2166136261
 for i = 1, #url do
  local b = string.byte(url, i)
  h1 = (h1 * 33 + b) % 4294967296
  h2 = ((h2 * 16777619) + b * 131 + i) % 4294967296
 end
 return ("spts%08x%08x"):format(h1, h2)
end
function Fn.buildRemoteActionUrl(cmdStr)
 local topic = Fn.getWebhookRemoteTopic()
 if not topic or type(cmdStr) ~= "string" or cmdStr == "" then return nil end
 local cleanCmd = string.gsub(cmdStr, "^!", "")
 local token = Cfg.remoteToken
 if type(token) ~= "string" or token == "" then return nil end
 return ("https://ntfy.envs.net/%s/publish?m=%s"):format(topic, Svc.HttpService:UrlEncode(token .. " " .. cleanCmd))
end
function Fn.buildRemoteControlFields()
 local function lnk(lbl, cmdStr)
  local u = Fn.buildRemoteActionUrl(cmdStr)
  return u and ("[%s](%s)"):format(lbl, u) or lbl
 end
 return {
  {
   name = "Controls: Core",
   value = table.concat({ lnk("Status", "!status"), lnk("Stop All", "!stop"), lnk("Claim Now", "!claimnow"), lnk("Hop", "!hop"), lnk("Rejoin", "!rejoin") }, " · "),
   inline = false,
  },
  {
   name = "Controls: Train",
   value = table.concat({ lnk("BT", "!bt"), lnk("FS", "!fs"), lnk("PP", "!pp"), lnk("MS", "!ms"), lnk("JP", "!jp") }, " · "),
   inline = false,
  },
  {
   name = "Controls: Auto",
   value = table.concat({ lnk("Monsters", "!monsters"), lnk("Main Quests", "!quests"), lnk("Auto Daily", "!daily"), lnk("Auto Weekly", "!weekly"), lnk("Auto Upgrade", "!upgrade"), lnk("Auto Craft", "!craft"), lnk("Player ESP", "!esp") }, " · "),
   inline = false,
  },
  {
   name = "Controls: Selectors",
   value = table.concat({ lnk("BT Areas", "!menu bt"), lnk("FS Areas", "!menu fs"), lnk("PP Areas", "!menu pp"), lnk("Monsters", "!menu monsters"), lnk("Shards & Upgrades", "!menu shards") }, " · "),
   inline = false,
  },
  {
   name = "Controls: Utility",
   value = table.concat({ lnk("Ranged Sphere", "!rsphere"), lnk("Auto Claim", "!claim"), lnk("Legit Claim", "!legitclaim"), lnk("Equip Best", "!equipbest"), lnk("Diagnostics", "!diag") }, " · "),
   inline = false,
  },
 }
end
function Fn.buildRemoteControlComponents()
 local topic = Fn.getWebhookRemoteTopic()
 if not topic or type(Cfg.remoteToken) ~= "string" or Cfg.remoteToken == "" then return nil end
 local function btn(lbl, cmdStr)
  return { type = 2, style = 5, label = lbl, url = Fn.buildRemoteActionUrl(cmdStr) }
 end
 return {
  { type = 1, components = { btn("Status", "!status"), btn("Stop All", "!stop"), btn("Claim Now", "!claimnow"), btn("Hop", "!hop"), btn("Rejoin", "!rejoin") } },
  { type = 1, components = { btn("Toggle BT", "!bt"), btn("Toggle FS", "!fs"), btn("Toggle PP", "!pp"), btn("Toggle MS", "!ms"), btn("Toggle JP", "!jp") } },
  { type = 1, components = { btn("Monsters", "!monsters"), btn("Main Quests", "!quests"), btn("Auto Upgrade", "!upgrade"), btn("Auto Craft", "!craft"), btn("Player ESP", "!esp") } },
  { type = 1, components = { btn("BT Areas", "!menu bt"), btn("FS Areas", "!menu fs"), btn("PP Areas", "!menu pp"), btn("Monsters", "!menu monsters"), btn("Shards/Upgrades", "!menu shards") } },
  { type = 1, components = { btn("Ranged Sphere", "!rsphere"), btn("Auto Claim", "!claim"), btn("Legit Claim", "!legitclaim"), btn("Equip Best", "!equipbest"), btn("Diagnostics", "!diag") } },
 }
end
function Fn.sendRemoteSelectorMenu(kind)
 if type(Cfg.webhookUrl) ~= "string" or Cfg.webhookUrl == "" then return false, "No Webhook URL" end
 if type(Cfg.remoteToken) ~= "string" or Cfg.remoteToken == "" then return false, "No Remote Token" end
 local topic = Fn.getWebhookRemoteTopic()
 if not topic then return false, "Invalid Webhook URL" end
 local k = string.lower(tostring(kind or "bt"))
 local function lnk(lbl, cmdStr)
  local u = Fn.buildRemoteActionUrl(cmdStr)
  return u and ("[%s](%s)"):format(lbl, u) or lbl
 end
 local function btn(lbl, cmdStr)
  return { type = 2, style = 5, label = string.sub(lbl, 1, 80), url = Fn.buildRemoteActionUrl(cmdStr) }
 end
 local function chunkItemsIntoFields(items, prefix)
  local flds, cur, curLen, idx = {}, {}, 0, 1
  for _, it in ipairs(items) do
   local sep = (#cur > 0) and " · " or ""
   if curLen + #sep + #it > 850 and #cur > 0 then
    table.insert(flds, { name = (idx == 1) and prefix or (prefix .. " (" .. idx .. ")"), value = table.concat(cur, " · "), inline = false })
    cur, curLen, idx = {}, 0, idx + 1
    sep = ""
   end
   table.insert(cur, it)
   curLen = curLen + #sep + #it
  end
  if #cur > 0 then
   table.insert(flds, { name = (idx == 1) and prefix or (prefix .. " (" .. idx .. ")"), value = table.concat(cur, " · "), inline = false })
  end
  return flds
 end
 local function buildRows(specs)
  local rows, row = {}, {}
  for _, sp in ipairs(specs) do
   table.insert(row, btn(sp[1], sp[2]))
   if #row == 5 then
    table.insert(rows, { type = 1, components = row })
    row = {}
    if #rows >= 5 then break end
   end
  end
  if #row > 0 and #rows < 5 then table.insert(rows, { type = 1, components = row }) end
  return rows
 end
 local title, desc, fields, btnSpecs = "", "", {}, {}
 if k == "bt" or k == "fs" or k == "pp" then
  local sk = string.upper(k)
  local cfg = Const.STAT_CONFIGS[sk]
  title = ("SPTS Selector: %s Areas"):format(sk)
  desc = ("Current `%s` Area: **%s**\nClick any area below to select it:"):format(sk, tostring(Cfg.selectedArea[sk] or "None"))
  local links = { lnk("Basic (None)", "!area " .. k .. " none") }
  table.insert(btnSpecs, { "Basic (None)", "!area " .. k .. " none" })
  if sk == "BT" then
   table.insert(links, lnk("Auto Chain", "!area bt auto"))
   table.insert(btnSpecs, { "Auto Chain", "!area bt auto" })
  else
   table.insert(links, lnk("Auto Best", "!area " .. k .. " auto"))
   table.insert(btnSpecs, { "Auto Best", "!area " .. k .. " auto" })
   if sk == "FS" then
    table.insert(links, lnk("Fist Weights", "!area fs weights"))
    table.insert(btnSpecs, { "Fist Weights", "!area fs weights" })
   end
  end
  for _, z in ipairs(cfg.zones) do
   if not (sk == "FS" and z.key == "FSBasic") then
    local c = "!area " .. k .. " " .. z.key
    table.insert(links, lnk(z.name, c))
    table.insert(btnSpecs, { z.name, c })
   end
  end
  table.insert(links, lnk("Pinned Pos", "!area " .. k .. " pinned"))
  if #btnSpecs < 23 then table.insert(btnSpecs, { "Pinned", "!area " .. k .. " pinned" }) end
  table.insert(btnSpecs, { "Toggle " .. sk, "!" .. k })
  table.insert(btnSpecs, { "Back", "!controls" })
  fields = chunkItemsIntoFields(links, sk .. " Area Options")
 elseif k == "monsters" or k == "monster" or k == "farm" then
  title = "SPTS Selector: Monsters & Combat"
  desc = ("Target: **%s** | Attack: **%s** | Safety Check: **%s**")
   :format(tostring(Cfg.selectedMonster), tostring(Cfg.monsterAttackMode), Cfg.monsterReqCheck and "ON" or "OFF")
  local targetLinks = {
   lnk("Auto Best", "!monster autobest"),
   lnk("Active Quest", "!monster quest"),
  }
  btnSpecs = {
   { "Auto Best", "!monster autobest" },
   { "Active Quest", "!monster quest" },
  }
  for _, m in ipairs(Const.MONSTER_LIST) do
   local c = "!monster " .. m.name
   table.insert(targetLinks, lnk(m.name .. " (T" .. m.id .. ")", c))
   table.insert(btnSpecs, { m.name, c })
  end
  fields = chunkItemsIntoFields(targetLinks, "Monster Targets")
  table.insert(fields, {
   name = "Attack Method & Safety",
   value = table.concat({
    lnk("Atk: Auto", "!attack auto"), lnk("Atk: Both", "!attack both"),
    lnk("Atk: PP", "!attack pp"), lnk("Atk: FS", "!attack fs"),
    lnk("Toggle Safety", "!reqcheck"), lnk("Toggle Farm", "!monsters"), lnk("Ranged Sphere", "!rsphere"), lnk("Back", "!controls"),
   }, " · "),
   inline = false,
  })
  -- Fit Attack + Control row on Row 5 (first 12 targets + 5 mode buttons across rows)
  local mBtns = {
   { "Auto Best", "!monster autobest" }, { "Active Quest", "!monster quest" },
   { "Atk: Auto", "!attack auto" }, { "Atk: Both", "!attack both" }, { "Safety ON/OFF", "!reqcheck" },
   { "Bully", "!monster Bully" }, { "Gangster", "!monster Gangster" }, { "Crusher", "!monster Crusher" },
   { "Scarface", "!monster Scarface" }, { "The Bolt", "!monster The Bolt" },
   { "Primal", "!monster Primal" }, { "Rogue", "!monster Rogue" }, { "Slayer", "!monster Slayer" },
   { "Champion", "!monster Champion" }, { "Overlord", "!monster Overlord" }, { "Krampus (Event)", "!monster Krampus" },
   { "Toggle Farm", "!monsters" }, { "Ranged Sphere", "!rsphere" }, { "Atk: PP", "!attack pp" }, { "Atk: FS", "!attack fs" }, { "Back", "!controls" },
  }
  btnSpecs = mBtns
 elseif k == "shards" or k == "shard" or k == "upgrade" or k == "upgrades" or k == "rest" then
  title = "SPTS Selector: Shards, Upgrades & Rest"
  local checkedStatsStr = Fn.formatCheckedUpgradeStats(Cfg.upgradeStats)
  desc = ("Pack: **%s** · Batch: **%s** · Upgrade: **%s** (%s) · BT Rest: **%s**")
   :format(tostring(Cfg.shardPackTier), tostring(Cfg.shardBatchKey), tostring(Cfg.upgradeMode), checkedStatsStr, tostring(Cfg.restTrainStat))
  if State.upgradeMigrationPaused and not Cfg.autoUpgradeEnabled then
   desc = desc .. "\nAuto upgrade paused (legacy config): review stats & re-enable."
  end
  local packs = {}
  for _, sp in ipairs(Fn.refreshLiveShardPacks()) do table.insert(packs, lnk(sp.name, "!pack " .. sp.index)) end
  fields = chunkItemsIntoFields(packs, "Shard Packs (1-10)")
  for _, f in ipairs(chunkItemsIntoFields({
   lnk("1x", "!batch 1x"), lnk("3x", "!batch 3x"), lnk("9x", "!batch 9x"),
   lnk("Upg: Smart", "!upgrademode smartauto"), lnk("Upg: Active", "!upgrademode activestat"), lnk("Upg: BT", "!upgrademode bt"), lnk("Upg: FS", "!upgrademode fs"),
   lnk("Upg: PP", "!upgrademode pp"), lnk("Upg: MS", "!upgrademode ms"), lnk("Upg: JP", "!upgrademode jp"),
  }, "Batch & Upgrade Mode")) do
   table.insert(fields, f)
  end
  local upgStatLinks = {}
  for _, sk in ipairs(Const.STAT_KEYS) do
   local stTag = (Cfg.upgradeStats[sk] == true) and "ON" or "OFF"
   table.insert(upgStatLinks, lnk(sk .. ": " .. stTag, "!upgstat " .. string.lower(sk)))
  end
  table.insert(upgStatLinks, lnk("All", "!upgstat all"))
  table.insert(upgStatLinks, lnk("None", "!upgstat none"))
  table.insert(upgStatLinks, lnk("Partial Pay: " .. (Cfg.autoUpgradePartial == true and "ON" or "OFF"), "!upgpartial"))
  table.insert(fields, {
   name = "Upgrade Stats (SmartAuto)",
   value = table.concat(upgStatLinks, " · "),
   inline = false,
  })
  for _, f in ipairs(chunkItemsIntoFields({
   lnk("Rest: None", "!rest none"), lnk("Rest: FS", "!rest fs"), lnk("Rest: PP", "!rest pp"),
   lnk("Rest: MS", "!rest ms"), lnk("Rest: JP", "!rest jp"), lnk("Auto Daily", "!daily"), lnk("Auto Weekly", "!weekly"), lnk("Back", "!controls"),
  }, "BT Rest & Daily/Weekly")) do
   table.insert(fields, f)
  end
  btnSpecs = {
   { "Pack 1", "!pack 1" }, { "Pack 5", "!pack 5" }, { "Pack 8", "!pack 8" }, { "Pack 10", "!pack 10" }, { "Batch 9x", "!batch 9x" },
   { "Auto Craft", "!craft" }, { "Equip Best", "!equipbest" }, { "Auto Upg", "!upgrade" }, { "Upg: Smart", "!upgrademode smartauto" }, { "Batch 1x", "!batch 1x" },
   { "Mode: BT", "!upgrademode bt" }, { "Mode: FS", "!upgrademode fs" }, { "Mode: PP", "!upgrademode pp" }, { "Mode: MS", "!upgrademode ms" }, { "Mode: JP", "!upgrademode jp" },
   { "BT: " .. (Cfg.upgradeStats.BT == true and "ON" or "OFF"), "!upgstat bt" },
   { "FS: " .. (Cfg.upgradeStats.FS == true and "ON" or "OFF"), "!upgstat fs" },
   { "PP: " .. (Cfg.upgradeStats.PP == true and "ON" or "OFF"), "!upgstat pp" },
   { "MS: " .. (Cfg.upgradeStats.MS == true and "ON" or "OFF"), "!upgstat ms" },
   { "JP: " .. (Cfg.upgradeStats.JP == true and "ON" or "OFF"), "!upgstat jp" },
   { "Rest: None", "!rest none" }, { "Rest: FS", "!rest fs" }, { "Rest: PP", "!rest pp" }, { "Status", "!status" }, { "Back", "!controls" },
  }
 else
  Fn.sendDiscordReply("SPTS Remote Error", "Use `!menu <bt|fs|pp|monsters|shards>`", 15158332)
  return false, "Unknown menu"
 end
 local payload = {
  username = "SPTS Selector",
  embeds = { {
   title = title,
   description = desc,
   color = 5793266,
   fields = fields,
   footer = { text = LocalPlayer.DisplayName .. " | " .. os.date("!UTC %H:%M:%S") },
  } },
 }
 local rows = buildRows(btnSpecs)
 local ok, msg = Fn.postWebhookPayload(Cfg.webhookUrl, payload, false, false, rows)
 return ok, ok and "Selector sent" or msg
end
-- Section: 12-webhook-reporting - webhook posting, embeds, status reports and GUI sync
function Fn.postWebhookPayload(url, payloadObj, attachButtons, forceControls, customComponents)
 local deadline = os.clock() + 5.0
 local myToken = nil
 while true do
  if State.destroyed then return false, "Destroyed" end
  local now = os.clock()
  if State.webhookPostBusy then
   local started = State.webhookPostStartedAt or 0
   if started > 0 and (now - started) >= 20.0 then
    State.webhookPostBusy = false
    State.webhookPostStartedAt = 0
   end
  end
  if not State.webhookPostBusy then
   myToken = (State.webhookPostToken or 0) + 1
   State.webhookPostToken = myToken
   State.webhookPostBusy = true
   State.webhookPostStartedAt = now
   break
  end
  if now >= deadline then return false, "Webhook busy" end
  task.wait(0.1)
 end
 local okPost, sentOk, sentMsg = pcall(Fn.postWebhookPayloadInner, url, payloadObj, attachButtons, forceControls, customComponents)
 if State.webhookPostToken == myToken then
  State.webhookPostBusy = false
  State.webhookPostStartedAt = 0
 end
 if not okPost then return false, tostring(sentOk) end
 return sentOk, sentMsg
end
function Fn.postWebhookPayloadInner(url, payloadObj, attachButtons, forceControls, customComponents)
 if type(url) ~= "string" or url == "" or type(payloadObj) ~= "table" then return false, "No URL" end
 local reqFn = Fn.getHttpRequestFn()
 if not reqFn then return false, "No request()" end
 local customRows = (type(customComponents) == "table" and #customComponents > 0) and customComponents or nil
 local includeControls = ((attachButtons == true) and (Cfg.remoteCmdEnabled or forceControls == true)) and (Fn.getWebhookRemoteTopic() ~= nil)
 if includeControls and type(payloadObj.embeds) == "table" and payloadObj.embeds[1] then
  local e1 = payloadObj.embeds[1]
  if type(e1.fields) ~= "table" then e1.fields = {} end
  local hasCtrl = false
  for _, f in ipairs(e1.fields) do
   if type(f) == "table" and (f.name == "Controls: Core" or f.name == "Remote Controls") then
    hasCtrl = true
    break
   end
  end
  if not hasCtrl then
   for _, cf in ipairs(Fn.buildRemoteControlFields()) do table.insert(e1.fields, cf) end
  end
 end
 local function postOnce(postUrl, bodyObj)
  local okEncode, body = Fn.try("webhook", function() return Svc.HttpService:JSONEncode(bodyObj) end)
  if not okEncode then return false, nil, nil end
  local ok, res = pcall(reqFn, { Url = postUrl, Method = "POST", Headers = { ["Content-Type"] = "application/json" }, Body = body, })
  local sc = (ok and type(res) == "table") and tonumber(res.StatusCode) or nil
  return ok, res, sc
 end
 local tryUrl = url
 local sentComponents = false
 if (includeControls or customRows ~= nil) and (State.webhookComponentsByUrl or {})[url] ~= false then
  payloadObj.components = customRows or Fn.buildRemoteControlComponents()
  sentComponents = payloadObj.components ~= nil
  if sentComponents and not string.find(url, "with_components=", 1, true) then
   tryUrl = string.find(url, "?", 1, true) and (url .. "&with_components=true") or (url .. "?with_components=true")
  end
 end
 local ok, res, sc = postOnce(tryUrl, payloadObj)
 if sentComponents and ok and sc and sc >= 400 and sc < 500 and sc ~= 429 then
  State.webhookComponentsByUrl = State.webhookComponentsByUrl or {}
  State.webhookComponentsByUrl[url] = false
  payloadObj.components = nil
  ok, res, sc = postOnce(url, payloadObj)
 elseif sentComponents and ok and sc and sc >= 200 and sc < 300 then
  State.webhookComponentsByUrl = State.webhookComponentsByUrl or {}
  State.webhookComponentsByUrl[url] = true
 end
 local success = ok and type(res) == "table" and sc ~= nil and sc >= 200 and sc < 300
 if success then return true, "Sent" end
 local errTag = sc and ("HTTP " .. tostring(sc)) or "Failed"
 if ok and type(res) == "table" and type(res.Body) == "string" and res.Body ~= "" then
  errTag = errTag .. ": " .. string.sub(res.Body, 1, 60)
 end
 return false, errTag
end
function Fn.formatWebhookInterval(secs)
 local iv = math.max(1, math.floor((tonumber(secs) or 60) + 0.5))
 if iv < 60 then return tostring(iv) .. "s" end
 if iv % 3600 == 0 then return tostring(math.floor(iv / 3600)) .. "h" end
 return tostring(math.floor(iv / 60 + 0.5)) .. "m"
end
function Fn.buildWebhookFooterHint(webhookUrl, remoteEnabled, remoteStatus, topic)
 if type(webhookUrl) ~= "string" or webhookUrl == "" then
  return "Paste a Discord webhook URL to enable reports & remote"
 end
 if remoteEnabled ~= true then
  return "Webhook ready · Remote off (enable for Discord buttons)"
 end
 local status = (type(remoteStatus) == "string" and remoteStatus ~= "") and remoteStatus or "Ready"
 local tag = "none"
 if type(topic) == "string" and topic ~= "" then
  local tail = (#topic > 6) and string.sub(topic, -6) or topic
  tag = "…" .. tail
 end
 return ("Remote %s · topic %s · !help"):format(status, tag)
end
function Fn.pickTrackerEmbedColor(diagCount, isResting, isActive)
 if (tonumber(diagCount) or 0) > 0 then return 15158332 end
 if isResting == true then return 15105570 end
 if isActive == true then return 3066993 end
 return 3447003
end
function Fn.formatWindowTag(windowSecs)
 local secs = math.max(1, math.floor((tonumber(windowSecs) or 60) + 0.5))
 if secs >= 3570 and secs <= 3630 then return "1h" end
 if secs >= 3600 and secs % 3600 == 0 then return tostring(math.floor(secs / 3600)) .. "h" end
 if secs >= 55 and secs <= 68 then return "1m" end
 if secs < 60 then return tostring(secs) .. "s" end
 local mins = secs / 60
 if math.abs(mins - math.floor(mins + 0.5)) < 0.08 then return tostring(math.floor(mins + 0.5)) .. "m" end
 return ("%.1fm"):format(mins)
end
function Fn.formatServerAgeSecs(secs)
 local s = tonumber(secs)
 if not s or s < 0 then return nil end
 s = math.floor(s + 0.5)
 local d = math.floor(s / 86400)
 local h = math.floor((s % 86400) / 3600)
 local m = math.floor((s % 3600) / 60)
 local r = s % 60
 if d > 0 then return ("%dd %dh %dm"):format(d, h, m) end
 if h > 0 then return ("%dh %dm"):format(h, m) end
 if m > 0 then return ("%dm %ds"):format(m, r) end
 return ("%ds"):format(r)
end
function Fn.getServerAgeText()
 local out = nil
 Fn.try("webhook", function()
  local sg = Fn.getScreenGui()
  local lbl = sg and sg:FindFirstChild("ServerAgeTxt")
  if not lbl then return end
  local secObj = lbl:FindFirstChild("Sec")
  if secObj and secObj:IsA("ValueBase") and tonumber(secObj.Value) then
   out = Fn.formatServerAgeSecs(secObj.Value)
   return
  end
  if lbl:IsA("TextLabel") and type(lbl.Text) == "string" and lbl.Text ~= "" then
   local stripped = string.gsub(lbl.Text, "^%s*Server%s+Age%s*", "")
   if stripped ~= "" then out = stripped end
  end end)
 return out
end
function Fn.parseTokenRateText(rawTxt)
 if type(rawTxt) ~= "string" or rawTxt == "" then return nil end
 local plain = string.gsub(rawTxt, "<[^>]+>", "")
 local amt = string.match(plain, "([%+%-]?[%d,%.]+[A-Za-z]*)%s+every%s+minute")
 if not amt or amt == "" then return nil end
 local xTag = string.match(plain, "%(([^%)]*x%d+[^%)]*)%)")
 if xTag and xTag ~= "" then
  return ("%s/min (%s)"):format(amt, xTag)
 end
 return amt .. "/min"
end
function Fn.getTokenRateText()
 local out = nil
 Fn.try("webhook", function()
  local sg = Fn.getScreenGui()
  local btn = sg and sg:FindFirstChild("CurrentGemImgBtn")
  local info = btn and btn:FindFirstChild("InfoTxt")
  if info and info:IsA("TextLabel") and type(info.Text) == "string" then
   out = Fn.parseTokenRateText(info.Text)
  end end)
 return out
end
function Fn.buildTrackerEmbed(customNote, windowSecs, skipReset)
 local elapsed = math.max(1, tonumber(windowSecs) or (os.clock() - (State.reportWindowStart or os.clock())))
 local winTag = Fn.formatWindowTag(elapsed)
 local function fmtStatField(key)
  local t = State.gainTracks[key]
  local gained = (t and t.gained) or 0
  local hrRate = (gained / elapsed) * 3600
  return ("%s (%s)\n+%s (%s) · %s/hr"):format(
   Fn.formatNum(Fn.getStatValue(key)),
   Fn.formatStatMultiTag(key),
   Fn.formatNum(gained),
   winTag,
   Fn.formatNum(hrRate) )
 end
 local shards = Fn.getExtraStat({ "Shards", "Shard" })
 local tokens = Fn.getExtraStat({ "Token", "Tokens" })
 local st = State.shardTrack
 local stGained = (st and st.gained) or 0
 local stHr = (stGained / elapsed) * 3600
 local alive = Fn.getAliveTimeInfo()
 local aliveFieldVal
 if alive.reqMins and alive.reqText then
  local remStr = (alive.remMins <= 0) and "Ready!" or alive.remText
  aliveFieldVal = ("%s / %s (%.1f%%)\nRemaining: %s"):format(alive.aliveText, alive.reqText, alive.pct or 0, remStr)
 else
  aliveFieldVal = ("%s (No rank time req)"):format(alive.aliveText)
 end
 local nextRankLine = Fn.getNextRankSummary and Fn.getNextRankSummary() or nil
 if nextRankLine and nextRankLine ~= "" then
  aliveFieldVal = aliveFieldVal .. "\n" .. nextRankLine
 end
 local activeModes = {}
 for _, sk in ipairs(Const.STAT_KEYS) do
  if Cfg.trainEnabled[sk] then
   local aTag = (Cfg.selectedArea[sk] and Cfg.selectedArea[sk] ~= "None") and ("(" .. Cfg.selectedArea[sk] .. ")") or ""
   table.insert(activeModes, sk .. aTag)
  end
 end
 if Cfg.monsterFarmEnabled then table.insert(activeModes, "Monsters(" .. Cfg.selectedMonster .. "/" .. Cfg.monsterAttackMode .. ")") end
 if Cfg.rangedSphereEnabled then table.insert(activeModes, ("RangedSphere(%s@%dm%s)"):format(Cfg.rangedSphereTarget, tonumber(Cfg.rangedSphereStandoff) or 90, Cfg.rangedSphereSideTrain and "+FSW+MS+JP" or "")) end
 if Cfg.autoBasicQuests then table.insert(activeModes, "AutoMainQuest") end
 if Cfg.autoDailyQuests then table.insert(activeModes, "AutoDaily") end
 if Cfg.autoWeeklyQuests then table.insert(activeModes, "AutoWeekly") end
 local isActive = #activeModes > 0
 local activeStr = isActive and table.concat(activeModes, ", ") or "Idle"
 local serverAge = Fn.getServerAgeText()
 local serverFieldVal = serverAge
  and ("Players: %d · Age: %s\nJobId: `%s`"):format(#Svc.Players:GetPlayers(), serverAge, game.JobId)
  or ("Players: %d · JobId: `%s`"):format(#Svc.Players:GetPlayers(), game.JobId)
 local tokenRate = Fn.getTokenRateText()
 local tokensFieldVal = tokenRate and ("%s\n%s"):format(Fn.formatNum(tokens), tokenRate) or Fn.formatNum(tokens)
 local fields = {
  { name = "Body Toughness", value = fmtStatField("BT"), inline = true },
  { name = "Fist Strength", value = fmtStatField("FS"), inline = true },
  { name = "Psychic Power", value = fmtStatField("PP"), inline = true },
  { name = "Movement Speed", value = fmtStatField("MS"), inline = true },
  { name = "Jump Force", value = fmtStatField("JP"), inline = true },
  { name = "Tokens", value = tokensFieldVal, inline = true },
  { name = "Shards", value = ("%s\n+%s (%s) · %s/hr"):format(Fn.formatNum(shards), Fn.formatNum(stGained), winTag, Fn.formatNum(stHr)), inline = true },
  { name = "Time Alive (Rank Up)", value = aliveFieldVal, inline = true },
  { name = "Server", value = serverFieldVal, inline = true },
  { name = "Active Mode", value = (type(customNote) == "string" and customNote ~= "") and (activeStr .. " · " .. customNote) or activeStr, inline = false },
 }
 local upgSummary = Fn.formatUpgradeSummary(
  Cfg.autoUpgradeEnabled, Cfg.upgradeMode, Cfg.upgradeStats, State.upgradeMigrationPaused,
  Cfg.autoUpgradePartial, Cfg.autoUpgradePartialMinTokens, Cfg.autoUpgradePartialPct,
  Cfg.autoUpgradePartialCooldown, Cfg.upgradeMobMaxMult, Cfg.upgradeTokenReserve
 )
 if upgSummary then
  local _, _, progLine = Fn.getUpgradeTargetPreview()
  local val = progLine and (upgSummary .. "\n" .. progLine) or upgSummary
  table.insert(fields, { name = "Auto Upgrade", value = val, inline = false })
 end
 local guardTxt = Fn.getGuardianStatusText()
 if guardTxt then
  table.insert(fields, { name = "Guardian", value = guardTxt, inline = true })
 end
 if (State.diagCount or 0) > 0 and Fn.getDiagSummary then
  local dSum = Fn.getDiagSummary(5)
  if #dSum > 1000 then dSum = string.sub(dSum, 1, 997) .. "..." end
  table.insert(fields, { name = "Diagnostics", value = "```\n" .. dSum .. "\n```", inline = false })
 end
 return {
  title = ("SPTS %s Report - %s (Rank %d)"):format(winTag, LocalPlayer.DisplayName, alive.rank),
  color = Fn.pickTrackerEmbedColor(State.diagCount, State.resting, isActive),
  fields = fields,
  footer = { text = ("Window: %s %s · %s"):format(winTag, skipReset and "(snapshot)" or "(gains reset)", os.date("!UTC %Y-%m-%d %H:%M:%S")) },
 }
end
function Fn.sendDiscordWebhook(url, isManual, customNote, skipReset)
 if State.destroyed then return false, "Destroyed" end
 if not url or url == "" then return false, "No URL" end
 if State.webhookSendBusy then return false, "Send in progress" end
 local now = os.clock()
 if not isManual then
  if not State.tracksHydrated then return false, "Hydrating" end
  if (now - State.webhookStartedTick) < math.max(10, Cfg.webhookInterval - 2) then return false, "Warming up" end
  local anyTraining = Cfg.trainEnabled.BT or Cfg.trainEnabled.FS or Cfg.trainEnabled.PP
   or Cfg.trainEnabled.MS or Cfg.trainEnabled.JP or Cfg.monsterFarmEnabled or Cfg.rangedSphereEnabled or Cfg.autoBasicQuests or Cfg.autoDailyQuests or Cfg.autoWeeklyQuests
  if not anyTraining and not Fn.hasAnyTrackedGain() then return false, "Empty skipped" end
 end
 local windowSecs = math.max(1, now - (State.reportWindowStart or State.webhookStartedTick or now))
 local payload = { username = "SPTS Stat Tracker", embeds = { Fn.buildTrackerEmbed(customNote, windowSecs, skipReset) }, }
 State.webhookSendBusy = true
 local ok, msg = Fn.postWebhookPayload(url, payload, true)
 State.webhookSendBusy = false
 if ok and not skipReset and not State.destroyed then
  Fn.resetAllGainTracks(os.clock())
  if isManual then State.lastWebhookTick = os.clock() end
 end
 return ok, msg
end
function Fn.sendDiscordReply(title, description, color, attachButtons, forceControls)
 if type(Cfg.webhookUrl) ~= "string" or Cfg.webhookUrl == "" then return false, "No Webhook URL" end
 local embed = {
  title = title or "SPTS Hub",
  description = description or "",
  color = color or 3447003,
  footer = { text = LocalPlayer.DisplayName .. " | " .. os.date("!UTC %H:%M:%S") },
 }
 return Fn.postWebhookPayload(Cfg.webhookUrl, { username = "SPTS Remote", embeds = { embed }, }, attachButtons == true, forceControls == true)
end
function Fn.resolveDiscordMention()
 if type(Cfg.remoteOwnerId) == "string" and string.match(Cfg.remoteOwnerId, "^%d+$") then
  return ("<@%s>"):format(Cfg.remoteOwnerId), { users = { Cfg.remoteOwnerId } }
 end
 return "", { parse = {} }
end
function Fn.formatStatsSnapshot(tokens, shards)
 local t = tokens or Fn.getExtraStat({ "Token", "Tokens" })
 local s = shards or Fn.getExtraStat({ "Shards", "Shard" })
 return ("BT:%s | FS:%s | PP:%s | MS:%s | JP:%s\nTokens:%s | Shards:%s"):format(
  Fn.formatNum(Fn.getStatValue("BT")), Fn.formatNum(Fn.getStatValue("FS")),
  Fn.formatNum(Fn.getStatValue("PP")), Fn.formatNum(Fn.getStatValue("MS")),
  Fn.formatNum(Fn.getStatValue("JP")), Fn.formatNum(t), Fn.formatNum(s) )
end
function Fn.sendDisconnectLog(reasonText)
 if type(Cfg.webhookUrl) ~= "string" or Cfg.webhookUrl == "" then return false end
 local now = os.clock()
 if State.disconnectLogInFlight or (now - (State.lastDisconnectLogTick or 0)) < 15 then return false end
 State.disconnectLogInFlight = true
 local mentionText, allowedMentions = Fn.resolveDiscordMention()
 local alive = Fn.getAliveTimeInfo()
 local reasonClean = (type(reasonText) == "string" and reasonText ~= "") and reasonText or "Disconnected / Kicked"
 local payloadObj = {
  username = "SPTS Disconnect Alert",
  content = mentionText .. " Disconnected from SPTS!",
  allowed_mentions = allowedMentions,
  embeds = { {
   title = ("SPTS Disconnected - %s (Rank %d)"):format(LocalPlayer.DisplayName, alive.rank),
   description = ("Reason: `%s`"):format(reasonClean),
   color = 15158332,
   fields = {
    { name = "Auto Rejoin", value = Cfg.autoRejoinEnabled and "ON (Rejoining...)" or "OFF", inline = true },
    { name = "Time Alive", value = alive.aliveText, inline = true },
    { name = "Server JobId", value = ("`%s`"):format(tostring(game.JobId)), inline = true },
    { name = "Stats Snapshot", value = Fn.formatStatsSnapshot(), inline = false },
   },
   footer = { text = os.date("!UTC %Y-%m-%d %H:%M:%S") },
  } },
 }
 local okCall, okSend = pcall(Fn.postWebhookPayload, Cfg.webhookUrl, payloadObj, false)
 State.disconnectLogInFlight = false
 if okCall and okSend == true then State.lastDisconnectLogTick = os.clock() end
 return okCall and okSend == true
end
function Fn.sendJoinLog()
 if type(Cfg.webhookUrl) ~= "string" or Cfg.webhookUrl == "" then return false end
 if State.joinLogSent or State.joinLogInFlight or State.destroyed then return false end
 State.joinLogInFlight = true
 local alive = Fn.getAliveTimeInfo()
 local plrCount = #Svc.Players:GetPlayers()
 local maxPlrs = tonumber(Svc.Players.MaxPlayers) or 30
 local serverAge = Fn.getServerAgeText()
 local playersVal = serverAge and ("%d / %d · Age: %s"):format(plrCount, maxPlrs, serverAge) or ("%d / %d"):format(plrCount, maxPlrs)
 local hopStatus = Cfg.autoHopEnabled and "ON (>=5 hop, <=2 stay)" or "OFF"
 local payloadObj = {
  username = "SPTS Join Log",
  embeds = { {
   title = ("SPTS Joined - %s (Rank %d)"):format(LocalPlayer.DisplayName, alive.rank),
   color = 3066993,
   fields = {
    { name = "Players", value = playersVal, inline = true },
    { name = "Time Alive", value = alive.aliveText, inline = true },
    { name = "Auto Hop", value = hopStatus, inline = true },
    { name = "Server JobId", value = ("`%s`"):format(tostring(game.JobId)), inline = false },
    { name = "Stats Snapshot", value = Fn.formatStatsSnapshot(), inline = false },
   },
   footer = { text = os.date("!UTC %Y-%m-%d %H:%M:%S") },
  } },
 }
 local okCall, okSend = pcall(Fn.postWebhookPayload, Cfg.webhookUrl, payloadObj, false)
 State.joinLogInFlight = false
 if okCall and okSend then State.joinLogSent = true end
 return okCall and okSend == true
end
function Fn.sendRestartAlert(seconds, msgText)
 if State.destroyed or type(Cfg.webhookUrl) ~= "string" or Cfg.webhookUrl == "" then return false end
 local now = os.clock()
 if (now - (State.lastRestartWarnTick or 0)) < 120 then return false end
 State.lastRestartWarnTick = now
 local mentionText, allowedMentions = Fn.resolveDiscordMention()
 local alive = Fn.getAliveTimeInfo()
 local secs = math.max(0, math.floor((tonumber(seconds) or 0) + 0.5))
 local cdStr = ("%d:%02d"):format(math.floor(secs / 60), secs % 60)
 local body = (type(msgText) == "string" and msgText ~= "") and msgText or "Planned server restart"
 local payloadObj = {
  username = "SPTS Restart Alert",
  content = (mentionText ~= "" and (mentionText .. " ") or "") .. ("Server restart in %s!"):format(cdStr),
  allowed_mentions = allowedMentions,
  embeds = { {
   title = ("SPTS Server Restart Warning - %s (Rank %d)"):format(LocalPlayer.DisplayName, alive.rank),
   description = body,
   color = 15105570,
   fields = {
    { name = "Countdown", value = cdStr, inline = true },
    { name = "Auto Rejoin", value = Cfg.autoRejoinEnabled and "ON" or "OFF", inline = true },
    { name = "Server JobId", value = ("`%s`"):format(tostring(game.JobId)), inline = true },
    { name = "Stats Snapshot", value = Fn.formatStatsSnapshot(), inline = false },
   },
   footer = { text = os.date("!UTC %Y-%m-%d %H:%M:%S") },
  } },
 }
 local okCall, okSend = Fn.try("restart-alert", Fn.postWebhookPayload, Cfg.webhookUrl, payloadObj, false)
 return okCall and okSend == true
end
function Fn.syncAllGuiVisuals()
 if State.syncingGui or State.destroyed or not UI.rayfield then return end
 State.syncingGui = true
 Fn.try("ui-sync", function()
  local om = UI.optionMaps or {}
  if UI.trainToggles then
   for _, sk in ipairs(Const.STAT_KEYS) do
    local t = UI.trainToggles[sk]
    if t and type(t.Set) == "function" then t:Set(Cfg.trainEnabled[sk] == true) end
   end
  end
  if UI.areaDropdowns and om.zones then
   for _, sk in ipairs({ "BT", "FS", "PP" }) do
    local dd, spec = UI.areaDropdowns[sk], om.zones[sk]
    if dd and spec and type(dd.Set) == "function" then
     dd:Set({ spec.keyToLabel[Cfg.selectedArea[sk]] or spec.options[1] })
    end
   end
  end
  if UI.gearMultiDropdown and om.gear then
   UI.gearMultiDropdown:Set(Fn.flagsToOptionList(Cfg, om.gear))
  end
  if UI.restTrainDropdown then UI.restTrainDropdown:Set({ Cfg.restTrainStat or "None" }) end
  if UI.autoUpgradeToggle then UI.autoUpgradeToggle:Set(Cfg.autoUpgradeEnabled == true) end
  if UI.autoUpgradePartialToggle then UI.autoUpgradePartialToggle:Set(Cfg.autoUpgradePartial == true) end
  if UI.upgradePartialMinDropdown and om.upgradePartialMin then
   local pLbl = om.upgradePartialMin.pctToLabel[Cfg.autoUpgradePartialPct]
    or om.upgradePartialMin.keyToLabel[Cfg.autoUpgradePartialMinTokens]
    or "50K"
   UI.upgradePartialMinDropdown:Set({ pLbl })
  end
  if UI.upgradePartialCdDropdown and om.upgradePartialCd then
   UI.upgradePartialCdDropdown:Set({ om.upgradePartialCd.keyToLabel[Cfg.autoUpgradePartialCooldown] or "None" })
  end
  if UI.upgradeMobCapDropdown and om.upgradeMobCap then
   UI.upgradeMobCapDropdown:Set({ om.upgradeMobCap.keyToLabel[Cfg.upgradeMobMaxMult] or "Unlimited" })
  end
  if UI.upgradeReserveDropdown and om.upgradeReserve then
   UI.upgradeReserveDropdown:Set({ om.upgradeReserve.keyToLabel[Cfg.upgradeTokenReserve] or "None (0)" })
  end
  if UI.upgradeModeDropdown then UI.upgradeModeDropdown:Set({ Cfg.upgradeMode or "SmartAuto" }) end
  if UI.upgradeStatsDropdown and om.upgradeStats then
   UI.upgradeStatsDropdown:Set(Fn.flagsToOptionList(Cfg.upgradeStats, om.upgradeStats))
  end
  if UI.monsterToggle then UI.monsterToggle:Set(Cfg.monsterFarmEnabled == true) end
  if UI.monsterDropdown and om.monsters then
   UI.monsterDropdown:Set({ om.monsters.keyToLabel[Cfg.selectedMonster] or om.monsters.options[1] })
  end
  if UI.atkModeDropdown and om.atkMode then
   UI.atkModeDropdown:Set({ om.atkMode.keyToLabel[Cfg.monsterAttackMode] or om.atkMode.options[1] })
  end
  if UI.reqCheckToggle then UI.reqCheckToggle:Set(Cfg.monsterReqCheck == true) end
  if UI.specialSkillsToggle then UI.specialSkillsToggle:Set(Cfg.monsterSpecialSkills == true) end
  if UI.rangedSphereToggle then UI.rangedSphereToggle:Set(Cfg.rangedSphereEnabled == true) end
  if UI.rangedSphereTargetDropdown and om.sphereTarget then
   UI.rangedSphereTargetDropdown:Set({ om.sphereTarget.keyToLabel[Cfg.rangedSphereTarget] or om.sphereTarget.options[1] })
  end
  if UI.rangedSphereHoverSlider then
   UI.rangedSphereHoverSlider:Set(math.clamp(tonumber(Cfg.rangedSphereStandoff) or 90, 60, 150))
  end
  if UI.rangedSphereSideToggle then UI.rangedSphereSideToggle:Set(Cfg.rangedSphereSideTrain == true) end
  if UI.autoBasicQuestsToggle then UI.autoBasicQuestsToggle:Set(Cfg.autoBasicQuests == true) end
  if UI.autoDailyQuestsToggle then UI.autoDailyQuestsToggle:Set(Cfg.autoDailyQuests == true) end
  if UI.autoWeeklyQuestsToggle then UI.autoWeeklyQuestsToggle:Set(Cfg.autoWeeklyQuests == true) end
  if UI.dwSkipHardToggle then UI.dwSkipHardToggle:Set(Cfg.dwSkipHard == true) end
  if UI.autoClaimToggle then UI.autoClaimToggle:Set(Cfg.autoClaimEnabled == true) end
  if UI.claimFlagsDropdown and om.claimFlags then
   UI.claimFlagsDropdown:Set(Fn.flagsToOptionList(Cfg.claimFlags, om.claimFlags))
  end
  if UI.legitMqClaimToggle then UI.legitMqClaimToggle:Set(Cfg.legitMainQuestClaim == true) end
  if UI.shardPackDropdown and om.shardPack then
   UI.shardPackDropdown:Set({ om.shardPack.keyToLabel[Cfg.shardPackTier] or om.shardPack.options[1] })
  end
  if UI.shardBatchDropdown and Fn.buildShardBatchDropdownSpec then
   local bs = Fn.buildShardBatchDropdownSpec(Fn.getShardPackByKey(Cfg.shardPackTier))
   om.shardBatch = bs
   if type(UI.shardBatchDropdown.Refresh) == "function" then UI.shardBatchDropdown:Refresh(bs.options) end
   UI.shardBatchDropdown:Set({ bs.keyToLabel[Cfg.shardBatchKey] or bs.options[1] })
  end
  if UI.shardTargetDropdown and om.shardTarget then
   UI.shardTargetDropdown:Set({ om.shardTarget.keyToLabel[Cfg.shardTargetItem or ""] or om.shardTarget.options[1] })
  end
  if UI.autoCraftToggle then UI.autoCraftToggle:Set(Cfg.autoCraftShards == true) end
  if UI.autoEquipBestToggle then UI.autoEquipBestToggle:Set(Cfg.autoEquipBest == true) end
  if UI.gotoStartBtn then
   local gTxt = (State.goToTarget ~= nil) and "Cancel Travel" or "Travel to Destination"
   if State.lastGoToBtnText ~= gTxt then
    State.lastGoToBtnText = gTxt
    UI.gotoStartBtn:Set(gTxt)
   end
  end
  if UI.espToggle then UI.espToggle:Set(Cfg.espEnabled == true) end
  if UI.espLayersDropdown and om.espLayers then
   UI.espLayersDropdown:Set(Fn.flagsToOptionList(Cfg, om.espLayers))
  end
  if UI.espStyleDropdown and om.espStyle then
   UI.espStyleDropdown:Set({ om.espStyle.keyToLabel[Cfg.espStyle] or om.espStyle.options[1] })
  end
  if UI.espMaxDistDropdown and om.espMaxDist then
   UI.espMaxDistDropdown:Set({ om.espMaxDist.keyToLabel[tonumber(Cfg.espMaxDist) or 0] or om.espMaxDist.options[1] })
  end
  if UI.espRadarModeDropdown and om.espRadarMode then
   UI.espRadarModeDropdown:Set({ om.espRadarMode.keyToLabel[Cfg.espRadarMode] or om.espRadarMode.options[1] })
  end
  if UI.autoHopToggle then UI.autoHopToggle:Set(Cfg.autoHopEnabled == true) end
  if UI.antiAfkToggle then UI.antiAfkToggle:Set(Cfg.antiAfkEnabled == true) end
  if UI.autoRejoinToggle then UI.autoRejoinToggle:Set(Cfg.autoRejoinEnabled == true) end
  if UI.keepTpToggle then UI.keepTpToggle:Set(Cfg.keepOnTeleport == true) end
  if UI.noclipToggle then UI.noclipToggle:Set(Cfg.noclipEnabled == true) end
  if UI.lowGfxToggle then UI.lowGfxToggle:Set(Cfg.lowGfxEnabled == true) end
  if UI.whIntervalDropdown and om.whInterval then
   UI.whIntervalDropdown:Set({ om.whInterval.keyToLabel[tonumber(Cfg.webhookInterval) or 60] or om.whInterval.options[1] })
  end
  if UI.remoteCmdToggle then UI.remoteCmdToggle:Set(Cfg.remoteCmdEnabled == true) end
 end)
 State.syncingGui = false
 if UI.updateDashboard then UI.updateDashboard() end
 if UI.updateMiscHint then UI.updateMiscHint() end
 if UI.updateWebhookStatus then UI.updateWebhookStatus() end
end
-- Section: 13-remote-chat - remote command parsing and ntfy command polling
function Fn.handleRemoteCommand(rawText, authorName)
 if State.destroyed then return false, "Destroyed" end
 if type(rawText) ~= "string" then return false, "Empty command" end
 local trimmed = string.match(rawText, "^%s*(.-)%s*$") or ""
 if trimmed == "" then return false, "Empty command" end
 if string.sub(trimmed, 1, 1) ~= "!" then trimmed = "!" .. trimmed end
 local args = {}
 for tok in string.gmatch(trimmed, "%S+") do table.insert(args, tok) end
 local cmd = string.lower(string.sub(args[1] or "", 2))
 local arg1 = args[2] and string.lower(args[2]) or nil
 local rest = (#args >= 2) and string.lower(table.concat(args, " ", 2)) or ""
 local toggleCmds = {
  bt = true, fs = true, pp = true, ms = true, jp = true,
  monsters = true, farm = true, rsphere = true, spherefarm = true, fsweights = true, fsw = true, reqcheck = true, safety = true,
  quests = true, basicquests = true, daily = true, dailyquests = true, weekly = true, weeklyquests = true, claim = true, autoclaim = true, legitclaim = true,
  upgrade = true, autoupgrade = true, upgpartial = true, partialupgrade = true, craft = true, autocraft = true,
  equipbest = true, autohop = true, antiafk = true, afk = true,
  noclip = true, lowgfx = true, fps = true, esp = true,
 }
 if toggleCmds[cmd] and arg1 ~= nil and arg1 ~= "on" and arg1 ~= "off" and arg1 ~= "true" and arg1 ~= "false"
  and arg1 ~= "1" and arg1 ~= "0" and arg1 ~= "start" and arg1 ~= "stop" then
  Fn.sendDiscordReply("SPTS Remote Error", ("Use `!%s <on|off>`"):format(cmd), 15158332)
  return false, "Invalid toggle argument"
 end
 local function parseToggle(curVal, tok)
  if tok == "on" or tok == "true" or tok == "1" or tok == "start" then return true end
  if tok == "off" or tok == "false" or tok == "0" or tok == "stop" then return false end
  return not curVal
 end
 local summary = nil
 if cmd == "help" or cmd == "controls" or cmd == "panel" then
  summary = table.concat({
   "`!status` `!stop` `!claimnow` `!hop` `!rejoin` `!reset` `!diag`",
   "`!bt` `!fs` `!pp` `!ms` `!jp` `!monsters` `!rsphere` `!quests` `!daily` `!weekly` `!upgrade` `!craft` `!esp`",
   "`!claim` `!legitclaim` `!equipbest` `!upgstat <bt|fs|pp|ms|jp|all|none>` `!upgpartial` `!upgmin` `!upgpct` `!upgcd` `!upgmobcap` `!upgreserve`",
   "`!menu <bt|fs|pp|monsters|shards>` | `!area <bt|fs|pp> <zone|auto|weights|none>`",
   "`!monster <autobest|quest|name>` `!attack <auto|both|pp|fs>` `!reqcheck`",
   "`!pack <1..10>` `!batch <1x|3x|9x>` `!crafttarget <item|none>` `!espstyle [compact|detailed]` `!rest <none|fs|pp|ms|jp>`",
  }, "\n")
  return Fn.sendDiscordReply("SPTS Remote Controls", summary, 5793266, true, true)
 elseif cmd == "menu" or cmd == "select" or cmd == "areas" then
  local kind = arg1 or "bt"
  return Fn.sendRemoteSelectorMenu(kind)
 elseif cmd == "status" then
  local statusTxt = (UI.statusLabel and UI.statusLabel.Text) or "Status: Unknown"
  if type(Cfg.webhookUrl) == "string" and Cfg.webhookUrl ~= "" then
   local ok, msg = Fn.sendDiscordWebhook(Cfg.webhookUrl, true, statusTxt, true)
   if not ok and msg == "Send in progress" then task.wait(0.25); ok, msg = Fn.sendDiscordWebhook(Cfg.webhookUrl, true, statusTxt, true) end
   return ok, msg
  end
  return false, "No Webhook URL"
 elseif cmd == "diag" or cmd == "diagnostics" then
  summary = Fn.getDiagSummary(5)
 elseif cmd == "bt" or cmd == "fs" or cmd == "pp" or cmd == "ms" or cmd == "jp" then
  local sk = string.upper(cmd)
  local nv = parseToggle(Cfg.trainEnabled[sk], arg1)
  Cfg.trainEnabled[sk] = nv
  if nv then
   Fn.cancelGoTo()
   if sk == "BT" then
    Fn.stopSoulAttack()
    Fn.onEnterBtTraining()
   elseif not Cfg.trainEnabled.BT and (State.resting or State.chainEquipped or State.activeChainTier > 0 or select(2, Fn.findTool("BTWeight"))) then
    Fn.onLeaveBtTraining(sk)
   end
   Fn.scanAllLocations()
  elseif sk == "BT" then
   local nextNonBt = Cfg.trainEnabled.FS and "FS" or (Cfg.trainEnabled.PP and "PP" or (Cfg.trainEnabled.MS and "MS" or (Cfg.trainEnabled.JP and "JP" or (Cfg.monsterFarmEnabled and "Monster" or (Cfg.rangedSphereEnabled and "Sphere" or nil)))))
   Fn.onLeaveBtTraining(nextNonBt)
   Fn.clearRestIfIdle()
  elseif sk == "PP" then
   Fn.clearRestIfIdle()
   Fn.stopMeditation()
  elseif sk == "FS" then
   Fn.clearRestIfIdle()
   Fn.unequipFistWeights()
   Fn.unequipToolsIfHolding({ "Fist Training", "Fist Training2" })
  else
   Fn.clearRestIfIdle()
   if not Cfg.trainEnabled.MS and not Cfg.trainEnabled.JP then Fn.unequipWeights() end
  end
  summary = ("Training `%s` -> **%s**"):format(sk, nv and "ON" or "OFF")
 elseif cmd == "monsters" or cmd == "farm" then
  local nv = parseToggle(Cfg.monsterFarmEnabled, arg1)
  Cfg.monsterFarmEnabled = nv
  if nv then
   Fn.cancelGoTo()
   Cfg.trainEnabled.BT = false
   Cfg.rangedSphereEnabled = false
   State.rangedSphereAtPerch = false
   Fn.onLeaveBtTraining("Monster")
   Fn.unequipToolsIfHolding({ "Push Up" })
  else
   Fn.clearRestIfIdle()
   Fn.stopSoulAttack()
  end
  summary = ("Monster Farm -> **%s**"):format(nv and "ON" or "OFF")
 elseif cmd == "rsphere" or cmd == "spherefarm" then
  local spTargets = { both = "Both", t7t8 = "Both", t7 = "T7", t8 = "T8", t9t10 = "T9T10", t9 = "T9", t10 = "T10" }
  local pickedTgt = arg1 and spTargets[arg1] or nil
  local nv
  if pickedTgt then
   Cfg.rangedSphereTarget = pickedTgt
   nv = true
  else
   nv = parseToggle(Cfg.rangedSphereEnabled, arg1)
  end
  Cfg.rangedSphereEnabled = nv
  if nv then
   Fn.cancelGoTo()
   Cfg.monsterFarmEnabled = false
   Cfg.trainEnabled.BT = false
   Fn.onLeaveBtTraining("Sphere")
   Fn.stopSoulAttack()
   Fn.unequipToolsIfHolding({ "Push Up" })
  else
   State.rangedSphereAtPerch = false
   Fn.clearRestIfIdle()
   Fn.unequipFistWeights()
  end
  summary = ("Ranged Sphere (%s) -> **%s**"):format(Cfg.rangedSphereTarget, nv and "ON" or "OFF")
 elseif cmd == "attack" then
  local map = { auto = "Auto", both = "Both", pp = "SoulAttack", soul = "SoulAttack", soulattack = "SoulAttack", fs = "EnergySphere", sphere = "EnergySphere", energysphere = "EnergySphere" }
  local pick = arg1 and map[arg1] or nil
  if not pick then
   Fn.sendDiscordReply("SPTS Remote Error", "Use `!attack <auto|both|pp|fs>`", 15158332)
   return false, "Invalid attack mode"
  end
  Cfg.monsterAttackMode = pick
  summary = ("Monster Attack Mode -> **%s**"):format(pick)
 elseif cmd == "area" then
  local sk = arg1 and string.upper(arg1) or ""
  local q = (#args >= 3) and string.lower(table.concat(args, " ", 3)) or ""
  if (sk ~= "BT" and sk ~= "FS" and sk ~= "PP") or q == "" then
   Fn.sendDiscordReply("SPTS Remote Error", "Use `!area <bt|fs|pp> <none|zone|auto|pinned>`", 15158332)
   return false, "Invalid area args"
  end
  if q == "none" or q == "basic" then
   Cfg.selectedArea[sk] = "None"
   if sk == "BT" then Fn.resetBtFallback() else State.adaptivePenalty[sk] = 0 end
   summary = ("Area `%s` -> **None (Basic)**"):format(sk)
  elseif sk == "FS" and (q == "weights" or q == "fsweights" or q == "weight" or q == "fistweights") then
   Cfg.selectedArea.FS = "FSWeights"
   summary = "Area `FS` -> **Fist Weights (Anywhere)**"
  elseif q == "auto" or q == "autochain" or q == "autobest" then
   Cfg.selectedArea[sk] = (sk == "BT") and "AutoChain" or "AutoBest"
   if sk == "BT" then Fn.resetBtFallback() else State.adaptivePenalty[sk] = 0 end
   summary = ("Area `%s` -> **%s**"):format(sk, Cfg.selectedArea[sk])
  elseif q == "pinned" or q == "pin" then
   local _, _, root = Fn.getCharParts()
   if not root then
    Fn.sendDiscordReply("SPTS Remote Error", "No character to pin", 15158332)
    return false, "No character to pin"
   end
   Cfg.selectedArea[sk] = "Pinned"
   Fn.setPinnedPos(sk, root.Position)
   summary = ("Area `%s` -> **Pinned**"):format(sk)
  else
   local foundZone = nil
   local matches = {}
   for _, z in ipairs(Const.STAT_CONFIGS[sk].zones) do
    if string.lower(z.name) == q or string.lower(z.key) == q then
     foundZone = z
     matches = { z }
     break
    elseif string.find(string.lower(z.name), q, 1, true) or string.find(string.lower(z.key), q, 1, true) then
     table.insert(matches, z)
    end
   end
   if not foundZone and #matches == 1 then
    foundZone = matches[1]
   elseif not foundZone and #matches > 1 then
    local names = {}
    for _, z in ipairs(matches) do table.insert(names, z.name) end
    Fn.sendDiscordReply("SPTS Remote Error", ("Ambiguous `%s` zone `%s`: %s"):format(sk, q, table.concat(names, ", ")), 15158332)
    return false, "Ambiguous zone"
   end
   if not foundZone then
    Fn.sendDiscordReply("SPTS Remote Error", ("No `%s` zone matched `%s`"):format(sk, q), 15158332)
    return false, "Zone not found"
   end
   Cfg.selectedArea[sk] = foundZone.key
   if sk == "BT" then Fn.resetBtFallback() else State.adaptivePenalty[sk] = 0 end
   summary = ("Area `%s` -> **%s**"):format(sk, foundZone.name)
  end
 elseif cmd == "goto" then
  if rest == "" or rest == "cancel" or rest == "stop" then
   Fn.cancelGoTo()
   summary = "Cancelled GoTo movement"
  else
   Fn.scanAllLocations()
   local targetPos, targetName = nil, nil
   local gotoMatches = {}
   for _, sp in ipairs(Const.SPECIAL_LOCATIONS) do
    local spPos = State.discoveredSpecials[sp.key]
    if spPos then
     if string.lower(sp.name) == rest or string.lower(sp.key) == rest then
      gotoMatches = { { pos = spPos, name = sp.name } }
      break
     elseif string.find(string.lower(sp.name), rest, 1, true) or string.find(string.lower(sp.key), rest, 1, true) then
      table.insert(gotoMatches, { pos = spPos, name = sp.name })
     end
    end
   end
   if #gotoMatches == 0 then
    for _, sKey in ipairs({ "BT", "FS", "PP" }) do
     for idx, z in ipairs(Const.STAT_CONFIGS[sKey].zones) do
      if State.discoveredZones[sKey][idx] and (string.find(string.lower(z.name), rest, 1, true) or string.find(string.lower(z.key), rest, 1, true)) then
       table.insert(gotoMatches, { pos = State.discoveredZones[sKey][idx], name = z.name })
      end
     end
    end
   end
   if #gotoMatches > 1 then
    local names = {}
    for _, m in ipairs(gotoMatches) do table.insert(names, m.name) end
    Fn.sendDiscordReply("SPTS Remote Error", ("Ambiguous location `%s`: %s"):format(rest, table.concat(names, ", ")), 15158332)
    return false, "Ambiguous location"
   elseif #gotoMatches == 1 then
    targetPos = gotoMatches[1].pos
    targetName = gotoMatches[1].name
   end
   if not targetPos then
    Fn.sendDiscordReply("SPTS Remote Error", ("No location matched `%s`"):format(rest), 15158332)
    return false, "Location not found"
   end
   State.goToTarget = { pos = targetPos, name = targetName }
   summary = ("Floating to **%s**"):format(targetName)
  end
 elseif cmd == "fsweights" or cmd == "fsw" then
  Cfg.autoEquipFistWeights = parseToggle(Cfg.autoEquipFistWeights, arg1)
  if not Cfg.autoEquipFistWeights then Fn.unequipFistWeights() end
  summary = ("Auto FS Weights -> **%s**"):format(Cfg.autoEquipFistWeights and "ON" or "OFF")
 elseif cmd == "quests" or cmd == "basicquests" then
  Cfg.autoBasicQuests = parseToggle(Cfg.autoBasicQuests, arg1)
  if Cfg.autoBasicQuests then
   Fn.cancelGoTo(); Fn.stopSoulAttack()
  else
   local nextNonBt = Cfg.trainEnabled.FS and "FS" or (Cfg.trainEnabled.PP and "PP" or (Cfg.trainEnabled.MS and "MS" or (Cfg.trainEnabled.JP and "JP" or (Cfg.monsterFarmEnabled and "Monster" or (Cfg.rangedSphereEnabled and "Sphere" or nil)))))
   if not Cfg.trainEnabled.BT and not Cfg.autoDailyQuests and not Cfg.autoWeeklyQuests then Fn.onLeaveBtTraining(nextNonBt) end
   Fn.clearRestIfIdle()
   if not Cfg.trainEnabled.MS and not Cfg.trainEnabled.JP then Fn.unequipWeights() end
  end
  summary = ("Auto Main Quest -> **%s**"):format(Cfg.autoBasicQuests and "ON" or "OFF")
 elseif cmd == "daily" or cmd == "dailyquests" then
  Cfg.autoDailyQuests = parseToggle(Cfg.autoDailyQuests, arg1)
  if Cfg.autoDailyQuests then
   Fn.cancelGoTo(); Fn.stopSoulAttack(); Fn.scanAllLocations()
  else
   Fn.clearRestIfIdle()
   if not Cfg.trainEnabled.BT and not Cfg.autoBasicQuests and not Cfg.autoDailyQuests and not Cfg.autoWeeklyQuests then
    local nextNonBt = Cfg.trainEnabled.FS and "FS" or (Cfg.trainEnabled.PP and "PP" or (Cfg.trainEnabled.MS and "MS" or (Cfg.trainEnabled.JP and "JP" or (Cfg.monsterFarmEnabled and "Monster" or (Cfg.rangedSphereEnabled and "Sphere" or nil)))))
    Fn.onLeaveBtTraining(nextNonBt)
   end
   if not Cfg.trainEnabled.FS and not Cfg.rangedSphereEnabled and not Cfg.autoBasicQuests and not Cfg.autoDailyQuests and not Cfg.autoWeeklyQuests then Fn.unequipFistWeights() end
   if not Cfg.trainEnabled.MS and not Cfg.trainEnabled.JP and not Cfg.autoBasicQuests and not Cfg.autoDailyQuests and not Cfg.autoWeeklyQuests then Fn.unequipWeights() end
  end
  summary = ("Auto Daily Quests -> **%s**"):format(Cfg.autoDailyQuests and "ON" or "OFF")
 elseif cmd == "weekly" or cmd == "weeklyquests" then
  Cfg.autoWeeklyQuests = parseToggle(Cfg.autoWeeklyQuests, arg1)
  if Cfg.autoWeeklyQuests then
   Fn.cancelGoTo(); Fn.stopSoulAttack(); Fn.scanAllLocations()
  else
   Fn.clearRestIfIdle()
   if not Cfg.trainEnabled.BT and not Cfg.autoBasicQuests and not Cfg.autoDailyQuests and not Cfg.autoWeeklyQuests then
    local nextNonBt = Cfg.trainEnabled.FS and "FS" or (Cfg.trainEnabled.PP and "PP" or (Cfg.trainEnabled.MS and "MS" or (Cfg.trainEnabled.JP and "JP" or (Cfg.monsterFarmEnabled and "Monster" or (Cfg.rangedSphereEnabled and "Sphere" or nil)))))
    Fn.onLeaveBtTraining(nextNonBt)
   end
   if not Cfg.trainEnabled.FS and not Cfg.rangedSphereEnabled and not Cfg.autoBasicQuests and not Cfg.autoDailyQuests and not Cfg.autoWeeklyQuests then Fn.unequipFistWeights() end
   if not Cfg.trainEnabled.MS and not Cfg.trainEnabled.JP and not Cfg.autoBasicQuests and not Cfg.autoDailyQuests and not Cfg.autoWeeklyQuests then Fn.unequipWeights() end
  end
  summary = ("Auto Weekly Quests -> **%s**"):format(Cfg.autoWeeklyQuests and "ON" or "OFF")
 elseif cmd == "legitclaim" then
  Cfg.legitMainQuestClaim = parseToggle(Cfg.legitMainQuestClaim, arg1)
  summary = ("Legit MQ Claim -> **%s**"):format(Cfg.legitMainQuestClaim and "ON" or "OFF")
 elseif cmd == "claimnow" then
  local cnt = Fn.claimEnabledRewards() or 0
  summary = ("Claimed **%d** quest/reward action(s)"):format(cnt)
 elseif cmd == "claim" or cmd == "autoclaim" then
  Cfg.autoClaimEnabled = parseToggle(Cfg.autoClaimEnabled, arg1)
  summary = ("Auto Claim -> **%s**"):format(Cfg.autoClaimEnabled and "ON" or "OFF")
 elseif cmd == "monster" or cmd == "target" then
  if rest == "" then
   Fn.sendDiscordReply("SPTS Remote Error", "Use `!monster <autobest|quest|Bully..Overlord>`", 15158332)
   return false, "Missing monster"
  end
  if rest == "autobest" or rest == "best" or rest == "auto" or rest == "all" then
   Cfg.selectedMonster = "AutoBest"
  elseif rest == "quest" or rest == "activequest" then
   Cfg.selectedMonster = "ActiveQuest"
  else
   local picked = nil
   for _, m in ipairs(Const.MONSTER_LIST) do
    if string.lower(m.name) == rest or string.lower(m.key) == rest or tostring(m.id) == rest then
     picked = m.name; break
    end
   end
   if not picked then
    Fn.sendDiscordReply("SPTS Remote Error", ("Unknown monster `%s`"):format(rest), 15158332)
    return false, "Unknown monster"
   end
   Cfg.selectedMonster = picked
  end
  summary = ("Monster Target -> **%s**"):format(Cfg.selectedMonster)
 elseif cmd == "reqcheck" or cmd == "safety" then
  Cfg.monsterReqCheck = parseToggle(Cfg.monsterReqCheck, arg1)
  summary = ("Monster Safety Check -> **%s**"):format(Cfg.monsterReqCheck and "ON" or "OFF")
 elseif cmd == "pack" or cmd == "shardpack" then
  local n = arg1 and tonumber(string.match(arg1, "(%d+)"))
  if not n or n < 1 or n > #Const.SHARD_PACK_TIERS then
   Fn.sendDiscordReply("SPTS Remote Error", "Use `!pack <1..10>`", 15158332)
   return false, "Invalid pack"
  end
  Cfg.shardPackTier = "Pack" .. tostring(math.floor(n))
  summary = ("Shard Pack -> **%s**"):format(Fn.getShardPackByKey(Cfg.shardPackTier).name)
 elseif cmd == "batch" then
  local bMap = { ["1"] = "1x", ["1x"] = "1x", ["3"] = "3x", ["3x"] = "3x", ["9"] = "9x", ["9x"] = "9x" }
  local picked = arg1 and bMap[arg1]
  if not picked then
   Fn.sendDiscordReply("SPTS Remote Error", "Use `!batch <1x|3x|9x>`", 15158332)
   return false, "Invalid batch"
  end
  Cfg.shardBatchKey = picked
  summary = ("Shard Batch -> **%s**"):format(picked)
 elseif cmd == "upgrademode" or cmd == "upgmode" then
  local uMap = { smart = "SmartAuto", smartauto = "SmartAuto", auto = "SmartAuto", active = "ActiveStat", activestat = "ActiveStat", bt = "BT", fs = "FS", pp = "PP", ms = "MS", jp = "JP" }
  local picked = arg1 and uMap[arg1]
  if not picked then
   Fn.sendDiscordReply("SPTS Remote Error", "Use `!upgrademode <smartauto|activestat|bt|fs|pp|ms|jp>`", 15158332)
   return false, "Invalid upgrade mode"
  end
  Cfg.upgradeMode = picked
  summary = ("Upgrade Priority -> **%s**"):format(picked)
 elseif cmd == "rest" or cmd == "btrest" then
  local rMap = { none = "None", off = "None", fs = "FS", pp = "PP", ms = "MS", jp = "JP" }
  local picked = arg1 and rMap[arg1]
  if not picked then
   Fn.sendDiscordReply("SPTS Remote Error", "Use `!rest <none|fs|pp|ms|jp>`", 15158332)
   return false, "Invalid rest stat"
  end
  Cfg.restTrainStat = picked
  summary = ("BT Rest Training -> **%s**"):format(picked)
 elseif cmd == "upgstat" or cmd == "upgradestat" then
  local arg2 = args[3] and string.lower(args[3]) or nil
  local validToggle = { on = true, off = true, ["true"] = true, ["false"] = true, ["1"] = true, ["0"] = true, start = true, stop = true }
  if arg1 == "all" or arg1 == "none" then
   local flag = (arg1 == "all")
   for _, sk in ipairs(Const.STAT_KEYS) do Cfg.upgradeStats[sk] = flag end
   State.upgradeMigrationPaused = false
   summary = ("Upgrade Stats -> **%s**"):format(Fn.formatCheckedUpgradeStats(Cfg.upgradeStats))
  else
   local sk = arg1 and string.upper(arg1) or ""
   if Cfg.upgradeStats[sk] == nil or (arg2 ~= nil and not validToggle[arg2]) then
    Fn.sendDiscordReply("SPTS Remote Error", "Use `!upgstat <bt|fs|pp|ms|jp|all|none> [on|off]`", 15158332)
    return false, "Invalid upgrade stat"
   end
   local nv = parseToggle(Cfg.upgradeStats[sk] == true, arg2)
   Cfg.upgradeStats[sk] = nv
   State.upgradeMigrationPaused = false
   summary = ("Upgrade Stat `%s` -> **%s** (Checked: %s)"):format(sk, nv and "ON" or "OFF", Fn.formatCheckedUpgradeStats(Cfg.upgradeStats))
  end
 elseif cmd == "upgrade" or cmd == "autoupgrade" then
  Cfg.autoUpgradeEnabled = parseToggle(Cfg.autoUpgradeEnabled, arg1)
  State.upgradeMigrationPaused = false
  summary = ("Auto Upgrade -> **%s**"):format(Cfg.autoUpgradeEnabled and "ON" or "OFF")
 elseif cmd == "upgpartial" or cmd == "partialupgrade" then
  Cfg.autoUpgradePartial = parseToggle(Cfg.autoUpgradePartial, arg1)
  summary = ("Partial-Pay Upgrades -> **%s** (Min: %s)"):format(Cfg.autoUpgradePartial and "ON" or "OFF", Fn.formatNum(Cfg.autoUpgradePartialMinTokens))
 elseif cmd == "upgmin" then
  local parsed = arg1 and Fn.parseStatText(arg1) or nil
  if not parsed or parsed <= 0 then
   Fn.sendDiscordReply("SPTS Remote Error", "Use `!upgmin <amount>` (e.g. `10k`, `50k`, `250k`, `1m`)", 15158332)
   return false, "Invalid min tokens"
  end
  Cfg.autoUpgradePartialPct = 0
  Cfg.autoUpgradePartialMinTokens = math.clamp(math.floor(parsed + 0.5), 1000, 100000000)
  summary = ("Partial-Pay Min Tokens -> **%s**"):format(Fn.formatNum(Cfg.autoUpgradePartialMinTokens))
 elseif cmd == "upgpct" then
  local pct = tonumber(arg1)
  if not pct or pct < 0 or pct > 50 then
   Fn.sendDiscordReply("SPTS Remote Error", "Use `!upgpct <0..50>` (0 = fixed token threshold)", 15158332)
   return false, "Invalid partial percent"
  end
  Cfg.autoUpgradePartialPct = math.floor(pct + 0.5)
  summary = ("Partial-Pay Tier %% -> **%s**"):format(Cfg.autoUpgradePartialPct > 0 and (Cfg.autoUpgradePartialPct .. "%") or "Fixed Tokens")
 elseif cmd == "upgcd" then
  local cd = tonumber(arg1)
  if not cd or cd < 0 or cd > 3600 then
   Fn.sendDiscordReply("SPTS Remote Error", "Use `!upgcd <seconds>` (0..3600)", 15158332)
   return false, "Invalid partial cooldown"
  end
  Cfg.autoUpgradePartialCooldown = math.floor(cd + 0.5)
  summary = ("Partial-Pay Cooldown -> **%ds**"):format(Cfg.autoUpgradePartialCooldown)
 elseif cmd == "upgmobcap" then
  local cap = tonumber(arg1)
  if not cap or cap < 0 then
   Fn.sendDiscordReply("SPTS Remote Error", "Use `!upgmobcap <0|64|128|256|1024|4096>`", 15158332)
   return false, "Invalid mob cap"
  end
  Cfg.upgradeMobMaxMult = math.floor(cap + 0.5)
  summary = ("MS/JP Max Multiplier -> **%s**"):format(Cfg.upgradeMobMaxMult > 0 and ("x" .. Cfg.upgradeMobMaxMult) or "Unlimited")
 elseif cmd == "upgreserve" then
  local resVal = (arg1 == "0" or arg1 == "none" or arg1 == "off") and 0 or (arg1 and Fn.parseStatText(arg1) or nil)
  if resVal == nil or resVal < 0 then
   Fn.sendDiscordReply("SPTS Remote Error", "Use `!upgreserve <0|100k|500k|1m|5m|10m>`", 15158332)
   return false, "Invalid reserve"
  end
  Cfg.upgradeTokenReserve = math.clamp(math.floor(resVal + 0.5), 0, 1e12)
  summary = ("Token Reserve -> **%s**%s"):format(
   Cfg.upgradeTokenReserve > 0 and Fn.formatNum(Cfg.upgradeTokenReserve) or "None (0)",
   Cfg.upgradeTokenReserve > 0 and " (partial-pay paused)" or ""
  )
 elseif cmd == "craft" or cmd == "autocraft" then
  Cfg.autoCraftShards = parseToggle(Cfg.autoCraftShards, arg1)
  if Cfg.autoCraftShards then Fn.captureCraftTargetBaseline() else State.craftTargetBaseline = nil end
  summary = ("Auto Craft Shards -> **%s**"):format(Cfg.autoCraftShards and "ON" or "OFF")
 elseif cmd == "crafttarget" or cmd == "targetitem" then
  if rest == "" or rest == "none" or rest == "off" or rest == "clear" or rest == "continuous" then
   Cfg.shardTargetItem = ""
   State.craftTargetBaseline = nil
   summary = "Craft Target -> **Continuous (no limit)**"
  else
   local ic = Fn.getItemConfig()
   local cfgItems = (ic and type(ic.Items) == "table") and ic.Items or {}
   local foundKey, foundName = nil, nil
   for k, meta in pairs(cfgItems) do
    local kl = string.lower(tostring(k))
    local nl = (type(meta) == "table" and type(meta.Name) == "string") and string.lower(meta.Name) or ""
    if kl == rest or nl == rest then
     foundKey = tostring(k)
     foundName = (type(meta) == "table" and type(meta.Name) == "string" and meta.Name ~= "") and meta.Name or foundKey
     break
    elseif not foundKey and (string.find(nl, rest, 1, true) or string.find(kl, rest, 1, true)) then
     foundKey = tostring(k)
     foundName = (type(meta) == "table" and type(meta.Name) == "string" and meta.Name ~= "") and meta.Name or foundKey
    end
   end
   if not foundKey then
    Fn.sendDiscordReply("SPTS Remote Error", ("No item matched `%s`"):format(rest), 15158332)
    return false, "Item not found"
   end
   Cfg.shardTargetItem = foundKey
   Fn.captureCraftTargetBaseline()
   summary = ("Craft Target -> **%s** (`%s`)"):format(foundName, foundKey)
  end
 elseif cmd == "espstyle" then
  if arg1 == "compact" or arg1 == "lod" or arg1 == "calm" then Cfg.espStyle = "Compact"
  elseif arg1 == "detailed" or arg1 == "full" then Cfg.espStyle = "Detailed"
  else Cfg.espStyle = Fn.nextEspStyle(Cfg.espStyle) end
  summary = ("ESP Style -> **%s**"):format(Cfg.espStyle)
 elseif cmd == "equipbest" then
  Cfg.autoEquipBest = parseToggle(Cfg.autoEquipBest, arg1)
  if Cfg.autoEquipBest then Fn.equipBestEquipment() end
  summary = ("Auto Equip Best -> **%s**"):format(Cfg.autoEquipBest and "ON" or "OFF")
 elseif cmd == "autohop" then
  Cfg.autoHopEnabled = parseToggle(Cfg.autoHopEnabled, arg1)
  if not Cfg.autoHopEnabled and State.hopping and not State.hopIsManual then
   Fn.cancelServerHop()
  elseif Cfg.autoHopEnabled and #Svc.Players:GetPlayers() >= Fn.getAutoHopThreshold() and not State.hopping then
   Fn.startServerHop()
  end
  summary = ("Auto Hop -> **%s**"):format(Cfg.autoHopEnabled and "ON" or "OFF")
 elseif cmd == "antiafk" or cmd == "afk" then
  Cfg.antiAfkEnabled = parseToggle(Cfg.antiAfkEnabled, arg1)
  if Fn.applyAntiAfkState then Fn.applyAntiAfkState(Cfg.antiAfkEnabled) end
  if Cfg.antiAfkEnabled and Fn.pulseAntiAfk then Fn.pulseAntiAfk("Command") end
  summary = ("Anti-AFK -> **%s**"):format(Cfg.antiAfkEnabled and "ON" or "OFF")
 elseif cmd == "noclip" then
  Cfg.noclipEnabled = parseToggle(Cfg.noclipEnabled, arg1)
  State.manualNoclipActive = Cfg.noclipEnabled
  if not Cfg.noclipEnabled then
   local c = LocalPlayer and LocalPlayer.Character
   Fn.setCharNoclip(c, false)
  end
  summary = ("Noclip -> **%s**"):format(Cfg.noclipEnabled and "ON" or "OFF")
 elseif cmd == "lowgfx" or cmd == "fps" then
  Cfg.lowGfxEnabled = parseToggle(Cfg.lowGfxEnabled, arg1)
  if Fn.applyLowGfx then Fn.applyLowGfx(Cfg.lowGfxEnabled) end
  summary = ("Low GFX -> **%s**"):format(Cfg.lowGfxEnabled and "ON" or "OFF")
 elseif cmd == "reset" then
  if Fn.resetCharacter then Fn.resetCharacter() end
  summary = "Resetting character"
 elseif cmd == "esp" then
  Cfg.espEnabled = parseToggle(Cfg.espEnabled, arg1)
  if not Cfg.espEnabled then Fn.clearAllEsp() end
  summary = ("Player ESP -> **%s**"):format(Cfg.espEnabled and "ON" or "OFF")
 elseif cmd == "gui" then
  local show
  if arg1 == "show" or arg1 == "open" or arg1 == "on" then show = true
  elseif arg1 == "hide" or arg1 == "close" or arg1 == "off" then show = false
  else show = not Fn.isGuiVisible() end
  Fn.setGuiVisible(show)
  summary = ("Roblox GUI -> **%s**"):format(show and "Visible" or "Hidden")
 elseif cmd == "hop" then
  summary = Fn.startServerHop(true) and "Server hop started" or "Server hop already running / unavailable"
 elseif cmd == "rejoin" then
  Fn.sendDiscordReply("SPTS Remote", "Rejoining server...", 3066993)
  task.spawn(function() Fn.triggerRejoin(nil, true) end)
  return true, "Rejoining"
 elseif cmd == "stop" then
  for _, sk in ipairs(Const.STAT_KEYS) do Cfg.trainEnabled[sk] = false end
  Cfg.autoBasicQuests = false
  Cfg.autoDailyQuests = false
  Cfg.autoWeeklyQuests = false
  Cfg.monsterFarmEnabled = false
  Cfg.rangedSphereEnabled = false
  State.rangedSphereAtPerch = false
  State.mainQuestTurnInActive = false
  State.mainQuestArrivedTick = 0
  State.mainQuestDialogOpened = false
  State.mainQuestDialogClosedTick = 0
  State.mainQuestTalkClickedTick = 0
  State.mainQuestTurnInSnapNo = nil
  Fn.cancelGoTo()
  State.resting = false
  State.retreatReason = nil
  State.activeFistWeight = 0
  Fn.stopMeditation(true)
  Fn.stopSoulAttack(true)
  Fn.unequipChain(true)
  Fn.unequipWeights(true)
  Fn.unequipFistWeights(true)
  Fn.setFlightState(false, os.clock())
  Fn.unequipToolsIfHolding({ "Fist Training", "Fist Training2", "Push Up" })
  summary = "Stopped all training, farming & movement"
 else
  Fn.sendDiscordReply("SPTS Remote", ("Unknown command `%s`. Try `!help`"):format(cmd), 15158332)
  return false, "Unknown cmd"
 end
 Fn.sanitizeModeConflicts()
 Fn.syncAllGuiVisuals()
 Fn.saveConfig()
 if summary then
  local byStr = (authorName and authorName ~= "") and (" (by " .. tostring(authorName) .. ")") or ""
  Fn.sendDiscordReply("SPTS Remote" .. byStr, summary, 3066993, true)
 end
 return true, summary or "OK"
end
function Fn.resetRemotePollState()
 State.remoteInitialized = false
 State.remoteSeenIds = {}
 State.remoteSeenOrder = {}
 State.remoteSinceParam = nil
 State.remoteLastMsgId = nil
 State.remoteBackoffUntil = 0
 State.remoteFailCount = 0
 State.remotePollBusy = false
 State.remotePollStartedAt = 0
 State.remotePollToken = (State.remotePollToken or 0) + 1
 State.lastRemotePollTick = 0
 State.webhookComponentsByUrl = {}
end
function Fn.pollWebhookRemoteCommands()
 if not Cfg.remoteCmdEnabled or Cfg.webhookUrl == "" then return end
 local topic = Fn.getWebhookRemoteTopic()
 if not topic then return end
 local now = os.clock()
 if State.remotePollBusy then
  if (now - (State.remotePollStartedAt or now)) < 25 then return end
  State.remotePollToken = (State.remotePollToken or 0) + 1
  State.remotePollBusy = false
 end
 if now < State.remoteBackoffUntil then return end
 local reqFn = Fn.getHttpRequestFn()
 if not reqFn then
  State.remoteStatusText = "No request()"
  if UI.updateWebhookStatus then UI.updateWebhookStatus() end
  return
 end
 State.remotePollBusy = true
 State.remotePollStartedAt = now
 local myToken = (State.remotePollToken or 0) + 1
 State.remotePollToken = myToken
 local pollTopic = topic
 local pollUrl = Cfg.webhookUrl
 local function bumpBackoff(statusTxt)
  State.remoteFailCount = math.min(4, (State.remoteFailCount or 0) + 1)
  local delay = math.min(60, 10 * (2 ^ (State.remoteFailCount - 1)))
  State.remoteStatusText = statusTxt
  State.remoteBackoffUntil = os.clock() + delay
  if UI.updateWebhookStatus then UI.updateWebhookStatus() end
 end
 task.spawn(function()
  local okOuter = Fn.try("remote-chat", function()
   if State.destroyed or State.remotePollToken ~= myToken then return end
   local sinceParam = State.remoteInitialized and (State.remoteLastMsgId or State.remoteSinceParam or "30s") or "5s"
   local url = ("https://ntfy.envs.net/%s/json?poll=1&since=%s"):format(pollTopic, tostring(sinceParam))
   local ok, res = pcall(reqFn, { Url = url, Method = "GET", Headers = { ["User-Agent"] = "SPTSHub/1.0" }, })
   if State.destroyed or State.remotePollToken ~= myToken or Cfg.webhookUrl ~= pollUrl or Fn.getWebhookRemoteTopic() ~= pollTopic then return end
   if not ok or type(res) ~= "table" then
    bumpBackoff("Net Error")
    return
   end
   local sc = tonumber(res.StatusCode) or 0
   if sc == 429 then
    bumpBackoff("Rate Limit")
    return
   elseif sc < 200 or sc >= 300 then
    bumpBackoff("HTTP " .. tostring(sc))
    return
   end
   State.remoteFailCount = 0
   State.remoteStatusText = "Online"
   if UI.updateWebhookStatus then UI.updateWebhookStatus() end
   local body = tostring(res.Body or "")
   local cmdsToRun = {}
   for line in string.gmatch(body, "[^\r\n]+") do
    local okDec, obj = pcall(function() return Svc.HttpService:JSONDecode(line) end)
    if okDec and type(obj) == "table" and obj.event == "message" and obj.id then
     local msgId = tostring(obj.id)
     State.remoteLastMsgId = msgId
     if not State.remoteSeenIds[msgId] then
      State.remoteSeenIds[msgId] = true
      table.insert(State.remoteSeenOrder, msgId)
      if #State.remoteSeenOrder > 200 then
       local oldId = table.remove(State.remoteSeenOrder, 1)
       if oldId then State.remoteSeenIds[oldId] = nil end
      end
      local msgTime = tonumber(obj.time)
      local fresh = (not msgTime) or (os.time() - msgTime) <= 120
      if State.remoteInitialized and fresh and type(obj.message) == "string" and obj.message ~= "" and #cmdsToRun < 5 then
       local tok, cmdPart = string.match(obj.message, "^(%S+)%s+(.+)$")
       if tok and type(Cfg.remoteToken) == "string" and Cfg.remoteToken ~= "" and tok == Cfg.remoteToken and cmdPart then
        table.insert(cmdsToRun, cmdPart)
       end
      end
     end
    end
   end
   if not State.remoteInitialized then
    State.remoteSinceParam = State.remoteSinceParam or tostring(os.time())
    State.remoteInitialized = true
    if UI.updateWebhookStatus then UI.updateWebhookStatus() end
    return
   end
   for _, cmdTxt in ipairs(cmdsToRun) do
    if State.destroyed or State.remotePollToken ~= myToken or not Cfg.remoteCmdEnabled or Cfg.webhookUrl ~= pollUrl or Fn.getWebhookRemoteTopic() ~= pollTopic then
     break
    end
    Fn.try("remote-command", Fn.handleRemoteCommand, cmdTxt, "Webhook Button")
   end end)
  if State.remotePollToken == myToken then
   if not okOuter then bumpBackoff("Poll Err") end
   State.remotePollBusy = false
  end end)
end
-- Section: 14-server-history - visited/dead server bookkeeping and server-candidate selection
function Fn.currentHourBucket()
 return tonumber(os.date("!%Y%m%d%H")) or 0
end
function Fn.trimVisitedServers()
 while #State.allServerIds > 41 do table.remove(State.allServerIds, 2) end
end
function Fn.loadVisitedServers()
 State.actualHour = Fn.currentHourBucket()
 local raw = Fn.readFile(Const.HOP_FILE)
 if raw then
  local ok, decoded = Fn.try("server-history", function() return Svc.HttpService:JSONDecode(raw) end)
  if ok and type(decoded) == "table" and tonumber(decoded[1]) == State.actualHour then
   State.allServerIds = { State.actualHour }
   for i = 2, #decoded do
    if type(decoded[i]) == "string" and decoded[i] ~= "" then table.insert(State.allServerIds, decoded[i]) end
   end
   Fn.trimVisitedServers()
  else
   Fn.delFile(Const.HOP_FILE)
   State.allServerIds = { State.actualHour }
  end
 else
  State.allServerIds = { State.actualHour }
 end
 if type(game.JobId) == "string" and game.JobId ~= "" then
  local found = false
  for i = 2, #State.allServerIds do
   if tostring(State.allServerIds[i]) == game.JobId then
    found = true
    break
   end
  end
  if not found then
   table.insert(State.allServerIds, game.JobId)
   Fn.trimVisitedServers()
   local okH1, encH1 = Fn.try("server-history", function() return Svc.HttpService:JSONEncode(State.allServerIds) end)
   if okH1 and encH1 then Fn.writeFile(Const.HOP_FILE, encH1) end
  end
 end
end
Fn.loadVisitedServers()
function Fn.recordVisitedServer(serverId)
 if type(serverId) ~= "string" or serverId == "" then return end
 local bucket = Fn.currentHourBucket()
 if bucket ~= State.actualHour then
  State.actualHour = bucket
  State.allServerIds = { bucket }
  if type(game.JobId) == "string" and game.JobId ~= "" then table.insert(State.allServerIds, game.JobId) end
 end
 for i = 2, #State.allServerIds do
  if tostring(State.allServerIds[i]) == serverId then return end
 end
 table.insert(State.allServerIds, serverId)
 Fn.trimVisitedServers()
 local okH2, encH2 = Fn.try("server-history", function() return Svc.HttpService:JSONEncode(State.allServerIds) end)
 if okH2 and encH2 then Fn.writeFile(Const.HOP_FILE, encH2) end
end
function Fn.isVisitedServer(serverId)
 if serverId == game.JobId then return true end
 if Fn.currentHourBucket() ~= State.actualHour then return false end
 for i = 2, #State.allServerIds do
  if tostring(State.allServerIds[i]) == serverId then return true end
 end
 return false
end
function Fn.isDeadServer(serverId)
 if type(serverId) ~= "string" or serverId == "" then return true end
 local expireAt = State.deadServerIds[serverId]
 if not expireAt then return false end
 if os.clock() < expireAt then return true end
 State.deadServerIds[serverId] = nil
 return false
end
function Fn.markDeadServer(serverId, _reason)
 if type(serverId) ~= "string" or serverId == "" then return end
 State.deadServerIds[serverId] = os.clock() + 180
end
function Fn.isTeleportBusyError(msg)
 if type(msg) ~= "string" or msg == "" then return false end
 local low = msg:lower()
 return low:find("flood", 1, true) ~= nil or low:find("too many", 1, true) ~= nil or low:find("previous teleport", 1, true) ~= nil
  or low:find("in progress", 1, true) ~= nil or low:find("already teleporting", 1, true) ~= nil or low:find("throttl", 1, true) ~= nil
  or low:find("cooldown", 1, true) ~= nil or low:find("busy", 1, true) ~= nil
end
function Fn.isTeleportJoinError(msg)
 if type(msg) ~= "string" or msg == "" then return false end
 local low = msg:lower()
 if low:find("game has ended", 1, true) or low:find("experience has ended", 1, true) or low:find("no longer running", 1, true)
  or low:find("server is no longer", 1, true) or low:find("no longer available", 1, true) or low:find("not available", 1, true)
  or low:find("not currently running", 1, true) or low:find("shut down", 1, true) or low:find("has closed", 1, true)
  or low:find("server not found", 1, true) or low:find("error code: 772", 1, true) or low:find("error code: 773", 1, true)
  or low:find("error code: 769", 1, true) or low:find("error code: 770", 1, true) or low:find("error code: 771", 1, true)
  or low:find("error code: 774", 1, true) or low:find("error code: 279", 1, true) or low:find("772", 1, true)
  or low:find("773", 1, true) or low:find("769", 1, true) or low:find("teleport failed", 1, true)
  or low:find("failed to teleport", 1, true) or low:find("failed to join", 1, true) or low:find("could not join", 1, true)
  or low:find("join failed", 1, true) or low:find("unable to join", 1, true) or low:find("attempted to teleport", 1, true)
  or low:find("server is full", 1, true) or low:find("game is full", 1, true) or low:find("restricted", 1, true)
  or low:find("unauthorized", 1, true) then
  return true
 end
 return false
end
function Fn.dismissTeleportErrorPrompt()
 Fn.try("server-history", function() Svc.GuiService:ClearError() end)
 Fn.try("server-history", function()
  local rPrompt = Svc.CoreGui:FindFirstChild("RobloxPromptGui")
  local overlay = rPrompt and rPrompt:FindFirstChild("promptOverlay")
  if overlay then
   for _, child in ipairs(overlay:GetChildren()) do
    if child.Name == "ErrorPrompt" then child:Destroy() end
   end
  end end)
end
function Fn.isServerCandidateAlive(server, minPlayers)
 if type(server) ~= "table" or type(server.id) ~= "string" or server.id == "" then return false end
 local id = server.id
 local playing = tonumber(server.playing)
 local maxPlayers = tonumber(server.maxPlayers)
 local floorPlayers = math.max(1, tonumber(minPlayers) or 1)
 if not playing or not maxPlayers or playing < floorPlayers or playing >= maxPlayers then return false end
 local fps = tonumber(server.fps)
 if fps and fps <= 1 then return false end
 if Fn.isVisitedServer(id) or Fn.isDeadServer(id) then return false end
 return true
end
function Fn.fetchServerPage(cursor)
 local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(TARGET_PLACE_ID)
 if cursor and cursor ~= "" then url = url .. "&cursor=" .. Svc.HttpService:UrlEncode(cursor) end
 local ok, body = Fn.try("server-history", function() return game:HttpGet(url) end)
 if not ok or type(body) ~= "string" then return nil end
 local decOk, data = Fn.try("server-history", function() return Svc.HttpService:JSONDecode(body) end)
 if not decOk or type(data) ~= "table" or type(data.data) ~= "table" then return nil end
 return data
end
function Fn.compareServerCandidate(a, b)
 if a.playing ~= b.playing then return a.playing < b.playing end
 if a.fps ~= b.fps then return a.fps > b.fps end
 return a.ping < b.ping
end
function Fn.findLowestServer(minPlayers, hopTokenCheck)
 local floorPlayers = math.max(1, tonumber(minPlayers) or 1)
 local function stillCurrent()
  return not State.destroyed and (hopTokenCheck == nil or (State.hopping and State.hopToken == hopTokenCheck))
 end
 if #State.serverPool > 0 and (os.clock() - State.serverPoolFetchedAt) < 25 then
  while #State.serverPool > 0 do
   local cand = table.remove(State.serverPool, 1)
   if cand.playing >= floorPlayers and (not cand.maxPlayers or cand.playing < cand.maxPlayers) and (not cand.fps or cand.fps > 1)
    and not Fn.isVisitedServer(cand.id) and not Fn.isDeadServer(cand.id) then
    return cand.id, cand.playing, false, #State.serverPool
   end
  end
 end
 local cursor = ""
 for pageIdx = 1, 2 do
  if not stillCurrent() then return nil, nil, false, 0 end
  local site = Fn.fetchServerPage(cursor)
  if not stillCurrent() then return nil, nil, false, 0 end
  if not site then return nil, nil, true, 0 end
  local nextCur = (site.nextPageCursor and site.nextPageCursor ~= "null" and site.nextPageCursor ~= "")
   and tostring(site.nextPageCursor) or ""
  local pool = {}
  local seen = {}
  local pageMinPlayers = math.huge
  for _, server in ipairs(site.data) do
   if type(server) == "table" then
    local pl = tonumber(server.playing)
    local mx = tonumber(server.maxPlayers)
    if pl and mx and pl >= 1 and pl < mx and pl < pageMinPlayers then pageMinPlayers = pl end
   end
   if Fn.isServerCandidateAlive(server, floorPlayers) and not seen[server.id] then
    seen[server.id] = true
    table.insert(pool, {
     id = server.id,
     playing = tonumber(server.playing) or 0,
     maxPlayers = tonumber(server.maxPlayers),
     fps = tonumber(server.fps) or 60,
     ping = tonumber(server.ping) or 9999,
    })
   end
  end
  if pageIdx == 1 and pageMinPlayers < math.huge then
   State.minPublicServerPlayers = pageMinPlayers
   State.minPublicServerTick = os.clock()
  end
  table.sort(pool, Fn.compareServerCandidate)
  if #pool > 0 then
   State.serverPoolFetchedAt = os.clock()
   State.serverPool = pool
   local cand = table.remove(State.serverPool, 1)
   return cand.id, cand.playing, false, #State.serverPool
  end
  if nextCur == "" or pageIdx == 2 then break end
  cursor = nextCur
  task.wait(0.8)
 end
 return nil, nil, false, 0
end
-- Section: 15-ui-build - Rayfield UI window, 6-tab layout, Travel & Dashboard
function Fn.getGuiParent()
 if type(gethui) == "function" then
  local ok, hui = Fn.try("ui-build", gethui)
  if ok and hui then return hui end
 end
 local okCore = Fn.try("ui-build", function()
  local _ = Svc.CoreGui.Name end)
 if okCore then return Svc.CoreGui end
 return LocalPlayer:WaitForChild("PlayerGui")
end
function Fn.notifyUi(title, content, duration, image)
 if UI.rayfield and type(UI.rayfield.Notify) == "function" then
  Fn.try("ui-notify", function()
   UI.rayfield:Notify({
    Title = tostring(title or "SPTS Hub"),
    Content = tostring(content or ""),
    Duration = tonumber(duration) or 4,
    Image = image or "zap",
   })
  end)
 end
end
function Fn.setGuiVisible(vis)
 local show = (vis == true)
 if UI.rayfield and type(UI.rayfield.SetVisibility) == "function" then
  Fn.try("ui-build", function() UI.rayfield:SetVisibility(show) end)
 end
 if UI.reopenPill and UI.reopenPill.Parent then
  UI.reopenPill.Visible = (not show) and (not Fn.isRayfieldPromptVisible())
 end
end
function Fn.isGuiVisible()
 if UI.rayfield and type(UI.rayfield.IsVisible) == "function" then
  local ok, vis = Fn.try("ui-build", function() return UI.rayfield:IsVisible() end)
  return ok and vis == true
 end
 return false
end
function Fn.isRayfieldPromptVisible()
 local parents = { Fn.getGuiParent(), Svc.CoreGui }
 local pGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
 if pGui then table.insert(parents, pGui) end
 for _, parent in ipairs(parents) do
  local rf = parent and parent:FindFirstChild("Rayfield")
  local pr = rf and rf:FindFirstChild("Prompt")
  if pr and pr:IsA("GuiObject") and pr.Visible and pr.AbsolutePosition.Y > -30 then
   return true
  end
 end
 return false
end
function Fn.cancelGoTo()
 State.goToTarget = nil
 local _, hum, root = Fn.getCharParts()
 Fn.clearFloatMover(hum, root)
 if UI.gotoStartBtn and type(UI.gotoStartBtn.Set) == "function" then
  State.lastGoToBtnText = "Travel to Destination"
  Fn.try("ui-build", function() UI.gotoStartBtn:Set("Travel to Destination") end)
 end
end
function Fn.clearRestIfIdle()
 local anyActive = Cfg.trainEnabled.BT or Cfg.trainEnabled.FS or Cfg.trainEnabled.PP
  or Cfg.trainEnabled.MS or Cfg.trainEnabled.JP or Cfg.monsterFarmEnabled or Cfg.rangedSphereEnabled or Cfg.autoBasicQuests
  or Cfg.autoDailyQuests or Cfg.autoWeeklyQuests
 if not anyActive then
  State.resting = false
  State.retreatReason = nil
  if not State.goToTarget and not State.mainQuestTurnInActive and not Cfg.autoBasicQuests and not Cfg.autoDailyQuests and not Cfg.autoWeeklyQuests then
   local _, hum, root = Fn.getCharParts()
   Fn.clearFloatMover(hum, root)
   Fn.stopNativeFlight(LocalPlayer and LocalPlayer.Character, hum, root, os.clock())
   Fn.stopMeditation()
   Fn.stopSoulAttack()
   State.groundFloatRecoverUntil = 0
  end
 end
end
function Fn.buildZoneDropdownSpec(statKey)
 local cfg = Const.STAT_CONFIGS[statKey]
 local opts, keyToLbl, lblToKey = {}, {}, {}
 local function add(k, lbl)
  table.insert(opts, lbl)
  keyToLbl[k] = lbl
  lblToKey[lbl] = k
 end
 if statKey == "BT" then
  add("AutoChain", "Auto Chain (Push Up <100 BT)")
 elseif statKey == "FS" then
  add("None", "Basic (Anywhere)")
  add("AutoBest", "Auto Best Zone")
  add("FSWeights", "Fist Weights (Anywhere, 250T+)")
 else
  add("None", "Basic (Anywhere)")
  add("AutoBest", "Auto Best Zone")
 end
 for _, z in ipairs((cfg and cfg.zones) or {}) do
  local zLbl
  if statKey == "BT" and z.key == "IceBath" then
   zLbl = ("%s (100+ BT, MQ #1)"):format(z.name)
  elseif z.req == 0 and (tonumber(z.reqMQ) or 0) > 1 then
   local extra = (z.key == "PPFlying") and " + Fly" or ""
   zLbl = ("%s (MQ #%d%s)"):format(z.name, z.reqMQ, extra)
  else
   zLbl = ("%s (%s+)"):format(z.name, Fn.formatNum(z.req))
  end
  add(z.key, zLbl)
 end
 add("Pinned", "Pinned Position")
 return { options = opts, keyToLabel = keyToLbl, labelToKey = lblToKey }
end
function Fn.buildMonsterDropdownSpec()
 local opts, keyToLbl, lblToKey = {}, {}, {}
 local function add(k, lbl)
  table.insert(opts, lbl)
  keyToLbl[k] = lbl
  lblToKey[lbl] = k
 end
 add("AutoBest", "Auto Best (Highest Output)")
 add("ActiveQuest", "Active Quest Monster")
 local msFolder = Svc.Workspace:FindFirstChild("MonsterSpawns")
 for _, m in ipairs(Const.MONSTER_LIST) do
  local spawnOk = (not m.eventOnly) or (msFolder ~= nil and msFolder:FindFirstChild(tostring(m.id)) ~= nil)
  if spawnOk or Cfg.selectedMonster == m.name or Cfg.selectedMonster == m.key then
   local info = Fn.getMonsterSpawnAttrs(m.id)
   local tag = m.eventOnly and "Event" or ("T" .. tostring(info.id))
   local lbl = ("%s [%s] (BT %s · FS %s · PP %s)"):format(info.name, tag, Fn.formatNum(info.btReq), Fn.formatNum(info.fsReq), Fn.formatNum(info.ppReq))
   add(info.name, lbl)
  end
 end
 return { options = opts, keyToLabel = keyToLbl, labelToKey = lblToKey }
end
function Fn.buildShardPackDropdownSpec()
 local opts, keyToLbl, lblToKey, packsByLbl = {}, {}, {}, {}
 for _, pack in ipairs(Fn.refreshLiveShardPacks()) do
  local lbl = ("%s (%s shards)"):format(pack.name, Fn.formatNum(pack.cost))
  table.insert(opts, lbl)
  keyToLbl[pack.key] = lbl
  lblToKey[lbl] = pack.key
  packsByLbl[lbl] = pack
 end
 return { options = opts, keyToLabel = keyToLbl, labelToKey = lblToKey, packsByLabel = packsByLbl }
end
function Fn.buildShardBatchDropdownSpec(packObj)
 local curPack = packObj or Fn.getShardPackByKey(Cfg.shardPackTier)
 local opts, keyToLbl, lblToKey = {}, {}, {}
 for _, b in ipairs(Const.SHARD_BATCHES) do
  local lbl = ("%s (%s shards)"):format(b.label, Fn.formatNum(curPack.cost * b.mult))
  table.insert(opts, lbl)
  keyToLbl[b.key] = lbl
  lblToKey[lbl] = b.key
 end
 return { options = opts, keyToLabel = keyToLbl, labelToKey = lblToKey }
end
function Fn.buildShardTargetDropdownSpec()
 local opts, keyToLbl, lblToKey = {}, {}, {}
 local raw = Fn.getCraftTargetOptions()
 if type(raw) ~= "table" or #raw == 0 then
  raw = { { key = "", label = "Continuous (No Limit)" } }
 end
 for _, opt in ipairs(raw) do
  local k = opt.key or ""
  local lbl = opt.label or "Continuous (No Limit)"
  if not lblToKey[lbl] then
   table.insert(opts, lbl)
   keyToLbl[k] = lbl
   lblToKey[lbl] = k
  end
 end
 if not keyToLbl[Cfg.shardTargetItem or ""] then
  local fallbackLbl = Fn.getCraftTargetDisplayName(Cfg.shardTargetItem)
  table.insert(opts, fallbackLbl)
  keyToLbl[Cfg.shardTargetItem or ""] = fallbackLbl
  lblToKey[fallbackLbl] = Cfg.shardTargetItem or ""
 end
 return { options = opts, keyToLabel = keyToLbl, labelToKey = lblToKey }
end
function Fn.buildShardShopDropdownSpec()
 local opts, keyToLbl, lblToKey = {}, {}, {}
 local raw = Fn.getShardShopOptions()
 for _, opt in ipairs(raw) do
  if not lblToKey[opt.label] then
   table.insert(opts, opt.label)
   keyToLbl[opt.key] = opt.label
   lblToKey[opt.label] = opt.key
  end
 end
 if #opts == 0 then
  table.insert(opts, "Shop unavailable")
  keyToLbl[""] = "Shop unavailable"
  lblToKey["Shop unavailable"] = ""
 end
 return { options = opts, keyToLabel = keyToLbl, labelToKey = lblToKey }
end
do
 local guiParent = Fn.getGuiParent()
 Fn.try("ui-build", function()
  local parents = { guiParent, Svc.CoreGui }
  local pGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
  if pGui then table.insert(parents, pGui) end
  local getHuiOk, hui = false, nil
  if type(gethui) == "function" then getHuiOk, hui = Fn.try("ui-build", gethui) end
  if getHuiOk and hui then table.insert(parents, hui) end
  for _, parent in ipairs(parents) do
   local old = parent:FindFirstChild(Const.GUI_NAME)
   while old do old:Destroy(); old = parent:FindFirstChild(Const.GUI_NAME) end
  end end)
 local sg = Fn.mk("ScreenGui", { Name = Const.GUI_NAME, ResetOnSpawn = false, IgnoreGuiInset = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
 local pOk = Fn.try("ui-build", function() sg.Parent = guiParent end)
 if not pOk or not sg.Parent then sg.Parent = LocalPlayer:WaitForChild("PlayerGui") end
 UI.screenGui = sg
 UI.statusLabel = { Parent = true, Text = "Status: Idle | HP: 100%" }
 UI.reopenPill = Fn.mk("TextButton", {
  Name = "ReopenPill", Size = UDim2.fromOffset(104, 28), Position = UDim2.new(0.5, -52, 0, 8),
  BackgroundColor3 = Color3.fromRGB(28, 28, 32), BorderSizePixel = 0, Font = Enum.Font.GothamSemibold,
  TextSize = 11, TextColor3 = Color3.fromRGB(240, 240, 245), Text = "Show SPTS", Visible = false,
 }, sg, 14, Color3.fromRGB(70, 70, 80))
 UI.reopenPill.Activated:Connect(function() Fn.setGuiVisible(true) end)

 local function tryCompileRayfield(src)
  if not Fn.isValidRayfieldSource(src, Const.RAYFIELD_SHA256) then return false, nil end
  return Fn.try("rayfield", function()
   local chunk, err = loadstring(src)
   if not chunk then error(tostring(err or "compile failed")) end
   return chunk()
  end)
 end
 local function loadRayfield()
  local cached = Fn.readFile("spts_rayfield_cache.lua")
  if type(cached) == "string" and cached ~= "" then
   local okC, libC = tryCompileRayfield(cached)
   if okC and type(libC) == "table" and type(libC.CreateWindow) == "function" then
    return true, libC
   end
   Fn.delFile("spts_rayfield_cache.lua")
  end
  local urls = Const.RAYFIELD_URLS or { "https://sirius.menu/rayfield" }
  for _, url in ipairs(urls) do
   for attempt = 1, 2 do
    local okF, rawF = Fn.try("rayfield", function() return game:HttpGet(url) end)
    if okF and Fn.isValidRayfieldSource(rawF, Const.RAYFIELD_SHA256) then
     local okC, libC = tryCompileRayfield(rawF)
     if okC and type(libC) == "table" and type(libC.CreateWindow) == "function" then
      Fn.writeFile("spts_rayfield_cache.lua", rawF)
      return true, libC
     end
    end
    if attempt < 2 then task.wait(0.4) end
   end
  end
  return false, nil
 end
 local okRf, rfLib = loadRayfield()
 if State.destroyed or (tonumber(env.SPTS_LoadGen) or 0) ~= State.loadGen then
  if okRf and type(rfLib) == "table" and type(rfLib.Destroy) == "function" then
   Fn.try("rayfield", function() rfLib:Destroy() end)
  end
  return
 end
 if not okRf or type(rfLib) ~= "table" or type(rfLib.CreateWindow) ~= "function" then
  Fn.reportError("rayfield", "Rayfield UI unavailable; running headless")
  local banner = Fn.mk("TextLabel", {
   Name = "HeadlessBanner", Size = UDim2.fromOffset(296, 26), Position = UDim2.new(0.5, -148, 0, 8),
   BackgroundColor3 = Color3.fromRGB(28, 28, 32), BorderSizePixel = 0, Font = Enum.Font.GothamSemibold,
   TextSize = 11, TextColor3 = Color3.fromRGB(240, 240, 245), TextTruncate = Enum.TextTruncate.AtEnd,
   Text = "SPTS Headless · " .. tostring(UI.statusLabel.Text or "Idle"),
  }, sg, 13, Color3.fromRGB(220, 160, 60))
  UI.headlessBanner = banner
  UI.updateDashboard = function()
   if UI.headlessBanner and UI.headlessBanner.Parent then
    UI.headlessBanner.Text = "SPTS Headless · " .. tostring((UI.statusLabel and UI.statusLabel.Text) or "Idle")
   end
  end
 else
 UI.rayfield = rfLib
 local Window = rfLib:CreateWindow({
  Name = "SPTS Hub",
  Icon = "zap",
  LoadingTitle = "SPTS Hub",
  LoadingSubtitle = "Super Power Training Simulator",
  ShowText = "SPTS",
  Theme = "Default",
  ToggleUIKeybind = Cfg.menuKeyName or "RightShift",
  DisableRayfieldPrompts = true,
  DisableBuildWarnings = true,
  ConfigurationSaving = { Enabled = false },
  Discord = { Enabled = false },
  KeySystem = false,
 })
 UI.window = Window
 UI.tabs = {
  Dashboard = Window:CreateTab("Dashboard", "layout-dashboard"),
  Training = Window:CreateTab("Training", "dumbbell"),
  Combat = Window:CreateTab("Combat", "swords"),
  Quests = Window:CreateTab("Quests & Shards", "scroll-text"),
  TravelEsp = Window:CreateTab("Travel & ESP", "radar"),
  Settings = Window:CreateTab("Settings", "settings"),
 }
 UI.optionMaps = {
  gear = {
   { key = "autoEquipChain", label = "BT Chains" },
   { key = "autoEquipWeights", label = "Leg Weights (MS/JP)" },
   { key = "autoEquipFistWeights", label = "Fist Weights (FS)" },
   { key = "autoNextArea", label = "Auto Next Zone" },
  },
  upgradeStats = {
   { key = "BT", label = "BT" },
   { key = "FS", label = "FS" },
   { key = "PP", label = "PP" },
   { key = "MS", label = "MS" },
   { key = "JP", label = "JP" },
  },
  upgradePartialMin = {
   options = { "1K", "10K", "50K", "250K", "1M", "5M", "2% of Tier", "5% of Tier", "10% of Tier" },
   keyToLabel = { [1000] = "1K", [10000] = "10K", [50000] = "50K", [250000] = "250K", [1000000] = "1M", [5000000] = "5M" },
   pctToLabel = { [2] = "2% of Tier", [5] = "5% of Tier", [10] = "10% of Tier" },
   labelToKey = { ["1K"] = 1000, ["10K"] = 10000, ["50K"] = 50000, ["250K"] = 250000, ["1M"] = 1000000, ["5M"] = 5000000 },
   labelToPct = { ["2% of Tier"] = 2, ["5% of Tier"] = 5, ["10% of Tier"] = 10 },
  },
  upgradePartialCd = {
   options = { "None", "1 min", "5 min", "10 min" },
   keyToLabel = { [0] = "None", [60] = "1 min", [300] = "5 min", [600] = "10 min" },
   labelToKey = { ["None"] = 0, ["1 min"] = 60, ["5 min"] = 300, ["10 min"] = 600 },
  },
  upgradeMobCap = {
   options = { "Unlimited", "x64", "x128", "x256", "x1,024", "x4,096" },
   keyToLabel = { [0] = "Unlimited", [64] = "x64", [128] = "x128", [256] = "x256", [1024] = "x1,024", [4096] = "x4,096" },
   labelToKey = { ["Unlimited"] = 0, ["x64"] = 64, ["x128"] = 128, ["x256"] = 256, ["x1,024"] = 1024, ["x4,096"] = 4096 },
  },
  upgradeReserve = {
   options = { "None (0)", "100K", "500K", "1M", "5M", "10M" },
   keyToLabel = { [0] = "None (0)", [100000] = "100K", [500000] = "500K", [1000000] = "1M", [5000000] = "5M", [10000000] = "10M" },
   labelToKey = { ["None (0)"] = 0, ["100K"] = 100000, ["500K"] = 500000, ["1M"] = 1000000, ["5M"] = 5000000, ["10M"] = 10000000 },
  },
  claimFlags = {
   { key = "Main", label = "Main" },
   { key = "Daily", label = "Daily" },
   { key = "Weekly", label = "Weekly" },
   { key = "Special", label = "Special" },
   { key = "Hunt", label = "Hunt" },
   { key = "Collection", label = "Collection" },
  },
  atkMode = {
   options = { "Auto (Highest Stat)", "Both (FS + PP)", "Soul Attack (PP)", "Energy Sphere (FS)" },
   keyToLabel = { Auto = "Auto (Highest Stat)", Both = "Both (FS + PP)", SoulAttack = "Soul Attack (PP)", EnergySphere = "Energy Sphere (FS)" },
   labelToKey = { ["Auto (Highest Stat)"] = "Auto", ["Both (FS + PP)"] = "Both", ["Soul Attack (PP)"] = "SoulAttack", ["Energy Sphere (FS)"] = "EnergySphere" },
  },
  sphereTarget = {
   options = { "T7 + T8 (Fire & Ice)", "T7 Rogue Only", "T8 Slayer Only", "T9 + T10 (Volcano Cave)", "T9 Champion Only", "T10 Overlord Only" },
   keyToLabel = {
    Both = "T7 + T8 (Fire & Ice)", T7 = "T7 Rogue Only", T8 = "T8 Slayer Only",
    T9T10 = "T9 + T10 (Volcano Cave)", T9 = "T9 Champion Only", T10 = "T10 Overlord Only",
   },
   labelToKey = {
    ["T7 + T8 (Fire & Ice)"] = "Both", ["T7 Rogue Only"] = "T7", ["T8 Slayer Only"] = "T8",
    ["T9 + T10 (Volcano Cave)"] = "T9T10", ["T9 Champion Only"] = "T9", ["T10 Overlord Only"] = "T10",
   },
  },
  zones = {
   BT = Fn.buildZoneDropdownSpec("BT"),
   FS = Fn.buildZoneDropdownSpec("FS"),
   PP = Fn.buildZoneDropdownSpec("PP"),
  },
  monsters = Fn.buildMonsterDropdownSpec(),
  shardPack = Fn.buildShardPackDropdownSpec(),
  shardBatch = Fn.buildShardBatchDropdownSpec(),
  shardTarget = Fn.buildShardTargetDropdownSpec(),
  shardShop = Fn.buildShardShopDropdownSpec(),
 }
 UI.trainToggles = {}
 UI.areaDropdowns = {}

 -- === TAB 1: DASHBOARD ===
 local dashTab = UI.tabs.Dashboard
 dashTab:CreateSection("Live Overview")
 UI.statusPara = dashTab:CreateParagraph({
  Title = "Live Status",
  Content = "Status: Idle | HP: 100%\nBT 0 · FS 0 · PP 0 · MS 0 · JP 0",
 })
 UI.overviewPara = dashTab:CreateParagraph({
  Title = "Session Summary",
  Content = "Active: Idle\nTokens: 0 · Shards: 0 · Players: 0",
 })
 dashTab:CreateButton({
  Name = "Stop All Automation",
  Callback = function()
   Fn.stopAllAutomation()
   Fn.notifyUi("SPTS Hub", "Stopped all training, farming, and movement.", 3, "square")
  end,
 })
 dashTab:CreateButton({
  Name = "Dismiss / Stop Guardian",
  Callback = function()
   local _, msg = Fn.dismissGuardians()
   Fn.notifyUi("Guardian", msg, 3, "shield")
  end,
 })
 dashTab:CreateSection("Automation Priority Order")
 dashTab:CreateParagraph({
  Title = "How Modes Yield",
  Content = "1. Quick Travel (when active)\n2. Daily & Weekly Quests (when enabled with achievable goals)\n3. Auto Main Quest (trains deficits in parallel and claims turn-ins)\n4. Ground Monster Farm or Ranged Sphere\n5. Manual Stat Training (BT -> FS / PP -> MS / JP)",
 })
 UI.updateDashboard = function()
  if not UI.statusPara then return end
  local statsLine = (State.lastStatsText ~= "") and State.lastStatsText or "BT 0  FS 0  PP 0  MS 0  JP 0"
  local statusTxt = (UI.statusLabel and UI.statusLabel.Text) or "Status: Idle | HP: 100%"
  local guardTxt = (State.lastGuardianText ~= "") and State.lastGuardianText or (Fn.getGuardianStatusText() or "")
  local body = statusTxt .. "\n" .. statsLine
  if guardTxt ~= "" then body = body .. "\n" .. guardTxt end
  if Cfg.autoUpgradeEnabled == true and (State.lastUpgradeProgressText or "") ~= "" then
   body = body .. "\n" .. State.lastUpgradeProgressText
  end
  Fn.setParagraphIfChanged(UI.statusPara, "lastDashboardStatusText", "Live Status", body)
 end

 -- === TAB 2: TRAINING ===
 local trainTab = UI.tabs.Training
 local function addCoreStatControls(statKey, toggleLabel, ddLabel)
  local spec = UI.optionMaps.zones[statKey]
  local initLbl = spec.keyToLabel[Cfg.selectedArea[statKey]] or spec.options[1]
  UI.trainToggles[statKey] = trainTab:CreateToggle({
   Name = toggleLabel,
   CurrentValue = Cfg.trainEnabled[statKey] == true,
   Callback = function(val)
    if State.syncingGui or State.destroyed then return end
    Cfg.trainEnabled[statKey] = val == true
    if Cfg.trainEnabled[statKey] then
     Fn.cancelGoTo()
     if Cfg.autoBasicQuests or Cfg.autoDailyQuests or Cfg.autoWeeklyQuests then
      Cfg.autoBasicQuests = false
      Cfg.autoDailyQuests = false
      Cfg.autoWeeklyQuests = false
      Fn.notifyUi("Manual Training Active", "Paused quest automation to train " .. statKey .. ".", 3.5, "dumbbell")
     end
     if statKey == "BT" then
      Cfg.monsterFarmEnabled = false
      Cfg.rangedSphereEnabled = false
      State.rangedSphereAtPerch = false
      Fn.stopSoulAttack()
      Fn.onEnterBtTraining()
      Fn.syncAllGuiVisuals()
     elseif statKey == "FS" then
      Cfg.trainEnabled.PP = false
      Fn.stopMeditation()
      if not Cfg.trainEnabled.BT then Fn.onLeaveBtTraining("FS") end
      Fn.syncAllGuiVisuals()
     elseif statKey == "PP" then
      Cfg.trainEnabled.FS = false
      Cfg.monsterFarmEnabled = false
      Cfg.rangedSphereEnabled = false
      State.rangedSphereAtPerch = false
      Fn.unequipFistWeights()
      Fn.unequipToolsIfHolding({ "Fist Training", "Fist Training2" })
      if not Cfg.trainEnabled.BT then Fn.onLeaveBtTraining("PP") end
      Fn.syncAllGuiVisuals()
     end
     Fn.scanAllLocations()
     local _, _, root = Fn.getCharParts()
     if not State.customZonePos[statKey] and root then Fn.setPinnedPos(statKey, root.Position) end
    elseif statKey == "BT" then
     local nextNonBt = Cfg.trainEnabled.FS and "FS" or (Cfg.trainEnabled.PP and "PP" or (Cfg.trainEnabled.MS and "MS" or (Cfg.trainEnabled.JP and "JP" or (Cfg.monsterFarmEnabled and "Monster" or (Cfg.rangedSphereEnabled and "Sphere" or nil)))))
     Fn.onLeaveBtTraining(nextNonBt); Fn.clearRestIfIdle()
    elseif statKey == "PP" then
     Fn.clearRestIfIdle(); Fn.stopMeditation()
    elseif statKey == "FS" then
     Fn.clearRestIfIdle(); Fn.unequipFistWeights(); Fn.unequipToolsIfHolding({ "Fist Training", "Fist Training2" })
    end
    Fn.saveConfig()
   end,
  })
  UI.areaDropdowns[statKey] = trainTab:CreateDropdown({
   Name = ddLabel,
   Options = spec.options,
   CurrentOption = { initLbl },
   MultipleOptions = false,
   Callback = function(opts)
    if State.syncingGui or State.destroyed then return end
    local picked = Fn.pickDropdownFirst(opts)
    local key = spec.labelToKey[picked]
    if not key then return end
    Cfg.selectedArea[statKey] = key
    if statKey == "BT" then Fn.resetBtFallback() else State.adaptivePenalty[statKey] = 0 end
    if key == "Pinned" then
     local _, _, root = Fn.getCharParts()
     if root then Fn.setPinnedPos(statKey, root.Position) end
    end
    Fn.saveConfig()
   end,
  })
 end
 trainTab:CreateSection("Core Stats")
 addCoreStatControls("BT", "Train Body Toughness (BT)", "BT Zone")
 addCoreStatControls("FS", "Train Fist Strength (FS)", "FS Zone")
 addCoreStatControls("PP", "Train Psychic Power (PP)", "PP Zone")

 trainTab:CreateSection("Mobility")
 for _, spec in ipairs({
  { key = "MS", label = "Train Movement Speed (MS)" },
  { key = "JP", label = "Train Jump Force (JP)" },
 }) do
  UI.trainToggles[spec.key] = trainTab:CreateToggle({
   Name = spec.label,
   CurrentValue = Cfg.trainEnabled[spec.key] == true,
   Callback = function(val)
    if State.syncingGui or State.destroyed then return end
    Cfg.trainEnabled[spec.key] = val == true
    if Cfg.trainEnabled[spec.key] then
     Fn.cancelGoTo()
     if not Cfg.trainEnabled.BT and (State.resting or State.chainEquipped or State.activeChainTier > 0 or select(2, Fn.findTool("BTWeight"))) then
      Fn.onLeaveBtTraining(spec.key)
     end
     if Cfg.trainEnabled.PP then
      Fn.notifyUi("Note", "PP Meditation pauses MS/JP gains while meditating.", 3.5, "info")
     end
    else
     Fn.clearRestIfIdle()
     if not Cfg.trainEnabled.MS and not Cfg.trainEnabled.JP then Fn.unequipWeights() end
    end
    Fn.saveConfig()
   end,
  })
 end

 trainTab:CreateSection("Gear & Safety")
 local gearOpts = {}
 for _, s in ipairs(UI.optionMaps.gear) do table.insert(gearOpts, s.label) end
 UI.gearMultiDropdown = trainTab:CreateDropdown({
  Name = "Auto-Equip & Progression",
  Options = gearOpts,
  CurrentOption = Fn.flagsToOptionList(Cfg, UI.optionMaps.gear),
  MultipleOptions = true,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local newFlags = Fn.optionListToFlags(opts, UI.optionMaps.gear)
   local prevChain, prevLegs, prevFist = Cfg.autoEquipChain, Cfg.autoEquipWeights, Cfg.autoEquipFistWeights
   Cfg.autoEquipChain = newFlags.autoEquipChain == true
   Cfg.autoEquipWeights = newFlags.autoEquipWeights == true
   Cfg.autoEquipFistWeights = newFlags.autoEquipFistWeights == true
   Cfg.autoNextArea = newFlags.autoNextArea == true
   if prevChain and not Cfg.autoEquipChain then Fn.unequipChain() end
   if prevLegs and not Cfg.autoEquipWeights then Fn.unequipWeights() end
   if prevFist and not Cfg.autoEquipFistWeights then Fn.unequipFistWeights() end
   Fn.saveConfig()
  end,
 })
 UI.restTrainDropdown = trainTab:CreateDropdown({
  Name = "Train During BT Rest",
  Options = { "None", "FS", "PP", "MS", "JP" },
  CurrentOption = { Cfg.restTrainStat or "None" },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   if type(picked) == "string" then
    Cfg.restTrainStat = picked
    Fn.saveConfig()
   end
  end,
 })
 trainTab:CreateButton({
  Name = "Equip Best Available Gear",
  Callback = function()
   Fn.equipBestChain(Fn.getStatValue("BT"), true)
   Fn.equipBestWeights(Fn.getStatValue("MS"), Fn.getStatValue("JP"), true, true, true)
   Fn.equipBestFistWeight(Fn.getStatValue("FS"), true)
   Fn.notifyUi("Gear Updated", "Equipped best available BT chain, leg weights, and fist weight.", 3, "shield")
  end,
 })
 trainTab:CreateButton({
  Name = "Unequip All Training Gear",
  Callback = function()
   Fn.unequipChain(); Fn.unequipWeights(); Fn.unequipFistWeights()
   Fn.notifyUi("Gear Cleared", "Unequipped all training chains and weights.", 3, "x")
  end,
 })

 trainTab:CreateSection("Multiplier Upgrades")
 local defaultTrainHint = "SmartAuto balances checked stats & quests (4x skew guard). ActiveStat funnels tokens into your current training stat. Reserve pauses partial-pay to protect saved tokens."
 local pausedTrainHint = "Auto upgrade paused (legacy config): review SmartAuto Target Stats and re-enable."
 UI.autoUpgradeToggle = trainTab:CreateToggle({
  Name = "Auto Upgrade Multipliers",
  CurrentValue = Cfg.autoUpgradeEnabled == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.autoUpgradeEnabled = val == true
   State.upgradeMigrationPaused = false
   Fn.setParagraphIfChanged(UI.trainHintPara, "lastUpgradeHintText", "Upgrade Guidance", defaultTrainHint)
   Fn.saveConfig()
  end,
 })
 UI.upgradeModeDropdown = trainTab:CreateDropdown({
  Name = "Upgrade Priority",
  Options = { "SmartAuto", "ActiveStat", "BT", "FS", "PP", "MS", "JP" },
  CurrentOption = { Cfg.upgradeMode or "SmartAuto" },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   if type(picked) == "string" then
    Cfg.upgradeMode = picked
    Fn.saveConfig()
   end
  end,
 })
 UI.upgradeMobCapDropdown = trainTab:CreateDropdown({
  Name = "MS/JP Max Multiplier",
  Options = UI.optionMaps.upgradeMobCap.options,
  CurrentOption = { UI.optionMaps.upgradeMobCap.keyToLabel[Cfg.upgradeMobMaxMult] or "Unlimited" },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   local val = picked and UI.optionMaps.upgradeMobCap.labelToKey[picked]
   if val ~= nil then
    Cfg.upgradeMobMaxMult = val
    Fn.saveConfig()
   end
  end,
 })
 UI.upgradeReserveDropdown = trainTab:CreateDropdown({
  Name = "Token Reserve (Full-Tier Only)",
  Options = UI.optionMaps.upgradeReserve.options,
  CurrentOption = { UI.optionMaps.upgradeReserve.keyToLabel[Cfg.upgradeTokenReserve] or "None (0)" },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   local val = picked and UI.optionMaps.upgradeReserve.labelToKey[picked]
   if val ~= nil then
    Cfg.upgradeTokenReserve = val
    Fn.saveConfig()
   end
  end,
 })
 UI.autoUpgradePartialToggle = trainTab:CreateToggle({
  Name = "Partial-Pay Upgrades (v1.41)",
  CurrentValue = Cfg.autoUpgradePartial == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.autoUpgradePartial = val == true
   Fn.saveConfig()
  end,
 })
 local initPartialLbl = UI.optionMaps.upgradePartialMin.pctToLabel[Cfg.autoUpgradePartialPct]
  or UI.optionMaps.upgradePartialMin.keyToLabel[Cfg.autoUpgradePartialMinTokens]
  or "50K"
 UI.upgradePartialMinDropdown = trainTab:CreateDropdown({
  Name = "Partial-Pay Threshold",
  Options = UI.optionMaps.upgradePartialMin.options,
  CurrentOption = { initPartialLbl },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   local pct = picked and UI.optionMaps.upgradePartialMin.labelToPct[picked]
   local val = picked and UI.optionMaps.upgradePartialMin.labelToKey[picked]
   if pct then
    Cfg.autoUpgradePartialPct = pct
    Fn.saveConfig()
   elseif val then
    Cfg.autoUpgradePartialPct = 0
    Cfg.autoUpgradePartialMinTokens = val
    Fn.saveConfig()
   end
  end,
 })
 UI.upgradePartialCdDropdown = trainTab:CreateDropdown({
  Name = "Partial-Pay Cooldown",
  Options = UI.optionMaps.upgradePartialCd.options,
  CurrentOption = { UI.optionMaps.upgradePartialCd.keyToLabel[Cfg.autoUpgradePartialCooldown] or "None" },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   local val = picked and UI.optionMaps.upgradePartialCd.labelToKey[picked]
   if val ~= nil then
    Cfg.autoUpgradePartialCooldown = val
    Fn.saveConfig()
   end
  end,
 })
 UI.upgradeStatsDropdown = trainTab:CreateDropdown({
  Name = "SmartAuto Target Stats",
  Options = { "BT", "FS", "PP", "MS", "JP" },
  CurrentOption = Fn.flagsToOptionList(Cfg.upgradeStats, UI.optionMaps.upgradeStats),
  MultipleOptions = true,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   Cfg.upgradeStats = Fn.optionListToFlags(opts, UI.optionMaps.upgradeStats)
   State.upgradeMigrationPaused = false
   Fn.setParagraphIfChanged(UI.trainHintPara, "lastUpgradeHintText", "Upgrade Guidance", defaultTrainHint)
   Fn.saveConfig()
  end,
 })
 trainTab:CreateButton({
  Name = "Upgrade Priority Stat Now",
  Callback = function()
   local reason = Fn.tryAutoUpgrade()
   Fn.notifyUi("Multiplier Upgrade", tostring(reason or "No upgrade performed"), 3.5, "trending-up")
  end,
 })
 UI.trainHintPara = trainTab:CreateParagraph({
  Title = "Upgrade Guidance",
  Content = State.upgradeMigrationPaused and pausedTrainHint or defaultTrainHint,
 })

 -- === TAB 3: COMBAT ===
 local combatTab = UI.tabs.Combat
 combatTab:CreateSection("Combat Overview")
 combatTab:CreateParagraph({
  Title = "Combat Modes",
  Content = "Ground Monster Farm walks ground camps (floats to Sky Hideout), side-trains active FS weights, MS, and JP, and retreats below 30% HP.\nRanged Energy Sphere hovers above the Fire & Ice midpoint casting Energy Sphere on T7/T8 monsters while optionally side-training FS weights, MS, and JP. Both modes are mutually exclusive.",
 })
 UI.monsterPreviewPara = combatTab:CreateParagraph({
  Title = "Optimal Target",
  Content = "Scanning...",
 })

 combatTab:CreateSection("Ground Monster Farm")
 UI.monsterToggle = combatTab:CreateToggle({
  Name = "Enable Ground Monster Farm",
  CurrentValue = Cfg.monsterFarmEnabled == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.monsterFarmEnabled = val == true
   if Cfg.monsterFarmEnabled then
    Fn.cancelGoTo()
    Cfg.rangedSphereEnabled = false
    State.rangedSphereAtPerch = false
    Cfg.trainEnabled.BT = false
    Cfg.trainEnabled.PP = false
    Cfg.autoBasicQuests = false
    Cfg.autoDailyQuests = false
    Cfg.autoWeeklyQuests = false
    Fn.onLeaveBtTraining("Monster")
    Fn.stopMeditation()
    Fn.unequipToolsIfHolding({ "Push Up" })
    Fn.syncAllGuiVisuals()
   else
    Fn.clearRestIfIdle()
    Fn.stopSoulAttack()
   end
   Fn.saveConfig()
  end,
 })
 local mSpec = UI.optionMaps.monsters
 UI.monsterDropdown = combatTab:CreateDropdown({
  Name = "Monster Target",
  Options = mSpec.options,
  CurrentOption = { mSpec.keyToLabel[Cfg.selectedMonster] or mSpec.options[1] },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   local key = mSpec.labelToKey[picked]
   if key then Cfg.selectedMonster = key; Fn.saveConfig() end
  end,
 })
 local aSpec = UI.optionMaps.atkMode
 UI.atkModeDropdown = combatTab:CreateDropdown({
  Name = "Attack Method",
  Options = aSpec.options,
  CurrentOption = { aSpec.keyToLabel[Cfg.monsterAttackMode] or aSpec.options[1] },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   local key = aSpec.labelToKey[picked]
   if key then Cfg.monsterAttackMode = key; Fn.saveConfig() end
  end,
 })
 UI.reqCheckToggle = combatTab:CreateToggle({
  Name = "Stat Safety Check",
  CurrentValue = Cfg.monsterReqCheck == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.monsterReqCheck = val == true
   Fn.saveConfig()
  end,
 })
 UI.specialSkillsToggle = combatTab:CreateToggle({
  Name = "Use Owned Special Skills",
  CurrentValue = Cfg.monsterSpecialSkills == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.monsterSpecialSkills = val == true
   Fn.saveConfig()
  end,
 })

 combatTab:CreateSection("Ranged Energy Sphere (T7–T10)")
 UI.rangedSphereToggle = combatTab:CreateToggle({
  Name = "Enable Ranged Sphere Farm",
  CurrentValue = Cfg.rangedSphereEnabled == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.rangedSphereEnabled = val == true
   if Cfg.rangedSphereEnabled then
    Fn.cancelGoTo()
    Cfg.monsterFarmEnabled = false
    Cfg.trainEnabled.BT = false
    Cfg.trainEnabled.PP = false
    Cfg.autoBasicQuests = false
    Cfg.autoDailyQuests = false
    Cfg.autoWeeklyQuests = false
    Fn.onLeaveBtTraining("Sphere")
    Fn.stopSoulAttack()
    Fn.stopMeditation()
    Fn.unequipToolsIfHolding({ "Push Up" })
    Fn.syncAllGuiVisuals()
   else
    State.rangedSphereAtPerch = false
    Fn.clearRestIfIdle()
    Fn.unequipFistWeights()
    if not Cfg.trainEnabled.MS and not Cfg.trainEnabled.JP then Fn.unequipWeights() end
   end
   Fn.saveConfig()
  end,
 })
 local sSpec = UI.optionMaps.sphereTarget
 UI.rangedSphereTargetDropdown = combatTab:CreateDropdown({
  Name = "Sphere Target",
  Options = sSpec.options,
  CurrentOption = { sSpec.keyToLabel[Cfg.rangedSphereTarget] or sSpec.options[1] },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   local key = sSpec.labelToKey[picked]
   if key then Cfg.rangedSphereTarget = key; Fn.saveConfig() end
  end,
 })
 UI.rangedSphereHoverSlider = combatTab:CreateSlider({
  Name = "Hover Height (Stand-off)",
  Range = { 60, 150 },
  Increment = 5,
  Suffix = "m",
  CurrentValue = math.clamp(tonumber(Cfg.rangedSphereStandoff) or 90, 60, 150),
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.rangedSphereStandoff = math.clamp(math.floor((tonumber(val) or 90) + 0.5), 60, 150)
   Fn.saveConfig()
  end,
 })
 UI.rangedSphereSideToggle = combatTab:CreateToggle({
  Name = "Hover Side-Train (FS Weights + MS + JP)",
  CurrentValue = Cfg.rangedSphereSideTrain == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.rangedSphereSideTrain = val == true
   if not Cfg.rangedSphereSideTrain then
    Fn.unequipFistWeights()
    if not Cfg.trainEnabled.MS and not Cfg.trainEnabled.JP then Fn.unequipWeights() end
   end
   Fn.saveConfig()
  end,
 })

 -- === TAB 4: QUESTS & SHARDS ===
 local questsTab = UI.tabs.Quests
 questsTab:CreateSection("Quest Automation")
 local _, _, initDwSummary = Fn.scanDailyWeeklyDeficits(Cfg.autoDailyQuests, Cfg.autoWeeklyQuests)
 UI.dwSummaryPara = questsTab:CreateParagraph({
  Title = "Quest Progress",
  Content = Fn.formatDailyWeeklySummary(initDwSummary) .. "\nMonster Quest: None",
 })
 local function unequipUnusedAfterQuestStop()
  Fn.clearRestIfIdle()
  if not Cfg.trainEnabled.BT and not Cfg.autoBasicQuests and not Cfg.autoDailyQuests and not Cfg.autoWeeklyQuests then
   local nextNonBt = Cfg.trainEnabled.FS and "FS" or (Cfg.trainEnabled.PP and "PP" or (Cfg.trainEnabled.MS and "MS" or (Cfg.trainEnabled.JP and "JP" or (Cfg.monsterFarmEnabled and "Monster" or (Cfg.rangedSphereEnabled and "Sphere" or nil)))))
   Fn.onLeaveBtTraining(nextNonBt)
  end
  if not Cfg.trainEnabled.FS and not Cfg.rangedSphereEnabled and not Cfg.autoBasicQuests and not Cfg.autoDailyQuests and not Cfg.autoWeeklyQuests then Fn.unequipFistWeights() end
  if not Cfg.trainEnabled.MS and not Cfg.trainEnabled.JP and not Cfg.autoBasicQuests and not Cfg.autoDailyQuests and not Cfg.autoWeeklyQuests then Fn.unequipWeights() end
 end
 UI.autoBasicQuestsToggle = questsTab:CreateToggle({
  Name = "Auto Main Quest",
  CurrentValue = Cfg.autoBasicQuests == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.autoBasicQuests = val == true
   if Cfg.autoBasicQuests then
    Fn.cancelGoTo()
    Cfg.monsterFarmEnabled = false
    Cfg.rangedSphereEnabled = false
    State.rangedSphereAtPerch = false
    Fn.stopSoulAttack()
    Fn.syncAllGuiVisuals()
   else
    unequipUnusedAfterQuestStop()
   end
   Fn.saveConfig()
  end,
 })
 UI.autoDailyQuestsToggle = questsTab:CreateToggle({
  Name = "Auto Daily Quests",
  CurrentValue = Cfg.autoDailyQuests == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.autoDailyQuests = val == true
   if Cfg.autoDailyQuests then
    Fn.cancelGoTo()
    Cfg.monsterFarmEnabled = false
    Cfg.rangedSphereEnabled = false
    State.rangedSphereAtPerch = false
    Fn.stopSoulAttack()
    Fn.scanAllLocations()
    Fn.syncAllGuiVisuals()
   else
    unequipUnusedAfterQuestStop()
   end
   Fn.saveConfig()
  end,
 })
 UI.autoWeeklyQuestsToggle = questsTab:CreateToggle({
  Name = "Auto Weekly Quests",
  CurrentValue = Cfg.autoWeeklyQuests == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.autoWeeklyQuests = val == true
   if Cfg.autoWeeklyQuests then
    Fn.cancelGoTo()
    Cfg.monsterFarmEnabled = false
    Cfg.rangedSphereEnabled = false
    State.rangedSphereAtPerch = false
    Fn.stopSoulAttack()
    Fn.scanAllLocations()
    Fn.syncAllGuiVisuals()
   else
    unequipUnusedAfterQuestStop()
   end
   Fn.saveConfig()
  end,
 })
 UI.dwSkipHardToggle = questsTab:CreateToggle({
  Name = "Skip Hard / Out-of-Tier Quests",
  CurrentValue = Cfg.dwSkipHard == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.dwSkipHard = val == true
   Fn.saveConfig()
  end,
 })
 questsTab:CreateParagraph({
  Title = "How Quest Automation Runs",
  Content = "Daily and Weekly quests run before Main Quest and manual training. Eligible stats train in parallel (BT + PP/FS with MS/JP), claim finished rewards automatically, and yield once done.",
 })

 questsTab:CreateSection("Auto Claim")
 UI.autoClaimToggle = questsTab:CreateToggle({
  Name = "Enable Auto Claim",
  CurrentValue = Cfg.autoClaimEnabled == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.autoClaimEnabled = val == true
   Fn.saveConfig()
  end,
 })
 local claimOpts = {}
 for _, s in ipairs(UI.optionMaps.claimFlags) do table.insert(claimOpts, s.label) end
 UI.claimFlagsDropdown = questsTab:CreateDropdown({
  Name = "Claim Categories",
  Options = claimOpts,
  CurrentOption = Fn.flagsToOptionList(Cfg.claimFlags, UI.optionMaps.claimFlags),
  MultipleOptions = true,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   Cfg.claimFlags = Fn.optionListToFlags(opts, UI.optionMaps.claimFlags)
   Fn.saveConfig()
  end,
 })
 UI.legitMqClaimToggle = questsTab:CreateToggle({
  Name = "Legit Main Quest NPC Walk-In Claim",
  CurrentValue = Cfg.legitMainQuestClaim == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.legitMainQuestClaim = val == true
   Fn.saveConfig()
  end,
 })
 questsTab:CreateButton({
  Name = "Claim Ready Rewards Now",
  Callback = function()
   local count = Fn.claimEnabledRewards() or 0
   Fn.notifyUi("Reward Claim", (count > 0) and ("Claimed " .. tostring(count) .. " reward(s).") or "No rewards ready to claim.", 3, "check")
  end,
 })

 questsTab:CreateSection("Shard Crafting & Equipment")
 UI.shardPara = questsTab:CreateParagraph({
  Title = "Shards & Pack Cost",
  Content = "Shards: 0 (+0 | 0/hr)",
 })
 local pSpec = UI.optionMaps.shardPack
 local bSpec = UI.optionMaps.shardBatch
 local tSpec = UI.optionMaps.shardTarget
 UI.shardPackDropdown = questsTab:CreateDropdown({
  Name = "Shard Pack",
  Options = pSpec.options,
  CurrentOption = { pSpec.keyToLabel[Cfg.shardPackTier] or pSpec.options[1] },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   local key = pSpec.labelToKey[picked]
   if not key then return end
   Cfg.shardPackTier = key
   State.lastShardInfoText = ""
   local newBatchSpec = Fn.buildShardBatchDropdownSpec(pSpec.packsByLabel[picked])
   UI.optionMaps.shardBatch = newBatchSpec
   if UI.shardBatchDropdown and type(UI.shardBatchDropdown.Refresh) == "function" then
    State.syncingGui = true
    Fn.try("ui-build", function()
     UI.shardBatchDropdown:Refresh(newBatchSpec.options)
     UI.shardBatchDropdown:Set({ newBatchSpec.keyToLabel[Cfg.shardBatchKey] or newBatchSpec.options[1] })
    end)
    State.syncingGui = false
   end
   Fn.saveConfig()
  end,
 })
 UI.shardBatchDropdown = questsTab:CreateDropdown({
  Name = "Craft Batch Size",
  Options = bSpec.options,
  CurrentOption = { bSpec.keyToLabel[Cfg.shardBatchKey] or bSpec.options[1] },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   local key = UI.optionMaps.shardBatch.labelToKey[picked]
   if key then Cfg.shardBatchKey = key; Fn.saveConfig() end
  end,
 })
 UI.shardTargetDropdown = questsTab:CreateDropdown({
  Name = "Stop When Item Obtained",
  Options = tSpec.options,
  CurrentOption = { tSpec.keyToLabel[Cfg.shardTargetItem or ""] or tSpec.options[1] },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   local key = tSpec.labelToKey[picked]
   if key ~= nil then
    Cfg.shardTargetItem = key
    State.lastShardInfoText = ""
    Fn.captureCraftTargetBaseline()
    Fn.saveConfig()
   end
  end,
 })
 UI.autoCraftToggle = questsTab:CreateToggle({
  Name = "Auto Craft Shards",
  CurrentValue = Cfg.autoCraftShards == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.autoCraftShards = val == true
   if Cfg.autoCraftShards then Fn.captureCraftTargetBaseline() else State.craftTargetBaseline = nil end
   Fn.saveConfig()
  end,
 })
 questsTab:CreateButton({
  Name = "Craft Selected Pack Once",
  Callback = function()
   local _, msg = Fn.craftSelectedShardPack()
   Fn.notifyUi("Shard Craft", tostring(msg or "Failed"), 3, "gem")
  end,
 })
 UI.autoEquipBestToggle = questsTab:CreateToggle({
  Name = "Auto Equip Best Items",
  CurrentValue = Cfg.autoEquipBest == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.autoEquipBest = val == true
   if Cfg.autoEquipBest then Fn.equipBestEquipment() end
   Fn.saveConfig()
  end,
 })
 questsTab:CreateButton({
  Name = "Equip Best Items Now",
  Callback = function()
   local ok = Fn.equipBestEquipment()
   Fn.notifyUi("Equipment", ok and "Equipped best available items." or "Equip failed.", 3, "shield")
  end,
 })
 questsTab:CreateSection("Shard Shop (Limited)")
 local shopSpec = UI.optionMaps.shardShop
 if State.selectedShopItem == "" and shopSpec.options[1] then
  State.selectedShopItem = shopSpec.labelToKey[shopSpec.options[1]] or ""
 end
 UI.shardShopDropdown = questsTab:CreateDropdown({
  Name = "Shard Shop Item",
  Options = shopSpec.options,
  CurrentOption = { shopSpec.keyToLabel[State.selectedShopItem] or shopSpec.options[1] },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   local key = shopSpec.labelToKey[picked]
   if key ~= nil then State.selectedShopItem = key end
  end,
 })
 questsTab:CreateButton({
  Name = "Buy Selected Shop Item",
  Callback = function()
   local ok, msg = Fn.buyShardShopItem(State.selectedShopItem)
   Fn.notifyUi("Shard Shop", tostring(msg or (ok and "Purchased." or "Failed")), 3, "shopping-bag")
  end,
 })

 -- === TAB 5 (TOP): TRAVEL & ESP -> QUICK TRAVEL ===
 local travelTab = UI.tabs.TravelEsp
 travelTab:CreateSection("Quick Travel")
 Fn.scanAllLocations()
 local gotoOpts, gotoMap = {}, {}
 local function addGoto(lbl, obj)
  if not gotoMap[lbl] then
   table.insert(gotoOpts, lbl)
   gotoMap[lbl] = obj
  end
 end
 local specNpcFolder = Svc.Workspace:FindFirstChild("SpecialNpcs")
 for _, sp in ipairs(Const.SPECIAL_LOCATIONS) do
  if (not sp.optional) or (specNpcFolder ~= nil and specNpcFolder:FindFirstChild(sp.key) ~= nil) then
   addGoto(sp.name, { key = sp.key, label = sp.name, isSpecial = true })
  end
 end
 addGoto("Secluded Safe Zone", { key = "SecludedSafe", label = "Secluded Safe Zone", isSafe = true })
 addGoto("Pinned Position", { key = "Pinned", label = "Pinned Position", isPinned = true })
 for _, sKey in ipairs({ "BT", "FS", "PP" }) do
  for idx, z in ipairs(Const.STAT_CONFIGS[sKey].zones) do
   if z.partName or State.discoveredZones[sKey][idx] then
    addGoto(("[%s] %s"):format(sKey, z.name), { key = z.key, statKey = sKey, zoneIdx = idx, label = z.name })
   end
  end
 end
 for _, m in ipairs(Const.MONSTER_LIST) do
  addGoto(("[Camp] %s (%s)"):format(m.name, m.area), { key = "Monster_" .. m.key, monsterId = m.id, label = m.name, isMonster = true })
 end
 local selectedGoTo = gotoMap[gotoOpts[1]] or { key = "ShopKeeper", label = "Merchant", isSpecial = true }
 UI.gotoDropdown = travelTab:CreateDropdown({
  Name = "Destination",
  Options = gotoOpts,
  CurrentOption = { gotoOpts[1] or "Merchant" },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   if gotoMap[picked] then selectedGoTo = gotoMap[picked] end
  end,
 })
 UI.gotoStartBtn = travelTab:CreateButton({
  Name = "Travel to Destination",
  Callback = function()
   if State.goToTarget then
    Fn.cancelGoTo()
    Fn.setStatus("Status: Travel cancelled")
    return
   end
   Fn.scanAllLocations()
   local pos = nil
   if selectedGoTo.isSpecial then pos = State.discoveredSpecials[selectedGoTo.key]
   elseif selectedGoTo.isSafe then pos = Fn.findSecludedSafePos()
   elseif selectedGoTo.isPinned then pos = State.customZonePos.GoTo or State.lastPinnedPos
   elseif selectedGoTo.isMonster and selectedGoTo.monsterId then pos = Fn.getMonsterSpawnAttrs(selectedGoTo.monsterId).pos
   elseif selectedGoTo.statKey and selectedGoTo.zoneIdx then pos = State.discoveredZones[selectedGoTo.statKey][selectedGoTo.zoneIdx] end
   if pos then
    State.goToTarget = { name = selectedGoTo.label, pos = pos }
    State.lastGoToBtnText = "Cancel Travel"
    Fn.try("ui-build", function() UI.gotoStartBtn:Set("Cancel Travel") end)
   else
    Fn.setStatus(("Status: %s not found"):format(selectedGoTo.label))
    Fn.notifyUi("Quick Travel", selectedGoTo.label .. " location not found.", 3, "map-pin")
   end
  end,
 })
 travelTab:CreateButton({
  Name = "Pin Current Position",
  Callback = function()
   local _, _, root = Fn.getCharParts()
   if root then
    Fn.setPinnedPos("GoTo", root.Position)
    Fn.setStatus("Status: Position pinned")
    Fn.notifyUi("Quick Travel", "Pinned your current position.", 3, "pin")
   end
  end,
 })
 travelTab:CreateParagraph({
  Title = "Quick Travel Info",
  Content = "Flies or floats directly to merchants, quest NPCs, training zones, or monster camps without activating autofarm.",
 })
 end
end
-- Section: 16-player-intel - rank, weight-model and training-zone classifiers, player metadata
function Fn.hasDrawing()
 local t = type(Drawing)
 return (t == "table" or t == "userdata") and type(Drawing.new) == "function"
end
function Fn.getRankEmblemMap()
 if State.rankEmblemMap then return State.rankEmblemMap end
 local map = {}
 for id, r in pairs(Const.RANK_EMBLEM_IDS) do map[id] = r end
 local foundRef = false
 Fn.try("player-intel", function()
  local sg = Fn.getScreenGui()
  local ref = sg and sg:FindFirstChild("RankEmblemFrame")
  if ref then
   foundRef = true
   for _, d in ipairs(ref:GetDescendants()) do
    if d:IsA("ImageButton") then
     local rNum = tonumber(string.match(d.Name, "^Rank(%d+)ImgBtn$"))
     local idNum = rNum and string.match(tostring(d.Image), "(%d+)")
     if rNum and idNum then map[idNum] = rNum end
    end
   end
  end end)
 if foundRef then State.rankEmblemMap = map end
 return map
end
function Fn.normalizeRankTpReqs(rawReqs, fallbackReqs)
 local reqs = {}
 local prevMax = 0
 for r = 1, 25 do
  local rawVal = (type(rawReqs) == "table") and tonumber(rawReqs[r]) or nil
  local fbVal = (type(fallbackReqs) == "table") and tonumber(fallbackReqs[r]) or nil
  local v = rawVal or fbVal
  if v and v > prevMax then
   reqs[r] = v
   prevMax = v
  else
   reqs[r] = nil
  end
 end
 return reqs
end
function Fn.getRankTpFloor(rank, reqs)
 local r = tonumber(rank)
 if not r or r < 2 or type(reqs) ~= "table" then return 0 end
 local best = 0
 local limit = math.min(math.floor(r) - 1, 25)
 for i = 1, limit do
  local v = tonumber(reqs[i])
  if v and v > best then best = v end
 end
 return best
end
function Fn.getBtZoneSurvivalFloor(zoneIdx, baseReq, chainTier, chainZoneReq)
 local ct = tonumber(chainTier) or 0
 local czr = tonumber(chainZoneReq) or 0
 if ct > 0 and czr > 0 then return czr end
 local br = tonumber(baseReq) or 0
 if (tonumber(zoneIdx) or 0) == 1 then return br end
 return br * 0.8
end
function Fn.classifyBtChainMetrics(partCount, beamCount, maxBeamW, mainX, hasCenter, tierHint)
 local th = tonumber(tierHint)
 if th and th >= 5 then return math.min(11, math.floor(th)) end
 local p = tonumber(partCount) or 0
 local b = tonumber(beamCount) or 0
 local bw = tonumber(maxBeamW) or 0
 local mx = tonumber(mainX) or 0
 if p >= 28 or b >= 7 or mx >= 3.10 then return 5 end
 if hasCenter == true or p >= 20 or mx >= 2.75 or b >= 5 then return 4 end
 if p >= 10 or mx >= 2.50 or bw >= 14.5 then return 3 end
 if b >= 4 or mx >= 2.20 or bw >= 11.0 then return 2 end
 return 1
end
function Fn.classifyFsWeightMetrics(plates, handleX, hasNeon, hasWind, hasBlackfire, hasHole, hasLightning, hasSparkles, tierHint)
 local th = tonumber(tierHint)
 if th and th >= 8 then return math.min(21, math.floor(th)) end
 local pl = tonumber(plates) or 0
 local hx = tonumber(handleX) or 0
 if hx >= 7.8 then return 9 end
 if hx >= 7.0 then return 8 end
 if pl <= 2 and hx >= 6.2 and (hasBlackfire or hasSparkles or hasNeon) then return 7 end
 if pl <= 4 and hx >= 5.6 and (hasLightning or hasSparkles) then return 6 end
 if pl >= 14 or (hasHole and hasLightning) then return 5 end
 if pl >= 10 and (hasHole or hx >= 6.1) then return 4 end
 if pl >= 8 or (hasBlackfire and not hasSparkles and pl > 2) then return 3 end
 if hasNeon or hx >= 4.8 or not hasWind then return 2 end
 return 1
end
function Fn.getLegWeightStatFloor(tag, tierHint)
 local th = tonumber(tierHint)
 if th and th >= 1 then
  return math.floor(100 * (10 ^ math.min(23, th - 1)))
 end
 if type(tag) == "string" and Const.LEG_WEIGHT_TAG_FLOORS and Const.LEG_WEIGHT_TAG_FLOORS[tag] then
  return Const.LEG_WEIGHT_TAG_FLOORS[tag]
 end
 return 0
end
function Fn.isHostilePlayer(statusText, reputation)
 if type(statusText) == "string" then
  local low = string.lower(statusText)
  if string.find(low, "villain", 1, true)
   or string.find(low, "criminal", 1, true)
   or string.find(low, "lawbreaker", 1, true) then
   return true
  end
 end
 local rep = tonumber(reputation)
 if rep ~= nil and rep < 0 then return true end
 return false
end
function Fn.classifyPlayerAlignment(statusText, reputation)
 if Fn.isHostilePlayer(statusText, reputation) then return "Hostile" end
 if type(statusText) == "string" then
  local low = string.lower(statusText)
  if string.find(low, "protector", 1, true)
   or string.find(low, "hero", 1, true)
   or string.find(low, "guardian", 1, true) then
   return "Hero"
  end
 end
 return "Neutral"
end
function Fn.formatPlayerLeaderboardSuffix(worldRank, ctBoard, ctRank, hasWorldTag)
 local wr = tonumber(worldRank) or 0
 local cr = tonumber(ctRank) or 0
 local board = (type(ctBoard) == "string") and (string.match(ctBoard, "^%s*(.-)%s*$") or "") or ""
 local parts = {}
 if wr > 0 and hasWorldTag ~= true then
  table.insert(parts, ("#W%d"):format(wr))
 end
 if board ~= "" and cr > 0 then
  local up = string.upper(board)
  if not (wr > 0 and up == "TP" and cr == wr) then
   local label = (up == "PG") and "PG Time" or board
   table.insert(parts, ("[%s #%d]"):format(label, cr))
  end
 end
 return (#parts > 0) and (" " .. table.concat(parts, " ")) or ""
end
function Fn.computePlayerThreat(myStats, targetStats, isMod, isHostile, isInvis, isDisguised)
 if isMod == true then
  return { tier = "MOD", tag = "MOD", priority = 0, ratio = math.huge, color = Color3.fromRGB(255, 45, 95) }
 end
 local ms = (type(myStats) == "table") and myStats or {}
 local ts = (type(targetStats) == "table") and targetStats or {}
 local myBT = tonumber(ms.BT) or 0
 local myFS = tonumber(ms.FS) or 0
 local myPP = tonumber(ms.PP) or 0
 local myTP = math.max(tonumber(ms.TP) or 0, myBT + myFS + myPP)
 local tBT = tonumber(ts.BT) or 0
 local tFS = tonumber(ts.FS) or 0
 local tPP = tonumber(ts.PP) or 0
 local tTP = math.max(tonumber(ts.TP) or 0, tBT + tFS + tPP)
 local tpRatio = tTP / math.max(1, myTP)
 local peakOffense = math.max(tFS, tPP) / math.max(1, myBT)
 local btVsAtk = tBT / math.max(1, math.max(myFS, myPP))
 local peakRatio = math.max(tpRatio, peakOffense)
 if peakOffense >= 5 or tpRatio >= 10 or (isHostile == true and (peakOffense >= 2 or tpRatio >= 3)) then
  return { tier = "LETHAL", tag = "LETHAL", priority = 2, ratio = peakRatio, color = Color3.fromRGB(255, 70, 70) }
 end
 if peakOffense >= 1.5 or tpRatio >= 2 or btVsAtk >= 10 or isInvis == true or isDisguised == true or (isHostile == true and (peakOffense >= 0.75 or tpRatio >= 0.75)) then
  return { tier = "HIGH", tag = "HIGH", priority = 3, ratio = peakRatio, color = Color3.fromRGB(255, 165, 55) }
 end
 if peakRatio >= 0.35 or btVsAtk >= 0.5 or isHostile == true then
  return { tier = "EVEN", tag = "EVEN", priority = 4, ratio = peakRatio, color = Color3.fromRGB(245, 220, 95) }
 end
 return { tier = "SAFE", tag = "SAFE", priority = 5, ratio = peakRatio, color = Color3.fromRGB(85, 220, 135) }
end
function Fn.formatCompactStat(val)
 local s = Fn.formatNum(val)
 return (string.gsub(s, "%.00([A-Za-z]+)$", "%1"))
end
function Fn.buildActivityCues(flags, maxCount)
 local f = (type(flags) == "table") and flags or {}
 local limit = tonumber(maxCount) or 3
 local tags = {}
 local function add(t)
  if #tags < limit then table.insert(tags, t) end
 end
 if f.isMod then add("Mod") end
 if f.isInvis then add("Invis") end
 if f.meditating then add("Med") end
 if (tonumber(f.fsWeightTier) or 0) > 0 then add("FS-W" .. tostring(math.floor(f.fsWeightTier))) end
 if (tonumber(f.btChainTier) or 0) > 0 then add("C" .. tostring(math.floor(f.btChainTier))) end
 if f.btZone then add("BT-Zone") end
 if f.fsZone then add("FS-Zone") end
 if f.ppZone then add("PP-Zone") end
 if f.repNeg then add("Rep-") end
 return tags, table.concat(tags, " · ")
end
function Fn.mapLeaderboardBoardToStat(boardTag)
 if type(boardTag) ~= "string" then return nil, nil end
 local up = string.upper(string.match(boardTag, "^%s*(.-)%s*$") or "")
 if up == "TP" then return "TP", "TP" end
 if up == "BT" then return "BT", "BT" end
 if up == "FS" then return "FS", "FS" end
 if up == "PP" then return "PP", "PP" end
 if up == "F2P" or up == "F2P_TP" then return "F2P_TP", "TP" end
 if up == "F2P_BT" then return "F2P_BT", "BT" end
 if up == "F2P_FS" then return "F2P_FS", "FS" end
 if up == "F2P_PP" then return "F2P_PP", "PP" end
 return nil, nil
end
function Fn.getLeaderboardPageAndIndex(rank)
 local r = math.floor(tonumber(rank) or 0)
 if r < 1 or r > 1000 then return nil, nil end
 return math.floor((r - 1) / 100) + 1, ((r - 1) % 100) + 1
end
function Fn.applyLeaderboardStatToEstimates(est, statKey, val)
 local e = (type(est) == "table") and est or {}
 local v = tonumber(val)
 if not v or v <= 0 or v >= math.huge then return e end
 if statKey == "BT" then
  e.BT = math.max(tonumber(e.BT) or 0, v)
  e.exactBT = math.max(tonumber(e.exactBT) or 0, v)
 elseif statKey == "FS" then
  e.FS = math.max(tonumber(e.FS) or 0, v)
  e.exactFS = math.max(tonumber(e.exactFS) or 0, v)
 elseif statKey == "PP" then
  e.PP = math.max(tonumber(e.PP) or 0, v)
  e.exactPP = math.max(tonumber(e.exactPP) or 0, v)
 elseif statKey == "TP" then
  e.TP = math.max(tonumber(e.TP) or 0, v)
  e.exactTP = math.max(tonumber(e.exactTP) or 0, v)
 end
 local sumFloor = (tonumber(e.BT) or 0) + (tonumber(e.FS) or 0) + (tonumber(e.PP) or 0) + (tonumber(e.MS) or 0) + (tonumber(e.JP) or 0)
 e.TP = math.max(tonumber(e.TP) or 0, sumFloor)
 return e
end
function Fn.ensureLeaderboardListener()
 if Conn.boardPageConn or State.destroyed then return end
 local re = Svc.ReplicatedStorage and Svc.ReplicatedStorage:FindFirstChild("RemoteEvent")
 if not re or not re:IsA("RemoteEvent") then return end
 Conn.boardPageConn = re.OnClientEvent:Connect(function(p)
  if State.destroyed or type(p) ~= "table" then return end
  if p[1] ~= "BoardPage" or type(p[2]) ~= "string" or type(p[3]) ~= "number" or type(p[4]) ~= "table" then return end
  local boardKey = p[2]
  local page = math.floor(p[3])
  local rows = p[4]
  State.lbPages = type(State.lbPages) == "table" and State.lbPages or {}
  State.lbPages[boardKey] = type(State.lbPages[boardKey]) == "table" and State.lbPages[boardKey] or {}
  State.lbPages[boardKey][page] = { rows = rows, at = os.clock() }
  local _, statKey = Fn.mapLeaderboardBoardToStat(boardKey)
  if statKey then
   State.lbByName = type(State.lbByName) == "table" and State.lbByName or {}
   for _, row in ipairs(rows) do
    if type(row) == "table" and type(row[1]) == "string" and tonumber(row[2]) then
     local nm = row[1]
     local v = tonumber(row[2])
     if v and v > 0 and v < math.huge and not string.match(nm, "^%?+$") then
      local low = string.lower(nm)
      local bucket = State.lbByName[low]
      if not bucket then bucket = {}; State.lbByName[low] = bucket end
      bucket[statKey] = math.max(bucket[statKey] or 0, v)
     end
    end
   end
  end
 end)
end
function Fn.refreshLeaderboardPage1(now)
 local t = tonumber(now) or os.clock()
 if (State.lbPage1Tick or 0) > 0 and (t - State.lbPage1Tick) < 60 then return end
 State.lbPage1Tick = t
 local lb = Svc.Workspace and Svc.Workspace:FindFirstChild("Leaderboards")
 if not lb then return end
 local specs = {
  { part = "TotalPowerLeaderBoardPart", sf = "ScrollingFrame", key = "TP", stat = "TP" },
  { part = "BodyToughnessLeaderBoardPart", sf = "ScrollingFrame", key = "BT", stat = "BT" },
  { part = "FistStrengthLeaderBoardPart", sf = "ScrollingFrame", key = "FS", stat = "FS" },
  { part = "PsychicPowerLeaderBoardPart", sf = "ScrollingFrame", key = "PP", stat = "PP" },
  { part = "FreeToPlayLeaderBoardPart", sf = "ScrollingFrame", key = "F2P_TP", stat = "TP" },
  { part = "FreeToPlayLeaderBoardPart", sf = "ScrollingFrame_FS", key = "F2P_FS", stat = "FS" },
  { part = "FreeToPlayLeaderBoardPart", sf = "ScrollingFrame_BT", key = "F2P_BT", stat = "BT" },
  { part = "FreeToPlayLeaderBoardPart", sf = "ScrollingFrame_PP", key = "F2P_PP", stat = "PP" },
 }
 State.lbPage1Cache = type(State.lbPage1Cache) == "table" and State.lbPage1Cache or {}
 State.lbByName = type(State.lbByName) == "table" and State.lbByName or {}
 for _, sp in ipairs(specs) do
  local part = lb:FindFirstChild(sp.part)
  local sg = part and part:FindFirstChildOfClass("SurfaceGui")
  local sf = sg and sg:FindFirstChild(sp.sf)
  if sf then
   local arr = State.lbPage1Cache[sp.key]
   if not arr then arr = {}; State.lbPage1Cache[sp.key] = arr end
   for i = 1, 100 do
    local sObj = sf:FindFirstChild("Score" .. i)
    if sObj then
     local v = tonumber(sObj:GetAttribute("NumRaw"))
     if (not v or v <= 0) and sObj:IsA("TextLabel") then
      v = Fn.parseStatText(sObj.Text)
     end
     if v and v > 0 and v < math.huge then
      arr[i] = v
      local nObj = sf:FindFirstChild("Name" .. i)
      if nObj and nObj:IsA("TextLabel") then
       local nm = string.match(nObj.Text, "^%d+%)%s+(.+)$")
       if nm and nm ~= "" and not string.match(nm, "^%?+$") then
        local low = string.lower(nm)
        local bucket = State.lbByName[low]
        if not bucket then bucket = {}; State.lbByName[low] = bucket end
        bucket[sp.stat] = math.max(bucket[sp.stat] or 0, v)
       end
      end
     end
    end
   end
  end
 end
end
function Fn.refreshEspLeaderboards()
 State.lbPages = {}
 State.lbAskedAt = {}
 State.lbPage1Tick = 0
 State.lbPage1Cache = {}
 if type(State.espEntries) == "table" then
  for _, ent in pairs(State.espEntries) do
   if type(ent) == "table" then ent.lastLbCheck = 0 end
  end
 end
 Fn.refreshLeaderboardPage1(os.clock())
end
function Fn.lookupLeaderboardRankStat(boardKey, rank, now)
 local t = tonumber(now) or os.clock()
 Fn.ensureLeaderboardListener()
 Fn.refreshLeaderboardPage1(t)
 local page, idx = Fn.getLeaderboardPageAndIndex(rank)
 if not page then return nil end
 if page == 1 then
  local p1 = State.lbPage1Cache and State.lbPage1Cache[boardKey]
  local v = p1 and tonumber(p1[idx]) or nil
  if v and v > 0 and v < math.huge then return v end
  return nil
 end
 local cached = State.lbPages and State.lbPages[boardKey] and State.lbPages[boardKey][page]
 local staleVal = nil
 if cached and type(cached.rows) == "table" and type(cached.rows[idx]) == "table" then
  local cv = tonumber(cached.rows[idx][2])
  if cv and cv > 0 and cv < math.huge then
   if (t - (cached.at or 0)) <= 300 then return cv end
   staleVal = cv
  end
 end
 State.lbAskedAt = type(State.lbAskedAt) == "table" and State.lbAskedAt or {}
 local askKey = tostring(boardKey) .. ":" .. tostring(page)
 local lastAsk = tonumber(State.lbAskedAt[askKey]) or 0
 if (t - lastAsk) >= 15.0 and (t - (State.lbLastReqTick or 0)) >= 0.4 then
  State.lbAskedAt[askKey] = t
  State.lbLastReqTick = t
  Fn.fireRemote({ "BoardPage_Request", boardKey, page })
 end
 return staleVal
end
function Fn.buildPlayerEstText(estStats, mem)
 local es = (type(estStats) == "table") and estStats or {}
 local m = (type(mem) == "table") and mem or {}
 local parts = {}
 local exactTP = tonumber(es.exactTP) or 0
 local tp = tonumber(es.TP) or 0
 if exactTP > 0 and exactTP >= tp then
  table.insert(parts, "TP:" .. Fn.formatCompactStat(exactTP))
 elseif tp > 0 then
  table.insert(parts, "TP:" .. Fn.formatCompactStat(tp) .. "+")
 end
 local exactPP = tonumber(es.exactPP) or 0
 local pp = tonumber(es.PP) or tonumber(m.maxPP) or 0
 if exactPP > 0 and exactPP >= pp then
  table.insert(parts, "PP:" .. Fn.formatCompactStat(exactPP))
 elseif pp > 0 then
  table.insert(parts, "PP:" .. Fn.formatCompactStat(pp) .. "+")
 elseif type(m.auras) == "table" and m.auras.PP then
  table.insert(parts, "PP Aura")
 end
 local exactFS = tonumber(es.exactFS) or 0
 local fs = tonumber(es.FS) or tonumber(m.maxFS) or 0
 if exactFS > 0 and exactFS >= fs then
  table.insert(parts, "FS:" .. Fn.formatCompactStat(exactFS))
 elseif m.fsBallTier == "Black" and fs <= 1e18 then
  table.insert(parts, "FS:>>100Qa")
 elseif m.fsBallTier == "White" and fs <= 1e17 then
  table.insert(parts, "FS:100Qa+")
 elseif fs > 0 then
  table.insert(parts, "FS:" .. Fn.formatCompactStat(fs) .. "+")
 end
 local exactBT = tonumber(es.exactBT) or 0
 local bt = tonumber(es.BT) or tonumber(m.maxBT) or 0
 if exactBT > 0 and exactBT >= bt then
  table.insert(parts, "BT:" .. Fn.formatCompactStat(exactBT))
 elseif bt > 0 then
  table.insert(parts, "BT:" .. Fn.formatCompactStat(bt) .. "+")
 end
 local msStat = tonumber(es.MS) or tonumber(m.maxMSStat) or 0
 local jpStat = tonumber(es.JP) or tonumber(m.maxJPStat) or 0
 local mobMin = math.min(msStat, jpStat)
 if mobMin >= 1e6 and #parts < 4 then
  table.insert(parts, "Mob:" .. Fn.formatCompactStat(mobMin) .. "+")
 end
 if #parts == 0 then
  if (tonumber(m.maxGDB) or 0) > 0 then table.insert(parts, ("GDB+%d"):format(math.floor(m.maxGDB))) end
  if (tonumber(m.maxWS) or 0) >= 25 then table.insert(parts, ("WS:%d"):format(math.floor(m.maxWS + 0.5))) end
  if m.hasWeight then table.insert(parts, m.legWeightTag or "Leg Wt") end
 end
 if #parts > 0 then return table.concat(parts, " · ") end
 return "No Cues Yet"
end
function Fn.getLocalCombatStats()
 local cpd = Fn.getClientData()
 local bt = tonumber(Fn.getStatValue("BT")) or 0
 local fs = tonumber(Fn.getStatValue("FS")) or 0
 local pp = tonumber(Fn.getStatValue("PP")) or 0
 local ms = tonumber(Fn.getStatValue("MS")) or 0
 local jp = tonumber(Fn.getStatValue("JP")) or 0
 local tp = math.max(tonumber(cpd and cpd.TotalPower) or 0, bt + fs + pp + ms + jp)
 return { BT = bt, FS = fs, PP = pp, MS = ms, JP = jp, TP = tp }
end
function Fn.getRankTpReqs()
 if State.rankTpReqsCache then return State.rankTpReqsCache end
 local rawReqs = {}
 local names = {}
 local crcMod = Fn.getCRCMod()
 local rInfo = crcMod and crcMod.DataStorage and crcMod.DataStorage.Rank_INFO
 local foundRankInfo = false
 if type(rInfo) == "table" then
  for r = 1, 25 do
   local entry = rInfo[r]
   if type(entry) == "table" then
    if type(entry.NextRankReq) == "table" and tonumber(entry.NextRankReq.TotalPower) then
     rawReqs[r] = tonumber(entry.NextRankReq.TotalPower)
    end
    foundRankInfo = true
    local nick = entry.Nickname or entry.RankName or entry.Name
    if type(nick) == "string" and nick ~= "" then
     local shortNick = string.match(nick, "^(.-)%s*%-%s*Class") or nick
     names[r] = shortNick
    end
   end
  end
  local reqs = Fn.normalizeRankTpReqs(rawReqs, Const.RANK_TP_REQS)
  if foundRankInfo then State.rankTpReqsCache = reqs; State.rankNameMap = names end
  return reqs
 end
 return Fn.normalizeRankTpReqs(rawReqs, Const.RANK_TP_REQS)
end
function Fn.getRankNameMap()
 if not State.rankNameMap then Fn.getRankTpReqs() end
 return State.rankNameMap or {}
end
function Fn.getPlayerMemory(plr)
 local key = (plr and plr.UserId and plr.UserId ~= 0) and plr.UserId or (plr and plr.Name or "unknown")
 local mem = State.espPlayerMemory[key]
 if not mem then
  mem = {
   maxApparentRank = 0, maxPP = 0, exactPP = 0, maxFS = 0, maxBT = 0, maxWS = 0, maxJP = 0, maxMSStat = 0, maxJPStat = 0, maxGDB = 0,
   hasWeight = false, btChainsEquipped = false, fsWeightsEquipped = false, hasBtTool = false, hasFsTool = false,
   btChainTier = 0, fsWeightTier = 0, btZoneName = nil, fsZoneName = nil, ppZoneName = nil, legWeightTag = nil,
   fsBallTier = nil, fsSphereLvl = 0, hasBulletPunch = false, bulletTier = 0, auras = {},
   isMod = false, reputation = nil, hasVip = false,
  }
  State.espPlayerMemory[key] = mem
 end
 return mem
end
function Fn.getFsWeightReq(tier)
 if not tier or tier <= 0 then return 0 end
 local cds = Fn.getCDS()
 local fw = cds and type(cds.FS_Weight) == "table" and asTable(cds.FS_Weight[tier]) or nil
 local req = fw and type(fw.Req) == "table" and tonumber(fw.Req.FistStrength) or nil
 if req and req > 0 then return req end
 for _, item in ipairs(Const.FS_WEIGHT_TIERS) do
  if item.tier == tier then return item.reqFS end
 end
 return 2.5e14
end
function Fn.classifyBtChainModel(obj)
 if not obj then return 1 end
 local partCount, beamCount, maxBeamW, mainX, hasCenter = 0, 0, 0, 0, false
 local list = { obj }
 for _, d in ipairs(obj:GetDescendants()) do table.insert(list, d) end
 for _, d in ipairs(list) do
  if d:IsA("BasePart") then
   partCount = partCount + 1
   if d.Name == "MainPart" then mainX = math.max(mainX, d.Size.X) end
   if d.Name == "Center" then hasCenter = true end
  elseif d:IsA("Beam") then
   beamCount = beamCount + 1
   maxBeamW = math.max(maxBeamW, tonumber(d.Width0) or 0)
  end
 end
 local tierHint = tonumber(obj:GetAttribute("Tier"))
 if not tierHint then
  local n = tonumber(string.match(tostring(obj.Name), "(%d+)$"))
  if n and n >= 5 and n <= 11 then tierHint = n end
 end
 return Fn.classifyBtChainMetrics(partCount, beamCount, maxBeamW, mainX, hasCenter, tierHint)
end
function Fn.classifyFsWeightModel(obj)
 if not obj then return 1 end
 local plates, handleX, hasNeon = 0, 0, false
 local hasWind, hasBlackfire, hasHole, hasLightning, hasSparkles = false, false, false, false, false
 local list = { obj }
 for _, d in ipairs(obj:GetDescendants()) do table.insert(list, d) end
 for _, d in ipairs(list) do
  if d:IsA("BasePart") then
   local low = string.lower(d.Name)
   if low == "handle" or low == "mainpart" or low == "bar" then
    handleX = math.max(handleX, d.Size.X)
   elseif string.find(low, "plate", 1, true) then
    plates = plates + 1
   end
   if d.Material == Enum.Material.Neon then hasNeon = true end
  elseif d:IsA("ParticleEmitter") then
   local tex = tostring(d.Texture)
   if string.find(tex, "10357918337", 1, true) then hasWind = true end
   if string.find(tex, "11025877566", 1, true) then hasBlackfire = true end
   if string.find(tex, "10357952493", 1, true) then hasHole = true end
   if string.find(tex, "10080798513", 1, true) then hasLightning = true end
   if string.find(tex, "sparkles_main", 1, true) then hasSparkles = true end
  end
 end
 local tierHint = tonumber(obj:GetAttribute("Tier"))
 if not tierHint then
  local n = tonumber(string.match(tostring(obj.Name), "(%d+)$"))
  if n and n >= 8 and n <= 21 then tierHint = n end
 end
 return Fn.classifyFsWeightMetrics(plates, handleX, hasNeon, hasWind, hasBlackfire, hasHole, hasLightning, hasSparkles, tierHint)
end
function Fn.classifyLegWeightModel(obj)
 if not obj then return "Leg Wt" end
 if obj:IsA("BasePart") then
  local c = obj.Color
  if c.R > 0.7 and c.G < 0.2 and c.B < 0.2 then return "Red Wt" end
  if c.R > 0.7 and c.G > 0.7 and c.B < 0.2 then return "Yellow Wt" end
  return "White Wt"
 end
 for _, d in ipairs(obj:GetDescendants()) do
  if d:IsA("BasePart") and d.Material == Enum.Material.ForceField then
   local c = d.Color
   if c.R > 0.6 and c.G > 0.4 and c.B < 0.35 then return "Gold Wt" end
   if c.R > 0.4 and c.G < 0.2 and c.B < 0.2 then return "Crimson Wt" end
   if c.B > 0.6 and c.R < 0.25 then return "Blue Wt" end
   if c.R > 0.35 and c.B > 0.35 and c.G < 0.35 then return "Purple Wt" end
   if c.R > 0.75 and c.G > 0.75 and c.B > 0.75 then return "Silver Wt" end
  end
 end
 return "Leg Wt"
end
function Fn.detectPlayerTrainingZone(rootPos)
 if typeof(rootPos) ~= "Vector3" or not State.discoveredZoneParts then return {} end
 local hits = {}
 local margin = Vector3.new(1.5, 5, 1.5)
 for _, statKey in ipairs({ "BT", "FS", "PP" }) do
  local bestIdx, bestDist = nil, math.huge
  local cfgZones = Const.STAT_CONFIGS[statKey].zones
  local parts = State.discoveredZoneParts[statKey] or {}
  for idx, z in ipairs(cfgZones) do
   local part = parts[idx]
   if part and part.Parent and part:IsA("BasePart") then
    local loc = part.CFrame:PointToObjectSpace(rootPos)
    local h = part.Size * 0.5 + margin
    if math.abs(loc.X) <= h.X and math.abs(loc.Y) <= h.Y and math.abs(loc.Z) <= h.Z then
     local d = (part.Position - rootPos).Magnitude
     if d < bestDist then bestDist = d; bestIdx = idx end
    end
   end
  end
  if bestIdx then hits[statKey] = { idx = bestIdx, zone = cfgZones[bestIdx] } end
 end
 return hits
end
function Fn.classifyBallTierFromPart(part)
 if not part or not part:IsA("BasePart") or Const.STATIC_EFFECT_NAMES[part.Name] then return nil end
 local spNum = tonumber(string.match(part.Name, "^EnergySphere(%d+)$"))
 if spNum then
  if spNum > 10 then return "Sphere:" .. tostring(spNum) end
  if spNum == 10 then return "Black" end
  if spNum == 9 then return "White" end
  if spNum >= 1 then return "Sphere:" .. tostring(spNum) end
 end
 local bpNum = tonumber(string.match(part.Name, "^BulletPunch(%d+)$")) or tonumber(string.match(part.Name, "^LaserBeam(%d+)$"))
 if bpNum then return "Bullet:" .. tostring(bpNum) end
 local saNum = tonumber(string.match(part.Name, "^SoulAttack(%d+)$"))
 if saNum then return "Soul:" .. tostring(saNum) end
 local ln = string.lower(part.Name)
 if string.find(ln, "humanoid", 1, true) or string.find(ln, "torso", 1, true) or string.find(ln, "head", 1, true) or string.find(ln, "hitbox", 1, true) then
  return nil
 end
 local shotLvl = (type(part.GetAttribute) == "function") and tonumber(part:GetAttribute("ShotLevel")) or nil
 if shotLvl and shotLvl >= 1 and (part.Name == "LaserBeam" or string.find(ln, "bullet", 1, true) or part.Material == Enum.Material.Neon) then
  return "Bullet:" .. tostring(shotLvl)
 end
 if part.Name == "LaserBeam" or string.find(ln, "bulletpunch", 1, true) or string.find(ln, "bullet", 1, true) then
  return "Bullet"
 end
 if string.find(ln, "soulattack", 1, true) then
  return "Soul"
 end
 local sz = part.Size
 local maxD = math.max(sz.X, sz.Y, sz.Z)
 if maxD < 6 then return nil end
 local isBallShape = part:IsA("Part") and part.Shape == Enum.PartType.Ball
 if not isBallShape and part:FindFirstChildOfClass("SpecialMesh") then
  local sm = part:FindFirstChildOfClass("SpecialMesh")
  if sm.MeshType == Enum.MeshType.Sphere then isBallShape = true end
 end
 if not isBallShape and not (string.find(ln, "ball", 1, true) or string.find(ln, "sphere", 1, true) or string.find(ln, "orb", 1, true) or string.find(ln, "blast", 1, true) or string.find(ln, "energy", 1, true)) then
  return nil
 end
 local c = part.Color
 local lum = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
 local sat = math.max(c.R, c.G, c.B) - math.min(c.R, c.G, c.B)
 if lum <= 0.15 and maxD >= 8 then return "Black" end
 if lum >= 0.85 and sat <= 0.15 and maxD >= 8 then return "White" end
 return nil
end
function Fn.resolveSkillLookStatFloor(skillKey, lookLevel, liveInfo)
 if type(skillKey) ~= "string" or skillKey == "" then return nil, nil, nil end
 local normKey = (skillKey == "Intent" and "KillingIntent") or (skillKey == "Soul" and "Hellfire") or skillKey
 local entry = (type(liveInfo) == "table" and liveInfo[normKey]) or (Const.SKILL_LOOK_FALLBACK and Const.SKILL_LOOK_FALLBACK[normKey]) or nil
 if type(entry) ~= "table" or type(entry.Steps) ~= "table" or #entry.Steps == 0 then
  return nil, nil, normKey
 end
 local lvl = math.floor(tonumber(lookLevel) or 0)
 if lvl < 2 then return nil, nil, normKey end
 local idx = math.clamp(lvl - 1, 1, #entry.Steps)
 local floorVal = tonumber(entry.Steps[idx])
 if not floorVal or floorVal <= 0 then return nil, nil, normKey end
 local statMap = { FistStrength = "FS", BodyToughness = "BT", PsychicPower = "PP", MovementSpeed = "MS", JumpForce = "JP" }
 local statKey = statMap[entry.Stat]
 if not statKey then return nil, nil, normKey end
 return statKey, floorVal, normKey
end
function Fn.recordSkillLookForPlayer(plr, skillKey, lookLevel)
 if not plr or plr == LocalPlayer then return end
 local cds = Fn.getCDS()
 local statKey, floorVal = Fn.resolveSkillLookStatFloor(skillKey, lookLevel, cds and cds.SkillLook_INFO)
 if not statKey or not floorVal or floorVal <= 0 then return end
 local mem = Fn.getPlayerMemory(plr)
 if statKey == "FS" then
  if floorVal > mem.maxFS then mem.maxFS = floorVal end
 elseif statKey == "BT" then
  if floorVal > mem.maxBT then mem.maxBT = floorVal end
 elseif statKey == "PP" then
  if floorVal > mem.maxPP then mem.maxPP = floorVal end
 elseif statKey == "MS" then
  if floorVal > (mem.maxMSStat or 0) then mem.maxMSStat = floorVal end
 elseif statKey == "JP" then
  if floorVal > (mem.maxJPStat or 0) then mem.maxJPStat = floorVal end
 end
 State.espMetaCache[plr] = nil
end
function Fn.recordBallCueForPlayer(plr, tier)
 if not plr or plr == LocalPlayer or not tier then return end
 local mem = Fn.getPlayerMemory(plr)
 if tier == "Black" then
  mem.fsBallTier = "Black"
  mem.fsSphereLvl = math.max(mem.fsSphereLvl or 0, 10)
  if 1e18 > mem.maxFS then mem.maxFS = 1e18 end
 elseif tier == "White" then
  if mem.fsBallTier ~= "Black" then mem.fsBallTier = "White" end
  mem.fsSphereLvl = math.max(mem.fsSphereLvl or 0, 9)
  if 1e17 > mem.maxFS then mem.maxFS = 1e17 end
 elseif string.sub(tier, 1, 7) == "Sphere:" then
  local lvl = tonumber(string.sub(tier, 8))
  if lvl and lvl >= 1 then
   if lvl > (mem.fsSphereLvl or 0) then mem.fsSphereLvl = lvl end
   if lvl >= 10 then mem.fsBallTier = "Black" elseif lvl == 9 and mem.fsBallTier ~= "Black" then mem.fsBallTier = "White" end
   local sFloor = (lvl >= 10 and 1e18) or (lvl == 9 and 1e17) or (lvl == 8 and 1e11) or (lvl >= 5 and 1e7) or (Fn.getSkillMeta("SpherePunch").statReq or 1000)
   if sFloor > mem.maxFS then mem.maxFS = sFloor end
  end
 elseif tier == "Bullet" or string.sub(tier, 1, 7) == "Bullet:" then
  mem.hasBulletPunch = true
  local bLvl = tonumber(string.sub(tier, 8))
  if bLvl and bLvl > (mem.bulletTier or 0) then mem.bulletTier = bLvl end
  local bl = mem.bulletTier or 0
  local bFloor = (bl >= 10 and 1e24) or (bl >= 8 and 1e18) or (bl >= 6 and 1e15) or (bl >= 5 and 1e12) or (bl >= 4 and 1e10) or (bl >= 3 and 1e8) or (bl >= 2 and 1e6) or (Fn.getSkillMeta("BulletPunch").statReq or 1e5)
  if bFloor > mem.maxFS then mem.maxFS = bFloor end
 elseif tier == "Soul" or string.sub(tier, 1, 5) == "Soul:" then
  local sFloor = Fn.getSkillMeta("SoulAttack").statReq or 1e6
  if sFloor > mem.maxPP then mem.maxPP = sFloor end
 end
end
function Fn.inspectEffectPart(inst)
 if State.destroyed or not inst then return end
 local function scanPart(part)
  local tier = Fn.classifyBallTierFromPart(part)
  if not tier then return end
  local shooterUid = (type(part.GetAttribute) == "function") and tonumber(part:GetAttribute("Shooter")) or nil
  if shooterUid and shooterUid > 0 then
   local shooterPlr = Svc.Players:GetPlayerByUserId(shooterUid)
   if shooterPlr and shooterPlr ~= LocalPlayer then
    Fn.recordBallCueForPlayer(shooterPlr, tier)
    State.espMetaCache[shooterPlr] = nil
   end
   return
  end
  local isBullet = (tier == "Bullet" or string.sub(tier, 1, 7) == "Bullet:")
  local bestPlr, bestDist, bestScore = nil, 24, 24
  for _, plr in ipairs(Svc.Players:GetPlayers()) do
   if plr ~= LocalPlayer and plr.Character then
    local root = plr.Character:FindFirstChild("HumanoidRootPart") or plr.Character.PrimaryPart
    if root then
     local d = (root.Position - part.Position).Magnitude
     if d <= 24 then
      local snd
      if isBullet then
       snd = plr.Character:FindFirstChild("BulletPunchSound", true) or plr.Character:FindFirstChild("BulletPunch", true)
      else
       snd = plr.Character:FindFirstChild("EnergySphereUseSound", true)
      end
      local score = snd and (d * 0.5) or d
      if score < bestScore or (score == bestScore and d < bestDist) then
       bestScore = score
       bestDist = d
       bestPlr = plr
      end
     end
    end
   end
  end
  if bestPlr and isBullet then
   local monsters = Svc.Workspace:FindFirstChild("Monsters")
   if monsters then
    for _, m in ipairs(monsters:GetChildren()) do
     local mr = m:FindFirstChild("HumanoidRootPart")
     if mr and mr:IsA("BasePart") then
      local md = (mr.Position - part.Position).Magnitude
      if md <= 28 and md < bestDist then return end
     end
    end
   end
  end
  if bestPlr then
   Fn.recordBallCueForPlayer(bestPlr, tier)
   State.espMetaCache[bestPlr] = nil
  end
 end
 if inst:IsA("BasePart") then scanPart(inst) end
 for _, d in ipairs(inst:GetDescendants()) do
  if d:IsA("BasePart") then scanPart(d) end
 end
end
function Fn.ensureBallObserver()
 if not Conn.skillLookRemoteConn then
  local re = Svc.ReplicatedStorage:FindFirstChild("RemoteEvent")
  if re and re:IsA("RemoteEvent") then
   Conn.skillLookRemoteConn = re.OnClientEvent:Connect(function(pkt)
    if not State.destroyed and Cfg.espEnabled and type(pkt) == "table" and pkt[1] == "SkillLook" then
     local plr = pkt[4]
     if typeof(plr) == "Instance" and plr:IsA("Player") then
      Fn.try("skill-look", Fn.recordSkillLookForPlayer, plr, pkt[2], pkt[3])
     end
    end
   end)
  end
 end
 if not Conn.skillLookTagConn and Svc.CollectionService then
  local function inspectTagged(inst)
   if State.destroyed or not Cfg.espEnabled or not inst or type(inst.GetAttribute) ~= "function" then return end
   local look = inst:GetAttribute("Look")
   local lvl = tonumber(inst:GetAttribute("LookLevel"))
   local uid = tonumber(inst:GetAttribute("LookBy"))
   if type(look) == "string" and lvl and lvl >= 2 and uid and uid > 0 then
    local plr = Svc.Players:GetPlayerByUserId(uid)
    if plr then Fn.try("skill-look", Fn.recordSkillLookForPlayer, plr, look, lvl) end
   end
  end
  Conn.skillLookTagConn = Svc.CollectionService:GetInstanceAddedSignal("SkillLook"):Connect(function(inst)
   task.defer(inspectTagged, inst)
  end)
  for _, inst in ipairs(Svc.CollectionService:GetTagged("SkillLook")) do
   inspectTagged(inst)
  end
 end
 local ef = Svc.Workspace:FindFirstChild("Effects")
 if Conn.fxBallConn and State.ballEffectsRef and State.ballEffectsRef.Parent and State.ballEffectsRef == ef then
  return
 end
 if Conn.fxBallConn then
  Fn.try("player-intel", function() Conn.fxBallConn:Disconnect() end)
  Conn.fxBallConn = nil
 end
 State.ballEffectsRef = ef
 if not ef then return end
 Conn.fxBallConn = ef.ChildAdded:Connect(function(ch)
  if not State.destroyed and Cfg.espEnabled then
 task.defer(function() Fn.try("inspect-effect", Fn.inspectEffectPart, ch) end)
  end
 end)
end
function Fn.isPlayerInvisible(plr, char)
 local invisPP = tonumber(plr:GetAttribute("SPTS_Invisible"))
 if invisPP and invisPP > 0 then
  local mem = Fn.getPlayerMemory(plr)
  mem.exactPP = invisPP
  if invisPP > mem.maxPP then mem.maxPP = invisPP end
 end
 local myPP = Fn.getStatValue("PP")
 local partHidden, anyTranslucent = false, false
 if char then
  for _, pName in ipairs({ "UpperTorso", "Torso", "LowerTorso", "Head" }) do
   local p = char:FindFirstChild(pName)
   if p and p:IsA("BasePart") then
    if p.Transparency >= 0.9 or p.LocalTransparencyModifier >= 0.9 then
     partHidden = true
     anyTranslucent = true
     break
    elseif p.Transparency > 0.01 or p.LocalTransparencyModifier > 0.01 then
     anyTranslucent = true
    end
   end
  end
 end
 local isInvis = partHidden or (invisPP ~= nil and invisPP >= myPP)
 local needsGhost = isInvis or anyTranslucent or (invisPP ~= nil and invisPP > 0)
 return isInvis, invisPP, needsGhost
end
function Fn.getPlayerRankInfo(plr, char)
 local emblemMap = Fn.getRankEmblemMap()
 local reqs = Fn.getRankTpReqs()
 local rankNames = Fn.getRankNameMap()
 local mem = Fn.getPlayerMemory(plr)
 local apparentRank = nil
 if char then
  local rkGui = nil
  for _, d in ipairs(char:GetDescendants()) do
   local dn = d.Name
   if dn == "SPTS_RK_BG" then
    rkGui = d
   elseif dn == "SPTS_FS_AURA" then
    mem.auras.FS = true
   elseif dn == "SPTS_PP_AURA" then
    mem.auras.PP = true
   elseif dn == "SPTS_MS_AURA" then
    mem.auras.MS = true
   elseif dn == "IsAura_Obj" and (d:IsA("Attachment") or d:IsA("ParticleEmitter")) then
    mem.auras.ANY = true
   elseif d:IsA("BasePart") and not (d.Parent and d.Parent:IsA("Accessory")) then
    local bTier = Fn.classifyBallTierFromPart(d)
    if bTier then Fn.recordBallCueForPlayer(plr, bTier) end
   end
  end
  local rImg = rkGui and rkGui:FindFirstChild("RankImg")
  if rImg and (rImg:IsA("ImageLabel") or rImg:IsA("ImageButton")) then
   local idNum = string.match(tostring(rImg.Image), "(%d+)")
   if idNum and emblemMap[idNum] then
    apparentRank = emblemMap[idNum]
    if apparentRank > mem.maxApparentRank then mem.maxApparentRank = apparentRank end
   end
  end
 end
 local directRealRank = tonumber(plr:GetAttribute("Rank")) or tonumber(plr:GetAttribute("RealRank"))
 if not directRealRank then
  local ls = plr:FindFirstChild("leaderstats") or plr:FindFirstChild("PrivateStats")
  local rObj = ls and ls:FindFirstChild("Rank")
  if rObj and tonumber(rObj.Value) then directRealRank = tonumber(rObj.Value) end
 end
 local invisPP = tonumber(plr:GetAttribute("SPTS_Invisible"))
 if invisPP and invisPP > 0 then
  mem.exactPP = invisPP
  if invisPP > mem.maxPP then mem.maxPP = invisPP end
 end
 local isMod = plr:GetAttribute("IsModerator") == true
 if isMod then mem.isMod = true end
 local repVal = tonumber(plr:GetAttribute("Reputation"))
 if repVal ~= nil then mem.reputation = repVal end
 if plr:GetAttribute("VIPTag") ~= nil and plr:GetAttribute("VIPTag") ~= false then mem.hasVip = true end
 local gdb = tonumber(plr:GetAttribute("GuideDamageBonus")) or 0
 if gdb > mem.maxGDB then mem.maxGDB = gdb end
 local bp = plr:FindFirstChild("Backpack")
 local function inChar(name) return char ~= nil and char:FindFirstChild(name) ~= nil end
 local function inBp(name) return bp ~= nil and bp:FindFirstChild(name) ~= nil end
 local btObj = char and char:FindFirstChild("SPTS_BT_Weight")
 local activeBtTier = 0
 if btObj then
  mem.btChainsEquipped = true
  activeBtTier = Fn.classifyBtChainModel(btObj)
  if activeBtTier > (mem.btChainTier or 0) then mem.btChainTier = activeBtTier end
  local cFloor = Fn.getChainAreaStart(mem.btChainTier)
  if cFloor > mem.maxBT then mem.maxBT = cFloor end
 else
  mem.btChainsEquipped = false
  if inChar("BTWeight") or inBp("BTWeight") then
   mem.hasBtTool = true
   local c1Floor = Fn.getChainAreaStart(1)
   if c1Floor <= 0 then c1Floor = 2.5e13 end
   if c1Floor > mem.maxBT then mem.maxBT = c1Floor end
  end
 end
 local fsObj = char and (char:FindFirstChild("SPTS_Dumbell_Weight") or char:FindFirstChild("SPTS_FS_Weight"))
 if fsObj or inChar("Fist Training2") then
  mem.fsWeightsEquipped = true
  local fw1Floor = Fn.getFsWeightReq(1)
  if fsObj then
   local fTier = Fn.classifyFsWeightModel(fsObj)
   if fTier > (mem.fsWeightTier or 0) then mem.fsWeightTier = fTier end
   local fFloor = Fn.getFsWeightReq(mem.fsWeightTier)
   if fFloor > mem.maxFS then mem.maxFS = fFloor end
  elseif fw1Floor > mem.maxFS then
   mem.maxFS = fw1Floor
  end
 else
  mem.fsWeightsEquipped = false
  if inBp("Fist Training2") then
   mem.hasFsTool = true
   local fw1Floor = Fn.getFsWeightReq(1)
   if fw1Floor > mem.maxFS then mem.maxFS = fw1Floor end
  end
 end
 local legObj = char and char:FindFirstChild("SPTS_Weight")
 if legObj then
  mem.hasWeight = true
  mem.legWeightTag = Fn.classifyLegWeightModel(legObj)
  local lwFloor = Fn.getLegWeightStatFloor(mem.legWeightTag, legObj:GetAttribute("Tier"))
  if lwFloor > (mem.maxMSStat or 0) then mem.maxMSStat = lwFloor end
  if lwFloor > (mem.maxJPStat or 0) then mem.maxJPStat = lwFloor end
 end
 if mem.auras.FS and mem.maxFS == 0 then mem.maxFS = 100 end
 if mem.auras.PP and mem.maxPP == 0 then mem.maxPP = 100 end
 if mem.auras.MS and (mem.maxMSStat or 0) == 0 then mem.maxMSStat = 100 end
 local hum = char and char:FindFirstChildOfClass("Humanoid")
 local inBtZone, inFsZone, inPpZone = false, false, false
 local espRoot = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
 if espRoot then
  local zHits = Fn.detectPlayerTrainingZone(espRoot.Position)
  if zHits.BT and hum and hum.Health > 0 then
   inBtZone = true
   local zIdx = zHits.BT.zone.zoneIdx or zHits.BT.idx
   local chainZoneReq = (activeBtTier > 0) and Fn.getBtZoneReq(activeBtTier, zIdx) or nil
   local reqBT = Fn.getBtZoneSurvivalFloor(zIdx, zHits.BT.zone.req, activeBtTier, chainZoneReq)
   if reqBT > mem.maxBT then mem.maxBT = reqBT; mem.btZoneName = zHits.BT.zone.name end
  end
  if zHits.FS and (inChar("Fist Training") or inChar("Fist Training2")) then
   inFsZone = true
   local reqFS = Fn.getLiveZoneReq("FS", zHits.FS.zone)
   if reqFS > mem.maxFS then mem.maxFS = reqFS; mem.fsZoneName = zHits.FS.zone.name end
  end
  if zHits.PP and (inChar("Meditate") or mem.auras.PP) then
   inPpZone = true
   local reqPP = Fn.getLiveZoneReq("PP", zHits.PP.zone)
   if reqPP > mem.maxPP then mem.maxPP = reqPP; mem.ppZoneName = zHits.PP.zone.name end
  end
 end
 if hum then
  local ws = tonumber(hum.WalkSpeed) or 0
  if ws > 16 and ws > mem.maxWS then mem.maxWS = ws end
  if hum.UseJumpPower then
   local jp = tonumber(hum.JumpPower) or 0
   if jp > 50 and jp > mem.maxJP then mem.maxJP = jp end
  end
 end
 local nowLb = os.clock()
 Fn.ensureLeaderboardListener()
 Fn.refreshLeaderboardPage1(nowLb)
 local worldRank = tonumber(plr:GetAttribute("WorldRank")) or 0
 local ctBoard = plr:GetAttribute("ChatTagBoard")
 local ctRank = tonumber(plr:GetAttribute("ChatTagRank")) or 0
 local lbEst = {
  BT = mem.maxBT,
  FS = mem.maxFS,
  PP = mem.maxPP,
  MS = mem.maxMSStat or 0,
  JP = mem.maxJPStat or 0,
  TP = 0,
  exactBT = mem.lbBT or 0,
  exactFS = mem.lbFS or 0,
  exactPP = math.max(mem.exactPP or 0, mem.lbPP or 0),
  exactTP = mem.lbTP or 0,
 }
 local byName = State.lbByName and State.lbByName[string.lower(plr.Name)]
 if type(byName) == "table" then
  for _, sk in ipairs({ "BT", "FS", "PP", "TP" }) do
   if byName[sk] then Fn.applyLeaderboardStatToEstimates(lbEst, sk, byName[sk]) end
  end
 end
 if worldRank >= 1 and worldRank <= 1000 then
  local tpVal = Fn.lookupLeaderboardRankStat("TP", worldRank, nowLb)
  if tpVal then Fn.applyLeaderboardStatToEstimates(lbEst, "TP", tpVal) end
 end
 local lbKey, lbStatKey = Fn.mapLeaderboardBoardToStat(ctBoard)
 if lbKey and lbStatKey and ctRank >= 1 and ctRank <= 1000 then
  local bVal = Fn.lookupLeaderboardRankStat(lbKey, ctRank, nowLb)
  if bVal then Fn.applyLeaderboardStatToEstimates(lbEst, lbStatKey, bVal) end
 end
 if lbEst.exactBT > 0 then mem.lbBT = lbEst.exactBT; if lbEst.exactBT > mem.maxBT then mem.maxBT = lbEst.exactBT end end
 if lbEst.exactFS > 0 then mem.lbFS = lbEst.exactFS; if lbEst.exactFS > mem.maxFS then mem.maxFS = lbEst.exactFS end end
 if lbEst.exactPP > 0 then mem.lbPP = lbEst.exactPP; if lbEst.exactPP > mem.maxPP then mem.maxPP = lbEst.exactPP end end
 if lbEst.exactTP > 0 then mem.lbTP = lbEst.exactTP end
 local effectiveRank = math.max(directRealRank or 0, apparentRank or 0, mem.maxApparentRank or 0)
 local rankTpFloor = Fn.getRankTpFloor(effectiveRank, reqs)
 local estTP = math.max(rankTpFloor, lbEst.TP or 0, mem.maxBT + mem.maxFS + mem.maxPP + (mem.maxMSStat or 0) + (mem.maxJPStat or 0))
 local knownStatFloor = math.max(mem.maxPP + mem.maxFS + mem.maxBT, lbEst.exactTP or 0)
 local appReqAbove = (apparentRank and reqs[apparentRank]) or nil
 local hiddenPower = (apparentRank ~= nil and appReqAbove ~= nil and knownStatFloor > (appReqAbove * 100))
  or (apparentRank ~= nil and apparentRank <= 9 and (mem.btChainsEquipped or mem.fsWeightsEquipped or mem.fsBallTier ~= nil))
 local confirmedFake = (directRealRank ~= nil and apparentRank ~= nil and directRealRank > apparentRank)
  or (apparentRank ~= nil and mem.maxApparentRank > apparentRank)
  or (apparentRank ~= nil and worldRank > 0 and apparentRank < 15)
 local susFake = (not confirmedFake) and (hiddenPower or (apparentRank ~= nil and ((mem.maxGDB >= 100 and apparentRank <= 5) or ((mem.maxWS >= 85 or mem.maxJP >= 115) and apparentRank <= 3))))
 local isDisguised = confirmedFake or susFake
 local shortClass = apparentRank and rankNames[apparentRank]
 local appTag = apparentRank and (shortClass and ("R%d (%s)"):format(apparentRank, shortClass) or ("R%d"):format(apparentRank)) or nil
 local rankText
 if directRealRank and apparentRank and directRealRank > apparentRank then
  rankText = ("FAKE R%d -> R%d"):format(apparentRank, directRealRank)
 elseif apparentRank and mem.maxApparentRank > apparentRank then
  rankText = ("FAKE R%d -> Seen R%d"):format(apparentRank, mem.maxApparentRank)
 elseif apparentRank and worldRank > 0 and apparentRank < 15 then
  rankText = ("FAKE R%d #W%d"):format(apparentRank, worldRank)
 elseif appTag and hiddenPower then
  rankText = appTag .. " [Hidden Power]"
 elseif susFake and appTag then
  rankText = appTag .. " [SUS]"
 elseif appTag then
  rankText = appTag
 elseif directRealRank then
  local dc = rankNames[directRealRank]
  rankText = dc and ("R%d (%s)"):format(directRealRank, dc) or ("R%d"):format(directRealRank)
 else
  rankText = "R?"
 end
 local lbSuffix = Fn.formatPlayerLeaderboardSuffix(worldRank, plr:GetAttribute("ChatTagBoard"), plr:GetAttribute("ChatTagRank"), string.find(rankText, "#W", 1, true) ~= nil)
 if lbSuffix ~= "" then
  rankText = rankText .. lbSuffix
 end
 local estStats = {
  BT = mem.maxBT,
  FS = mem.maxFS,
  PP = mem.maxPP,
  MS = mem.maxMSStat or 0,
  JP = mem.maxJPStat or 0,
  TP = estTP,
  exactBT = if (lbEst.exactBT or 0) > 0 then lbEst.exactBT else nil,
  exactFS = if (lbEst.exactFS or 0) > 0 then lbEst.exactFS else nil,
  exactPP = if (lbEst.exactPP or 0) > 0 then lbEst.exactPP else nil,
  exactTP = if (lbEst.exactTP or 0) > 0 then lbEst.exactTP else nil,
 }
 local activityTags, activityText = Fn.buildActivityCues({
  isMod = isMod or mem.isMod,
  isInvis = invisPP ~= nil and invisPP > 0,
  meditating = inChar("Meditate"),
  fsWeightTier = mem.fsWeightsEquipped and (mem.fsWeightTier or 0) or 0,
  btChainTier = mem.btChainsEquipped and (mem.btChainTier or 0) or 0,
  btZone = inBtZone,
  fsZone = inFsZone,
  ppZone = inPpZone,
  repNeg = (mem.reputation ~= nil and mem.reputation < 0),
 }, 3)
 local estText = Fn.buildPlayerEstText(estStats, mem)
 return {
  apparentRank = apparentRank,
  realRank = directRealRank or apparentRank,
  isDisguised = isDisguised,
  confirmedFake = confirmedFake,
  susFake = susFake,
  hiddenPower = hiddenPower,
  invisPP = (mem.maxPP > 0) and mem.maxPP or nil,
  isMod = isMod or mem.isMod,
  reputation = mem.reputation,
  hasVip = mem.hasVip,
  worldRank = worldRank,
  effectiveRank = effectiveRank,
  rankTpFloor = rankTpFloor,
  estStats = estStats,
  activityTags = activityTags,
  activityText = activityText,
  rankText = rankText,
  estText = estText,
 }
end
-- Section: 17-esp - ESP resources, ghost rigs, render loop and radar summary
function Fn.getCachedEspMeta(plr, char, allowRefresh)
 local now = os.clock()
 local cached = State.espMetaCache[plr]
 if cached and cached.char == char and ((now - cached.tick) < 1.5 or allowRefresh == false) then
  return cached.isInvis, cached.rankInfo, cached.statusText, cached.needsGhost, false
 end
 if allowRefresh == false and cached then
  return cached.isInvis, cached.rankInfo, cached.statusText, cached.needsGhost, false
 end
 local isInvis, _, needsGhost = Fn.isPlayerInvisible(plr, char)
 local rankInfo = Fn.getPlayerRankInfo(plr, char)
 local statusText = Fn.getPlayerStatusText(plr)
 State.espMetaCache[plr] = { char = char, tick = now, isInvis = isInvis, needsGhost = needsGhost, rankInfo = rankInfo, statusText = statusText, }
 return isInvis, rankInfo, statusText, needsGhost, true
end
function Fn.getPlayerStatusText(plr)
 local ls = plr:FindFirstChild("leaderstats")
 local st = ls and ls:FindFirstChild("Status")
 if st and tostring(st.Value) ~= "" then return tostring(st.Value) end
 return "Innocent"
end
function Fn.pickPlayerThreatColor(isMod, isInvis, isDisguised, statusText, reputation, threatTier)
 if isMod == true then return Color3.fromRGB(255, 45, 95) end
 if isInvis == true then return Color3.fromRGB(255, 65, 220) end
 if isDisguised == true then return Color3.fromRGB(255, 160, 50) end
 if Fn.isHostilePlayer(statusText, reputation) then return Color3.fromRGB(255, 75, 75) end
 if threatTier == "LETHAL" then return Color3.fromRGB(255, 95, 75) end
 if Fn.classifyPlayerAlignment(statusText, reputation) == "Hero" then return Color3.fromRGB(70, 220, 130) end
 return Color3.fromRGB(95, 200, 255)
end
function Fn.computeEspSortPriority(isMod, isInvis, confirmedFake, susFake, hiddenPower, threatTier, isHostile)
 if isMod == true then return 0 end
 if isInvis == true then return 1 end
 if confirmedFake == true or threatTier == "LETHAL" then return 2 end
 if susFake == true or hiddenPower == true or threatTier == "HIGH" then return 3 end
 if threatTier == "EVEN" or isHostile == true then return 4 end
 return 5
end
function Fn.buildEspNameTag(isMod, isInvis, confirmedFake, susFake, hiddenPower)
 if isMod == true and isInvis == true then return "[MOD][INVIS]" end
 if isMod == true then return "[MOD]" end
 if isInvis == true then return "[INVIS]" end
 if confirmedFake == true then return "[FAKE]" end
 if susFake == true or hiddenPower == true then return "[SUS]" end
 return ""
end
function Fn.formatEspRadarHeader(totalCount, invisCount, highPlusCount, modCount)
 return ("Players: %d · Invis: %d · High+: %d · Mods: %d"):format(
  tonumber(totalCount) or 0,
  tonumber(invisCount) or 0,
  tonumber(highPlusCount) or 0,
  tonumber(modCount) or 0
 )
end
function Fn.formatEspDistance(studs)
 local d = math.max(0, tonumber(studs) or 0)
 if d >= 1000 then return ("%.1fkm"):format(d / 1000) end
 return ("%dm"):format(math.floor(d + 0.5))
end
function Fn.nextEspStyle(cur)
 return (cur == "Compact") and "Detailed" or "Compact"
end
function Fn.computeEspLod(dist, style, isPriority)
 local d = math.max(0, tonumber(dist) or 0)
 local prio = (isPriority == true)
 if style == "Detailed" then
  if d <= 1500 or prio then return "full" end
  return "compact"
 end
 if d <= 300 or prio then return "compact" end
 if d <= 1200 then return "pill" end
 return "micro"
end
function Fn.shouldShowEspTracer(dist, style, isPriority)
 if style == "Detailed" then return true end
 if isPriority == true then return true end
 return (math.max(0, tonumber(dist) or 0)) <= 600
end
function Fn.getPlayerThreatColor(plr, isInvis, isDisguised, statusText, isMod, reputation, threatTier)
 local resolvedStatus = statusText or (plr and Fn.getPlayerStatusText(plr) or "Innocent")
 local resolvedMod = isMod
 if resolvedMod == nil and plr then resolvedMod = plr:GetAttribute("IsModerator") == true end
 local resolvedRep = reputation
 if resolvedRep == nil and plr then resolvedRep = tonumber(plr:GetAttribute("Reputation")) end
 return Fn.pickPlayerThreatColor(resolvedMod == true, isInvis == true, isDisguised == true, resolvedStatus, resolvedRep, threatTier)
end
function Fn.ensureEspGhostFolder()
 if UI.espGhostFolder and UI.espGhostFolder.Parent then return UI.espGhostFolder end
 UI.espGhostFolder = nil
 for _, ch in ipairs(Svc.Workspace:GetChildren()) do
  if ch.Name == "SPTS_ESP_Ghosts" then Fn.try("esp", function() ch:Destroy() end) end
 end
 local f = Instance.new("Folder")
 f.Name = "SPTS_ESP_Ghosts"
 f.Parent = Svc.Workspace
 UI.espGhostFolder = f
 return f
end
function Fn.releaseGhostModel(ent)
 if ent and ent.ghostModel then
  Fn.try("esp", function() ent.ghostModel:Destroy() end)
  ent.ghostModel = nil
  ent.ghostParts = nil
  ent.ghostChar = nil
 end
end
function Fn.syncGhostOutlineRig(ent, char, color)
 local gf = Fn.ensureEspGhostFolder()
 if not gf or not char or not char.Parent then return nil end
 if ent.ghostModel and ent.ghostChar ~= char then Fn.releaseGhostModel(ent) end
 if not ent.ghostModel or not ent.ghostModel.Parent then
  local m = Instance.new("Model")
  m.Name = "GH_" .. tostring(ent.plrName or "Plr")
  m.Parent = gf
  ent.ghostModel = m
  ent.ghostParts = {}
  ent.ghostChar = char
 end
 local fillColor = color or Color3.fromRGB(225, 75, 255)
 local seen = {}
 for _, limbName in ipairs(Const.GHOST_LIMB_NAMES) do
  local src = char:FindFirstChild(limbName)
  if src and src:IsA("BasePart") then
   seen[limbName] = true
   local gp = ent.ghostParts[limbName]
   if not gp or not gp.Parent then
    local okClone, cloned = Fn.try("esp", function() return src:Clone() end)
    if okClone and cloned and cloned:IsA("BasePart") then
     for _, ch in ipairs(cloned:GetDescendants()) do
      if Const.GHOST_STRIP_CLASSES[ch.ClassName] then Fn.try("esp", function() ch:Destroy() end) end
     end
     gp = cloned
    else
     gp = Instance.new("Part")
    end
    gp.Name = limbName
    gp.Anchored = true
    gp.CanCollide = false
    gp.CanQuery = false
    gp.CanTouch = false
    gp.CastShadow = false
    gp.Massless = true
    gp.Material = Enum.Material.SmoothPlastic
    gp.Transparency = 0
    gp.LocalTransparencyModifier = 0
    gp.Color = fillColor
    gp.Parent = ent.ghostModel
    ent.ghostParts[limbName] = gp
   end
   if gp.Transparency ~= 0 then gp.Transparency = 0 end
   if gp.LocalTransparencyModifier ~= 0 then gp.LocalTransparencyModifier = 0 end
   if gp.Color ~= fillColor then gp.Color = fillColor end
   if gp.Size ~= src.Size then gp.Size = src.Size end
   if gp.CFrame ~= src.CFrame then gp.CFrame = src.CFrame end
  end
 end
 for k, gp in pairs(ent.ghostParts) do
  if not seen[k] then
   Fn.try("esp", function() gp:Destroy() end)
   ent.ghostParts[k] = nil
  end
 end
 return ent.ghostModel
end
function Fn.removeEspForPlayer(plr, purgeMemory)
 if not plr then return end
 State.espMetaCache[plr] = nil
 if purgeMemory or plr.Parent ~= Svc.Players then
  local key = (plr.UserId and plr.UserId ~= 0) and plr.UserId or plr.Name
  State.espPlayerMemory[key] = nil
 end
 local ent = State.espEntries[plr]
 if not ent then return end
 if ent.highlight then Fn.try("esp", function() ent.highlight:Destroy() end) end
 Fn.releaseGhostModel(ent)
 if ent.billboard then Fn.try("esp", function() ent.billboard:Destroy() end) end
 if ent.tracerFrame then Fn.try("esp", function() ent.tracerFrame:Destroy() end) end
 if ent.tracer then Fn.try("esp", function() ent.tracer:Remove() end) end
 State.espEntries[plr] = nil
end
function Fn.clearAllEsp()
 local list = {}
 for plr in pairs(State.espEntries) do table.insert(list, plr) end
 for _, plr in ipairs(list) do Fn.removeEspForPlayer(plr) end
 State.espMetaCache = {}
 for _, key in ipairs({ "espFolder", "esp2DFolder", "espGhostFolder" }) do
  if UI[key] then Fn.try("esp", function() UI[key]:Destroy() end); UI[key] = nil end
 end
end
function Fn.ensureEspFolder()
 if UI.espFolder and UI.espFolder.Parent then return UI.espFolder end
 UI.espFolder = nil
 for _, parent in ipairs({ Svc.CoreGui, Svc.Workspace }) do
  for _, ch in ipairs(parent:GetChildren()) do
   if ch.Name == "SPTS_ESP_3D" then Fn.try("esp", function() ch:Destroy() end) end
  end
 end
 local f = Instance.new("Folder")
 f.Name = "SPTS_ESP_3D"
 local ok = Fn.try("esp", function() f.Parent = Svc.CoreGui end)
 if not ok or not f.Parent then
  Fn.try("esp", function() f.Parent = Svc.Workspace end)
 end
 if not f.Parent then
  Fn.try("esp", function() f:Destroy() end)
  return nil
 end
 UI.espFolder = f
 return f
end
function Fn.ensureEsp2DFolder()
 if UI.esp2DFolder and UI.esp2DFolder.Parent then return UI.esp2DFolder end
 UI.esp2DFolder = nil
 if not UI.screenGui or not UI.screenGui.Parent then return nil end
 local f = Instance.new("Folder")
 f.Name = "SPTS_ESP_2D"
 f.Parent = UI.screenGui
 UI.esp2DFolder = f
 return f
end
function Fn.ensureEspHighlight(ent, folder)
 if ent.highlight and ent.highlight.Parent then return ent.highlight end
 local ok, hl = Fn.try("esp", function()
  local h = Instance.new("Highlight")
  h.Name = "HL_" .. tostring(ent.plrName or "Plr")
  h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
  h.FillTransparency = 0.78
  h.OutlineTransparency = 0
  h.Enabled = false
  h.Parent = folder
  return h end)
 if ok and hl then
  ent.highlight = hl
  return hl
 end
 return nil
end
function Fn.releaseEspHighlight(ent)
 if ent.highlight then
  local hl = ent.highlight
  ent.highlight = nil
  Fn.try("esp", function() hl:Destroy() end)
 end
end
function Fn.getOrCreateEspEntry(plr)
 local existing = State.espEntries[plr]
 if existing then
  local stale = (existing.billboard and not existing.billboard.Parent)
   or (existing.tracerFrame and not existing.tracerFrame.Parent) or (existing.highlight and not existing.highlight.Parent)
  if not stale then return existing end
  Fn.removeEspForPlayer(plr)
 end
 local folder = Fn.ensureEspFolder()
 if not folder then return nil end
 local ent = { plrName = plr.Name }
 Fn.try("esp", function()
  local bb = Fn.mk("BillboardGui", {
   Name = "BB_" .. plr.Name, AlwaysOnTop = true, MaxDistance = math.huge, ResetOnSpawn = false,
   LightInfluence = 0, Size = UDim2.fromOffset(264, 78), StudsOffset = Vector3.new(0, 4.2, 0), Enabled = false,
  }, folder)
  ent.billboard = bb
  local card = Fn.mk("Frame", {
   Name = "Card", Size = UDim2.new(1, 0, 1, 0), Position = UDim2.fromOffset(0, 0),
   BackgroundColor3 = Color3.fromRGB(16, 16, 18), BackgroundTransparency = 0.25,
   BorderSizePixel = 0, ClipsDescendants = true,
  }, bb, 6)
  local cardStroke = Instance.new("UIStroke")
  cardStroke.Thickness = 1.2
  cardStroke.Color = Color3.fromRGB(95, 200, 255)
  cardStroke.Transparency = 0.15
  cardStroke.Parent = card
  ent.card = card
  ent.cardStroke = cardStroke
  local function mkBbLbl(y, h, fnt, sz, st, col)
   return Fn.mk("TextLabel", {
    Position = UDim2.fromOffset(6, y), Size = UDim2.new(1, -12, 0, h), BackgroundTransparency = 1,
    Font = fnt, TextSize = sz, TextStrokeTransparency = st, TextColor3 = col,
    TextTruncate = Enum.TextTruncate.AtEnd,
   }, card)
  end
  ent.nameLbl = mkBbLbl(3, 16, Enum.Font.GothamBold, 12, 0.2, Color3.fromRGB(255, 255, 255))
  ent.rankLbl = mkBbLbl(19, 14, Enum.Font.GothamSemibold, 11, 0.25, Color3.fromRGB(255, 210, 110))
  ent.estLbl = mkBbLbl(34, 14, Enum.Font.GothamSemibold, 10, 0.25, Color3.fromRGB(145, 225, 255))
  local hpBg = Fn.mk("Frame", { Size = UDim2.new(1, -16, 0, 6), Position = UDim2.fromOffset(8, 50), BackgroundColor3 = Color3.fromRGB(22, 24, 30), BorderSizePixel = 0 }, card, 3)
  ent.hpBg = hpBg
  ent.hpFill = Fn.mk("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(80, 220, 120), BorderSizePixel = 0 }, hpBg, 3)
  ent.hpLbl = mkBbLbl(59, 14, Enum.Font.Gotham, 10, 0.25, Color3.fromRGB(220, 245, 225)) end)
 if Fn.hasDrawing() then
  Fn.try("esp", function()
   local line = Drawing.new("Line")
   ent.tracer = line
   line.Thickness = 1.0
   line.Transparency = 0.45
   line.Visible = false end)

 else
  local folder2d = Fn.ensureEsp2DFolder()
  if folder2d then
   Fn.try("esp", function()
    local tf = Instance.new("Frame")
    ent.tracerFrame = tf
    tf.Name = "TR_" .. plr.Name
    tf.AnchorPoint = Vector2.new(0.5, 0.5)
    tf.BackgroundTransparency = 0.45
    tf.BorderSizePixel = 0
    tf.ZIndex = 0
    tf.Visible = false
    tf.Parent = folder2d end)
  end
 end
 State.espEntries[plr] = ent
 return ent
end
function Fn.hideEspEntry(ent)
 if not ent then return end
 Fn.releaseEspHighlight(ent)
 Fn.releaseGhostModel(ent)
 if ent.billboard then Fn.try("esp", function() ent.billboard.Enabled = false; ent.billboard.Adornee = nil end) end
 if ent.tracerFrame then Fn.try("esp", function() ent.tracerFrame.Visible = false end) end
 if ent.tracer then Fn.try("esp", function() ent.tracer.Visible = false end) end
end
function Fn.updateEspRender()
 if State.destroyed then return end
 if not Cfg.espEnabled then
  if next(State.espEntries) ~= nil or UI.espFolder or UI.esp2DFolder or UI.espGhostFolder then Fn.clearAllEsp() end
  return
 end
 Fn.ensureBallObserver()
 local folder = Fn.ensureEspFolder()
 local cam = Svc.Workspace.CurrentCamera
 local _, _, myRoot = Fn.getCharParts()
 local refPos = (myRoot and myRoot.Position) or (cam and cam.CFrame.Position) or Vector3.zero
 local vpSize = cam and cam.ViewportSize or Vector2.new(1280, 720)
 local origin2D = Vector2.new(vpSize.X * 0.5, vpSize.Y)
 local myStats = Fn.getLocalCombatStats()
 local maxDist = tonumber(Cfg.espMaxDist) or 0
 local activePlayers = {}
 local candidates = {}
 local refreshBudget = 2
 for _, plr in ipairs(Svc.Players:GetPlayers()) do
  if plr ~= LocalPlayer then
   activePlayers[plr] = true
   local char = plr.Character
   local hum = char and char:FindFirstChildOfClass("Humanoid")
   local root = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart or char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"))
   local head = char and (char:FindFirstChild("Head") or root)
   if char and root and hum and hum.Health > 0 then
    local isInvis, rankInfo, statusText, needsGhost, didRefresh = Fn.getCachedEspMeta(plr, char, refreshBudget > 0)
    if didRefresh then refreshBudget = refreshBudget - 1 end
    local dist = (root.Position - refPos).Magnitude
    local isHostile = Fn.isHostilePlayer(statusText, rankInfo.reputation)
    local threat = Fn.computePlayerThreat(myStats, rankInfo.estStats, rankInfo.isMod, isHostile, isInvis, rankInfo.isDisguised)
    local prio = Fn.computeEspSortPriority(rankInfo.isMod, isInvis, rankInfo.confirmedFake, rankInfo.susFake, rankInfo.hiddenPower, threat.tier, isHostile)
    table.insert(candidates, {
     plr = plr, char = char, hum = hum, root = root, head = head,
     dist = dist, isInvis = isInvis, needsGhost = needsGhost,
     rankInfo = rankInfo, statusText = statusText, threat = threat, prio = prio,
    })
   else
    local ent = State.espEntries[plr]
    if ent then Fn.hideEspEntry(ent) end
   end
  end
 end
 table.sort(candidates, function(a, b)
  if a.prio ~= b.prio then return a.prio < b.prio end
  return a.dist < b.dist
 end)
 local usedHighlights = 0
 local MAX_HIGHLIGHTS = 24
 for _, item in ipairs(candidates) do
  local plr, char, hum, root, head = item.plr, item.char, item.hum, item.root, item.head
  local ent = Fn.getOrCreateEspEntry(plr)
  if ent then
   local isInvis, rankInfo, statusText, threat = item.isInvis, item.rankInfo, item.statusText, item.threat
   if (Cfg.espInvisOnly and not isInvis) or (maxDist > 0 and item.dist > maxDist) then
    Fn.hideEspEntry(ent)
   else
    local color = Fn.getPlayerThreatColor(plr, isInvis, rankInfo.isDisguised, statusText, rankInfo.isMod, rankInfo.reputation, threat.tier)
    local maxHp = math.max(1, hum.MaxHealth)
    local hpRatio = math.clamp(hum.Health / maxHp, 0, 1)
    local wantHighlight = Cfg.espOutline and (usedHighlights < MAX_HIGHLIGHTS) and (folder ~= nil)
    local highlightActive = false
    if wantHighlight then
     local hl = Fn.ensureEspHighlight(ent, folder)
     if hl then
      if isInvis or item.needsGhost then
       local gm = Fn.syncGhostOutlineRig(ent, char, color)
       hl.Adornee = gm or char
       hl.FillColor = color
       hl.OutlineColor = isInvis and Color3.fromRGB(255, 195, 255) or color
       hl.FillTransparency = 0.68
       hl.OutlineTransparency = 0.12
      else
       Fn.releaseGhostModel(ent)
       hl.Adornee = char
       hl.FillColor = color
       hl.OutlineColor = color
       hl.FillTransparency = rankInfo.isMod and 0.68 or 0.88
       hl.OutlineTransparency = rankInfo.isMod and 0.12 or 0.35
      end
      hl.Enabled = true
      usedHighlights = usedHighlights + 1
      highlightActive = true
     end
    end
    if not highlightActive then Fn.releaseEspHighlight(ent); Fn.releaseGhostModel(ent) end
    local espStyle = Cfg.espStyle or "Compact"
    local isPriority = rankInfo.isMod or isInvis or threat.tier == "LETHAL"
    local lod = Fn.computeEspLod(item.dist, espStyle, isPriority)
    local distTxt = Fn.formatEspDistance(item.dist)
    if ent.billboard and ent.nameLbl and ent.rankLbl and ent.hpFill and ent.hpLbl then
     if Cfg.espInfo then
      ent.billboard.Adornee = head or root
      ent.billboard.Enabled = true
      if ent.lastLod ~= lod then
       ent.lastLod = lod
       if lod == "full" then
        ent.billboard.Size = UDim2.fromOffset(264, 78)
        if ent.card then ent.card.BackgroundTransparency = 0.25 end
        if ent.cardStroke then ent.cardStroke.Transparency = 0.15 end
        ent.rankLbl.Visible = true
        if ent.estLbl then ent.estLbl.Visible = true end
        if ent.hpBg then ent.hpBg.Visible = true; ent.hpBg.Position = UDim2.fromOffset(8, 50); ent.hpBg.Size = UDim2.new(1, -16, 0, 6) end
        ent.hpLbl.Visible = true
       elseif lod == "compact" then
        ent.billboard.Size = UDim2.fromOffset(196, 40)
        if ent.card then ent.card.BackgroundTransparency = 0.36 end
        if ent.cardStroke then ent.cardStroke.Transparency = 0.35 end
        ent.rankLbl.Visible = true
        if ent.estLbl then ent.estLbl.Visible = false end
        if ent.hpBg then ent.hpBg.Visible = true; ent.hpBg.Position = UDim2.fromOffset(6, 34); ent.hpBg.Size = UDim2.new(1, -12, 0, 3) end
        ent.hpLbl.Visible = false
       elseif lod == "pill" then
        ent.billboard.Size = UDim2.fromOffset(152, 22)
        if ent.card then ent.card.BackgroundTransparency = 0.50 end
        if ent.cardStroke then ent.cardStroke.Transparency = 0.55 end
        ent.rankLbl.Visible = false
        if ent.estLbl then ent.estLbl.Visible = false end
        if ent.hpBg then ent.hpBg.Visible = false end
        ent.hpLbl.Visible = false
       else
        ent.billboard.Size = UDim2.fromOffset(110, 18)
        if ent.card then ent.card.BackgroundTransparency = 0.66 end
        if ent.cardStroke then ent.cardStroke.Transparency = 0.80 end
        ent.rankLbl.Visible = false
        if ent.estLbl then ent.estLbl.Visible = false end
        if ent.hpBg then ent.hpBg.Visible = false end
        ent.hpLbl.Visible = false
       end
      end
      if ent.cardStroke and ent.cardStroke.Color ~= color then ent.cardStroke.Color = color end
      local tag = Fn.buildEspNameTag(rankInfo.isMod, isInvis, rankInfo.confirmedFake, rankInfo.susFake, rankInfo.hiddenPower)
      local nameTxt = (lod == "micro")
       and ((tag ~= "") and ("%s %s"):format(tag, distTxt) or ("%s %s"):format(string.sub(plr.DisplayName, 1, 8), distTxt))
       or ((tag ~= "") and ("%s %s [%s]"):format(tag, plr.DisplayName, distTxt) or ("%s [%s]"):format(plr.DisplayName, distTxt))
      if ent.nameLbl.Text ~= nameTxt then ent.nameLbl.Text = nameTxt end
      local nameCol = rankInfo.isMod and Color3.fromRGB(255, 85, 130)
       or (isInvis and Color3.fromRGB(255, 115, 235) or Color3.fromRGB(245, 248, 255))
      if ent.nameLbl.TextColor3 ~= nameCol then ent.nameLbl.TextColor3 = nameCol end
      if lod == "full" or lod == "compact" then
       local rkTxt = ("%s · %s · %s"):format(rankInfo.rankText, statusText, threat.tag)
       if ent.rankLbl.Text ~= rkTxt then ent.rankLbl.Text = rkTxt end
       local rkCol = (threat.tier == "MOD" or threat.tier == "LETHAL") and threat.color
        or (rankInfo.confirmedFake and Color3.fromRGB(255, 165, 60)
        or ((rankInfo.susFake or rankInfo.hiddenPower) and Color3.fromRGB(255, 185, 70) or Color3.fromRGB(230, 220, 150)))
       if ent.rankLbl.TextColor3 ~= rkCol then ent.rankLbl.TextColor3 = rkCol end
       ent.hpFill.Size = UDim2.new(hpRatio, 0, 1, 0)
       ent.hpFill.BackgroundColor3 = Color3.fromRGB(math.floor(255 * (1 - hpRatio)), math.floor(220 * hpRatio), 80)
      end
      if lod == "full" then
       local estTxt = rankInfo.estText or "No Cues Yet"
       if ent.estLbl and ent.estLbl.Text ~= estTxt then ent.estLbl.Text = estTxt end
       local hpTxt = ("HP: %s/%s (%d%%)"):format(Fn.formatCompactStat(hum.Health), Fn.formatCompactStat(maxHp), math.floor(hpRatio * 100 + 0.5))
       if rankInfo.activityText and rankInfo.activityText ~= "" then
        hpTxt = hpTxt .. " · " .. rankInfo.activityText
       end
       if ent.hpLbl.Text ~= hpTxt then ent.hpLbl.Text = hpTxt end
      end
     else
      ent.billboard.Enabled = false
      ent.billboard.Adornee = nil
     end
    end
    local showTracer = Cfg.espTracers and Fn.shouldShowEspTracer(item.dist, espStyle, isPriority)
    local vp, inFront = nil, false
    if cam and showTracer then vp = cam:WorldToViewportPoint(root.Position); inFront = (vp.Z > 0) end
    local tracerTarget = nil
    if vp and showTracer then
     if inFront then
      tracerTarget = Vector2.new(vp.X, vp.Y)
     else
      local center = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.5)
      local dir2 = Vector2.new(-(vp.X - center.X), -(vp.Y - center.Y))
      if dir2.Magnitude < 1 then dir2 = Vector2.new(0, 1) end
      local u = dir2.Unit
      tracerTarget = Vector2.new(
       math.clamp(center.X + u.X * (vpSize.X * 0.48), 8, math.max(8, vpSize.X - 8)),
       math.clamp(center.Y + u.Y * (vpSize.Y * 0.48), 8, math.max(8, vpSize.Y - 8)) )
     end
    end
    if ent.tracer then
     if showTracer and tracerTarget then
      ent.tracer.From = origin2D
      ent.tracer.To = tracerTarget
      ent.tracer.Color = color
      ent.tracer.Visible = true
     else
      ent.tracer.Visible = false
     end
    elseif ent.tracerFrame then
     if showTracer and tracerTarget then
      local dx, dy = tracerTarget.X - origin2D.X, tracerTarget.Y - origin2D.Y
      local len = math.sqrt(dx * dx + dy * dy)
      ent.tracerFrame.Position = UDim2.fromOffset((origin2D.X + tracerTarget.X) * 0.5, (origin2D.Y + tracerTarget.Y) * 0.5)
      ent.tracerFrame.Size = UDim2.fromOffset(math.max(1, len), 1)
      ent.tracerFrame.Rotation = math.deg(math.atan2(dy, dx))
      ent.tracerFrame.BackgroundColor3 = color
      ent.tracerFrame.Visible = true
     else
      ent.tracerFrame.Visible = false
     end
    end
   end
  end
 end
 for plr in pairs(State.espEntries) do
  if not activePlayers[plr] then Fn.removeEspForPlayer(plr) end
 end
end
function Fn.evaluateThreatTrigger(mode, modCount, lethalCount, lastAlertAt, lastHopAt, now)
 if mode == "Off" or not mode then return "none" end
 local mods = tonumber(modCount) or 0
 local lethals = tonumber(lethalCount) or 0
 local t = tonumber(now) or 0
 if mode == "HopMod" and mods > 0 and (t - (tonumber(lastHopAt) or 0)) >= 30 then return "hop" end
 if mode == "HopModLethal" and (mods > 0 or lethals > 0) and (t - (tonumber(lastHopAt) or 0)) >= 30 then return "hop" end
 if (mods > 0 or lethals > 0) and (t - (tonumber(lastAlertAt) or 0)) >= 60 then return "alert" end
 return "none"
end
function Fn.getEspThreatCounts()
 local myStats = Fn.getLocalCombatStats()
 local modCount, lethalCount = 0, 0
 for _, plr in ipairs(Svc.Players:GetPlayers()) do
  if plr ~= LocalPlayer then
   local isInvis, rInfo, statusText = Fn.getCachedEspMeta(plr, plr.Character)
   local isHostile = Fn.isHostilePlayer(statusText, rInfo.reputation)
   local threat = Fn.computePlayerThreat(myStats, rInfo.estStats, rInfo.isMod, isHostile, isInvis, rInfo.isDisguised)
   if rInfo.isMod then modCount = modCount + 1 end
   if threat.tier == "LETHAL" then lethalCount = lethalCount + 1 end
  end
 end
 return modCount, lethalCount
end
function Fn.buildEspRadarSummary()
 local _, _, myRoot = Fn.getCharParts()
 local myStats = Fn.getLocalCombatStats()
 local mode = Cfg.espRadarMode or "Threat"
 local totalCount, invisCount, highPlusCount, modCount = 0, 0, 0, 0
 local entries = {}
 for _, plr in ipairs(Svc.Players:GetPlayers()) do
  if plr ~= LocalPlayer then
   totalCount = totalCount + 1
   local char = plr.Character
   local hum = char and char:FindFirstChildOfClass("Humanoid")
   local root = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
   local isInvis, rInfo, statusText = Fn.getCachedEspMeta(plr, char)
   local isHostile = Fn.isHostilePlayer(statusText, rInfo.reputation)
   local threat = Fn.computePlayerThreat(myStats, rInfo.estStats, rInfo.isMod, isHostile, isInvis, rInfo.isDisguised)
   local prio = Fn.computeEspSortPriority(rInfo.isMod, isInvis, rInfo.confirmedFake, rInfo.susFake, rInfo.hiddenPower, threat.tier, isHostile)
   if isInvis then invisCount = invisCount + 1 end
   if rInfo.isMod then modCount = modCount + 1 end
   if threat.tier == "MOD" or threat.tier == "LETHAL" or threat.tier == "HIGH" or prio <= 3 then
    highPlusCount = highPlusCount + 1
   end
   local keep = (mode ~= "HighOnly") or (prio <= 3) or isInvis or rInfo.isMod
   if keep then
    local hpStr = (hum and hum.MaxHealth > 0) and (tostring(math.floor((hum.Health / hum.MaxHealth) * 100 + 0.5)) .. "%") or "?"
    local distNum = (myRoot and root) and math.floor((root.Position - myRoot.Position).Magnitude) or 999999
    local distStr = (distNum < 999999) and (tostring(distNum) .. "m") or "?"
    local tag = Fn.buildEspNameTag(rInfo.isMod, isInvis, rInfo.confirmedFake, rInfo.susFake, rInfo.hiddenPower)
    local headName = (tag ~= "") and (tag .. " " .. plr.DisplayName) or plr.DisplayName
    table.insert(entries, {
     prio = prio,
     dist = distNum,
     line = ("%s · %s · %s · %s · %s · %s"):format(headName, threat.tag, rInfo.rankText, rInfo.estText or "No Cues Yet", hpStr, distStr),
    })
   end
  end
 end
 UI.lastEspRadarHeader = Fn.formatEspRadarHeader(totalCount, invisCount, highPlusCount, modCount)
 if totalCount == 0 then return "No other players in server.", UI.lastEspRadarHeader end
 if #entries == 0 then return "No High+ threats detected.", UI.lastEspRadarHeader end
 table.sort(entries, function(a, b)
  if mode == "Dist" then
   if a.dist ~= b.dist then return a.dist < b.dist end
   return a.prio < b.prio
  end
  if a.prio ~= b.prio then return a.prio < b.prio end
  return a.dist < b.dist
 end)
 local lines = {}
 for _, e in ipairs(entries) do table.insert(lines, e.line) end
 return table.concat(lines, "\n"), UI.lastEspRadarHeader
end
if not State.destroyed and UI.tabs and UI.tabs.TravelEsp then
 local travelTab = UI.tabs.TravelEsp
 UI.optionMaps = UI.optionMaps or {}
 UI.optionMaps.espLayers = {
  { key = "espOutline", label = "Outlines" },
  { key = "espInfo", label = "Rank & Stats" },
  { key = "espTracers", label = "Tracers" },
  { key = "espInvisOnly", label = "Invisible Only" },
 }
 UI.optionMaps.espStyle = {
  options = { "Compact (3-Tier LOD)", "Detailed (Full Cards)" },
  keyToLabel = { Compact = "Compact (3-Tier LOD)", Detailed = "Detailed (Full Cards)" },
  labelToKey = { ["Compact (3-Tier LOD)"] = "Compact", ["Detailed (Full Cards)"] = "Detailed" },
 }
 UI.optionMaps.espMaxDist = {
  options = { "Unlimited", "500m", "1,000m", "2,000m", "4,000m" },
  keyToLabel = { [0] = "Unlimited", [500] = "500m", [1000] = "1,000m", [2000] = "2,000m", [4000] = "4,000m" },
  labelToKey = { Unlimited = 0, ["500m"] = 500, ["1,000m"] = 1000, ["2,000m"] = 2000, ["4,000m"] = 4000 },
 }
 UI.optionMaps.espRadarMode = {
  options = { "Threat Priority", "Nearest Distance", "High+ Threats Only" },
  keyToLabel = { Threat = "Threat Priority", Dist = "Nearest Distance", HighOnly = "High+ Threats Only" },
  labelToKey = { ["Threat Priority"] = "Threat", ["Nearest Distance"] = "Dist", ["High+ Threats Only"] = "HighOnly" },
 }
 UI.optionMaps.threatAction = {
  options = { "Off", "Alert Only", "Auto-Hop on MOD", "Auto-Hop on MOD + LETHAL" },
  keyToLabel = { Off = "Off", Alert = "Alert Only", HopMod = "Auto-Hop on MOD", HopModLethal = "Auto-Hop on MOD + LETHAL" },
  labelToKey = { ["Off"] = "Off", ["Alert Only"] = "Alert", ["Auto-Hop on MOD"] = "HopMod", ["Auto-Hop on MOD + LETHAL"] = "HopModLethal" },
 }
 travelTab:CreateSection("Player ESP")
 UI.espToggle = travelTab:CreateToggle({
  Name = "Enable Player ESP",
  CurrentValue = Cfg.espEnabled == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.espEnabled = val == true
   if not Cfg.espEnabled then Fn.clearAllEsp() end
   Fn.saveConfig()
  end,
 })
 local layerOpts = {}
 for _, s in ipairs(UI.optionMaps.espLayers) do table.insert(layerOpts, s.label) end
 UI.espLayersDropdown = travelTab:CreateDropdown({
  Name = "ESP Layers & Filters",
  Options = layerOpts,
  CurrentOption = Fn.flagsToOptionList(Cfg, UI.optionMaps.espLayers),
  MultipleOptions = true,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local f = Fn.optionListToFlags(opts, UI.optionMaps.espLayers)
   Cfg.espOutline = f.espOutline == true
   Cfg.espInfo = f.espInfo == true
   Cfg.espTracers = f.espTracers == true
   Cfg.espInvisOnly = f.espInvisOnly == true
   Fn.saveConfig()
  end,
 })
 local stSpec = UI.optionMaps.espStyle
 UI.espStyleDropdown = travelTab:CreateDropdown({
  Name = "Card Density",
  Options = stSpec.options,
  CurrentOption = { stSpec.keyToLabel[Cfg.espStyle] or stSpec.options[1] },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local key = stSpec.labelToKey[Fn.pickDropdownFirst(opts)]
   if key then
    Cfg.espStyle = key
    for _, ent in pairs(State.espEntries) do ent.lastLod = nil end
    Fn.saveConfig()
   end
  end,
 })
 local mdSpec = UI.optionMaps.espMaxDist
 UI.espMaxDistDropdown = travelTab:CreateDropdown({
  Name = "Max Render Distance",
  Options = mdSpec.options,
  CurrentOption = { mdSpec.keyToLabel[tonumber(Cfg.espMaxDist) or 0] or mdSpec.options[1] },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local key = mdSpec.labelToKey[Fn.pickDropdownFirst(opts)]
   if key ~= nil then
    Cfg.espMaxDist = key
    Fn.saveConfig()
   end
  end,
 })
 local rmSpec = UI.optionMaps.espRadarMode
 UI.espRadarModeDropdown = travelTab:CreateDropdown({
  Name = "Radar Sort & Filter",
  Options = rmSpec.options,
  CurrentOption = { rmSpec.keyToLabel[Cfg.espRadarMode] or rmSpec.options[1] },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local key = rmSpec.labelToKey[Fn.pickDropdownFirst(opts)]
   if key then
    Cfg.espRadarMode = key
    local rBody, rHdr = Fn.buildEspRadarSummary()
    Fn.setParagraphIfChanged(UI.espRadarPara, "lastEspRadarText", rHdr, rBody)
    Fn.saveConfig()
   end
  end,
 })
 travelTab:CreateSection("Live Player Radar")
 local taSpec = UI.optionMaps.threatAction
 UI.threatActionDropdown = travelTab:CreateDropdown({
  Name = "Threat Safety Action",
  Options = taSpec.options,
  CurrentOption = { taSpec.keyToLabel[Cfg.threatAction] or taSpec.options[1] },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local key = taSpec.labelToKey[Fn.pickDropdownFirst(opts)]
   if key then Cfg.threatAction = key; Fn.saveConfig() end
  end,
 })
 travelTab:CreateButton({
  Name = "Refresh ESP Leaderboards",
  Callback = function()
   Fn.refreshEspLeaderboards()
   Fn.notifyUi("ESP Leaderboards", "Cache cleared; refreshing live ranks.", 3, "refresh-cw")
  end,
 })
 local initBody, initHdr = Fn.buildEspRadarSummary()
 UI.espRadarPara = travelTab:CreateParagraph({
  Title = initHdr,
  Content = initBody,
 })
 State.lastEspRadarText = initHdr .. "\n" .. initBody
end
-- Section: 18-runtime-services - low-graphics, anti-AFK, drag and cleanup wiring
function Fn.applyLowGfx(enable)
 local lighting = Svc.Lighting
 if enable then
  if not State.lowGfxBackup then State.lowGfxBackup = { effects = {} } end
  local backup = State.lowGfxBackup
  for desc in pairs(backup.effects) do
   local okP, p = Fn.try("runtime-services", function() return desc.Parent end)
   if not okP or p == nil then backup.effects[desc] = nil end
  end
  if backup.globalShadows == nil then
   Fn.try("runtime-services", function() backup.globalShadows = lighting.GlobalShadows end)
  end
  if backup.fogEnd == nil then
   Fn.try("runtime-services", function() backup.fogEnd = lighting.FogEnd end)
  end
  Fn.try("runtime-services", function() lighting.GlobalShadows = false end)
  Fn.try("runtime-services", function() lighting.FogEnd = 1e9 end)
  local function disableIn(container)
   if not container then return end
   for _, desc in ipairs(container:GetDescendants()) do
    if Const.LOW_GFX_CLASSES[desc.ClassName] then
     if backup.effects[desc] == nil then
      local ok, orig = Fn.try("runtime-services", function() return desc.Enabled end)
      if ok and type(orig) == "boolean" then backup.effects[desc] = orig end
     end
     Fn.try("runtime-services", function() desc.Enabled = false end)
    end
   end
  end
  disableIn(lighting)
  disableIn(Svc.Workspace)
  if not State.lowGfxBound then
   State.lowGfxBound = true
   local function onNewDesc(desc)
    if not Cfg.lowGfxEnabled or State.destroyed or not Const.LOW_GFX_CLASSES[desc.ClassName] then return end
    if backup.effects[desc] == nil then
     local ok, orig = pcall(function() return desc.Enabled end)
     if ok and type(orig) == "boolean" then backup.effects[desc] = orig end
    end
    pcall(function() desc.Enabled = false end)
   end
   if Conn.lowGfxWs then Fn.try("runtime-services", function() Conn.lowGfxWs:Disconnect() end) end
   Conn.lowGfxWs = Svc.Workspace.DescendantAdded:Connect(onNewDesc)
  end
 else
  if Conn.lowGfxWs then Fn.try("runtime-services", function() Conn.lowGfxWs:Disconnect() end); Conn.lowGfxWs = nil end
  State.lowGfxBound = false
  local backup = State.lowGfxBackup
  if not backup then return end
  local allRestored = true
  if backup.globalShadows ~= nil then
   local ok = Fn.try("runtime-services", function() lighting.GlobalShadows = backup.globalShadows end)
   if ok then backup.globalShadows = nil else allRestored = false end
  end
  if backup.fogEnd ~= nil then
   local ok = Fn.try("runtime-services", function() lighting.FogEnd = backup.fogEnd end)
   if ok then backup.fogEnd = nil else allRestored = false end
  end
  for desc, orig in pairs(backup.effects) do
   local okP, parent = Fn.try("runtime-services", function() return desc.Parent end)
   if not okP or not parent then
    backup.effects[desc] = nil
   else
    local ok = Fn.try("runtime-services", function() desc.Enabled = orig end)
    if ok then
     backup.effects[desc] = nil
    else
     allRestored = false
    end
   end
  end
  if allRestored and next(backup.effects) == nil then State.lowGfxBackup = nil end
 end
end
function Fn.resetCharacter()
 local char, hum = Fn.getCharParts()
 if hum then
  Fn.try("runtime-services", function() hum.Health = 0 end)
 elseif char then
  Fn.try("runtime-services", function() char:BreakJoints() end)
 end
end
function Fn.installRejoinBlockHook(enable)
 local active = (enable == true) and (not State.destroyed)
 env.SPTS_BlockForcedRejoin = active
 if active and not env.SPTS_RejoinBlockHooked
  and type(hookmetamethod) == "function" and type(newcclosure) == "function" and type(getnamecallmethod) == "function" then
  local okHook = Fn.try("runtime-services", function()
   local oldNc
   oldNc = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
    if env.SPTS_BlockForcedRejoin and (type(checkcaller) ~= "function" or not checkcaller()) then
     local m = getnamecallmethod()
     if m == "FireServer" and typeof(self) == "Instance" and self.ClassName == "RemoteEvent" and self.Name == "RemoteEvent" then
      local a1 = select(1, ...)
      if type(a1) == "table" and a1[1] == "Rejoin_Request" then
       env.SPTS_ForcedRejoinsBlocked = (env.SPTS_ForcedRejoinsBlocked or 0) + 1
       return nil
      end
     end
    end
    return oldNc(self, ...)
   end))
   env.SPTS_RejoinBlockHooked = true end)
  if not okHook then env.SPTS_RejoinBlockHooked = false end
 end
 State.antiAfkHookActive = (env.SPTS_BlockForcedRejoin == true) and (env.SPTS_RejoinBlockHooked == true)
end
function Fn.neutralizeGameIdleRejoin(enable)
 local cds = Fn.getCDS()
 if cds and type(cds) == "table" then
  if enable then
   if State.antiAfkOrigRejoinTime == nil and tonumber(cds.RejoinLoopTime) and cds.RejoinLoopTime < 1e9 then
    State.antiAfkOrigRejoinTime = cds.RejoinLoopTime
   end
   cds.RejoinLoopTime = math.huge
  elseif State.antiAfkOrigRejoinTime then
   cds.RejoinLoopTime = State.antiAfkOrigRejoinTime
  end
 end
 if not enable then
  State.antiAfkRejoinNeutralized = false
  State.antiAfkPatchedScript = nil
  return
 end
 local ps = LocalPlayer and LocalPlayer:FindFirstChild("PlayerScripts")
 local lsInst = ps and ps:FindFirstChild("LocalScript")
 if State.antiAfkRejoinNeutralized and lsInst and State.antiAfkPatchedScript == lsInst then return end
 local patched = false
 if type(getgc) == "function" and type(debug) == "table" and type(debug.info) == "function"
  and type(debug.getupvalues) == "function" and type(debug.setupvalue) == "function" then
  for _, obj in ipairs(getgc()) do
   if type(obj) == "function" and (type(islclosure) ~= "function" or islclosure(obj)) then
    local src, line, fname = debug.info(obj, "s"), debug.info(obj, "l"), debug.info(obj, "n")
    if type(src) == "string" and string.find(src, "PlayerScripts.LocalScript", 1, true) then
     local okU, ups = Fn.try("runtime-services", debug.getupvalues, obj)
     if okU and type(ups) == "table" then
      if type(ups[1]) == "number" and ups[1] >= 300 and ups[1] < 1e9
       and typeof(ups[2]) == "Instance" and ups[2].Name == "RemoteEvent" then
       if Fn.try("runtime-services", debug.setupvalue, obj, 1, math.huge) then patched = true end
      elseif #ups == 1 and type(ups[1]) == "number"
       and (fname == "resetTimer" or (type(line) == "number" and line >= 5620 and line <= 5640)) then
       if Fn.try("runtime-services", debug.setupvalue, obj, 1, -1e9) then patched = true end
      end
     end
    end
   end
  end
 end
 State.antiAfkRejoinNeutralized = patched or State.antiAfkHookActive
 if State.antiAfkRejoinNeutralized and lsInst then State.antiAfkPatchedScript = lsInst end
end
function Fn.applyAntiAfkState(enable)
 Fn.installRejoinBlockHook(enable)
 Fn.neutralizeGameIdleRejoin(enable)
 if enable then
  if type(getconnections) ~= "function" then
   if UI.updateMiscHint then UI.updateMiscHint() end
   return
  end
  local ok, conns = Fn.try("runtime-services", function() return getconnections(LocalPlayer.Idled) end)
  if not ok or type(conns) ~= "table" then
   if UI.updateMiscHint then UI.updateMiscHint() end
   return
  end
  local seen = {}
  local recorded = {}
  for _, oldC in ipairs(State.disabledIdleConns or {}) do
   seen[oldC] = true
   table.insert(recorded, oldC)
  end
  local count = 0
  for _, c in ipairs(conns) do
   local fnOk, fn = Fn.try("runtime-services", function() return c.Function end)
   local fnVal = fnOk and fn or nil
   if fnVal ~= State.ownIdledFn then
    count = count + 1
    if fnVal and type(debug) == "table" and type(debug.info) == "function"
     and type(debug.getupvalues) == "function" and type(debug.setupvalue) == "function" then
     local src = debug.info(fnVal, "s")
     if type(src) == "string" and string.find(src, "LocalScript", 1, true) then
      local okU, ups = Fn.try("runtime-services", debug.getupvalues, fnVal)
      if okU and type(ups) == "table" and type(ups[1]) == "number" and ups[1] < 1e9 then
       Fn.try("runtime-services", debug.setupvalue, fnVal, 1, math.huge)
      end
     end
    end
    if c.Enabled ~= false and type(c.Disable) == "function" then
     local disOk = Fn.try("runtime-services", function() c:Disable() end)
     if disOk and not seen[c] then
      seen[c] = true
      table.insert(recorded, c)
     end
    end
   end
  end
  State.disabledIdleConns = recorded
  State.antiAfkDisabledCount = count
 else
  local remaining = {}
  for _, c in ipairs(State.disabledIdleConns or {}) do
   local ok = true
   if type(c.Enable) == "function" then
    ok = Fn.try("runtime-services", function() c:Enable() end)
   end
   if not ok then table.insert(remaining, c) end
  end
  State.disabledIdleConns = remaining
  State.antiAfkDisabledCount = 0
 end
 if UI.updateMiscHint then UI.updateMiscHint() end
end
function Fn.sendInputPing(now)
 if State.destroyed or not Cfg.antiAfkEnabled then return false end
 local t = tonumber(now) or os.clock()
 if (t - (State.lastInputPingTick or 0)) < 5.0 then return false end
 if Fn.fireRemote({ "InputPing" }) then
  State.lastInputPingTick = t
  State.nextInputPingAt = t + Fn.nextJitteredDelay(45, 0.15)
  return true
 end
 return false
end
function Fn.pulseAntiAfk(sourceTag)
 if not Cfg.antiAfkEnabled or State.destroyed then return end
 if State.antiAfkPulseBusy then return end
 State.antiAfkPulseBusy = true
 task.delay(0.3, function() State.antiAfkPulseBusy = false end)
 State.lastAntiAfkPulseTick = os.clock()
 State.nextAntiAfkPulseAt = State.lastAntiAfkPulseTick + Fn.nextJitteredDelay(90, 0.15)
 State.antiAfkPulses = (State.antiAfkPulses or 0) + 1
 Fn.applyAntiAfkState(true)
 Fn.sendInputPing(State.lastAntiAfkPulseTick)
 if Svc.VirtualInputManager then
  Fn.try("runtime-services", function() Svc.VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.F15, false, game) end)
  task.delay(0.05, function()
   Fn.try("runtime-services", function()
    if Svc.VirtualInputManager then
     Svc.VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.F15, false, game)
    end end) end)
 end
 Fn.try("runtime-services", function()
  Svc.VirtualUser:CaptureController()
  local cam = Svc.Workspace.CurrentCamera
  local cf = cam and cam.CFrame or CFrame.new()
  if type(Svc.VirtualUser.Button2Down) == "function" and type(Svc.VirtualUser.Button2Up) == "function" then
   Svc.VirtualUser:Button2Down(Vector2.zero, cf)
   task.delay(0.05, function()
    Fn.try("runtime-services", function() Svc.VirtualUser:Button2Up(Vector2.zero, cf) end) end)
  end
  Svc.VirtualUser:ClickButton2(Vector2.zero) end)
 if UI.updateMiscHint then UI.updateMiscHint() end
end
if not State.destroyed and UI.tabs and UI.tabs.Settings then
 local settingsTab = UI.tabs.Settings
 UI.optionMaps = UI.optionMaps or {}
 UI.optionMaps.whInterval = {
  options = { "1m", "5m", "15m", "1h" },
  keyToLabel = { [60] = "1m", [300] = "5m", [900] = "15m", [3600] = "1h" },
  labelToKey = { ["1m"] = 60, ["5m"] = 300, ["15m"] = 900, ["1h"] = 3600 },
 }

 settingsTab:CreateSection("Server & Session")
 UI.autoHopToggle = settingsTab:CreateToggle({
  Name = "Auto Server Hop (>=5 Players)",
  CurrentValue = Cfg.autoHopEnabled == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.autoHopEnabled = val == true
   Fn.saveConfig()
   if not Cfg.autoHopEnabled and State.hopping and not State.hopIsManual then
    Fn.cancelServerHop()
   elseif Cfg.autoHopEnabled and #Svc.Players:GetPlayers() >= Fn.getAutoHopThreshold() and not State.hopping then
    Fn.startServerHop()
   end
  end,
 })
 UI.hopBtn = settingsTab:CreateButton({
  Name = "Hop Lowest Server",
  Callback = function()
   if State.hopping then Fn.cancelServerHop() else Fn.startServerHop(true) end
  end,
 })
 UI.antiAfkToggle = settingsTab:CreateToggle({
  Name = "Anti-AFK & Rejoin Block",
  CurrentValue = Cfg.antiAfkEnabled == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.antiAfkEnabled = val == true
   Fn.applyAntiAfkState(Cfg.antiAfkEnabled)
   if Cfg.antiAfkEnabled then Fn.pulseAntiAfk("Toggle") end
   Fn.saveConfig()
  end,
 })
 UI.autoRejoinToggle = settingsTab:CreateToggle({
  Name = "Auto Rejoin on Disconnect",
  CurrentValue = Cfg.autoRejoinEnabled == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.autoRejoinEnabled = val == true
   Fn.saveConfig()
  end,
 })
 UI.keepTpToggle = settingsTab:CreateToggle({
  Name = "Keep Script on Teleport",
  CurrentValue = Cfg.keepOnTeleport == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.keepOnTeleport = val == true
   if Cfg.keepOnTeleport then
    env.SPTS_KeepTP = true
    Fn.saveConfig()
    Fn.queueReexec()
   else
    env.SPTS_KeepTP = false
    Fn.clearReexecQueueFlags()
    Fn.saveConfig()
   end
   if UI.updateMiscHint then UI.updateMiscHint() end
  end,
 })
 settingsTab:CreateButton({
  Name = "Rejoin Current Server",
  Callback = function()
   task.spawn(function() Fn.triggerRejoin(nil, true) end)
  end,
 })
 settingsTab:CreateButton({
  Name = "Reset Character",
  Callback = Fn.resetCharacter,
 })

 settingsTab:CreateSection("Performance & Utility")
 UI.noclipToggle = settingsTab:CreateToggle({
  Name = "Noclip",
  CurrentValue = Cfg.noclipEnabled == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.noclipEnabled = val == true
   State.manualNoclipActive = Cfg.noclipEnabled
   if not Cfg.noclipEnabled then Fn.setCharNoclip(LocalPlayer and LocalPlayer.Character, false) end
   Fn.saveConfig()
  end,
 })
 UI.lowGfxToggle = settingsTab:CreateToggle({
  Name = "Low Graphics Mode",
  CurrentValue = Cfg.lowGfxEnabled == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.lowGfxEnabled = val == true
   Fn.applyLowGfx(Cfg.lowGfxEnabled)
   Fn.saveConfig()
  end,
 })
 local menuKeyOpts = { "RightShift", "RightControl", "Insert", "Quote", "K", "M", "F2", "F4" }
 if type(Cfg.menuKeyName) == "string" and Cfg.menuKeyName ~= "" and not table.find(menuKeyOpts, Cfg.menuKeyName) then
  table.insert(menuKeyOpts, Cfg.menuKeyName)
 end
 UI.menuKeyDropdown = settingsTab:CreateDropdown({
  Name = "Menu Toggle Key (Applies on Reload)",
  Options = menuKeyOpts,
  CurrentOption = { Cfg.menuKeyName or "RightShift" },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local picked = Fn.pickDropdownFirst(opts)
   if type(picked) == "string" and picked ~= "" then
    Cfg.menuKeyName = picked
    Fn.saveConfig()
    Fn.notifyUi("Toggle Key Saved", "Press " .. picked .. " after next script reload.", 3.5, "keyboard")
   end
  end,
 })
 UI.reexecInput = settingsTab:CreateInput({
  Name = "Custom Re-Exec HTTPS URL",
  CurrentValue = Cfg.reexecUrl or "",
  PlaceholderText = "https://...",
  RemoveTextAfterFocusLost = false,
  Callback = function(txt)
   if State.syncingGui or State.destroyed then return end
   local v = string.gsub(tostring(txt or ""), "%s+", "")
   if v == "" or string.sub(v, 1, 8) == "https://" then
    Cfg.reexecUrl = v
    Fn.saveConfig()
    Fn.queueReexec()
    if UI.updateMiscHint then UI.updateMiscHint() end
   end
  end,
 })

 settingsTab:CreateSection("Discord Webhook & Remote")
 UI.webhookStatusPara = settingsTab:CreateParagraph({
  Title = "Webhook & Remote Status",
  Content = "Loading...",
 })
 local subFeedbackUntil = 0
 local lastWhStatusSig = ""
 UI.updateWebhookStatus = function()
  local ivTag = Fn.formatWebhookInterval(Cfg.webhookInterval)
  local hasUrl = (type(Cfg.webhookUrl) == "string" and Cfg.webhookUrl ~= "")
  local whPart = hasUrl and ("WH:" .. ivTag) or "WH:off"
  if not Cfg.remoteCmdEnabled then
   State.remoteStatusText = "Off"
  elseif not hasUrl then
   State.remoteStatusText = "No URL"
  elseif State.remoteStatusText == "Off" or State.remoteStatusText == "No URL" then
   State.remoteStatusText = "Ready"
  end
  local stText = State.remoteStatusText or "Off"
  local rcPart = Cfg.remoteCmdEnabled and ("RC:" .. stText) or "RC:off"
  local hdr = "Webhook & Remote · " .. whPart .. " · " .. rcPart
  local body = Fn.buildWebhookFooterHint(Cfg.webhookUrl, Cfg.remoteCmdEnabled, stText, Fn.getWebhookRemoteTopic())
  local sig = hdr .. "\n" .. body
  if UI.webhookStatusPara and os.clock() >= subFeedbackUntil and sig ~= lastWhStatusSig then
   lastWhStatusSig = sig
   Fn.try("ui", function() UI.webhookStatusPara:Set({ Title = hdr, Content = body }) end)
  end
 end
 local function setSubFeedback(text)
  subFeedbackUntil = os.clock() + 3.5
  lastWhStatusSig = ""
  if UI.webhookStatusPara then
   Fn.try("ui", function() UI.webhookStatusPara:Set({ Title = "Webhook & Remote", Content = tostring(text) }) end)
  end
  task.delay(3.6, function()
   if not State.destroyed and os.clock() >= subFeedbackUntil and UI.updateWebhookStatus then
    UI.updateWebhookStatus()
   end
  end)
 end
 UI.webhookInput = settingsTab:CreateInput({
  Name = "Discord Webhook URL",
  CurrentValue = Cfg.webhookUrl or "",
  PlaceholderText = "https://discord.com/api/webhooks/...",
  RemoveTextAfterFocusLost = false,
  Callback = function(txt)
   if State.syncingGui or State.destroyed then return end
   local newUrl = string.gsub(tostring(txt or ""), "%s+", "")
   if newUrl == Cfg.webhookUrl then return end
   Cfg.webhookUrl = newUrl
   Fn.writeFile(Const.WEBHOOK_FILE, Cfg.webhookUrl)
   Fn.resetRemotePollState()
   Fn.resetAllGainTracks(os.clock())
   State.lastWebhookTick = os.clock()
   State.webhookStartedTick = os.clock()
   subFeedbackUntil = 0
   UI.updateWebhookStatus()
   Fn.saveConfig()
  end,
 })
 local wiSpec = UI.optionMaps.whInterval
 UI.whIntervalDropdown = settingsTab:CreateDropdown({
  Name = "Report Interval",
  Options = wiSpec.options,
  CurrentOption = { wiSpec.keyToLabel[tonumber(Cfg.webhookInterval) or 60] or wiSpec.options[1] },
  MultipleOptions = false,
  Callback = function(opts)
   if State.syncingGui or State.destroyed then return end
   local key = wiSpec.labelToKey[Fn.pickDropdownFirst(opts)]
   if key then
    Cfg.webhookInterval = key
    UI.updateWebhookStatus()
    Fn.saveConfig()
   end
  end,
 })
 UI.remoteCmdToggle = settingsTab:CreateToggle({
  Name = "Enable Discord Remote Commands",
  CurrentValue = Cfg.remoteCmdEnabled == true,
  Callback = function(val)
   if State.syncingGui or State.destroyed then return end
   Cfg.remoteCmdEnabled = val == true
   Fn.resetRemotePollState()
   State.remoteStatusText = Cfg.remoteCmdEnabled and ((Cfg.webhookUrl ~= "") and "Ready" or "No URL") or "Off"
   subFeedbackUntil = 0
   UI.updateWebhookStatus()
   Fn.saveConfig()
  end,
 })
 UI.ownerIdInput = settingsTab:CreateInput({
  Name = "Discord User ID (Disconnect Ping)",
  CurrentValue = Cfg.remoteOwnerId or "",
  PlaceholderText = "Numeric Discord user ID",
  RemoveTextAfterFocusLost = false,
  Callback = function(txt)
   if State.syncingGui or State.destroyed then return end
   Cfg.remoteOwnerId = string.gsub(tostring(txt or ""), "%s+", "")
   Fn.saveRemoteConfig()
  end,
 })
 UI.quickCmdInput = settingsTab:CreateInput({
  Name = "Run Quick Remote Command",
  CurrentValue = "",
  PlaceholderText = "!menu bt, !upgstat bt, !status",
  RemoveTextAfterFocusLost = true,
  Callback = function(txt)
   if State.syncingGui or State.destroyed then return end
   local cmdStr = tostring(txt or "")
   if cmdStr == "" then return end
   local ok, msg = Fn.handleRemoteCommand(cmdStr, "Local")
   setSubFeedback((ok and "OK: " or "Err: ") .. tostring(msg))
   Fn.notifyUi("Quick Command", (ok and "OK: " or "Err: ") .. tostring(msg), 3, ok and "check" or "alert-circle")
  end,
 })
 settingsTab:CreateButton({
  Name = "Send Stat Report Now",
  Callback = function()
   if State.webhookSendBusy then return end
   UI.updateWebhookStatus()
   local ok, msg = Fn.sendDiscordWebhook(Cfg.webhookUrl, true)
   setSubFeedback(ok and "Report sent (gains reset)" or ("Err: " .. tostring(msg)))
   Fn.notifyUi("Discord Report", ok and "Stat report sent." or tostring(msg), 3, ok and "send" or "alert-circle")
  end,
 })
 settingsTab:CreateButton({
  Name = "Post Discord Control Panel",
  Callback = function()
   if State.webhookSendBusy then return end
   if Cfg.webhookUrl ~= "" and not Cfg.remoteCmdEnabled then
    Cfg.remoteCmdEnabled = true
    Fn.resetRemotePollState()
    State.remoteStatusText = "Ready"
    Fn.syncAllGuiVisuals()
   end
   UI.updateWebhookStatus()
   Fn.saveConfig()
   local ok, msg = Fn.handleRemoteCommand("!controls", LocalPlayer.DisplayName)
   setSubFeedback(ok and "Discord panel posted" or ("Err: " .. tostring(msg)))
   Fn.notifyUi("Discord Panel", ok and "Posted interactive control panel." or tostring(msg), 3, ok and "layout" or "alert-circle")
  end,
 })
 settingsTab:CreateButton({
  Name = "Clear Saved Webhook URL",
  Callback = function()
   Cfg.webhookUrl = ""
   Fn.writeFile(Const.WEBHOOK_FILE, "")
   Fn.resetRemotePollState()
   if UI.webhookInput and type(UI.webhookInput.Set) == "function" then
    State.syncingGui = true
    Fn.try("ui", function() UI.webhookInput:Set("") end)
    State.syncingGui = false
   end
   State.remoteStatusText = Cfg.remoteCmdEnabled and "No URL" or "Off"
   subFeedbackUntil = 0
   UI.updateWebhookStatus()
   Fn.saveConfig()
   Fn.notifyUi("Webhook Cleared", "Removed saved Discord webhook URL.", 3, "trash-2")
  end,
 })
 UI.updateWebhookStatus()

 settingsTab:CreateSection("Diagnostics & Unload")
 UI.diagPara = settingsTab:CreateParagraph({
  Title = "Runtime Diagnostics",
  Content = "Loading...",
 })
 local lastDiagSig = ""
 UI.updateMiscHint = function()
  if not UI.diagPara then return end
  local hasQ = type(Fn.getQueueOnTeleport()) == "function"
  local reexecStatus
  local caps = Fn.getRuntimeCapabilities()
  local srcTag = (Cfg.reexecUrl ~= "" and "URL")
   or (Fn.isFile("spts_fixed.lua") and "spts_fixed.lua")
   or (Fn.isFile("spts_cache.lua") and "spts_cache.lua")
   or (Fn.isFile("spts.lua") and "spts.lua")
   or ((type(Const.DEFAULT_REEXEC_URL) == "string" and Const.DEFAULT_REEXEC_URL ~= "") and "Default URL" or "None")
  if not Cfg.keepOnTeleport then reexecStatus = "Re-exec: OFF"
  elseif not hasQ then reexecStatus = "Re-exec: Missing queue_on_teleport"
  elseif State.teleportQueued then reexecStatus = ("Re-exec: Queued (%s)"):format(srcTag)
  else reexecStatus = ("Re-exec: Ready (%s)"):format(srcTag) end
  local blk = tonumber(env.SPTS_ForcedRejoinsBlocked) or 0
  local guardTag = State.antiAfkHookActive and "RejoinBlock" or (State.antiAfkRejoinNeutralized and "LoopPatched" or "Basic")
  local afkStatus = Cfg.antiAfkEnabled and ("Anti-AFK: ON (%s | %d Idled | %d blk | %d pulses)"):format(guardTag, State.antiAfkDisabledCount or 0, blk, State.antiAfkPulses or 0) or "Anti-AFK: OFF"
  local diagStatus = ("Diagnostics: %d captured (%d recent)"):format(State.diagCount or 0, #(State.diagLog or {}))
  local latestErr = (State.diagLog and State.diagLog[#State.diagLog]) or nil
  if latestErr then
   local eMsg = tostring(latestErr.scope or "err") .. ": " .. tostring(latestErr.message or "")
   if #eMsg > 46 then eMsg = string.sub(eMsg, 1, 43) .. "..." end
   diagStatus = diagStatus .. "\nLast: " .. eMsg
  end
  local capStatus = ("Caps: files %s/%s/%s | queue %s | http %s | UI %s"):format(
   caps.fileRead and "R" or "-", caps.fileWrite and "W" or "-", caps.fileDelete and "D" or "-",
   caps.queueOnTeleport and "ok" or "-", caps.httpRequest and "ok" or "-", caps.getHui and "hui" or "fallback")
  local body = reexecStatus .. "\n" .. afkStatus .. "\n" .. diagStatus .. "\n" .. capStatus
  if body ~= lastDiagSig then
   lastDiagSig = body
   Fn.try("ui", function() UI.diagPara:Set({ Title = "Runtime Diagnostics", Content = body }) end)
  end
 end
 UI.updateMiscHint()
 local armedUnloadUntil = 0
 local unloadBtn
 unloadBtn = settingsTab:CreateButton({
  Name = "Unload SPTS Hub",
  Callback = function()
   local now = os.clock()
   if now <= armedUnloadUntil then
    Fn.cleanup(false)
    return
   end
   armedUnloadUntil = now + 4.0
   Fn.try("ui", function() unloadBtn:Set("Click Again to Confirm Unload") end)
   task.delay(4.1, function()
    if not State.destroyed and os.clock() > armedUnloadUntil and unloadBtn then
     Fn.try("ui", function() unloadBtn:Set("Unload SPTS Hub") end)
    end
   end)
  end,
 })
end
-- Section: 19-lifecycle-and-hop - cleanup, rejoin, disconnect handling, prompt hook, server hop, character respawn reset
function Fn.cleanup(keepReexec)
 if State.destroyed then return end
 State.destroyed = true
 if keepReexec ~= true then env.SPTS_KeepTP = false end
 local function step(fn)
  local ok, err = pcall(fn)
  if not ok then warn("[SPTS] Cleanup step failed:", err) end
 end
 for name, conn in pairs(Conn) do
  step(function() conn:Disconnect() end)
  Conn[name] = nil
 end
 State.hopToken = State.hopToken + 1
 State.hopping = false
 env.SPTS_BlockForcedRejoin = false
 Fn.resetHopState(true)
 State.rejoining = false
 State.rejoinToken = State.rejoinToken + 1
 Fn.clearReexecQueueFlags()
 State.goToTarget = nil
 State.fsWeightSafePos = nil
 State.mainQuestTurnInActive = false
 State.mainQuestArrivedTick = 0
 State.mainQuestDialogOpened = false
 State.mainQuestDialogClosedTick = 0
 State.mainQuestTalkClickedTick = 0
 State.mainQuestTurnInSnapNo = nil
 State.rebindingKey = false
 State.resting = false
 State.manualNoclipActive = false
 step(function() Fn.releaseAutofarmInvisibility() end)
 step(function() Fn.releaseGameFlightDrive() end)
 State.groundRayCache = nil
 Cfg.noclipEnabled = false
 for _, k in ipairs(Const.STAT_KEYS) do Cfg.trainEnabled[k] = false end
 Cfg.monsterFarmEnabled = false
 Cfg.rangedSphereEnabled = false
 State.rangedSphereAtPerch = false
 step(function() Fn.clearAllEsp() end)
 step(function() Fn.stopMeditation(true) end)
 step(function() Fn.stopSoulAttack(true) end)
 step(function() Fn.unequipChain(true) end)
 step(function() Fn.unequipWeights(true) end)
 step(function() Fn.unequipFistWeights(true) end)
 local char, hum, root = Fn.getCharParts()
 if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget then
  step(function() Fn.stopNativeFlight(char, hum, root, os.clock()) end)
  step(function() Fn.setFlightState(false, os.clock()) end)
 end
 State.flightSteerTarget = nil
 step(function() Fn.applyAntiAfkState(false) end)
 step(function() Fn.applyLowGfx(false) end)
 step(function() Fn.clearFloatMover(hum, root, true) end)
 step(function()
  local char = LocalPlayer and LocalPlayer.Character
  Fn.setCharNoclip(char, false) end)
 step(function()
  if State.localSafePad then State.localSafePad:Destroy(); State.localSafePad = nil end
  Fn.clearZonePad() end)
 step(function()
  local cam = Svc.Workspace.CurrentCamera
  if cam and cam.CameraType == Enum.CameraType.Scriptable then cam.CameraType = Enum.CameraType.Custom end end)
 step(function()
  if UI.rayfield and type(UI.rayfield.Destroy) == "function" then UI.rayfield:Destroy() end end)
 step(function()
  if UI.screenGui then UI.screenGui:Destroy() end end)
 State.espPlayerMemory = {}
 State.specialSkillCooldowns = {}
 State.diagSeen = {}
 State.diagSeenCount = 0
 for k in pairs(UI) do UI[k] = nil end
 if env.SPTS_Cleanup == Fn.cleanup then env.SPTS_Cleanup = nil end
 if env.SPTS_QueueReexec == Fn.queueReexec then env.SPTS_QueueReexec = nil end
end
env.SPTS_Cleanup = Fn.cleanup
State.ownIdledFn = function()
 Fn.pulseAntiAfk("Idled")
end
Conn.idledConn = LocalPlayer.Idled:Connect(State.ownIdledFn)
Fn.applyAntiAfkState(Cfg.antiAfkEnabled)
if Cfg.antiAfkEnabled then Fn.pulseAntiAfk("Startup") end
if Cfg.lowGfxEnabled then Fn.applyLowGfx(true) end
function Fn.classifyRestartNotice(seconds, message, title, mode)
 if mode == "WaitDone" or mode == "Wait" then return { kind = "ignore" } end
 if type(seconds) ~= "number" or type(message) ~= "string" then return { kind = "ignore" } end
 local hasTitle = (type(title) == "string" and title ~= "")
 if hasTitle and mode == "Claim" then
  return { kind = "claim", title = title, message = message }
 end
 if not hasTitle then
  return { kind = "restart", seconds = math.max(0, math.floor(seconds + 0.5)), message = message }
 end
 return { kind = "message", title = title, message = message }
end
function Fn.installRestartNoticeHook()
 if State.destroyed then return false end
 local ev = Svc.ReplicatedStorage:FindFirstChild("RestartNoticeEvent")
 if not ev or not ev:IsA("RemoteEvent") then return false end
 if Conn.restartNoticeConn then
  Fn.try("lifecycle", function() Conn.restartNoticeConn:Disconnect() end)
  Conn.restartNoticeConn = nil
 end
 Conn.restartNoticeConn = ev.OnClientEvent:Connect(function(seconds, message, title, mode)
  if State.destroyed then return end
  local info = Fn.classifyRestartNotice(seconds, message, title, mode)
  if info.kind == "claim" then
   local now = os.clock()
   if (now - (State.lastRestartClaimTick or 0)) < 15.0 then return end
   State.lastRestartClaimTick = now
   task.delay(0.5, function()
    if State.destroyed then return end
    local okClaim = Fn.try("restart-claim", function() ev:FireServer("Claim") end)
    if okClaim then
     Fn.try("restart-claim", function()
      local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
      local rg = pg and pg:FindFirstChild("RestartNoticeGui")
      if rg and rg:IsA("ScreenGui") then rg.Enabled = false end end)
     if type(Cfg.webhookUrl) == "string" and Cfg.webhookUrl ~= "" then
      task.spawn(Fn.sendDiscordReply, "Restart Compensation Claimed", tostring(info.message or "Claimed"), 3066993, false, false)
     end
    end end)
  elseif info.kind == "restart" then
   if Cfg.keepOnTeleport then Fn.try("lifecycle", Fn.queueReexec) end
   task.spawn(Fn.sendRestartAlert, info.seconds, info.message)
  end end)
 return true
end
Fn.installRestartNoticeHook()
function Fn.triggerRejoin(reason, force)
 if State.destroyed or State.rejoining or State.hopping then return false end
 if not force and not Cfg.autoRejoinEnabled then return false end
 State.rejoining = true
 State.rejoinToken = State.rejoinToken + 1
 local myToken = State.rejoinToken
 local function stillValid()
  return not State.destroyed and State.rejoinToken == myToken and (force or Cfg.autoRejoinEnabled)
 end
 task.delay(8, function()
  if State.rejoinToken == myToken then State.rejoining = false end end)
 if reason and reason ~= "" then
  task.spawn(function() Fn.try("disconnect-log", Fn.sendDisconnectLog, reason) end)
 end
 if not stillValid() then
  if State.rejoinToken == myToken then State.rejoining = false end
  return false
 end
 Fn.queueReexec()
 task.wait(1)
 if not stillValid() then
  if State.rejoinToken == myToken then State.rejoining = false end
  return false
 end
 local okTp = Fn.try("lifecycle", function() Svc.TeleportService:Teleport(TARGET_PLACE_ID, LocalPlayer) end)
 if not okTp and State.rejoinToken == myToken then State.rejoining = false end
 return okTp
end
function Fn.handleDisconnect(reason)
 if State.destroyed then return end
 local r = (type(reason) == "string" and reason ~= "") and reason or "Disconnected"
 Fn.try("disconnect-log", Fn.sendDisconnectLog, r)
 if Cfg.autoRejoinEnabled and not State.rejoining and not State.hopping then Fn.triggerRejoin() end
end
function Fn.handleHopFailure(reason, isDeadError)
 if State.destroyed then return end
 local reasonStr = tostring(reason or "Dead server")
 local isBusy = Fn.isTeleportBusyError(reasonStr)
 if State.hopAttemptId > 0 and State.hopFailedAttemptId == State.hopAttemptId then
  if isBusy and State.hopRetryDelay < 5.0 then
   State.hopRetryDelay = 5.0
   if State.hopFailedServerId then State.deadServerIds[State.hopFailedServerId] = nil end
  end
  return
 end
 State.hopFailedAttemptId = State.hopAttemptId
 State.hopFailedServerId = State.hopPendingServerId
 State.lastHopFailureTick = os.clock()
 Fn.clearReexecQueueFlags()
 State.hopTeleportInProgress = false
 State.hopFailReason = reasonStr
 State.hopAttemptFailed = true
 State.hopRetryDelay = isBusy and 5.0 or 2.0
 if State.hopPendingServerId then
  if not isBusy and isDeadError ~= false then Fn.markDeadServer(State.hopPendingServerId, reasonStr) end
  State.hopPendingServerId = nil
  State.hopPendingSince = 0
 end
 Fn.dismissTeleportErrorPrompt()
end
Conn.errMsgConn = Svc.GuiService.ErrorMessageChanged:Connect(function(msg)
 if msg and msg ~= "" then
  if State.hopping then
   if Fn.isTeleportBusyError(msg) then
    Fn.handleHopFailure(msg, false)
    return
   elseif Fn.isTeleportJoinError(msg) then
    Fn.handleHopFailure(msg, true)
    return
   end
   Fn.cancelServerHop()
  end
  task.spawn(Fn.handleDisconnect, msg)
 end end)
function Fn.ensurePromptHook()
 if State.promptOverlayRef and State.promptOverlayRef.Parent then return end
 State.promptOverlayRef = nil
 local rPrompt = Svc.CoreGui:FindFirstChild("RobloxPromptGui")
 local overlay = rPrompt and rPrompt:FindFirstChild("promptOverlay")
 if not overlay then return end
 State.promptOverlayRef = overlay
 if Conn.promptConn then
  Fn.try("lifecycle", function() Conn.promptConn:Disconnect() end)
 end
 Conn.promptConn = overlay.ChildAdded:Connect(function(child)
  if State.destroyed then return end
  if child.Name == "ErrorPrompt" then
   task.spawn(function()
    task.wait(0.2)
    if State.destroyed then return end
    local errTxt = ""
    Fn.try("lifecycle", function()
     for _, d in ipairs(child:GetDescendants()) do
      if d:IsA("TextLabel") and d.Name == "ErrorMessage" and d.Text ~= "" then
       errTxt = d.Text
       break
      end
     end end)
    if State.hopping then
     if Fn.isTeleportBusyError(errTxt) then
      Fn.handleHopFailure(errTxt, false)
      return
     elseif Fn.isTeleportJoinError(errTxt) or errTxt == "" then
      Fn.handleHopFailure(errTxt ~= "" and errTxt or "ErrorPromptDuringHop", true)
      return
     end
     Fn.cancelServerHop()
    end
    Fn.handleDisconnect(errTxt ~= "" and errTxt or "ErrorPrompt") end)
  end end)
end
 Fn.try("prompt-hook", Fn.ensurePromptHook)
Conn.tpConn = LocalPlayer.OnTeleport:Connect(function(tpState)
 if tpState == Enum.TeleportState.Failed then
  State.hopTeleportInProgress = false
  Fn.clearReexecQueueFlags()
  if State.hopping or State.hopPendingServerId then Fn.handleHopFailure("OnTeleportFailed", true) end
  return
 end
 if tpState == Enum.TeleportState.Canceled then
  State.hopTeleportInProgress = false
  Fn.clearReexecQueueFlags()
  return
 end
 if tpState == Enum.TeleportState.Started or tpState == Enum.TeleportState.InProgress then
  State.hopTeleportInProgress = true
  if State.hopPendingServerId then Fn.recordVisitedServer(State.hopPendingServerId) end
  if State.hopping and UI.hopBtn and type(UI.hopBtn.Set) == "function" then
   local txt = ("Teleporting (%dp)... [Cancel]"):format(State.hopPendingPlayerCount or 0)
   if State.lastHopBtnText ~= txt then
    State.lastHopBtnText = txt
    Fn.try("ui", function() UI.hopBtn:Set(txt) end)
   end
  end
 end
 if Cfg.keepOnTeleport and not State.teleportQueued then Fn.queueReexec() end end)
function Fn.resetHopState(resetManual)
 State.hopPendingServerId = nil
 State.hopPendingPlayerCount = 0
 State.hopPendingSince = 0
 State.hopAttemptFailed = false
 State.hopTeleportInProgress = false
 if resetManual then State.hopIsManual = false end
end
Conn.tpFailConn = Svc.TeleportService.TeleportInitFailed:Connect(function(plr, tpResult, errMsg)
 if plr ~= nil and plr ~= LocalPlayer then return end
 Fn.clearReexecQueueFlags()
 State.rejoining = false
 State.rejoinToken = State.rejoinToken + 1
 if State.hopping or State.hopPendingServerId then
  local resName = tpResult and tpResult.Name or "TeleportInitFailed"
  local isBusy = (tpResult == Enum.TeleportResult.Flooded) or Fn.isTeleportBusyError(errMsg)
  local isDead = (not isBusy) and (
   (tpResult == Enum.TeleportResult.GameEnded) or (tpResult == Enum.TeleportResult.GameFull)
   or (tpResult == Enum.TeleportResult.Unauthorized) or Fn.isTeleportJoinError(errMsg) )
  local detail = (type(errMsg) == "string" and errMsg ~= "") and (resName .. ": " .. errMsg) or resName
  Fn.handleHopFailure(detail, isDead)
 end end)
function Fn.getAutoHopThreshold()
 if State.minPublicServerPlayers and State.minPublicServerPlayers >= 5 and (os.clock() - (State.minPublicServerTick or 0)) < 120 then
  return 6
 end
 return 5
end
function Fn.updateHopButtonText()
 if State.hopping then return end
 if not UI.hopBtn or type(UI.hopBtn.Set) ~= "function" then return end
 local count = #Svc.Players:GetPlayers()
 local hopThresh = Fn.getAutoHopThreshold()
 local txt
 if count <= 2 then
  txt = ("Staying (%dp) · Hop now"):format(count)
 elseif count == 5 and hopThresh > 5 then
  txt = "Staying (5p, >=5) · Hop now"
 else
  txt = ("Hop Lowest Server (%dp)"):format(count)
 end
 if State.lastHopBtnText ~= txt then
  State.lastHopBtnText = txt
  Fn.try("ui", function() UI.hopBtn:Set(txt) end)
 end
end
function Fn.startServerHop(isManual)
 if State.hopping or State.destroyed or State.rejoining then return false end
 State.hopping = true
 State.hopToken = State.hopToken + 1
 State.hopAttemptFailed = false
 State.hopPendingServerId = nil
 State.hopFailReason = ""
 State.hopTeleportInProgress = false
 State.hopIsManual = (isManual == true)
 local myToken = State.hopToken
 local function setHopBtnText(txt)
  if UI.hopBtn and type(UI.hopBtn.Set) == "function" and State.lastHopBtnText ~= txt then
   State.lastHopBtnText = txt
   Fn.try("ui", function() UI.hopBtn:Set(txt) end)
  end
 end
 task.spawn(function()
  while State.hopping and State.hopToken == myToken and not State.destroyed do
   if not State.hopIsManual and #Svc.Players:GetPlayers() <= 2 then
    State.hopping = false
    Fn.resetHopState(true)
    Fn.updateHopButtonText()
    break
   end
   setHopBtnText("Searching lowest server... [Cancel]")
   local targetId, count, httpErr = Fn.findLowestServer(1, myToken)
   if not State.hopping or State.hopToken ~= myToken or State.destroyed then break end
   if not State.hopIsManual then
    local curPlrs = #Svc.Players:GetPlayers()
    if curPlrs <= 2 or (curPlrs <= 5 and not httpErr and (not count or count >= curPlrs)) then
     if curPlrs <= 5 and (not count or count >= 5) then
      State.minPublicServerPlayers = math.max(5, count or 5)
      State.minPublicServerTick = os.clock()
     end
     State.hopping = false
     Fn.resetHopState(true)
     Fn.updateHopButtonText()
     break
    end
   end
   if targetId then
    local sinceLastTp = os.clock() - (State.lastTpAttemptTick or 0)
    if sinceLastTp < 3.0 then
     local pad = 3.0 - sinceLastTp
     local w = 0
     while w < pad and State.hopping and State.hopToken == myToken and not State.destroyed do task.wait(0.25); w = w + 0.25 end
     if not State.hopping or State.hopToken ~= myToken or State.destroyed then break end
    end
    State.hopPendingServerId = targetId
    State.hopPendingPlayerCount = count or 0
    State.hopPendingSince = os.clock()
    State.hopAttemptId = State.hopAttemptId + 1
    State.lastTpAttemptTick = State.hopPendingSince
    State.hopAttemptFailed = false
    State.hopFailReason = ""
    State.hopRetryDelay = 2.0
    State.hopTeleportInProgress = false
    setHopBtnText(("Hopping (lowest avail: %dp)... [Cancel]"):format(count or 0))
    Fn.queueReexec()
    local tpOk, tpErr = Fn.try("lifecycle", function() Svc.TeleportService:TeleportToPlaceInstance(TARGET_PLACE_ID, targetId, LocalPlayer) end)
    if not tpOk then
     Fn.handleHopFailure(tostring(tpErr or "TeleportError"), true)
     local w = 0
     while w < (State.hopRetryDelay or 2.0) and State.hopping and State.hopToken == myToken and not State.destroyed do
      task.wait(0.25)
      w = w + 0.25
     end
    else
     local waitStart = os.clock()
     while true do
      if State.hopAttemptFailed or not State.hopping or State.hopToken ~= myToken or State.destroyed then break end
      local maxWait = State.hopTeleportInProgress and 45.0 or 12.0
      if (os.clock() - waitStart) >= maxWait then break end
      task.wait(0.2)
     end
     if State.hopAttemptFailed then
      local waitMsg = (State.hopRetryDelay >= 4.0) and "Teleport cooldown, waiting... [Cancel]" or "Dead server skipped, next... [Cancel]"
      setHopBtnText(waitMsg)
      local w = 0
      while w < (State.hopRetryDelay or 2.0) and State.hopping and State.hopToken == myToken and not State.destroyed do
       task.wait(0.25)
       w = w + 0.25
      end
     elseif State.hopping and State.hopToken == myToken and not State.destroyed and State.hopPendingServerId == targetId then
      Fn.handleHopFailure("TeleportTimeout", false)
      setHopBtnText("Server unresponsive, next... [Cancel]")
      local w = 0
      while w < 2.0 and State.hopping and State.hopToken == myToken and not State.destroyed do task.wait(0.25); w = w + 0.25 end
     end
    end
   elseif httpErr then
    setHopBtnText("Rate limited, waiting... [Cancel]")
    local waited = 0
    while waited < 12.0 and State.hopping and State.hopToken == myToken and not State.destroyed do task.wait(0.5); waited = waited + 0.5 end
   else
    State.hopResetAttempts = State.hopResetAttempts + 1
    if State.hopResetAttempts >= 5 then
     State.allServerIds = { State.actualHour }
     if type(game.JobId) == "string" and game.JobId ~= "" then table.insert(State.allServerIds, game.JobId) end
     local okH3, encH3 = Fn.try("lifecycle", function() return Svc.HttpService:JSONEncode(State.allServerIds) end)
     if okH3 and encH3 then Fn.writeFile(Const.HOP_FILE, encH3) end
     State.deadServerIds = {}
     State.hopResetAttempts = 0
    end
    State.serverPool = {}
    State.serverPoolFetchedAt = 0
    setHopBtnText("Resetting list, retrying... [Cancel]")
    local resetWait = math.min(30, 3 + State.hopResetAttempts * 3)
    local w = 0
    while w < resetWait and State.hopping and State.hopToken == myToken and not State.destroyed do task.wait(0.25); w = w + 0.25 end
   end
  end
  if State.hopToken == myToken and not State.destroyed then
   State.hopping = false
   Fn.resetHopState(true)
   State.hopResetAttempts = 0
   Fn.updateHopButtonText()
  end end)
 return true
end
function Fn.cancelServerHop()
 if not State.hopping then return end
 State.hopping = false
 State.hopToken = State.hopToken + 1
 Fn.resetHopState(true)
 Fn.updateHopButtonText()
end
Conn.plrAddConn = Svc.Players.PlayerAdded:Connect(function()
 Fn.updateHopButtonText()
 if Cfg.autoHopEnabled and #Svc.Players:GetPlayers() >= Fn.getAutoHopThreshold() and not State.hopping then
  Fn.startServerHop()
 end end)
Conn.plrRemConn = Svc.Players.PlayerRemoving:Connect(function()
 task.defer(function()
  if State.destroyed then return end
  if State.hopping and not State.hopIsManual and #Svc.Players:GetPlayers() <= 2 then
   State.hopping = false
   State.hopToken = State.hopToken + 1
   Fn.resetHopState(true)
  end
  Fn.updateHopButtonText() end) end)
Fn.updateHopButtonText()
if Cfg.autoHopEnabled and #Svc.Players:GetPlayers() >= Fn.getAutoHopThreshold() then
 task.delay(3.0, function()
  if not State.destroyed and Cfg.autoHopEnabled and #Svc.Players:GetPlayers() >= Fn.getAutoHopThreshold() and not State.hopping and not State.rejoining then
   Fn.startServerHop()
  end end)
end
Conn.espPlrRemConn = Svc.Players.PlayerRemoving:Connect(function(plr) Fn.removeEspForPlayer(plr, true) end)
Conn.espRenderConn = Svc.RunService.RenderStepped:Connect(function() Fn.try("esp", Fn.updateEspRender) end)
function Fn.handleCharacterAdded()
 if State.destroyed then return end
 State.groundRayCache = nil
 State.chainEquipped = false
 State.activeChainTier = 0
 State.lastChainReequipTick = 0
 State.chainMismatchCount = 0
 State.lastRespawnTick = os.clock()
 State.lastActiveTrainStat = nil
 State.weightsEquipped = false
 State.activeWeightTier = 0
 State.weightCapTier = 24
 State.weightProbeTier = nil
 State.weightProbeTick = 0
 State.weightStepDownTick = 0
 State.weightPendingStepDown = nil
 State.weightWarnAskSent = false
 State.weightTimeoutUntil = {}
 State.weightTimeoutCount = {}
 State.weightLastStepTick = 0
 State.activeFistWeight = 0
 State.activeFistWeightLabel = "None"
 State.lastFistWeightTick = 0
 State.lastZoneByStat = { BT = nil, FS = nil, PP = nil }
 State.lastZoneName = nil
 State.lastMonsterAtkUsed = nil
 State.activeChainLabel = "None"
 State.activeWeightLabel = "None"
 State.rangedSphereAtPerch = false
 State.groundStuckPos = nil
 State.groundStuckSince = 0
 State.groundStuckTick = 0
 State.groundStuckDist = nil
 State.groundFloatRecoverUntil = 0
 Fn.clearZonePad()
 Fn.setCharNoclip(nil, false)
 State.floatActive = false
 State.wasLoopActive = false
 Fn.recordBtDeath(os.clock())
 State.resting = false
 State.zoneArrivalTick = 0
 State.btInZoneTick = 0
 State.hpSamples = {}
 State.retreatReason = nil
 State.retreatLiftY = nil
 State.retreatCooldownUntil = 0
 if State.meditating then State.meditating = false; Fn.fireRemote({ "Meditation_Request", false }) end
 State.mainQuestTurnInActive = false
 State.mainQuestArrivedTick = 0
 State.mainQuestDialogOpened = false
 State.mainQuestDialogClosedTick = 0
 State.mainQuestTalkClickedTick = 0
 State.mainQuestTurnInSnapNo = nil
 State.soulLockPart = nil
 if State.flightActive then
  State.flightActive = false
  Fn.fireRemote({ "Update_Flying_Status", false })
 end
 Fn.clearGlobalActionFlags()
 State.flightHoverY = nil
 State.flightHoverStartedTick = 0
 Fn.releaseGameFlightDrive()
 State.flightSteerTarget = nil
 State.flightSteerStopDist = 16
 State.flightSteerClimb = true
 State.flightSteerNoclip = false
 State.nativeStuckPos = nil
 State.nativeStuckTick = 0
 State.nativeStuckNoclipUntil = 0
 State.fsWeightFlightActive = false
 State.nativeTravelActive = false
 State.lastFlightEngageTick = 0
 State.warnHooked = false
 State.warnTxtRef = nil
 State.promptOverlayRef = nil
 State.goToTarget = nil
 State.fsWeightSafePos = nil
 task.defer(function()
  if not State.destroyed then Fn.scanAllLocations() end end)
 task.delay(0.5, function()
  if not State.destroyed and Cfg.antiAfkEnabled then Fn.applyAntiAfkState(true) end end)
end
Conn.charConn = LocalPlayer.CharacterAdded:Connect(Fn.handleCharacterAdded)
-- Section: 20-heartbeat - heartbeat state machine, periodic maintenance and training dispatch
function Fn.syncActiveStatTransition(nextStat)
 local prev = State.lastActiveTrainStat
 if prev == nextStat then return end
 State.lastActiveTrainStat = nextStat
 if prev == "BT" and nextStat ~= "BT" then
  Fn.onLeaveBtTraining(nextStat)
 elseif prev ~= "BT" and nextStat == "BT" then
  Fn.onEnterBtTraining()
 end
end
function Fn.runStationaryTraining(opts, now, char, hum, root, msVal, jpVal, fsVal)
  opts = opts or {}
  local allowBT = opts.allowBT == true
  local btChainTier = opts.btChainTier or 0
  local btAtPinned = opts.btAtPinned == true
  local btHasArea = opts.btHasArea == true
  local allowFS = opts.allowFS == true
  local allowPP = opts.allowPP == true
  local ppHasArea = opts.ppHasArea == true
  local ppAirHover = opts.ppAirHover == true
  local wantMS = opts.forceMS == true or Cfg.trainEnabled.MS or (State.resting and Cfg.restTrainStat == "MS")
  local wantJP = opts.forceJP == true or Cfg.trainEnabled.JP or (State.resting and Cfg.restTrainStat == "JP")
  if wantMS or wantJP then Fn.equipBestWeights(msVal, jpVal, wantMS, wantJP) end
  if wantMS and now >= (State.nextMsAt or 0) then State.lastMsTick = now; State.nextMsAt = now + Fn.nextJitteredDelay(1.55, 0.12); Fn.fireRemote({ "Add_MS_Request" }) end
  if wantJP and now >= (State.nextJfAt or 0) then State.lastJfTick = now; State.nextJfAt = now + Fn.nextJitteredDelay(0.55, 0.12); Fn.fireRemote({ "Add_JF_Request" }) end
  local wantFS = allowFS or (State.resting and Cfg.restTrainStat == "FS")
  local wantPP = allowPP or (State.resting and Cfg.restTrainStat == "PP")
  local holdingBTWeight = allowBT and (btChainTier > 0) and Cfg.autoEquipChain and (Fn.findTool("BTWeight") ~= nil)
  if not holdingBTWeight and (State.chainEquipped or State.activeChainTier > 0 or select(2, Fn.findTool("BTWeight"))) then
   Fn.unequipChain(true)
  end
  local pushUpBT = allowBT and (not holdingBTWeight) and (btAtPinned or not btHasArea)
  if holdingBTWeight then
   Fn.setFlightState(false, now)
   Fn.stopMeditation()
   Fn.equipChainTier(btChainTier, false)
  elseif pushUpBT then
   Fn.setFlightState(false, now)
   Fn.stopMeditation()
   local pu = Fn.equipToolByName("Push Up")
   if pu and now >= (State.nextBtPushAt or 0) then
    State.lastBtPushTick = now
    State.nextBtPushAt = now + Fn.nextJitteredDelay(0.50, 0.12)
    Fn.try("heartbeat", function() pu:Activate() end)
   end
  elseif allowBT and btHasArea and wantPP then
   Fn.setFlightState(false, now)
   local med = Fn.equipToolByName("Meditate")
   if med and med.Parent == char then
    if Fn.isActuallyMeditating(char) then State.meditating = true else Fn.startMeditation() end
   end
  elseif allowBT and btHasArea then
   Fn.setFlightState(false, now)
   Fn.stopMeditation()
  elseif wantPP then
   local readyToMeditate = true
   local canFlyPP = ((not State.resting and not ppHasArea and (opts.allowFlyPP == true or Cfg.selectedArea.PP ~= "PPBasic")) or ppAirHover) and Fn.isFlightUnlocked()
   if canFlyPP then
    if ppAirHover then
     local flying = Fn.ensureNativeFlight(char, hum, root, now)
     readyToMeditate = (flying == true)
     if flying then
      State.flightSteerTarget = nil
      for _, c in ipairs(root:GetChildren()) do
       if c.Name == "FlyBodyVel" and c:IsA("BodyVelocity") then c.Velocity = Vector3.zero end
      end
     end
    else
     if not State.flightHoverY then
      local desiredY = Fn.hasSolidGroundUnder(root.Position, 10) and (root.Position.Y + 8) or root.Position.Y
      local rp = RaycastParams.new()
      rp.FilterType = Enum.RaycastFilterType.Exclude
      rp.FilterDescendantsInstances = { char }
      local ceilHit = Svc.Workspace:Raycast(root.Position, Vector3.new(0, 16, 0), rp)
      if ceilHit then desiredY = math.min(desiredY, ceilHit.Position.Y - 4) end
      State.flightHoverY = desiredY
      State.flightHoverStartedTick = now
     end
     local flying = Fn.ensureNativeFlight(char, hum, root, now)
     readyToMeditate = (flying == true)
     if flying then
      if (now - (State.flightHoverStartedTick or now)) < 1.5 and root.Position.Y < State.flightHoverY - 1 then
       State.flightSteerClimb = false
       State.flightSteerStopDist = 1.5
       State.flightSteerTarget = Vector3.new(root.Position.X, State.flightHoverY, root.Position.Z)
      else
       State.flightSteerTarget = nil
       for _, c in ipairs(root:GetChildren()) do
        if c.Name == "FlyBodyVel" and c:IsA("BodyVelocity") then c.Velocity = Vector3.zero end
       end
      end
     end
    end
   else
    State.flightHoverY = nil
    State.flightHoverStartedTick = 0
    Fn.clearFloatMover(hum, root)
    local senv = Fn.getLocalFlyEnv()
    local orphanMover = (root and (root:FindFirstChild("FlyBodyVel") ~= nil or root:FindFirstChild("FlyBodyGyro") ~= nil)) and (not senv or senv.Flying ~= true)
    if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget or orphanMover then
     Fn.stopNativeFlight(char, hum, root, now)
    end
   end
   if readyToMeditate then
    local med = Fn.equipToolByName("Meditate")
    if med and med.Parent == char then
     if Fn.isActuallyMeditating(char) then State.meditating = true else Fn.startMeditation() end
    end
   end
  else
   if not opts.keepMover and not opts.keepFlight and (State.floatActive or State.nativeTravelActive) then Fn.clearFloatMover(hum, root) end
   Fn.stopMeditation(nil, opts.keepFlight)
  end
  if wantFS and not holdingBTWeight and not pushUpBT and not wantPP then
   if not opts.keepFlight then Fn.setFlightState(false, now) end
   local forceFsW = (Cfg.selectedArea.FS == "FSWeights") or (opts.fsWeightsOnly == true)
   local bestFw = (Cfg.autoEquipFistWeights or forceFsW) and Fn.getBestFistWeightTier(fsVal) or 0
   local ft2 = (bestFw > 0) and Fn.findTool("Fist Training2") or nil
   local ft = opts.fsWeightsOnly and ft2 or (ft2 or Fn.findTool("Fist Training"))
   if bestFw > 0 then
    Fn.equipBestFistWeight(fsVal, forceFsW)
   elseif State.activeFistWeight > 0 then
    Fn.unequipFistWeights()
   end
   if ft then
    if ft.Parent ~= char then
     Fn.try("heartbeat", function() hum:EquipTool(ft) end)
    end
    if now >= (State.nextFsAt or 0) then
     State.lastFsTick = now
     State.nextFsAt = now + Fn.nextJitteredDelay(0.35, 0.12)
     Fn.try("heartbeat", function() ft:Activate() end)
    end
   end
  elseif State.activeFistWeight > 0 then
   Fn.unequipFistWeights()
  end
end
function Fn.heartbeatPeriodic(now)
 if (now - State.lastTrackTick) >= 1.0 then
  State.lastTrackTick = now
  Fn.updateGainTracks(now)
  local activeMQ = Fn.scanActiveMonsterQuests()
  local mqLine = activeMQ
   and ("Monster Quest: %s (%d/%d)"):format(activeMQ.targetName, activeMQ.current, activeMQ.required)
   or "Monster Quest: None"
  if UI.monsterPreviewPara then
   local pTier, pReason = Fn.resolveMonsterTargetTier(Cfg.selectedMonster)
   local pTxt
   if pTier then
    local pInfo = Fn.getMonsterSpawnAttrs(pTier)
    pTxt = ("%s [T%d] (%s)"):format(pInfo.name, pInfo.id, pInfo.area)
   else
    pTxt = "Blocked (" .. tostring(pReason or "?") .. ")"
   end
   Fn.setParagraphIfChanged(UI.monsterPreviewPara, "lastMonsterPreviewText", "Optimal Target", pTxt)
  end
  if UI.espRadarPara then
   local rBody, rHdr = Fn.buildEspRadarSummary()
   Fn.setParagraphIfChanged(UI.espRadarPara, "lastEspRadarText", rHdr, rBody)
  end
  if UI.reopenPill and UI.reopenPill.Parent then
   local wantPill = (UI.rayfield ~= nil) and (not Fn.isGuiVisible()) and (not Fn.isRayfieldPromptVisible())
   if UI.reopenPill.Visible ~= wantPill then UI.reopenPill.Visible = wantPill end
  end
  if UI.dwSummaryPara then
   local dwDefs, _, dwSum = Fn.scanDailyWeeklyDeficits(Cfg.autoDailyQuests, Cfg.autoWeeklyQuests)
   local dBt, dFs, dPp = Fn.getStatValue("BT"), Fn.getStatValue("FS"), Fn.getStatValue("PP")
   local nextPk, nMs, nJp, skippedHard = Fn.pickDailyWeeklyStep(dwDefs, {
    BT = dBt, FS = dFs, PP = dPp, MS = Fn.getStatValue("MS"), JP = Fn.getStatValue("JP"),
   }, false, Cfg.dwSkipHard and 500 or nil)
   local nextDef = (nextPk and dwDefs[nextPk]) or (nMs and dwDefs.MS) or (nJp and dwDefs.JP) or nil
   if not nextDef and dwDefs.MK then
    if Fn.pickFastestKillMonsterTier(dBt, dFs, dPp, Fn.getEffectiveMainQuestNo(), Cfg.monsterAttackMode) then
     nextDef = dwDefs.MK
    else
     skippedHard = (skippedHard or 0) + 1
    end
   end
   local dwTxt = Fn.formatDailyWeeklySummary(dwSum, nextDef, skippedHard)
   local sqCfg = Fn.getSpecialQuestCfg()
   local cpdQ = Fn.getClientData()
   local spLine = Fn.formatSpecialAndGrimSummary(sqCfg and sqCfg.Quests, cpdQ and cpdQ.QuestData, {
    BT = dBt, FS = dFs, PP = dPp, MS = Fn.getStatValue("MS"), JP = Fn.getStatValue("JP"),
   })
   local qBody = dwTxt .. "\n" .. mqLine .. ((spLine ~= "") and ("\n" .. spLine) or "")
   Fn.setParagraphIfChanged(UI.dwSummaryPara, "lastDwSummaryText", "Quest Progress", qBody)
  end
  if UI.overviewPara then
   local modes = {}
   for _, sk in ipairs(Const.STAT_KEYS) do
    if Cfg.trainEnabled[sk] then table.insert(modes, sk) end
   end
   if Cfg.monsterFarmEnabled then table.insert(modes, "Monsters") end
   if Cfg.rangedSphereEnabled then table.insert(modes, "RangedSphere") end
   if Cfg.autoBasicQuests then table.insert(modes, "MainQuest") end
   if Cfg.autoDailyQuests then table.insert(modes, "Daily") end
   if Cfg.autoWeeklyQuests then table.insert(modes, "Weekly") end
   local actLine = (#modes > 0) and table.concat(modes, ", ") or "Idle"
   local tok = Fn.getExtraStat({ "Token", "Tokens" })
   local sh = Fn.getExtraStat({ "Shards", "Shard" })
   local ovBody = ("Active: %s\nTokens: %s · Shards: %s · Players: %d"):format(actLine, Fn.formatNum(tok), Fn.formatNum(sh), #Svc.Players:GetPlayers())
   local nrLine = Fn.getNextRankSummary and Fn.getNextRankSummary() or nil
   if nrLine and nrLine ~= "" then ovBody = ovBody .. "\n" .. nrLine end
   local evInfo = Fn.getActiveEventInfo and Fn.getActiveEventInfo() or nil
   if evInfo and evInfo.active and evInfo.label then ovBody = ovBody .. "\nEvent: " .. evInfo.label end
   if State.dynamicContentNotice and State.dynamicContentNotice ~= "" then ovBody = ovBody .. "\nNew Content: " .. State.dynamicContentNotice end
   Fn.setParagraphIfChanged(UI.overviewPara, "lastOverviewText", "Session Summary", ovBody)
  end
  if Cfg.threatAction and Cfg.threatAction ~= "Off" and not State.hopping and Fn.getEspThreatCounts and Fn.evaluateThreatTrigger then
   local mCnt, lCnt = Fn.getEspThreatCounts()
   local tAct = Fn.evaluateThreatTrigger(Cfg.threatAction, mCnt, lCnt, State.lastThreatAlertTick, State.lastThreatHopTick, now)
   if tAct == "alert" then
    State.lastThreatAlertTick = now
    if Fn.notifyUi then Fn.notifyUi("Threat Alert", ("Detected %d MOD · %d LETHAL player(s) in server."):format(mCnt, lCnt), 5, "alert-triangle") end
   elseif tAct == "hop" then
    State.lastThreatHopTick = now
    if Fn.notifyUi then Fn.notifyUi("Threat Auto-Hop", ("Hopping (%d MOD · %d LETHAL detected)."):format(mCnt, lCnt), 4, "shield-alert") end
    if Fn.startServerHop then Fn.startServerHop(false) end
   end
  end
 end
 if (now - State.lastShardScanTick) >= 5.0 then Fn.refreshLiveShardPacks() end
 if Cfg.lowGfxEnabled and (now - (State.lastLowGfxScanTick or 0)) >= 120.0 then
  State.lastLowGfxScanTick = now
  Fn.applyLowGfx(true)
 end
 if not State.locationsLiveComplete and (now - (State.lastLocationScanTick or 0)) >= 20 then Fn.scanAllLocations() end
 if (now - (State.lastPruneTick or 0)) >= 60 then
  State.lastPruneTick = now
  for id, untilTick in pairs(State.deadServerIds) do
   if untilTick <= now then State.deadServerIds[id] = nil end
  end
  for k, untilTick in pairs(State.claimCooldowns) do
   if untilTick <= now then State.claimCooldowns[k] = nil end
  end
 end
 if Cfg.antiAfkEnabled and now >= (State.nextAntiAfkPulseAt or 0) then Fn.pulseAntiAfk("Periodic") end
 if Cfg.antiAfkEnabled and now >= (State.nextInputPingAt or 0) then Fn.sendInputPing(now) end
 if Cfg.webhookUrl ~= "" and not State.webhookSendBusy and (now - State.lastWebhookTick) >= Cfg.webhookInterval then
  State.lastWebhookTick = now
  task.spawn(function()
   if State.destroyed then return end
   local sentOk, sentMsg = Fn.sendDiscordWebhook(Cfg.webhookUrl, false)
   if sentOk then
    State.lastWebhookTick = os.clock()
   elseif sentMsg == "Warming up" or sentMsg == "Empty skipped" or sentMsg == "Hydrating" then
    State.lastWebhookTick = os.clock() - math.max(0, Cfg.webhookInterval - 30)
   elseif sentMsg ~= "Send in progress" then
    State.lastWebhookTick = os.clock()
   end end)
 end
 if Cfg.remoteCmdEnabled and Cfg.webhookUrl ~= "" and (now - State.lastRemotePollTick) >= 3.5 then
  State.lastRemotePollTick = now
  Fn.pollWebhookRemoteCommands()
 end
 if Cfg.autoClaimEnabled and not State.maintBusy.claim and now >= (State.nextClaimAt or 0) then
  State.lastClaimTick = now
  State.nextClaimAt = now + Fn.nextJitteredDelay(5.0, 0.15)
  State.maintBusy.claim = true
  task.spawn(function()
   Fn.try("claim", Fn.claimEnabledRewards)
   State.maintBusy.claim = false
  end)
 end
 if Cfg.autoCraftShards and not State.maintBusy.craft and now >= (State.nextCraftAt or 0) then
  State.lastCraftTick = now
  State.nextCraftAt = now + Fn.nextJitteredDelay(3.0, 0.15)
  State.maintBusy.craft = true
  task.spawn(function()
   if Cfg.shardTargetItem ~= "" and Fn.checkCraftTargetAchieved() then
    State.maintBusy.craft = false
    return
   end
   Fn.try("craft", Fn.craftSelectedShardPack)
   State.maintBusy.craft = false
  end)
 end
 if Cfg.autoEquipBest and not State.maintBusy.equip and (now - (State.lastEquipBestCheckTick or 0)) >= 2.5 then
  State.lastEquipBestCheckTick = now
  local sig = Fn.getItemsSignature()
  if sig ~= State.lastItemsSig or (now - State.lastEquipBestTick) >= 10.0 then
   State.lastItemsSig = sig
   State.lastEquipBestTick = now
   State.maintBusy.equip = true
   task.spawn(function()
    if not State.destroyed and Cfg.autoEquipBest then Fn.try("equip-best", Fn.equipBestEquipment) end
    State.maintBusy.equip = false
   end)
  end
 end
 if Cfg.autoUpgradeEnabled and not State.maintBusy.upgrade and (now - State.lastUpgradeTick) >= 2.0 then
  State.lastUpgradeTick = now
  State.maintBusy.upgrade = true
  task.spawn(function()
   local okU, reason = Fn.try("upgrade", Fn.tryAutoUpgrade)
   local _, _, progLine = Fn.getUpgradeTargetPreview()
   local newProg = progLine or ""
   if newProg ~= (State.lastUpgradeProgressText or "") then
    State.lastUpgradeProgressText = newProg
    if UI.updateDashboard then UI.updateDashboard() end
   end
   if okU and UI.trainHintPara and reason then
    local hint = ("Priority: %s%s"):format(reason, newProg ~= "" and ("\n" .. newProg) or "")
    Fn.setParagraphIfChanged(UI.trainHintPara, "lastUpgradeHintText", "Upgrade Guidance", hint)
   end
   State.maintBusy.upgrade = false
  end)
 elseif not Cfg.autoUpgradeEnabled and (State.lastUpgradeProgressText or "") ~= "" then
  State.lastUpgradeProgressText = ""
  if UI.updateDashboard then UI.updateDashboard() end
 end
end
function Fn.heartbeatBasicQuests(now, char, hum, root, hpPct)
 State.wasLoopActive = true
 local cpd = Fn.getClientData()
 local qList = Fn.getQuestInfoList()
 local mqNo, allComplete = Fn.resolveMainQuestState(cpd, qList)
 if allComplete then
  Cfg.autoBasicQuests = false
  State.resting = false
  State.retreatReason = nil
  State.retreatLiftY = nil
  if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget then
   Fn.stopNativeFlight(char, hum, root, now)
  end
  Fn.clearZonePad()
  Fn.clearFloatMover(hum, root)
  Fn.unequipToolsIfHolding({ "Push Up", "Fist Training", "Fist Training2" })
  Fn.stopMeditation()
  Fn.stopSoulAttack()
  Fn.unequipChain()
  Fn.unequipWeights()
  Fn.unequipFistWeights()
  Fn.syncAllGuiVisuals()
  Fn.saveConfig()
  Fn.setStatus(("Status: All Main Quests Complete! | HP: %d%%"):format(hpPct))
  return false
 end
 local hpRatio = (hum and hum.MaxHealth > 0) and (hum.Health / hum.MaxHealth) or 1
 local hpDrop1s = Fn.updateHpSamples(now, hpRatio)
 local deficits = Fn.scanMainQuestDeficits()
 local activeMQ = Fn.scanActiveMonsterQuests()
 local btVal = Fn.getStatValue("BT")
 local fsVal = Fn.getStatValue("FS")
 local ppVal = Fn.getStatValue("PP")
 local msVal = Fn.getStatValue("MS")
 local jpVal = Fn.getStatValue("JP")
 local btUnchained = false
 if deficits.BT then
  local _, bPos, _, bChain = Fn.resolveStatZone("BT", "AutoChain")
  btUnchained = (bPos ~= nil) and (bChain == 0)
 end
 local primary, needMS, needJP = Fn.pickMainQuestStep(deficits, { BT = btVal, FS = fsVal, PP = ppVal, MS = msVal, JP = jpVal }, btUnchained)
 State.activeTrainStat = primary or (needMS and "MS" or (needJP and "JP" or nil))
 Fn.syncActiveStatTransition(State.activeTrainStat)
 local needBT = (primary == "BT")
 local needFS = (primary == "FS")
 local needPP = (primary == "PP")
 local recentDangerWarn = (State.lastWarnKind == "danger") and ((now - State.lastWarnTick) <= 3.0)
 if not State.resting then
  if primary == "BT" then
   local isChainedBT = State.chainEquipped or (State.btCurrentPick and (State.btCurrentPick.chain or 0) > 0)
   local lethalBT = isChainedBT and Fn.isBtChainedRetreatLethal(State.zoneArrivalTick, now, hpRatio, hpDrop1s, recentDangerWarn) or ((State.zoneArrivalTick > 0 and (now - State.zoneArrivalTick) < 10.0) or hpDrop1s >= 0.25 or recentDangerWarn)
   if isChainedBT and (hpRatio < 0.45 or (hpDrop1s >= 0.12 and hpRatio < 0.70) or hpDrop1s >= 0.22) then
    Fn.triggerEmergencyRetreat(lethalBT and "Lethal Chained BT" or "Chained BT Drain", "BT", btVal, lethalBT)
   elseif not isChainedBT and (hpRatio < 0.30 or (hpDrop1s >= 0.18 and hpRatio < 0.50) or hpDrop1s >= 0.25) then
    Fn.triggerEmergencyRetreat(lethalBT and "Lethal BT Zone" or "Quest Low HP", "BT", btVal, lethalBT)
   end
  elseif hpRatio < 0.30 or (hpDrop1s >= 0.20 and hpRatio < 0.45) then
   Fn.triggerEmergencyRetreat("Quest Low HP", (primary == "FS") and "FS" or nil, (primary == "FS") and fsVal or nil)
  end
 elseif State.resting and hpRatio >= 0.95 and now >= State.retreatCooldownUntil then
  State.resting = false
  State.retreatReason = nil
  State.retreatLiftY = nil
  State.hpSamples = {}
  if not Cfg.trainEnabled.MS and not Cfg.trainEnabled.JP then Fn.unequipWeights() end
  if not Cfg.trainEnabled.FS then Fn.unequipFistWeights() end
  if not Cfg.trainEnabled.PP then Fn.stopMeditation() end
 end
 local focusMq = (primary and deficits[primary]) or (needMS and deficits.MS) or deficits.JP
 local progTag = focusMq and (" " .. Fn.formatNum(focusMq.current) .. "/" .. Fn.formatNum(focusMq.target)) or ""
 local prefix = (mqNo < 10) and ("Starter->Fly Q" .. mqNo .. "/10" .. progTag) or ("Main Quest " .. mqNo .. progTag)
 if State.resting then
  local hoverSafe = Fn.isFlightUnlocked()
  local arrivedSafe = Fn.stepFloatTowards(hum, root, State.secludedSafePos, 6, nil, hoverSafe)
  if arrivedSafe then
   Fn.runStationaryTraining({ keepFlight = hoverSafe, ppAirHover = hoverSafe, forceMS = needMS, forceJP = needJP }, now, char, hum, root, msVal, jpVal, fsVal)
  end
  Fn.setStatus(("%s: Resting (%d%% -> 95%%)"):format(prefix, hpPct))
  return true
 end
 if Fn.isMainQuestTurnInReady() then
  Fn.tryClaimMainQuestRemote(now)
  if State.mainQuestTurnInActive and Fn.stepMainQuestTurnIn(hum, root, now) then return true end
  Fn.setStatus(("%s: Claiming... | HP: %d%%"):format(prefix, hpPct))
  return true
 end
 local sideTags = {}
 if needMS then table.insert(sideTags, "MS") end
 if needJP then table.insert(sideTags, "JP") end
 local function fmtSide(base)
  return (#sideTags > 0) and (base .. "+" .. table.concat(sideTags, "+")) or base
 end
 if needBT then
  local zoneName, targetPos, _, chainTier, _, zonePart, needsPad = Fn.resolveStatZone("BT", "AutoChain")
  if zoneName ~= State.lastZoneName then State.lastZoneName = zoneName; State.zoneArrivalTick = 0; State.btInZoneTick = 0; State.hpSamples = {}; Fn.unequipChain(true) end
  local parPP = (deficits.PP ~= nil) and (not needMS) and (not needJP) and (targetPos ~= nil) and (chainTier == 0)
  local parFS = (deficits.FS ~= nil) and (not parPP) and (targetPos ~= nil) and (chainTier == 0)
  local actTag = "BT" .. (parPP and "+PP" or (parFS and "+FS" or ""))
  actTag = fmtSide(actTag)
  if not targetPos then
   if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget then Fn.stopNativeFlight(char, hum, root, now) end
   Fn.clearZonePad()
   Fn.clearFloatMover(hum, root)
   Fn.runStationaryTraining({ allowBT = true, btChainTier = chainTier, btHasArea = false, forceMS = needMS, forceJP = needJP }, now, char, hum, root, msVal, jpVal, fsVal)
   Fn.setStatus(("%s: %s (%s) | HP: %d%%"):format(prefix, actTag, zoneName, hpPct))
  else
   local arrived = Fn.stepFloatTowards(hum, root, targetPos, 5, zonePart, needsPad, chainTier > 0)
   if arrived then
    if State.zoneArrivalTick == 0 then State.zoneArrivalTick = now end
    State.btInZoneTick = now
    Fn.runStationaryTraining({ allowBT = true, btChainTier = chainTier, btHasArea = true, allowPP = parPP, allowFS = parFS, forceMS = needMS, forceJP = needJP }, now, char, hum, root, msVal, jpVal, fsVal)
    Fn.setStatus(("%s: %s (%s) | HP: %d%%"):format(prefix, actTag, zoneName, hpPct))
   else
    Fn.setStatus(("%s: %s -> %s | HP: %d%%"):format(prefix, Fn.isFlightUnlocked() and "Flying" or "Floating", zoneName, hpPct))
   end
  end
  return true
 elseif needFS then
  local zoneName, targetPos, _, _, _, zonePart, needsPad = Fn.resolveStatZone("FS", "AutoBest")
  local isFsWeightSky = (targetPos == nil) and (Cfg.autoEquipFistWeights ~= false)
   and (Fn.getBestFistWeightTier(fsVal) > 0) and (Fn.findTool("Fist Training2") ~= nil) and Fn.isFlightUnlocked()
  local actTag = fmtSide("FS")
  if isFsWeightSky then
   if State.chainEquipped or State.activeChainTier > 0 or select(2, Fn.findTool("BTWeight")) then Fn.unequipChain(true) end
   Fn.clearZonePad(); Fn.clearFloatMover(hum, root)
   State.fsWeightFlightActive = true
   local arrived, flyNote = Fn.stepNativeFlightTowards(char, hum, root, Fn.getFsWeightSafePos(), 24, now)
   if arrived then
    Fn.runStationaryTraining({ allowFS = true, keepFlight = true, forceMS = needMS, forceJP = needJP }, now, char, hum, root, msVal, jpVal, fsVal)
    Fn.setStatus(("%s: %s (%s) [Sky] | HP: %d%%"):format(prefix, actTag, zoneName, hpPct))
   else
    Fn.setStatus(("%s: %s -> Safe Sky | HP: %d%%"):format(prefix, flyNote or "Flying", hpPct))
   end
  else
   if targetPos == nil then
    if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget then Fn.stopNativeFlight(char, hum, root, now) end
   elseif State.fsWeightFlightActive then
    Fn.stopNativeFlight(char, hum, root, now)
   end
   local arrived = (targetPos == nil) or Fn.stepFloatTowards(hum, root, targetPos, 5, zonePart, needsPad)
   if arrived then
    Fn.runStationaryTraining({ allowFS = true, forceMS = needMS, forceJP = needJP }, now, char, hum, root, msVal, jpVal, fsVal)
    Fn.setStatus(("%s: %s (%s) | HP: %d%%"):format(prefix, actTag, zoneName, hpPct))
   else
    Fn.setStatus(("%s: %s -> %s | HP: %d%%"):format(prefix, Fn.isFlightUnlocked() and "Flying" or "Floating", zoneName, hpPct))
   end
  end
  return true
 elseif needPP then
  local zoneName, targetPos, _, _, _, zonePart, needsPad = Fn.resolveStatZone("PP", "AutoBest")
  if State.fsWeightFlightActive then Fn.stopNativeFlight(char, hum, root, now) end
  local wantFlyPP = (targetPos == nil) and (zoneName ~= "Basic (Meditate)") and Fn.isFlightUnlocked()
  if not targetPos and not wantFlyPP then Fn.clearZonePad(); Fn.clearFloatMover(hum, root) end
  local arrived = (targetPos == nil) or Fn.stepFloatTowards(hum, root, targetPos, 5, zonePart, needsPad)
  local actTag = fmtSide("PP")
  if arrived then
   Fn.runStationaryTraining({ allowPP = true, ppHasArea = (targetPos ~= nil), ppAirHover = (needsPad == true), allowFlyPP = wantFlyPP, forceMS = needMS, forceJP = needJP }, now, char, hum, root, msVal, jpVal, fsVal)
   Fn.setStatus(("%s: %s (%s) | HP: %d%%"):format(prefix, actTag, zoneName, hpPct))
  else
   Fn.setStatus(("%s: %s -> %s | HP: %d%%"):format(prefix, Fn.isFlightUnlocked() and "Flying" or "Floating", zoneName, hpPct))
  end
  return true
 elseif needMS or needJP then
  if State.fsWeightFlightActive or State.nativeTravelActive or State.flightSteerTarget then Fn.stopNativeFlight(char, hum, root, now) end
  Fn.clearZonePad(); Fn.clearFloatMover(hum, root)
  Fn.runStationaryTraining({ forceMS = needMS, forceJP = needJP }, now, char, hum, root, msVal, jpVal, fsVal)
  Fn.setStatus(("%s: %s | HP: %d%%"):format(prefix, (needMS and needJP) and "MS+JP" or (needMS and "MS" or "JP"), hpPct))
  return true
 elseif activeMQ then
  local safe = Fn.isMonsterTierSafe(activeMQ.tierId, Cfg.monsterAttackMode)
  local info = Fn.getMonsterSpawnAttrs(activeMQ.tierId)
  if safe then
   local mqSphereMap = { [7] = { "T7", 1e21 }, [8] = { "T8", 1e21 }, [9] = { "T9", 7e21 }, [10] = { "T10", 2e26 } }
   local mqSp = mqSphereMap[activeMQ.tierId]
   local useRanged = mqSp ~= nil and fsVal >= mqSp[2]
    and (mqNo >= Fn.getSkillMeta("SpherePunch").questNo) and Fn.isFlightUnlocked()
   if useRanged then
    local prevTgt = Cfg.rangedSphereTarget
    Cfg.rangedSphereTarget = mqSp[1]
    Fn.stepRangedSphereFarm(now, char, hum, root, fsVal, msVal, jpVal, hpPct)
    Cfg.rangedSphereTarget = prevTgt
    return true
   end
   if State.fsWeightFlightActive then Fn.stopNativeFlight(char, hum, root, now) end
   local wantMqFsW = (Cfg.autoEquipFistWeights ~= false) and (Fn.getBestFistWeightTier(fsVal) > 0) and (Fn.findTool("Fist Training2") ~= nil)
   local mModel, mRoot, _, campInfo = Fn.findAliveMonsterAtCamp(activeMQ.tierId, root.Position)
   if mModel and mRoot then
    local approachDir = root.Position - mRoot.Position
    local horizOffset = Vector3.new(approachDir.X, 0, approachDir.Z)
    local standoff = (horizOffset.Magnitude > 0.1) and (horizOffset.Unit * 14) or Vector3.new(14, 0, 0)
    local strikePos = Fn.snapToGround(mRoot.Position + standoff)
    local arrived = Fn.stepGroundMoveTowards(hum, root, strikePos, 10, wantMqFsW)
    if wantMqFsW and not State.floatActive and not State.nativeTravelActive and not State.flightSteerTarget then
     Fn.runStationaryTraining({ allowFS = true, fsWeightsOnly = true, allowPP = false, keepMover = true }, now, char, hum, root, msVal, jpVal, fsVal)
    end
    local combatDist = (root.Position - mRoot.Position).Magnitude
    if arrived or combatDist <= 34 then
     if (now - State.lastAtkTick) >= 0.28 then
      State.lastAtkTick = now
      State.lastMonsterAtkUsed = Fn.executeMonsterAttack(Cfg.monsterAttackMode, mRoot, activeMQ.tierId)
     end
     Fn.setStatus(("%s: %s [%d/%d] | HP: %d%%"):format(prefix, campInfo.name, activeMQ.current, activeMQ.required, hpPct))
    else
     Fn.setStatus(("%s: Moving -> %s | HP: %d%%"):format(prefix, campInfo.name, hpPct))
    end
   elseif campInfo.pos then
    Fn.stopSoulAttack()
    Fn.stepGroundMoveTowards(hum, root, Fn.snapToGround(campInfo.pos), 22, wantMqFsW)
    Fn.setStatus(("%s: Waiting %s [%d/%d] | HP: %d%%"):format(prefix, campInfo.name, activeMQ.current, activeMQ.required, hpPct))
   end
  else
   if State.fsWeightFlightActive then Fn.stopNativeFlight(char, hum, root, now) end
   Fn.stopSoulAttack()
   if btVal < info.btReq then
    local zoneName, targetPos, _, chainTier, _, zonePart, needsPad = Fn.resolveStatZone("BT", "AutoChain")
    local arrived = (not targetPos) or Fn.stepFloatTowards(hum, root, targetPos, 5, zonePart, needsPad, chainTier > 0)
    if arrived then Fn.runStationaryTraining({ allowBT = true, btChainTier = chainTier, btHasArea = (targetPos ~= nil) }, now, char, hum, root, msVal, jpVal, fsVal) end
    Fn.setStatus(("%s: Prep BT (%s) for %s | HP: %d%%"):format(prefix, zoneName, info.name, hpPct))
   else
    local prepPP = (mqNo >= Fn.getSkillMeta("SoulAttack").questNo) and ((ppVal / math.max(info.ppReq, 1)) >= (fsVal / math.max(info.fsReq, 1)))
    local prepStat = prepPP and "PP" or "FS"
    local zoneName, targetPos, _, _, _, zonePart, needsPad = Fn.resolveStatZone(prepStat, "AutoBest")
    local arrived = (not targetPos) or Fn.stepFloatTowards(hum, root, targetPos, 5, zonePart, needsPad)
    if arrived then Fn.runStationaryTraining({ allowFS = (prepStat == "FS"), allowPP = (prepStat == "PP"), ppHasArea = (prepStat == "PP") and (targetPos ~= nil), ppAirHover = (prepStat == "PP") and (needsPad == true) }, now, char, hum, root, msVal, jpVal, fsVal) end
    Fn.setStatus(("%s: Prep %s (%s) for %s | HP: %d%%"):format(prefix, prepStat, zoneName, info.name, hpPct))
   end
  end
  return true
 end
 Fn.clearZonePad()
 Fn.clearFloatMover(hum, root)
 if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget then
  Fn.stopNativeFlight(char, hum, root, now)
 else
  Fn.setFlightState(false, now)
 end
 Fn.unequipChain()
 Fn.unequipWeights()
 Fn.unequipFistWeights()
 Fn.unequipToolsIfHolding({ "Push Up", "Fist Training", "Fist Training2" })
 Fn.stopMeditation()
 Fn.setStatus(("%s: Ready | HP: %d%%"):format(prefix, hpPct))
 return true
end
function Fn.heartbeatDailyWeeklyQuests(now, char, hum, root, hpPct, hpRatio, hpDrop1s)
 local deficits, claimable = Fn.scanDailyWeeklyDeficits(Cfg.autoDailyQuests, Cfg.autoWeeklyQuests)
 if #claimable > 0 then
  local sg = Fn.getScreenGui()
  for _, item in ipairs(claimable) do
   local cKey = item.code .. ":" .. tostring(item.qKey)
   if now >= (State.claimCooldowns[cKey] or 0) then
    if Fn.fireRemote({ item.code, item.qKey, "Claim" }) then
     State.claimCooldowns[cKey] = now + 6.0
     Fn.try("quests", function()
      local qf = sg and sg:FindFirstChild(item.frame)
      local mf = qf and item.layoutIndex and qf:FindFirstChild("MaxFrame" .. tostring(item.layoutIndex))
      local cb = mf and mf:FindFirstChild("ClaimBtn")
      if cb and cb:IsA("TextButton") then
       cb.Text = "Done"
       cb.BackgroundColor3 = Color3.fromRGB(255, 252, 144)
      end end)
    end
   end
  end
 end
 local btVal = Fn.getStatValue("BT")
 local fsVal = Fn.getStatValue("FS")
 local ppVal = Fn.getStatValue("PP")
 local msVal = Fn.getStatValue("MS")
 local jpVal = Fn.getStatValue("JP")
 local btUnchained = false
 if deficits.BT then
  local _, bPos, _, bChain = Fn.resolveStatZone("BT", "AutoChain")
  btUnchained = (bPos ~= nil) and (bChain == 0)
 end
 local primary, needMS, needJP = Fn.pickDailyWeeklyStep(deficits, { BT = btVal, FS = fsVal, PP = ppVal, MS = msVal, JP = jpVal }, btUnchained, Cfg.dwSkipHard and 500 or nil)
 State.activeTrainStat = primary or (needMS and "MS" or (needJP and "JP" or nil))
 Fn.syncActiveStatTransition(State.activeTrainStat)
 if not primary and not needMS and not needJP then
  if deficits.MK then
   local mkTier = Fn.pickFastestKillMonsterTier(btVal, fsVal, ppVal, Fn.getEffectiveMainQuestNo(), Cfg.monsterAttackMode)
   if mkTier then
    State.wasLoopActive = true
    local mkDef = deficits.MK
    local mkPrefix = ("%s %s (%d/%d)"):format(mkDef.scope, mkDef.qKey, math.floor(mkDef.current), math.floor(mkDef.target))
    local recentDangerWarn = (State.lastWarnKind == "danger") and ((now - State.lastWarnTick) <= 3.0)
    if not State.resting and (hpRatio < 0.30 or (hpDrop1s >= 0.20 and hpRatio < 0.45) or recentDangerWarn) then
     Fn.triggerEmergencyRetreat("DW Monster Low HP", nil, nil)
    elseif State.resting and hpRatio >= 0.95 and now >= State.retreatCooldownUntil then
     State.resting = false
     State.retreatReason = nil
     State.retreatLiftY = nil
    end
    if State.resting then
     local hoverSafe = Fn.isFlightUnlocked()
     Fn.stepFloatTowards(hum, root, State.secludedSafePos, 6, nil, hoverSafe)
     Fn.setStatus(("%s: Resting (%d%% -> 95%%)"):format(mkPrefix, hpPct))
     return true
    end
    Fn.unequipChain()
    Fn.unequipWeights()
    Fn.unequipFistWeights()
    Fn.stopMeditation(nil, Fn.isFlightUnlocked())
    Fn.unequipToolsIfHolding({ "Push Up", "Fist Training", "Fist Training2" })
    local _, mRoot, _, campInfo = Fn.findAliveMonsterAtCamp(mkTier, root.Position)
    if mRoot and mRoot.Parent then
     local arrived = Fn.stepFloatTowards(hum, root, mRoot.Position + Vector3.new(0, 6, 0), 14, nil, true)
     local atkTag = Fn.executeMonsterAttack(Cfg.monsterAttackMode, mRoot, mkTier)
     Fn.setStatus(("%s: %s %s (%s) | HP: %d%%"):format(mkPrefix, arrived and "Attacking" or "Moving ->", campInfo.name, atkTag, hpPct))
    elseif campInfo and campInfo.pos then
     Fn.stopSoulAttack()
     local arrived = Fn.stepFloatTowards(hum, root, campInfo.pos + Vector3.new(0, 6, 0), 12, nil, true)
     Fn.setStatus(("%s: %s %s Camp | HP: %d%%"):format(mkPrefix, arrived and "Waiting" or "Moving ->", campInfo.name, hpPct))
    end
    return true
   end
  end
  if #claimable > 0 then
   State.wasLoopActive = true
   Fn.setStatus(("Status: Daily/Weekly: Claiming %d reward(s)... | HP: %d%%"):format(#claimable, hpPct))
   return true
  end
  if State.chainEquipped and not Cfg.trainEnabled.BT then Fn.unequipChain() end
  if State.activeFistWeight > 0 and not Cfg.trainEnabled.FS and not Cfg.rangedSphereEnabled then Fn.unequipFistWeights() end
  if State.weightsEquipped and not Cfg.trainEnabled.MS and not Cfg.trainEnabled.JP and not Cfg.rangedSphereEnabled then Fn.unequipWeights() end
  return false
 end
 State.wasLoopActive = true
 local focusDef = (primary and deficits[primary]) or (needMS and deficits.MS) or deficits.JP
 local prefix = focusDef and ("%s %s (%s/%s)"):format(focusDef.scope, focusDef.qKey, Fn.formatNum(focusDef.current), Fn.formatNum(focusDef.target)) or "Daily/Weekly"
 local recentDangerWarn = (State.lastWarnKind == "danger") and ((now - State.lastWarnTick) <= 3.0)
 if not State.resting then
  if primary == "BT" then
   local isChainedBT = State.chainEquipped or (State.btCurrentPick and (State.btCurrentPick.chain or 0) > 0)
   local lethalBT = isChainedBT and Fn.isBtChainedRetreatLethal(State.zoneArrivalTick, now, hpRatio, hpDrop1s, recentDangerWarn) or ((State.zoneArrivalTick > 0 and (now - State.zoneArrivalTick) < 10.0) or hpDrop1s >= 0.25 or recentDangerWarn)
   if isChainedBT and (hpRatio < 0.45 or (hpDrop1s >= 0.12 and hpRatio < 0.70) or hpDrop1s >= 0.22) then
    Fn.triggerEmergencyRetreat(lethalBT and "Lethal Chained BT" or "Chained BT Drain", "BT", btVal, lethalBT)
   elseif not isChainedBT and (hpRatio < 0.30 or (hpDrop1s >= 0.18 and hpRatio < 0.50) or hpDrop1s >= 0.25) then
    Fn.triggerEmergencyRetreat(lethalBT and "Lethal BT Zone" or "Quest Low HP", "BT", btVal, lethalBT)
   end
  elseif hpRatio < 0.30 or (hpDrop1s >= 0.20 and hpRatio < 0.45) then
   Fn.triggerEmergencyRetreat("Quest Low HP", (primary == "FS") and "FS" or nil, (primary == "FS") and fsVal or nil)
  end
 elseif State.resting and hpRatio >= 0.95 and now >= State.retreatCooldownUntil then
  State.resting = false
  State.retreatReason = nil
  State.retreatLiftY = nil
  State.hpSamples = {}
  if not needMS and not needJP and not Cfg.trainEnabled.MS and not Cfg.trainEnabled.JP then Fn.unequipWeights() end
  if primary ~= "FS" and not Cfg.trainEnabled.FS then Fn.unequipFistWeights() end
  if primary ~= "PP" and not Cfg.trainEnabled.PP then Fn.stopMeditation() end
 end
 if State.resting then
  local hoverSafe = Fn.isFlightUnlocked()
  local arrivedSafe = Fn.stepFloatTowards(hum, root, State.secludedSafePos, 6, nil, hoverSafe)
  if arrivedSafe then
   Fn.runStationaryTraining({ keepFlight = hoverSafe, ppAirHover = hoverSafe, forceMS = needMS, forceJP = needJP }, now, char, hum, root, msVal, jpVal, fsVal)
  end
  Fn.setStatus(("%s: Resting (%d%% -> 95%%)"):format(prefix, hpPct))
  return true
 end
 local sideTags = {}
 if needMS then table.insert(sideTags, "MS") end
 if needJP then table.insert(sideTags, "JP") end
 local function fmtSide(base)
  return (#sideTags > 0) and (base .. "+" .. table.concat(sideTags, "+")) or base
 end
 if primary == "BT" then
  local zoneName, targetPos, _, chainTier, _, zonePart, needsPad = Fn.resolveStatZone("BT", "AutoChain")
  if zoneName ~= State.lastZoneName then State.lastZoneName = zoneName; State.zoneArrivalTick = 0; State.btInZoneTick = 0; State.hpSamples = {}; Fn.unequipChain(true) end
  local parPP = (deficits.PP ~= nil) and (not needMS) and (not needJP) and (targetPos ~= nil) and (chainTier == 0)
  local parFS = (deficits.FS ~= nil) and (not parPP) and (targetPos ~= nil) and (chainTier == 0)
  local actTag = fmtSide("BT" .. (parPP and "+PP" or (parFS and "+FS" or "")))
  if not targetPos then
   if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget then Fn.stopNativeFlight(char, hum, root, now) end
   Fn.clearZonePad()
   Fn.clearFloatMover(hum, root)
   Fn.runStationaryTraining({ allowBT = true, btChainTier = chainTier, btHasArea = false, forceMS = needMS, forceJP = needJP }, now, char, hum, root, msVal, jpVal, fsVal)
   Fn.setStatus(("%s: %s (%s) | HP: %d%%"):format(prefix, actTag, zoneName, hpPct))
  else
   local arrived = Fn.stepFloatTowards(hum, root, targetPos, 5, zonePart, needsPad, chainTier > 0)
   if arrived then
    if State.zoneArrivalTick == 0 then State.zoneArrivalTick = now end
    State.btInZoneTick = now
    Fn.runStationaryTraining({ allowBT = true, btChainTier = chainTier, btHasArea = true, allowPP = parPP, allowFS = parFS, forceMS = needMS, forceJP = needJP }, now, char, hum, root, msVal, jpVal, fsVal)
    Fn.setStatus(("%s: %s (%s) | HP: %d%%"):format(prefix, actTag, zoneName, hpPct))
   else
    Fn.setStatus(("%s: %s -> %s | HP: %d%%"):format(prefix, Fn.isFlightUnlocked() and "Flying" or "Floating", zoneName, hpPct))
   end
  end
  return true
 elseif primary == "FS" then
  local zoneName, targetPos, _, _, _, zonePart, needsPad = Fn.resolveStatZone("FS", "AutoBest")
  local isFsWeightSky = (targetPos == nil) and (Cfg.autoEquipFistWeights ~= false)
   and (Fn.getBestFistWeightTier(fsVal) > 0) and (Fn.findTool("Fist Training2") ~= nil) and Fn.isFlightUnlocked()
  local actTag = fmtSide("FS")
  if isFsWeightSky then
   if State.chainEquipped or State.activeChainTier > 0 or select(2, Fn.findTool("BTWeight")) then Fn.unequipChain(true) end
   Fn.clearZonePad(); Fn.clearFloatMover(hum, root)
   State.fsWeightFlightActive = true
   local arrived, flyNote = Fn.stepNativeFlightTowards(char, hum, root, Fn.getFsWeightSafePos(), 24, now)
   if arrived then
    Fn.runStationaryTraining({ allowFS = true, keepFlight = true, forceMS = needMS, forceJP = needJP }, now, char, hum, root, msVal, jpVal, fsVal)
    Fn.setStatus(("%s: %s [Safe Sky] | HP: %d%%"):format(prefix, actTag, hpPct))
   else
    Fn.setStatus(("%s: %s -> Safe Sky | HP: %d%%"):format(prefix, flyNote or "Flying", hpPct))
   end
  else
   if targetPos == nil then
    if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget then Fn.stopNativeFlight(char, hum, root, now) end
   elseif State.fsWeightFlightActive then
    Fn.stopNativeFlight(char, hum, root, now)
   end
   local arrived = (targetPos == nil) or Fn.stepFloatTowards(hum, root, targetPos, 5, zonePart, needsPad)
   if arrived then
    Fn.runStationaryTraining({ allowFS = true, forceMS = needMS, forceJP = needJP }, now, char, hum, root, msVal, jpVal, fsVal)
    Fn.setStatus(("%s: %s (%s) | HP: %d%%"):format(prefix, actTag, zoneName, hpPct))
   else
    Fn.setStatus(("%s: %s -> %s | HP: %d%%"):format(prefix, Fn.isFlightUnlocked() and "Flying" or "Floating", zoneName, hpPct))
   end
  end
  return true
 elseif primary == "PP" then
  local zoneName, targetPos, _, _, _, zonePart, needsPad = Fn.resolveStatZone("PP", "AutoBest")
  if State.fsWeightFlightActive then Fn.stopNativeFlight(char, hum, root, now) end
  local wantFlyPP = (targetPos == nil) and (zoneName ~= "Basic (Meditate)") and Fn.isFlightUnlocked()
  if not targetPos and not wantFlyPP then Fn.clearZonePad(); Fn.clearFloatMover(hum, root) end
  local arrived = (targetPos == nil) or Fn.stepFloatTowards(hum, root, targetPos, 5, zonePart, needsPad)
  local actTag = fmtSide("PP")
  if arrived then
   Fn.runStationaryTraining({ allowPP = true, ppHasArea = (targetPos ~= nil), ppAirHover = (needsPad == true), allowFlyPP = wantFlyPP, forceMS = needMS, forceJP = needJP }, now, char, hum, root, msVal, jpVal, fsVal)
   Fn.setStatus(("%s: %s (%s) | HP: %d%%"):format(prefix, actTag, zoneName, hpPct))
  else
   Fn.setStatus(("%s: %s -> %s | HP: %d%%"):format(prefix, Fn.isFlightUnlocked() and "Flying" or "Floating", zoneName, hpPct))
  end
  return true
 end
 if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget then Fn.stopNativeFlight(char, hum, root, now) end
 Fn.clearZonePad(); Fn.clearFloatMover(hum, root)
 Fn.runStationaryTraining({ forceMS = needMS, forceJP = needJP }, now, char, hum, root, msVal, jpVal, fsVal)
 Fn.setStatus(("%s: %s | HP: %d%%"):format(prefix, (needMS and needJP) and "MS+JP" or (needMS and "MS" or "JP"), hpPct))
 return true
end
local function heartbeatBody()
 Fn.ensureWarnHook()
 Fn.ensurePromptHook()
 local now = os.clock()
 Fn.heartbeatPeriodic(now)
 Fn.updateAutofarmInvisibility(now)
 local btVal = Fn.getStatValue("BT")
 local fsVal = Fn.getStatValue("FS")
 local ppVal = Fn.getStatValue("PP")
 local msVal = Fn.getStatValue("MS")
 local jpVal = Fn.getStatValue("JP")
 local statsTxt = ("BT %s  FS %s  PP %s  MS %s  JP %s"):format(
   Fn.formatNum(btVal), Fn.formatNum(fsVal), Fn.formatNum(ppVal), Fn.formatNum(msVal), Fn.formatNum(jpVal) )
 local guardTxt = Fn.getGuardianStatusText() or ""
 if statsTxt ~= State.lastStatsText or guardTxt ~= State.lastGuardianText then
  if guardTxt ~= State.lastGuardianText then
   if State.lastGuardianAlertText ~= nil and guardTxt ~= State.lastGuardianAlertText then
    local gMsg = (guardTxt ~= "") and guardTxt or "No active Guardian"
    if Fn.notifyUi then Fn.notifyUi("Guardian Changed", gMsg, 4, "shield") end
    if Cfg.guardianAlerts == true and type(Cfg.webhookUrl) == "string" and Cfg.webhookUrl ~= "" and Fn.sendDiscordReply then
     Fn.sendDiscordReply("SPTS Guardian Update", gMsg, 3447003)
    end
   end
   State.lastGuardianAlertText = guardTxt
  end
  State.lastStatsText = statsTxt
  State.lastGuardianText = guardTxt
  if UI.updateDashboard then UI.updateDashboard() end
 end
 local curPack = Fn.getShardPackByKey(Cfg.shardPackTier)
 local curBatch = Fn.getShardBatchByKey(Cfg.shardBatchKey)
 local curShards = Fn.getExtraStat({ "Shards", "Shard" })
 if UI.shardPara then
  local oddsLine = Fn.getSelectedPackOddsSummary()
  local shardTxt = ("Shards: %s (+%s | %s/hr)\n%s (%s = %s Shards)"):format(
    Fn.formatNum(curShards),
    Fn.formatNum(State.shardTrack.gained),
    Fn.formatNum(State.shardTrack.ratePerHr),
    curPack.name,
    curBatch.label,
    Fn.formatNum(curPack.cost * curBatch.mult) ) .. ((oddsLine ~= "") and ("\n" .. oddsLine) or "")
  if shardTxt ~= State.lastShardInfoText then
   State.lastShardInfoText = shardTxt
   Fn.try("ui", function() UI.shardPara:Set({ Title = "Shards & Pack Odds", Content = shardTxt }) end)
  end
 end
 local char, hum, root = Fn.getCharParts()
 if Cfg.noclipEnabled and char and (now - (State.lastNoclipScanTick or 0)) >= 0.25 then
  State.lastNoclipScanTick = now
  Fn.setCharNoclip(char, true)
  State.manualNoclipActive = true
 elseif not Cfg.noclipEnabled and State.manualNoclipActive then
  Fn.setCharNoclip(char, false)
  State.manualNoclipActive = false
 end
 if not hum or hum.MaxHealth <= 0 then
  Fn.recordBtDeath(now)
  local wasMeditating = State.meditating
  State.resting = false
  State.meditating = false
  State.soulLockPart = nil
  State.zoneArrivalTick = 0
  State.btInZoneTick = 0
  State.hpSamples = {}
  State.retreatReason = nil
  State.floatActive = false
  State.wasLoopActive = false
  State.groundFloatRecoverUntil = 0
  Fn.releaseGameFlightDrive()
  State.flightSteerTarget = nil
  State.fsWeightFlightActive = false
  State.nativeTravelActive = false
  State.flightSteerNoclip = false
  State.flightHoverStartedTick = 0
  State.retreatLiftY = nil
  State.rangedSphereAtPerch = false
  Fn.clearZonePad()
  Fn.setCharNoclip(nil, false)
  if wasMeditating then Fn.fireRemote({ "Meditation_Request", false }) end
  if State.flightActive then
   Fn.fireRemote({ "Update_Flying_Status", false })
  end
  Fn.clearGlobalActionFlags()
  State.flightActive = false
  State.flightHoverY = nil
  local anyActive = Cfg.trainEnabled.BT or Cfg.trainEnabled.FS or Cfg.trainEnabled.PP
   or Cfg.trainEnabled.MS or Cfg.trainEnabled.JP or Cfg.monsterFarmEnabled or Cfg.rangedSphereEnabled or Cfg.autoBasicQuests
   or Cfg.autoDailyQuests or Cfg.autoWeeklyQuests
  Fn.setStatus(anyActive and "Status: Respawning (will return)..." or "Status: Idle (Dead)")
  return
 end
 local hpRatio = hum.Health / hum.MaxHealth
 local hpPct = math.floor(hpRatio * 100 + 0.5)
 local hpDrop1s = Fn.updateHpSamples(now, hpRatio)
 local recentDangerWarn = (State.lastWarnKind == "danger") and ((now - State.lastWarnTick) <= 3.0)
 local function stepRestAtSafePos(labelPrefix, allowRestTrain, includeReason)
  local hoverSafe = Fn.isFlightUnlocked()
  local arrived = Fn.stepFloatTowards(hum, root, State.secludedSafePos, 6, nil, hoverSafe)
  if arrived and allowRestTrain then Fn.runStationaryTraining({ keepFlight = hoverSafe, ppAirHover = hoverSafe }, now, char, hum, root, msVal, jpVal, fsVal) end
  local extra = (allowRestTrain and Cfg.restTrainStat ~= "None") and (" + " .. Cfg.restTrainStat) or ""
  local reasonTag = (includeReason and State.retreatReason) and (" [" .. State.retreatReason .. "]") or ""
  Fn.setStatus(arrived and ("Status: %s%s (%d%% -> 95%%)%s"):format(labelPrefix, extra, hpPct, reasonTag)
   or ("Status: %s (%d%%)%s"):format(hoverSafe and "Flying to Safe" or "Retreating to Safe", hpPct, reasonTag))
 end
 local anyTrainOrFarm = Cfg.trainEnabled.BT or Cfg.trainEnabled.FS or Cfg.trainEnabled.PP
  or Cfg.trainEnabled.MS or Cfg.trainEnabled.JP or Cfg.monsterFarmEnabled or Cfg.rangedSphereEnabled or Cfg.autoBasicQuests
  or Cfg.autoDailyQuests or Cfg.autoWeeklyQuests
 if root.Position.Y < -50 and anyTrainOrFarm and not State.goToTarget then
  State.wasLoopActive = true
  State.secludedSafePos = State.secludedSafePos or Fn.findSecludedSafePos()
  Fn.stepFloatTowards(hum, root, State.secludedSafePos, 6, nil, Fn.isFlightUnlocked())
  Fn.setStatus(("Status: Void Rescue -> Safe | HP: %d%%"):format(hpPct))
  return
 end
 local jpMsOnly = (Cfg.trainEnabled.MS or Cfg.trainEnabled.JP)
  and not (Cfg.trainEnabled.BT or Cfg.trainEnabled.FS or Cfg.trainEnabled.PP or Cfg.monsterFarmEnabled or Cfg.rangedSphereEnabled)
 if not State.resting and (Cfg.trainEnabled.BT or Cfg.trainEnabled.FS or Cfg.trainEnabled.PP or Cfg.monsterFarmEnabled) and not State.goToTarget then
  local sdStat = Cfg.trainEnabled.BT and "BT" or ((not Cfg.monsterFarmEnabled and Cfg.trainEnabled.FS) and "FS" or nil)
  local sdVal = (sdStat == "BT") and btVal or ((sdStat == "FS") and fsVal or nil)
  if hpDrop1s >= 0.12 and recentDangerWarn then
   Fn.triggerEmergencyRetreat("Warn+HP Drop: " .. State.lastWarnText, sdStat, sdVal, sdStat == "BT")
  elseif hpDrop1s >= 0.30 then
   Fn.triggerEmergencyRetreat("Rapid HP Loss!", sdStat, sdVal, sdStat == "BT")
  end
 elseif not State.resting and jpMsOnly and (hpRatio < 0.35 or hpDrop1s >= 0.30) then
  Fn.triggerEmergencyRetreat("Low HP during MS/JP", nil, nil)
 end
 if State.goToTarget then
  if State.fsWeightFlightActive then Fn.stopNativeFlight(char, hum, root, now) end
  State.wasLoopActive = true
  local arrived = Fn.stepFloatTowards(hum, root, State.goToTarget.pos, 5)
  if arrived then
   Fn.setStatus(("Status: Arrived at %s | HP: %d%%"):format(State.goToTarget.name, hpPct))
   State.goToTarget = nil
   if UI.gotoStartBtn and type(UI.gotoStartBtn.Set) == "function" then
    State.lastGoToBtnText = "Travel to Destination"
    Fn.try("ui", function() UI.gotoStartBtn:Set("Travel to Destination") end)
   end
  else
   Fn.setStatus(("Status: Going to %s | HP: %d%%"):format(State.goToTarget.name, hpPct))
  end
  return
 end
 if State.mainQuestTurnInActive then
  if State.fsWeightFlightActive then Fn.stopNativeFlight(char, hum, root, now) end
  State.wasLoopActive = true
  if Fn.stepMainQuestTurnIn(hum, root, now) then return end
 end
 if (Cfg.autoDailyQuests or Cfg.autoWeeklyQuests) and Fn.heartbeatDailyWeeklyQuests(now, char, hum, root, hpPct, hpRatio, hpDrop1s) then return end
 if Cfg.autoBasicQuests and Fn.heartbeatBasicQuests(now, char, hum, root, hpPct) then return end
 if Cfg.trainEnabled.BT then
  State.activeTrainStat = "BT"
  Fn.syncActiveStatTransition("BT")
  if State.fsWeightFlightActive then Fn.stopNativeFlight(char, hum, root, now) end
  State.wasLoopActive = true
  local isChainedBT = State.chainEquipped or (State.btCurrentPick and (State.btCurrentPick.chain or 0) > 0)
  local lethalBT = isChainedBT and Fn.isBtChainedRetreatLethal(State.zoneArrivalTick, now, hpRatio, hpDrop1s, recentDangerWarn) or ((State.zoneArrivalTick > 0 and (now - State.zoneArrivalTick) < 10.0) or hpDrop1s >= 0.25 or recentDangerWarn)
  if not State.resting then
   if isChainedBT and (hpRatio < 0.45 or (hpDrop1s >= 0.12 and hpRatio < 0.70) or hpDrop1s >= 0.22) then
    Fn.triggerEmergencyRetreat(lethalBT and "Lethal Chained BT" or "Chained BT Drain", "BT", btVal, lethalBT)
   elseif not isChainedBT and (hpRatio < 0.30 or (hpDrop1s >= 0.18 and hpRatio < 0.50) or hpDrop1s >= 0.25) then
    Fn.triggerEmergencyRetreat(lethalBT and "Lethal BT Zone" or "Low HP", "BT", btVal, lethalBT)
   end
  elseif State.resting and hpRatio >= 0.95 and now >= State.retreatCooldownUntil then
   State.resting = false
   State.retreatReason = nil
   State.retreatLiftY = nil
   State.hpSamples = {}
   if not Cfg.trainEnabled.MS and not Cfg.trainEnabled.JP then Fn.unequipWeights() end
   if not Cfg.trainEnabled.FS then Fn.unequipFistWeights() end
   if not Cfg.trainEnabled.PP then Fn.stopMeditation() end
  end
  if State.resting then
   stepRestAtSafePos("Resting", true, true)
   return
  else
   local zoneName, targetPos, _, chainTier, reqErr, zonePart, needsPad = Fn.resolveStatZone("BT")
   if zoneName ~= State.lastZoneName then State.lastZoneName = zoneName; State.zoneArrivalTick = 0; State.btInZoneTick = 0; State.hpSamples = {}; Fn.unequipChain(true) end
   local btPinned = (Cfg.selectedArea.BT == "Pinned")
   local fbTag = State.btFallbackFrom and (" [Fallback: " .. State.btFallbackFrom .. "]") or ""
   if reqErr or not targetPos then
    if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget then Fn.stopNativeFlight(char, hum, root, now) end
    Fn.clearZonePad()
    Fn.clearFloatMover(hum, root)
    Fn.runStationaryTraining({ allowBT = true, btChainTier = chainTier, btAtPinned = btPinned, btHasArea = false, allowPP = Cfg.trainEnabled.PP }, now, char, hum, root, msVal, jpVal, fsVal)
    local modeTxt = reqErr and ("%s blocked (%s)"):format(zoneName, reqErr) or ("Push Up BT" .. (Cfg.trainEnabled.PP and "+PP" or ""))
    Fn.setStatus(("Status: %s%s | HP: %d%%"):format(modeTxt, fbTag, hpPct))
   else
    local arrived = Fn.stepFloatTowards(hum, root, targetPos, 5, zonePart, needsPad, chainTier > 0)
    if arrived then
     if State.zoneArrivalTick == 0 then State.zoneArrivalTick = now end
     State.btInZoneTick = now
     Fn.runStationaryTraining({ allowBT = true, btChainTier = chainTier, btAtPinned = btPinned, btHasArea = true, allowPP = Cfg.trainEnabled.PP, allowFS = Cfg.trainEnabled.FS and (not Cfg.trainEnabled.PP) }, now, char, hum, root, msVal, jpVal, fsVal)
     local simTag = Cfg.trainEnabled.PP and "+PP" or (Cfg.trainEnabled.FS and "+FS" or "")
     Fn.setStatus(("Status: Training BT%s (%s)%s | HP: %d%%"):format(simTag, zoneName, fbTag, hpPct))
    else
     Fn.setStatus(("Status: %s -> %s%s | HP: %d%%"):format(Fn.isFlightUnlocked() and "Flying" or "Floating", zoneName, fbTag, hpPct))
    end
   end
   return
  end
 end
 if Cfg.monsterFarmEnabled then
  Fn.syncActiveStatTransition("Monster")
  State.wasLoopActive = true
  local tierId, skipReason, activeMQ = Fn.resolveMonsterTargetTier(Cfg.selectedMonster)
  if tierId then
   if State.fsWeightFlightActive then Fn.stopNativeFlight(char, hum, root, now) end
   if not State.resting and (hpRatio < 0.30 or (hpDrop1s >= 0.20 and hpRatio < 0.45)) then
    Fn.triggerEmergencyRetreat("Monster Low HP", nil, nil)
   elseif State.resting and hpRatio >= 0.95 and now >= State.retreatCooldownUntil then
    State.resting = false
    State.retreatReason = nil
   end
   if State.resting then
    stepRestAtSafePos("Monster Rest", false, false)
    return
   end
   local wantMonsterFsW = Cfg.trainEnabled.FS and (Cfg.autoEquipFistWeights or Cfg.selectedArea.FS == "FSWeights")
    and (Fn.getBestFistWeightTier(fsVal) > 0) and (Fn.findTool("Fist Training2") ~= nil)
   local wantMonsterSideTrain = wantMonsterFsW or Cfg.trainEnabled.MS or Cfg.trainEnabled.JP
   local sideTags = {}
   if wantMonsterFsW then table.insert(sideTags, "FSW") end
   if Cfg.trainEnabled.MS then table.insert(sideTags, "MS") end
   if Cfg.trainEnabled.JP then table.insert(sideTags, "JP") end
   local sideSuffix = (#sideTags > 0) and (" [+" .. table.concat(sideTags, "+") .. "]") or ""
   local mModel, mRoot, _, campInfo = Fn.findAliveMonsterAtCamp(tierId, root.Position)
   if mModel and mRoot then
    local approachDir = root.Position - mRoot.Position
    local horizOffset = Vector3.new(approachDir.X, 0, approachDir.Z)
    local standoff = (horizOffset.Magnitude > 0.1) and (horizOffset.Unit * 14) or Vector3.new(14, 0, 0)
    local strikePos = Fn.snapToGround(mRoot.Position + standoff)
    local arrived = Fn.stepGroundMoveTowards(hum, root, strikePos, 10, wantMonsterSideTrain)
    if not State.floatActive and not State.nativeTravelActive and not State.flightSteerTarget then
     if wantMonsterSideTrain then
      Fn.runStationaryTraining({ allowFS = wantMonsterFsW, fsWeightsOnly = true, allowPP = false, keepMover = true }, now, char, hum, root, msVal, jpVal, fsVal)
     elseif State.activeFistWeight > 0 then
      Fn.unequipFistWeights()
     end
    end
    local combatDist = (root.Position - mRoot.Position).Magnitude
    local inCombatRange = arrived or (combatDist <= 34)
    if inCombatRange then
     if (now - State.lastAtkTick) >= 0.28 then
      State.lastAtkTick = now
      State.lastMonsterAtkUsed = Fn.executeMonsterAttack(Cfg.monsterAttackMode, mRoot, tierId)
     end
     local qNote = activeMQ and (" [" .. activeMQ.current .. "/" .. activeMQ.required .. "]") or ""
     Fn.setStatus(("Status: Farming %s%s (%s)%s | HP: %d%%"):format(campInfo.name, qNote, State.lastMonsterAtkUsed or Cfg.monsterAttackMode, sideSuffix, hpPct))
    else
     State.lastMonsterAtkUsed = nil
     Fn.setStatus(("Status: Moving -> %s%s | HP: %d%%"):format(campInfo.name, sideSuffix, hpPct))
    end
    return
   elseif campInfo.pos then
    Fn.stopSoulAttack()
    State.lastMonsterAtkUsed = nil
    local arrived = Fn.stepGroundMoveTowards(hum, root, Fn.snapToGround(campInfo.pos), 22, wantMonsterSideTrain)
    if not State.floatActive and not State.nativeTravelActive and not State.flightSteerTarget then
     if wantMonsterSideTrain then
      Fn.runStationaryTraining({ allowFS = wantMonsterFsW, fsWeightsOnly = true, allowPP = false, keepMover = true }, now, char, hum, root, msVal, jpVal, fsVal)
     elseif State.activeFistWeight > 0 then
      Fn.unequipFistWeights()
     end
    end
    Fn.setStatus(arrived and ("Status: Waiting %s respawn%s | HP: %d%%"):format(campInfo.name, sideSuffix, hpPct)
     or ("Status: Moving -> %s Camp%s | HP: %d%%"):format(campInfo.name, sideSuffix, hpPct))
    return
   end
  else
   Fn.stopSoulAttack()
   if not (Cfg.trainEnabled.FS or Cfg.trainEnabled.PP or Cfg.trainEnabled.MS or Cfg.trainEnabled.JP) then
    if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget then Fn.stopNativeFlight(char, hum, root, now) end
    State.resting = false
    State.retreatReason = nil
    State.retreatLiftY = nil
    Fn.clearFloatMover(hum, root)
    Fn.setStatus(("Status: Monster Blocked (%s) | HP: %d%%"):format(skipReason or "Idle", hpPct))
    return
   end
  end
 elseif Cfg.rangedSphereEnabled then
  Fn.syncActiveStatTransition("Sphere")
  State.wasLoopActive = true
  if not State.resting and (hpRatio < 0.30 or (hpDrop1s >= 0.20 and hpRatio < 0.45)) then
   Fn.triggerEmergencyRetreat("Ranged Sphere Low HP", nil, nil)
  elseif State.resting and hpRatio >= 0.95 and now >= State.retreatCooldownUntil then
   State.resting = false
   State.retreatReason = nil
  end
  if State.resting then
   stepRestAtSafePos("Sphere Rest", false, false)
   return
  end
  Fn.stepRangedSphereFarm(now, char, hum, root, fsVal, msVal, jpVal, hpPct)
  return
 else
  Fn.stopSoulAttack()
 end
 local activePosStat = Cfg.trainEnabled.FS and "FS" or (Cfg.trainEnabled.PP and "PP" or nil)
 if activePosStat then State.activeTrainStat = activePosStat; Fn.syncActiveStatTransition(activePosStat) end
 if activePosStat then
  State.wasLoopActive = true
  if not State.resting and (hpRatio < 0.40 or (hpDrop1s >= 0.18 and hpRatio < 0.60) or hpDrop1s >= 0.30) then
   Fn.triggerEmergencyRetreat(activePosStat .. " Low HP", (activePosStat == "FS") and "FS" or nil, fsVal)
  elseif State.resting and hpRatio >= 0.95 and now >= State.retreatCooldownUntil then
   State.resting = false
   State.retreatReason = nil
   State.retreatLiftY = nil
   State.hpSamples = {}
   if not Cfg.trainEnabled.MS and not Cfg.trainEnabled.JP then Fn.unequipWeights() end
   if not Cfg.trainEnabled.FS then Fn.unequipFistWeights() end
   if not Cfg.trainEnabled.PP then Fn.stopMeditation() end
  end
  if State.resting then
   stepRestAtSafePos(activePosStat .. " Rest", true, false)
   return
  end
  local zoneName, targetPos, _, _, reqErr, zonePart, needsPad = Fn.resolveStatZone(activePosStat)
  if reqErr and activePosStat == "FS" and Cfg.trainEnabled.PP then
   activePosStat = "PP"
   zoneName, targetPos, _, _, reqErr, zonePart, needsPad = Fn.resolveStatZone("PP")
  end
  if zoneName ~= State.lastZoneByStat[activePosStat] then
   State.lastZoneByStat[activePosStat] = zoneName
   if activePosStat == "PP" then Fn.stopMeditation() end
  end
  if reqErr then
   if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget then Fn.stopNativeFlight(char, hum, root, now) end
   Fn.clearZonePad()
   Fn.clearFloatMover(hum, root)
   Fn.runStationaryTraining({ allowFS = (activePosStat == "FS"), allowPP = (activePosStat == "PP"), ppHasArea = false }, now, char, hum, root, msVal, jpVal, fsVal)
   Fn.setStatus(("Status: %s blocked (%s)"):format(zoneName, reqErr))
  else
   local isFsWeightSky = (activePosStat == "FS") and (not Cfg.monsterFarmEnabled)
    and (Cfg.selectedArea.FS ~= "Pinned") and (targetPos == nil)
    and (Cfg.autoEquipFistWeights or Cfg.selectedArea.FS == "FSWeights")
    and (Fn.getBestFistWeightTier(fsVal) > 0) and (Fn.findTool("Fist Training2") ~= nil)
    and Fn.isFlightUnlocked()
   if isFsWeightSky then
    if State.chainEquipped or State.activeChainTier > 0 or select(2, Fn.findTool("BTWeight")) then Fn.unequipChain(true) end
    Fn.clearZonePad()
    Fn.clearFloatMover(hum, root)
    State.fsWeightFlightActive = true
    local skyPos = Fn.getFsWeightSafePos()
    local arrived, flyNote = Fn.stepNativeFlightTowards(char, hum, root, skyPos, 24, now)
    if arrived then
     Fn.runStationaryTraining({ allowFS = true, keepFlight = true, allowPP = false, ppHasArea = false }, now, char, hum, root, msVal, jpVal, fsVal)
     Fn.setStatus(("Status: Training FS (%s) [Safe Sky] | HP: %d%%"):format(zoneName, hpPct))
    else
     Fn.setStatus(("Status: %s -> Safe Sky (%s) | HP: %d%%"):format(flyNote or "Flying", zoneName, hpPct))
    end
   else
    if State.fsWeightFlightActive then Fn.stopNativeFlight(char, hum, root, now) end
    if not targetPos then
     Fn.clearZonePad()
     local wantFlyPP = (activePosStat == "PP") and (Cfg.selectedArea.PP ~= "PPBasic") and Fn.isFlightUnlocked()
     if not wantFlyPP then Fn.clearFloatMover(hum, root) end
    end
    local arrived = (targetPos == nil) or Fn.stepFloatTowards(hum, root, targetPos, 5, zonePart, needsPad)
    if arrived then
     Fn.runStationaryTraining({
      allowFS = (activePosStat == "FS"),
      allowPP = (activePosStat == "PP"),
      ppHasArea = (activePosStat == "PP") and (targetPos ~= nil),
      ppAirHover = (activePosStat == "PP") and (needsPad == true),
     }, now, char, hum, root, msVal, jpVal, fsVal)
     local flyNote = (activePosStat == "PP" and ((not targetPos and Cfg.selectedArea.PP ~= "PPBasic") or needsPad == true) and Fn.isFlightUnlocked()) and " [Flying]" or ""
     Fn.setStatus(("Status: Training %s (%s)%s | HP: %d%%"):format(activePosStat, zoneName, flyNote, hpPct))
    else
     Fn.setStatus(("Status: %s -> %s | HP: %d%%"):format(Fn.isFlightUnlocked() and "Flying" or "Floating", zoneName, hpPct))
    end
   end
  end
  return
 end
 if State.resting and jpMsOnly then
  State.wasLoopActive = true
  if hpRatio >= 0.95 and now >= State.retreatCooldownUntil then
   State.resting = false
   State.retreatReason = nil
   if not Cfg.trainEnabled.MS and not Cfg.trainEnabled.JP then Fn.unequipWeights() end
  else
   stepRestAtSafePos("MS/JP Rest", true, false)
   return
  end
 end
 Fn.clearZonePad()
 Fn.clearFloatMover(hum, root)
 if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget then Fn.stopNativeFlight(char, hum, root, now) end
 if Cfg.trainEnabled.MS or Cfg.trainEnabled.JP then
  State.activeTrainStat = Cfg.trainEnabled.MS and "MS" or "JP"
  Fn.syncActiveStatTransition(State.activeTrainStat)
  State.wasLoopActive = true
  Fn.runStationaryTraining({}, now, char, hum, root, msVal, jpVal, fsVal)
  local running = (Cfg.trainEnabled.MS and Cfg.trainEnabled.JP) and "MS+JP" or (Cfg.trainEnabled.MS and "MS" or "JP")
  Fn.setStatus(("Status: Training %s (W:%s) | HP: %d%%"):format(running, State.activeWeightLabel, hpPct))
  return
 end
 Fn.syncActiveStatTransition(nil)
 if State.wasLoopActive or State.resting or State.floatActive or State.flightActive or State.fsWeightFlightActive or State.nativeTravelActive or State.flightSteerTarget ~= nil or State.meditating or State.soulLockPart ~= nil or (root and root:FindFirstChild(Const.BV_NAME) ~= nil) then
  if State.fsWeightFlightActive or State.nativeTravelActive or State.flightActive or State.flightSteerTarget ~= nil then Fn.stopNativeFlight(char, hum, root, now) end
  State.flightSteerTarget = nil
  State.resting = false
  State.retreatReason = nil
  State.retreatLiftY = nil
  Fn.clearFloatMover(hum, root)
  Fn.stopMeditation()
  Fn.stopSoulAttack()
  Fn.unequipChain()
  Fn.unequipWeights()
  Fn.unequipFistWeights()
  Fn.unequipToolsIfHolding({ "Fist Training", "Push Up" })
  State.lastMonsterAtkUsed = nil
  State.groundFloatRecoverUntil = 0
  State.wasLoopActive = false
 end
 Fn.setStatus(("Status: Idle | HP: %d%%"):format(hpPct))
end
-- Section: 21-startup-effects - connection wiring, load notification and startup toast
Conn.hbConn = Svc.RunService.Heartbeat:Connect(function()
 if State.destroyed or not UI.screenGui or not UI.screenGui.Parent then
  Fn.cleanup()
  return
 end
 local ok, err = pcall(heartbeatBody)
 if not ok then Fn.reportError("heartbeat", err) end end)
Conn.flightSteerConn = Svc.RunService.Stepped:Connect(function()
 if State.destroyed then return end
 local char, _, root = Fn.getCharParts()
 if not char or not root then
  if State.flightGameDrive then Fn.releaseGameFlightDrive() end
  return
 end
 if State.flightSteerNoclip or Cfg.noclipEnabled or State.floatActive then
  Fn.setCharNoclip(char, true)
 end
 if not State.flightSteerTarget then
  Fn.releaseGameFlightDrive()
  return
 end
 local delta = State.flightSteerTarget - root.Position
 local dist = delta.Magnitude
 local stopD = State.flightSteerStopDist or 16
 if dist <= stopD then
  for _, c in ipairs(root:GetChildren()) do
   if c.Name == "FlyBodyVel" and c:IsA("BodyVelocity") then c.Velocity = Vector3.zero end
  end
  State.flightSteerTarget = nil
  Fn.releaseGameFlightDrive()
  return
 end
 if State.nativeTravelActive then
  if Fn.driveNativeFlightInput(root) then return end
  Fn.releaseGameFlightDrive()
  return
 end
 Fn.releaseGameFlightDrive()
 local dir = delta.Unit
 local hDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
 if State.flightSteerClimb ~= false and hDist > 45 then
  local rp = RaycastParams.new()
  rp.FilterType = Enum.RaycastFilterType.Exclude
  local ign = { char }
  for _, plr in ipairs(Svc.Players:GetPlayers()) do
   if plr.Character then table.insert(ign, plr.Character) end
  end
  rp.FilterDescendantsInstances = ign
  if Svc.Workspace:Raycast(root.Position, dir * 28, rp) then
   dir = (dir + Vector3.new(0, 1.5, 0)).Unit
  end
 end
 local maxSpd = Fn.getLegitFlySpeed() * (Const.FLIGHT_SPEED_MULT or 4)
 local ramp = (dist > 45) and (dist * 8.0) or (dist * 5.0)
 local spd = math.min(maxSpd, math.max(24, ramp))
 local gyroCf = CFrame.lookAt(root.Position, root.Position + dir)
 for _, c in ipairs(root:GetChildren()) do
  if c.Name == "FlyBodyVel" and c:IsA("BodyVelocity") then
   c.Velocity = dir * spd
  elseif c.Name == "FlyBodyGyro" and c:IsA("BodyGyro") then
   c.CFrame = gyroCf
  end
 end end)
do
 if not State.destroyed and (tonumber(env.SPTS_LoadGen) or 0) == State.loadGen then
 env.SPTS_LastExecJobId = game.JobId
 env.SPTS_DataModel = game
 env.SPTS_LastExecAt = os.clock()
 env.SPTS_QueueReexec = Fn.queueReexec
 if Cfg.keepOnTeleport then
  env.SPTS_KeepTP = true
  Fn.queueReexec()
 else
  env.SPTS_KeepTP = false
 end
 local loadSecs = os.clock() - loadStartTick
 Fn.notifyUi("SPTS Hub Ready", ("Loaded in %.2fs · Press %s to toggle"):format(loadSecs, Cfg.menuKeyName or "RightShift"), 4.5, "zap")
 task.spawn(function()
  local waitStart = os.clock()
  while (os.clock() - waitStart) < 25 and not State.destroyed and not State.tracksHydrated do task.wait(0.25) end
  if State.tracksHydrated and not State.destroyed and Cfg.webhookUrl ~= "" and not State.joinLogSent then
   Fn.try("join-log", Fn.sendJoinLog)
  end end)
 end
end
]===]
local __env = (type(getgenv) == "function" and getgenv()) or _G
if type(__env) ~= "table" then __env = _G end
__env.SPTS_KeepTP = true
local __loader = loadstring or load
if type(__loader) ~= "function" then
    warn("[SPTS] loadstring is unavailable in this executor")
else
    local __fn, __err = __loader(__SPTS_SRC)
    if not __fn then
        warn("[SPTS] Compile error:", __err)
    else
        local __ok, __runErr = pcall(__fn)
        if not __ok then
            warn("[SPTS] Runtime error:", __runErr)
        else
            __env.SPTS_Source = __SPTS_SRC
            if __env.SPTS_KeepTP == nil then __env.SPTS_KeepTP = true end
            if type(writefile) == "function" then
                pcall(writefile, "spts_cache.lua", __SPTS_SRC)
            end
            if type(__env.SPTS_QueueReexec) == "function" then
                pcall(__env.SPTS_QueueReexec)
            end
        end
    end
end
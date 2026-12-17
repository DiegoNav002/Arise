-- ====================================================================
-- ⚡ 7Z HUB v3.1
-- ====================================================================

-- Non-blocking game load check (safe on Delta & mobile)
pcall(function()
    if not game:IsLoaded() then
        local t = 0
        while not game:IsLoaded() and t < 5 do
            t = t + task.wait(0.5)
        end
    end
end)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local VirtualUser = game:GetService("VirtualUser")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    LocalPlayer = Players.LocalPlayer
    task.wait(0.1)
end

local Remotes = ReplicatedStorage:FindFirstChild("Remotes") or ReplicatedStorage:WaitForChild("Remotes", 5)

local function safeRequire(fn)
    local ok, res = pcall(fn)
    if ok and res then return res end
    return nil
end

local RaidsManager = nil
local EnemyManager = nil
local MapManager = nil
local AgentManager = nil
local BattleService = nil
local PlayerManager = nil
local UIManager = nil
local ProtocolManager = nil
local TipsManager = nil
local ConfigManager = nil
local PlayerEntityHelper = nil
local SoundManager = nil
local hookItemDropServices = nil
local hookTipsManager = nil
local hookUIManager = nil

local function ensureManagers()
    if not RaidsManager then RaidsManager = safeRequire(function() return require(ReplicatedStorage.Scripts.Client.Manager.RaidsManager) end) end
    if not EnemyManager then EnemyManager = safeRequire(function() return require(ReplicatedStorage.Scripts.Client.Manager.EnemyManager) end) end
    if not MapManager then MapManager = safeRequire(function() return require(ReplicatedStorage.Scripts.Client.Manager.MapManager) end) end
    if not AgentManager then AgentManager = safeRequire(function() return require(ReplicatedStorage.Scripts.Share.Manager.AgentManager) end) end
    if not BattleService then BattleService = safeRequire(function() return require(ReplicatedStorage.Scripts.Client.Services.BattleService) end) end
    if not PlayerManager then PlayerManager = safeRequire(function() return require(ReplicatedStorage.Scripts.Client.Manager.PlayerManager) end) end
    if not UIManager then UIManager = safeRequire(function() return require(ReplicatedStorage.Scripts.Client.Manager.UIManager) end) end
    if not ProtocolManager then ProtocolManager = safeRequire(function() return require(ReplicatedStorage.Scripts.Share.Manager.ProtocolManager) end) end
    if not TipsManager then TipsManager = safeRequire(function() return require(ReplicatedStorage.Scripts.Client.Manager.TipsManager) end) end
    if not ConfigManager then ConfigManager = safeRequire(function() return require(ReplicatedStorage.Scripts.Share.Manager.ConfigManager) end) end
    if not PlayerEntityHelper then PlayerEntityHelper = safeRequire(function() return require(ReplicatedStorage.Scripts.Share.PlayerEntityHelper) end) end
    if not SoundManager then SoundManager = safeRequire(function() return require(ReplicatedStorage.Scripts.Client.Manager.SoundManager) end) end
    if hookTipsManager then hookTipsManager() end
    if hookUIManager then hookUIManager() end
    if hookItemDropServices then hookItemDropServices() end
    return MapManager ~= nil and RaidsManager ~= nil
end

-- ไม่เรียก ensureManagers() ตรงนี้ เพื่อไม่ให้ require โมดูลเกมก่อนที่เกมจะโหลดเสร็จ (แก้ค้างหน้าโหลด 100%)

-- Forward declarations of GUI elements used across functions
local RaidStatusLabel = nil
local FarmStatusLabel = nil
local InfoText = nil
local TierSelector = nil
local MapSelector = nil
local TypeSelector = nil
local ToggleRaidBtn = nil
local ToggleFarmBtn = nil
local TierModal = nil

local OPT = {
    hideDamageEnabled = false,
    damageHooked = false,
    HideDamageBtn = nil,
    hideSkillEffectsEnabled = false,
    skillEffectsHooked = false,
    HideSkillEffectsBtn = nil,
    secConn = nil,
    isMinimized = false,
    currentTab = 1,
    MinimizeBtn = nil,
    minKeyConn = nil,
    redeemingCodes = false,
    CodesBtn = nil,
    db = {
        featureId = 900001,
        autoLoop = false,
        collecting = false,
        snap = nil,
        lastFetchAt = 0,
        lastCollectedRound = nil,
        retryAfter = 0,
        retryRound = nil,
        retryCount = 0,
        StatusLabel = nil,
        ListLabel = nil,
        ScanBtn = nil,
        CollectBtn = nil,
        AutoBtn = nil,
    },
    ascQueue = {
        allowMapRune = false,
        targets = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
        gained = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
        lastBag = {},
        sessionBaseId = nil,
        itemIdCache = {},
        ConfigBtn = nil,
        ResetBtn = nil,
        ProgressBox = nil,
        RuneSummaryLbl = nil,
        Modal = nil,
        ModalRows = {},
        ModalRuneLbl = nil,
        ModalMapRuneBtn = nil,
    },
    sb = {
        isRunning = false,
        lock1Guid = nil,
        lock1Name = nil,
        lockedNames = {},
        speedIndex = 1,
        speeds = {
            { label = "Fast (0.12s)", delay = 0.12 },
            { label = "Turbo (0.06s)", delay = 0.06 },
            { label = "Safe (0.28s)", delay = 0.28 },
        },
        isAngryReady = false,
        hooksBound = false,
        activeMainGuid = nil,
        ultHoldUntil = 0,
        bsLocked = false,
        origGetTargetInfo = nil,
        Lock1Btn = nil,
        SpeedBtn = nil,
        StatusLabel = nil,
        ToggleBtn = nil,
        EnemyModal = nil,
        ModalTitle = nil,
        ModalRefreshBtn = nil,
        ModalAutoBtn = nil,
        ModalCloseBtn = nil,
        ModalScroll = nil,
    },
}

-- ====================================================================
-- ระบบแจ้งเตือนดาเมจ 1% บนหัวตัวละคร (Boss 1% Indicator)
-- ====================================================================
local BossAlert = {
    enabled = true,
    targetGuid = nil,
    targetName = nil,
    targetMaxHp = nil,
    targetInitialHp = nil,
    reached1Pct = false,
    lastReachedGuid = nil,
    clearAt = 0,
    billboard = nil,
    mainFrame = nil,
    titleLabel = nil,
    pctLabel = nil,
    barFill = nil,
    stroke = nil,
    Button = nil,
}

-- ====================================================================
-- ข้อมูลเรดปกติ (Normal Raids: แมพ 1 Event, แมพ 13 - 22)
-- ====================================================================
local NORMAL_RAID_LIST = {
    { name = "Mapa 1: Evento vampiro",      mapId = 50001, raidMapId = 50403, isEvent = true, eventRaidId = 937102 },
    { name = "Mapa 13: Infierno de lava",          mapId = 50013, raidMapId = 50113, baseId = 930120, validRaidMin = 930121, validRaidMax = 930130 },
    { name = "Mapa 14: Mundo ilusorio",     mapId = 50014, raidMapId = 50114, baseId = 930130, validRaidMin = 930131, validRaidMax = 930140 },
    { name = "Mapa 15: Altar infernal",      mapId = 50015, raidMapId = 50115, baseId = 930140, validRaidMin = 930141, validRaidMax = 930150 },
    { name = "Mapa 16: Trono de sombras",      mapId = 50016, raidMapId = 50116, baseId = 930150, validRaidMin = 930151, validRaidMax = 930160 },
    { name = "Mapa 17: Santo ángel",         mapId = 50017, raidMapId = 50117, baseId = 930160, validRaidMin = 930161, validRaidMax = 930170 },
    { name = "Mapa 18: Trono dorado",      mapId = 50018, raidMapId = 50118, baseId = 930170, validRaidMin = 930171, validRaidMax = 930180 },
    { name = "Mapa 19: Ciudad Dragon Ball",    mapId = 50019, raidMapId = 50119, baseId = 930180, validRaidMin = 930181, validRaidMax = 930190 },
    { name = "Mapa 20: Yermo DB",       mapId = 50020, raidMapId = 50120, baseId = 930190, validRaidMin = 930191, validRaidMax = 930200 },
    { name = "Mapa 21: Ciudad maldita",        mapId = 50021, raidMapId = 50121, baseId = 930200, validRaidMin = 930201, validRaidMax = 930210 },
    { name = "Mapa 22: Estación de metro",     mapId = 50022, raidMapId = 50122, baseId = 930210, validRaidMin = 930211, validRaidMax = 930220 },
}

-- ====================================================================
-- ข้อมูลหอคอยไต่ระดับ (Ascension Tower Raids: ชั้น 1 - 21 แยกอิสระ 100%)
-- ====================================================================
local ASCENSION_BOSS_NAMES = {
    [1] = "Baran",
    [2] = "Baran+1",
    [3] = "Grendal",
    [4] = "Grendal+1",
    [5] = "Señor demonio",
    [6] = "Demon Lord+1",
    [7] = "Monarca gélido",
    [8] = "Frost Monarch+1",
    [9] = "Monarca bestial",
    [10] = "Beast Monarch+1",
    [11] = "Monarca de hierro",
    [12] = "Iron Monarch+1",
    [13] = "Monarca de llamas",
    [14] = "Flame Monarch+1",
    [15] = "Monarca de la peste",
    [16] = "Plague Monarch+1",
    [17] = "Monarca de la luz",
    [18] = "Light Monarch+1",
    [19] = "Dominio",
    [20] = "Dominion+1",
    [21] = "Ashborn+1",
}

local ASCENSION_RAID_LIST = {}
for i = 1, 21 do
    local base = (i == 21) and 937200 or (935000 + i * 100)
    local bossName = ASCENSION_BOSS_NAMES[i] or ("Torre " .. i)
    table.insert(ASCENSION_RAID_LIST, {
        name = string.format("Ascensión %d: %s", i, bossName),
        mapNumber = i,
        mapId = 50000 + i,
        raidMapId = 50302,
        baseId = base,
        validRaidMin = base + 1,
        validRaidMax = base + 10,
        isAscension = true
    })
end

-- โหมด Rejoin / Server Hop เมื่อไม่พบเรดที่ต้องการ
local AUTO_REJOIN_MODES = {
    { name = "Reunión automática: NO (esperar en el servidor)", mode = "OFF" },
    { name = "Reunión automática: Salto público", mode = "HOP" },
}
local autoRejoinIndex = 1
local autoStartOnJoin = false -- รอให้ผู้ใช้กด Start หรือโหลดสถานะเดิม

-- สถานะการทำงาน
local raidTypeIndex = 1       -- 1 = ⚔️ Normal Raid, 2 = 🗼 Ascension Tower, 3 = 💎 Asc + Rune Queue
local selectedNormalIndex = 10 -- เริ่มต้นที่ Normal Map 21: Cursed City
local selectedAscIndex = 21   -- เริ่มต้นที่ Asc 21: Ashborn+1
local farmFilterIndex = 1     -- All Mobs
local ENKY_farmRange = 2000   -- distancia manual de ataque del farmeo
local ATTACK_INTERVAL = 0.20  -- ความเร็วรอบฟันที่เสถียรที่สุด สอดคล้องกับคูลดาวน์เซิร์ฟเวอร์

local FARM_FILTER_MODES = {
    { name = "Objetivo: Todos los monstruos" },
    { name = "Objetivo: Solo jefes" },
    { name = "Objetivo: Solo normales" }
}

local function getCurrentRaidList()
    if raidTypeIndex == 1 then
        return NORMAL_RAID_LIST
    else
        return ASCENSION_RAID_LIST
    end
end

local function getCurrentSelectedMapIndex()
    if raidTypeIndex == 1 then
        return selectedNormalIndex
    else
        return selectedAscIndex
    end
end

local function setCurrentSelectedMapIndex(idx)
    if raidTypeIndex == 1 then
        selectedNormalIndex = idx
    else
        selectedAscIndex = idx
    end
end

local function getCurrentMapConfig()
    local list = getCurrentRaidList()
    local idx = getCurrentSelectedMapIndex()
    return list[idx] or list[1]
end

-- ====================================================================
-- ระดับความยากเรดปกติ (Normal Raid: D ถึง ULT)
-- ====================================================================
local NORMAL_TIER_DEFINITIONS = {
    { name = "[D]",   offset = 1 },
    { name = "[B]",   offset = 2 },
    { name = "[S]",   offset = 3 },
    { name = "[SS]",  offset = 4 },
    { name = "[G]",   offset = 5 },
    { name = "[N]",   offset = 6 },
    { name = "[M+]",  offset = 7 },
    { name = "[M++]", offset = 8 },
    { name = "[XM]",  offset = 9 },
    { name = "[ULT]", offset = 10 },
}

-- ====================================================================
-- ระดับความยากหอคอยไต่ระดับ (Ascension Tower: E ถึง M)
-- ====================================================================
local ASCENSION_TIER_DEFINITIONS = {
    { name = "[E]",  offset = 1 },
    { name = "[D]",  offset = 2 },
    { name = "[C]",  offset = 3 },
    { name = "[B]",  offset = 4 },
    { name = "[A]",  offset = 5 },
    { name = "[S]",  offset = 6 },
    { name = "[SS]", offset = 7 },
    { name = "[G]",  offset = 8 },
    { name = "[N]",  offset = 9 },
    { name = "[M]",  offset = 10 },
}

local selectedNormalTiers = {
    [1] = true,  -- [D]
    [2] = true,  -- [B]
    [3] = true,  -- [S]
    [4] = true,  -- [SS]
    [5] = true,  -- [G]
    [6] = true,  -- [N]
    [7] = true,  -- [M+]
    [8] = true,  -- [M++]
    [9] = true,  -- [XM]
    [10] = true, -- [ULT]
}

local selectedAscTiers = {
    [1] = true,  -- [E]
    [2] = true,  -- [D]
    [3] = true,  -- [C]
    [4] = true,  -- [B]
    [5] = true,  -- [A]
    [6] = true,  -- [S]
    [7] = true,  -- [SS]
    [8] = true,  -- [G]
    [9] = true,  -- [N]
    [10] = true, -- [M]
}


-- ====================================================================
-- ข้อมูลระบบสุ่ม Quirk & Grade อัตโนมัติ (Hero Quirk, Weapon Quirk, Equip Grade & Locking)
-- ====================================================================
local HERO_QUIRK_SLOTS = {
    { slot = 1, drawId = 920001, itemId = 10030, name = "Ranura 1 (Núcleo rojo)", short = "Núcleo rojo" },
    { slot = 2, drawId = 920002, itemId = 10031, name = "Ranura 2 (Núcleo amarillo)", short = "Núcleo amarillo" },
    { slot = 3, drawId = 920003, itemId = 10032, name = "Ranura 3 (Núcleo azul)", short = "Núcleo azul" },
}

local WEAPON_QUIRK_SLOTS = {
    { slot = 1, drawId = 960001, itemId = 10325, name = "Ranura 1 (Piedra 1)", short = "Piedra de arma 1" },
    { slot = 2, drawId = 960002, itemId = 10349, name = "Ranura 2 (Piedra 2)", short = "Piedra de arma 2" },
    { slot = 3, drawId = 960003, itemId = 10350, name = "Ranura 3 (Piedra 3)", short = "Piedra de arma 3" },
}

local EQUIP_GRADE_SLOTS = {
    { slot = 1, drawId = 980001, itemId = 10340, name = "Ranura 1 (Equipo de arma)", short = "Piedra G 1" },
    { slot = 2, drawId = 980002, itemId = 10341, name = "Ranura 2 (Equipo de armadura)", short = "Piedra G 2" },
    { slot = 3, drawId = 980003, itemId = 10342, name = "Ranura 3 (Accesorio)", short = "Piedra G 3" },
}

local QUIRK_SPEED_MODES = {
    { name = "⚡ Velocidad: RÁPIDA (0.15s)", delay = 0.15 },
    { name = "⏱️ Velocidad: NORMAL (0.40s)", delay = 0.40 },
    { name = "🚀 Velocidad: TURBO (0.08s)", delay = 0.08 },
}

local QUIRK_PRESET_MODES = {
    { name = "🎯 Objetivo: 🌟 Solo mítico (Q5+)", minScore = 5 },
    { name = "🎯 Objetivo: ✨ Legendario + mítico (Q4+)", minScore = 4 },
    { name = "🎯 Objetivo: 📝 Rasgos personalizados", minScore = 0 },
}

local GRADE_PRESET_MODES = {
    { name = "🎯 Objetivo: 👑 Primordial+ (G+)", minScore = 8 },
    { name = "🎯 Objetivo: 🌟 Mítico+ (S+)", minScore = 6 },
    { name = "🎯 Objetivo: ⚡ Trascendente (M)", minScore = 10 },
    { name = "🎯 Objetivo: 📝 Grados personalizados", minScore = 0 },
}

local isQuirkRunning = false
local quirkTypeIndex = 1   -- 1 = 👤 Hero Quirk, 2 = ⚔️ Weapon Quirk, 3 = 🛡️ Equip Grade
local quirkSlotIndex = 1   -- 1 = Slot 1, 2 = Slot 2, 3 = Slot 3
local quirkSpeedIndex = 1  -- 1 = Fast (0.15s)
local quirkPresetIndex = 1 -- 1 = Mythic Only / Primordial+
local quirkCustomTargets = {} -- [targetId] = true
local quirkRollCount = 0

local STATIC_QUIRK_POOLS = {
    [920001] = {
        { Id = 99001, QuirksName = "Silver Purse", Score = 1, QuirksDes = "Oro +5%" },
        { Id = 99002, QuirksName = "Raw Strength", Score = 1, QuirksDes = "Ataque +5%" },
        { Id = 99003, QuirksName = "Tiny Luck", Score = 1, QuirksDes = "Suerte de Arise +3%" },
        { Id = 99004, QuirksName = "Precise Strike", Score = 2, QuirksDes = "Ataque +8%" },
        { Id = 99005, QuirksName = "Combo Rhythm", Score = 2, QuirksDes = "Vel. de Ataque +7%" },
        { Id = 99006, QuirksName = "Lucky Charm", Score = 2, QuirksDes = "Suerte de Arise +5%" },
        { Id = 99007, QuirksName = "Gold Sense", Score = 3, QuirksDes = "Oro +12%" },
        { Id = 99008, QuirksName = "Berserker\'s Rage", Score = 3, QuirksDes = "Ataque +12%" },
        { Id = 99009, QuirksName = "Rapid Slash", Score = 3, QuirksDes = "Vel. de Ataque +10%" },
        { Id = 99010, QuirksName = "Godslayer", Score = 4, QuirksDes = "Ataque +25%,Oro +20%" },
        { Id = 99011, QuirksName = "Phantom Rush", Score = 4, QuirksDes = "Velocidad +50%,Ataque +20%" },
        { Id = 99012, QuirksName = "Legend Hunter", Score = 4, QuirksDes = "Drop de Equipo +20%,Suerte de Arise +15%" },
        { Id = 99013, QuirksName = "Midas Touch", Score = 5, QuirksDes = "Oro +50%,Drop de Equipo +20%" },
        { Id = 99014, QuirksName = "Hyper Sprint", Score = 5, QuirksDes = "Ataque +50%,Vel. de Ataque +20%" },
        { Id = 99015, QuirksName = "Time Skipper", Score = 5, QuirksDes = "Velocidad +150%,Ataque +40%" },
        { Id = 99016, QuirksName = "Cosmic Luck", Score = 5, QuirksDes = "Oro +120%,Drop de Equipo +40%,Suerte de Arise +40%" },
        { Id = 99017, QuirksName = "Destiny Rewriter", Score = 5, QuirksDes = "Velocidad +300%,Ataque +60%,Vel. de Ataque +60%" },
        { Id = 99018, QuirksName = "Final Judgment", Score = 5, QuirksDes = "Ataque +150%,Vel. de Ataque +40%,Velocidad +100%" },
        { Id = 99109, QuirksName = "Golden Era", Score = 6, QuirksDes = "Oro +300%,Drop de Equipo +80%,Suerte de Arise +60%" },
        { Id = 99110, QuirksName = "The Chosen Singularity", Score = 6, QuirksDes = "Velocidad +450%,Ataque +120%,Suerte de Arise +80%" },
        { Id = 99111, QuirksName = "Axiom of Value", Score = 6, QuirksDes = "Ataque +300%,Oro +400%,Velocidad +200%" },
    },
    [920002] = {
        { Id = 99019, QuirksName = "Thrifty Novice", Score = 1, QuirksDes = "Coste de Mejora - 5%" },
        { Id = 99020, QuirksName = "Sharp Instinct", Score = 1, QuirksDes = "Prob. Crítica +5%" },
        { Id = 99021, QuirksName = "Mana Surge", Score = 1, QuirksDes = "Daño de Habilidad +4%" },
        { Id = 99022, QuirksName = "Meticulous", Score = 2, QuirksDes = "Coste de Mejora - 8%" },
        { Id = 99023, QuirksName = "Keen Eyes", Score = 2, QuirksDes = "Prob. Crítica +7%" },
        { Id = 99024, QuirksName = "Elemental Affinity", Score = 2, QuirksDes = "Daño de Habilidad +6%" },
        { Id = 99025, QuirksName = "Resource Master", Score = 3, QuirksDes = "Coste de Mejora - 12%" },
        { Id = 99026, QuirksName = "Killer Instinct", Score = 3, QuirksDes = "Prob. Crítica +10%" },
        { Id = 99027, QuirksName = "Arcane Mastery", Score = 3, QuirksDes = "Daño de Habilidad +8%" },
        { Id = 99028, QuirksName = "Combat Optimization", Score = 4, QuirksDes = "Todo el Daño +8%,Drop de Objetos +5%" },
        { Id = 99029, QuirksName = "Efficient Destruction", Score = 4, QuirksDes = "Coste de Mejora - 20%,Daño de Habilidad +20%" },
        { Id = 99030, QuirksName = "Savage Blow", Score = 4, QuirksDes = "Prob. Crítica +15%,Daño Crítico +15%" },
        { Id = 99031, QuirksName = "Resource Conqueror", Score = 5, QuirksDes = "Drop de Objetos +20%,Coste de Mejora - 30%" },
        { Id = 99032, QuirksName = "Elemental Overload", Score = 5, QuirksDes = "Todo el Daño +10%,Daño de Habilidad +50%" },
        { Id = 99033, QuirksName = "Crimson Executioner", Score = 5, QuirksDes = "Prob. Crítica +40%,Daño Crítico +40%" },
        { Id = 99034, QuirksName = "God\'s Gift", Score = 5, QuirksDes = "Todo el Daño +20%,Coste de Mejora - 50%,Drop de Objetos +50%" },
        { Id = 99035, QuirksName = "Apocalypse Carnival", Score = 5, QuirksDes = "Daño de Habilidad +100%,Prob. Crítica +50%,Daño Crítico +50%" },
        { Id = 99036, QuirksName = "Divine Judgment", Score = 5, QuirksDes = "Prob. Crítica +60%,Daño Crítico +60%,Todo el Daño +15%" },
        { Id = 99112, QuirksName = "Celestial Benediction", Score = 6, QuirksDes = "Todo el Daño +40%,Coste de Mejora - 90%,Drop de Objetos +90%" },
        { Id = 99113, QuirksName = "Eclipse Masquerade", Score = 6, QuirksDes = "Daño de Habilidad +200%,Prob. Crítica +80%,Daño Crítico +80%" },
        { Id = 99114, QuirksName = "Sovereign Verdict", Score = 6, QuirksDes = "Prob. Crítica +90%,Daño Crítico +90%,Todo el Daño +35%" },
    },
    [920003] = {
        { Id = 99037, QuirksName = "Awakening Will", Score = 1, QuirksDes = "Todo el Ataque +1%" },
        { Id = 99038, QuirksName = "Omen of Doom", Score = 1, QuirksDes = "Prob. de Golpe Divino +1%" },
        { Id = 99041, QuirksName = "Breath of the End", Score = 2, QuirksDes = "Prob. de Golpe Divino +2%" },
        { Id = 99042, QuirksName = "Sharp Edge", Score = 2, QuirksDes = "Toda Prob. Crítica +2%" },
        { Id = 99043, QuirksName = "Boiling Fury", Score = 3, QuirksDes = "Todo el Ataque +3%" },
        { Id = 99045, QuirksName = "Breaking Power", Score = 3, QuirksDes = "Toda Prob. Crítica +3%" },
        { Id = 99047, QuirksName = "Whisper of Death", Score = 4, QuirksDes = "Prob. de Golpe Divino +5%,Daño de Golpe Divino +5%" },
        { Id = 99048, QuirksName = "Annihilation Boost", Score = 4, QuirksDes = "Toda Prob. Crítica +6%,Todo Daño Crítico +6%" },
        { Id = 99049, QuirksName = "Slayer\'s Instinct", Score = 5, QuirksDes = "Todo el Ataque +12%,Prob. de Golpe Divino +6%" },
        { Id = 99050, QuirksName = "Harbinger of Ruin", Score = 5, QuirksDes = "Prob. de Golpe Divino +10%,Daño de Golpe Divino +10%" },
        { Id = 99052, QuirksName = "Godslayer\'s Fury", Score = 5, QuirksDes = "Todo el Ataque +25%,Prob. de Golpe Divino +8%,Toda Prob. Crítica +8%" },
        { Id = 99053, QuirksName = "Deicide\'s Endgame", Score = 5, QuirksDes = "Prob. de Golpe Divino +20%,Daño de Golpe Divino +20%,Toda Prob. Crítica +10%" },
        { Id = 99054, QuirksName = "Final Arbiter", Score = 5, QuirksDes = "Toda Prob. Crítica +22%,Todo Daño Crítico +22%,Prob. de Golpe Divino +6%" },
        { Id = 99115, QuirksName = "Cosmic Cataclysm", Score = 6, QuirksDes = "Todo el Ataque +70%,Prob. de Golpe Divino +12%,Toda Prob. Crítica +12%" },
        { Id = 99116, QuirksName = "Omega Oblivion", Score = 6, QuirksDes = "Prob. de Golpe Divino +30%,Daño de Golpe Divino +40%,Toda Prob. Crítica +14%" },
        { Id = 99117, QuirksName = "Sovereign Axiom", Score = 6, QuirksDes = "Toda Prob. Crítica +30%,Todo Daño Crítico +30%,Prob. de Golpe Divino +10%" },
    },
    [960001] = {
        { Id = 99055, QuirksName = "Improved Drop Rate", Score = 1, QuirksDes = "Drop de Equipo +3%" },
        { Id = 99056, QuirksName = "Party ATK", Score = 1, QuirksDes = "Todo el Ataque +1%" },
        { Id = 99057, QuirksName = "Divine Proc Chance", Score = 1, QuirksDes = "Prob. de Golpe Divino +1%" },
        { Id = 99058, QuirksName = "Team Crit Rate", Score = 2, QuirksDes = "Toda Prob. Crítica +2%" },
        { Id = 99059, QuirksName = "Group Skill DMG", Score = 2, QuirksDes = "Todo Daño de Habilidad +3%" },
        { Id = 99060, QuirksName = "Serendipity", Score = 2, QuirksDes = "Suerte de Arise +6%" },
        { Id = 99061, QuirksName = "Master Looter", Score = 3, QuirksDes = "Drop de Equipo +7%" },
        { Id = 99062, QuirksName = "Gold Gain", Score = 3, QuirksDes = "Oro +15%" },
        { Id = 99063, QuirksName = "Divine Intervention", Score = 3, QuirksDes = "Prob. de Golpe Divino +3%" },
        { Id = 99064, QuirksName = "Item Drop Rate", Score = 4, QuirksDes = "Drop de Objetos +8%,Suerte de Arise +12%" },
        { Id = 99065, QuirksName = "Critical Resonance", Score = 4, QuirksDes = "Toda Prob. Crítica +5%,Todo Daño Crítico +5%" },
        { Id = 99066, QuirksName = "Prosperous Hunter", Score = 4, QuirksDes = "Drop de Equipo +15%,Oro +20%" },
        { Id = 99067, QuirksName = "Celestial Onslaught", Score = 5, QuirksDes = "Prob. de Golpe Divino +10%,Daño de Golpe Divino +10%" },
        { Id = 99068, QuirksName = "Lucky Scavenger", Score = 5, QuirksDes = "Oro +50%,Suerte de Arise +25%" },
        { Id = 99069, QuirksName = "Titan\'s Wrath", Score = 5, QuirksDes = "Todo el Ataque +10%,Todo Daño de Habilidad +10%" },
        { Id = 99070, QuirksName = "Omnipotent Benefactor", Score = 5, QuirksDes = "Oro +120%,Drop de Equipo +40%,Drop de Objetos +50%" },
        { Id = 99071, QuirksName = "Archangel\'s Judgment", Score = 5, QuirksDes = "Todo Daño de Habilidad +25%,Prob. de Golpe Divino +20%,Daño de Golpe Divino +20%" },
        { Id = 99072, QuirksName = "Avatar of Destruction", Score = 5, QuirksDes = "Todo el Ataque +15%,Todo Daño de Habilidad +15%,Toda Prob. Crítica +15%" },
        { Id = 99118, QuirksName = "Eternal Sovereign", Score = 6, QuirksDes = "Oro +240%,Drop de Equipo +80%,Drop de Objetos +80%" },
        { Id = 99119, QuirksName = "Seraphic Verdict", Score = 6, QuirksDes = "Todo Daño de Habilidad +50%,Prob. de Golpe Divino +40%,Daño de Golpe Divino +40%" },
        { Id = 99120, QuirksName = "Doombringer Ascendant", Score = 6, QuirksDes = "Todo el Ataque +30%,Todo Daño de Habilidad +30%,Toda Prob. Crítica +30%" },
    },
    [960002] = {
        { Id = 99073, QuirksName = "Improved Drop Rate", Score = 1, QuirksDes = "Drop de Equipo +3%" },
        { Id = 99074, QuirksName = "Party ATK", Score = 1, QuirksDes = "Todo el Ataque +1%" },
        { Id = 99075, QuirksName = "Divine Proc Chance", Score = 1, QuirksDes = "Prob. de Golpe Divino +1%" },
        { Id = 99076, QuirksName = "Team Crit Rate", Score = 2, QuirksDes = "Toda Prob. Crítica +2%" },
        { Id = 99077, QuirksName = "Group Skill DMG", Score = 2, QuirksDes = "Todo Daño de Habilidad +3%" },
        { Id = 99078, QuirksName = "Serendipity", Score = 2, QuirksDes = "Suerte de Arise +6%" },
        { Id = 99079, QuirksName = "Master Looter", Score = 3, QuirksDes = "Drop de Equipo +7%" },
        { Id = 99080, QuirksName = "Gold Gain", Score = 3, QuirksDes = "Oro +15%" },
        { Id = 99081, QuirksName = "Divine Intervention", Score = 3, QuirksDes = "Prob. de Golpe Divino +3%" },
        { Id = 99082, QuirksName = "Item Drop Rate", Score = 4, QuirksDes = "Drop de Objetos +8%,Suerte de Arise +12%" },
        { Id = 99083, QuirksName = "Critical Resonance", Score = 4, QuirksDes = "Toda Prob. Crítica +5%,Todo Daño Crítico +5%" },
        { Id = 99084, QuirksName = "Prosperous Hunter", Score = 4, QuirksDes = "Drop de Equipo +15%,Oro +20%" },
        { Id = 99085, QuirksName = "Celestial Onslaught", Score = 5, QuirksDes = "Prob. de Golpe Divino +10%,Daño de Golpe Divino +10%" },
        { Id = 99086, QuirksName = "Lucky Scavenger", Score = 5, QuirksDes = "Oro +50%,Suerte de Arise +25%" },
        { Id = 99087, QuirksName = "Titan\'s Wrath", Score = 5, QuirksDes = "Todo el Ataque +10%,Todo Daño de Habilidad +10%" },
        { Id = 99088, QuirksName = "Omnipotent Benefactor", Score = 5, QuirksDes = "Oro +120%,Drop de Equipo +40%,Drop de Objetos +50%" },
        { Id = 99089, QuirksName = "Archangel\'s Judgment", Score = 5, QuirksDes = "Todo Daño de Habilidad +25%,Prob. de Golpe Divino +20%,Daño de Golpe Divino +20%" },
        { Id = 99090, QuirksName = "Avatar of Destruction", Score = 5, QuirksDes = "Todo el Ataque +15%,Todo Daño de Habilidad +15%,Toda Prob. Crítica +15%" },
        { Id = 99121, QuirksName = "Eternal Sovereign", Score = 6, QuirksDes = "Oro +240%,Drop de Equipo +80%,Drop de Objetos +80%" },
        { Id = 99122, QuirksName = "Seraphic Verdict", Score = 6, QuirksDes = "Todo Daño de Habilidad +50%,Prob. de Golpe Divino +40%,Daño de Golpe Divino +40%" },
        { Id = 99123, QuirksName = "Doombringer Ascendant", Score = 6, QuirksDes = "Todo el Ataque +30%,Todo Daño de Habilidad +30%,Toda Prob. Crítica +30%" },
    },
    [960003] = {
        { Id = 99091, QuirksName = "Improved Drop Rate", Score = 1, QuirksDes = "Drop de Equipo +3%" },
        { Id = 99092, QuirksName = "Party ATK", Score = 1, QuirksDes = "Todo el Ataque +1%" },
        { Id = 99093, QuirksName = "Divine Proc Chance", Score = 1, QuirksDes = "Prob. de Golpe Divino +1%" },
        { Id = 99094, QuirksName = "Team Crit Rate", Score = 2, QuirksDes = "Toda Prob. Crítica +2%" },
        { Id = 99095, QuirksName = "Group Skill DMG", Score = 2, QuirksDes = "Todo Daño de Habilidad +3%" },
        { Id = 99096, QuirksName = "Serendipity", Score = 2, QuirksDes = "Suerte de Arise +6%" },
        { Id = 99097, QuirksName = "Master Looter", Score = 3, QuirksDes = "Drop de Equipo +7%" },
        { Id = 99098, QuirksName = "Gold Gain", Score = 3, QuirksDes = "Oro +15%" },
        { Id = 99099, QuirksName = "Divine Intervention", Score = 3, QuirksDes = "Prob. de Golpe Divino +3%" },
        { Id = 99100, QuirksName = "Item Drop Rate", Score = 4, QuirksDes = "Drop de Objetos +8%,Suerte de Arise +12%" },
        { Id = 99101, QuirksName = "Critical Resonance", Score = 4, QuirksDes = "Toda Prob. Crítica +5%,Todo Daño Crítico +5%" },
        { Id = 99102, QuirksName = "Prosperous Hunter", Score = 4, QuirksDes = "Drop de Equipo +15%,Oro +20%" },
        { Id = 99103, QuirksName = "Celestial Onslaught", Score = 5, QuirksDes = "Prob. de Golpe Divino +10%,Daño de Golpe Divino +10%" },
        { Id = 99104, QuirksName = "Lucky Scavenger", Score = 5, QuirksDes = "Oro +50%,Suerte de Arise +25%" },
        { Id = 99105, QuirksName = "Titan\'s Wrath", Score = 5, QuirksDes = "Todo el Ataque +10%,Todo Daño de Habilidad +10%" },
        { Id = 99106, QuirksName = "Omnipotent Benefactor", Score = 5, QuirksDes = "Oro +120%,Drop de Equipo +40%,Drop de Objetos +50%" },
        { Id = 99107, QuirksName = "Archangel\'s Judgment", Score = 5, QuirksDes = "Todo Daño de Habilidad +25%,Prob. de Golpe Divino +20%,Daño de Golpe Divino +20%" },
        { Id = 99108, QuirksName = "Avatar of Destruction", Score = 5, QuirksDes = "Todo el Ataque +15%,Todo Daño de Habilidad +15%,Toda Prob. Crítica +15%" },
        { Id = 99124, QuirksName = "Eternal Sovereign", Score = 6, QuirksDes = "Oro +240%,Drop de Equipo +80%,Drop de Objetos +80%" },
        { Id = 99125, QuirksName = "Seraphic Verdict", Score = 6, QuirksDes = "Todo Daño de Habilidad +50%,Prob. de Golpe Divino +40%,Daño de Golpe Divino +40%" },
        { Id = 99126, QuirksName = "Doombringer Ascendant", Score = 6, QuirksDes = "Todo el Ataque +30%,Todo Daño de Habilidad +30%,Toda Prob. Crítica +30%" },
    },
}


local STATIC_EQUIP_GRADE_POOLS = {
    [980001] = {
        { Id = 990001, Name = "E", Desc = "Inicial", Score = 1, Scale = 100 },
        { Id = 990002, Name = "D", Desc = "Poco común", Score = 2, Scale = 115 },
        { Id = 990003, Name = "C", Desc = "Raro", Score = 3, Scale = 130 },
        { Id = 990004, Name = "B", Desc = "Épico", Score = 4, Scale = 150 },
        { Id = 990005, Name = "A", Desc = "Legendario", Score = 5, Scale = 200 },
        { Id = 990006, Name = "S", Desc = "Mítico", Score = 6, Scale = 300 },
        { Id = 990007, Name = "SS", Desc = "Celestial", Score = 7, Scale = 600 },
        { Id = 990008, Name = "G", Desc = "Primordial", Score = 8, Scale = 1100 },
        { Id = 990009, Name = "N", Desc = "Etéreo", Score = 9, Scale = 2100 },
        { Id = 990010, Name = "M", Desc = "Trascendente", Score = 10, Scale = 5100 },
    },
    [980002] = {
        { Id = 990011, Name = "E", Desc = "Inicial", Score = 1, Scale = 100 },
        { Id = 990012, Name = "D", Desc = "Poco común", Score = 2, Scale = 115 },
        { Id = 990013, Name = "C", Desc = "Raro", Score = 3, Scale = 130 },
        { Id = 990014, Name = "B", Desc = "Épico", Score = 4, Scale = 150 },
        { Id = 990015, Name = "A", Desc = "Legendario", Score = 5, Scale = 200 },
        { Id = 990016, Name = "S", Desc = "Mítico", Score = 6, Scale = 300 },
        { Id = 990017, Name = "SS", Desc = "Celestial", Score = 7, Scale = 600 },
        { Id = 990018, Name = "G", Desc = "Primordial", Score = 8, Scale = 1100 },
        { Id = 990019, Name = "N", Desc = "Etéreo", Score = 9, Scale = 2100 },
        { Id = 990020, Name = "M", Desc = "Trascendente", Score = 10, Scale = 5100 },
    },
    [980003] = {
        { Id = 990021, Name = "E", Desc = "Inicial", Score = 1, Scale = 100 },
        { Id = 990022, Name = "D", Desc = "Poco común", Score = 2, Scale = 115 },
        { Id = 990023, Name = "C", Desc = "Raro", Score = 3, Scale = 130 },
        { Id = 990024, Name = "B", Desc = "Épico", Score = 4, Scale = 150 },
        { Id = 990025, Name = "A", Desc = "Legendario", Score = 5, Scale = 200 },
        { Id = 990026, Name = "S", Desc = "Mítico", Score = 6, Scale = 300 },
        { Id = 990027, Name = "SS", Desc = "Celestial", Score = 7, Scale = 600 },
        { Id = 990028, Name = "G", Desc = "Primordial", Score = 8, Scale = 1100 },
        { Id = 990029, Name = "N", Desc = "Etéreo", Score = 9, Scale = 2100 },
        { Id = 990030, Name = "M", Desc = "Trascendente", Score = 10, Scale = 5100 },
    },
}

local function getQuirksForDraw(drawId)
    local list = {}
    if drawId >= 980001 and drawId <= 980003 then
        -- Equip Grade Pool
        pcall(function()
            if ConfigManager and ConfigManager.GetConfig then
                local gCfg = ConfigManager.GetConfig("HeroEquipGrade")
                if gCfg and gCfg.GetDatasByField then
                    local datas = gCfg:GetDatasByField("DrawId", drawId)
                    if datas and #datas > 0 then
                        list = datas
                    end
                end
            end
        end)
        if #list == 0 and STATIC_EQUIP_GRADE_POOLS[drawId] then
            list = STATIC_EQUIP_GRADE_POOLS[drawId]
        end
        for _, g in ipairs(list) do
            if not g.QuirksName then g.QuirksName = "Grado " .. (g.Name or "") end
            if not g.QuirksDes then g.QuirksDes = (g.Desc or "") .. string.format(" (x%d%%)", g.Scale or 100) end
            if not g.Score then g.Score = g.Order or 1 end
            g.Quality = g.Score
        end
        return list
    end

    pcall(function()
        if ConfigManager and ConfigManager.GetConfig then
            local qCfg = ConfigManager.GetConfig("QuirksNew")
            if qCfg and qCfg.GetDatasByField then
                local datas = qCfg:GetDatasByField("DrawId", drawId)
                if datas and #datas > 0 then
                    list = datas
                end
            end
        end
    end)
    if #list == 0 and STATIC_QUIRK_POOLS[drawId] then
        list = STATIC_QUIRK_POOLS[drawId]
    end
    return list
end

local function isTargetQuirk(qId, qCfg)
    if not qId then return false end
    local score = 1
    if qCfg then
        score = qCfg.Score or qCfg.Order or qCfg.Quality or 1
    end
    if quirkTypeIndex == 3 then
        -- โหมดสุ่ม Grade อุปกรณ์ (Score 1..10: E=1, D=2, C=3, B=4, A=5, S=6, SS=7, G=8, N=9, M=10)
        if quirkPresetIndex == 1 then
            return score >= 8 -- G, N, M (Primordial ขึ้นไป)
        elseif quirkPresetIndex == 2 then
            return score >= 6 -- S, SS, G, N, M (Mythic ขึ้นไป)
        elseif quirkPresetIndex == 3 then
            return score >= 10 -- M Only (Transcendent ระดับสูงสุด)
        elseif quirkPresetIndex == 4 then
            return quirkCustomTargets[qId] == true
        end
        return score >= 8
    else
        -- โหมดสุ่ม Quirk ตัวละคร & อาวุธ (Score 1..6)
        if quirkPresetIndex == 1 then
            return score >= 5
        elseif quirkPresetIndex == 2 then
            return score >= 4
        elseif quirkPresetIndex == 3 then
            return quirkCustomTargets[qId] == true
        end
        return score >= 5
    end
end

local function getCurrentQuirkEntity()
    ensureManagers()
    local entityGuid = nil
    local entityName = "None"
    local currentQuirkId = nil
    local currentQuirkName = "None"

    if quirkTypeIndex == 1 then
        -- Hero Quirk
        -- 1. ตรวจสอบจาก QuirkNewPanel ที่เปิดอยู่บนจอเกมก่อนเป็นอันดับแรก
        pcall(function()
            if UIManager and UIManager.panelDict then
                local qp = UIManager.panelDict["QuirkNewPanel"]
                if qp and qp.selectHeroGuid and PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.heros and PlayerManager.localPlayerData.heros[qp.selectHeroGuid] then
                    entityGuid = qp.selectHeroGuid
                end
            end
        end)

        -- 2. ถ้าไม่ได้เปิด ให้ค้นหาตัวที่ Equip อยู่
        if not entityGuid and PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.heros then
            for guid, h in pairs(PlayerManager.localPlayerData.heros) do
                if h.isEquip == true or h.isFight == true or h.isMain == true then
                    entityGuid = guid
                    break
                end
            end
            -- 3. ถ้าไม่มีตัว Equip ให้หยิบตัวแรกในกระเป๋า
            if not entityGuid then
                for guid, _ in pairs(PlayerManager.localPlayerData.heros) do
                    entityGuid = guid
                    break
                end
            end
        end

        if entityGuid and PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.heros then
            local h = PlayerManager.localPlayerData.heros[entityGuid]
            if h then
                local hId = h.id or h.heroId or h.ConfigId
                local cfg = nil
                pcall(function()
                    if ConfigManager and ConfigManager.GetConfig then
                        cfg = ConfigManager.GetConfig("HeroConfig"):GetDataById(hId)
                    end
                end)
                entityName = (cfg and cfg.RoleName) or (h.name or ("Héroe " .. tostring(hId)))
                if h.quirks and h.quirks[quirkSlotIndex] then
                    currentQuirkId = h.quirks[quirkSlotIndex]
                end
            end
        end
    elseif quirkTypeIndex == 2 then
        -- Weapon Quirk
        pcall(function()
            if UIManager and UIManager.panelDict then
                local wp = UIManager.panelDict["QuirkWeaponPanel"]
                if wp and wp.selectWeaponGuid and PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.weapons and PlayerManager.localPlayerData.weapons[wp.selectWeaponGuid] then
                    entityGuid = wp.selectWeaponGuid
                end
            end
        end)

        if not entityGuid and PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.weapons then
            for guid, w in pairs(PlayerManager.localPlayerData.weapons) do
                if w.isEquip == true then
                    entityGuid = guid
                    break
                end
            end
            if not entityGuid then
                for guid, _ in pairs(PlayerManager.localPlayerData.weapons) do
                    entityGuid = guid
                    break
                end
            end
        end

        if entityGuid and PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.weapons then
            local w = PlayerManager.localPlayerData.weapons[entityGuid]
            if w then
                local wId = w.id or w.weaponId or w.ConfigId
                local cfg = nil
                pcall(function()
                    if ConfigManager and ConfigManager.GetConfig then
                        cfg = ConfigManager.GetConfig("Weapon"):GetDataById(wId)
                    end
                end)
                entityName = (cfg and cfg.Name) or (w.name or ("Arma " .. tostring(wId)))
                if w.quirks and w.quirks[quirkSlotIndex] then
                    currentQuirkId = w.quirks[quirkSlotIndex]
                end
            end
        end
    elseif quirkTypeIndex == 3 then
        -- Equip Grade
        pcall(function()
            if UIManager and UIManager.panelDict then
                local hp = UIManager.panelDict["HeroEquipGradePanel"]
                if hp and hp.selectHeroEquipGuid and PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.heroEquips and PlayerManager.localPlayerData.heroEquips[hp.selectHeroEquipGuid] then
                    entityGuid = hp.selectHeroEquipGuid
                end
            end
        end)

        if not entityGuid and PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.heroEquips then
            for guid, eq in pairs(PlayerManager.localPlayerData.heroEquips) do
                if eq.isEquip == true and (eq.type == quirkSlotIndex or eq.HeroEquipType == quirkSlotIndex) then
                    entityGuid = guid
                    break
                end
            end
            if not entityGuid then
                for guid, eq in pairs(PlayerManager.localPlayerData.heroEquips) do
                    if eq.type == quirkSlotIndex or eq.HeroEquipType == quirkSlotIndex then
                        entityGuid = guid
                        break
                    end
                end
            end
            if not entityGuid then
                for guid, _ in pairs(PlayerManager.localPlayerData.heroEquips) do
                    entityGuid = guid
                    break
                end
            end
        end

        if entityGuid and PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.heroEquips then
            local eq = PlayerManager.localPlayerData.heroEquips[entityGuid]
            if eq then
                local typeNames = { [1] = "Equipo de arma", [2] = "Equipo de armadura", [3] = "Accesorio" }
                local tName = typeNames[eq.type or quirkSlotIndex] or ("Equipo " .. tostring(eq.type or quirkSlotIndex))
                entityName = tName
                currentQuirkId = eq.grade
            end
        end
    end

    if currentQuirkId and currentQuirkId ~= 0 then
        if quirkTypeIndex == 3 then
            pcall(function()
                if ConfigManager and ConfigManager.GetConfig then
                    local gCfg = ConfigManager.GetConfig("HeroEquipGrade"):GetDataById(currentQuirkId)
                    if gCfg then
                        currentQuirkName = "Grado " .. (gCfg.Name or "") .. " (" .. (gCfg.Desc or "") .. ")"
                    end
                end
            end)
            if currentQuirkName == "None" and STATIC_EQUIP_GRADE_POOLS then
                local slots = EQUIP_GRADE_SLOTS
                local drawId = slots[quirkSlotIndex].drawId
                if STATIC_EQUIP_GRADE_POOLS[drawId] then
                    for _, sg in ipairs(STATIC_EQUIP_GRADE_POOLS[drawId]) do
                        if sg.Id == currentQuirkId then
                            currentQuirkName = "Grado " .. sg.Name .. " (" .. sg.Desc .. ")"
                            break
                        end
                    end
                end
            end
        else
            pcall(function()
                if ConfigManager and ConfigManager.GetConfig then
                    local qCfg = ConfigManager.GetConfig("QuirksNew"):GetDataById(currentQuirkId)
                    if qCfg then
                        currentQuirkName = qCfg.QuirksName or ("Quirk " .. tostring(currentQuirkId))
                    end
                end
            end)
            if currentQuirkName == "None" then
                local slots = (quirkTypeIndex == 1) and HERO_QUIRK_SLOTS or WEAPON_QUIRK_SLOTS
                local drawId = slots[quirkSlotIndex].drawId
                if STATIC_QUIRK_POOLS[drawId] then
                    for _, sq in ipairs(STATIC_QUIRK_POOLS[drawId]) do
                        if sq.Id == currentQuirkId then
                            currentQuirkName = sq.QuirksName
                            break
                        end
                    end
                end
            end
        end
    end

    return entityGuid, entityName, currentQuirkId, currentQuirkName
end

local function getQuirkCoreCount()
    ensureManagers()
    local slots = (quirkTypeIndex == 1 and HERO_QUIRK_SLOTS) or (quirkTypeIndex == 2 and WEAPON_QUIRK_SLOTS) or EQUIP_GRADE_SLOTS
    local slotData = slots[quirkSlotIndex] or slots[1]
    local itemId = slotData.itemId
    local count = 0

    pcall(function()
        if PlayerEntityHelper and PlayerEntityHelper.GetItemCount and PlayerManager and PlayerManager.localPlayerData then
            count = PlayerEntityHelper.GetItemCount(PlayerManager.localPlayerData, itemId)
        end
    end)

    if count <= 0 then
        pcall(function()
            if PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.items then
                for _, it in pairs(PlayerManager.localPlayerData.items) do
                    if it.itemId == itemId or it.id == itemId then
                        count = it.count or 0
                        break
                    end
                end
            end
        end)
    end

    -- Fallback: อ่านจาก UI ของตัวเกมโดยตรง (เช่น "1.5M")
    if count <= 0 then
        pcall(function()
            if UIManager and UIManager.panelDict then
                local panelName = (quirkTypeIndex == 3 and "HeroEquipGradePanel") or (quirkTypeIndex == 2 and "QuirkWeaponPanel") or "QuirkNewPanel"
                local panel = UIManager.panelDict[panelName]
                if panel and panel.itemFrame and panel.itemFrame.GoldText and panel.itemFrame.GoldText.Text ~= "" then
                    local txt = panel.itemFrame.GoldText.Text
                    if txt:find("M") then
                        local n = tonumber(txt:gsub("M", "")) or 1
                        count = math.floor(n * 1000000)
                    elseif txt:find("K") then
                        local n = tonumber(txt:gsub("K", "")) or 1
                        count = math.floor(n * 1000)
                    else
                        count = tonumber(txt) or 0
                    end
                end
            end
        end)
    end

    return count, slotData
end

local function getCurrentTierDefinitions()
    return (raidTypeIndex == 1) and NORMAL_TIER_DEFINITIONS or ASCENSION_TIER_DEFINITIONS
end

local function getCurrentSelectedTiers()
    return (raidTypeIndex == 1) and selectedNormalTiers or selectedAscTiers
end

local function getSelectedTiersText()
    local curMap = getCurrentMapConfig()
    if curMap and curMap.isEvent then
        return "Nivel: Solo evento"
    end

    local defs = getCurrentTierDefinitions()
    local tiers = getCurrentSelectedTiers()

    local names = {}
    local count = 0
    for i = 1, 10 do
        if tiers[i] and defs[i] then
            count = count + 1
            table.insert(names, defs[i].name)
        end
    end

    if count == 10 then
        return (raidTypeIndex == 1) and "Nivel: Todos [D-ULT]" or "Nivel: Todos [E-M]"
    elseif count == 0 then
        return "Nivel: Ninguno (haz clic para elegir)"
    elseif count <= 3 then
        return "Nivel: " .. table.concat(names, ", ")
    else
        return string.format("Nivel: %s, %s + %d más", names[1], names[2], count - 2)
    end
end

local isRaidRunning = false
local isFarmRunning = false
-- Generación de cada loop: evita que dos loops viejos corran a la vez
local raidGen = 0
local farmGen = 0
local antiAfkEnabled = true
local combatGroundMode = true -- ยืนบนพื้น (ไม่ลอยฟ้า) ตามที่ต้องการ
local bossPriorityEnabled = true
local hideDropsEnabled = false -- false = แสดงผลปกติ, true = ซ่อนของดรอปและป๊อปอัปบนหน้าจอ
local lastMainMapId = 50001 -- แมพหลักล่าสุดที่ผู้เล่นยืนอยู่จริง (ปลอดภัยเสมอ 100%)
local safePlatform = nil

local raidWinCount = 0
local mobKillCount = 0

local function getRootPart()
    local char = LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

-- ====================================================================
-- Anti-AFK
-- ====================================================================
pcall(function()
    LocalPlayer.Idled:Connect(function()
        if antiAfkEnabled then
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end
    end)
end)


-- ====================================================================
-- ====================================================================
-- ระบบ Noclip ขณะเปิดฟาร์มหรือลงเรด (แก้บัคตัวละครชนมอนสเตอร์แล้วกระตุก/ค้าง)
-- [แก้ไข] ปิด CanCollide ที่ตัวมอนสเตอร์ เพื่อไม่ให้ดันตัวผู้เล่น และไม่ทำให้ผู้เล่นตกแมพ/ตก Void
-- ====================================================================
local findTargetRaidEnemy
local findChestInRaid

local lastEnemyNoClip = 0
RunService.Stepped:Connect(function()
    if isFarmRunning or isRaidRunning then
        -- Desactivar colisión de enemigos cada 0.25 s (antes era cada frame)
        local nowNC = tick()
        if nowNC - lastEnemyNoClip >= 0.25 then
            lastEnemyNoClip = nowNC
            local enemysFolder = Workspace:FindFirstChild("Enemys")
            if enemysFolder then
                for _, enemy in pairs(enemysFolder:GetChildren()) do
                    for _, part in pairs(enemy:GetChildren()) do
                        if part:IsA("BasePart") and part.CanCollide then
                            part.CanCollide = false
                        end
                    end
                end
            end
        end

        -- ป้องกันตกเหว / Void ในหอคอย Ascension (50302) เฉพาะขณะกำลังต่อสู้หรือเก็บของ
        local hrp = getRootPart()
        if hrp and isRaidRunning then
            local curMap = MapManager and MapManager.currentMapData and MapManager.currentMapData.mapSlotInfo and MapManager.currentMapData.mapSlotInfo.mapId
            if curMap == 50302 and (safePlatform ~= nil or findTargetRaidEnemy() ~= nil or findChestInRaid() ~= nil) then
                if hrp.AssemblyLinearVelocity.Y < -35 then
                    hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z)
                end
            end
        end
    end
end)

-- ====================================================================
-- แท่นลอยตัวปลอดภัย (Safe Platform รองรับทั้ง Air Combat และหอคอย Ascension)
-- ====================================================================
local function updateSafePlatform(targetPosition)
    if not safePlatform or not safePlatform.Parent then
        safePlatform = Instance.new("Part")
        safePlatform.Name = "SafeRaidPlatform"
        safePlatform.Size = Vector3.new(25, 1, 25)
        safePlatform.Transparency = 1
        safePlatform.Anchored = true
        safePlatform.CanCollide = true
        safePlatform.Parent = Workspace
    end
    safePlatform.CFrame = CFrame.new(targetPosition - Vector3.new(0, 3.2, 0))
end

local function removeSafePlatform()
    if safePlatform then
        safePlatform:Destroy()
        safePlatform = nil
    end
end

function OPT.findGroundY(x, refY, z, extraExclude)
    local groundY = nil
    pcall(function()
        local rayParams = RaycastParams.new()
        rayParams.FilterType = Enum.RaycastFilterType.Exclude
        rayParams.IgnoreWater = true
        local filter = {}
        local ef = Workspace:FindFirstChild("Enemys")
        local hf = Workspace:FindFirstChild("Heros")
        local gf = Workspace:FindFirstChild("Golds")
        local cf = Workspace:FindFirstChild("Collects")
        if ef then table.insert(filter, ef) end
        if hf then table.insert(filter, hf) end
        if gf then table.insert(filter, gf) end
        if cf then table.insert(filter, cf) end
        if LocalPlayer.Character then table.insert(filter, LocalPlayer.Character) end
        if safePlatform then table.insert(filter, safePlatform) end
        if extraExclude then table.insert(filter, extraExclude) end
        rayParams.FilterDescendantsInstances = filter

        local hit = Workspace:Raycast(Vector3.new(x, refY + 2, z), Vector3.new(0, -140, 0), rayParams)
        if not hit then
            hit = Workspace:Raycast(Vector3.new(x, refY + 14, z), Vector3.new(0, -160, 0), rayParams)
        end
        if hit and hit.Position and hit.Position.Y <= refY + 4 then
            groundY = hit.Position.Y
        end
    end)
    return groundY
end

-- ====================================================================
-- ฟังก์ชันจัดตำแหน่งตัวละคร (Ground vs Air - ยืนติดพื้นจริง ไม่ลอยกลางอากาศ)
-- ====================================================================
local function positionAtTarget(targetModel, hrp, isNewTarget)
    if not targetModel or not hrp then return end
    local primary = targetModel.PrimaryPart or targetModel:FindFirstChild("HumanoidRootPart") or targetModel:FindFirstChildWhichIsA("BasePart")
    if not primary then return end
    if not targetModel.PrimaryPart then
        targetModel.PrimaryPart = primary
    end

    local targetPos = primary.Position
    local distXZ = Vector2.new(hrp.Position.X - targetPos.X, hrp.Position.Z - targetPos.Z).Magnitude

    if combatGroundMode then
        local lookFlat = Vector3.new(primary.CFrame.LookVector.X, 0, primary.CFrame.LookVector.Z)
        if lookFlat.Magnitude < 0.05 then
            lookFlat = Vector3.new(0, 0, 1)
        else
            lookFlat = lookFlat.Unit
        end

        local standX = targetPos.X - lookFlat.X * 4.5
        local standZ = targetPos.Z - lookFlat.Z * 4.5

        local myHum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildWhichIsA("Humanoid")
        local myHip = (myHum and myHum.HipHeight and myHum.HipHeight > 0) and myHum.HipHeight or 2.0
        local playerRootH = math.clamp((hrp.Size.Y * 0.5) + myHip + 0.15, 2.5, 4.5)

        local floorY = OPT.findGroundY(standX, targetPos.Y, standZ, targetModel)
            or OPT.findGroundY(targetPos.X, targetPos.Y, targetPos.Z, targetModel)

        local standY
        if floorY then
            standY = floorY + playerRootH
            removeSafePlatform()
        else
            local feetY = targetPos.Y - 3.0
            pcall(function()
                local bbCF, bbSize = targetModel:GetBoundingBox()
                if bbCF and bbSize then
                    feetY = bbCF.Position.Y - (bbSize.Y * 0.5)
                end
            end)
            standY = feetY + playerRootH
            updateSafePlatform(Vector3.new(standX, standY, standZ))
        end

        local vertOff = math.abs(hrp.Position.Y - standY)
        if isNewTarget or distXZ > 8 or vertOff > 4.5 then
            local standPos = Vector3.new(standX, standY, standZ)
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            local newCF = CFrame.lookAt(standPos, Vector3.new(targetPos.X, standY, targetPos.Z))
            hrp.CFrame = newCF
            pcall(function()
                if LocalPlayer.Character then
                    LocalPlayer.Character:PivotTo(newCF)
                end
            end)
        else
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.CFrame = CFrame.lookAt(hrp.Position, Vector3.new(targetPos.X, hrp.Position.Y, targetPos.Z))
        end
    else
        local hoverPos = targetPos + Vector3.new(0, 4.5, 0)
        local dist3D = (hrp.Position - targetPos).Magnitude
        updateSafePlatform(hoverPos)
        if isNewTarget or dist3D > 8 then
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            local newCF = CFrame.lookAt(hoverPos, targetPos)
            hrp.CFrame = newCF
            pcall(function()
                if LocalPlayer.Character then
                    LocalPlayer.Character:PivotTo(newCF)
                end
            end)
        end
    end
end

-- ====================================================================
-- ฟังก์ชันตรวจสอบว่าเป็นเรดอีเว้นแมพ 1 หรือไม่ (Event Raid Map 1 Detector)
-- ====================================================================
local function isEventRaidMap1()
    -- 1. เช็คจาก RaidsManager เมื่ออยู่ในดันเจี้ยนเรดอีเว้นแมพ 1 (Vampire Event: MapId 50001, RaidMapId 50403)
    if RaidsManager and RaidsManager.raidsMapInfo then
        local rMapId = RaidsManager.raidsMapInfo.mapId
        if rMapId == 50403 or rMapId == 50001 then
            return true
        end
    end

    -- 2. เช็คจาก MapManager
    if MapManager and MapManager.currentMapData and MapManager.currentMapData.mapSlotInfo then
        local mMapId = MapManager.currentMapData.mapSlotInfo.mapId
        if mMapId == 50403 or mMapId == 50001 then
            return true
        end
    end

    -- 3. เช็คจากตัวเลือกของ Hub (เมื่อตั้งค่าไว้ที่ Normal Raid แมพ 1: Vampire Event)
    if isRaidRunning and raidTypeIndex == 1 and selectedNormalIndex == 1 then
        return true
    end

    return false
end

-- ====================================================================
-- ระบบซ่อนของดรอปและป๊อปอัปบนหน้าจอ (Hide Drops & Screen Popups)
-- ====================================================================
local function setItemVisualHidden(inst, hidden)
    if not inst then return end
    pcall(function()
        if inst:IsA("BasePart") then
            inst.Transparency = hidden and 1 or 0
        end
        for _, desc in ipairs(inst:GetDescendants()) do
            if desc:IsA("BasePart") then
                desc.Transparency = hidden and 1 or 0
            elseif desc:IsA("Decal") or desc:IsA("Texture") then
                desc.Transparency = hidden and 1 or 0
            elseif desc:IsA("BillboardGui") or desc:IsA("SurfaceGui") or desc:IsA("ScreenGui") then
                desc.Enabled = not hidden
            elseif desc:IsA("ParticleEmitter") or desc:IsA("Trail") or desc:IsA("Beam") or desc:IsA("Highlight") then
                desc.Enabled = not hidden
            end
        end
    end)
end

-- ====================================================================
-- ฟังก์ชันช่วยจำลองการคลิกปุ่มบนหน้าจอ GUI (ทั้ง firesignal และ getconnections)
-- ====================================================================
local function clickGuiButton(btn)
    if not btn then return end
    pcall(function()
        if firesignal then
            firesignal(btn.MouseButton1Click)
            firesignal(btn.Activated)
        end
    end)
    pcall(function()
        if getconnections then
            for _, c in ipairs(getconnections(btn.MouseButton1Click)) do
                pcall(function() c:Fire() end)
            end
            for _, c in ipairs(getconnections(btn.Activated)) do
                pcall(function() c:Fire() end)
            end
        end
    end)
end

-- ====================================================================
-- ฟังก์ชันปิดหน้าต่างของรางวัลทุกประเภทบนหน้าจอ (Reward & Tips Popups)
-- ปิดทั้ง TipsPanel.RewardsFrame, TipsFloatingPanel.RewardsFrame, RewardPanel ฯลฯ
-- ====================================================================
local function dismissAllRewardPopups()
    if not hideDropsEnabled then return end
    pcall(function()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        if not pg then return end

        -- 1. ปิดผ่าน UIManager (ทางการของเกม) และปิด BlurEffect
        if UIManager then
            pcall(function()
                if UIManager.HidePanel then
                    UIManager.HidePanel("TipsPanel")
                    UIManager.HidePanel("TipsFloatingPanel")
                    UIManager.HidePanel("RewardPanel")
                end
                if UIManager.blurEffect and UIManager.blurEffect.Enabled then
                    UIManager.blurEffect.Enabled = false
                end
            end)
            if UIManager.panelDict then
                for _, pName in ipairs({ "TipsPanel", "TipsFloatingPanel", "RewardPanel" }) do
                    local pInst = UIManager.panelDict[pName]
                    if pInst then
                        if pInst.rewardsFrame then
                            pInst.rewardsFrame.Visible = false
                        end
                        if pInst.panelInstance then
                            pInst.panelInstance.Enabled = false
                        end
                        if pInst.OnRewardConfirmBtnClick then
                            pcall(function() pInst:OnRewardConfirmBtnClick() end)
                        end
                        if pInst.HideSelf then
                            pcall(function() pInst:HideSelf() end)
                        end
                    end
                end
            end
        end

        -- 2. เคลียร์ RewardsFrame ใน TipsPanel, TipsFloatingPanel, RewardPanel บน PlayerGui จริง
        for _, pName in ipairs({ "TipsPanel", "TipsFloatingPanel", "RewardPanel", "GroupRewardPanel", "OnlineRewardPanel", "ReferralRewardPanel", "VipRewardPanel" }) do
            local panelGui = pg:FindFirstChild(pName)
            if panelGui then
                local rf = panelGui:FindFirstChild("RewardsFrame", true)
                if rf and rf:IsA("GuiObject") and rf.Visible then
                    rf.Visible = false
                    local confirmBtn = rf:FindFirstChild("ConfirmButton", true) or rf:FindFirstChild("CloseButton", true) or rf:FindFirstChildWhichIsA("GuiButton", true)
                    if confirmBtn then clickGuiButton(confirmBtn) end
                end
                local bf = panelGui:FindFirstChild("ButtonFrame", true)
                if bf then
                    local cb = bf:FindFirstChild("ConfirmButton", true) or bf:FindFirstChildWhichIsA("GuiButton", true)
                    if cb then clickGuiButton(cb) end
                end
                if panelGui:IsA("ScreenGui") then
                    panelGui.Enabled = false
                end
                local f = panelGui:FindFirstChild("Frame") or panelGui:FindFirstChildWhichIsA("Frame")
                if f then f.Visible = false end
            end
        end

        -- 3. Deep Search: ค้นหาข้อความ "close this window" หรือ "Click anywhere" ในทุก ScreenGui
        for _, gui in ipairs(pg:GetChildren()) do
            if gui:IsA("ScreenGui") and gui.Enabled and gui ~= ScreenGui and gui.Name ~= "AriseMasterHubGui" then
                local rf = gui:FindFirstChild("RewardsFrame", true)
                if rf and rf:IsA("GuiObject") and rf.Visible then
                    rf.Visible = false
                    gui.Enabled = false
                end
                for _, desc in ipairs(gui:GetDescendants()) do
                    if desc:IsA("TextLabel") and (desc.Text:lower():find("close this window") or desc.Text:lower():find("click anywhere")) then
                        if desc.Parent and desc.Parent:IsA("GuiObject") then
                            desc.Parent.Visible = false
                        end
                        gui.Enabled = false
                        local btn = gui:FindFirstChildWhichIsA("GuiButton", true)
                        if btn then clickGuiButton(btn) end
                        break
                    end
                end
            end
        end
    end)
end

-- สร้าง Alias รองรับจุดอื่นๆ ในสคริปต์
local dismissRewardPopups = dismissAllRewardPopups

local function applyDropVisibility()
    -- 1. ปิด/เปิด Prefabs ใน ReplicatedStorage.Effect (เมื่อ clone ออกมาจะถูกซ่อนหรือแสดงทันที)
    pcall(function()
        local effectFolder = ReplicatedStorage:FindFirstChild("Effect")
        if effectFolder then
            local collectGui = effectFolder:FindFirstChild("CollectGui")
            if collectGui and collectGui:IsA("BillboardGui") then
                collectGui.Enabled = not hideDropsEnabled
            end
            local outGold = effectFolder:FindFirstChild("OutGold")
            if outGold then
                if outGold:IsA("BasePart") then
                    outGold.Transparency = hideDropsEnabled and 1 or 0
                end
                local outGui = outGold:FindFirstChild("OutGui")
                if outGui and outGui:IsA("BillboardGui") then
                    outGui.Enabled = not hideDropsEnabled
                end
            end
        end
    end)

    -- 2. ไอเทมที่ตกอยู่บนพื้นทั้งหมดใน Workspace.Golds
    pcall(function()
        local goldsFolder = Workspace:FindFirstChild("Golds")
        if goldsFolder then
            for _, item in ipairs(goldsFolder:GetChildren()) do
                setItemVisualHidden(item, hideDropsEnabled)
            end
        end
    end)

    -- 3. ไอเทมที่กำลังบินเข้าตัวผู้เล่นใน Workspace.Collects
    pcall(function()
        local collectsFolder = Workspace:FindFirstChild("Collects")
        if collectsFolder then
            for _, item in ipairs(collectsFolder:GetChildren()) do
                setItemVisualHidden(item, hideDropsEnabled)
            end
        end
    end)

    -- 4. ป๊อปอัป CollectGui เหนือหัวตัวละคร
    pcall(function()
        local char = LocalPlayer.Character
        if char then
            for _, desc in ipairs(char:GetDescendants()) do
                if desc.Name == "CollectGui" or desc.Name == "OutGui" then
                    if desc:IsA("BillboardGui") or desc:IsA("GuiObject") then
                        desc.Enabled = not hideDropsEnabled
                    end
                end
            end
        end
    end)

    -- 5. ปิดหน้าต่างของรางวัลทุกชนิดบนหน้าจอทันที
    dismissAllRewardPopups()
end

-- ====================================================================
-- ฟังก์ชันหา MapId ที่ปลอดภัยสำหรับกลับเข้าแมพหลัก (Safe Return Map)
-- ป้องกันบัคส่ง toMapId เป็นแมพที่ยังไม่ได้ปลดล็อคในหอคอย Ascension
-- ====================================================================
local function getSafeReturnMapId()
    -- 1. จาก fromMapId ของ RaidsManager (ถ้ามีค่า ปลอดภัย และไม่ใช่แมพเรด)
    if RaidsManager and RaidsManager.raidsMapInfo then
        local fMap = RaidsManager.raidsMapInfo.fromMapId
        if fMap and fMap > 0 and fMap ~= 50302 and fMap ~= 50403 and (fMap < 50100 or fMap > 50200) then
            return fMap
        end
    end
    -- 2. จากแมพหลักล่าสุดที่ตัวละครเคยยืนอยู่จริง (lastMainMapId)
    if lastMainMapId and lastMainMapId >= 50001 and lastMainMapId <= 50030 then
        return lastMainMapId
    end
    -- 3. จาก spawnMap ของผู้เล่นในข้อมูลเซฟ
    if PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.saveData and PlayerManager.localPlayerData.saveData.spawnMap then
        local sMap = PlayerManager.localPlayerData.saveData.spawnMap
        if sMap and sMap >= 50001 and sMap <= 50030 then
            return sMap
        end
    end
    -- 4. Fallback สูงสุด: Map 1 (50001) ปลดล็อคเสมอ 100%
    return 50001
end

-- ====================================================================
-- ฟังก์ชันตรวจสอบและปิดหน้าต่างสรุปผลเรด (Settlement UI, Defeat UI & Close/Quit Buttons)
-- แก้บัคค้างหน้าจบเรด / Ascension Tower ไม่ยอมออกแมพ ทั้งตอนชนะและตอนแพ้
-- ====================================================================
local function isRaidSettlementVisible()
    -- 1. ตรวจสอบจาก UIManager ก่อน (แม่นยำที่สุด)
    if UIManager and UIManager.panelDict then
        for _, pName in ipairs({ "RaidsFightPanel", "CityFightPanel", "GuildFightPanel" }) do
            local panel = UIManager.panelDict[pName]
            if panel and panel.panelInstance and panel.panelInstance.Enabled then
                if panel.settlementFrame and panel.settlementFrame.Visible == true then
                    return true, panel.settlementFrame, panel, false
                end
                if panel.defeatFrame and panel.defeatFrame.Visible == true then
                    return true, panel.defeatFrame, panel, true
                end
            end
        end
    end

    -- 2. ตรวจสอบจาก PlayerGui ตรงๆ (เฉพาะ SettlementFrame หรือ Defeat ที่ตัว Frame มี Visible == true จริงๆ เท่านั้น)
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if pg then
        for _, pName in ipairs({ "RaidsFightPanel", "CityFightPanel", "GuildFightPanel" }) do
            local p = pg:FindFirstChild(pName)
            if p and p.Enabled then
                local sf = p:FindFirstChild("SettlementFrame")
                if sf and sf:IsA("GuiObject") and sf.Visible == true then
                    return true, sf, p, false
                end
                local df = p:FindFirstChild("Defeat")
                if df and df:IsA("GuiObject") and df.Visible == true then
                    return true, df, p, true
                end
            end
        end
    end

    return false
end

local function dismissRaidSettlement()
    local isVis, frameObj, panel, isDefeat = isRaidSettlementVisible()
    if not isVis then return false end

    -- ทำงานเฉพาะเมื่อหน้าต่างสรุปผลหรือแพ้โผล่ขึ้นมาจริงๆ เท่านั้น!
    pcall(function()
        if panel then
            if isDefeat then
                if panel.OnQuitBtnClick then panel:OnQuitBtnClick() end
                if panel.OnDefeatCloseBtnClick then panel:OnDefeatCloseBtnClick() end
            else
                if panel.OnCloseBtnClick then panel:OnCloseBtnClick() end
                if panel.OnSuccessCloseBtnClick then panel:OnSuccessCloseBtnClick() end
            end
        end
    end)

    if frameObj then
        local btn = frameObj:FindFirstChild("CloseBtn", true) 
            or frameObj:FindFirstChild("ConfirmButton", true) 
            or frameObj:FindFirstChild("CloseButton", true)
        if btn and btn:IsA("GuiButton") and btn.Visible then 
            clickGuiButton(btn) 
        end
        pcall(function() frameObj.Visible = false end)
    end

    -- เรียก RaidsManager.QuitRaidMap() ของตัวเกม
    pcall(function()
        if RaidsManager and RaidsManager.QuitRaidMap and RaidsManager.raidsMapInfo then
            RaidsManager.QuitRaidMap()
        end
    end)
    return true
end

-- ====================================================================
-- ระบบ Hooks สกัดกั้นป๊อปอัปของรางวัลไม่ให้แสดงผล (ShowRewards & ShowPanel Hooks)
-- ====================================================================

-- Hook TipsManager.ShowRewards ป้องกันไม่ให้ส่งคำสั่งเปิด UI รางวัลตั้งแต่ต้นทาง
local tipsManagerHooked = false
hookTipsManager = function()
    if tipsManagerHooked then return end
    pcall(function()
        if not TipsManager then
            TipsManager = safeRequire(function()
                return require(ReplicatedStorage.Scripts.Client.Manager.TipsManager)
            end)
        end
        if TipsManager and type(TipsManager.ShowRewards) == "function" then
            local rawShowRewards = TipsManager.ShowRewards
            TipsManager.ShowRewards = function(...)
                if hideDropsEnabled then
                    return
                end
                return rawShowRewards(...)
            end
            tipsManagerHooked = true
        end

        -- Hook โดยตรงที่คลาส TipsPanel ใน ReplicatedStorage
        pcall(function()
            local UI2 = ReplicatedStorage:FindFirstChild("Scripts")
                and ReplicatedStorage.Scripts:FindFirstChild("Client")
                and ReplicatedStorage.Scripts.Client:FindFirstChild("UI")
            if UI2 and UI2:FindFirstChild("TipsPanel") then
                local tpClass = safeRequire(function() return require(UI2.TipsPanel) end)
                if tpClass and type(tpClass.ShowRewards) == "function" and not tpClass._hookedClassShowRewards then
                    local rawClassShowRewards = tpClass.ShowRewards
                    tpClass._hookedClassShowRewards = true
                    tpClass.ShowRewards = function(self, ...)
                        if hideDropsEnabled then
                            if self.rewardsFrame then self.rewardsFrame.Visible = false end
                            if self.OnRewardConfirmBtnClick then
                                pcall(function() self:OnRewardConfirmBtnClick() end)
                            end
                            return
                        end
                        return rawClassShowRewards(self, ...)
                    end
                end
            end
        end)
    end)
end

-- Hook UIManager.ShowPanel ไม่ให้เปิด RewardPanel หรือ TipsPanel ชนิด Rewards
local uiManagerHooked = false
hookUIManager = function()
    if uiManagerHooked then return end
    pcall(function()
        if not UIManager then
            UIManager = safeRequire(function()
                return require(ReplicatedStorage.Scripts.Client.Manager.UIManager)
            end)
        end
        if UIManager and type(UIManager.ShowPanel) == "function" then
            local rawShowPanel = UIManager.ShowPanel
            UIManager.ShowPanel = function(panelName, pData, ...)
                if hideDropsEnabled then
                    if panelName == "RewardPanel" or (UIManager.UIPanelName and panelName == UIManager.UIPanelName.RewardPanel) then
                        return
                    end
                    local isTips = (panelName == "TipsPanel" or panelName == "TipsFloatingPanel")
                        or (UIManager.UIPanelName and (panelName == UIManager.UIPanelName.TipsPanel or panelName == UIManager.UIPanelName.TipsFloatingPanel))
                    if isTips and type(pData) == "table" and pData.tipsType == "Rewards" then
                        return
                    end
                end
                return rawShowPanel(panelName, pData, ...)
            end
            uiManagerHooked = true
        end
    end)
end

-- Hook instance methods ใน UIManager.panelDict
local function hookPanelMethods()
    pcall(function()
        if UIManager and UIManager.panelDict then
            for _, pName in ipairs({ "TipsPanel", "TipsFloatingPanel" }) do
                local panel = UIManager.panelDict[pName]
                if panel and type(panel.ShowRewards) == "function" and not panel._hookedShowRewards then
                    local rawSR = panel.ShowRewards
                    panel._hookedShowRewards = true
                    panel.ShowRewards = function(self, ...)
                        if hideDropsEnabled then
                            if self.rewardsFrame then
                                self.rewardsFrame.Visible = false
                            end
                            return
                        end
                        return rawSR(self, ...)
                    end
                end
            end
        end
    end)
end

-- สั่งเริ่ม Hook ทันที
pcall(hookTipsManager)
pcall(hookUIManager)

-- Hook PlayerGui ดักจับ RewardsFrame และ RewardPanel ทันทีที่มีการเปลี่ยนแปลง
pcall(function()
    local pg = LocalPlayer:WaitForChild("PlayerGui", 10)
    if pg then
        local function bindRewardsWatcher(pGui)
            if not pGui then return end
            local rf = pGui:FindFirstChild("RewardsFrame", true)
            if rf and rf:IsA("GuiObject") then
                rf:GetPropertyChangedSignal("Visible"):Connect(function()
                    if hideDropsEnabled and rf.Visible then
                        task.defer(dismissAllRewardPopups)
                    end
                end)
            end
            if pGui:IsA("ScreenGui") then
                pGui:GetPropertyChangedSignal("Enabled"):Connect(function()
                    if hideDropsEnabled and pGui.Enabled then
                        task.defer(dismissAllRewardPopups)
                    end
                end)
            end
        end

        for _, name in ipairs({ "TipsPanel", "TipsFloatingPanel", "RewardPanel", "GroupRewardPanel", "OnlineRewardPanel", "ReferralRewardPanel", "VipRewardPanel" }) do
            local existing = pg:FindFirstChild(name)
            if existing then
                bindRewardsWatcher(existing)
            end
        end

        pg.ChildAdded:Connect(function(child)
            bindRewardsWatcher(child)
            if hideDropsEnabled then
                for _, name in ipairs({ "TipsPanel", "TipsFloatingPanel", "RewardPanel" }) do
                    if child.Name == name then
                        task.defer(dismissAllRewardPopups)
                    end
                end
            end
        end)
    end
end)

-- Background Daemon Loop: เฝ้าระวังและปิดป๊อปอัปของรางวัลตลอดเวลาเมื่อเปิด Hide Drops
task.spawn(function()
    while true do
        task.wait(0.2)
        if hideDropsEnabled then
            dismissAllRewardPopups()
            hookPanelMethods()
        end
    end
end)

-- Hook ItemDropServices.AddCollectAnimation เพื่อป้องกันการ spawn CollectGui และ RenderStepped เมื่อเปิดซ่อนของ
local itemDropServicesHooked = false
hookItemDropServices = function()
    if itemDropServicesHooked then return end
    pcall(function()
        local ItemDropServices = safeRequire(function()
            return require(ReplicatedStorage.Scripts.Client.Services.ItemDropServices)
        end)
        if ItemDropServices and type(ItemDropServices.AddCollectAnimation) == "function" then
            local rawAddCollectAnimation = ItemDropServices.AddCollectAnimation
            ItemDropServices.AddCollectAnimation = function(guid, itemData)
                if hideDropsEnabled then
                    return
                end
                return rawAddCollectAnimation(guid, itemData)
            end
            itemDropServicesHooked = true
        end
    end)
end

-- Hook ดักจับโฟลเดอร์ Golds และ Collects แบบ Real-time
local hookedDropFolders = {}
local function hookDropFolder(folder)
    if not folder or hookedDropFolders[folder] then return end
    hookedDropFolders[folder] = true
    folder.ChildAdded:Connect(function(child)
        if hideDropsEnabled then
            task.defer(function()
                setItemVisualHidden(child, true)
            end)
        end
    end)
end

pcall(function()
    hookDropFolder(Workspace:FindFirstChild("Golds"))
    hookDropFolder(Workspace:FindFirstChild("Collects"))
    Workspace.ChildAdded:Connect(function(child)
        if child.Name == "Golds" or child.Name == "Collects" then
            hookDropFolder(child)
            if hideDropsEnabled then
                task.defer(function()
                    for _, item in ipairs(child:GetChildren()) do
                        setItemVisualHidden(item, true)
                    end
                end)
            end
        end
    end)
end)


-- Hook ดักจับ CollectGui ที่อาจถูกสร้างบนตัวละคร
local function hookCharacterDropPopups(char)
    if not char then return end
    char.DescendantAdded:Connect(function(desc)
        if hideDropsEnabled then
            if desc.Name == "CollectGui" or desc.Name == "OutGui" then
                if desc:IsA("BillboardGui") then
                    desc.Enabled = false
                end
            end
        end
    end)
end

pcall(function()
    LocalPlayer.CharacterAdded:Connect(function(char)
        if BossAlert and BossAlert.billboard then
            pcall(function() BossAlert.billboard:Destroy() end)
            BossAlert.billboard = nil
        end
        hookCharacterDropPopups(char)
        task.wait(1)
        if hideDropsEnabled then
            applyDropVisibility()
        end
        if OPT.hideDamageEnabled then
            OPT.ensureDamageHook()
            OPT.clearDamagePopups()
        end
        if OPT.hideSkillEffectsEnabled then
            OPT.ensureSkillEffectsHook()
            OPT.clearSkillEffects()
        end
    end)
    if LocalPlayer.Character then
        hookCharacterDropPopups(LocalPlayer.Character)
    end
end)

-- ====================================================================
-- ฟังก์ชันร่ายสกิลผู้เล่นบนหน้าจอ (Z, X, C, V, F + สกิลปราณ ในเรดอีเว้นแมพ 1)
-- ====================================================================
local function castScreenSkills(targetGuid)
    pcall(function()
        local mainPanel = UIManager and UIManager.panelDict and UIManager.panelDict[UIManager.UIPanelName.MainPanel]
        if mainPanel then
            -- [คำสั่งผู้ใช้] ไม่ต้องกดสกิล Z, X, C, V, F ให้อัตโนมัติ ยกเว้นในเรดอีเว้นแมพ 1 เท่านั้น!
            if isEventRaidMap1() and mainPanel.skills then
                for _, btn in pairs(mainPanel.skills:GetChildren()) do
                    if btn:IsA("GuiButton") and btn.Visible and btn:FindFirstChild("Lock") and not btn.Lock.Visible then
                        mainPanel:OnSkillBtnClick(btn)
                    end
                end
            end

            -- ปลดล็อคและกดใช้ Weapon Skill / Angry Skill ทันทีเมื่อเกจเต็ม
            if mainPanel.weaponSkillBtn and mainPanel.weaponSkillBtn.Visible then
                mainPanel.isCanClickWeaponSkillBtn = true
                if mainPanel.weaponSkillTimer then mainPanel.weaponSkillTimer = 0 end
                pcall(function() mainPanel:OnWeaponSkillBtnClick() end)
            end
        end

        -- ปล่อยสกิลปราณ (เฉพาะในเรดอีเว้นแมพ 1 เท่านั้น เพื่อไม่ให้ขัดจังหวะการฟันธรรมดาในโหมดอื่น)
        if isEventRaidMap1() and targetGuid and ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.PlayerRespirationSkillAttack then
            task.spawn(function()
                pcall(function()
                    local PlayerEntityHelper = safeRequire(function() return require(ReplicatedStorage.Scripts.Share.PlayerEntityHelper) end)
                    if PlayerEntityHelper and PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.saveData then
                        local respData = PlayerEntityHelper.GetCurrentRespirationData(PlayerManager.localPlayerData.saveData)
                        if respData and respData.respirationType and respData.skills then
                            for _, skillId in pairs(respData.skills) do
                                ProtocolManager.SendMessage(ProtocolManager.Protocols.PlayerRespirationSkillAttack.Name, {
                                    enemyGuid = targetGuid,
                                    respirationType = respData.respirationType,
                                    skillId = tonumber(skillId)
                                })
                            end
                        end
                    end
                end)
            end)
        end
    end)
end

-- ====================================================================
-- ฟังก์ชันวาปเงามาประกบเป้าหมายทันที และเริ่มโจมตี (Hero Fast-Deploy)
-- ====================================================================
local function deployHeroesToTarget(targetPos, targetGuid)
    pcall(function()
        -- 1. สั่งระบบเป้าหมายของเงาใน Client ก่อน
        if PlayerManager and targetGuid then
            PlayerManager.LocalClientSetAttackTarget(LocalPlayer.UserId, targetGuid)
        end

        -- 2. วาปเงาทุกตัวมาประกบรอบเป้าหมายด้วยความสูงเหนือพื้นจริง (ไม่ให้จมแมพลง Void) และเริ่มลูปโจมตี (HeroAttack)
        local playerInst = PlayerManager and PlayerManager.PlayerInstances and PlayerManager.PlayerInstances[LocalPlayer.UserId]
        if playerInst and playerInst.heros then
            if targetGuid then
                playerInst.attackTarget = targetGuid
            end

            local heroList = {}
            for _, hEnt in pairs(playerInst.heros) do
                if hEnt and hEnt.character and hEnt.character:FindFirstChild("HumanoidRootPart") then
                    table.insert(heroList, hEnt)
                end
            end

            local totalHeroes = #heroList
            local targetEnt = targetGuid and EnemyManager and EnemyManager.enemyEntitys and EnemyManager.enemyEntitys[targetGuid]
            local targetModel = targetEnt and (targetEnt.character or targetEnt.model or targetEnt.entityModel)
            local baseFloorY = OPT.findGroundY(targetPos.X, targetPos.Y, targetPos.Z, targetModel)
            if not baseFloorY then
                if targetModel then
                    pcall(function()
                        local bbCF, bbSize = targetModel:GetBoundingBox()
                        if bbCF and bbSize then
                            baseFloorY = bbCF.Position.Y - (bbSize.Y * 0.5)
                        end
                    end)
                end
                if not baseFloorY then
                    local myHrp = getRootPart()
                    baseFloorY = myHrp and (myHrp.Position.Y - 3.0) or (targetPos.Y - 3.0)
                end
            end

            for idx, heroEntity in ipairs(heroList) do
                local char = heroEntity.character
                local hrp = char and char:FindFirstChild("HumanoidRootPart")
                if hrp then
                    -- ยกเลิกเธรดเดิน/หมุนตัวของเกมที่อาจแย่งสถานะและสั่งหยุดตีขณะใช้ Map Farm
                    if heroEntity.moveFunction then
                        pcall(task.cancel, heroEntity.moveFunction)
                        heroEntity.moveFunction = nil
                    end
                    if heroEntity.moveConnection then
                        pcall(function() heroEntity.moveConnection:Disconnect() end)
                        heroEntity.moveConnection = nil
                    end
                    if heroEntity.CancelRotate then
                        pcall(function() heroEntity:CancelRotate() end)
                    end
                    if heroEntity.StopMove then
                        pcall(function() heroEntity:StopMove() end)
                    end

                    for _, part in pairs(char:GetChildren()) do
                        if part:IsA("BasePart") and part.CanCollide then
                            part.CanCollide = false
                        end
                    end

                    local distXZ = Vector2.new(hrp.Position.X - targetPos.X, hrp.Position.Z - targetPos.Z).Magnitude
                    local wrongHeight = (hrp.Position.Y < baseFloorY - 3.5) or (hrp.Position.Y > baseFloorY + 9.0)
                    local targetChanged = (heroEntity._lastTargetGuid ~= targetGuid)

                    if distXZ > 8 or wrongHeight or targetChanged then
                        local angle = ((idx - 1) / math.max(1, totalHeroes)) * (math.pi * 2)
                        local offsetX = math.cos(angle) * 3.5
                        local offsetZ = math.sin(angle) * 3.5

                        local hum = char:FindFirstChildWhichIsA("Humanoid")
                        local hip = (hum and hum.HipHeight and hum.HipHeight > 0) and hum.HipHeight or 2.0
                        local rootHeight = math.clamp((hrp.Size.Y * 0.5) + hip + 0.15, 2.2, 4.5)

                        local hFloorY = OPT.findGroundY(targetPos.X + offsetX, targetPos.Y, targetPos.Z + offsetZ, targetModel) or baseFloorY
                        local standY = hFloorY + rootHeight

                        local heroPos = Vector3.new(targetPos.X + offsetX, standY, targetPos.Z + offsetZ)
                        local lookAtPos = Vector3.new(targetPos.X, standY, targetPos.Z)
                        if (lookAtPos - heroPos).Magnitude < 0.05 then
                            lookAtPos = heroPos + Vector3.new(0, 0, -1)
                        end
                        local safeCF = CFrame.lookAt(heroPos, lookAtPos)

                        hrp.AssemblyLinearVelocity = Vector3.zero
                        hrp.AssemblyAngularVelocity = Vector3.zero
                        hrp.CFrame = safeCF

                        if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.HeroReachedAttackPos then
                            pcall(function()
                                ProtocolManager.SendMessage(ProtocolManager.Protocols.HeroReachedAttackPos.Name, {
                                    masterId = LocalPlayer.UserId,
                                    guid = heroEntity.saveData and heroEntity.saveData.guid,
                                    cframe = safeCF
                                })
                            end)
                        end
                    else
                        if hrp.AssemblyLinearVelocity.Y < -10 then
                            hrp.AssemblyLinearVelocity = Vector3.zero
                        end
                        local lookTarget = Vector3.new(targetPos.X, hrp.Position.Y, targetPos.Z)
                        if (lookTarget - hrp.Position).Magnitude > 0.1 then
                            hrp.CFrame = CFrame.lookAt(hrp.Position, lookTarget)
                        end
                    end

                    heroEntity.isMove = false
                    heroEntity.enemyPos = targetPos
                    heroEntity.fightingPos = hrp.Position
                    heroEntity.isLookAtTarget = true
                    heroEntity.currentState = 2 -- HeroEntity.state.Attack

                    -- ตรวจสอบว่าเงากำลังโจมตีเป้าหมายนี้อยู่หรือไม่ ถ้ายังไม่ได้เริ่ม หรือเธรดตายแล้ว ให้สั่ง HeroAttack ทันที
                    local isDead = (not heroEntity.attackFunction) or (type(heroEntity.attackFunction) == "thread" and coroutine.status(heroEntity.attackFunction) == "dead")
                    if isDead or targetChanged then
                        heroEntity._lastTargetGuid = targetGuid
                        pcall(function()
                            if heroEntity.EnterBattleState then heroEntity:EnterBattleState() end
                            if heroEntity.HeroAttack then heroEntity:HeroAttack() end
                        end)
                    end
                end
            end
        end
    end)
end

-- ====================================================================
-- ฟังก์ชันค้นหามอนสเตอร์ทั้งหมดในแมพ (All Map Mobs Collector - ความเร็วสูง ไม่แล็ก ไม่ค้าง)
-- ====================================================================
local function getAllMapEnemies()
    local list = {}
    local addedGuids = {}

    -- 1. ดึงข้อมูลจาก EnemyManager.enemyEntitys ก่อน (แม่นยำและเรียลไทม์ที่สุด)
    if EnemyManager and EnemyManager.enemyEntitys then
        for guid, ent in pairs(EnemyManager.enemyEntitys) do
            local char = ent and (ent.character or ent.model or ent.entityModel)
            if char and char.Parent then
                local isAlive = true
                if ent.data and ent.data.hp and ent.data.hp <= 0 then isAlive = false end
                if ent.isLive == false or ent.isDeathEffectPlayed == true then isAlive = false end
                if char:GetAttribute("Died") == true then isAlive = false end
                local hum = char:FindFirstChildWhichIsA("Humanoid")
                if hum and hum.Health <= 0 then isAlive = false end

                if isAlive then
                    local primary = char.PrimaryPart 
                        or char:FindFirstChild("HumanoidRootPart") 
                        or char:FindFirstChild("Torso") 
                        or char:FindFirstChild("UpperTorso") 
                        or char:FindFirstChild("Head") 
                        or char:FindFirstChildWhichIsA("BasePart")
                    if primary then
                        if not char.PrimaryPart then char.PrimaryPart = primary end
                        local hp = (ent.data and ent.data.hp) or (hum and hum.Health) or 100
                        local maxHp = (ent.data and ent.data.maxHp) or (hum and hum.MaxHealth) or hp
                        local lvl = (ent.data and ent.data.enemyLevel) or 1
                        addedGuids[guid] = true
                        table.insert(list, {
                            guid = guid,
                            entity = ent,
                            model = char,
                            hp = hp,
                            maxHp = maxHp,
                            level = lvl,
                            name = char.Name,
                            pos = primary.Position
                        })
                    end
                end
            end
        end
    end

    -- 2. ดึงจากโฟลเดอร์มอนสเตอร์ทั้งหมดใน Workspace & Map
    local searchFolders = {}
    for _, fName in ipairs({ "Enemys", "RaidsEnemys", "Enemies", "Monsters", "Mobs", "Bosses" }) do
        local f = Workspace:FindFirstChild(fName)
        if f then table.insert(searchFolders, f) end
    end
    pcall(function()
        if MapManager and MapManager.currentMapData and MapManager.currentMapData.instance and MapManager.currentMapData.instance.Map then
            local m = MapManager.currentMapData.instance.Map
            for _, c in pairs(m:GetChildren()) do
                local cn = c.Name:lower()
                if cn:find("enem") or cn:find("mob") or cn:find("monster") or cn:find("boss") then
                    table.insert(searchFolders, c)
                end
            end
        end
    end)

    for _, folder in ipairs(searchFolders) do
        for _, model in pairs(folder:GetChildren()) do
            if model:IsA("Model") and model.Parent and not Players:GetPlayerFromCharacter(model) and model ~= LocalPlayer.Character then
                local guid = model:GetAttribute("EnemyGuid") or tostring(model)
                if not addedGuids[guid] then
                    local isAlive = true
                    if model:GetAttribute("Died") == true then isAlive = false end
                    local hum = model:FindFirstChildWhichIsA("Humanoid")
                    if hum and hum.Health <= 0 then isAlive = false end

                    local ent = guid and EnemyManager and EnemyManager.enemyEntitys and EnemyManager.enemyEntitys[guid]
                    if ent and ent.data and ent.data.hp and ent.data.hp <= 0 then isAlive = false end
                    if ent and (ent.isLive == false or ent.isDeathEffectPlayed == true) then isAlive = false end

                    if isAlive then
                        local primary = model.PrimaryPart 
                            or model:FindFirstChild("HumanoidRootPart") 
                            or model:FindFirstChild("Torso") 
                            or model:FindFirstChild("UpperTorso") 
                            or model:FindFirstChild("Head") 
                            or model:FindFirstChildWhichIsA("BasePart")
                        if primary then
                            if not model.PrimaryPart then model.PrimaryPart = primary end
                            local hp = (ent and ent.data and ent.data.hp) or (hum and hum.Health) or 100
                            local maxHp = (ent and ent.data and ent.data.maxHp) or (hum and hum.MaxHealth) or hp
                            local lvl = (ent and ent.data and ent.data.enemyLevel) or 1
                            addedGuids[guid] = true
                            table.insert(list, {
                                guid = guid,
                                entity = ent,
                                model = model,
                                hp = hp,
                                maxHp = maxHp,
                                level = lvl,
                                name = model.Name,
                                pos = primary.Position
                            })
                        end
                    end
                end
            end
        end
    end

    return list
end

-- ฟังก์ชันค้นหามอนในเรด (รองรับเรดปกติ, อีเว้นท์ และหอคอย Ascension)
findTargetRaidEnemy = function()
    local curMapCfg = getCurrentMapConfig()
    local curMapId = MapManager and MapManager.currentMapData and MapManager.currentMapData.mapSlotInfo and MapManager.currentMapData.mapSlotInfo.mapId
    local isAsc = (curMapCfg and curMapCfg.isAscension)
        or (raidTypeIndex == 2 or raidTypeIndex == 3)
        or (curMapId == 50302)
        or (RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.mapId == 50302)

    -- หากหน้าต่างจบเรด (Settlement / Defeat) แสดงอยู่แล้วจริงๆ เท่านั้น ถึงจะหยุดเล็งบอส
    if isRaidSettlementVisible() then
        return nil, nil, false
    end

    -- 1. ค้นหาจาก EnemyManager.enemyEntitys ก่อน (รวดเร็วและแม่นยำที่สุด 100%)
    if EnemyManager and EnemyManager.enemyEntitys then
        local currentRaidLvl = (RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.currentLevel) or 1
        local highestFloorMob = nil
        local highestFloorEnt = nil
        local currentFloorMob = nil
        local currentFloorEnt = nil
        local maxLvl = -1

        for guid, ent in pairs(EnemyManager.enemyEntitys) do
            local char = ent and (ent.character or ent.model or ent.entityModel)
            if char and char.Parent then
                if ent.data and ent.data.hp and ent.data.hp <= 0 then
                    continue
                end
                if ent.isLive == false or ent.isDeathEffectPlayed == true then
                    continue
                end
                if char:GetAttribute("Died") == true then
                    continue
                end
                local hum = char:FindFirstChildWhichIsA("Humanoid")
                if hum and hum.Health <= 0 then
                    continue
                end
                local primary = char.PrimaryPart 
                    or char:FindFirstChild("HumanoidRootPart") 
                    or char:FindFirstChild("Torso") 
                    or char:FindFirstChild("UpperTorso") 
                    or char:FindFirstChild("Head") 
                    or char:FindFirstChildWhichIsA("BasePart")
                if primary then
                    if not char.PrimaryPart then char.PrimaryPart = primary end
                    local eLevel = (ent.data and ent.data.enemyLevel) or 1

                    if isAsc then
                        -- ใน Ascension Tower มีบอสตัวเดียวเสมอ ลุยทันที 100%
                        return char, ent, true
                    end

                    local name = char.Name:lower()
                    local isExplicitBoss = (eLevel == 99 
                        or name:find("boss") ~= nil 
                        or name:find("vampire") ~= nil 
                        or name:find("monarch") ~= nil 
                        or name:find("ashborn") ~= nil
                        or name:find("baran") ~= nil
                        or name:find("grendal") ~= nil
                        or name:find("demon") ~= nil
                        or name:find("dominion") ~= nil)

                    if isExplicitBoss then
                        return char, ent, true
                    end

                    if eLevel == currentRaidLvl then
                        currentFloorMob = char
                        currentFloorEnt = ent
                    end

                    if eLevel > maxLvl then
                        maxLvl = eLevel
                        highestFloorMob = char
                        highestFloorEnt = ent
                    end
                end
            end
        end

        if currentFloorMob then
            return currentFloorMob, currentFloorEnt, false
        end
        if highestFloorMob then
            return highestFloorMob, highestFloorEnt, (maxLvl == 99)
        end
    end

    -- 2. Fallback: ค้นหาจากโฟลเดอร์มอนสเตอร์ใน Workspace & Map
    local searchFolders = {}
    for _, fName in ipairs({ "Enemys", "RaidsEnemys", "Enemies", "RaidsEnemies", "RaidEnemys", "RaidEnemies", "Monsters", "Bosses" }) do
        local f = Workspace:FindFirstChild(fName)
        if f then table.insert(searchFolders, f) end
    end

    pcall(function()
        if MapManager and MapManager.currentMapData and MapManager.currentMapData.instance and MapManager.currentMapData.instance.Map then
            local mapObj = MapManager.currentMapData.instance.Map
            for _, c in pairs(mapObj:GetChildren()) do
                local cn = c.Name:lower()
                if cn:find("enemy") or cn:find("raid") or cn:find("mob") or cn:find("boss") then
                    local already = false
                    for _, sf in ipairs(searchFolders) do if sf == c then already = true break end end
                    if not already then table.insert(searchFolders, c) end
                end
            end
        end
    end)

    local highestMob = nil
    local highestEnt = nil
    local maxLvl = -1

    for _, folder in ipairs(searchFolders) do
        for _, enemyModel in pairs(folder:GetChildren()) do
            if enemyModel:IsA("Model") and enemyModel.Parent then
                local primary = enemyModel.PrimaryPart 
                    or enemyModel:FindFirstChild("HumanoidRootPart") 
                    or enemyModel:FindFirstChild("Torso") 
                    or enemyModel:FindFirstChild("UpperTorso") 
                    or enemyModel:FindFirstChild("Head") 
                    or enemyModel:FindFirstChildWhichIsA("BasePart")
                if primary then
                    if not enemyModel.PrimaryPart then
                        enemyModel.PrimaryPart = primary
                    end

                    local guid = enemyModel:GetAttribute("EnemyGuid")
                    local ent = guid and EnemyManager and EnemyManager.enemyEntitys and EnemyManager.enemyEntitys[guid]

                    local isAlive = true
                    local eLevel = 1
                    if ent and ent.data then
                        if ent.data.hp and ent.data.hp <= 0 then
                            isAlive = false
                        end
                        if ent.isLive == false or ent.isDeathEffectPlayed == true then
                            isAlive = false
                        end
                        eLevel = ent.data.enemyLevel or 1
                    end

                    if enemyModel:GetAttribute("Died") == true then
                        isAlive = false
                    end

                    local hum = enemyModel:FindFirstChildWhichIsA("Humanoid")
                    if hum and hum.Health <= 0 then
                        isAlive = false
                    end

                    if isAlive and enemyModel.Parent then
                        if isAsc then
                            return enemyModel, ent, true
                        end

                        local name = enemyModel.Name:lower()
                        local isExplicitBoss = (eLevel == 99 
                            or name:find("boss") ~= nil 
                            or name:find("vampire") ~= nil 
                            or name:find("monarch") ~= nil 
                            or name:find("ashborn") ~= nil 
                            or name:find("baran") ~= nil 
                            or name:find("grendal") ~= nil 
                            or name:find("demon") ~= nil 
                            or name:find("dominion") ~= nil)

                        if isExplicitBoss then
                            return enemyModel, ent, true
                        end

                        if eLevel > maxLvl then
                            maxLvl = eLevel
                            highestMob = enemyModel
                            highestEnt = ent
                        end
                    end
                end
            end
        end
    end

    if highestMob then
        return highestMob, highestEnt, (maxLvl == 99)
    end

    -- 3. Fallback สำหรับหอคอย Ascension โดยเฉพาะ: สแกน Model ใน Workspace โดยตรง ป้องกันหลุดทุกกรณี 100%
    if isAsc then
        for _, obj in pairs(Workspace:GetChildren()) do
            if obj:IsA("Model") and obj.Parent and not Players:GetPlayerFromCharacter(obj) and obj ~= LocalPlayer.Character then
                local guid = obj:GetAttribute("EnemyGuid")
                local hasEnemyAttr = (guid ~= nil) or (obj:GetAttribute("EnemyId") ~= nil) or (obj:GetAttribute("EnemyType") ~= nil)
                local name = obj.Name:lower()
                local isBossName = name:find("boss") or name:find("baran") or name:find("grendal") or name:find("vampire") 
                    or name:find("monarch") or name:find("demon") or name:find("dominion") or name:find("ashborn") 
                    or name:find("tower") or name:find("asc") or name:find("king") or name:find("lord")

                if hasEnemyAttr or isBossName then
                    local primary = obj.PrimaryPart or obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChildWhichIsA("BasePart")
                    local hum = obj:FindFirstChildWhichIsA("Humanoid")
                    if primary and (not hum or hum.Health > 0) and obj:GetAttribute("Died") ~= true then
                        local ent = guid and EnemyManager and EnemyManager.enemyEntitys and EnemyManager.enemyEntitys[guid]
                        return obj, ent, true
                    end
                end
            end
        end
    end

    return nil, nil, false
end

-- ฟังก์ชันค้นหากล่องสมบัติในเรด (ปลอดภัย 100% ไม่จับมั่วโดนเงาหรือโมเดลอื่น)
findChestInRaid = function()
    if RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.chest and RaidsManager.raidsMapInfo.chest.Parent then
        return RaidsManager.raidsMapInfo.chest
    end
    for _, obj in pairs(Workspace:GetChildren()) do
        if obj:IsA("Model") then
            local n = obj.Name:lower()
            if n:find("chest") or n:find("enchantchest") or n:find("rewardchest") then
                return obj
            end
        end
    end
    return nil
end

local function getActiveRaidIdForMap(mapCfg)
    if not mapCfg then return nil end
    if RaidsManager and RaidsManager.currentRaidInfos then
        for _, info in pairs(RaidsManager.currentRaidInfos) do
            local rId = tonumber(info.raidId)
            local mId = tonumber(info.mapId)
            if rId and mId == mapCfg.mapId then
                if mapCfg.isEvent then
                    if rId == mapCfg.eventRaidId then return rId end
                elseif mapCfg.validRaidMin and mapCfg.validRaidMax then
                    if rId >= mapCfg.validRaidMin and rId <= mapCfg.validRaidMax then
                        return rId
                    end
                elseif mapCfg.baseId then
                    if rId >= (mapCfg.baseId + 1) and rId <= (mapCfg.baseId + 10) then
                        return rId
                    end
                end
            end
        end
    end
    return nil
end

local STATE_FILE = "arise_bot_state.json"

local function saveBotState(isAutoResume)
    local state = {
        autoResume = isAutoResume or false,
        raidTypeIndex = raidTypeIndex,
        selectedNormalIndex = selectedNormalIndex,
        selectedAscIndex = selectedAscIndex,
        autoRejoinIndex = autoRejoinIndex,
        selectedNormalTiers = selectedNormalTiers,
        selectedAscTiers = selectedAscTiers,
        farmFilterIndex = farmFilterIndex,
        combatGroundMode = combatGroundMode,
        autoStartOnJoin = autoStartOnJoin,
        hideDropsEnabled = hideDropsEnabled,
        hideDamageEnabled = OPT.hideDamageEnabled,
        hideSkillEffectsEnabled = OPT.hideSkillEffectsEnabled,
        boss1PctAlertEnabled = (BossAlert and BossAlert.enabled == true),
        dbAutoCollectEnabled = (OPT and OPT.db and OPT.db.autoLoop == true),
        ascQueueAllowMapRune = (OPT and OPT.ascQueue and OPT.ascQueue.allowMapRune == true),
        ascQueueTargets = (OPT and OPT.ascQueue and OPT.ascQueue.targets) or nil,
        ascQueueGained = (OPT and OPT.ascQueue and OPT.ascQueue.gained) or nil,
        ascQueueLastBag = (OPT and OPT.ascQueue and OPT.ascQueue.lastBag) or nil,
        ascQueueSessionBaseId = (OPT and OPT.ascQueue and OPT.ascQueue.sessionBaseId) or nil,
        sbSpeedIndex = (OPT and OPT.sb and OPT.sb.speedIndex) or 1,
        quirkTypeIndex = quirkTypeIndex,
        quirkSlotIndex = quirkSlotIndex,
        quirkSpeedIndex = quirkSpeedIndex,
        quirkPresetIndex = quirkPresetIndex,
        quirkCustomTargets = quirkCustomTargets,
        timestamp = os.time()
    }
    _G.ariseBotState = state
    pcall(function()
        if writefile then
            writefile(STATE_FILE, HttpService:JSONEncode(state))
        end
    end)
end

local function loadBotState()
    local state = nil
    pcall(function()
        if readfile and isfile and isfile(STATE_FILE) then
            local content = readfile(STATE_FILE)
            state = HttpService:JSONDecode(content)
        end
    end)
    if not state and _G.ariseBotState then
        state = _G.ariseBotState
    end
    if state then
        if state.raidTypeIndex then
            local rt = tonumber(state.raidTypeIndex) or 1
            if rt < 1 or rt > 3 then rt = 1 end
            raidTypeIndex = rt
        end
        if state.selectedNormalIndex then selectedNormalIndex = state.selectedNormalIndex end
        if state.selectedAscIndex then selectedAscIndex = state.selectedAscIndex end
        if state.autoRejoinIndex then autoRejoinIndex = state.autoRejoinIndex end
        if state.selectedNormalTiers then selectedNormalTiers = state.selectedNormalTiers end
        if state.selectedAscTiers then selectedAscTiers = state.selectedAscTiers end
        if state.farmFilterIndex then farmFilterIndex = state.farmFilterIndex end
        if state.combatGroundMode ~= nil then combatGroundMode = state.combatGroundMode end
        if state.autoStartOnJoin ~= nil then autoStartOnJoin = state.autoStartOnJoin end
        if state.hideDropsEnabled ~= nil then 
            hideDropsEnabled = state.hideDropsEnabled 
            if hideDropsEnabled then
                task.defer(applyDropVisibility)
                task.defer(dismissAllRewardPopups)
            end
        end
        if state.hideDamageEnabled ~= nil then
            OPT.hideDamageEnabled = (state.hideDamageEnabled == true)
        end
        if state.hideSkillEffectsEnabled ~= nil then
            OPT.hideSkillEffectsEnabled = (state.hideSkillEffectsEnabled == true)
        end
        if state.boss1PctAlertEnabled ~= nil and BossAlert then
            BossAlert.enabled = (state.boss1PctAlertEnabled == true)
        end
        if state.dbAutoCollectEnabled ~= nil and OPT and OPT.db then
            OPT.db.autoLoop = (state.dbAutoCollectEnabled == true)
        end
        if OPT and OPT.ascQueue then
            if state.ascQueueEnabled == true and raidTypeIndex == 2 then
                raidTypeIndex = 3
            end
            if state.ascQueueAllowMapRune ~= nil then
                OPT.ascQueue.allowMapRune = (state.ascQueueAllowMapRune == true)
            end
            if type(state.ascQueueTargets) == "table" then
                for g = 1, 10 do
                    local v = state.ascQueueTargets[g] or state.ascQueueTargets[tostring(g)]
                    if tonumber(v) then
                        OPT.ascQueue.targets[g] = math.max(0, math.floor(tonumber(v)))
                    end
                end
            end
            if tonumber(state.ascQueueSessionBaseId) then
                OPT.ascQueue.sessionBaseId = tonumber(state.ascQueueSessionBaseId)
            end
            if type(state.ascQueueGained) == "table" then
                for g = 1, 10 do
                    local v = state.ascQueueGained[g] or state.ascQueueGained[tostring(g)]
                    if tonumber(v) then
                        OPT.ascQueue.gained[g] = math.max(0, math.floor(tonumber(v)))
                    end
                end
            end
            if type(state.ascQueueLastBag) == "table" then
                OPT.ascQueue.lastBag = {}
                for g = 1, 10 do
                    local v = state.ascQueueLastBag[g] or state.ascQueueLastBag[tostring(g)]
                    if tonumber(v) then
                        OPT.ascQueue.lastBag[g] = math.max(0, math.floor(tonumber(v)))
                    end
                end
            end
        end
        if OPT and OPT.sb and tonumber(state.sbSpeedIndex) then
            local si = math.floor(tonumber(state.sbSpeedIndex))
            if si >= 1 and si <= #OPT.sb.speeds then
                OPT.sb.speedIndex = si
            end
        end
        if state.quirkTypeIndex then quirkTypeIndex = state.quirkTypeIndex end
        if state.quirkSlotIndex then quirkSlotIndex = state.quirkSlotIndex end
        if state.quirkSpeedIndex then quirkSpeedIndex = state.quirkSpeedIndex end
        if state.quirkPresetIndex then quirkPresetIndex = state.quirkPresetIndex end
        if state.quirkCustomTargets then quirkCustomTargets = state.quirkCustomTargets end

        local wasAutoResume = false
        if state.timestamp and (os.time() - state.timestamp < 3600) then
            wasAutoResume = (state.autoResume == true)
        end

        pcall(function()
            state.autoResume = false
            if writefile then
                writefile(STATE_FILE, HttpService:JSONEncode(state))
            end
        end)

        return wasAutoResume
    end
    return false
end

local function queueScriptReload()
    local reloadCmd = [[
        task.wait(2)
        if isfile and isfile("autoexec/arise_hub.lua") then return end
    ]]
    pcall(function()
        if queue_on_teleport then
            queue_on_teleport(reloadCmd)
        elseif syn and syn.queue_on_teleport then
            syn.queue_on_teleport(reloadCmd)
        end
    end)
end

local isReconnecting = false
local function handleDisconnect(reason)
    if isReconnecting then return end
    isReconnecting = true

    task.spawn(function()
        print("[Auto-Reconnect] Triggered: " .. tostring(reason))
        if isRaidRunning then
            saveBotState(true)
        end
        queueScriptReload()

        local CoreGui = game:GetService("CoreGui")
        local promptOverlay = CoreGui:FindFirstChild("RobloxPromptGui") and CoreGui.RobloxPromptGui:FindFirstChild("promptOverlay")
        local errorPrompt = promptOverlay and promptOverlay:FindFirstChild("ErrorPrompt")
        local messageArea = errorPrompt and errorPrompt:FindFirstChild("MessageArea", true)
        local errText = messageArea and messageArea:FindFirstChildOfClass("TextLabel")

        -- รอ 12 วินาทีเพื่อให้ Roblox Backend เคลียร์ session เก่าจนหมด (แก้ Error 267 100%)
        for sec = 12, 1, -1 do
            if errText then
                errText.Text = string.format("La sesión se está cerrando / Desconectado.\nReconectando automáticamente en %d segundos...", sec)
            end
            task.wait(1)
        end

        if errText then
            errText.Text = "Reconectando ahora..."
        end

        pcall(function()
            if game.PrivateServerId and game.PrivateServerId ~= "" then
                local opts = Instance.new("TeleportOptions")
                opts.VipServerId = game.PrivateServerId
                TeleportService:TeleportAsync(game.PlaceId, {LocalPlayer}, opts)
            elseif game.JobId and game.JobId ~= "" and autoRejoinIndex == 2 then
                TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
            else
                TeleportService:Teleport(game.PlaceId, LocalPlayer)
            end
        end)

        task.wait(10)
        pcall(function()
            TeleportService:Teleport(game.PlaceId, LocalPlayer)
        end)
    end)
end

-- ดักจับ Disconnect / Error 267
pcall(function()
    local GuiService = game:GetService("GuiService")
    GuiService.ErrorMessageChanged:Connect(function(msg)
        if msg and msg ~= "" then
            handleDisconnect("ErrorMessageChanged: " .. tostring(msg))
        end
    end)
end)


task.spawn(function()
    pcall(function()
        local CoreGui = game:GetService("CoreGui")
        local promptGui = CoreGui:WaitForChild("RobloxPromptGui", 10)
        if promptGui then
            local overlay = promptGui:WaitForChild("promptOverlay", 10)
            if overlay then
                overlay.ChildAdded:Connect(function(child)
                    if child.Name == "ErrorPrompt" then
                        handleDisconnect("ChildAdded: ErrorPrompt")
                    end
                end)
                if overlay:FindFirstChild("ErrorPrompt") then
                    handleDisconnect("Existing ErrorPrompt")
                end
            end
        end
    end)
end)


-- ====================================================================
-- ฟังก์ชันวาปไปยังแมพเป้าหมายอย่างปลอดภัย (รองรับทั้งแมพปกติและดันเจี้ยนเรด)
-- ====================================================================
local function teleportToMap(targetMapId)
    ensureManagers()
    if MapManager and MapManager.currentMapData and MapManager.currentMapData.mapSlotInfo then
        local currentMapId = MapManager.currentMapData.mapSlotInfo.mapId
        if currentMapId and currentMapId >= 50001 and currentMapId <= 50030 and currentMapId ~= 50302 and currentMapId ~= 50403 and (currentMapId < 50100 or currentMapId > 50200) then
            lastMainMapId = currentMapId
        end

        local isInsideRaid = (currentMapId == 50302 or currentMapId == 50403 or (currentMapId >= 50100 and currentMapId <= 50200))
        if isInsideRaid and (not targetMapId or targetMapId == 0 or targetMapId == 50302 or targetMapId == 50403 or (targetMapId >= 50100 and targetMapId <= 50200)) then
            targetMapId = getSafeReturnMapId()
        end

        if currentMapId == targetMapId then return end

        -- หากอยู่ในเรด ส่งคำสั่งออกจากเรดทุกช่องทางและปิด UI สรุปผล
        local slotIdx = (RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.slotIndex)
            or (MapManager and MapManager.currentMapData and MapManager.currentMapData.mapSlotInfo and MapManager.currentMapData.mapSlotInfo.slotIndex)

        -- ตรวจสอบและซ่อมแซม fromMapId เพื่อป้องกัน QuitRaidMap ส่ง toMapId = 0 ไปยัง Server
        if RaidsManager and RaidsManager.raidsMapInfo then
            if not RaidsManager.raidsMapInfo.fromMapId or RaidsManager.raidsMapInfo.fromMapId == 0 or RaidsManager.raidsMapInfo.fromMapId == currentMapId then
                RaidsManager.raidsMapInfo.fromMapId = targetMapId
            end
        end

        dismissRaidSettlement()

        pcall(function()
            local fightPanel = UIManager and UIManager.panelDict and UIManager.panelDict[UIManager.UIPanelName.RaidsFightPanel]
            if fightPanel then
                if fightPanel.OnCloseBtnClick then
                    fightPanel:OnCloseBtnClick()
                elseif fightPanel.settlementFrame then
                    fightPanel.settlementFrame.Visible = false
                end
            end
        end)
        pcall(function()
            if RaidsManager and RaidsManager.QuitRaidMap and RaidsManager.raidsMapInfo then
                RaidsManager.QuitRaidMap()
            end
        end)
        pcall(function()
            if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.QuitRaidsMap then
                ProtocolManager.SendMessage(ProtocolManager.Protocols.QuitRaidsMap.Name, {
                    currentSlotIndex = slotIdx,
                    toMapId = targetMapId
                })
            end
        end)
        pcall(function()
            if Remotes and Remotes.QuitRaidsMap then
                Remotes.QuitRaidsMap:InvokeServer({
                    currentSlotIndex = slotIdx,
                    toMapId = targetMapId
                })
            end
        end)
        pcall(function()
            if UIManager and UIManager.HidePanel then
                UIManager.HidePanel(UIManager.UIPanelName.RaidsFightPanel)
            end
        end)
    end

    local sent = false
    if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.LocalPlayerTeleport then
        pcall(function()
            ProtocolManager.SendMessage(ProtocolManager.Protocols.LocalPlayerTeleport.Name, { mapId = targetMapId })
            sent = true
        end)
    end
    if not sent and Remotes and Remotes:FindFirstChild("LocalPlayerTeleport") then
        pcall(function()
            Remotes.LocalPlayerTeleport:FireServer({ mapId = targetMapId })
        end)
    end
end

_G.ariseVisitedServers = _G.ariseVisitedServers or {}

local function doPublicHop()
    if RaidStatusLabel then
        RaidStatusLabel.Text = "Buscando otro servidor público..."
    end
    task.wait(1)
    local hopped = false
    pcall(function()
        local url = "https://games.roblox.com/v1/games/" .. tostring(game.PlaceId) .. "/servers/Public?sortOrder=Desc&limit=100"
        local response = nil
        if game and game.HttpGet then
            pcall(function() response = game:HttpGet(url) end)
        end
        if not response and typeof(HttpGet) == "function" then
            pcall(function() response = HttpGet(url) end)
        end
        if not response and typeof(request) == "function" then
            pcall(function()
                local res = request({ Url = url, Method = "GET" })
                if res and res.Body then response = res.Body end
            end)
        end
        if not response and typeof(http_request) == "function" then
            pcall(function()
                local res = http_request({ Url = url, Method = "GET" })
                if res and res.Body then response = res.Body end
            end)
        end

        if response then
            local data = HttpService:JSONDecode(response)
            if data and data.data then
                local candidates = {}
                for _, srv in ipairs(data.data) do
                    if type(srv) == "table" and srv.id and srv.id ~= game.JobId and not _G.ariseVisitedServers[srv.id] and srv.playing and srv.maxPlayers and srv.playing < srv.maxPlayers then
                        table.insert(candidates, srv.id)
                    end
                end
                -- หากเข้าเกือบครบทุกห้องแล้ว ให้ล้างประวัติแล้วเลือกห้องใหม่
                if #candidates == 0 then
                    _G.ariseVisitedServers = {}
                    for _, srv in ipairs(data.data) do
                        if type(srv) == "table" and srv.id and srv.id ~= game.JobId and srv.playing and srv.maxPlayers and srv.playing < srv.maxPlayers then
                            table.insert(candidates, srv.id)
                        end
                    end
                end

                if #candidates > 0 then
                    local targetServer = candidates[math.random(1, #candidates)]
                    _G.ariseVisitedServers[targetServer] = os.time()
                    if RaidStatusLabel then RaidStatusLabel.Text = "Saltando a un nuevo servidor..." end
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, targetServer, LocalPlayer)
                    hopped = true
                    return
                end
            end
        end
    end)
    if not hopped then
        if RaidStatusLabel then RaidStatusLabel.Text = "Salto alternativo: emparejamiento aleatorio..." end
        pcall(function()
            TeleportService:Teleport(game.PlaceId, LocalPlayer)
        end)
    end
end

local function doRejoinOrHop()
    local mode = AUTO_REJOIN_MODES[autoRejoinIndex].mode
    if mode == "OFF" then return end

    saveBotState(true)
    queueScriptReload()

    if mode == "HOP" then
        doPublicHop()
    end
end



-- ====================================================================
-- GUI Interface (เวอร์ชันดั้งเดิม 100% - รองรับการคลิกทุกปุ่มบน Mac)
-- ====================================================================
pcall(function()
    if gethui and gethui():FindFirstChild("AriseCompleteHubGUI") then
        gethui().AriseCompleteHubGUI:Destroy()
    end
end)
pcall(function()
    local cg = game:GetService("CoreGui")
    if cg and cg:FindFirstChild("AriseCompleteHubGUI") then
        cg.AriseCompleteHubGUI:Destroy()
    end
end)
pcall(function()
    local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    if pg and pg:FindFirstChild("AriseCompleteHubGUI") then
        pg.AriseCompleteHubGUI:Destroy()
    end
end)

-- Limpiar una GUI vieja del mismo nombre (evita carteles de errores anteriores)
pcall(function()
    local plrGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
    for _, root in ipairs({ plrGui, game:GetService("CoreGui") }) do
        if root then
            for _, g in ipairs(root:GetChildren()) do
                if g:IsA("ScreenGui") and g.Name == "AriseCompleteHubGUI" then
                    g:Destroy()
                end
            end
        end
    end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "AriseCompleteHubGUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.DisplayOrder = 999999
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local targetParent = LocalPlayer:FindFirstChild("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5)
if not targetParent then
    pcall(function()
        if gethui then targetParent = gethui() end
    end)
end
if not targetParent then
    pcall(function()
        targetParent = game:GetService("CoreGui")
    end)
end
ScreenGui.Parent = targetParent

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 290, 0, 260)
MainFrame.Position = UDim2.new(0.72, 0, 0.22, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 8)

-- Header
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 30)
Header.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
Header.BorderSizePixel = 0
Header.Parent = MainFrame
Instance.new("UICorner", Header).CornerRadius = UDim.new(0, 8)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -44, 1, 0)
Title.Position = UDim2.new(0, 10, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "⚡ 7Z HUB"
Title.TextColor3 = Color3.fromRGB(255, 175, 0)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 13
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Header

do
    local minBtn = Instance.new("TextButton")
    minBtn.Size = UDim2.new(0, 24, 0, 22)
    minBtn.Position = UDim2.new(1, -28, 0, 4)
    minBtn.BackgroundColor3 = Color3.fromRGB(36, 38, 48)
    minBtn.Text = "—"
    minBtn.TextColor3 = Color3.fromRGB(235, 215, 150)
    minBtn.Font = Enum.Font.GothamBold
    minBtn.TextSize = 13
    minBtn.Parent = Header
    Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 5)
    OPT.MinimizeBtn = minBtn
end

-- TabBar (5 Tabs)
local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -16, 0, 26)
TabBar.Position = UDim2.new(0, 8, 0, 34)
TabBar.BackgroundTransparency = 1
TabBar.Parent = MainFrame

local TabRaidBtn = Instance.new("TextButton")
TabRaidBtn.Size = UDim2.new(0.188, 0, 1, 0)
TabRaidBtn.Position = UDim2.new(0, 0, 0, 0)
TabRaidBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 58)
TabRaidBtn.Text = "⚔️ Incursión"
TabRaidBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
TabRaidBtn.Font = Enum.Font.GothamBold
TabRaidBtn.TextSize = 10
TabRaidBtn.Parent = TabBar
Instance.new("UICorner", TabRaidBtn).CornerRadius = UDim.new(0, 5)

local TabFarmBtn = Instance.new("TextButton")
TabFarmBtn.Size = UDim2.new(0.188, 0, 1, 0)
TabFarmBtn.Position = UDim2.new(0.203, 0, 0, 0)
TabFarmBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
TabFarmBtn.Text = "🌍 Granja"
TabFarmBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
TabFarmBtn.Font = Enum.Font.GothamBold
TabFarmBtn.TextSize = 10
TabFarmBtn.Parent = TabBar
Instance.new("UICorner", TabFarmBtn).CornerRadius = UDim.new(0, 5)

local TabQuirkBtn = Instance.new("TextButton")
TabQuirkBtn.Size = UDim2.new(0.188, 0, 1, 0)
TabQuirkBtn.Position = UDim2.new(0.406, 0, 0, 0)
TabQuirkBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
TabQuirkBtn.Text = "🔮 Tirada"
TabQuirkBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
TabQuirkBtn.Font = Enum.Font.GothamBold
TabQuirkBtn.TextSize = 10
TabQuirkBtn.Parent = TabBar
Instance.new("UICorner", TabQuirkBtn).CornerRadius = UDim.new(0, 5)

local TabSettingBtn = Instance.new("TextButton")
TabSettingBtn.Size = UDim2.new(0.188, 0, 1, 0)
TabSettingBtn.Position = UDim2.new(0.609, 0, 0, 0)
TabSettingBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
TabSettingBtn.Text = "⚙️ Ajustes"
TabSettingBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
TabSettingBtn.Font = Enum.Font.GothamBold
TabSettingBtn.TextSize = 10
TabSettingBtn.Parent = TabBar
Instance.new("UICorner", TabSettingBtn).CornerRadius = UDim.new(0, 5)

local TabInfoBtn = Instance.new("TextButton")
TabInfoBtn.Size = UDim2.new(0.188, 0, 1, 0)
TabInfoBtn.Position = UDim2.new(0.812, 0, 0, 0)
TabInfoBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
TabInfoBtn.Text = "ℹ️ Info"
TabInfoBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
TabInfoBtn.Font = Enum.Font.GothamBold
TabInfoBtn.TextSize = 10
TabInfoBtn.Parent = TabBar
Instance.new("UICorner", TabInfoBtn).CornerRadius = UDim.new(0, 5)

-- ====================================================================
-- TAB 1: RAID PAGE
-- ====================================================================
local PageRaid = Instance.new("Frame")
PageRaid.Size = UDim2.new(1, -16, 0, 180)
PageRaid.Position = UDim2.new(0, 8, 0, 66)
PageRaid.BackgroundTransparency = 1
PageRaid.Visible = true
PageRaid.Parent = MainFrame

TypeSelector = Instance.new("TextButton")
TypeSelector.Size = UDim2.new(1, 0, 0, 24)
TypeSelector.Position = UDim2.new(0, 0, 0, 0)
TypeSelector.BackgroundColor3 = Color3.fromRGB(35, 42, 55)
TypeSelector.Text = "Modo: ⚔️ Incursión normal"
TypeSelector.TextColor3 = Color3.fromRGB(100, 210, 255)
TypeSelector.Font = Enum.Font.GothamBold
TypeSelector.TextSize = 11
TypeSelector.Parent = PageRaid
Instance.new("UICorner", TypeSelector).CornerRadius = UDim.new(0, 5)

MapSelector = Instance.new("TextButton")
MapSelector.Size = UDim2.new(1, 0, 0, 24)
MapSelector.Position = UDim2.new(0, 0, 0, 28)
MapSelector.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
MapSelector.Text = "Mapa: 21,Ciudad maldita"
MapSelector.TextColor3 = Color3.fromRGB(100, 210, 255)
MapSelector.Font = Enum.Font.GothamBold
MapSelector.TextSize = 11
MapSelector.Parent = PageRaid
Instance.new("UICorner", MapSelector).CornerRadius = UDim.new(0, 5)

TierSelector = Instance.new("TextButton")
TierSelector.Size = UDim2.new(1, 0, 0, 24)
TierSelector.Position = UDim2.new(0, 0, 0, 56)
TierSelector.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
TierSelector.Text = "Nivel: Detección automática"
TierSelector.TextColor3 = Color3.fromRGB(255, 215, 0)
TierSelector.Font = Enum.Font.GothamBold
TierSelector.TextSize = 10
TierSelector.Parent = PageRaid
Instance.new("UICorner", TierSelector).CornerRadius = UDim.new(0, 5)

RaidStatusLabel = Instance.new("TextLabel")
RaidStatusLabel.Size = UDim2.new(1, 0, 0, 20)
RaidStatusLabel.Position = UDim2.new(0, 0, 0, 84)
RaidStatusLabel.BackgroundTransparency = 1
RaidStatusLabel.Text = "Estado: Inactivo"
RaidStatusLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
RaidStatusLabel.Font = Enum.Font.Gotham
RaidStatusLabel.TextSize = 10
RaidStatusLabel.Parent = PageRaid

ToggleRaidBtn = Instance.new("TextButton")
ToggleRaidBtn.Size = UDim2.new(1, 0, 0, 36)
ToggleRaidBtn.Position = UDim2.new(0, 0, 0, 108)
ToggleRaidBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
ToggleRaidBtn.Text = "INICIAR INCURSIÓN AUTO"
ToggleRaidBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ToggleRaidBtn.Font = Enum.Font.GothamBold
ToggleRaidBtn.TextSize = 12
ToggleRaidBtn.Parent = PageRaid
Instance.new("UICorner", ToggleRaidBtn).CornerRadius = UDim.new(0, 6)

do
    local AQ = OPT.ascQueue
    local cBtn = Instance.new("TextButton")
    cBtn.Size = UDim2.new(0.73, 0, 0, 22)
    cBtn.Position = UDim2.new(0, 0, 0, 50)
    cBtn.BackgroundColor3 = Color3.fromRGB(48, 38, 72)
    cBtn.Text = "📝 Elegir objetivo / Runas de mapa"
    cBtn.TextColor3 = Color3.fromRGB(235, 210, 255)
    cBtn.Font = Enum.Font.GothamBold
    cBtn.TextSize = 10
    cBtn.TextTruncate = Enum.TextTruncate.AtEnd
    cBtn.Visible = false
    cBtn.Parent = PageRaid
    Instance.new("UICorner", cBtn).CornerRadius = UDim.new(0, 5)
    AQ.ConfigBtn = cBtn

    local rstBtn = Instance.new("TextButton")
    rstBtn.Size = UDim2.new(0.25, 0, 0, 22)
    rstBtn.Position = UDim2.new(0.75, 0, 0, 50)
    rstBtn.BackgroundColor3 = Color3.fromRGB(62, 36, 44)
    rstBtn.Text = "🔁 Reiniciar 0"
    rstBtn.TextColor3 = Color3.fromRGB(255, 190, 190)
    rstBtn.Font = Enum.Font.GothamBold
    rstBtn.TextSize = 9
    rstBtn.Visible = false
    rstBtn.Parent = PageRaid
    Instance.new("UICorner", rstBtn).CornerRadius = UDim.new(0, 5)
    AQ.ResetBtn = rstBtn

    local pBox = Instance.new("TextLabel")
    pBox.Size = UDim2.new(1, 0, 0, 44)
    pBox.Position = UDim2.new(0, 0, 0, 75)
    pBox.BackgroundColor3 = Color3.fromRGB(16, 16, 24)
    pBox.BorderSizePixel = 0
    pBox.RichText = true
    pBox.TextWrapped = true
    pBox.Text = "Sin objetivo: pulsa 📝 Elegir objetivo / Runas arriba"
    pBox.TextColor3 = Color3.fromRGB(200, 205, 225)
    pBox.Font = Enum.Font.GothamBold
    pBox.TextSize = 9
    pBox.LineHeight = 1.08
    pBox.TextXAlignment = Enum.TextXAlignment.Left
    pBox.TextYAlignment = Enum.TextYAlignment.Center
    pBox.Visible = false
    pBox.Parent = PageRaid
    Instance.new("UICorner", pBox).CornerRadius = UDim.new(0, 5)
    local pStroke = Instance.new("UIStroke", pBox)
    pStroke.Color = Color3.fromRGB(78, 56, 115)
    pStroke.Thickness = 1
    local pPad = Instance.new("UIPadding", pBox)
    pPad.PaddingTop = UDim.new(0, 3)
    pPad.PaddingBottom = UDim.new(0, 3)
    pPad.PaddingLeft = UDim.new(0, 6)
    pPad.PaddingRight = UDim.new(0, 6)
    AQ.ProgressBox = pBox

    local rSum = Instance.new("TextLabel")
    rSum.Size = UDim2.new(1, 0, 0, 15)
    rSum.Position = UDim2.new(0, 0, 0, 165)
    rSum.BackgroundColor3 = Color3.fromRGB(24, 22, 34)
    rSum.BorderSizePixel = 0
    rSum.Text = "⬇️Abajo: -- | ⬆️Arriba: -- | 🗺️Runas mapa: NO"
    rSum.TextColor3 = Color3.fromRGB(185, 215, 245)
    rSum.Font = Enum.Font.GothamBold
    rSum.TextSize = 9
    rSum.Visible = false
    rSum.Parent = PageRaid
    Instance.new("UICorner", rSum).CornerRadius = UDim.new(0, 4)
    AQ.RuneSummaryLbl = rSum

    local modal = Instance.new("Frame")
    modal.Name = "AscGoalModal"
    modal.Size = UDim2.new(0, 292, 0, 268)
    modal.Position = UDim2.new(0.5, -146, 0.5, -134)
    modal.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
    modal.BorderSizePixel = 1
    modal.BorderColor3 = Color3.fromRGB(110, 85, 155)
    modal.Visible = false
    modal.ZIndex = 25
    modal.Active = true
    modal.Draggable = true
    modal.Parent = ScreenGui
    Instance.new("UICorner", modal).CornerRadius = UDim.new(0, 8)
    AQ.Modal = modal

    local mTitle = Instance.new("TextLabel")
    mTitle.Size = UDim2.new(1, -16, 0, 18)
    mTitle.Position = UDim2.new(0, 8, 0, 6)
    mTitle.BackgroundTransparency = 1
    mTitle.Text = "🎯 Cola de ascensión (recoge la primera puerta que aparezca | cuenta 0/objetivo)"
    mTitle.TextColor3 = Color3.fromRGB(255, 210, 95)
    mTitle.Font = Enum.Font.GothamBold
    mTitle.TextSize = 10
    mTitle.ZIndex = 26
    mTitle.Parent = modal

    local mRune = Instance.new("TextLabel")
    mRune.Size = UDim2.new(1, -16, 0, 14)
    mRune.Position = UDim2.new(0, 8, 0, 25)
    mRune.BackgroundTransparency = 1
    mRune.Text = "Runas: ⬇️Abajo x-- | ⬆️Arriba x--"
    mRune.TextColor3 = Color3.fromRGB(175, 215, 245)
    mRune.Font = Enum.Font.Gotham
    mRune.TextSize = 9
    mRune.ZIndex = 26
    mRune.Parent = modal
    AQ.ModalRuneLbl = mRune

    local topBar = Instance.new("Frame")
    topBar.Size = UDim2.new(1, -16, 0, 22)
    topBar.Position = UDim2.new(0, 8, 0, 42)
    topBar.BackgroundTransparency = 1
    topBar.ZIndex = 26
    topBar.Parent = modal

    local clrBtn = Instance.new("TextButton")
    clrBtn.Size = UDim2.new(0.28, 0, 1, 0)
    clrBtn.Position = UDim2.new(0, 0, 0, 0)
    clrBtn.BackgroundColor3 = Color3.fromRGB(65, 35, 35)
    clrBtn.Text = "🔄 Clear"
    clrBtn.TextColor3 = Color3.fromRGB(255, 160, 160)
    clrBtn.Font = Enum.Font.GothamBold
    clrBtn.TextSize = 9
    clrBtn.ZIndex = 26
    clrBtn.Parent = topBar
    Instance.new("UICorner", clrBtn).CornerRadius = UDim.new(0, 4)

    local all10Btn = Instance.new("TextButton")
    all10Btn.Size = UDim2.new(0.28, 0, 1, 0)
    all10Btn.Position = UDim2.new(0.30, 0, 0, 0)
    all10Btn.BackgroundColor3 = Color3.fromRGB(45, 55, 80)
    all10Btn.Text = "📦 All=10"
    all10Btn.TextColor3 = Color3.fromRGB(190, 225, 255)
    all10Btn.Font = Enum.Font.GothamBold
    all10Btn.TextSize = 9
    all10Btn.ZIndex = 26
    all10Btn.Parent = topBar
    Instance.new("UICorner", all10Btn).CornerRadius = UDim.new(0, 4)

    local mapRuneBtn = Instance.new("TextButton")
    mapRuneBtn.Size = UDim2.new(0.40, 0, 1, 0)
    mapRuneBtn.Position = UDim2.new(0.60, 0, 0, 0)
    mapRuneBtn.BackgroundColor3 = Color3.fromRGB(38, 38, 50)
    mapRuneBtn.Text = "🗺️ Runas de mapa: NO"
    mapRuneBtn.TextColor3 = Color3.fromRGB(185, 185, 195)
    mapRuneBtn.Font = Enum.Font.GothamBold
    mapRuneBtn.TextSize = 9
    mapRuneBtn.ZIndex = 26
    mapRuneBtn.Parent = topBar
    Instance.new("UICorner", mapRuneBtn).CornerRadius = UDim.new(0, 4)
    AQ.ModalMapRuneBtn = mapRuneBtn

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -16, 0, 164)
    scroll.Position = UDim2.new(0, 8, 0, 68)
    scroll.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 3
    scroll.CanvasSize = UDim2.new(0, 0, 0, 262)
    scroll.ZIndex = 26
    scroll.Parent = modal
    Instance.new("UICorner", scroll).CornerRadius = UDim.new(0, 6)

    local matNames = {
        { grade = 1, tier = "E",  mat = "M+" },
        { grade = 2, tier = "D",  mat = "GM" },
        { grade = 3, tier = "C",  mat = "MM" },
        { grade = 4, tier = "B",  mat = "M++" },
        { grade = 5, tier = "A",  mat = "XM" },
        { grade = 6, tier = "S",  mat = "GOD" },
        { grade = 7, tier = "SS", mat = "ULT" },
        { grade = 8, tier = "G",  mat = "OMG" },
        { grade = 9, tier = "N",  mat = "ARC" },
        { grade = 10, tier = "M", mat = "Ω" },
    }
    AQ.MAT_INFO = matNames

    for idx, info in ipairs(matNames) do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -8, 0, 24)
        row.Position = UDim2.new(0, 4, 0, (idx - 1) * 26 + 2)
        row.BackgroundColor3 = Color3.fromRGB(24, 24, 32)
        row.BorderSizePixel = 0
        row.ZIndex = 27
        row.Parent = scroll
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 4)

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(0.50, 0, 1, 0)
        lbl.Position = UDim2.new(0, 5, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = string.format("%s [%s] 0/0 (hay:0)", info.mat, info.tier)
        lbl.TextColor3 = Color3.fromRGB(185, 185, 195)
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 9
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.TextTruncate = Enum.TextTruncate.AtEnd
        lbl.ZIndex = 28
        lbl.Parent = row

        local function makeStepBtn(txt, xScale, wScale, delta, bgCol)
            local b = Instance.new("TextButton")
            b.Size = UDim2.new(wScale, 0, 0, 18)
            b.Position = UDim2.new(xScale, 0, 0, 3)
            b.BackgroundColor3 = bgCol
            b.Text = txt
            b.TextColor3 = Color3.fromRGB(245, 245, 250)
            b.Font = Enum.Font.GothamBold
            b.TextSize = 9
            b.ZIndex = 28
            b.Parent = row
            Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
            b.MouseButton1Click:Connect(function()
                local cur = tonumber(AQ.targets[idx]) or 0
                AQ.targets[idx] = math.max(0, cur + delta)
                if AQ.refreshModal then AQ.refreshModal() end
                if AQ.updateBtnVisuals then AQ.updateBtnVisuals() end
                saveBotState(isRaidRunning)
            end)
        end

        makeStepBtn("-1",  0.51, 0.11, -1, Color3.fromRGB(70, 38, 42))
        makeStepBtn("+1",  0.63, 0.11,  1, Color3.fromRGB(38, 68, 48))
        makeStepBtn("+5",  0.75, 0.11,  5, Color3.fromRGB(40, 62, 85))
        makeStepBtn("+10", 0.87, 0.12, 10, Color3.fromRGB(68, 52, 95))

        AQ.ModalRows[idx] = { row = row, lbl = lbl }
    end

    local doneBtn = Instance.new("TextButton")
    doneBtn.Size = UDim2.new(1, -16, 0, 24)
    doneBtn.Position = UDim2.new(0, 8, 0, 238)
    doneBtn.BackgroundColor3 = Color3.fromRGB(45, 120, 55)
    doneBtn.Text = "LISTO (cerrar)"
    doneBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    doneBtn.Font = Enum.Font.GothamBold
    doneBtn.TextSize = 10
    doneBtn.ZIndex = 26
    doneBtn.Parent = modal
    Instance.new("UICorner", doneBtn).CornerRadius = UDim.new(0, 5)
    doneBtn.MouseButton1Click:Connect(function()
        modal.Visible = false
    end)

    clrBtn.MouseButton1Click:Connect(function()
        for g = 1, 10 do AQ.targets[g] = 0 end
        if AQ.resetSession then AQ.resetSession() end
        if AQ.refreshModal then AQ.refreshModal() end
        if AQ.updateBtnVisuals then AQ.updateBtnVisuals() end
        saveBotState(isRaidRunning)
    end)

    all10Btn.MouseButton1Click:Connect(function()
        for g = 1, 10 do AQ.targets[g] = 10 end
        if AQ.refreshModal then AQ.refreshModal() end
        if AQ.updateBtnVisuals then AQ.updateBtnVisuals() end
        saveBotState(isRaidRunning)
    end)

    mapRuneBtn.MouseButton1Click:Connect(function()
        AQ.allowMapRune = not AQ.allowMapRune
        if AQ.refreshModal then AQ.refreshModal() end
        if AQ.updateBtnVisuals then AQ.updateBtnVisuals() end
        saveBotState(isRaidRunning)
    end)
end

-- ====================================================================
-- TAB 2: FARM MAP PAGE (กวาดล้างมอนสเตอร์ทั้งแมพ)
-- ====================================================================
local PageFarm = Instance.new("ScrollingFrame")
PageFarm.Size = UDim2.new(1, -16, 0, 180)
PageFarm.Position = UDim2.new(0, 8, 0, 66)
PageFarm.BackgroundTransparency = 1
PageFarm.BorderSizePixel = 0
PageFarm.ScrollBarThickness = 3
PageFarm.CanvasSize = UDim2.new(0, 0, 0, 640)
PageFarm.Visible = false
PageFarm.Parent = MainFrame

local FarmFilterBtn = Instance.new("TextButton")
FarmFilterBtn.Size = UDim2.new(1, -6, 0, 26)
FarmFilterBtn.Position = UDim2.new(0, 0, 0, 0)
FarmFilterBtn.BackgroundColor3 = Color3.fromRGB(35, 45, 55)
FarmFilterBtn.Text = "Objetivo: Todos los monstruos"
FarmFilterBtn.TextColor3 = Color3.fromRGB(110, 220, 160)
FarmFilterBtn.Font = Enum.Font.GothamBold
FarmFilterBtn.TextSize = 11
FarmFilterBtn.Parent = PageFarm
Instance.new("UICorner", FarmFilterBtn).CornerRadius = UDim.new(0, 5)

local MobCountLabel = Instance.new("TextLabel")
MobCountLabel.Size = UDim2.new(1, -6, 0, 20)
MobCountLabel.Position = UDim2.new(0, 0, 0, 30)
MobCountLabel.BackgroundTransparency = 1
MobCountLabel.Text = "Monstruos vivos en el mapa: --"
MobCountLabel.TextColor3 = Color3.fromRGB(255, 200, 100)
MobCountLabel.Font = Enum.Font.Gotham
MobCountLabel.TextSize = 10
MobCountLabel.Parent = PageFarm

FarmStatusLabel = Instance.new("TextLabel")
FarmStatusLabel.Size = UDim2.new(1, -6, 0, 20)
FarmStatusLabel.Position = UDim2.new(0, 0, 0, 54)
FarmStatusLabel.BackgroundTransparency = 1
FarmStatusLabel.Text = "Estado: Inactivo"
FarmStatusLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
FarmStatusLabel.Font = Enum.Font.Gotham
FarmStatusLabel.TextSize = 10
FarmStatusLabel.Parent = PageFarm

ToggleFarmBtn = Instance.new("TextButton")
ToggleFarmBtn.Size = UDim2.new(1, -6, 0, 36)
ToggleFarmBtn.Position = UDim2.new(0, 0, 0, 82)
ToggleFarmBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
ToggleFarmBtn.Text = "INICIAR FARMEO DE MAPAS"
ToggleFarmBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ToggleFarmBtn.Font = Enum.Font.GothamBold
ToggleFarmBtn.TextSize = 12
ToggleFarmBtn.Parent = PageFarm
Instance.new("UICorner", ToggleFarmBtn).CornerRadius = UDim.new(0, 6)

do
    local SB = OPT.sb
    local div = Instance.new("Frame")
    div.Size = UDim2.new(1, -6, 0, 1)
    div.Position = UDim2.new(0, 0, 0, 124)
    div.BackgroundColor3 = Color3.fromRGB(55, 55, 75)
    div.BorderSizePixel = 0
    div.Parent = PageFarm

    local hdr = Instance.new("TextLabel")
    hdr.Size = UDim2.new(1, -6, 0, 16)
    hdr.Position = UDim2.new(0, 0, 0, 128)
    hdr.BackgroundTransparency = 1
    hdr.Text = "⚡ Skill Bug"
    hdr.TextColor3 = Color3.fromRGB(255, 205, 95)
    hdr.Font = Enum.Font.GothamBold
    hdr.TextSize = 10
    hdr.TextXAlignment = Enum.TextXAlignment.Left
    hdr.Parent = PageFarm

    local lock1 = Instance.new("TextButton")
    lock1.Size = UDim2.new(1, -6, 0, 24)
    lock1.Position = UDim2.new(0, 0, 0, 147)
    lock1.BackgroundColor3 = Color3.fromRGB(32, 42, 60)
    lock1.Text = "🎯 Objetivo: Auto (más cercano)"
    lock1.TextColor3 = Color3.fromRGB(160, 215, 255)
    lock1.Font = Enum.Font.GothamBold
    lock1.TextSize = 10
    lock1.TextTruncate = Enum.TextTruncate.AtEnd
    lock1.Parent = PageFarm
    Instance.new("UICorner", lock1).CornerRadius = UDim.new(0, 5)
    SB.Lock1Btn = lock1

    local speedBtn = Instance.new("TextButton")
    speedBtn.Size = UDim2.new(1, -6, 0, 22)
    speedBtn.Position = UDim2.new(0, 0, 0, 175)
    speedBtn.BackgroundColor3 = Color3.fromRGB(36, 38, 48)
    speedBtn.Text = "⚡ Velocidad: RÁPIDA (0.12s)"
    speedBtn.TextColor3 = Color3.fromRGB(255, 220, 130)
    speedBtn.Font = Enum.Font.GothamBold
    speedBtn.TextSize = 10
    speedBtn.Parent = PageFarm
    Instance.new("UICorner", speedBtn).CornerRadius = UDim.new(0, 5)
    SB.SpeedBtn = speedBtn

    local sbStat = Instance.new("TextLabel")
    sbStat.Size = UDim2.new(1, -6, 0, 16)
    sbStat.Position = UDim2.new(0, 0, 0, 200)
    sbStat.BackgroundTransparency = 1
    sbStat.Text = "Skill Bug: Idle"
    sbStat.TextColor3 = Color3.fromRGB(190, 200, 215)
    sbStat.Font = Enum.Font.Gotham
    sbStat.TextSize = 9
    sbStat.TextTruncate = Enum.TextTruncate.AtEnd
    sbStat.Parent = PageFarm
    SB.StatusLabel = sbStat

    local sbToggle = Instance.new("TextButton")
    sbToggle.Size = UDim2.new(1, -6, 0, 32)
    sbToggle.Position = UDim2.new(0, 0, 0, 218)
    sbToggle.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
    sbToggle.Text = "START SKILL BUG"
    sbToggle.TextColor3 = Color3.fromRGB(255, 255, 255)
    sbToggle.Font = Enum.Font.GothamBold
    sbToggle.TextSize = 11
    sbToggle.Parent = PageFarm
    Instance.new("UICorner", sbToggle).CornerRadius = UDim.new(0, 6)
    SB.ToggleBtn = sbToggle

    local em = Instance.new("Frame")
    em.Size = UDim2.new(0, 280, 0, 250)
    em.Position = UDim2.new(0.5, -140, 0.5, -125)
    em.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
    em.BorderSizePixel = 1
    em.BorderColor3 = Color3.fromRGB(80, 125, 180)
    em.Visible = false
    em.ZIndex = 25
    em.Active = true
    em.Draggable = true
    em.Parent = ScreenGui
    Instance.new("UICorner", em).CornerRadius = UDim.new(0, 8)
    SB.EnemyModal = em

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -16, 0, 20)
    title.Position = UDim2.new(0, 8, 0, 6)
    title.BackgroundTransparency = 1
    title.Text = "🎯 Elegir objetivo para atacar (Skill Bug)"
    title.TextColor3 = Color3.fromRGB(130, 210, 255)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 11
    title.ZIndex = 26
    title.Parent = em
    SB.ModalTitle = title

    local sub = Instance.new("TextLabel")
    sub.Size = UDim2.new(1, -16, 0, 14)
    sub.Position = UDim2.new(0, 8, 0, 25)
    sub.BackgroundTransparency = 1
    sub.Text = "Elige el monstruo a atacar (pulsa Auto para elegir automáticamente)"
    sub.TextColor3 = Color3.fromRGB(170, 175, 195)
    sub.Font = Enum.Font.Gotham
    sub.TextSize = 9
    sub.ZIndex = 26
    sub.Parent = em

    local act = Instance.new("Frame")
    act.Size = UDim2.new(1, -16, 0, 22)
    act.Position = UDim2.new(0, 8, 0, 42)
    act.BackgroundTransparency = 1
    act.ZIndex = 26
    act.Parent = em

    local refBtn = Instance.new("TextButton")
    refBtn.Size = UDim2.new(0.32, 0, 1, 0)
    refBtn.Position = UDim2.new(0, 0, 0, 0)
    refBtn.BackgroundColor3 = Color3.fromRGB(38, 55, 78)
    refBtn.Text = "🔄 Refresh"
    refBtn.TextColor3 = Color3.fromRGB(160, 225, 255)
    refBtn.Font = Enum.Font.GothamBold
    refBtn.TextSize = 9
    refBtn.ZIndex = 26
    refBtn.Parent = act
    Instance.new("UICorner", refBtn).CornerRadius = UDim.new(0, 4)
    SB.ModalRefreshBtn = refBtn

    local autoBtn = Instance.new("TextButton")
    autoBtn.Size = UDim2.new(0.34, 0, 1, 0)
    autoBtn.Position = UDim2.new(0.34, 0, 0, 0)
    autoBtn.BackgroundColor3 = Color3.fromRGB(48, 45, 75)
    autoBtn.Text = "🤖 Auto"
    autoBtn.TextColor3 = Color3.fromRGB(220, 200, 255)
    autoBtn.Font = Enum.Font.GothamBold
    autoBtn.TextSize = 9
    autoBtn.ZIndex = 26
    autoBtn.Parent = act
    Instance.new("UICorner", autoBtn).CornerRadius = UDim.new(0, 4)
    SB.ModalAutoBtn = autoBtn

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0.30, 0, 1, 0)
    closeBtn.Position = UDim2.new(0.70, 0, 0, 0)
    closeBtn.BackgroundColor3 = Color3.fromRGB(70, 35, 40)
    closeBtn.Text = "✖ Cerrar"
    closeBtn.TextColor3 = Color3.fromRGB(255, 190, 190)
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 9
    closeBtn.ZIndex = 26
    closeBtn.Parent = act
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 4)
    SB.ModalCloseBtn = closeBtn

    local sc = Instance.new("ScrollingFrame")
    sc.Size = UDim2.new(1, -16, 0, 174)
    sc.Position = UDim2.new(0, 8, 0, 68)
    sc.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
    sc.BorderSizePixel = 0
    sc.ScrollBarThickness = 3
    sc.ZIndex = 26
    sc.Parent = em
    Instance.new("UICorner", sc).CornerRadius = UDim.new(0, 6)
    SB.ModalScroll = sc
end

do
    local dbDiv = Instance.new("Frame")
    dbDiv.Size = UDim2.new(1, -6, 0, 1)
    dbDiv.Position = UDim2.new(0, 0, 0, 258)
    dbDiv.BackgroundColor3 = Color3.fromRGB(55, 55, 70)
    dbDiv.BorderSizePixel = 0
    dbDiv.Parent = PageFarm

    local dbHdr = Instance.new("TextLabel")
    dbHdr.Size = UDim2.new(1, -6, 0, 16)
    dbHdr.Position = UDim2.new(0, 0, 0, 263)
    dbHdr.BackgroundTransparency = 1
    dbHdr.Text = "🐉 Radar de Dragon Ball (7 esferas gratis)"
    dbHdr.TextColor3 = Color3.fromRGB(255, 200, 65)
    dbHdr.Font = Enum.Font.GothamBold
    dbHdr.TextSize = 10
    dbHdr.TextXAlignment = Enum.TextXAlignment.Left
    dbHdr.Parent = PageFarm

    local dbStat = Instance.new("TextLabel")
    dbStat.Size = UDim2.new(1, -6, 0, 16)
    dbStat.Position = UDim2.new(0, 0, 0, 280)
    dbStat.BackgroundTransparency = 1
    dbStat.Text = "Radar: pulsa Escanear para buscar las 7 esferas"
    dbStat.TextColor3 = Color3.fromRGB(190, 225, 255)
    dbStat.Font = Enum.Font.Gotham
    dbStat.TextSize = 9
    dbStat.TextXAlignment = Enum.TextXAlignment.Left
    dbStat.TextTruncate = Enum.TextTruncate.AtEnd
    dbStat.Parent = PageFarm
    OPT.db.StatusLabel = dbStat

    local dbBox = Instance.new("Frame")
    dbBox.Size = UDim2.new(1, -6, 0, 74)
    dbBox.Position = UDim2.new(0, 0, 0, 298)
    dbBox.BackgroundColor3 = Color3.fromRGB(24, 26, 35)
    dbBox.BorderSizePixel = 0
    dbBox.Parent = PageFarm
    Instance.new("UICorner", dbBox).CornerRadius = UDim.new(0, 5)

    local dbList = Instance.new("TextLabel")
    dbList.Size = UDim2.new(1, -10, 1, -6)
    dbList.Position = UDim2.new(0, 5, 0, 3)
    dbList.BackgroundTransparency = 1
    dbList.Text = "• Aún no escaneado (pulsa 🔍 Escanear radar)"
    dbList.TextColor3 = Color3.fromRGB(235, 235, 240)
    dbList.Font = Enum.Font.Gotham
    dbList.TextSize = 9
    dbList.TextWrapped = true
    dbList.TextXAlignment = Enum.TextXAlignment.Left
    dbList.TextYAlignment = Enum.TextYAlignment.Top
    dbList.Parent = dbBox
    OPT.db.ListLabel = dbList

    local dbScan = Instance.new("TextButton")
    dbScan.Size = UDim2.new(0.47, 0, 0, 26)
    dbScan.Position = UDim2.new(0, 0, 0, 377)
    dbScan.BackgroundColor3 = Color3.fromRGB(40, 60, 90)
    dbScan.Text = "🔍 Escanear radar"
    dbScan.TextColor3 = Color3.fromRGB(210, 235, 255)
    dbScan.Font = Enum.Font.GothamBold
    dbScan.TextSize = 10
    dbScan.Parent = PageFarm
    Instance.new("UICorner", dbScan).CornerRadius = UDim.new(0, 5)
    OPT.db.ScanBtn = dbScan

    local dbCollect = Instance.new("TextButton")
    dbCollect.Size = UDim2.new(0.50, -6, 0, 26)
    dbCollect.Position = UDim2.new(0.50, 0, 0, 377)
    dbCollect.BackgroundColor3 = Color3.fromRGB(210, 120, 30)
    dbCollect.Text = "🚀 Recoger todo automáticamente"
    dbCollect.TextColor3 = Color3.fromRGB(255, 255, 255)
    dbCollect.Font = Enum.Font.GothamBold
    dbCollect.TextSize = 10
    dbCollect.Parent = PageFarm
    Instance.new("UICorner", dbCollect).CornerRadius = UDim.new(0, 5)
    OPT.db.CollectBtn = dbCollect

    local dbAuto = Instance.new("TextButton")
    dbAuto.Size = UDim2.new(1, -6, 0, 26)
    dbAuto.Position = UDim2.new(0, 0, 0, 408)
    dbAuto.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    dbAuto.Text = "♻️ Recolección automática: DESACTIVADA (manual)"
    dbAuto.TextColor3 = Color3.fromRGB(180, 180, 180)
    dbAuto.Font = Enum.Font.GothamBold
    dbAuto.TextSize = 10
    dbAuto.Parent = PageFarm
    Instance.new("UICorner", dbAuto).CornerRadius = UDim.new(0, 5)
    OPT.db.AutoBtn = dbAuto
end

-- ====================================================================
-- TAB 3: QUIRK AUTO-REROLL PAGE (สุ่ม Quirk อัตโนมัติ & ล็อคเป้าหมาย)
-- ====================================================================
local PageQuirk = Instance.new("ScrollingFrame")
PageQuirk.Size = UDim2.new(1, -16, 0, 180)
PageQuirk.Position = UDim2.new(0, 8, 0, 66)
PageQuirk.BackgroundTransparency = 1
PageQuirk.BorderSizePixel = 0
PageQuirk.ScrollBarThickness = 3
PageQuirk.CanvasSize = UDim2.new(0, 0, 0, 235)
PageQuirk.Visible = false
PageQuirk.Parent = MainFrame

local QuirkTypeBtn = Instance.new("TextButton")
QuirkTypeBtn.Size = UDim2.new(1, -6, 0, 24)
QuirkTypeBtn.Position = UDim2.new(0, 0, 0, 0)
QuirkTypeBtn.BackgroundColor3 = Color3.fromRGB(45, 35, 60)
QuirkTypeBtn.Text = "🔮 Modo: 👤 Rasgo de héroe"
QuirkTypeBtn.TextColor3 = Color3.fromRGB(220, 170, 255)
QuirkTypeBtn.Font = Enum.Font.GothamBold
QuirkTypeBtn.TextSize = 10
QuirkTypeBtn.Parent = PageQuirk
Instance.new("UICorner", QuirkTypeBtn).CornerRadius = UDim.new(0, 5)

local QuirkSlotBtn = Instance.new("TextButton")
QuirkSlotBtn.Size = UDim2.new(1, -6, 0, 24)
QuirkSlotBtn.Position = UDim2.new(0, 0, 0, 28)
QuirkSlotBtn.BackgroundColor3 = Color3.fromRGB(35, 45, 60)
QuirkSlotBtn.Text = "📍 Ranura: Ranura 1 (Núcleo rojo)"
QuirkSlotBtn.TextColor3 = Color3.fromRGB(150, 210, 255)
QuirkSlotBtn.Font = Enum.Font.GothamBold
QuirkSlotBtn.TextSize = 10
QuirkSlotBtn.Parent = PageQuirk
Instance.new("UICorner", QuirkSlotBtn).CornerRadius = UDim.new(0, 5)

local QuirkHeroLabel = Instance.new("TextLabel")
QuirkHeroLabel.Size = UDim2.new(1, -6, 0, 16)
QuirkHeroLabel.Position = UDim2.new(0, 0, 0, 56)
QuirkHeroLabel.BackgroundTransparency = 1
QuirkHeroLabel.Text = "Héroe: Comprobando... | Rasgo actual: Ninguno"
QuirkHeroLabel.TextColor3 = Color3.fromRGB(200, 200, 220)
QuirkHeroLabel.Font = Enum.Font.Gotham
QuirkHeroLabel.TextSize = 9
QuirkHeroLabel.TextXAlignment = Enum.TextXAlignment.Left
QuirkHeroLabel.Parent = PageQuirk

local QuirkCoreLabel = Instance.new("TextLabel")
QuirkCoreLabel.Size = UDim2.new(1, -6, 0, 16)
QuirkCoreLabel.Position = UDim2.new(0, 0, 0, 74)
QuirkCoreLabel.BackgroundTransparency = 1
QuirkCoreLabel.Text = "Núcleos disponibles: Núcleo rojo x0"
QuirkCoreLabel.TextColor3 = Color3.fromRGB(255, 200, 100)
QuirkCoreLabel.Font = Enum.Font.Gotham
QuirkCoreLabel.TextSize = 9
QuirkCoreLabel.TextXAlignment = Enum.TextXAlignment.Left
QuirkCoreLabel.Parent = PageQuirk

local QuirkPresetBtn = Instance.new("TextButton")
QuirkPresetBtn.Size = UDim2.new(1, -6, 0, 24)
QuirkPresetBtn.Position = UDim2.new(0, 0, 0, 94)
QuirkPresetBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 35)
QuirkPresetBtn.Text = "🎯 Objetivo: 🌟 Solo mítico (Q5+)"
QuirkPresetBtn.TextColor3 = Color3.fromRGB(255, 215, 100)
QuirkPresetBtn.Font = Enum.Font.GothamBold
QuirkPresetBtn.TextSize = 10
QuirkPresetBtn.Parent = PageQuirk
Instance.new("UICorner", QuirkPresetBtn).CornerRadius = UDim.new(0, 5)

local QuirkPickTargetBtn = Instance.new("TextButton")
QuirkPickTargetBtn.Size = UDim2.new(1, -6, 0, 24)
QuirkPickTargetBtn.Position = UDim2.new(0, 0, 0, 122)
QuirkPickTargetBtn.BackgroundColor3 = Color3.fromRGB(35, 40, 55)
QuirkPickTargetBtn.Text = "📝 Elegir / fijar rasgos específicos"
QuirkPickTargetBtn.TextColor3 = Color3.fromRGB(180, 200, 255)
QuirkPickTargetBtn.Font = Enum.Font.GothamBold
QuirkPickTargetBtn.TextSize = 10
QuirkPickTargetBtn.Parent = PageQuirk
Instance.new("UICorner", QuirkPickTargetBtn).CornerRadius = UDim.new(0, 5)

local QuirkSpeedBtn = Instance.new("TextButton")
QuirkSpeedBtn.Size = UDim2.new(1, -6, 0, 24)
QuirkSpeedBtn.Position = UDim2.new(0, 0, 0, 150)
QuirkSpeedBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
QuirkSpeedBtn.Text = "⚡ Velocidad: RÁPIDA (0.15s)"
QuirkSpeedBtn.TextColor3 = Color3.fromRGB(200, 200, 200)
QuirkSpeedBtn.Font = Enum.Font.GothamBold
QuirkSpeedBtn.TextSize = 10
QuirkSpeedBtn.Parent = PageQuirk
Instance.new("UICorner", QuirkSpeedBtn).CornerRadius = UDim.new(0, 5)

local QuirkStatusLabel = Instance.new("TextLabel")
QuirkStatusLabel.Size = UDim2.new(1, -6, 0, 18)
QuirkStatusLabel.Position = UDim2.new(0, 0, 0, 178)
QuirkStatusLabel.BackgroundTransparency = 1
QuirkStatusLabel.Text = "Estado: Inactivo"
QuirkStatusLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
QuirkStatusLabel.Font = Enum.Font.Gotham
QuirkStatusLabel.TextSize = 10
QuirkStatusLabel.TextXAlignment = Enum.TextXAlignment.Left
QuirkStatusLabel.Parent = PageQuirk

local ToggleQuirkBtn = Instance.new("TextButton")
ToggleQuirkBtn.Size = UDim2.new(1, -6, 0, 30)
ToggleQuirkBtn.Position = UDim2.new(0, 0, 0, 200)
ToggleQuirkBtn.BackgroundColor3 = Color3.fromRGB(50, 180, 50)
ToggleQuirkBtn.Text = "INICIAR REROLL AUTO"
ToggleQuirkBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ToggleQuirkBtn.Font = Enum.Font.GothamBold
ToggleQuirkBtn.TextSize = 11
ToggleQuirkBtn.Parent = PageQuirk
Instance.new("UICorner", ToggleQuirkBtn).CornerRadius = UDim.new(0, 6)

-- ====================================================================
-- TAB 4: SETTINGS PAGE
-- ====================================================================
local PageSettings = Instance.new("ScrollingFrame")
PageSettings.Size = UDim2.new(1, -16, 0, 180)
PageSettings.Position = UDim2.new(0, 8, 0, 66)
PageSettings.BackgroundTransparency = 1
PageSettings.BorderSizePixel = 0
PageSettings.ScrollBarThickness = 3
PageSettings.CanvasSize = UDim2.new(0, 0, 0, 306)
PageSettings.Visible = false
PageSettings.Parent = MainFrame

local CombatModeBtn = Instance.new("TextButton")
CombatModeBtn.Size = UDim2.new(1, -6, 0, 26)
CombatModeBtn.Position = UDim2.new(0, 0, 0, 0)
CombatModeBtn.BackgroundColor3 = Color3.fromRGB(35, 60, 35)
CombatModeBtn.Text = "Estilo de combate: SUELO (normal)"
CombatModeBtn.TextColor3 = Color3.fromRGB(120, 255, 120)
CombatModeBtn.Font = Enum.Font.GothamBold
CombatModeBtn.TextSize = 10
CombatModeBtn.Parent = PageSettings
Instance.new("UICorner", CombatModeBtn).CornerRadius = UDim.new(0, 5)

local AntiAfkBtn = Instance.new("TextButton")
AntiAfkBtn.Size = UDim2.new(1, -6, 0, 26)
AntiAfkBtn.Position = UDim2.new(0, 0, 0, 30)
AntiAfkBtn.BackgroundColor3 = Color3.fromRGB(35, 60, 35)
AntiAfkBtn.Text = "Anti-AFK: ACTIVADO (SÍ)"
AntiAfkBtn.TextColor3 = Color3.fromRGB(120, 255, 120)
AntiAfkBtn.Font = Enum.Font.GothamBold
AntiAfkBtn.TextSize = 10
AntiAfkBtn.Parent = PageSettings
Instance.new("UICorner", AntiAfkBtn).CornerRadius = UDim.new(0, 5)

local BossPriorityBtn = Instance.new("TextButton")
BossPriorityBtn.Size = UDim2.new(1, -6, 0, 26)
BossPriorityBtn.Position = UDim2.new(0, 0, 0, 60)
BossPriorityBtn.BackgroundColor3 = Color3.fromRGB(35, 60, 35)
BossPriorityBtn.Text = "Prioridad de jefe (Nv.99): SÍ"
BossPriorityBtn.TextColor3 = Color3.fromRGB(120, 255, 120)
BossPriorityBtn.Font = Enum.Font.GothamBold
BossPriorityBtn.TextSize = 10
BossPriorityBtn.Parent = PageSettings
Instance.new("UICorner", BossPriorityBtn).CornerRadius = UDim.new(0, 5)

local AutoRejoinBtn = Instance.new("TextButton")
AutoRejoinBtn.Size = UDim2.new(1, -6, 0, 26)
AutoRejoinBtn.Position = UDim2.new(0, 0, 0, 90)
AutoRejoinBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
AutoRejoinBtn.Text = "Reunión automática: NO (esperar en el servidor)"
AutoRejoinBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
AutoRejoinBtn.Font = Enum.Font.GothamBold
AutoRejoinBtn.TextSize = 10
AutoRejoinBtn.Parent = PageSettings
Instance.new("UICorner", AutoRejoinBtn).CornerRadius = UDim.new(0, 5)

local AutoStartBtn = Instance.new("TextButton")
AutoStartBtn.Size = UDim2.new(1, -6, 0, 26)
AutoStartBtn.Position = UDim2.new(0, 0, 0, 120)
AutoStartBtn.BackgroundColor3 = Color3.fromRGB(35, 60, 40)
AutoStartBtn.Text = "Inicio automático al entrar: ACTIVADO (SÍ)"
AutoStartBtn.TextColor3 = Color3.fromRGB(120, 255, 150)
AutoStartBtn.Font = Enum.Font.GothamBold
AutoStartBtn.TextSize = 10
AutoStartBtn.Parent = PageSettings
Instance.new("UICorner", AutoStartBtn).CornerRadius = UDim.new(0, 5)

local HideDropsBtn = Instance.new("TextButton")
HideDropsBtn.Size = UDim2.new(1, -6, 0, 26)
HideDropsBtn.Position = UDim2.new(0, 0, 0, 150)
HideDropsBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
HideDropsBtn.Text = "Ocultar botín: DESACTIVADO (NO - mostrar)"
HideDropsBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
HideDropsBtn.Font = Enum.Font.GothamBold
HideDropsBtn.TextSize = 10
HideDropsBtn.Parent = PageSettings
Instance.new("UICorner", HideDropsBtn).CornerRadius = UDim.new(0, 5)

do
    local hdBtn = Instance.new("TextButton")
    hdBtn.Size = UDim2.new(1, -6, 0, 26)
    hdBtn.Position = UDim2.new(0, 0, 0, 180)
    hdBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    hdBtn.Text = "Ocultar daño: DESACTIVADO (NO - mostrar)"
    hdBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
    hdBtn.Font = Enum.Font.GothamBold
    hdBtn.TextSize = 10
    hdBtn.Parent = PageSettings
    Instance.new("UICorner", hdBtn).CornerRadius = UDim.new(0, 5)
    OPT.HideDamageBtn = hdBtn

    local hseBtn = Instance.new("TextButton")
    hseBtn.Size = UDim2.new(1, -6, 0, 26)
    hseBtn.Position = UDim2.new(0, 0, 0, 210)
    hseBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    hseBtn.Text = "Ocultar efectos: DESACTIVADO (NO - mostrar)"
    hseBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
    hseBtn.Font = Enum.Font.GothamBold
    hseBtn.TextSize = 10
    hseBtn.Parent = PageSettings
    Instance.new("UICorner", hseBtn).CornerRadius = UDim.new(0, 5)
    OPT.HideSkillEffectsBtn = hseBtn

    local alert1PctBtn = Instance.new("TextButton")
    alert1PctBtn.Size = UDim2.new(1, -6, 0, 26)
    alert1PctBtn.Position = UDim2.new(0, 0, 0, 240)
    alert1PctBtn.BackgroundColor3 = Color3.fromRGB(35, 60, 40)
    alert1PctBtn.Text = "Alerta de jefe 1%: ACTIVADA (SÍ - sobre la cabeza)"
    alert1PctBtn.TextColor3 = Color3.fromRGB(120, 255, 150)
    alert1PctBtn.Font = Enum.Font.GothamBold
    alert1PctBtn.TextSize = 10
    alert1PctBtn.Parent = PageSettings
    Instance.new("UICorner", alert1PctBtn).CornerRadius = UDim.new(0, 5)
    BossAlert.Button = alert1PctBtn

    local codesBtn = Instance.new("TextButton")
    codesBtn.Size = UDim2.new(1, -6, 0, 26)
    codesBtn.Position = UDim2.new(0, 0, 0, 270)
    codesBtn.BackgroundColor3 = Color3.fromRGB(70, 52, 110)
    codesBtn.Text = "🎁 Canjear todos los códigos"
    codesBtn.TextColor3 = Color3.fromRGB(235, 220, 255)
    codesBtn.Font = Enum.Font.GothamBold
    codesBtn.TextSize = 10
    codesBtn.Parent = PageSettings
    Instance.new("UICorner", codesBtn).CornerRadius = UDim.new(0, 5)
    OPT.CodesBtn = codesBtn
end

-- ====================================================================
-- TAB 5: INFO PAGE
-- ====================================================================
local PageInfo = Instance.new("Frame")
PageInfo.Size = UDim2.new(1, -16, 0, 180)
PageInfo.Position = UDim2.new(0, 8, 0, 66)
PageInfo.BackgroundTransparency = 1
PageInfo.Visible = false
PageInfo.Parent = MainFrame

InfoText = Instance.new("TextLabel")
InfoText.Size = UDim2.new(1, 0, 1, 0)
InfoText.BackgroundTransparency = 1
InfoText.Text = "Incursiones ganadas: 0\nMonstruos eliminados: 0\nEstilo de combate: SUELO\nIra sin retardo: ACTIVADA (5 golpes)\nAnti-AFK: Activo 24/7"
InfoText.TextColor3 = Color3.fromRGB(200, 200, 200)
InfoText.Font = Enum.Font.Gotham
InfoText.TextSize = 10
InfoText.TextYAlignment = Enum.TextYAlignment.Top
InfoText.Parent = PageInfo

-- ====================================================================
-- MODAL: POPUP MULTI-TIER SELECTOR (เลือกหลายระดับพร้อมกัน เช่น [D], [B])
-- ====================================================================
TierModal = Instance.new("Frame")
TierModal.Size = UDim2.new(1, -16, 0, 184)
TierModal.Position = UDim2.new(0, 8, 0, 66)
TierModal.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
TierModal.BorderSizePixel = 0
TierModal.Visible = false
TierModal.Active = true
TierModal.ZIndex = 20
TierModal.Parent = MainFrame
Instance.new("UICorner", TierModal).CornerRadius = UDim.new(0, 8)

local ModalTitle = Instance.new("TextLabel")
ModalTitle.Size = UDim2.new(1, -16, 0, 22)
ModalTitle.Position = UDim2.new(0, 8, 0, 4)
ModalTitle.BackgroundTransparency = 1
ModalTitle.Text = "🎯 Elige niveles de incursión (puedes marcar varios, p. ej., D, B)"
ModalTitle.TextColor3 = Color3.fromRGB(255, 215, 0)
ModalTitle.Font = Enum.Font.GothamBold
ModalTitle.TextSize = 11
ModalTitle.TextXAlignment = Enum.TextXAlignment.Left
ModalTitle.ZIndex = 21
ModalTitle.Parent = TierModal

local tierButtons = {}

local function updateTierButtonVisuals()
    local defs = getCurrentTierDefinitions()
    local tiers = getCurrentSelectedTiers()
    for i = 1, 10 do
        local btn = tierButtons[i]
        if btn and defs[i] then
            btn.Text = defs[i].name
            if tiers[i] then
                btn.BackgroundColor3 = Color3.fromRGB(45, 140, 60)
                btn.TextColor3 = Color3.fromRGB(255, 255, 255)
            else
                btn.BackgroundColor3 = Color3.fromRGB(32, 32, 42)
                btn.TextColor3 = Color3.fromRGB(140, 140, 150)
            end
        end
    end
    TierSelector.Text = getSelectedTiersText()
    local curMap = getCurrentMapConfig()
    if curMap.isEvent then
        TierSelector.TextColor3 = Color3.fromRGB(180, 180, 180)
    else
        TierSelector.TextColor3 = Color3.fromRGB(255, 215, 0)
    end
end

local btnW, btnH = 48, 26
local startX, startY = 8, 30
local gapX, gapY = 5, 5

for i = 1, 10 do
    local row = (i <= 5) and 0 or 1
    local col = (i <= 5) and (i - 1) or (i - 6)

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, btnW, 0, btnH)
    btn.Position = UDim2.new(0, startX + col * (btnW + gapX), 0, startY + row * (btnH + gapY))
    btn.BackgroundColor3 = Color3.fromRGB(45, 140, 60)
    btn.Text = NORMAL_TIER_DEFINITIONS[i].name
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 10
    btn.ZIndex = 21
    btn.Parent = TierModal
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4)

    btn.MouseButton1Click:Connect(function()
        local tiers = getCurrentSelectedTiers()
        tiers[i] = not tiers[i]
        updateTierButtonVisuals()
        saveBotState(isRaidRunning)
    end)

    tierButtons[i] = btn
end

-- แถวล่าง: ปุ่ม Select All, Clear, Done
local SelectAllBtn = Instance.new("TextButton")
SelectAllBtn.Size = UDim2.new(0, 78, 0, 26)
SelectAllBtn.Position = UDim2.new(0, 8, 0, 96)
SelectAllBtn.BackgroundColor3 = Color3.fromRGB(40, 50, 70)
SelectAllBtn.Text = "Seleccionar todo"
SelectAllBtn.TextColor3 = Color3.fromRGB(140, 200, 255)
SelectAllBtn.Font = Enum.Font.GothamBold
SelectAllBtn.TextSize = 10
SelectAllBtn.ZIndex = 21
SelectAllBtn.Parent = TierModal
Instance.new("UICorner", SelectAllBtn).CornerRadius = UDim.new(0, 5)

SelectAllBtn.MouseButton1Click:Connect(function()
    local tiers = getCurrentSelectedTiers()
    for i = 1, 10 do tiers[i] = true end
    updateTierButtonVisuals()
    saveBotState(isRaidRunning)
end)

local ClearBtn = Instance.new("TextButton")
ClearBtn.Size = UDim2.new(0, 58, 0, 26)
ClearBtn.Position = UDim2.new(0, 91, 0, 96)
ClearBtn.BackgroundColor3 = Color3.fromRGB(50, 35, 35)
ClearBtn.Text = "Limpiar"
ClearBtn.TextColor3 = Color3.fromRGB(255, 140, 140)
ClearBtn.Font = Enum.Font.GothamBold
ClearBtn.TextSize = 10
ClearBtn.ZIndex = 21
ClearBtn.Parent = TierModal
Instance.new("UICorner", ClearBtn).CornerRadius = UDim.new(0, 5)

ClearBtn.MouseButton1Click:Connect(function()
    local tiers = getCurrentSelectedTiers()
    for i = 1, 10 do tiers[i] = false end
    updateTierButtonVisuals()
    saveBotState(isRaidRunning)
end)

local DoneBtn = Instance.new("TextButton")
DoneBtn.Size = UDim2.new(0, 112, 0, 26)
DoneBtn.Position = UDim2.new(0, 154, 0, 96)
DoneBtn.BackgroundColor3 = Color3.fromRGB(35, 120, 50)
DoneBtn.Text = "Listo"
DoneBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
DoneBtn.Font = Enum.Font.GothamBold
DoneBtn.TextSize = 10
DoneBtn.ZIndex = 21
DoneBtn.Parent = TierModal
Instance.new("UICorner", DoneBtn).CornerRadius = UDim.new(0, 5)

DoneBtn.MouseButton1Click:Connect(function()
    TierModal.Visible = false
end)

local SelectedSummary = Instance.new("TextLabel")
SelectedSummary.Size = UDim2.new(1, -16, 0, 48)
SelectedSummary.Position = UDim2.new(0, 8, 0, 128)
SelectedSummary.BackgroundTransparency = 1
SelectedSummary.Text = "💡 Marca los niveles deseados (p. ej., D, B). El sistema detectará y elegirá la puerta abierta automáticamente."
SelectedSummary.TextColor3 = Color3.fromRGB(170, 170, 180)
SelectedSummary.Font = Enum.Font.Gotham
SelectedSummary.TextSize = 9
SelectedSummary.TextWrapped = true
SelectedSummary.ZIndex = 21
SelectedSummary.Parent = TierModal

local function updateInfoStats()
    local cStyle = combatGroundMode and "SUELO" or "AIRE"
    local hDrops = hideDropsEnabled and "SÍ (ocultar)" or "NO (mostrar)"
    local hDmg = (OPT and OPT.hideDamageEnabled) and "SÍ (ocultar)" or "NO (mostrar)"
    local hVfx = (OPT and OPT.hideSkillEffectsEnabled) and "SÍ (ocultar)" or "NO (mostrar)"
    local bAlert = (BossAlert and BossAlert.enabled) and "ON" or "OFF"
    InfoText.Text = string.format("Incursiones ganadas: %d\nMonstruos eliminados: %d\nEstilo de combate: %s\nOcultar botín: %s | Daño: %s | Efectos: %s\nAlerta de jefe 1%%: %s | Anti-AFK: 24/7", raidWinCount, mobKillCount, cStyle, hDrops, hDmg, hVfx, bAlert)
end

-- ====================================================================
-- สลับหน้าแท็บ (Tab Switching)
-- ====================================================================

-- ====================================================================
-- MODAL: POPUP QUIRK TARGET SELECTOR (เลือกและล็อค Quirks เป้าหมาย)
-- ====================================================================
local QuirkTargetModal = Instance.new("Frame")
local QM = {}
QuirkTargetModal.Size = UDim2.new(0, 280, 0, 250)
QuirkTargetModal.Position = UDim2.new(0.5, -140, 0.5, -125)
QuirkTargetModal.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
QuirkTargetModal.BorderSizePixel = 1
QuirkTargetModal.BorderColor3 = Color3.fromRGB(90, 70, 130)
QuirkTargetModal.Visible = false
QuirkTargetModal.ZIndex = 25
QuirkTargetModal.Parent = ScreenGui
Instance.new("UICorner", QuirkTargetModal).CornerRadius = UDim.new(0, 8)

local QModalTitle = Instance.new("TextLabel")
QModalTitle.Size = UDim2.new(1, -16, 0, 20)
QModalTitle.Position = UDim2.new(0, 8, 0, 6)
QModalTitle.BackgroundTransparency = 1
QModalTitle.Text = "🎯 Seleccionar rasgos objetivo (autodetención)"
QModalTitle.TextColor3 = Color3.fromRGB(255, 215, 100)
QModalTitle.Font = Enum.Font.GothamBold
QModalTitle.TextSize = 11
QModalTitle.ZIndex = 26
QModalTitle.Parent = QuirkTargetModal

local QModalSub = Instance.new("TextLabel")
QModalSub.Size = UDim2.new(1, -16, 0, 14)
QModalSub.Position = UDim2.new(0, 8, 0, 26)
QModalSub.BackgroundTransparency = 1
QModalSub.Text = "💡 Girará rápido y se detendrá al obtener un rasgo seleccionado"
QModalSub.TextColor3 = Color3.fromRGB(170, 170, 190)
QModalSub.Font = Enum.Font.Gotham
QModalSub.TextSize = 9
QModalSub.ZIndex = 26
QModalSub.Parent = QuirkTargetModal

QM.ActionFrame = Instance.new("Frame")
QM.ActionFrame.Size = UDim2.new(1, -16, 0, 22)
QM.ActionFrame.Position = UDim2.new(0, 8, 0, 42)
QM.ActionFrame.BackgroundTransparency = 1
QM.ActionFrame.ZIndex = 26
QM.ActionFrame.Parent = QuirkTargetModal

QM.MythicBtn = Instance.new("TextButton")
QM.MythicBtn.Size = UDim2.new(0.24, 0, 1, 0)
QM.MythicBtn.Position = UDim2.new(0, 0, 0, 0)
QM.MythicBtn.BackgroundColor3 = Color3.fromRGB(60, 45, 25)
QM.MythicBtn.Text = "🌟 Q5+"
QM.MythicBtn.TextColor3 = Color3.fromRGB(255, 200, 80)
QM.MythicBtn.Font = Enum.Font.GothamBold
QM.MythicBtn.TextSize = 9
QM.MythicBtn.ZIndex = 26
QM.MythicBtn.Parent = QM.ActionFrame
Instance.new("UICorner", QM.MythicBtn).CornerRadius = UDim.new(0, 4)

QM.LegBtn = Instance.new("TextButton")
QM.LegBtn.Size = UDim2.new(0.24, 0, 1, 0)
QM.LegBtn.Position = UDim2.new(0.25, 0, 0, 0)
QM.LegBtn.BackgroundColor3 = Color3.fromRGB(50, 35, 60)
QM.LegBtn.Text = "✨ Q4+"
QM.LegBtn.TextColor3 = Color3.fromRGB(220, 160, 255)
QM.LegBtn.Font = Enum.Font.GothamBold
QM.LegBtn.TextSize = 9
QM.LegBtn.ZIndex = 26
QM.LegBtn.Parent = QM.ActionFrame
Instance.new("UICorner", QM.LegBtn).CornerRadius = UDim.new(0, 4)

QM.AllBtn = Instance.new("TextButton")
QM.AllBtn.Size = UDim2.new(0.24, 0, 1, 0)
QM.AllBtn.Position = UDim2.new(0.50, 0, 0, 0)
QM.AllBtn.BackgroundColor3 = Color3.fromRGB(35, 45, 35)
QM.AllBtn.Text = "Seleccionar todo"
QM.AllBtn.TextColor3 = Color3.fromRGB(150, 255, 150)
QM.AllBtn.Font = Enum.Font.GothamBold
QM.AllBtn.TextSize = 9
QM.AllBtn.ZIndex = 26
QM.AllBtn.Parent = QM.ActionFrame
Instance.new("UICorner", QM.AllBtn).CornerRadius = UDim.new(0, 4)

QM.ClearBtn = Instance.new("TextButton")
QM.ClearBtn.Size = UDim2.new(0.24, 0, 1, 0)
QM.ClearBtn.Position = UDim2.new(0.75, 0, 0, 0)
QM.ClearBtn.BackgroundColor3 = Color3.fromRGB(55, 35, 35)
QM.ClearBtn.Text = "Limpiar"
QM.ClearBtn.TextColor3 = Color3.fromRGB(255, 150, 150)
QM.ClearBtn.Font = Enum.Font.GothamBold
QM.ClearBtn.TextSize = 9
QM.ClearBtn.ZIndex = 26
QM.ClearBtn.Parent = QM.ActionFrame
Instance.new("UICorner", QM.ClearBtn).CornerRadius = UDim.new(0, 4)

QM.Scroll = Instance.new("ScrollingFrame")
QM.Scroll.Size = UDim2.new(1, -16, 0, 145)
QM.Scroll.Position = UDim2.new(0, 8, 0, 68)
QM.Scroll.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
QM.Scroll.BorderSizePixel = 0
QM.Scroll.ScrollBarThickness = 3
QM.Scroll.ZIndex = 26
QM.Scroll.Parent = QuirkTargetModal
Instance.new("UICorner", QM.Scroll).CornerRadius = UDim.new(0, 6)

QM.DoneBtn = Instance.new("TextButton")
QM.DoneBtn.Size = UDim2.new(1, -16, 0, 24)
QM.DoneBtn.Position = UDim2.new(0, 8, 0, 218)
QM.DoneBtn.BackgroundColor3 = Color3.fromRGB(50, 120, 50)
QM.DoneBtn.Text = "LISTO (guardar objetivo)"
QM.DoneBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
QM.DoneBtn.Font = Enum.Font.GothamBold
QM.DoneBtn.TextSize = 10
QM.DoneBtn.ZIndex = 26
QM.DoneBtn.Parent = QuirkTargetModal
Instance.new("UICorner", QM.DoneBtn).CornerRadius = UDim.new(0, 5)

QM.DoneBtn.MouseButton1Click:Connect(function()
    QuirkTargetModal.Visible = false
end)

local function switchTab(tabIndex)
    OPT.currentTab = tabIndex
    PageRaid.Visible = (tabIndex == 1)
    PageFarm.Visible = (tabIndex == 2)
    PageQuirk.Visible = (tabIndex == 3)
    PageSettings.Visible = (tabIndex == 4)
    PageInfo.Visible = (tabIndex == 5)
    TierModal.Visible = false
    QuirkTargetModal.Visible = false
    if OPT.ascQueue and OPT.ascQueue.Modal then OPT.ascQueue.Modal.Visible = false end
    if OPT.sb and OPT.sb.EnemyModal then OPT.sb.EnemyModal.Visible = false end

    local activeBg = Color3.fromRGB(50, 55, 75)
    local inactiveBg = Color3.fromRGB(30, 30, 38)
    local activeTxt = Color3.fromRGB(255, 255, 255)
    local inactiveTxt = Color3.fromRGB(180, 180, 180)

    TabRaidBtn.BackgroundColor3 = (tabIndex == 1) and activeBg or inactiveBg
    TabRaidBtn.TextColor3 = (tabIndex == 1) and activeTxt or inactiveTxt

    TabFarmBtn.BackgroundColor3 = (tabIndex == 2) and activeBg or inactiveBg
    TabFarmBtn.TextColor3 = (tabIndex == 2) and activeTxt or inactiveTxt

    TabQuirkBtn.BackgroundColor3 = (tabIndex == 3) and activeBg or inactiveBg
    TabQuirkBtn.TextColor3 = (tabIndex == 3) and activeTxt or inactiveTxt

    TabSettingBtn.BackgroundColor3 = (tabIndex == 4) and activeBg or inactiveBg
    TabSettingBtn.TextColor3 = (tabIndex == 4) and activeTxt or inactiveTxt

    TabInfoBtn.BackgroundColor3 = (tabIndex == 5) and activeBg or inactiveBg
    TabInfoBtn.TextColor3 = (tabIndex == 5) and activeTxt or inactiveTxt
end

function OPT.setMinimized(collapsed)
    OPT.isMinimized = (collapsed == true)
    if OPT.isMinimized then
        TabBar.Visible = false
        PageRaid.Visible = false
        PageFarm.Visible = false
        PageQuirk.Visible = false
        PageSettings.Visible = false
        PageInfo.Visible = false
        TierModal.Visible = false
        QuirkTargetModal.Visible = false
        if OPT.ascQueue and OPT.ascQueue.Modal then OPT.ascQueue.Modal.Visible = false end
        if OPT.sb and OPT.sb.EnemyModal then OPT.sb.EnemyModal.Visible = false end
        MainFrame.Size = UDim2.new(0, 165, 0, 30)
        if OPT.MinimizeBtn then
            OPT.MinimizeBtn.Text = "+"
            OPT.MinimizeBtn.BackgroundColor3 = Color3.fromRGB(48, 56, 78)
        end
    else
        MainFrame.Size = UDim2.new(0, 290, 0, 260)
        TabBar.Visible = true
        if OPT.MinimizeBtn then
            OPT.MinimizeBtn.Text = "—"
            OPT.MinimizeBtn.BackgroundColor3 = Color3.fromRGB(36, 38, 48)
        end
        switchTab(OPT.currentTab or 1)
    end
end

if OPT.MinimizeBtn then
    OPT.MinimizeBtn.MouseButton1Click:Connect(function()
        OPT.setMinimized(not OPT.isMinimized)
    end)
end

if UserInputService and UserInputService.InputBegan then
    local myGui = ScreenGui
    OPT.minKeyConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if not (myGui and myGui.Parent) then return end
        if gameProcessed or UserInputService:GetFocusedTextBox() then return end
        if input.KeyCode == Enum.KeyCode.RightShift then
            OPT.setMinimized(not OPT.isMinimized)
        end
    end)
end

TabRaidBtn.MouseButton1Click:Connect(function() switchTab(1) end)
TabFarmBtn.MouseButton1Click:Connect(function() switchTab(2) end)
TabQuirkBtn.MouseButton1Click:Connect(function() switchTab(3) end)
TabSettingBtn.MouseButton1Click:Connect(function() switchTab(4) end)
TabInfoBtn.MouseButton1Click:Connect(function() switchTab(5) end)

-- ====================================================================
-- ฟังก์ชันอัปเดตปุ่ม & Event การคลิก (Native MouseButton1Click)
-- ====================================================================
local function updateAutoRejoinButtonVisuals()
    AutoRejoinBtn.Text = AUTO_REJOIN_MODES[autoRejoinIndex].name
    local mode = AUTO_REJOIN_MODES[autoRejoinIndex].mode
    if mode == "OFF" then
        AutoRejoinBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
        AutoRejoinBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
    elseif mode == "HOP" then
        AutoRejoinBtn.BackgroundColor3 = Color3.fromRGB(45, 40, 65)
        AutoRejoinBtn.TextColor3 = Color3.fromRGB(200, 150, 255)
    end
end

local function updateSelectors()
    local curMap = getCurrentMapConfig()
    local isRuneQueueMode = (raidTypeIndex == 3)
    if raidTypeIndex == 1 then
        TypeSelector.Text = "Modo: ⚔️ Incursión normal"
        TypeSelector.TextColor3 = Color3.fromRGB(100, 210, 255)
        TypeSelector.BackgroundColor3 = Color3.fromRGB(35, 42, 55)
    elseif raidTypeIndex == 2 then
        TypeSelector.Text = "Modo: 🗼 Torre de ascensión"
        TypeSelector.TextColor3 = Color3.fromRGB(255, 175, 80)
        TypeSelector.BackgroundColor3 = Color3.fromRGB(50, 35, 45)
    else
        TypeSelector.Text = "Mode: 💎 Asc + Rune Queue"
        TypeSelector.TextColor3 = Color3.fromRGB(215, 145, 255)
        TypeSelector.BackgroundColor3 = Color3.fromRGB(52, 32, 72)
    end
    MapSelector.Text = "Mapa: " .. curMap.name
    if isRuneQueueMode then
        TypeSelector.Size = UDim2.new(1, 0, 0, 22)
        TypeSelector.Position = UDim2.new(0, 0, 0, 0)
        MapSelector.Size = UDim2.new(1, 0, 0, 22)
        MapSelector.Position = UDim2.new(0, 0, 0, 25)
        RaidStatusLabel.Size = UDim2.new(1, 0, 0, 15)
        RaidStatusLabel.Position = UDim2.new(0, 0, 0, 121)
        ToggleRaidBtn.Size = UDim2.new(1, 0, 0, 24)
        ToggleRaidBtn.Position = UDim2.new(0, 0, 0, 138)
    else
        TypeSelector.Size = UDim2.new(1, 0, 0, 24)
        TypeSelector.Position = UDim2.new(0, 0, 0, 0)
        MapSelector.Size = UDim2.new(1, 0, 0, 24)
        MapSelector.Position = UDim2.new(0, 0, 0, 28)
        RaidStatusLabel.Size = UDim2.new(1, 0, 0, 20)
        RaidStatusLabel.Position = UDim2.new(0, 0, 0, 84)
        ToggleRaidBtn.Size = UDim2.new(1, 0, 0, 36)
        ToggleRaidBtn.Position = UDim2.new(0, 0, 0, 108)
    end
    TierSelector.Visible = not isRuneQueueMode
    TierSelector.Text = getSelectedTiersText()
    if curMap.isEvent then
        TierSelector.TextColor3 = Color3.fromRGB(180, 180, 180)
    else
        TierSelector.TextColor3 = Color3.fromRGB(255, 215, 0)
    end
    if OPT and OPT.ascQueue then
        if OPT.ascQueue.ConfigBtn then OPT.ascQueue.ConfigBtn.Visible = isRuneQueueMode end
        if OPT.ascQueue.ResetBtn then OPT.ascQueue.ResetBtn.Visible = isRuneQueueMode end
        if OPT.ascQueue.ProgressBox then OPT.ascQueue.ProgressBox.Visible = isRuneQueueMode end
        if OPT.ascQueue.RuneSummaryLbl then OPT.ascQueue.RuneSummaryLbl.Visible = isRuneQueueMode end
        if not isRuneQueueMode and OPT.ascQueue.Modal then
            OPT.ascQueue.Modal.Visible = false
        end
        if OPT.ascQueue.updateBtnVisuals then OPT.ascQueue.updateBtnVisuals() end
        if OPT.ascQueue.Modal and OPT.ascQueue.Modal.Visible and OPT.ascQueue.refreshModal then
            OPT.ascQueue.refreshModal()
        end
    end
    if isRuneQueueMode then
        ToggleRaidBtn.Text = isRaidRunning and "STOP ASC RUNE QUEUE" or "START ASC RUNE QUEUE"
    else
        ToggleRaidBtn.Text = isRaidRunning and "DETENER INCURSIÓN AUTO" or "INICIAR INCURSIÓN AUTO"
    end
    updateTierButtonVisuals()
    updateAutoRejoinButtonVisuals()
end

TypeSelector.MouseButton1Click:Connect(function()
    raidTypeIndex = (raidTypeIndex % 3) + 1
    TierModal.Visible = false
    if OPT and OPT.ascQueue and OPT.ascQueue.Modal then
        OPT.ascQueue.Modal.Visible = false
    end
    updateSelectors()
    saveBotState(isRaidRunning)
end)

MapSelector.MouseButton1Click:Connect(function()
    local list = getCurrentRaidList()
    local idx = getCurrentSelectedMapIndex() + 1
    if idx > #list then idx = 1 end
    setCurrentSelectedMapIndex(idx)
    TierModal.Visible = false
    updateSelectors()
    saveBotState(isRaidRunning)
end)

TierSelector.MouseButton1Click:Connect(function()
    local curMap = getCurrentMapConfig()
    if curMap.isEvent then return end
    TierModal.Visible = not TierModal.Visible
    if TierModal.Visible then
        updateTierButtonVisuals()
    end
end)

FarmFilterBtn.MouseButton1Click:Connect(function()
    farmFilterIndex = farmFilterIndex + 1
    if farmFilterIndex > #FARM_FILTER_MODES then farmFilterIndex = 1 end
    FarmFilterBtn.Text = FARM_FILTER_MODES[farmFilterIndex].name
end)

CombatModeBtn.MouseButton1Click:Connect(function()
    combatGroundMode = not combatGroundMode
    if combatGroundMode then
        CombatModeBtn.Text = "Estilo de combate: SUELO (normal)"
        CombatModeBtn.BackgroundColor3 = Color3.fromRGB(35, 60, 35)
        CombatModeBtn.TextColor3 = Color3.fromRGB(120, 255, 120)
        removeSafePlatform()
    else
        CombatModeBtn.Text = "Estilo de combate: AIRE (flotando 4.5 m)"
        CombatModeBtn.BackgroundColor3 = Color3.fromRGB(40, 50, 75)
        CombatModeBtn.TextColor3 = Color3.fromRGB(130, 200, 255)
    end
    updateInfoStats()
end)

AntiAfkBtn.MouseButton1Click:Connect(function()
    antiAfkEnabled = not antiAfkEnabled
    AntiAfkBtn.Text = "Anti-AFK: " .. (antiAfkEnabled and "ACTIVADO (SÍ)" or "DESACTIVADO (NO)")
    AntiAfkBtn.BackgroundColor3 = antiAfkEnabled and Color3.fromRGB(35, 60, 35) or Color3.fromRGB(60, 35, 35)
    AntiAfkBtn.TextColor3 = antiAfkEnabled and Color3.fromRGB(120, 255, 120) or Color3.fromRGB(255, 120, 120)
end)

BossPriorityBtn.MouseButton1Click:Connect(function()
    bossPriorityEnabled = not bossPriorityEnabled
    BossPriorityBtn.Text = "Prioridad de jefe (Nv.99): " .. (bossPriorityEnabled and "SÍ" or "NO")
    BossPriorityBtn.BackgroundColor3 = bossPriorityEnabled and Color3.fromRGB(35, 60, 35) or Color3.fromRGB(60, 35, 35)
    BossPriorityBtn.TextColor3 = bossPriorityEnabled and Color3.fromRGB(120, 255, 120) or Color3.fromRGB(255, 120, 120)
end)

AutoRejoinBtn.MouseButton1Click:Connect(function()
    autoRejoinIndex = autoRejoinIndex + 1
    if autoRejoinIndex > #AUTO_REJOIN_MODES then autoRejoinIndex = 1 end
    updateAutoRejoinButtonVisuals()
    saveBotState(isRaidRunning)
end)

AutoStartBtn.MouseButton1Click:Connect(function()
    autoStartOnJoin = not autoStartOnJoin
    if autoStartOnJoin then
        AutoStartBtn.BackgroundColor3 = Color3.fromRGB(35, 60, 40)
        AutoStartBtn.Text = "Inicio automático al entrar: ACTIVADO (SÍ)"
        AutoStartBtn.TextColor3 = Color3.fromRGB(120, 255, 150)
    else
        AutoStartBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
        AutoStartBtn.Text = "Inicio automático al entrar: DESACTIVADO (NO)"
        AutoStartBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
    end
    saveBotState(isRaidRunning)
end)

local function updateHideDropsButtonVisuals()
    if hideDropsEnabled then
        HideDropsBtn.BackgroundColor3 = Color3.fromRGB(35, 60, 35)
        HideDropsBtn.Text = "Ocultar botín: ACTIVADO (SÍ - ocultar)"
        HideDropsBtn.TextColor3 = Color3.fromRGB(120, 255, 120)
    else
        HideDropsBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
        HideDropsBtn.Text = "Ocultar botín: DESACTIVADO (NO - mostrar)"
        HideDropsBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
    end
end

HideDropsBtn.MouseButton1Click:Connect(function()
    hideDropsEnabled = not hideDropsEnabled
    updateHideDropsButtonVisuals()
    applyDropVisibility()
    updateInfoStats()
    saveBotState(isRaidRunning)
end)

do
    function OPT.updateHideDamageVisuals()
        if not OPT.HideDamageBtn then return end
        if OPT.hideDamageEnabled then
            OPT.HideDamageBtn.BackgroundColor3 = Color3.fromRGB(35, 60, 35)
            OPT.HideDamageBtn.Text = "Ocultar daño: ACTIVADO (SÍ - ocultar)"
            OPT.HideDamageBtn.TextColor3 = Color3.fromRGB(120, 255, 120)
        else
            OPT.HideDamageBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
            OPT.HideDamageBtn.Text = "Ocultar daño: DESACTIVADO (NO - mostrar)"
            OPT.HideDamageBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
        end
    end

    function OPT.clearDamagePopups()
        pcall(function()
            for _, fName in ipairs({ "Enemys", "RaidsEnemys", "Monsters", "Mobs", "Bosses" }) do
                local f = Workspace:FindFirstChild(fName)
                if f then
                    for _, desc in ipairs(f:GetDescendants()) do
                        if desc.Name == "AttackNum" then
                            desc:Destroy()
                        end
                    end
                end
            end
            if EnemyManager and EnemyManager.enemyEntitys then
                for _, ent in pairs(EnemyManager.enemyEntitys) do
                    local ch = ent and (ent.character or ent.model)
                    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
                    if hrp then
                        for _, child in ipairs(hrp:GetChildren()) do
                            if child.Name == "AttackNum" then
                                child:Destroy()
                            end
                        end
                    end
                end
            end
        end)
    end

    function OPT.ensureDamageHook()
        if OPT.damageHooked then return end
        local ee = safeRequire(function() return require(ReplicatedStorage.Scripts.Client.Manager.EnemyManager.EnemyEntity) end)
        if ee and type(ee.PlayHarmFloatingAnimal) == "function" then
            local raw = _G.__ariseOrigPlayHarm or ee.PlayHarmFloatingAnimal
            _G.__ariseOrigPlayHarm = raw
            local myGui = ScreenGui
            local optRef = OPT
            ee.PlayHarmFloatingAnimal = function(self, ...)
                if myGui and myGui.Parent and optRef.hideDamageEnabled then
                    return
                end
                return raw(self, ...)
            end
            OPT.damageHooked = true
        end
    end

    if OPT.HideDamageBtn then
        OPT.HideDamageBtn.MouseButton1Click:Connect(function()
            OPT.hideDamageEnabled = not OPT.hideDamageEnabled
            if OPT.hideDamageEnabled then
                OPT.ensureDamageHook()
                OPT.clearDamagePopups()
            end
            OPT.updateHideDamageVisuals()
            updateInfoStats()
            saveBotState(isRaidRunning)
        end)
    end

    function OPT.updateHideSkillEffectsVisuals()
        if not OPT.HideSkillEffectsBtn then return end
        if OPT.hideSkillEffectsEnabled then
            OPT.HideSkillEffectsBtn.BackgroundColor3 = Color3.fromRGB(35, 60, 35)
            OPT.HideSkillEffectsBtn.Text = "Ocultar efectos: ACTIVADO (SÍ - ocultar)"
            OPT.HideSkillEffectsBtn.TextColor3 = Color3.fromRGB(120, 255, 120)
        else
            OPT.HideSkillEffectsBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
            OPT.HideSkillEffectsBtn.Text = "Ocultar efectos: DESACTIVADO (NO - mostrar)"
            OPT.HideSkillEffectsBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
        end
    end

    function OPT.clearSkillEffects()
        pcall(function()
            local container = Workspace:FindFirstChild("SkillEffectContainer")
            if container then
                container:ClearAllChildren()
            end
            for _, fName in ipairs({ "Enemys", "RaidsEnemys", "Monsters", "Mobs", "Bosses" }) do
                local f = Workspace:FindFirstChild(fName)
                if f then
                    for _, desc in ipairs(f:GetDescendants()) do
                        if desc.Name == "HitEffect" or desc.Name == "ClickAttackEffect" then
                            desc:Destroy()
                        end
                    end
                end
            end
        end)
    end

    function OPT.ensureSkillEffectsHook()
        local myGui = ScreenGui
        local optRef = OPT

        if not OPT.skillEffectsHooked then
            local hookedAny = false
            local ec = safeRequire(function() return require(ReplicatedStorage.Scripts.Client.EffectCtrl) end)
            if ec then
                if type(ec.PlaySkillEffect) == "function" then
                    local raw1 = _G.__ariseOrigPlaySkillEff1 or ec.PlaySkillEffect
                    _G.__ariseOrigPlaySkillEff1 = raw1
                    ec.PlaySkillEffect = function(...)
                        if myGui and myGui.Parent and optRef.hideSkillEffectsEnabled then
                            return
                        end
                        return raw1(...)
                    end
                    hookedAny = true
                end
                if type(ec.PlaySkillEffect2) == "function" then
                    local raw2 = _G.__ariseOrigPlaySkillEff2 or ec.PlaySkillEffect2
                    _G.__ariseOrigPlaySkillEff2 = raw2
                    ec.PlaySkillEffect2 = function(...)
                        if myGui and myGui.Parent and optRef.hideSkillEffectsEnabled then
                            return
                        end
                        return raw2(...)
                    end
                    hookedAny = true
                end
            end

            local ee = safeRequire(function() return require(ReplicatedStorage.Scripts.Client.Manager.EnemyManager.EnemyEntity) end)
            if ee and type(ee.emit) == "function" then
                local rawEmit = _G.__ariseOrigEnemyEmit or ee.emit
                _G.__ariseOrigEnemyEmit = rawEmit
                ee.emit = function(self, ...)
                    if myGui and myGui.Parent and optRef.hideSkillEffectsEnabled then
                        return
                    end
                    return rawEmit(self, ...)
                end
                hookedAny = true
            end

            if hookedAny then
                OPT.skillEffectsHooked = true
            end
        end

        local container = Workspace:FindFirstChild("SkillEffectContainer")
        if container and not OPT.secConn then
            OPT.secConn = container.ChildAdded:Connect(function(ch)
                if myGui and myGui.Parent and optRef.hideSkillEffectsEnabled then
                    task.defer(function() pcall(ch.Destroy, ch) end)
                end
            end)
        end
    end

    if OPT.HideSkillEffectsBtn then
        OPT.HideSkillEffectsBtn.MouseButton1Click:Connect(function()
            OPT.hideSkillEffectsEnabled = not OPT.hideSkillEffectsEnabled
            if OPT.hideSkillEffectsEnabled then
                OPT.ensureSkillEffectsHook()
                OPT.clearSkillEffects()
            end
            OPT.updateHideSkillEffectsVisuals()
            updateInfoStats()
            saveBotState(isRaidRunning)
        end)
    end

    if OPT.CodesBtn then
        OPT.CodesBtn.MouseButton1Click:Connect(function()
            if OPT.redeemingCodes then return end
            OPT.redeemingCodes = true
            OPT.CodesBtn.BackgroundColor3 = Color3.fromRGB(95, 70, 35)
            OPT.CodesBtn.Text = "⏳ Comprobando códigos..."

            task.spawn(function()
                local ok, err = pcall(function()
                    ensureManagers()
                    local codeCfg = ConfigManager and ConfigManager.GetConfig and ConfigManager.GetConfig("Code")
                    if not codeCfg or not codeCfg.data then
                        OPT.CodesBtn.Text = "❌ No se encontraron códigos en el juego"
                        task.wait(2.5)
                        return
                    end

                    local usedSet = {}
                    local gc = PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.giftCodes
                    if type(gc) == "table" then
                        for k, v in pairs(gc) do
                            if type(v) == "number" or type(v) == "string" then usedSet[v] = true end
                            if type(k) == "number" and v == true then usedSet[k] = true end
                        end
                    end

                    local todo = {}
                    for _, row in pairs(codeCfg.data) do
                        if type(row) == "table" and row.IsOpen == 1 and row.Id then
                            if not usedSet[row.Id] and not usedSet[row.Code] then
                                table.insert(todo, row)
                            end
                        end
                    end
                    table.sort(todo, function(a, b) return (a.Id or 0) < (b.Id or 0) end)

                    if #todo == 0 then
                        OPT.CodesBtn.BackgroundColor3 = Color3.fromRGB(35, 75, 45)
                        OPT.CodesBtn.Text = "✅ ¡Todos los códigos disponibles canjeados!"
                        task.wait(2.5)
                        return
                    end

                    local okCount, dupCount = 0, 0
                    for i, row in ipairs(todo) do
                        if not (ScreenGui and ScreenGui.Parent) then break end
                        if i == 1 or i % 5 == 0 or i == #todo then
                            OPT.CodesBtn.Text = string.format("🎁 Canjeando códigos %d/%d...", i, #todo)
                        end
                        local res = nil
                        pcall(function()
                            if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.GiftCodeReceived then
                                res = ProtocolManager.SendMessage(ProtocolManager.Protocols.GiftCodeReceived.Name, row.Id)
                            elseif Remotes and Remotes:FindFirstChild("GiftCodeReceived") then
                                res = Remotes.GiftCodeReceived:InvokeServer(row.Id)
                            end
                        end)
                        if res == 200 then
                            okCount = okCount + 1
                        elseif res == 403 then
                            dupCount = dupCount + 1
                        end
                        task.wait(0.08)
                    end

                    pcall(function()
                        if UIManager and UIManager.HidePanel then
                            UIManager.HidePanel("RewardPanel")
                            UIManager.HidePanel("TipsPanel")
                            UIManager.HidePanel("TipsFloatingPanel")
                        end
                        if hideDropsEnabled then dismissAllRewardPopups() end
                    end)

                    OPT.CodesBtn.BackgroundColor3 = Color3.fromRGB(35, 75, 45)
                    OPT.CodesBtn.Text = string.format("✅ Listo: nuevos +%d (duplicados %d)", okCount, dupCount)
                    task.wait(3.0)
                end)

                if not ok and OPT.CodesBtn then
                    OPT.CodesBtn.BackgroundColor3 = Color3.fromRGB(120, 45, 45)
                    OPT.CodesBtn.Text = "❌ Error: " .. tostring(err):sub(1, 25)
                    task.wait(2.5)
                end

                OPT.redeemingCodes = false
                if OPT.CodesBtn then
                    OPT.CodesBtn.BackgroundColor3 = Color3.fromRGB(70, 52, 110)
                    OPT.CodesBtn.Text = "🎁 Canjear todos los códigos"
                end
            end)
        end)
    end
end

do
    local DB = OPT.db
    local dbMgrCache = nil
    local mapLabelCache = {}
    local function getDbMgr()
        if dbMgrCache then return dbMgrCache end
        pcall(function()
            local mod = ReplicatedStorage.Scripts.Client.LimitedActivity.DragonBall.DragonBallSpawnManager
            if mod then dbMgrCache = require(mod) end
        end)
        return dbMgrCache
    end

    local function formatMMSS(sec)
        local s = math.max(0, math.floor(tonumber(sec) or 0))
        return string.format("%02d:%02d", math.floor(s / 60), s % 60)
    end

    local function getMapLabel(mapId)
        if mapLabelCache[mapId] then
            return mapLabelCache[mapId]
        end
        local rawName = nil
        pcall(function()
            ensureManagers()
            if ConfigManager and ConfigManager.GetConfig then
                local cfg = ConfigManager.GetConfig("Map")
                local row = cfg and (cfg.TryGetDataById and cfg:TryGetDataById(mapId) or cfg:GetDataById(mapId))
                if row and row.MapName then
                    rawName = tostring(row.MapName)
                end
            end
        end)
        local label = "Map " .. tostring(mapId)
        if rawName and rawName ~= "" then
            local num, title = rawName:match("^(%d+)%s*,%s*(.+)$")
            if num and title then
                label = "Map " .. num .. " (" .. title .. ")"
            else
                label = rawName
            end
        end
        mapLabelCache[mapId] = label
        return label
    end

    local function isMapUnlocked(mapId)
        local unlocked = true
        pcall(function()
            ensureManagers()
            if PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.mapDatas then
                unlocked = false
                for _, md in pairs(PlayerManager.localPlayerData.mapDatas) do
                    if md and md.mapId == mapId then
                        unlocked = true
                        break
                    end
                end
            end
        end)
        return unlocked
    end

    local function getNextSpawnInfo()
        local now = Workspace:GetServerTimeNow()
        local nextWait = nil
        pcall(function()
            ensureManagers()
            if ConfigManager and ConfigManager.GetConfig then
                local actCfg = ConfigManager.GetConfig("LimitedActivity")
                local spCfg = ConfigManager.GetConfig("DragonBallSpawn")
                local act = actCfg and actCfg:TryGetDataById(DB.featureId)
                local sp = spCfg and spCfg:TryGetDataById(DB.featureId)
                if act and sp and act.Enabled == 1 and sp.Interval and sp.Interval > 0 then
                    if now < act.StartTime then
                        nextWait = act.StartTime - now
                    elseif now < act.EndTime then
                        local roundIdx = math.floor((now - act.StartTime) / sp.Interval) + 1
                        local nextAt = act.StartTime + roundIdx * sp.Interval
                        if nextAt < act.EndTime then
                            nextWait = math.max(0, nextAt - now)
                        end
                    end
                end
            end
        end)
        return nextWait
    end

    local function getCurMapIdSafe()
        local curId = nil
        pcall(function()
            ensureManagers()
            if MapManager and MapManager.currentMapData and MapManager.currentMapData.mapSlotInfo then
                curId = MapManager.currentMapData.mapSlotInfo.mapId
            end
        end)
        return curId
    end

    local function isInRaidNow()
        if isRaidRunning then return true end
        if RaidsManager and RaidsManager.raidsMapInfo then return true end
        local curId = getCurMapIdSafe()
        if curId == 50302 or curId == 50403 or (curId and curId >= 50100 and curId <= 50200) then
            return true
        end
        return false
    end

    function DB.updateAutoBtnVisuals()
        if not DB.AutoBtn then return end
        if DB.autoLoop then
            DB.AutoBtn.BackgroundColor3 = Color3.fromRGB(35, 65, 45)
            DB.AutoBtn.Text = "♻️ Recolección automática: ACTIVADA"
            DB.AutoBtn.TextColor3 = Color3.fromRGB(120, 255, 160)
        else
            DB.AutoBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
            DB.AutoBtn.Text = "♻️ Recolección automática: DESACTIVADA (manual)"
            DB.AutoBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
        end
    end

    function DB.updateCollectBtnVisuals()
        if not DB.CollectBtn then return end
        if DB.collecting then
            DB.CollectBtn.BackgroundColor3 = Color3.fromRGB(190, 55, 55)
            DB.CollectBtn.Text = "⏹️ Detener recolección"
        else
            DB.CollectBtn.BackgroundColor3 = Color3.fromRGB(210, 120, 30)
            DB.CollectBtn.Text = "🚀 Recoger todo automáticamente"
        end
    end

    function DB.fetchSnap(force)
        pcall(ensureManagers)
        local mgr = getDbMgr()
        local cached = mgr and mgr.snapshots and mgr.snapshots[tostring(DB.featureId)]
        if cached and typeof(cached) == "table" and cached.success == true then
            if not DB.snap or (cached.roundId or 0) > (DB.snap.roundId or 0) or ((cached.roundId == DB.snap.roundId) and (cached.revision or 0) >= (DB.snap.revision or 0)) then
                DB.snap = cached
            end
        end

        local nowClk = os.clock()
        if not force and DB.snap and (nowClk - (DB.lastFetchAt or 0) < 3) then
            return DB.snap
        end
        if nowClk - (DB.lastFetchAt or 0) < 0.7 then
            return DB.snap
        end
        DB.lastFetchAt = nowClk

        local res = nil
        pcall(function()
            if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.GetDragonBallSpawnState then
                res = ProtocolManager.SendMessage(ProtocolManager.Protocols.GetDragonBallSpawnState.Name, DB.featureId)
            elseif Remotes and Remotes:FindFirstChild("GetDragonBallSpawnState") then
                res = Remotes.GetDragonBallSpawnState:InvokeServer(DB.featureId)
            end
        end)
        if typeof(res) == "table" and res.success == true then
            DB.snap = res
            pcall(function()
                if mgr and mgr.ApplySnapshot then
                    mgr.ApplySnapshot(res)
                end
            end)
        end
        return DB.snap
    end

    function DB.renderUI(customStatus)
        if not DB.StatusLabel or not DB.ListLabel then return end
        local snap = DB.snap
        local mgr = getDbMgr()
        local mgrSnap = mgr and mgr.snapshots and mgr.snapshots[tostring(DB.featureId)]
        if mgrSnap and typeof(mgrSnap) == "table" and mgrSnap.success == true then
            if not snap or (mgrSnap.roundId or 0) > (snap.roundId or 0) or ((mgrSnap.roundId == snap.roundId) and (mgrSnap.revision or 0) >= (snap.revision or 0)) then
                snap = mgrSnap
                DB.snap = mgrSnap
            end
        end

        local now = Workspace:GetServerTimeNow()
        local entries = (snap and snap.entries) or {}
        local isLive = snap and snap.isVisible == true and snap.expireAt and now < snap.expireAt and #entries > 0

        if customStatus then
            DB.StatusLabel.Text = customStatus
            DB.StatusLabel.TextColor3 = Color3.fromRGB(255, 220, 120)
        elseif isLive then
            DB.StatusLabel.Text = string.format("🐉 Ronda #%d | quedan %d esferas (%s más)", snap.roundId or 0, #entries, formatMMSS(snap.expireAt - now))
            DB.StatusLabel.TextColor3 = Color3.fromRGB(125, 255, 165)
        else
            local nextWait = getNextSpawnInfo()
            if snap and snap.isVisible == true and snap.expireAt and now < snap.expireAt and #entries == 0 then
                DB.StatusLabel.Text = string.format("✅ ¡Ronda #%d completada! Esperando la nueva ronda %s", snap.roundId or 0, nextWait and formatMMSS(nextWait) or "--:--")
                DB.StatusLabel.TextColor3 = Color3.fromRGB(150, 230, 255)
            elseif nextWait then
                DB.StatusLabel.Text = string.format("⏳ Esperando la siguiente ronda: %s", formatMMSS(nextWait))
                DB.StatusLabel.TextColor3 = Color3.fromRGB(255, 200, 110)
            else
                DB.StatusLabel.Text = "Radar: pulsa 🔍 Escanear para obtener los datos de las esferas"
                DB.StatusLabel.TextColor3 = Color3.fromRGB(190, 225, 255)
            end
        end

        if not isLive then
            if snap and snap.counts then
                local parts = {}
                for star = 1, 7 do
                    local c = snap.counts[tostring(star)] or 0
                    if c > 0 then
                        table.insert(parts, star .. "★x" .. c)
                    end
                end
                local bagTxt = #parts > 0 and table.concat(parts, " ") or "Ninguna"
                DB.ListLabel.Text = "• No quedan esferas en el mapa esta ronda\n• En la mochila: " .. bagTxt
            else
                DB.ListLabel.Text = "• Aún no han aparecido esferas (o no has escaneado)"
            end
            return
        end

        local byMap = {}
        local mapIds = {}
        for _, e in ipairs(entries) do
            if e and e.mapId then
                if not byMap[e.mapId] then
                    byMap[e.mapId] = {}
                    table.insert(mapIds, e.mapId)
                end
                table.insert(byMap[e.mapId], e.starId or "?")
            end
        end
        table.sort(mapIds)

        local lines = {}
        for _, mId in ipairs(mapIds) do
            table.sort(byMap[mId], function(a, b) return (tonumber(a) or 0) < (tonumber(b) or 0) end)
            local starStrs = {}
            for _, st in ipairs(byMap[mId]) do
                if st == 7 then
                    table.insert(starStrs, "🌟7★")
                else
                    table.insert(starStrs, tostring(st) .. "★")
                end
            end
            local lockTag = isMapUnlocked(mId) and "" or " [🔒]"
            table.insert(lines, "• " .. getMapLabel(mId) .. lockTag .. ": " .. table.concat(starStrs, ", "))
        end
        DB.ListLabel.Text = table.concat(lines, "\n")
    end

    function DB.collectAll(isAuto)
        if DB.collecting then return end
        local snap = DB.fetchSnap(true)
        local now = Workspace:GetServerTimeNow()
        if not snap or not snap.isVisible or not snap.expireAt or now >= snap.expireAt or not snap.entries or #snap.entries == 0 then
            DB.renderUI("⏳ No hay esferas para recoger en esta ronda")
            return
        end

        if isAuto and isInRaidNow() then
            return
        end

        DB.collecting = true
        DB.updateCollectBtnVisuals()

        local okRun, errRun = pcall(function()
            -- Recordar qué estaba activo para reanudarlo al terminar
            local wasFarm = isFarmRunning
            local wasSB = (OPT and OPT.sb and OPT.sb.isRunning) or false
            -- Guardar la posición exacta donde estaba el jugador
            local startHrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            local startCFrame = startHrp and startHrp.CFrame or nil

            if isFarmRunning then
                isFarmRunning = false
                if ToggleFarmBtn then
                    ToggleFarmBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
                    ToggleFarmBtn.Text = "INICIAR FARMEO DE MAPAS"
                end
                removeSafePlatform()
                if FarmStatusLabel then FarmStatusLabel.Text = "Estado: En pausa (Dragon Ball)" end
            end
            if OPT and OPT.sb and OPT.sb.isRunning and OPT.sb.stop then
                OPT.sb.stop("Skill Bug: Paused (Dragon Ball)")
            end

            local startMapId = getCurMapIdSafe()
            local totalBalls = #snap.entries
            local collectedCount = 0

            local byMap = {}
            local mapOrder = {}
            for _, e in ipairs(snap.entries) do
                if e and e.mapId then
                    if not byMap[e.mapId] then
                        byMap[e.mapId] = {}
                        table.insert(mapOrder, e.mapId)
                    end
                    table.insert(byMap[e.mapId], e)
                end
            end
            table.sort(mapOrder, function(a, b)
                if a == startMapId then return true end
                if b == startMapId then return false end
                return a < b
            end)

            local mgr = getDbMgr()

            for _, targetMapId in ipairs(mapOrder) do
                if not DB.collecting then break end
                if not isMapUnlocked(targetMapId) then
                    DB.renderUI("⚠️ Saltar " .. getMapLabel(targetMapId) .. " (aún no desbloqueado)")
                    task.wait(0.6)
                else
                    if getCurMapIdSafe() ~= targetMapId then
                        DB.renderUI("🚀 Teletransportando a " .. getMapLabel(targetMapId) .. "...")
                        teleportToMap(targetMapId)
                        local t0 = os.clock()
                        repeat
                            task.wait(0.15)
                        until not DB.collecting
                            or (os.clock() - t0 > 12)
                            or (getCurMapIdSafe() == targetMapId
                                and MapManager and MapManager.IsLoadFinish == true
                                and MapManager.currentMapData and MapManager.currentMapData.instance
                                and MapManager.currentMapData.instance:IsDescendantOf(Workspace)
                                and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart"))
                        task.wait(0.75)
                    end

                    if DB.collecting and getCurMapIdSafe() == targetMapId then
                        local curInst = MapManager and MapManager.currentMapData and MapManager.currentMapData.instance
                        if curInst then
                            for _, entry in ipairs(byMap[targetMapId]) do
                                if not DB.collecting then break end
                                DB.renderUI(string.format("🐉 Recogiendo %s★ en %s...", tostring(entry.starId or "?"), getMapLabel(targetMapId)))
                                local worldPos = curInst:GetPivot():PointToWorldSpace(Vector3.new(entry.x, entry.y, entry.z))
                                local cRes = nil
                                for attempt = 1, 2 do
                                    local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                                    if hrp then
                                        pcall(function()
                                            hrp.AssemblyLinearVelocity = Vector3.zero
                                            hrp.CFrame = CFrame.new(worldPos + Vector3.new(0, 3.5, 0))
                                        end)
                                        task.wait(0.25)
                                        if (hrp.Position - worldPos).Magnitude > 12 then
                                            pcall(function()
                                                hrp.AssemblyLinearVelocity = Vector3.zero
                                                hrp.CFrame = CFrame.new(worldPos + Vector3.new(0, 3.5, 0))
                                            end)
                                            task.wait(0.2)
                                        end
                                    end

                                    cRes = nil
                                    pcall(function()
                                        local payload = {
                                            featureId = DB.featureId,
                                            roundId = snap.roundId,
                                            slotId = entry.slotId,
                                        }
                                        if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.CollectDragonBall then
                                            cRes = ProtocolManager.SendMessage(ProtocolManager.Protocols.CollectDragonBall.Name, payload)
                                        elseif Remotes and Remotes:FindFirstChild("CollectDragonBall") then
                                            cRes = Remotes.CollectDragonBall:InvokeServer(payload)
                                        end
                                    end)
                                    if typeof(cRes) == "table" and cRes.success == true then
                                        break
                                    end
                                    if attempt == 1 and DB.collecting then
                                        task.wait(0.35)
                                    end
                                end

                                if typeof(cRes) == "table" then
                                    if cRes.snapshot then
                                        DB.snap = cRes.snapshot
                                        pcall(function()
                                            if mgr and mgr.ApplySnapshot then mgr.ApplySnapshot(cRes.snapshot) end
                                        end)
                                    end
                                    if cRes.success == true then
                                        collectedCount = collectedCount + 1
                                    elseif cRes.message then
                                        DB.renderUI("⚠️ " .. tostring(cRes.message))
                                    end
                                end
                                if hideDropsEnabled then
                                    dismissRewardPopups()
                                end
                                task.wait(0.25)
                            end
                        end
                    end
                end
            end

            local finishedClean = DB.collecting

            -- 1) Volver al mapa/zona donde estaba antes
            if startMapId and getCurMapIdSafe() ~= startMapId
                and (wasSB or wasFarm or (startMapId >= 50001 and startMapId <= 50030)) then
                DB.renderUI("🔙 Volviendo al mapa anterior...")
                teleportToMap(startMapId)
                local tR = os.clock()
                repeat task.wait(0.2) until getCurMapIdSafe() == startMapId or (os.clock() - tR) > 10
                task.wait(0.8)
            end

            -- 1.5) Volver a la posición exacta donde estaba (no solo al mapa)
            if startCFrame and (not startMapId or getCurMapIdSafe() == startMapId) then
                local tPos = os.clock()
                repeat task.wait(0.2)
                until (MapManager and MapManager.IsLoadFinish) or (os.clock() - tPos) > 6
                task.wait(0.3)
                local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                if hrp then
                    pcall(function()
                        hrp.AssemblyLinearVelocity = Vector3.zero
                        hrp.AssemblyAngularVelocity = Vector3.zero
                        hrp.CFrame = startCFrame
                    end)
                    DB.renderUI("📍 Volví a la posición anterior")
                    task.wait(0.3)
                end
            end

            -- 2) Reanudar lo que estaba activo (después del TP)
            if wasSB and OPT and OPT.sb and OPT.sb.start then
                OPT.sb.start("Skill Bug: reanudado (Dragon Ball)")
            end
            if wasFarm and not isFarmRunning then
                isFarmRunning = true
                if ToggleFarmBtn then
                    ToggleFarmBtn.BackgroundColor3 = Color3.fromRGB(50, 180, 50)
                    ToggleFarmBtn.Text = "DETENER FARMEO DE MAPAS"
                end
                task.spawn(autoFarmMapLoop)
            end

            if not finishedClean then
                DB.renderUI("⏹️ Recolección detenida (" .. collectedCount .. "/" .. totalBalls .. " esferas)")
            else
                DB.collecting = false
                task.wait(0.75)
                local postSnap = DB.fetchSnap(true)
                local remainingUnlocked = 0
                if postSnap and postSnap.isVisible == true and postSnap.roundId == snap.roundId and postSnap.entries then
                    for _, re in ipairs(postSnap.entries) do
                        if re and re.mapId and isMapUnlocked(re.mapId) then
                            remainingUnlocked = remainingUnlocked + 1
                        end
                    end
                end
                if remainingUnlocked == 0 then
                    DB.lastCollectedRound = snap.roundId
                    DB.retryCount = 0
                    DB.retryAfter = 0
                    DB.renderUI(string.format("✅ Recolección completada: %d/%d esferas (ronda #%d)", collectedCount, totalBalls, snap.roundId or 0))
                else
                    if DB.retryRound ~= snap.roundId then
                        DB.retryRound = snap.roundId
                        DB.retryCount = 0
                    end
                    DB.retryCount = (DB.retryCount or 0) + 1
                    DB.retryAfter = os.clock() + 15
                    if DB.retryCount >= 6 then
                        DB.lastCollectedRound = snap.roundId
                    end
                    DB.renderUI(string.format("⚠️ Quedan %d esferas; se intentará de nuevo en 15 s", remainingUnlocked))
                end
            end
        end)

        DB.collecting = false
        DB.updateCollectBtnVisuals()
        if not okRun then
            DB.renderUI("❌ Error: " .. tostring(errRun):sub(1, 45))
        end
    end

    if DB.ScanBtn then
        DB.ScanBtn.MouseButton1Click:Connect(function()
            task.spawn(function()
                DB.renderUI("🔍 Escaneando esferas...")
                DB.fetchSnap(true)
                DB.renderUI()
            end)
        end)
    end

    if DB.CollectBtn then
        DB.CollectBtn.MouseButton1Click:Connect(function()
            if DB.collecting then
                DB.collecting = false
                DB.updateCollectBtnVisuals()
                return
            end
            task.spawn(function()
                DB.collectAll(false)
            end)
        end)
    end

    if DB.AutoBtn then
        DB.AutoBtn.MouseButton1Click:Connect(function()
            DB.autoLoop = not DB.autoLoop
            DB.updateAutoBtnVisuals()
            saveBotState(isRaidRunning)
        end)
    end

    function DB.startLoop()
        if DB.loopStarted then return end
        DB.loopStarted = true
        task.spawn(function()
            task.wait(2.5)
            pcall(function() DB.fetchSnap(true) end)
            DB.renderUI()
            local tickCnt = 0
            while ScreenGui and ScreenGui.Parent do
                task.wait(1)
                tickCnt = tickCnt + 1
                if not DB.collecting then
                    if DB.autoLoop then
                        local now = Workspace:GetServerTimeNow()
                        if tickCnt % 6 == 0 then
                            pcall(function() DB.fetchSnap(false) end)
                        end
                        local snap = DB.snap
                        if snap and snap.isVisible == true and snap.expireAt and now < snap.expireAt and snap.entries and #snap.entries > 0 then
                            if DB.lastCollectedRound ~= snap.roundId and os.clock() >= (DB.retryAfter or 0) and not isInRaidNow() then
                                DB.collectAll(true)
                            end
                        end
                    end
                    if PageFarm and PageFarm.Visible then
                        if tickCnt % 8 == 0 then
                            pcall(function() DB.fetchSnap(false) end)
                        end
                        DB.renderUI()
                    end
                    if tickCnt % 2 == 0 and raidTypeIndex == 3 and OPT and OPT.ascQueue then
                        if PageRaid and PageRaid.Visible and OPT.ascQueue.updateBtnVisuals then
                            pcall(OPT.ascQueue.updateBtnVisuals)
                        end
                        if OPT.ascQueue.Modal and OPT.ascQueue.Modal.Visible and OPT.ascQueue.refreshModal then
                            pcall(OPT.ascQueue.refreshModal)
                        end
                    end
                end
            end
        end)
    end
end

do
    local AQ = OPT.ascQueue
    local RANK_UP_ID = 10270
    local RANK_DOWN_ID = 10271

    function AQ.getItemCount(itemId)
        if not itemId then return 0 end
        local cnt = 0
        pcall(function()
            ensureManagers()
            if PlayerEntityHelper and PlayerEntityHelper.GetItemCount and PlayerManager and PlayerManager.localPlayerData then
                cnt = tonumber(PlayerEntityHelper.GetItemCount(PlayerManager.localPlayerData, itemId)) or 0
            elseif PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.items then
                for _, it in pairs(PlayerManager.localPlayerData.items) do
                    if it and (tonumber(it.itemId) == itemId or tonumber(it.id) == itemId) then
                        cnt = tonumber(it.count) or 0
                        break
                    end
                end
            end
        end)
        return cnt
    end

    function AQ.getAscDropItemId(raidId)
        if not raidId then return nil end
        if AQ.itemIdCache[raidId] ~= nil then
            return AQ.itemIdCache[raidId] or nil
        end
        local found = nil
        pcall(function()
            ensureManagers()
            if not (ConfigManager and ConfigManager.GetConfig) then return end
            local raidsCfg = ConfigManager.GetConfig("Raids")
            local rRow = raidsCfg and (raidsCfg.TryGetDataById and raidsCfg:TryGetDataById(raidId) or raidsCfg:GetDataById(raidId))
            local pkgId = rRow and rRow.RaidsMapReward
            if not pkgId then return end
            for _, pkgName in ipairs({ "RewardPackage", "RewardPackage_2", "RewardPackage_3" }) do
                local okCfg, pCfg = pcall(ConfigManager.GetConfig, pkgName)
                if okCfg and pCfg then
                    local pkg = pCfg.TryGetDataById and pCfg:TryGetDataById(pkgId) or (pCfg.data and pCfg.data[pkgId])
                    local chanceStr = pkg and pkg.RewardIdChance
                    if type(chanceStr) == "string" then
                        for seg in string.gmatch(chanceStr, "[^;]+") do
                            local idStr = seg:match("^10000_%d+_%d+_%d+_(%d+)")
                            if idStr then
                                found = tonumber(idStr)
                                break
                            end
                        end
                    end
                end
                if found then break end
            end
        end)
        if found then
            AQ.itemIdCache[raidId] = found
        end
        return found
    end

    function AQ.getMapRuneId(mapCfg)
        local runeId = nil
        pcall(function()
            ensureManagers()
            if ConfigManager and ConfigManager.GetConfig and mapCfg and mapCfg.baseId then
                local raidsCfg = ConfigManager.GetConfig("Raids")
                local rRow = raidsCfg and (raidsCfg.TryGetDataById and raidsCfg:TryGetDataById(mapCfg.baseId + 1) or raidsCfg:GetDataById(mapCfg.baseId + 1))
                if rRow and rRow.UseItem and rRow.UseItem > 0 then
                    runeId = rRow.UseItem
                end
            end
        end)
        return runeId
    end

    function AQ.getActiveAscMapCfg()
        return ASCENSION_RAID_LIST[selectedAscIndex] or ASCENSION_RAID_LIST[1]
    end

    function AQ.isBagReady()
        local ok = false
        pcall(function()
            ensureManagers()
            if PlayerManager and PlayerManager.localPlayerData then
                ok = true
            end
        end)
        return ok
    end

    function AQ.resetSession(mapCfg)
        local cfg = mapCfg or AQ.getActiveAscMapCfg()
        local baseId = (cfg and cfg.baseId) or 935000
        AQ.sessionBaseId = baseId
        AQ.lastBag = {}
        local ready = AQ.isBagReady()
        for g = 1, 10 do
            AQ.gained[g] = 0
            if ready then
                local itemId = AQ.getAscDropItemId(baseId + g)
                if itemId then
                    AQ.lastBag[g] = AQ.getItemCount(itemId)
                end
            end
        end
    end

    function AQ.syncProgress(mapCfg)
        local cfg = mapCfg or AQ.getActiveAscMapCfg()
        local baseId = (cfg and cfg.baseId) or 935000
        if AQ.sessionBaseId ~= baseId then
            AQ.resetSession(cfg)
            return
        end
        if not AQ.isBagReady() then return end
        for g = 1, 10 do
            local itemId = AQ.getAscDropItemId(baseId + g)
            if itemId then
                local cur = AQ.getItemCount(itemId)
                local prev = AQ.lastBag[g]
                if prev == nil then
                    AQ.lastBag[g] = cur
                    AQ.gained[g] = tonumber(AQ.gained[g]) or 0
                else
                    if cur > prev then
                        AQ.gained[g] = (tonumber(AQ.gained[g]) or 0) + (cur - prev)
                    end
                    AQ.lastBag[g] = cur
                end
            end
        end
    end

    function AQ.getUnfinishedGoals(mapCfg)
        local cfg = mapCfg or AQ.getActiveAscMapCfg()
        AQ.syncProgress(cfg)
        local hasAny = false
        local pending = {}
        for g = 1, 10 do
            local tgt = tonumber(AQ.targets[g]) or 0
            if tgt > 0 then
                hasAny = true
                local have = tonumber(AQ.gained[g]) or 0
                if have < tgt then
                    local info = AQ.MAT_INFO[g]
                    local itemId = AQ.getAscDropItemId((cfg.baseId or 935000) + g)
                    table.insert(pending, {
                        grade = g,
                        mat = info.mat,
                        tier = info.tier,
                        itemId = itemId,
                        have = have,
                        target = tgt,
                    })
                end
            end
        end
        if not hasAny then
            return nil, "NO_TARGETS"
        end
        if #pending == 0 then
            return nil, "ALL_DONE"
        end
        return pending, "OK"
    end

    function AQ.planGateAndRunes(mapCfg, openGates, goals)
        if not (mapCfg and openGates and goals and #goals > 0) then return nil end
        local downCount = AQ.getItemCount(RANK_DOWN_ID)
        local upCount = AQ.getItemCount(RANK_UP_ID)
        local best = nil

        local function consider(cand)
            if not best or cand.cost < best.cost or (cand.cost == best.cost and cand.goalGrade < best.goalGrade) then
                best = cand
            end
        end

        for _, g in ipairs(openGates) do
            if g.raidId and mapCfg.baseId and g.raidId >= (mapCfg.baseId + 1) and g.raidId <= (mapCfg.baseId + 10) then
                local gateGrade = g.raidId - mapCfg.baseId
                local mId = (g.mapId and g.mapId > 0) and g.mapId or mapCfg.mapId
                for _, goal in ipairs(goals) do
                    local diff = goal.grade - gateGrade
                    if diff == 0 then
                        consider({
                            raidId = g.raidId, mapId = mId, cost = 0, goalGrade = goal.grade,
                            slot1 = nil, slot2 = nil, desc = "Correcto (0 runas)",
                            goalMat = goal.mat, goalHave = goal.have, goalTarget = goal.target,
                        })
                    elseif goal.grade <= 9 and diff == -1 and downCount >= 1 then
                        consider({
                            raidId = g.raidId, mapId = mId, cost = 1, goalGrade = goal.grade,
                            slot1 = RANK_DOWN_ID, slot2 = nil, desc = "⬇️Down x1",
                            goalMat = goal.mat, goalHave = goal.have, goalTarget = goal.target,
                        })
                    elseif goal.grade <= 9 and diff == -2 and downCount >= 2 then
                        consider({
                            raidId = g.raidId, mapId = mId, cost = 2, goalGrade = goal.grade,
                            slot1 = RANK_DOWN_ID, slot2 = RANK_DOWN_ID, desc = "⬇️Down x2",
                            goalMat = goal.mat, goalHave = goal.have, goalTarget = goal.target,
                        })
                    elseif goal.grade == 9 and diff == 1 and upCount >= 1 then
                        consider({
                            raidId = g.raidId, mapId = mId, cost = 1, goalGrade = goal.grade,
                            slot1 = RANK_UP_ID, slot2 = nil, desc = "⬆️Up x1 (G→N)",
                            goalMat = goal.mat, goalHave = goal.have, goalTarget = goal.target,
                        })
                    elseif goal.grade == 10 and diff == 1 and upCount >= 1 then
                        consider({
                            raidId = g.raidId, mapId = mId, cost = 1, goalGrade = goal.grade,
                            slot1 = RANK_UP_ID, slot2 = nil, desc = "⬆️Up x1 (N→M)",
                            goalMat = goal.mat, goalHave = goal.have, goalTarget = goal.target,
                        })
                    elseif goal.grade == 10 and diff == 2 and upCount >= 2 then
                        consider({
                            raidId = g.raidId, mapId = mId, cost = 2, goalGrade = goal.grade,
                            slot1 = RANK_UP_ID, slot2 = RANK_UP_ID, desc = "⬆️Up x2 (G→M)",
                            goalMat = goal.mat, goalHave = goal.have, goalTarget = goal.target,
                        })
                    end
                end
            end
        end

        if best then return best end

        if AQ.allowMapRune then
            local mapRuneId = AQ.getMapRuneId(mapCfg)
            if mapRuneId and AQ.getItemCount(mapRuneId) >= 1 then
                pcall(function()
                    ensureManagers()
                    local raidsCfg = ConfigManager and ConfigManager.GetConfig and ConfigManager.GetConfig("Raids")
                    if not raidsCfg then return end
                    for _, g in ipairs(openGates) do
                        local rRow = g.raidId and (raidsCfg.TryGetDataById and raidsCfg:TryGetDataById(g.raidId) or raidsCfg:GetDataById(g.raidId))
                        if rRow and rRow.MapId == 50302 and rRow.UseItem ~= mapRuneId and rRow.Grade then
                            local mId = (g.mapId and g.mapId > 0) and g.mapId or rRow.EnterMapId
                            for _, goal in ipairs(goals) do
                                local diff = goal.grade - rRow.Grade
                                if diff == 0 then
                                    consider({
                                        raidId = g.raidId, mapId = mId, cost = 10, goalGrade = goal.grade,
                                        slot1 = mapRuneId, slot2 = nil, desc = "🗺️MapRune",
                                        goalMat = goal.mat, goalHave = goal.have, goalTarget = goal.target,
                                    })
                                elseif goal.grade <= 9 and diff == -1 and downCount >= 1 then
                                    consider({
                                        raidId = g.raidId, mapId = mId, cost = 11, goalGrade = goal.grade,
                                        slot1 = mapRuneId, slot2 = RANK_DOWN_ID, desc = "🗺️Map+⬇️Down",
                                        goalMat = goal.mat, goalHave = goal.have, goalTarget = goal.target,
                                    })
                                elseif (goal.grade == 9 or goal.grade == 10) and diff == 1 and upCount >= 1 then
                                    consider({
                                        raidId = g.raidId, mapId = mId, cost = 11, goalGrade = goal.grade,
                                        slot1 = mapRuneId, slot2 = RANK_UP_ID, desc = "🗺️Map+⬆️Up",
                                        goalMat = goal.mat, goalHave = goal.have, goalTarget = goal.target,
                                    })
                                end
                            end
                        end
                    end
                end)
            end
        end

        return best
    end

    local function sendUseRaidItem(itemId, slotIndex)
        if not itemId then return end
        local sent = false
        pcall(function()
            if RaidsManager and RaidsManager.UseRaidItem and RaidsManager.currentTeamInfo then
                RaidsManager.UseRaidItem(itemId, slotIndex)
                sent = true
            end
        end)
        if not sent then
            pcall(function()
                if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.UseRaidItem then
                    ProtocolManager.SendMessage(ProtocolManager.Protocols.UseRaidItem.Name, {
                        itemId = itemId,
                        slotIndex = slotIndex,
                    })
                    sent = true
                elseif Remotes and Remotes:FindFirstChild("UseRaidItem") then
                    Remotes.UseRaidItem:FireServer({
                        itemId = itemId,
                        slotIndex = slotIndex,
                    })
                    sent = true
                end
            end)
        end
    end

    local function waitSlotConfirmed(slotIndex, expectedItemId, timeoutSec)
        local deadline = tick() + (timeoutSec or 1.5)
        while tick() < deadline do
            local ti = RaidsManager and RaidsManager.currentTeamInfo
            if ti then
                local got = (slotIndex == 1) and ti.itemId or ti.itemTwoId
                if tonumber(got) == tonumber(expectedItemId) then
                    return true
                end
            end
            task.wait(0.05)
        end
        return false
    end

    function AQ.applyRunes(plan)
        if not plan then return true end
        if plan.slot1 then
            sendUseRaidItem(plan.slot1, 1)
            if not waitSlotConfirmed(1, plan.slot1, 1.5) then
                sendUseRaidItem(plan.slot1, 1)
                if not waitSlotConfirmed(1, plan.slot1, 1.2) then
                    return false
                end
            end
            task.wait(0.12)
        end
        if plan.slot2 then
            sendUseRaidItem(plan.slot2, 2)
            if not waitSlotConfirmed(2, plan.slot2, 1.5) then
                sendUseRaidItem(plan.slot2, 2)
                if not waitSlotConfirmed(2, plan.slot2, 1.2) then
                    return false
                end
            end
            task.wait(0.12)
        end
        return true
    end

    function AQ.getRaidBtnText(running)
        if raidTypeIndex == 3 then
            return running and "STOP ASC RUNE QUEUE" or "START ASC RUNE QUEUE"
        end
        return running and "DETENER INCURSIÓN AUTO" or "INICIAR INCURSIÓN AUTO"
    end

    function AQ.hasAnyTarget()
        for g = 1, 10 do
            if (tonumber(AQ.targets[g]) or 0) > 0 then
                return true
            end
        end
        return false
    end

    function AQ.updateBtnVisuals()
        local cfg = AQ.getActiveAscMapCfg()
        AQ.syncProgress(cfg)
        local chips = {}
        local doneCount = 0
        local totalSet = 0
        for g = 1, 10 do
            local tgt = tonumber(AQ.targets[g]) or 0
            if tgt > 0 then
                totalSet = totalSet + 1
                local info = AQ.MAT_INFO[g]
                local have = tonumber(AQ.gained[g]) or 0
                if have >= tgt then
                    doneCount = doneCount + 1
                    if info then
                        table.insert(chips, string.format('<font color="#78FF96">✓%s %d/%d</font>', info.mat, have, tgt))
                    end
                elseif have > 0 then
                    if info then
                        table.insert(chips, string.format('<font color="#FFD866">%s %d/%d</font>', info.mat, have, tgt))
                    end
                else
                    if info then
                        table.insert(chips, string.format('<font color="#DCE4FF">%s %d/%d</font>', info.mat, have, tgt))
                    end
                end
            end
        end
        if AQ.ConfigBtn then
            if totalSet == 0 then
                AQ.ConfigBtn.BackgroundColor3 = Color3.fromRGB(62, 42, 85)
                AQ.ConfigBtn.Text = "📝 Elegir objetivo / Runas de mapa"
                AQ.ConfigBtn.TextColor3 = Color3.fromRGB(255, 225, 130)
            elseif doneCount >= totalSet then
                AQ.ConfigBtn.BackgroundColor3 = Color3.fromRGB(30, 68, 42)
                AQ.ConfigBtn.Text = string.format("✅ Completo (%d/%d) | 📝 Elegir objetivo", doneCount, totalSet)
                AQ.ConfigBtn.TextColor3 = Color3.fromRGB(130, 255, 165)
            else
                AQ.ConfigBtn.BackgroundColor3 = Color3.fromRGB(48, 38, 72)
                AQ.ConfigBtn.Text = string.format("📝 Elegir objetivo / Runas mapa (%d/%d completos)", doneCount, totalSet)
                AQ.ConfigBtn.TextColor3 = Color3.fromRGB(235, 210, 255)
            end
        end
        if AQ.ProgressBox then
            if totalSet == 0 then
                AQ.ProgressBox.Text = '<font color="#B8B8CE">ยังไม่ตั้งเป้า — กดปุ่ม 📝 ตั้งเป้า / รูนแมพ ด้านบน</font>'
            else
                AQ.ProgressBox.Text = table.concat(chips, ' <font color="#6E6688">|</font> ')
            end
        end
        if AQ.RuneSummaryLbl then
            local downCnt = AQ.getItemCount(RANK_DOWN_ID)
            local upCnt = AQ.getItemCount(RANK_UP_ID)
            AQ.RuneSummaryLbl.Text = string.format(
                "⬇️Abajo: %d | ⬆️Arriba: %d | 🗺️Runas mapa: %s",
                downCnt,
                upCnt,
                AQ.allowMapRune and "ON" or "OFF"
            )
        end
    end

    function AQ.refreshModal()
        local cfg = AQ.getActiveAscMapCfg()
        AQ.syncProgress(cfg)
        local downCnt = AQ.getItemCount(RANK_DOWN_ID)
        local upCnt = AQ.getItemCount(RANK_UP_ID)

        if AQ.ModalRuneLbl then
            AQ.ModalRuneLbl.Text = string.format("%s | ⬇️Down:%d ⬆️Up:%d", cfg.name, downCnt, upCnt)
        end
        if AQ.ModalMapRuneBtn then
            if AQ.allowMapRune then
                AQ.ModalMapRuneBtn.BackgroundColor3 = Color3.fromRGB(38, 72, 52)
                AQ.ModalMapRuneBtn.Text = "🗺️ Runas de mapa: SÍ"
                AQ.ModalMapRuneBtn.TextColor3 = Color3.fromRGB(140, 255, 170)
            else
                AQ.ModalMapRuneBtn.BackgroundColor3 = Color3.fromRGB(38, 38, 50)
                AQ.ModalMapRuneBtn.Text = "🗺️ Runas de mapa: NO"
                AQ.ModalMapRuneBtn.TextColor3 = Color3.fromRGB(185, 185, 195)
            end
        end

        for g = 1, 10 do
            local r = AQ.ModalRows[g]
            local info = AQ.MAT_INFO[g]
            if r and info then
                local tgt = tonumber(AQ.targets[g]) or 0
                local have = tonumber(AQ.gained[g]) or 0
                local itemId = AQ.getAscDropItemId((cfg.baseId or 935000) + g)
                local bagCnt = itemId and AQ.getItemCount(itemId) or 0
                r.lbl.Text = string.format("%s [%s] %d/%d (hay:%d)", info.mat, info.tier, have, tgt, bagCnt)
                if tgt > 0 and have >= tgt then
                    r.lbl.TextColor3 = Color3.fromRGB(120, 255, 150)
                    r.row.BackgroundColor3 = Color3.fromRGB(22, 40, 28)
                elseif tgt > 0 and have > 0 then
                    r.lbl.TextColor3 = Color3.fromRGB(255, 220, 95)
                    r.row.BackgroundColor3 = Color3.fromRGB(48, 40, 22)
                elseif tgt > 0 then
                    r.lbl.TextColor3 = Color3.fromRGB(215, 225, 255)
                    r.row.BackgroundColor3 = Color3.fromRGB(28, 30, 44)
                else
                    r.lbl.TextColor3 = Color3.fromRGB(150, 150, 165)
                    r.row.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
                end
            end
        end
    end

    if AQ.ConfigBtn then
        AQ.ConfigBtn.MouseButton1Click:Connect(function()
            if AQ.Modal then
                AQ.Modal.Visible = not AQ.Modal.Visible
                if AQ.Modal.Visible then
                    TierModal.Visible = false
                    QuirkTargetModal.Visible = false
                    if OPT.sb and OPT.sb.EnemyModal then OPT.sb.EnemyModal.Visible = false end
                    AQ.refreshModal()
                end
            end
        end)
    end

    if AQ.ResetBtn then
        AQ.ResetBtn.MouseButton1Click:Connect(function()
            AQ.resetSession()
            AQ.updateBtnVisuals()
            if AQ.Modal and AQ.Modal.Visible then
                AQ.refreshModal()
            end
            RaidStatusLabel.Text = "🔁 Farmeo de esta ronda reiniciado a 0"
            saveBotState(isRaidRunning)
        end)
    end
end

do
    function BossAlert.updateVisuals()
        if not BossAlert.Button then return end
        if BossAlert.enabled then
            BossAlert.Button.BackgroundColor3 = Color3.fromRGB(35, 60, 40)
            BossAlert.Button.Text = "Alerta de jefe 1%: ACTIVADA (SÍ - sobre la cabeza)"
            BossAlert.Button.TextColor3 = Color3.fromRGB(120, 255, 150)
        else
            BossAlert.Button.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
            BossAlert.Button.Text = "Alerta de jefe 1%: DESACTIVADA (NO)"
            BossAlert.Button.TextColor3 = Color3.fromRGB(180, 180, 180)
            if BossAlert.billboard and BossAlert.billboard.Enabled then
                BossAlert.billboard.Enabled = false
            end
        end
    end

    function BossAlert.ensureBillboard()
        local char = LocalPlayer.Character
        local head = char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
        if not head then return nil end

        if BossAlert.billboard and BossAlert.billboard.Parent == head then
            return BossAlert.billboard
        end

        if BossAlert.billboard then
            pcall(function() BossAlert.billboard:Destroy() end)
            BossAlert.billboard = nil
        end

        local existing = head:FindFirstChild("AriseBoss1PctAlert")
        if existing then
            pcall(function() existing:Destroy() end)
        end

        local bb = Instance.new("BillboardGui")
        bb.Name = "AriseBoss1PctAlert"
        bb.Size = UDim2.new(0, 195, 0, 42)
        bb.StudsOffset = Vector3.new(0, 3.5, 0)
        bb.AlwaysOnTop = true
        bb.Active = false
        bb.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        bb.Enabled = false
        bb.Parent = head

        local frame = Instance.new("Frame")
        frame.Size = UDim2.new(1, 0, 1, 0)
        frame.BackgroundColor3 = Color3.fromRGB(15, 15, 22)
        frame.BackgroundTransparency = 0.15
        frame.BorderSizePixel = 0
        frame.Parent = bb
        Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 6)

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(60, 60, 80)
        stroke.Thickness = 1.2
        stroke.Parent = frame
        BossAlert.stroke = stroke

        local titleLbl = Instance.new("TextLabel")
        titleLbl.Size = UDim2.new(1, -78, 0, 18)
        titleLbl.Position = UDim2.new(0, 6, 0, 3)
        titleLbl.BackgroundTransparency = 1
        titleLbl.Text = "🎯 Boss 1% Tracker"
        titleLbl.TextColor3 = Color3.fromRGB(220, 220, 230)
        titleLbl.Font = Enum.Font.GothamBold
        titleLbl.TextSize = 10
        titleLbl.TextXAlignment = Enum.TextXAlignment.Left
        titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
        titleLbl.Parent = frame
        BossAlert.titleLabel = titleLbl

        local pctLbl = Instance.new("TextLabel")
        pctLbl.Size = UDim2.new(0, 70, 0, 18)
        pctLbl.Position = UDim2.new(1, -74, 0, 3)
        pctLbl.BackgroundTransparency = 1
        pctLbl.Text = "0.00% / 1%"
        pctLbl.TextColor3 = Color3.fromRGB(255, 215, 100)
        pctLbl.Font = Enum.Font.GothamBold
        pctLbl.TextSize = 10
        pctLbl.TextXAlignment = Enum.TextXAlignment.Right
        pctLbl.Parent = frame
        BossAlert.pctLabel = pctLbl

        local barBg = Instance.new("Frame")
        barBg.Size = UDim2.new(1, -12, 0, 10)
        barBg.Position = UDim2.new(0, 6, 0, 24)
        barBg.BackgroundColor3 = Color3.fromRGB(30, 30, 42)
        barBg.BorderSizePixel = 0
        barBg.Parent = frame
        Instance.new("UICorner", barBg).CornerRadius = UDim.new(0, 4)

        local barFill = Instance.new("Frame")
        barFill.Size = UDim2.new(0, 0, 1, 0)
        barFill.BackgroundColor3 = Color3.fromRGB(255, 185, 50)
        barFill.BorderSizePixel = 0
        barFill.Parent = barBg
        Instance.new("UICorner", barFill).CornerRadius = UDim.new(0, 4)
        BossAlert.barFill = barFill

        BossAlert.billboard = bb
        BossAlert.mainFrame = frame
        return bb
    end

    function BossAlert.startLoop()
        task.spawn(function()
            while ScreenGui and ScreenGui.Parent do
                task.wait(0.12)
                if not BossAlert.enabled then
                    if BossAlert.billboard and BossAlert.billboard.Enabled then
                        BossAlert.billboard.Enabled = false
                    end
                    continue
                end

                local bb = BossAlert.ensureBillboard()
                if not bb then continue end

                local curGuid = BattleService and BattleService.attackEnemyGUID
                if not curGuid then
                    local pInst = PlayerManager and PlayerManager.PlayerInstances and PlayerManager.PlayerInstances[LocalPlayer.UserId]
                    curGuid = pInst and pInst.attackTarget
                    if type(curGuid) == "table" then
                        curGuid = curGuid.guid or (curGuid.data and curGuid.data.guid)
                    end
                end

                local ent = curGuid and EnemyManager and EnemyManager.enemyEntitys and EnemyManager.enemyEntitys[curGuid]
                local now = tick()

                if ent and ent.data then
                    local hp = tonumber(ent.data.hp)
                    local maxHp = tonumber(ent.data.maxHp)
                    local name = ent.data.name or (ent.character and ent.character.Name) or "Boss"

                    if maxHp and maxHp >= 1e7 and hp and hp > 0 then
                        if BossAlert.targetGuid ~= curGuid then
                            BossAlert.targetGuid = curGuid
                            BossAlert.targetName = name
                            BossAlert.targetMaxHp = maxHp
                            BossAlert.targetInitialHp = hp
                            BossAlert.reached1Pct = false
                        end

                        local totalDmg = maxHp - hp
                        local sessionDmg = (BossAlert.targetInitialHp or maxHp) - hp
                        local usedDmg = math.max(totalDmg, sessionDmg, 0)
                        local pct = (usedDmg / maxHp) * 100

                        bb.Enabled = true

                        if pct >= 1.0 then
                            if not BossAlert.reached1Pct then
                                BossAlert.reached1Pct = true
                                BossAlert.lastReachedGuid = curGuid
                                pcall(function()
                                    if SoundManager and SoundManager.PlaySound then
                                        SoundManager.PlaySound(SoundManager.soundType.Sound2D, 160022)
                                    end
                                end)
                            end

                            BossAlert.titleLabel.Text = "🎉 1% REACHED! (" .. tostring(name) .. ")"
                            BossAlert.titleLabel.TextColor3 = Color3.fromRGB(130, 255, 170)
                            BossAlert.pctLabel.Text = string.format("%.2f%%", pct)
                            BossAlert.pctLabel.TextColor3 = Color3.fromRGB(130, 255, 170)
                            BossAlert.barFill.Size = UDim2.new(1, 0, 1, 0)
                            BossAlert.barFill.BackgroundColor3 = Color3.fromRGB(60, 255, 130)
                            if BossAlert.stroke then
                                BossAlert.stroke.Color = Color3.fromRGB(70, 230, 140)
                            end
                            BossAlert.clearAt = now + 4.0
                        else
                            BossAlert.titleLabel.Text = "🎯 " .. tostring(name)
                            BossAlert.titleLabel.TextColor3 = Color3.fromRGB(220, 220, 235)
                            BossAlert.pctLabel.Text = string.format("%.2f%% / 1%%", pct)
                            BossAlert.pctLabel.TextColor3 = Color3.fromRGB(255, 215, 110)
                            BossAlert.barFill.Size = UDim2.new(math.clamp(pct / 1.0, 0, 1), 0, 1, 0)
                            BossAlert.barFill.BackgroundColor3 = Color3.fromRGB(255, 185, 50)
                            if BossAlert.stroke then
                                BossAlert.stroke.Color = Color3.fromRGB(70, 70, 95)
                            end
                        end
                    else
                        if BossAlert.reached1Pct and now < (BossAlert.clearAt or 0) then
                            bb.Enabled = true
                        else
                            bb.Enabled = false
                        end
                    end
                else
                    if BossAlert.reached1Pct and now < (BossAlert.clearAt or 0) then
                        bb.Enabled = true
                    else
                        bb.Enabled = false
                    end
                end
            end
        end)
    end

    if BossAlert.Button then
        BossAlert.Button.MouseButton1Click:Connect(function()
            BossAlert.enabled = not BossAlert.enabled
            BossAlert.updateVisuals()
            updateInfoStats()
            saveBotState(isRaidRunning)
        end)
    end
end

-- ====================================================================

-- ====================================================================
-- ฟังก์ชันและการทำงานของหน้า Quirk & Equip Grade Auto-Reroll
-- ====================================================================
local function getQualityColor(score)
    if quirkTypeIndex == 3 then
        if score >= 10 then
            return Color3.fromRGB(255, 60, 120) -- M Transcendent (Pink/Magenta)
        elseif score == 9 then
            return Color3.fromRGB(80, 240, 255)  -- N Ethereal (Cyan)
        elseif score == 8 then
            return Color3.fromRGB(255, 70, 70)   -- G Primordial (Red)
        elseif score == 7 then
            return Color3.fromRGB(255, 120, 180) -- SS Celestial
        elseif score == 6 then
            return Color3.fromRGB(255, 190, 50)  -- S Mythic Gold
        elseif score == 5 then
            return Color3.fromRGB(200, 120, 255) -- A Legendary Purple
        elseif score == 4 then
            return Color3.fromRGB(80, 180, 255)  -- B Epic Blue
        elseif score == 3 then
            return Color3.fromRGB(80, 230, 200)  -- C Rare Cyan
        elseif score == 2 then
            return Color3.fromRGB(100, 230, 100) -- D Uncommon Green
        else
            return Color3.fromRGB(200, 200, 200) -- E Common White
        end
    else
        if score >= 6 then
            return Color3.fromRGB(255, 80, 80) -- Q6 Red/Cosmic
        elseif score == 5 then
            return Color3.fromRGB(255, 185, 50) -- Q5 Gold/Mythic
        elseif score == 4 then
            return Color3.fromRGB(200, 120, 255) -- Q4 Purple/Legendary
        elseif score == 3 then
            return Color3.fromRGB(80, 180, 255) -- Q3 Blue/Epic
        elseif score == 2 then
            return Color3.fromRGB(100, 230, 100) -- Q2 Green/Rare
        else
            return Color3.fromRGB(200, 200, 200) -- Q1 Common
        end
    end
end

local function syncNativeQuirkPanel()
    pcall(function()
        if UIManager and UIManager.panelDict then
            local slots = (quirkTypeIndex == 1 and HERO_QUIRK_SLOTS) or (quirkTypeIndex == 2 and WEAPON_QUIRK_SLOTS) or EQUIP_GRADE_SLOTS
            local drawId = slots[quirkSlotIndex].drawId
            local qlist = getQuirksForDraw(drawId)

            local panelName = (quirkTypeIndex == 1 and "QuirkNewPanel") or (quirkTypeIndex == 2 and "QuirkWeaponPanel") or "HeroEquipGradePanel"
            local panel = UIManager.panelDict[panelName]
            if panel and panel.autoSelect then
                for _, q in ipairs(qlist) do
                    panel.autoSelect[q.Id] = isTargetQuirk(q.Id, q)
                end
            end
        end
    end)
end

local function rebuildQuirkModalList()
    for _, ch in ipairs(QM.Scroll:GetChildren()) do
        if ch:IsA("GuiObject") then ch:Destroy() end
    end

    if quirkTypeIndex == 3 then
        QModalTitle.Text = "🛡️ Seleccionar grados de equipo objetivo (autodetención)"
        QModalSub.Text = "💡 Girará rápido y se detendrá al obtener un grado seleccionado"
        QM.MythicBtn.Text = "👑 G+"
        QM.LegBtn.Text = "🌟 S+"
    else
        local typeName = (quirkTypeIndex == 1) and "Rasgos de héroe" or "Rasgos de arma"
        QModalTitle.Text = string.format("🎯 Seleccionar %s objetivo (autodetención)", typeName)
        QModalSub.Text = "💡 Girará rápido y se detendrá al obtener un rasgo seleccionado"
        QM.MythicBtn.Text = "🌟 Q5+"
        QM.LegBtn.Text = "✨ Q4+"
    end

    local slots = (quirkTypeIndex == 1 and HERO_QUIRK_SLOTS) or (quirkTypeIndex == 2 and WEAPON_QUIRK_SLOTS) or EQUIP_GRADE_SLOTS
    local drawId = slots[quirkSlotIndex].drawId
    local qlist = getQuirksForDraw(drawId)

    local rowH = 24
    local pad = 2
    for idx, q in ipairs(qlist) do
        local qId = q.Id
        local score = q.Score or q.Order or q.Quality or 1
        local isSelected = isTargetQuirk(qId, q)

        local row = Instance.new("TextButton")
        row.Size = UDim2.new(1, -6, 0, rowH)
        row.Position = UDim2.new(0, 0, 0, (idx - 1) * (rowH + pad))
        row.BackgroundColor3 = isSelected and Color3.fromRGB(35, 50, 40) or Color3.fromRGB(24, 24, 30)
        row.Text = ""
        row.AutoButtonColor = false
        row.ZIndex = 27
        row.Parent = QM.Scroll
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 4)

        local checkLbl = Instance.new("TextLabel")
        checkLbl.Size = UDim2.new(0, 22, 1, 0)
        checkLbl.Position = UDim2.new(0, 4, 0, 0)
        checkLbl.BackgroundTransparency = 1
        checkLbl.Text = isSelected and "[✓]" or "[  ]"
        checkLbl.TextColor3 = isSelected and Color3.fromRGB(120, 255, 120) or Color3.fromRGB(140, 140, 140)
        checkLbl.Font = Enum.Font.GothamBold
        checkLbl.TextSize = 10
        checkLbl.ZIndex = 28
        checkLbl.Parent = row

        local nameLbl = Instance.new("TextLabel")
        nameLbl.Size = UDim2.new(1, -30, 1, 0)
        nameLbl.Position = UDim2.new(0, 28, 0, 0)
        nameLbl.BackgroundTransparency = 1
        if quirkTypeIndex == 3 then
            nameLbl.Text = string.format("[%s] Grado %s (%s)", q.Name or "G", q.Name or "", q.Desc or "")
        else
            nameLbl.Text = string.format("[Q%d] %s (%s)", score, q.QuirksName or "", q.QuirksDes or "")
        end
        nameLbl.TextColor3 = getQualityColor(score)
        nameLbl.Font = Enum.Font.Gotham
        nameLbl.TextSize = 9
        nameLbl.TextXAlignment = Enum.TextXAlignment.Left
        nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
        nameLbl.ZIndex = 28
        nameLbl.Parent = row

        row.MouseButton1Click:Connect(function()
            quirkPresetIndex = (quirkTypeIndex == 3) and 4 or 3 -- Switch to Custom
            quirkCustomTargets[qId] = not isSelected
            rebuildQuirkModalList()
            updateQuirkButtonVisuals()
            syncNativeQuirkPanel()
            saveBotState(isRaidRunning)
        end)
    end

    QM.Scroll.CanvasSize = UDim2.new(0, 0, 0, #qlist * (rowH + pad) + 4)
end

QM.MythicBtn.MouseButton1Click:Connect(function()
    quirkPresetIndex = (quirkTypeIndex == 3) and 4 or 3
    local slots = (quirkTypeIndex == 1 and HERO_QUIRK_SLOTS) or (quirkTypeIndex == 2 and WEAPON_QUIRK_SLOTS) or EQUIP_GRADE_SLOTS
    local drawId = slots[quirkSlotIndex].drawId
    local qlist = getQuirksForDraw(drawId)
    quirkCustomTargets = {}
    local threshold = (quirkTypeIndex == 3) and 8 or 5
    for _, q in ipairs(qlist) do
        local sc = q.Score or q.Order or q.Quality or 1
        if sc >= threshold then quirkCustomTargets[q.Id] = true end
    end
    rebuildQuirkModalList()
    updateQuirkButtonVisuals()
    syncNativeQuirkPanel()
    saveBotState(isRaidRunning)
end)

QM.LegBtn.MouseButton1Click:Connect(function()
    quirkPresetIndex = (quirkTypeIndex == 3) and 4 or 3
    local slots = (quirkTypeIndex == 1 and HERO_QUIRK_SLOTS) or (quirkTypeIndex == 2 and WEAPON_QUIRK_SLOTS) or EQUIP_GRADE_SLOTS
    local drawId = slots[quirkSlotIndex].drawId
    local qlist = getQuirksForDraw(drawId)
    quirkCustomTargets = {}
    local threshold = (quirkTypeIndex == 3) and 6 or 4
    for _, q in ipairs(qlist) do
        local sc = q.Score or q.Order or q.Quality or 1
        if sc >= threshold then quirkCustomTargets[q.Id] = true end
    end
    rebuildQuirkModalList()
    updateQuirkButtonVisuals()
    syncNativeQuirkPanel()
    saveBotState(isRaidRunning)
end)

QM.AllBtn.MouseButton1Click:Connect(function()
    quirkPresetIndex = (quirkTypeIndex == 3) and 4 or 3
    local slots = (quirkTypeIndex == 1 and HERO_QUIRK_SLOTS) or (quirkTypeIndex == 2 and WEAPON_QUIRK_SLOTS) or EQUIP_GRADE_SLOTS
    local drawId = slots[quirkSlotIndex].drawId
    local qlist = getQuirksForDraw(drawId)
    quirkCustomTargets = {}
    for _, q in ipairs(qlist) do
        quirkCustomTargets[q.Id] = true
    end
    rebuildQuirkModalList()
    updateQuirkButtonVisuals()
    syncNativeQuirkPanel()
    saveBotState(isRaidRunning)
end)

QM.ClearBtn.MouseButton1Click:Connect(function()
    quirkPresetIndex = (quirkTypeIndex == 3) and 4 or 3
    quirkCustomTargets = {}
    rebuildQuirkModalList()
    updateQuirkButtonVisuals()
    syncNativeQuirkPanel()
    saveBotState(isRaidRunning)
end)

function updateQuirkStatusLabels()
    local guid, entityName, curQId, curQName = getCurrentQuirkEntity()
    local count, slotData = getQuirkCoreCount()

    local countStr = tostring(count)
    if count >= 1000000 then
        countStr = string.format("%.1fM", count / 1000000)
    elseif count >= 1000 then
        countStr = string.format("%.1fK", count / 1000)
    end

    local typeName = (quirkTypeIndex == 1) and "Héroe" or (quirkTypeIndex == 2 and "Arma" or "Equipo")
    QuirkHeroLabel.Text = string.format("%s: %s | Actual: %s", typeName, entityName, curQName)
    QuirkCoreLabel.Text = string.format("Disponibles: %s x%s", slotData.short, countStr)
end

function updateQuirkButtonVisuals()
    if quirkTypeIndex == 1 then
        QuirkTypeBtn.Text = "🔮 Modo: 👤 Rasgo de héroe"
        QuirkTypeBtn.BackgroundColor3 = Color3.fromRGB(45, 35, 60)
        QuirkTypeBtn.TextColor3 = Color3.fromRGB(220, 170, 255)
    elseif quirkTypeIndex == 2 then
        QuirkTypeBtn.Text = "🔮 Modo: ⚔️ Rasgo de arma"
        QuirkTypeBtn.BackgroundColor3 = Color3.fromRGB(35, 50, 60)
        QuirkTypeBtn.TextColor3 = Color3.fromRGB(150, 220, 255)
    else
        QuirkTypeBtn.Text = "🔮 Modo: 🛡️ Grado de equipo"
        QuirkTypeBtn.BackgroundColor3 = Color3.fromRGB(60, 45, 30)
        QuirkTypeBtn.TextColor3 = Color3.fromRGB(255, 205, 120)
    end

    local slots = (quirkTypeIndex == 1 and HERO_QUIRK_SLOTS) or (quirkTypeIndex == 2 and WEAPON_QUIRK_SLOTS) or EQUIP_GRADE_SLOTS
    local slotData = slots[quirkSlotIndex] or slots[1]
    QuirkSlotBtn.Text = "📍 Ranura: " .. slotData.name
    
    local presets = (quirkTypeIndex == 3) and GRADE_PRESET_MODES or QUIRK_PRESET_MODES
    local curPreset = presets[quirkPresetIndex] or presets[1]
    QuirkPresetBtn.Text = curPreset.name
    QuirkSpeedBtn.Text = QUIRK_SPEED_MODES[quirkSpeedIndex].name

    if isQuirkRunning then
        ToggleQuirkBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
        ToggleQuirkBtn.Text = "DETENER REROLL AUTO"
    else
        ToggleQuirkBtn.BackgroundColor3 = Color3.fromRGB(50, 180, 50)
        ToggleQuirkBtn.Text = "INICIAR REROLL AUTO"
    end

    updateQuirkStatusLabels()
end

QuirkTypeBtn.MouseButton1Click:Connect(function()
    quirkTypeIndex = quirkTypeIndex + 1
    if quirkTypeIndex > 3 then quirkTypeIndex = 1 end
    quirkSlotIndex = 1
    quirkPresetIndex = 1
    quirkCustomTargets = {}
    updateQuirkButtonVisuals()
    syncNativeQuirkPanel()
    saveBotState(isRaidRunning)
end)

QuirkSlotBtn.MouseButton1Click:Connect(function()
    quirkSlotIndex = quirkSlotIndex + 1
    if quirkSlotIndex > 3 then quirkSlotIndex = 1 end
    updateQuirkButtonVisuals()
    syncNativeQuirkPanel()
    saveBotState(isRaidRunning)
end)

QuirkPresetBtn.MouseButton1Click:Connect(function()
    local presets = (quirkTypeIndex == 3) and GRADE_PRESET_MODES or QUIRK_PRESET_MODES
    quirkPresetIndex = quirkPresetIndex + 1
    if quirkPresetIndex > #presets then quirkPresetIndex = 1 end
    updateQuirkButtonVisuals()
    syncNativeQuirkPanel()
    saveBotState(isRaidRunning)
end)

QuirkSpeedBtn.MouseButton1Click:Connect(function()
    quirkSpeedIndex = quirkSpeedIndex + 1
    if quirkSpeedIndex > #QUIRK_SPEED_MODES then quirkSpeedIndex = 1 end
    updateQuirkButtonVisuals()
    saveBotState(isRaidRunning)
end)

QuirkPickTargetBtn.MouseButton1Click:Connect(function()
    rebuildQuirkModalList()
    QuirkTargetModal.Visible = not QuirkTargetModal.Visible
end)

local function autoQuirkLoop()
    quirkRollCount = 0
    QuirkStatusLabel.TextColor3 = Color3.fromRGB(200, 200, 255)
    local modeTitle = (quirkTypeIndex == 3 and "Grado de equipo" or (quirkTypeIndex == 2 and "Rasgo de arma" or "Rasgo de héroe"))
    QuirkStatusLabel.Text = string.format("Estado: Iniciando reroll automático de %s...", modeTitle)

    while isQuirkRunning do
        ensureManagers()
        local entityGuid, entityName, curQId, curQName = getCurrentQuirkEntity()
        if not entityGuid then
            QuirkStatusLabel.TextColor3 = Color3.fromRGB(255, 100, 100)
            if quirkTypeIndex == 3 then
                QuirkStatusLabel.Text = "Estado: ❌ ¡Selecciona un equipo de héroe en el menú de grados!"
            else
                QuirkStatusLabel.Text = "Estado: ❌ ¡Selecciona héroe/arma en el menú de rasgos!"
            end
            isQuirkRunning = false
            updateQuirkButtonVisuals()
            break
        end

        local coreCount, slotData = getQuirkCoreCount()
        if coreCount < 1 then
            QuirkStatusLabel.TextColor3 = Color3.fromRGB(255, 100, 100)
            QuirkStatusLabel.Text = string.format("Estado: ❌ ¡Se agotó %s! Detenido.", slotData.short)
            pcall(function()
                if SoundManager and SoundManager.PlaySound then
                    SoundManager.PlaySound(SoundManager.soundType.Sound2D, 160022)
                end
            end)
            isQuirkRunning = false
            updateQuirkButtonVisuals()
            break
        end

        local drawId = slotData.drawId

        -- ตรวจสอบ Gamepass การสุ่ม 100x (AutoRandomHeroQuirk / AutoRandomWeaponQuirk / AutoRandomHeroEquipGrade)
        local multiCount = 1
        pcall(function()
            if PlayerManager and PlayerManager.propSystem and PlayerManager.propSystem.GetPropValue then
                local propId = (quirkTypeIndex == 1 and 30) or (quirkTypeIndex == 2 and 32) or 34
                multiCount = math.floor(PlayerManager.propSystem:GetPropValue(propId) or 1)
            end
        end)
        local isBatch100 = (multiCount > 1)

        -- รวบรวม Quirk / Grade เป้าหมายที่เลือกไว้ เพื่อส่งเป็น stopQuirkIds / stopGradeIds ให้ Server
        local stopQuirkIds = {}
        local qlist = getQuirksForDraw(drawId)
        for _, q in ipairs(qlist) do
            if isTargetQuirk(q.Id, q) then
                table.insert(stopQuirkIds, q.Id)
            end
        end
        if #stopQuirkIds == 0 then
            for _, q in ipairs(qlist) do
                local sc = q.Score or q.Order or q.Quality or 1
                local th = (quirkTypeIndex == 3) and 8 or 5
                if sc >= th then table.insert(stopQuirkIds, q.Id) end
            end
        end

        local rolledResult = nil

        -- ยิงคำสั่งสุ่ม Quirk / Grade
        pcall(function()
            if isBatch100 then
                -- โหมด 100x Gamepass: สุ่มทีละ 100 อันผ่าน AutoRandom Server API
                if quirkTypeIndex == 1 then
                    if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.AutoRandomHeroQuirk then
                        rolledResult = ProtocolManager.SendMessage(ProtocolManager.Protocols.AutoRandomHeroQuirk.Name, {
                            heroGuid = entityGuid,
                            drawId = drawId,
                            stopQuirkIds = stopQuirkIds
                        })
                    elseif Remotes and Remotes.AutoRandomHeroQuirk then
                        rolledResult = Remotes.AutoRandomHeroQuirk:InvokeServer({
                            heroGuid = entityGuid,
                            drawId = drawId,
                            stopQuirkIds = stopQuirkIds
                        })
                    end
                elseif quirkTypeIndex == 2 then
                    if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.AutoRandomWeaponQuirk then
                        rolledResult = ProtocolManager.SendMessage(ProtocolManager.Protocols.AutoRandomWeaponQuirk.Name, {
                            guid = entityGuid,
                            drawId = drawId,
                            stopQuirkIds = stopQuirkIds
                        })
                    elseif Remotes and Remotes.AutoRandomWeaponQuirk then
                        rolledResult = Remotes.AutoRandomWeaponQuirk:InvokeServer({
                            guid = entityGuid,
                            drawId = drawId,
                            stopQuirkIds = stopQuirkIds
                        })
                    end
                else
                    -- Equip Grade (AutoRandomHeroEquipGrade)
                    if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.AutoRandomHeroEquipGrade then
                        rolledResult = ProtocolManager.SendMessage(ProtocolManager.Protocols.AutoRandomHeroEquipGrade.Name, {
                            guid = entityGuid,
                            drawId = drawId,
                            stopGradeIds = stopQuirkIds
                        })
                    elseif Remotes and Remotes.AutoRandomHeroEquipGrade then
                        rolledResult = Remotes.AutoRandomHeroEquipGrade:InvokeServer({
                            guid = entityGuid,
                            drawId = drawId,
                            stopGradeIds = stopQuirkIds
                        })
                    end
                end
            else
                -- โหมดสุ่มทีละ 1 ชิ้นปกติ
                if quirkTypeIndex == 1 then
                    if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.RandomHeroQuirk then
                        rolledResult = ProtocolManager.SendMessage(ProtocolManager.Protocols.RandomHeroQuirk.Name, {
                            heroGuid = entityGuid,
                            drawId = drawId
                        })
                    elseif Remotes and Remotes.RandomHeroQuirk then
                        rolledResult = Remotes.RandomHeroQuirk:InvokeServer({
                            heroGuid = entityGuid,
                            drawId = drawId
                        })
                    end
                elseif quirkTypeIndex == 2 then
                    if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.RandomWeaponQuirk then
                        rolledResult = ProtocolManager.SendMessage(ProtocolManager.Protocols.RandomWeaponQuirk.Name, {
                            guid = entityGuid,
                            drawId = drawId
                        })
                    elseif Remotes and Remotes.RandomWeaponQuirk then
                        rolledResult = Remotes.RandomWeaponQuirk:InvokeServer({
                            guid = entityGuid,
                            drawId = drawId
                        })
                    end
                else
                    -- Equip Grade (RandomHeroEquipGrade)
                    if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.RandomHeroEquipGrade then
                        rolledResult = ProtocolManager.SendMessage(ProtocolManager.Protocols.RandomHeroEquipGrade.Name, {
                            guid = entityGuid,
                            drawId = drawId
                        })
                    elseif Remotes and Remotes.RandomHeroEquipGrade then
                        rolledResult = Remotes.RandomHeroEquipGrade:InvokeServer({
                            guid = entityGuid,
                            drawId = drawId
                        })
                    end
                end
            end
        end)

        local rolledId = rolledResult and ((rolledResult.data and rolledResult.data.grade) or rolledResult.finalResultId or rolledResult.quirkId)

        if rolledResult and rolledId then
            local countThisBatch = (rolledResult.gradeIds and #rolledResult.gradeIds) or (rolledResult.quirkIds and #rolledResult.quirkIds) or 1
            quirkRollCount = quirkRollCount + countThisBatch

            -- อัปเดตข้อมูลตัวละครและ Quirk / Grade ใน Client ทันที
            pcall(function()
                if quirkTypeIndex == 1 then
                    if PlayerManager.localPlayerData and PlayerManager.localPlayerData.heros and PlayerManager.localPlayerData.heros[entityGuid] then
                        local heroData = PlayerManager.localPlayerData.heros[entityGuid]
                        if not heroData.quirks then heroData.quirks = {} end
                        heroData.quirks[quirkSlotIndex] = rolledId
                        if heroData.isEquip and PlayerManager.UpdateProp then
                            PlayerManager.UpdateProp("heroQuirk", nil, true)
                        end
                    end
                elseif quirkTypeIndex == 2 then
                    if PlayerManager.localPlayerData and PlayerManager.localPlayerData.weapons and PlayerManager.localPlayerData.weapons[entityGuid] then
                        local wData = PlayerManager.localPlayerData.weapons[entityGuid]
                        if not wData.quirks then wData.quirks = {} end
                        wData.quirks[quirkSlotIndex] = rolledId
                        if wData.isEquip and PlayerManager.UpdateProp then
                            PlayerManager.UpdateProp("weaponQuirk", nil, true)
                        end
                    end
                else
                    if PlayerManager.localPlayerData and PlayerManager.localPlayerData.heroEquips and PlayerManager.localPlayerData.heroEquips[entityGuid] then
                        if rolledResult.data then
                            PlayerManager.localPlayerData.heroEquips[entityGuid] = rolledResult.data
                        else
                            PlayerManager.localPlayerData.heroEquips[entityGuid].grade = rolledId
                        end
                        if PlayerManager.UpdateProp then
                            PlayerManager.UpdateProp("heroEquip", nil, true)
                        end
                    end
                end

                -- อัปเดต Pity / Fallbacks
                if rolledResult.fallbacks and PlayerManager.localPlayerData and PlayerManager.localPlayerData.fallbacks then
                    for k, v in pairs(rolledResult.fallbacks) do
                        PlayerManager.localPlayerData.fallbacks[k] = v
                    end
                end

                -- อัปเดต Panel เกมถ้าเปิดอยู่บนจอ ให้แสดง Quirk, Pity และจำนวน Core/Stone ล่าสุดทันที
                if UIManager and UIManager.panelDict then
                    local qp = UIManager.panelDict["QuirkNewPanel"]
                    if qp and qp.panelInstance and qp.panelInstance.Enabled then
                        if qp.UpdateHeroCell and qp.selectHeroBtn then
                            pcall(function() qp:UpdateHeroCell(qp.selectHeroBtn.HeroFrame, PlayerManager.localPlayerData.heros[entityGuid]) end)
                        end
                        if qp.UpdateProgressFrame then pcall(function() qp:UpdateProgressFrame() end) end
                        if qp.UpdateItemFrame then pcall(function() qp:UpdateItemFrame() end) end
                    end
                    local wp = UIManager.panelDict["QuirkWeaponPanel"]
                    if wp and wp.panelInstance and wp.panelInstance.Enabled then
                        if wp.UpdateWeaponCell and wp.selectWeaponBtn then
                            pcall(function() wp:UpdateWeaponCell(wp.selectWeaponBtn.WeaponFrame, PlayerManager.localPlayerData.weapons[entityGuid]) end)
                        end
                        if wp.UpdateProgressFrame then pcall(function() wp:UpdateProgressFrame() end) end
                        if wp.UpdateItemFrame then pcall(function() wp:UpdateItemFrame() end) end
                    end
                    local hp = UIManager.panelDict["HeroEquipGradePanel"]
                    if hp and hp.panelInstance and hp.panelInstance.Enabled then
                        if hp.UpdateSelectFrame then pcall(function() hp:UpdateSelectFrame() end) end
                        if hp.UpdateHeroEquipList then pcall(function() hp:UpdateHeroEquipList() end) end
                        if hp.UpdateItemFrame then pcall(function() hp:UpdateItemFrame() end) end
                        if hp.UpdateProgressFrame then pcall(function() hp:UpdateProgressFrame() end) end
                    end
                end
            end)

            -- ค้นหาข้อมูล Quirk / Grade ที่สุ่มได้
            local qCfg = nil
            if quirkTypeIndex == 3 then
                pcall(function()
                    if ConfigManager and ConfigManager.GetConfig then
                        qCfg = ConfigManager.GetConfig("HeroEquipGrade"):GetDataById(rolledId)
                    end
                end)
                if not qCfg and STATIC_EQUIP_GRADE_POOLS[drawId] then
                    for _, sg in ipairs(STATIC_EQUIP_GRADE_POOLS[drawId]) do
                        if sg.Id == rolledId then qCfg = sg break end
                    end
                end
            else
                pcall(function()
                    if ConfigManager and ConfigManager.GetConfig then
                        qCfg = ConfigManager.GetConfig("QuirksNew"):GetDataById(rolledId)
                    end
                end)
                if not qCfg and STATIC_QUIRK_POOLS[drawId] then
                    for _, sq in ipairs(STATIC_QUIRK_POOLS[drawId]) do
                        if sq.Id == rolledId then qCfg = sq break end
                    end
                end
            end

            local qName = ""
            local qScore = (qCfg and (qCfg.Score or qCfg.Order or qCfg.Quality)) or 1
            if quirkTypeIndex == 3 then
                qName = (qCfg and qCfg.Name) and ("Grado " .. qCfg.Name .. string.format(" (x%d%%)", qCfg.Scale or 100)) or ("Grado " .. tostring(rolledId))
            else
                qName = (qCfg and qCfg.QuirksName) or ("Quirk " .. tostring(rolledId))
            end

            -- ตรวจสอบเงื่อนไขว่าตรงกับ Quirk / Grade ที่ล็อคไว้หรือไม่
            local isHitTarget = isTargetQuirk(rolledId, qCfg)

            updateQuirkStatusLabels()

            if isHitTarget then
                -- สำเร็จ! ได้เป้าหมาย หยุดทันที 100% ไม่สุ่มต่อ
                isQuirkRunning = false
                QuirkStatusLabel.TextColor3 = Color3.fromRGB(100, 255, 100)
                if quirkTypeIndex == 3 then
                    QuirkStatusLabel.Text = string.format("🎉 ¡GANADO: %s! [Tiradas totales: %d]", qName, quirkRollCount)
                else
                    QuirkStatusLabel.Text = string.format("🎉 ¡GANADO: %s (Q%d)! [Tiradas totales: %d]", qName, qScore, quirkRollCount)
                end
                pcall(function()
                    if SoundManager and SoundManager.PlaySound then
                        SoundManager.PlaySound(SoundManager.soundType.Sound2D, 160021)
                    end
                end)
                updateQuirkButtonVisuals()
                break
            else
                QuirkStatusLabel.TextColor3 = Color3.fromRGB(220, 220, 150)
                if isBatch100 then
                    QuirkStatusLabel.Text = string.format("Tirando [100x] (#%d): %s...", quirkRollCount, qName)
                else
                    QuirkStatusLabel.Text = string.format("Tirando (#%d): %s...", quirkRollCount, qName)
                end
            end
        else
            task.wait(0.2)
        end

        local delaySec = QUIRK_SPEED_MODES[quirkSpeedIndex] and QUIRK_SPEED_MODES[quirkSpeedIndex].delay or 0.15
        task.wait(delaySec)
    end

    if not isQuirkRunning and not QuirkStatusLabel.Text:find("WON") and not QuirkStatusLabel.Text:find("Out of") then
        QuirkStatusLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
        QuirkStatusLabel.Text = "Estado: Detenido"
    end
    updateQuirkButtonVisuals()
end

ToggleQuirkBtn.MouseButton1Click:Connect(function()
    isQuirkRunning = not isQuirkRunning
    if isQuirkRunning then
        if isRaidRunning then
            isRaidRunning = false
            ToggleRaidBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
            ToggleRaidBtn.Text = (OPT and OPT.ascQueue and OPT.ascQueue.getRaidBtnText) and OPT.ascQueue.getRaidBtnText(false) or "INICIAR INCURSIÓN AUTO"
            RaidStatusLabel.Text = "Estado: Inactivo"
        end
        if isFarmRunning then
            isFarmRunning = false
            ToggleFarmBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
            ToggleFarmBtn.Text = "INICIAR FARMEO DE MAPAS"
            FarmStatusLabel.Text = "Estado: Inactivo"
        end
        if OPT and OPT.sb and OPT.sb.isRunning and OPT.sb.stop then
            OPT.sb.raidLinked = false
            OPT.sb.stop()
        end
        syncNativeQuirkPanel()
        updateQuirkButtonVisuals()
        task.spawn(autoQuirkLoop)
    else
        updateQuirkButtonVisuals()
    end
end)

-- ลูปทำงาน: ตีมอนทั้งแมพ (Auto Farm All Mobs Loop)
-- ====================================================================
local function autoFarmMapLoop()
    farmGen = farmGen + 1
    local myGen = farmGen
    removeSafePlatform()
    local lastSeenGuids = {}
    local candidateIndex = 1
    local lockedFarmGuid = nil
    local lockedFarmLastHp = nil
    local lockedFarmLastHpDropAt = 0
    local farmDeadGhostGuids = {}
    local farmStuckCooldownUntil = {}
    local farmStuckFailCount = {}
    local serverConfirmedAlive = {}
    local lastServerAcceptedClickGuid = nil

    while isFarmRunning and myGen == farmGen do
        ensureManagers()
        if hideDropsEnabled then applyDropVisibility() end
        local hrp = getRootPart()
        if not hrp then
            FarmStatusLabel.Text = "Estado: Esperando personaje..."
            task.wait(0.5)
            continue
        end

        local now = tick()
        local rawEnemies = getAllMapEnemies()
        local allEnemies = {}
        local bySpawnName = {}

        -- กรองศพค้าง (DeathM1) และตรวจสอบกรณีมอนซ้อนจุดเกิดเดียวกัน (spawnName ซ้ำกันใน Infinity Tower 50301/50303)
        for _, enemy in ipairs(rawEnemies) do
            local guid = enemy.guid
            local m = enemy.model
            local ent = enemy.entity or (EnemyManager and EnemyManager.enemyEntitys and EnemyManager.enemyEntitys[guid])
            local hasDeathM1 = m and m:FindFirstChild("DeathM1", true) ~= nil
            local isGhost = farmDeadGhostGuids[guid] == true

            if not hasDeathM1 and not isGhost and ent and ent.isLive ~= false and ent.isDeathEffectPlayed ~= true then
                local sName = ent.data and ent.data.spawnName and tostring(ent.data.spawnName) or nil
                enemy.spawnName = sName
                if sName then
                    local prev = bySpawnName[sName]
                    if prev then
                        local prevFails = farmStuckFailCount[prev.guid] or 0
                        local curFails = farmStuckFailCount[guid] or 0
                        if curFails < prevFails then
                            bySpawnName[sName] = enemy
                        end
                    else
                        bySpawnName[sName] = enemy
                    end
                end
                table.insert(allEnemies, enemy)
            end
        end

        -- คำนวณสถานะติดบัคซ้อนกัน (isStuckCooldown) และรวบรวม GUID มอนที่ยืนทับพิกัดเดียวกัน (ระยะ <= 8.5 studs)
        for i = 1, #allEnemies do
            local a = allEnemies[i]
            local sKey = a.spawnName
            local preferred = sKey and bySpawnName[sKey]
            local isDupSpawn = (preferred ~= nil and preferred.guid ~= a.guid)
            local stuckUntil = farmStuckCooldownUntil[a.guid] or 0
            a.isStuckCooldown = (now < stuckUntil) or isDupSpawn
            a.stuckFails = farmStuckFailCount[a.guid] or 0

            local stacks = {}
            for j = 1, #allEnemies do
                if i ~= j then
                    local b = allEnemies[j]
                    if a.pos and b.pos and (a.pos - b.pos).Magnitude <= 8.5 then
                        table.insert(stacks, b.guid)
                    end
                end
            end
            a.stackedGuids = stacks
        end

        MobCountLabel.Text = "Monstruos vivos en el mapa: " .. #allEnemies

        if #allEnemies == 0 then
            local deadCount = 0
            for _ in pairs(lastSeenGuids) do
                deadCount = deadCount + 1
            end
            if deadCount > 0 then
                mobKillCount = mobKillCount + deadCount
                updateInfoStats()
            end
            lastSeenGuids = {}
            candidateIndex = 1
            lockedFarmGuid = nil
            FarmStatusLabel.Text = "Estado: ¡Mapa despejado! Esperando..."
            task.wait(0.35)
            continue
        end

        -- คัดกรองตาม Filter (All, Boss Only, Normal Only) และตัดเฉพาะ Dummy จริงหรือค่า HP ผิดปกติออก (ไม่ตัดมอนเลือด > 1e30 ใน Infinity Tower ชั้น 60+ / Gojo)
        local candidates = {}
        local candidateByGuid = {}
        local currentAliveGuids = {}
        for _, enemy in ipairs(allEnemies) do
            local lowerName = tostring(enemy.name or ""):lower()
            local hpInvalid = (enemy.hp and (enemy.hp == math.huge or enemy.hp ~= enemy.hp))
                or (enemy.maxHp and (enemy.maxHp == math.huge or enemy.maxHp ~= enemy.maxHp))
            local isDummy = (lowerName:find("dummy") ~= nil) or hpInvalid
            if not isDummy then
                local isBoss = (enemy.level == 99 or enemy.name:lower():find("boss") ~= nil)
                local match = false
                if farmFilterIndex == 1 then
                    match = true
                elseif farmFilterIndex == 2 and isBoss then
                    match = true
                elseif farmFilterIndex == 3 and not isBoss then
                    match = true
                end

                local farEnough = true
                if enemy.pos and hrp.Position then
                    farEnough = (enemy.pos - hrp.Position).Magnitude <= (ENKY_farmRange or 2000)
                end
                if match and farEnough then
                    table.insert(candidates, enemy)
                    candidateByGuid[enemy.guid] = enemy
                    currentAliveGuids[enemy.guid] = true
                end
            end
        end

        -- อัปเดตสถิติ Kill Count สำหรับมอนสเตอร์ที่ตายไปแล้ว
        local killedThisTick = 0
        for prevGuid, _ in pairs(lastSeenGuids) do
            if not currentAliveGuids[prevGuid] then
                killedThisTick = killedThisTick + 1
            end
        end
        if killedThisTick > 0 then
            mobKillCount = mobKillCount + killedThisTick
            updateInfoStats()
        end
        lastSeenGuids = currentAliveGuids

        if #candidates == 0 then
            candidateIndex = 1
            lockedFarmGuid = nil
            FarmStatusLabel.Text = "Estado: Esperando tipo de objetivo..."
            task.wait(0.4)
            continue
        end

        -- จัดลำดับ: ตัวที่ไม่ติดคูลดาวน์บัคซ้อนกันมาก่อนเสมอ -> ตัวที่จำนวนครั้งค้างน้อยกว่า -> Boss Priority -> ระยะใกล้สุด
        local myPos = hrp.Position
        table.sort(candidates, function(a, b)
            if a.isStuckCooldown ~= b.isStuckCooldown then
                return not a.isStuckCooldown
            end
            if (a.stuckFails or 0) ~= (b.stuckFails or 0) then
                return (a.stuckFails or 0) < (b.stuckFails or 0)
            end
            if bossPriorityEnabled then
                local aIsBoss = (a.level == 99 or a.name:lower():find("boss") ~= nil)
                local bIsBoss = (b.level == 99 or b.name:lower():find("boss") ~= nil)
                if aIsBoss and not bIsBoss then return true end
                if not aIsBoss and bIsBoss then return false end
            end
            return (a.pos - myPos).Magnitude < (b.pos - myPos).Magnitude
        end)

        -- [คำสั่งผู้ใช้] ยืนอยู่กับที่ ไม่วาป ไม่ขยับตำแหน่ง
        pcall(function()
            hrp.AssemblyLinearVelocity = Vector3.new(0, hrp.AssemblyLinearVelocity.Y, 0)
            hrp.AssemblyAngularVelocity = Vector3.zero
        end)

        -- ล็อคตีเป้าหมายเดิมจนกว่าจะตายหรือเลือดไม่ลดเกิน ~1 วินาที (ป้องกันสลับเป้าทุก 0.4s จนสกิลเงาโดนยกเลิกกลางคัน)
        local target = nil
        if lockedFarmGuid and candidateByGuid[lockedFarmGuid] and not candidateByGuid[lockedFarmGuid].isStuckCooldown then
            target = candidateByGuid[lockedFarmGuid]
        else
            if candidateIndex > #candidates then candidateIndex = 1 end
            target = candidates[candidateIndex]
            if target and target.isStuckCooldown and not candidates[1].isStuckCooldown then
                target = candidates[1]
                candidateIndex = 1
            end
            lockedFarmGuid = target and target.guid or nil
            lockedFarmLastHp = target and tonumber(target.hp) or nil
            lockedFarmLastHpDropAt = tick()
        end

        local guid = target.guid
        local pos = target.pos
        local model = target.model
        local stackedGuids = target.stackedGuids or {}

        if pos then
            -- หันหน้าเข้าหาเป้าหมายเพื่อให้ท่าทางการโจมตีดูเป็นธรรมชาติ
            pcall(function()
                local lookTarget = Vector3.new(pos.X, hrp.Position.Y, pos.Z)
                if (lookTarget - hrp.Position).Magnitude > 0.1 then
                    hrp.CFrame = CFrame.lookAt(hrp.Position, lookTarget)
                end
            end)

            -- แจ้งเป้าหมายไปยังเซิร์ฟเวอร์แบบไม่ซ้ำซ้อน (ลดการชนกันระหว่าง Remotes.ClickEnemy กับ AgentManager จนถูกเข้าใจผิดว่าเป็นมอนผี)
            if Remotes and Remotes.ClickEnemy then
                if lastServerAcceptedClickGuid ~= guid then
                    local clickGuid = guid
                    local clickPos = pos
                    local wasAlreadyTargeted = (BattleService and BattleService.attackEnemyGUID == clickGuid)
                    lastServerAcceptedClickGuid = clickGuid
                    task.spawn(function()
                        local ok, res = pcall(function()
                            return Remotes.ClickEnemy:InvokeServer({ enemyGuid = clickGuid, enemyPos = clickPos })
                        end)
                        if ok then
                            local cEnt = EnemyManager and EnemyManager.enemyEntitys and EnemyManager.enemyEntitys[clickGuid]
                            if res == true then
                                serverConfirmedAlive[clickGuid] = true
                                if cEnt and cEnt.ShowHpBar then
                                    pcall(cEnt.ShowHpBar, cEnt)
                                end
                            elseif res == false then
                                if wasAlreadyTargeted and cEnt and cEnt.isLive ~= false and not (cEnt.data and cEnt.data.hp and cEnt.data.hp <= 0) then
                                    serverConfirmedAlive[clickGuid] = true
                                else
                                    if lastServerAcceptedClickGuid == clickGuid then
                                        lastServerAcceptedClickGuid = nil
                                    end
                                    if not serverConfirmedAlive[clickGuid] then
                                        farmStuckFailCount[clickGuid] = (farmStuckFailCount[clickGuid] or 0) + 1
                                        farmStuckCooldownUntil[clickGuid] = tick() + 4.0
                                        if farmStuckFailCount[clickGuid] >= 3 and EnemyManager and EnemyManager.DestroyEnemy then
                                            farmDeadGhostGuids[clickGuid] = true
                                            pcall(EnemyManager.DestroyEnemy, clickGuid)
                                        end
                                    end
                                end
                            end
                        else
                            if lastServerAcceptedClickGuid == clickGuid then
                                lastServerAcceptedClickGuid = nil
                            end
                        end
                    end)
                end
            else
                pcall(function()
                    AgentManager.SendEvent(AgentManager.EventNames.ClickEnemy, { enemyGuid = guid, enemyCharacter = model })
                end)
            end

            -- สั่งกองทัพเงาเข้าประกบเป้าหมายและโจมตี (ใช้ความสูงเหนือพื้นจริง ไม่จมแมพ)
            deployHeroesToTarget(pos, guid)

            if BattleService then
                BattleService.attackEnemyGUID = guid
                BattleService.attackDebounce = false
            end
        end

        -- ส่ง Packet โจมตีของผู้เล่นไปยังเป้าหมายหลัก และหากมีมอนซ้อนกัน (stackedGuids ใน Infinity Tower) ให้กวาดตีทุกตัวในกองพร้อมกัน
        local function sendPlayerAttackToGuid(tGuid)
            local attackPacket = { attackEnemyGUID = tGuid, autoClickEnemyGUID = tGuid }
            pcall(function()
                if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.PlayerClickAttack then
                    ProtocolManager.SendMessage(ProtocolManager.Protocols.PlayerClickAttack.Name, attackPacket)
                elseif Remotes and Remotes.PlayerClickAttack then
                    Remotes.PlayerClickAttack:FireServer(attackPacket)
                end
            end)
        end

        sendPlayerAttackToGuid(guid)
        if #stackedGuids > 0 then
            for sIdx = 1, math.min(4, #stackedGuids) do
                sendPlayerAttackToGuid(stackedGuids[sIdx])
            end
        end

        -- ปลดปล่อย Weapon Skill / ตีธรรมดาผ่านหน้า UI
        local mainPanel = UIManager and UIManager.panelDict and UIManager.panelDict[UIManager.UIPanelName.MainPanel]
        if mainPanel then
            if mainPanel.weaponSkillBtn and mainPanel.weaponSkillBtn.Visible then
                mainPanel.isCanClickWeaponSkillBtn = true
                if mainPanel.weaponSkillTimer then mainPanel.weaponSkillTimer = 0 end
                pcall(function() mainPanel:OnWeaponSkillBtnClick() end)
            else
                mainPanel.isCanClick = true
                pcall(function() mainPanel:OnPlayerAttackBtnClick() end)
            end
        end

        local ent = EnemyManager and EnemyManager.enemyEntitys and EnemyManager.enemyEntitys[guid]
        local curHp = (ent and ent.data and ent.data.hp) or target.hp or "--"
        local stackTag = (#stackedGuids > 0) and string.format(" [Stack:%d]", #stackedGuids + 1) or ""
        FarmStatusLabel.Text = string.format("Farming: %s (HP: %s)%s [%d/%d]", target.name, tostring(curHp), stackTag, candidateIndex, #candidates)

        if hideDropsEnabled then
            dismissRewardPopups()
        end

        -- ตรวจสอบการตายและตรวจจับมอนบัคซ้อนกันที่ตีไม่เข้า (Fast Kill + Overlap Stall Detector)
        local targetDied = false
        for checkTick = 1, 5 do
            task.wait(0.1)
            local checkEnt = EnemyManager and EnemyManager.enemyEntitys and EnemyManager.enemyEntitys[guid]
            local hpNow = checkEnt and checkEnt.data and tonumber(checkEnt.data.hp)
            local hasDeathM1 = model and model:FindFirstChild("DeathM1", true) ~= nil

            if not checkEnt or checkEnt.isLive == false or checkEnt.isDeathEffectPlayed == true or (hpNow and hpNow <= 0) or hasDeathM1 then
                targetDied = true
                break
            end

            if hpNow then
                if not lockedFarmLastHp or hpNow < lockedFarmLastHp then
                    lockedFarmLastHp = hpNow
                    lockedFarmLastHpDropAt = tick()
                    farmStuckFailCount[guid] = 0
                end
            end

            if checkTick == 3 and pos then
                deployHeroesToTarget(pos, guid)
            end
        end

        if targetDied then
            mobKillCount = mobKillCount + 1
            updateInfoStats()
            lockedFarmGuid = nil
            farmStuckCooldownUntil[guid] = nil
            farmStuckFailCount[guid] = nil
            serverConfirmedAlive[guid] = nil
        else
            local stallElapsed = tick() - (lockedFarmLastHpDropAt or 0)
            local stallLimit = (#stackedGuids > 0) and 1.5 or 2.5
            if stallElapsed >= stallLimit then
                local fails = (farmStuckFailCount[guid] or 0) + 1
                farmStuckFailCount[guid] = fails
                farmStuckCooldownUntil[guid] = tick() + 4.5
                lockedFarmGuid = nil
                candidateIndex = candidateIndex + 1

                if fails >= 5 and #stackedGuids > 0 and not serverConfirmedAlive[guid] and EnemyManager and EnemyManager.DestroyEnemy then
                    farmDeadGhostGuids[guid] = true
                    pcall(EnemyManager.DestroyEnemy, guid)
                end
            end
        end
    end

    removeSafePlatform()
    FarmStatusLabel.Text = "Estado: Farmeo detenido"
end

-- ====================================================================
-- ระบบ Skill Bug (เลือกเฉพาะเป้าหมายที่จะตี อีกตัวสลับให้อัตโนมัติ)
-- ====================================================================
do
    local SB = OPT.sb

    function SB.formatNum(val)
        local n = tonumber(val)
        if not n then return tostring(val or "--") end
        if n ~= n or n == math.huge or n == -math.huge then return "INF" end
        if n >= 1e15 then return string.format("%.2e", n) end
        if n >= 1e12 then return string.format("%.2fT", n / 1e12) end
        if n >= 1e9 then return string.format("%.2fB", n / 1e9) end
        if n >= 1e6 then return string.format("%.2fM", n / 1e6) end
        if n >= 1e3 then return string.format("%.1fK", n / 1e3) end
        return tostring(math.floor(n))
    end

    function SB.updateVisuals()
        if SB.Lock1Btn then
            local names = {}
            for name, on in pairs(SB.lockedNames) do
                if on then table.insert(names, name) end
            end
            if #names > 0 then
                table.sort(names)
                SB.Lock1Btn.Text = "🎯 Objetivos (" .. #names .. "): " .. table.concat(names, ", ")
                SB.Lock1Btn.TextColor3 = Color3.fromRGB(130, 255, 165)
                SB.Lock1Btn.BackgroundColor3 = Color3.fromRGB(30, 55, 42)
            else
                SB.Lock1Btn.Text = "🎯 Objetivo: Auto (más cercano)"
                SB.Lock1Btn.TextColor3 = Color3.fromRGB(160, 215, 255)
                SB.Lock1Btn.BackgroundColor3 = Color3.fromRGB(32, 42, 60)
            end
        end

        if SB.SpeedBtn then
            local sp = SB.speeds[SB.speedIndex] or SB.speeds[1]
            SB.SpeedBtn.Text = "⚡ Velocidad: " .. sp.label
        end

        if SB.ToggleBtn then
            if SB.isRunning then
                SB.ToggleBtn.BackgroundColor3 = Color3.fromRGB(50, 180, 50)
                SB.ToggleBtn.Text = "STOP SKILL BUG"
            else
                SB.ToggleBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
                SB.ToggleBtn.Text = "START SKILL BUG"
            end
        end
    end

    function SB.lockBattleService(enable)
        if not BattleService then return end
        if enable then
            BattleService.isAutoFindEnemy = false
            if not SB.bsLocked and type(BattleService.getTargetInfo) == "function" then
                SB.origGetTargetInfo = BattleService.getTargetInfo
                BattleService.getTargetInfo = function(...)
                    if SB.isRunning then return nil, nil end
                    return SB.origGetTargetInfo(...)
                end
                SB.bsLocked = true
            end
        else
            if SB.bsLocked and SB.origGetTargetInfo then
                BattleService.getTargetInfo = SB.origGetTargetInfo
            end
            SB.bsLocked = false
        end
    end

    function SB.clearHeroFlags()
        pcall(function()
            local pi = PlayerManager and PlayerManager.PlayerInstances and PlayerManager.PlayerInstances[LocalPlayer.UserId]
            if pi and pi.heros then
                for _, hEnt in pairs(pi.heros) do
                    hEnt._sbUltUntil = nil
                    hEnt._sbUltStart = nil
                    hEnt._sbPosGuid = nil
                end
            end
        end)
    end

    function SB.stop(customStatus)
        SB.isRunning = false
        SB.activeMainGuid = nil
        SB.ultHoldUntil = 0
        SB.clearHeroFlags()
        SB.lockBattleService(false)
        SB.updateVisuals()
        if SB.StatusLabel then
            SB.StatusLabel.Text = customStatus or "Skill Bug: Idle"
        end
        removeSafePlatform()
    end

    -- Inicia el Skill Bug normal (usado para reanudarlo tras Dragon Ball)
    function SB.start(customStatus)
        if SB.isRunning then return end
        SB.isRunning = true
        SB.updateVisuals()
        if SB.StatusLabel then
            SB.StatusLabel.Text = customStatus or "Skill Bug: activo"
        end
        task.spawn(SB.runLoop)
    end

    -- Inicia el Skill Bug sin apagar la incursión (ataque rápido a jefes)
    function SB.startLinkedToRaid()
        if SB.isRunning then return end
        SB.raidLinked = true
        SB.pendingRaidStart = false
        SB.notInRaidSince = nil
        SB.isRunning = true
        SB.updateVisuals()
        if SB.StatusLabel then
            SB.StatusLabel.Text = "🎯 Skill Bug: atacando jefes de incursión"
        end
        task.spawn(SB.runLoop)
    end

    function SB.stopOtherLoops()
        -- Cuando el Skill Bug se inicia desde una incursión, el raid debe seguir vivo.
        if isRaidRunning and not SB.raidLinked then
            isRaidRunning = false
            ToggleRaidBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
            ToggleRaidBtn.Text = (OPT and OPT.ascQueue and OPT.ascQueue.getRaidBtnText) and OPT.ascQueue.getRaidBtnText(false) or "INICIAR INCURSIÓN AUTO"
            RaidStatusLabel.Text = "Estado: Inactivo"
            saveBotState(false)
        end
        if isFarmRunning then
            isFarmRunning = false
            ToggleFarmBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
            ToggleFarmBtn.Text = "INICIAR FARMEO DE MAPAS"
            FarmStatusLabel.Text = "Estado: Inactivo"
        end
        if isQuirkRunning then
            isQuirkRunning = false
            updateQuirkButtonVisuals()
        end
    end

    function SB.getSortedEnemies(originPos)
        ensureManagers()
        local list = getAllMapEnemies()
        local origin = originPos
        if not origin then
            local hrp = getRootPart()
            origin = hrp and hrp.Position or Vector3.zero
        end
        local inRange = {}
        for _, e in ipairs(list) do
            e.dist = e.pos and (e.pos - origin).Magnitude or 99999
            if e.dist <= (OPT.sb.range or 2000) then table.insert(inRange, e) end
        end
        table.sort(inRange, function(a, b)
            return a.dist < b.dist
        end)
        return inRange
    end

    function SB.refreshEnemyModal()
        if not SB.ModalScroll then return end
        for _, ch in ipairs(SB.ModalScroll:GetChildren()) do
            if ch:IsA("GuiObject") then ch:Destroy() end
        end

        local hrp = getRootPart()
        local enemies = SB.getSortedEnemies(hrp and hrp.Position)
        if MobCountLabel then
            MobCountLabel.Text = "Monstruos vivos en el mapa: " .. #enemies
        end

        local rowH = 24
        local pad = 2
        if #enemies == 0 then
            local emptyLbl = Instance.new("TextLabel")
            emptyLbl.Size = UDim2.new(1, -8, 0, 36)
            emptyLbl.Position = UDim2.new(0, 4, 0, 8)
            emptyLbl.BackgroundTransparency = 1
            emptyLbl.Text = "No hay monstruos en el mapa (pulsa 🔄 Actualizar)"
            emptyLbl.TextColor3 = Color3.fromRGB(180, 180, 195)
            emptyLbl.Font = Enum.Font.Gotham
            emptyLbl.TextSize = 10
            emptyLbl.ZIndex = 27
            emptyLbl.Parent = SB.ModalScroll
            SB.ModalScroll.CanvasSize = UDim2.new(0, 0, 0, 48)
            return
        end

        for idx, enemy in ipairs(enemies) do
            local isSelected = (SB.lockedNames[tostring(enemy.name)] == true)

            local row = Instance.new("TextButton")
            row.Size = UDim2.new(1, -6, 0, rowH)
            row.Position = UDim2.new(0, 0, 0, (idx - 1) * (rowH + pad))
            row.BackgroundColor3 = isSelected and Color3.fromRGB(35, 62, 46) or Color3.fromRGB(24, 24, 30)
            row.Text = ""
            row.AutoButtonColor = false
            row.ZIndex = 27
            row.Parent = SB.ModalScroll
            Instance.new("UICorner", row).CornerRadius = UDim.new(0, 4)

            local tag = isSelected and "[✓]" or string.format("%d.", idx)
            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.new(1, -10, 1, 0)
            lbl.Position = UDim2.new(0, 5, 0, 0)
            lbl.BackgroundTransparency = 1
            lbl.Text = string.format("%s %s [%.0fm] | HP: %s", tag, tostring(enemy.name), enemy.dist or 0, SB.formatNum(enemy.hp))
            lbl.TextColor3 = isSelected and Color3.fromRGB(130, 255, 165) or Color3.fromRGB(225, 230, 240)
            lbl.Font = isSelected and Enum.Font.GothamBold or Enum.Font.Gotham
            lbl.TextSize = 9
            lbl.TextXAlignment = Enum.TextXAlignment.Left
            lbl.TextTruncate = Enum.TextTruncate.AtEnd
            lbl.ZIndex = 28
            lbl.Parent = row

            row.MouseButton1Click:Connect(function()
                local key = tostring(enemy.name)
                if SB.lockedNames[key] then
                    SB.lockedNames[key] = nil
                else
                    SB.lockedNames[key] = true
                end
                SB.updateVisuals()
                row.BackgroundColor3 = SB.lockedNames[key] and Color3.fromRGB(35, 62, 46) or Color3.fromRGB(24, 24, 30)
                lbl.Text = ((SB.lockedNames[key] and "[OK] " or string.format("%d. ", idx)) .. tostring(enemy.name) .. " [" .. tostring(math.floor(enemy.dist or 0)) .. "m] | HP: " .. SB.formatNum(enemy.hp))
                lbl.TextColor3 = SB.lockedNames[key] and Color3.fromRGB(130, 255, 165) or Color3.fromRGB(225, 230, 240)
            end)
        end

        SB.ModalScroll.CanvasSize = UDim2.new(0, 0, 0, #enemies * (rowH + pad) + 4)
    end

    function SB.getHeroUltHold(heroGuid)
        local heroSec, globalSec = 2.78, 2.78
        pcall(function()
            local pi = PlayerManager and PlayerManager.PlayerInstances and PlayerManager.PlayerInstances[LocalPlayer.UserId]
            local sdHeros = PlayerManager and PlayerManager.localPlayerData and PlayerManager.localPlayerData.heros
            local hEnt = pi and pi.heros and pi.heros[heroGuid]
            local skillId = hEnt and hEnt.configData and hEnt.configData.SkillId
            local segSec = 2.78
            if skillId and skillId ~= 0 and ConfigManager then
                local skData = ConfigManager.GetConfig("Skill"):GetDataById(skillId)
                local seg = skData and skData.SegmentedValue
                if type(seg) == "string" then
                    local totalMs = 0
                    for msStr in seg:gmatch("(%d+)_") do
                        totalMs = totalMs + (tonumber(msStr) or 0)
                    end
                    if totalMs > 0 then
                        segSec = math.clamp(totalMs / 1000 + 0.12, 1.4, 2.78)
                    end
                elseif skData and skData.SkillLength and skData.SkillLength > 0 then
                    segSec = math.clamp(skData.SkillLength / 1000 + 0.10, 1.4, 2.78)
                end
            end

            local maxAtk, myAtk = 0, 0
            if pi and pi.heros and sdHeros then
                for g, _ in pairs(pi.heros) do
                    local a = sdHeros[g] and tonumber(sdHeros[g].attack) or 0
                    if a > maxAtk then maxAtk = a end
                end
                myAtk = sdHeros[heroGuid] and tonumber(sdHeros[heroGuid].attack) or 0
            end

            if maxAtk > 0 and myAtk > 0 and myAtk < (maxAtk * 0.75) then
                heroSec = 1.20
                globalSec = 0
            else
                heroSec = segSec
                globalSec = segSec
            end
        end)
        return heroSec, globalSec
    end

    function SB.triggerUltHold(hEnt, heroGuid, now)
        local t = now or tick()
        local heroSec, globalSec = SB.getHeroUltHold(heroGuid)
        if hEnt then
            hEnt._sbUltStart = t
            if heroSec > 0 then
                hEnt._sbUltUntil = t + heroSec
            end
        end
        if globalSec > 0 then
            SB.ultHoldUntil = math.max(SB.ultHoldUntil or 0, t + globalSec)
        end
    end

    function SB.ensureHooks()
        if SB.hooksBound then return end
        SB.hooksBound = true
        local nm = safeRequire(function() return require(ReplicatedStorage.Scripts.Share.Manager.NotifyManager) end)
        if nm then
            if nm.RegisterEvent and nm.EventData and nm.EventData.UpdateAngrySkilStatus then
                pcall(function()
                    nm.RegisterEvent(nm.EventData.UpdateAngrySkilStatus, function(data)
                        if type(data) == "table" and ((data.count and data.count > 0) or data.isReady) then
                            SB.isAngryReady = true
                        end
                    end)
                end)
            end
            if nm.RegisterClientEvent and nm.EventData and nm.EventData.HeroPlaySkillAnim then
                pcall(function()
                    nm.RegisterClientEvent(nm.EventData.HeroPlaySkillAnim, function(p)
                        if SB.isRunning and type(p) == "table" and p.skillType == 3 and p.enemyGuid == SB.activeMainGuid then
                            local pi = PlayerManager and PlayerManager.PlayerInstances and PlayerManager.PlayerInstances[LocalPlayer.UserId]
                            local hEnt = pi and pi.heros and pi.heros[p.heroGuid]
                            if (p.masterId and p.masterId == LocalPlayer.UserId) or hEnt then
                                local now = tick()
                                local recent = hEnt and hEnt._sbUltStart and (now - hEnt._sbUltStart) < 1.5
                                if not recent then
                                    SB.triggerUltHold(hEnt, p.heroGuid, now)
                                end
                            end
                        end
                    end)
                end)
            end
        end
    end

    function SB.isTargetAlive(enemy)
        if not enemy then return false end
        local ent = EnemyManager and EnemyManager.enemyEntitys and EnemyManager.enemyEntitys[enemy.guid]
        if ent then
            local char = ent.character or ent.model or ent.entityModel
            if not char or not char.Parent then return false end
            if ent.isLive == false or ent.isDeathEffectPlayed == true then return false end
            if ent.data and ent.data.hp and ent.data.hp <= 0 then return false end
            if char:GetAttribute("Died") == true then return false end
            local hum = char:FindFirstChildWhichIsA("Humanoid")
            if hum and hum.Health <= 0 then return false end
            local primary = char.PrimaryPart or char:FindFirstChild("HumanoidRootPart")
            if primary then enemy.pos = primary.Position end
            if ent.data and ent.data.hp then enemy.hp = ent.data.hp end
            return true
        end
        local m = enemy.model
        if not m or not m.Parent or m:GetAttribute("Died") == true then return false end
        local hum = m:FindFirstChildWhichIsA("Humanoid")
        if hum and hum.Health <= 0 then return false end
        local primary = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
        if primary then enemy.pos = primary.Position end
        return true
    end

    function SB.commandShadows(targetPos, targetGuid, forceRestart)
        pcall(function()
            if PlayerManager and targetGuid then
                PlayerManager.LocalClientSetAttackTarget(LocalPlayer.UserId, targetGuid)
            end
            local playerInst = PlayerManager and PlayerManager.PlayerInstances and PlayerManager.PlayerInstances[LocalPlayer.UserId]
            if not (playerInst and playerInst.heros) then return end

            local now = tick()
            for _, heroEntity in pairs(playerInst.heros) do
                local char = heroEntity and heroEntity.character
                local hRoot = char and char:FindFirstChild("HumanoidRootPart")
                if hRoot then
                    local inUlt = (heroEntity._sbUltUntil and heroEntity._sbUltUntil > now)
                    local distXZ = Vector2.new(hRoot.Position.X - targetPos.X, hRoot.Position.Z - targetPos.Z).Magnitude
                    local movedOrNew = (heroEntity._sbPosGuid ~= targetGuid) or (not inUlt and distXZ > 35)

                    if movedOrNew then
                        heroEntity._sbPosGuid = targetGuid
                        hRoot.CFrame = CFrame.new(targetPos + Vector3.new(math.random(-2, 2), 0, math.random(-2, 2)))
                        if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.HeroReachedAttackPos then
                            pcall(ProtocolManager.SendMessage, ProtocolManager.Protocols.HeroReachedAttackPos.Name, {
                                masterId = LocalPlayer.UserId,
                                guid = heroEntity.saveData and heroEntity.saveData.guid,
                                cframe = hRoot.CFrame,
                            })
                        end
                    end

                    heroEntity.isMove = false
                    heroEntity.isLookAtTarget = true
                    heroEntity.enemyPos = targetPos
                    heroEntity.fightingPos = targetPos

                    if inUlt and not movedOrNew then
                        heroEntity.currentState = 2
                    else
                        if heroEntity.currentState ~= 2 then
                            heroEntity.currentState = 2
                            pcall(function()
                                if heroEntity.EnterBattleState then heroEntity:EnterBattleState() end
                            end)
                        else
                            heroEntity.currentState = 2
                        end

                        local isDead = (not heroEntity.attackFunction)
                            or (type(heroEntity.attackFunction) == "thread" and coroutine.status(heroEntity.attackFunction) == "dead")
                        if forceRestart or isDead or heroEntity._lastTargetGuid ~= targetGuid then
                            heroEntity._lastTargetGuid = targetGuid
                            local prevCnt = heroEntity.attackCount or 0
                            pcall(function()
                                if heroEntity.HeroAttack then heroEntity:HeroAttack() end
                            end)
                            if prevCnt > 0 and (heroEntity.attackCount or 0) == 0 then
                                SB.triggerUltHold(heroEntity, heroEntity.saveData and heroEntity.saveData.guid, now)
                            end
                        end
                    end
                end
            end
        end)
    end

    function SB.firePlayerAttack(guid)
        if not guid then return end
        local attackPacket = { attackEnemyGUID = guid, autoClickEnemyGUID = guid }
        pcall(function()
            if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.PlayerClickAttack then
                ProtocolManager.SendMessage(ProtocolManager.Protocols.PlayerClickAttack.Name, attackPacket)
            elseif Remotes and Remotes.PlayerClickAttack then
                Remotes.PlayerClickAttack:FireServer(attackPacket)
            end
        end)

        local mainPanel = UIManager and UIManager.panelDict and UIManager.panelDict[UIManager.UIPanelName.MainPanel]
        if mainPanel then
            if (mainPanel.weaponSkillBtn and mainPanel.weaponSkillBtn.Visible) or SB.isAngryReady then
                mainPanel.isCanClickWeaponSkillBtn = true
                if mainPanel.weaponSkillTimer then mainPanel.weaponSkillTimer = 0 end
                pcall(function() mainPanel:OnWeaponSkillBtnClick() end)
                SB.isAngryReady = false
            else
                mainPanel.isCanClick = true
                pcall(function() mainPanel:OnPlayerAttackBtnClick() end)
            end
        end
    end

    function SB.stepTarget(enemy, isMainTarget, mainGuid, hrp, forceRestart)
        local pos = enemy.pos
        local guid = enemy.guid
        if not pos or not guid then return end

        pcall(function()
            hrp.AssemblyLinearVelocity = Vector3.new(0, hrp.AssemblyLinearVelocity.Y, 0)
            hrp.AssemblyAngularVelocity = Vector3.zero
            if isMainTarget then
                local lookTarget = Vector3.new(pos.X, hrp.Position.Y, pos.Z)
                if (lookTarget - hrp.Position).Magnitude > 0.1 then
                    hrp.CFrame = CFrame.lookAt(hrp.Position, lookTarget)
                end
            end
        end)

        if BattleService then
            BattleService.attackEnemyGUID = mainGuid or guid
            BattleService.attackDebounce = false
        end

        if Remotes and Remotes.ClickEnemy then
            local nowClick = tick()
            if forceRestart or SB._lastClickGuid ~= guid or (nowClick - (SB._lastClickAt or 0)) >= 0.8 then
                SB._lastClickGuid = guid
                SB._lastClickAt = nowClick
                task.spawn(pcall, Remotes.ClickEnemy.InvokeServer, Remotes.ClickEnemy, { enemyGuid = guid, enemyPos = pos })
            end
        end

        SB.commandShadows(pos, guid, forceRestart)

        if BattleService then
            BattleService.attackEnemyGUID = mainGuid or guid
            BattleService.attackDebounce = false
        end

        if not isMainTarget then return end
        SB.firePlayerAttack(guid)
    end

    function SB.findMatchingEnemy(enemies, lockGuid, lockName, excludeGuid)
        if lockGuid then
            for _, e in ipairs(enemies) do
                if e.guid == lockGuid and e.guid ~= excludeGuid then
                    return e, false
                end
            end
        end
        if lockName then
            for _, e in ipairs(enemies) do
                if e.name == lockName and e.guid ~= excludeGuid then
                    return e, true
                end
            end
        end
        return nil, false
    end

    function SB.resolveTargets(enemies)
        if #enemies == 0 then
            return nil, nil, "Skill Bug: esperando monstruos..."
        end

        local t1 = nil
        local wanted = {}
        for name, on in pairs(SB.lockedNames) do if on then wanted[name] = true end end
        if next(wanted) ~= nil then
            -- los enemigos ya vienen ordenados por distancia: elegir el mas cercano
            -- entre todos los nombres marcados (y luego seguir con el siguiente)
            for _, e in ipairs(enemies) do
                if wanted[tostring(e.name)] then t1 = e; break end
            end
            if not t1 then
                return nil, nil, "Esperando objetivos fijados..."
            end
            SB.lock1Guid = t1.guid
            SB.lock1Name = t1.name
        else
            -- En incursión ligada, priorizar siempre al jefe (aunque el ajuste esté apagado)
            local forceBoss = (SB.raidLinked and isRaidRunning) or bossPriorityEnabled
            if forceBoss then
                for _, e in ipairs(enemies) do
                    local en = tostring(e.name):lower()
                    if e.level == 99
                        or en:find("boss") ~= nil
                        or en:find("vampire") ~= nil
                        or en:find("monarch") ~= nil
                        or en:find("ashborn") ~= nil
                        or en:find("baran") ~= nil
                        or en:find("grendal") ~= nil
                        or en:find("demon") ~= nil
                        or en:find("dominion") ~= nil then
                        t1 = e
                        break
                    end
                end
            end
            if not t1 then t1 = enemies[1] end
        end

        -- เลือกตัวสลับ (t2) ให้อัตโนมัติเสมอ ไม่ต้องตั้งใน UI
        local t2 = nil
        for _, e in ipairs(enemies) do
            if e.guid ~= t1.guid then
                t2 = e
                break
            end
        end

        return t1, t2, nil
    end

    function SB.waitSlice(sec, watch1)
        local deadline = tick() + sec
        while SB.isRunning and ScreenGui and ScreenGui.Parent and tick() < deadline do
            if watch1 and not SB.isTargetAlive(watch1) then break end
            task.wait(0.03)
        end
    end

    function SB.runLoop()
        SB.gen = (SB.gen or 0) + 1
        local myGen = SB.gen
        removeSafePlatform()
        SB.ensureHooks()
        SB.lockBattleService(true)

        while SB.isRunning and myGen == SB.gen and ScreenGui and ScreenGui.Parent do
            ensureManagers()

            -- Si el jugador volvió al mundo (ya no está en ningún mapa de incursión),
            -- apagar el Skill Bug aunque el loop del raid no haya avisado.
            -- Se da un margen de 10 s para no apagarlo mientras carga la incursión.
            if SB.raidLinked then
                local nowMap = MapManager and MapManager.currentMapData and MapManager.currentMapData.mapSlotInfo and MapManager.currentMapData.mapSlotInfo.mapId
                local inRaidNow = (nowMap == 50302) or (nowMap == 50403) or (nowMap == 50001)
                    or (nowMap and nowMap >= 50100 and nowMap <= 50200)
                    or (RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.mapId and RaidsManager.raidsMapInfo.mapId > 0)
                if inRaidNow then
                    SB.notInRaidSince = nil
                else
                    SB.notInRaidSince = SB.notInRaidSince or tick()
                    if tick() - SB.notInRaidSince > 10 then
                        SB.stop("Skill Bug: incursión terminada")
                        return
                    end
                end
            end

            SB.lockBattleService(true)
            if hideDropsEnabled then
                applyDropVisibility()
                dismissRewardPopups()
            end

            local hrp = getRootPart()
            if not hrp then
                if SB.StatusLabel then SB.StatusLabel.Text = "Skill Bug: esperando personaje..." end
                task.wait(0.4)
                continue
            end

            local enemies = SB.getSortedEnemies(hrp.Position)
            if MobCountLabel then
                MobCountLabel.Text = "Monstruos vivos en el mapa: " .. #enemies
            end

            local t1, t2, errMsg = SB.resolveTargets(enemies)
            if not t1 then
                SB.activeMainGuid = nil
                SB.ultHoldUntil = 0
                SB.clearHeroFlags()
                if SB.StatusLabel then SB.StatusLabel.Text = errMsg end
                task.wait(0.25)
                continue
            end

            if SB.activeMainGuid ~= t1.guid then
                if SB.activeMainGuid and EnemyManager and EnemyManager.enemyEntitys and EnemyManager.enemyEntitys[SB.activeMainGuid] then
                    pcall(function() EnemyManager.enemyEntitys[SB.activeMainGuid]:HideHpBar() end)
                end
                SB.activeMainGuid = t1.guid
                SB.ultHoldUntil = 0
                SB._lastClickGuid = nil
                SB.clearHeroFlags()
                if EnemyManager and EnemyManager.enemyEntitys and EnemyManager.enemyEntitys[t1.guid] then
                    pcall(function() EnemyManager.enemyEntitys[t1.guid]:ShowHpBar() end)
                end
            end

            if BattleService then
                BattleService.attackEnemyGUID = t1.guid
                BattleService.attackDebounce = false
            end

            local delaySec = (SB.speeds[SB.speedIndex] and SB.speeds[SB.speedIndex].delay) or 0.12

            -- สลับ ClickEnemy ไปตัวสำรองอัตโนมัติ (t2) แล้วเด้งกลับเป้าหมายหลัก (t1)
            local holdingUlt = (tick() < (SB.ultHoldUntil or 0))
            if t2 and not holdingUlt and not SB.isAngryReady then
                if Remotes and Remotes.ClickEnemy then
                    local t2Guid, t2Pos = t2.guid, t2.pos
                    task.spawn(function()
                        pcall(Remotes.ClickEnemy.InvokeServer, Remotes.ClickEnemy, { enemyGuid = t2Guid, enemyPos = t2Pos })
                    end)
                end
                if BattleService then
                    BattleService.attackEnemyGUID = t1.guid
                end
            end

            if not SB.isRunning then break end
            if not SB.isTargetAlive(t1) then
                task.wait(0.03)
                continue
            end

            if SB.StatusLabel then
                if t2 then
                    SB.StatusLabel.Text = string.format("🎯 Atacando: %s (%s)", tostring(t1.name), SB.formatNum(t1.hp))
                else
                    SB.StatusLabel.Text = string.format("🎯 Atacando: %s (%s) [solo 1 monstruo]", tostring(t1.name), SB.formatNum(t1.hp))
                end
            end
            local stepStart = tick()
            SB.stepTarget(t1, true, t1.guid, hrp, (t2 ~= nil) and (not holdingUlt))
            if tick() >= (SB.ultHoldUntil or 0) then
                local rem = (t2 and delaySec or 0.20) - (tick() - stepStart)
                if rem > 0.02 then
                    SB.waitSlice(rem, t1)
                else
                    task.wait()
                end
            end

            while SB.isRunning and ScreenGui and ScreenGui.Parent and tick() < (SB.ultHoldUntil or 0) and SB.isTargetAlive(t1) do
                if BattleService then
                    BattleService.attackEnemyGUID = t1.guid
                    BattleService.attackDebounce = false
                end
                if SB.StatusLabel then
                    SB.StatusLabel.Text = string.format("💥 Ult Burst: %s (%s)", tostring(t1.name), SB.formatNum(t1.hp))
                end
                if SB.isAngryReady then
                    SB.firePlayerAttack(t1.guid)
                end
                task.wait(0.05)
            end
        end

        SB.lockBattleService(false)
        SB.activeMainGuid = nil
        SB.ultHoldUntil = 0
        SB.clearHeroFlags()
        removeSafePlatform()
        -- No pisar el estado si otra generación ya tomó el control
        if myGen == SB.gen and SB.StatusLabel then
            SB.StatusLabel.Text = "Skill Bug: Idle"
        end
    end

    if ScreenGui then
        ScreenGui.Destroying:Connect(function()
            if OPT and OPT.sb and OPT.sb.stop then OPT.sb.stop() end
            if OPT and OPT.secConn then
                pcall(function() OPT.secConn:Disconnect() end)
                OPT.secConn = nil
            end
            if OPT and OPT.minKeyConn then
                pcall(function() OPT.minKeyConn:Disconnect() end)
                OPT.minKeyConn = nil
            end
            if BossAlert and BossAlert.billboard then
                pcall(function() BossAlert.billboard:Destroy() end)
                BossAlert.billboard = nil
            end
        end)
    end

    if SB.Lock1Btn then
        SB.Lock1Btn.MouseButton1Click:Connect(function()
            TierModal.Visible = false
            QuirkTargetModal.Visible = false
            if OPT.ascQueue and OPT.ascQueue.Modal then OPT.ascQueue.Modal.Visible = false end
            SB.refreshEnemyModal()
            if SB.EnemyModal then SB.EnemyModal.Visible = true end
        end)
    end
    if SB.SpeedBtn then
        SB.SpeedBtn.MouseButton1Click:Connect(function()
            SB.speedIndex = SB.speedIndex + 1
            if SB.speedIndex > #SB.speeds then SB.speedIndex = 1 end
            SB.updateVisuals()
            saveBotState(isRaidRunning)
        end)
    end
    if SB.ModalRefreshBtn then
        SB.ModalRefreshBtn.MouseButton1Click:Connect(function() SB.refreshEnemyModal() end)
    end
    if SB.ModalAutoBtn then
        SB.ModalAutoBtn.MouseButton1Click:Connect(function()
            SB.lock1Guid, SB.lock1Name = nil, nil
            SB.lockedNames = {}
            SB.updateVisuals()
            if SB.EnemyModal then SB.EnemyModal.Visible = false end
            if SB.StatusLabel then SB.StatusLabel.Text = "🎯 Objetivo: Auto (más cercano)" end
        end)
    end
    if SB.ModalCloseBtn then
        SB.ModalCloseBtn.MouseButton1Click:Connect(function()
            if SB.EnemyModal then SB.EnemyModal.Visible = false end
        end)
    end
    if SB.ToggleBtn then
        SB.ToggleBtn.MouseButton1Click:Connect(function()
            SB.raidLinked = false
            SB.pendingRaidStart = false
            SB.isRunning = not SB.isRunning
            if SB.isRunning then
                SB.stopOtherLoops()
                SB.updateVisuals()
                task.spawn(SB.runLoop)
            else
                SB.stop()
            end
        end)
    end
end

-- ====================================================================
-- ลูปทำงาน: ลงเรดอัตโนมัติ (Auto Raid Loop)
-- ====================================================================
local function autoRaidLoop()
    -- Si ya había un loop vivo, esta generación lo reemplaza y el viejo sale
    raidGen = raidGen + 1
    local myGen = raidGen
    while isRaidRunning and myGen == raidGen do
        task.wait(0.1)
        ensureManagers()

        local root = getRootPart()
        if not root then
            RaidStatusLabel.Text = "Estado: Esperando personaje..."
            task.wait(0.5)
            continue
        end

        if not MapManager or not MapManager.currentMapData or not MapManager.currentMapData.mapSlotInfo or not MapManager.IsLoadFinish then
            RaidStatusLabel.Text = "Estado: Esperando carga del mapa..."
            task.wait(0.5)
            continue
        end

        local mapCfg = getCurrentMapConfig()
        local currentMap = MapManager.currentMapData.mapSlotInfo.mapId

        -- ตรวจสอบว่าขณะนี้อยู่ในดันเจี้ยนเรดหรือไม่
        local isInsideRaidNow = (currentMap == mapCfg.raidMapId) 
            or (currentMap == 50302) 
            or (currentMap == 50403) 
            or (currentMap and currentMap >= 50100 and currentMap <= 50200) 
            or (RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.mapId and RaidsManager.raidsMapInfo.mapId > 0)

        if not isInsideRaidNow then
            -- [Step 1 & 2] อยู่ในแมพหลัก: ตรวจหาเรด วาปไปแมพที่มีเรด และเข้าเรดทันที
            removeSafePlatform()

            -- 1. ดึงข้อมูลประตูเรดที่เปิดอยู่ทั้งหมด (ตรวจจากทั้ง Client และ Server แบบ Real-time)
            local openGates = {}

            if RaidsManager and RaidsManager.currentRaidInfos then
                for _, info in pairs(RaidsManager.currentRaidInfos) do
                    local rId = tonumber(info.raidId)
                    local mId = tonumber(info.mapId)
                    if rId then
                        table.insert(openGates, { raidId = rId, mapId = mId })
                    end
                end
            end

            pcall(function()
                local notifyData = nil
                if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.GetRaidNotifyData then
                    notifyData = ProtocolManager.SendMessage(ProtocolManager.Protocols.GetRaidNotifyData.Name)
                elseif Remotes and Remotes.GetRaidNotifyData then
                    notifyData = Remotes.GetRaidNotifyData:InvokeServer()
                end

                if notifyData and notifyData.raids then
                    for _, r in ipairs(notifyData.raids) do
                        local rId = tonumber(r.raidId)
                        local mId = tonumber(r.mapId)
                        if rId then
                            local exists = false
                            for _, g in ipairs(openGates) do
                                if g.raidId == rId then
                                    exists = true
                                    break
                                end
                            end
                            if not exists then
                                table.insert(openGates, { raidId = rId, mapId = mId })
                            end
                        end
                    end
                end
            end)

            -- 2. ค้นหาประตูเรดเป้าหมาย และแมพที่มีประตูเรดนั้น
            local targetRaidId = nil
            local targetMapId = nil
            local pendingAscPlan = nil
            local activeTiers = getCurrentSelectedTiers()

            if mapCfg.isEvent then
                for _, g in ipairs(openGates) do
                    if g.raidId == mapCfg.eventRaidId then
                        targetRaidId = g.raidId
                        targetMapId = g.mapId or 50001
                        break
                    end
                end
                if not targetRaidId then
                    targetRaidId = mapCfg.eventRaidId
                    targetMapId = 50001
                end
            elseif mapCfg.isAscension and raidTypeIndex == 3 and OPT and OPT.ascQueue then
                -- โหมด 3: 💎 Asc + Rune Queue (ประตูไหนของเป้าที่ยังไม่ครบเกิดก่อนก็เก็บเลย | นับเริ่ม 0/เป้า)
                local goals, reason = OPT.ascQueue.getUnfinishedGoals(mapCfg)
                if OPT.ascQueue.updateBtnVisuals then
                    OPT.ascQueue.updateBtnVisuals()
                end
                if OPT.ascQueue.Modal and OPT.ascQueue.Modal.Visible then
                    OPT.ascQueue.refreshModal()
                end
                if not goals then
                    if reason == "ALL_DONE" then
                        RaidStatusLabel.Text = "✅ ¡Cola de ascensión completada!"
                        isRaidRunning = false
                        ToggleRaidBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
                        ToggleRaidBtn.Text = OPT.ascQueue.getRaidBtnText(false)
                        saveBotState(false)
                        break
                    else
                        RaidStatusLabel.Text = "⚠️ ¡Pulsa primero 📝 Elegir objetivo / Runas arriba!"
                        task.wait(1.5)
                        continue
                    end
                end

                local plan = OPT.ascQueue.planGateAndRunes(mapCfg, openGates, goals)
                if plan then
                    targetRaidId = plan.raidId
                    targetMapId = plan.mapId
                    pendingAscPlan = plan
                else
                    local firstG = goals[1]
                    local mode = AUTO_REJOIN_MODES[autoRejoinIndex].mode
                    if mode == "HOP" then
                        RaidStatusLabel.Text = string.format("🎯 Quedan %d objetivos (%s %d/%d). Sin puerta, saltando...", #goals, firstG.mat, firstG.have, firstG.target)
                        saveBotState(true)
                        doRejoinOrHop()
                        task.wait(15)
                        continue
                    else
                        RaidStatusLabel.Text = string.format("🎯 Esperando puerta (quedan %d | p. ej. %s %d/%d)", #goals, firstG.mat, firstG.have, firstG.target)
                        task.wait(1.0)
                        continue
                    end
                end
            elseif mapCfg.isAscension then
                -- สำหรับเรด Ascension: ค้นหาเฉพาะประตูหอคอยของชั้นที่เลือกไว้ (mapCfg.baseId) ใน openGates เท่านั้น (ไม่ข้ามไปเข้าแมพ Asc อื่น หรือ Event Raid)
                for offset = 10, 1, -1 do
                    if activeTiers[offset] then
                        local checkRaidId = (mapCfg.baseId or 935000) + offset
                        for _, g in ipairs(openGates) do
                            if g.raidId == checkRaidId then
                                targetRaidId = g.raidId
                                targetMapId = (g.mapId and g.mapId > 0) and g.mapId or mapCfg.mapId
                                break
                            end
                        end
                        if targetRaidId then break end
                    end
                end

                -- หากใน openGates ไม่มีข้อมูล แต่ต้องการท้าทายชั้นที่เลือกไว้โดยตรง (ใช้เฉพาะ mapCfg ของชั้นนั้นๆ)
                if not targetRaidId then
                    for offset = 10, 1, -1 do
                        if activeTiers[offset] then
                            targetRaidId = (mapCfg.baseId or 935000) + offset
                            targetMapId = mapCfg.mapId
                            break
                        end
                    end
                end
                if not targetRaidId then
                    RaidStatusLabel.Text = "Status: Please Select at least 1 Tier!"
                    task.wait(1.0)
                    continue
                end
            else
                -- เรดปกติ (Normal Raids)
                for offset = 10, 1, -1 do
                    if activeTiers[offset] then
                        local checkRaidId = (mapCfg.baseId or 930200) + offset
                        for _, g in ipairs(openGates) do
                            if g.raidId == checkRaidId then
                                targetRaidId = checkRaidId
                                targetMapId = g.mapId or mapCfg.mapId
                                break
                            end
                        end
                        if targetRaidId then break end
                    end
                end

                -- หากไม่พบประตูระดับที่ต้องการในเซิร์ฟเวอร์
                if not targetRaidId then
                    local mode = AUTO_REJOIN_MODES[autoRejoinIndex].mode
                    if mode == "HOP" then
                        RaidStatusLabel.Text = "¡No se encontró la puerta deseada! Saltando a otro servidor..."
                        doRejoinOrHop()
                        task.wait(15)
                        continue
                    else
                        local anyGate = false
                        for _, g in ipairs(openGates) do
                            if mapCfg.validRaidMin and mapCfg.validRaidMax then
                                if g.raidId >= mapCfg.validRaidMin and g.raidId <= mapCfg.validRaidMax then
                                    anyGate = true
                                    break
                                end
                            end
                        end
                        if anyGate then
                            RaidStatusLabel.Text = "Puerta abierta (otro nivel). Esperando la siguiente..."
                        else
                            RaidStatusLabel.Text = "Esperando a que aparezca la siguiente puerta..."
                        end
                        task.wait(1.0)
                        continue
                    end
                end
            end

            -- 3. พอมีเรดแล้ว: ถ้ายังไม่ได้อยู่ที่แมพที่มีประตูเรด ให้วาปไปแมพนั้นทันที ("วาปไปเเมพที่มี")
            if targetMapId and currentMap ~= targetMapId then
                RaidStatusLabel.Text = string.format("Estado: ¡Incursión encontrada! Yendo al mapa %d...", targetMapId)
                removeSafePlatform()
                teleportToMap(targetMapId)
                task.wait(2.5)
                continue
            end

            -- 4. เมื่ออยู่ในแมพที่มีเรดแล้ว: เข้าเรดทันที! ("เเละเข้า")
            RaidStatusLabel.Text = "Estado: Entrando a la mazmorra..."

            if RaidsManager and RaidsManager.currentTeamInfo and (pendingAscPlan or RaidsManager.currentTeamInfo.raidId ~= targetRaidId) then
                pcall(function()
                    if RaidsManager.LeaveTeam then
                        RaidsManager.LeaveTeam()
                    elseif Remotes and Remotes.LeaveRaidTeam then
                        Remotes.LeaveRaidTeam:FireServer(RaidsManager.currentTeamInfo.id)
                    end
                end)
                task.wait(0.12)
            end

            local teamInfo = nil
            pcall(function()
                if RaidsManager and RaidsManager.CreateTeam then
                    teamInfo = RaidsManager.CreateTeam(targetRaidId)
                end
            end)
            if type(teamInfo) ~= "table" or not (teamInfo.id or teamInfo.raidId) then
                pcall(function()
                    teamInfo = Remotes.CreateRaidTeam:InvokeServer(targetRaidId)
                    if type(teamInfo) == "table" and RaidsManager and RaidsManager.SetCurrentTeamInfo then
                        RaidsManager.SetCurrentTeamInfo(teamInfo)
                    end
                end)
            end

            if pendingAscPlan then
                local curTI = RaidsManager and RaidsManager.currentTeamInfo
                if type(curTI) ~= "table" or not (curTI.id or curTI.raidId) then
                    RaidStatusLabel.Text = "⚠️ No se pudo crear la sala de incursión, reintentando..."
                    task.wait(0.8)
                    continue
                end
                if pendingAscPlan.slot1 or pendingAscPlan.slot2 then
                    RaidStatusLabel.Text = string.format("💎 Aplicando runa %s → %s (%d/%d)", pendingAscPlan.desc, pendingAscPlan.goalMat, pendingAscPlan.goalHave, pendingAscPlan.goalTarget)
                    task.wait(0.15)
                    local okRunes = OPT.ascQueue.applyRunes(pendingAscPlan)
                    if not okRunes then
                        RaidStatusLabel.Text = "⚠️ No se aplicó la runa, cancelando sala y reintentando..."
                        pcall(function()
                            if RaidsManager and RaidsManager.LeaveTeam then RaidsManager.LeaveTeam() end
                        end)
                        task.wait(0.8)
                        continue
                    end
                else
                    RaidStatusLabel.Text = string.format("🎯 Entrando directo → %s (%d/%d)", pendingAscPlan.goalMat, pendingAscPlan.goalHave, pendingAscPlan.goalTarget)
                end
            end

            task.wait(0.08)

            local startedViaMgr = false
            pcall(function()
                if RaidsManager and RaidsManager.StartRaid and RaidsManager.currentTeamInfo then
                    RaidsManager.StartRaid()
                    startedViaMgr = true
                end
            end)
            if not startedViaMgr then
                pcall(function()
                    if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.StartChallengeRaidMap then
                        ProtocolManager.SendMessage(ProtocolManager.Protocols.StartChallengeRaidMap.Name)
                    elseif Remotes and Remotes.StartChallengeRaidMap then
                        Remotes.StartChallengeRaidMap:FireServer()
                    end
                end)
            end

            -- รอโหลดเข้าแมพเรด
            local enterTimeout = 0
            while isRaidRunning and enterTimeout < 12 do
                task.wait(0.15)
                enterTimeout = enterTimeout + 0.15
                local mapNow = MapManager and MapManager.currentMapData and MapManager.currentMapData.mapSlotInfo and MapManager.currentMapData.mapSlotInfo.mapId
                local inRaid = (mapNow == mapCfg.raidMapId) 
                    or (mapNow == 50302) 
                    or (mapNow == 50403) 
                    or (mapNow and mapNow >= 50100 and mapNow <= 50200) 
                    or (RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.mapId and RaidsManager.raidsMapInfo.mapId > 0)
                if inRaid and MapManager.IsLoadFinish then
                    break
                end
            end
        else
            -- [Step 3] อยู่ในดันเจี้ยนเรด (Normal, Event หรือ Ascension): ลุยตีบอสทันที
            if hideDropsEnabled then applyDropVisibility() end
            RaidStatusLabel.Text = "Estado: Localizando jefe/enemigos..."

            -- รอให้โมเดลบอสหรือมอนสเตอร์เกิดในแมพ (สำหรับเรดชั้นใหม่ที่ไม่เคยเข้า ให้เวลาระบบโหลด Asset นานขึ้นถึง 16 วินาที)
            local isAscEntry = (mapCfg and mapCfg.isAscension) or (raidTypeIndex == 2 or raidTypeIndex == 3) or (currentMap == 50302)
            local maxWaitBossTime = isAscEntry and 16.0 or 12.0
            local waitBossTimeout = 0
            local savedBossModel = nil
            local savedBossPos = nil
            while isRaidRunning and waitBossTimeout < maxWaitBossTime do
                local bModel = findTargetRaidEnemy()
                local isSettlement = isRaidSettlementVisible()
                if bModel and bModel.PrimaryPart then
                    -- Guardar la posición del jefe por si muere antes del TP
                    savedBossModel = bModel
                    savedBossPos = bModel.PrimaryPart.Position
                end
                if bModel or isSettlement then break end
                task.wait(0.2)
                waitBossTimeout = waitBossTimeout + 0.2
            end

            if not isRaidRunning then break end

            -- หากรอจนครบเวลาแล้วยังไม่พบศัตรู และไม่มีหน้าต่างผลสรุป แสดงว่าเป็นดันเจี้ยนที่จบไปแล้วหรือว่างเปล่า ให้ออก
            local isSettlementInit = isRaidSettlementVisible()
            if not findTargetRaidEnemy() and not isSettlementInit and not savedBossPos then
                RaidStatusLabel.Text = "Estado: ¡Mazmorra vacía! Volviendo al mapa principal..."
                removeSafePlatform()
                dismissRaidSettlement()
                teleportToMap(getSafeReturnMapId())
                task.wait(2.5)
                continue
            end

            -- 1) Esperar 2 s antes del TP (así el jefe no muere antes de que nos manden)
            for countdown = 2, 1, -1 do
                if not isRaidRunning then break end
                RaidStatusLabel.Text = string.format("Estado: TP al jefe en %d s...", countdown)
                task.wait(1.0)
            end
            if not isRaidRunning then break end

            -- 2) TP al jefe. Si ya murió, usar la posición guardada.
            local hrpTp = getRootPart()
            if hrpTp then
                local bm = findTargetRaidEnemy()
                if bm and bm.PrimaryPart then
                    savedBossModel = bm
                    savedBossPos = bm.PrimaryPart.Position
                    pcall(function() positionAtTarget(bm, hrpTp, true) end)
                elseif savedBossPos then
                    pcall(function()
                        local standPos = savedBossPos + Vector3.new(0, 3, 0)
                        local cf = CFrame.lookAt(standPos, savedBossPos)
                        hrpTp.CFrame = cf
                        if LocalPlayer.Character then LocalPlayer.Character:PivotTo(cf) end
                    end)
                end
            end

            -- 3) Esperar 1 s y recién ahí activar el Skill Bug
            -- (en el evento vampiro mapa 1 se salta: usan las habilidades de espada)
            local skipSBHere = false
            pcall(function()
                local mid = RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.mapId
                local m2 = MapManager and MapManager.currentMapData and MapManager.currentMapData.mapSlotInfo and MapManager.currentMapData.mapSlotInfo.mapId
                if mid == 50001 or mid == 50403 or m2 == 50001 or m2 == 50403 then skipSBHere = true end
            end)
            if not skipSBHere then
                if not isRaidRunning then break end
                RaidStatusLabel.Text = "Estado: Activando Skill Bug en 1 s..."
                task.wait(1.0)
            end
            if not isRaidRunning then break end
            pcall(function()
                if OPT and OPT.sb and OPT.sb.pendingRaidStart and OPT.sb.startLinkedToRaid then
                    OPT.sb.startLinkedToRaid()
                end
            end)

            RaidStatusLabel.Text = "Estado: Cazando al jefe..."

            local bossEngaged = false
            local bossDefeated = false
            local currentBossGuid = nil
            local lastNotifiedGuid = nil
            local noTargetCount = 0

            while isRaidRunning do
                task.wait(ATTACK_INTERVAL)

                local hrp = getRootPart()
                if not hrp then break end

                -- ตรวจสอบว่ายังอยู่ในแมพเรดหรือไม่ (ไม่หลุดหรือออกจากเรดก่อนกำหนด)
                local currentMapNow = MapManager and MapManager.currentMapData and MapManager.currentMapData.mapSlotInfo and MapManager.currentMapData.mapSlotInfo.mapId
                -- Acepta cualquier mapa de incursión (antes solo mapCfg.raidMapId y
                -- en raids de evento se salía al instante: por eso "a veces falla")
                local stillInRaid = (currentMapNow == mapCfg.raidMapId)
                    or (currentMapNow == 50302)
                    or (currentMapNow == 50403)
                    or (currentMapNow == 50001)
                    or (currentMapNow and currentMapNow >= 50100 and currentMapNow <= 50200)
                    or (RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.mapId and RaidsManager.raidsMapInfo.mapId > 0)
                if not stillInRaid then
                    break
                end

                -- ตรวจสอบว่าบอสที่เคยสู้ตายแล้วหรือไม่
                local isAscRaid = (mapCfg and mapCfg.isAscension) or (raidTypeIndex == 2 or raidTypeIndex == 3) or (currentMapNow == 50302)

                -- 1. ตรวจสอบว่าผู้เล่นตายหรือไม่ (ถ้าผู้เล่นตายในเรด จบเรดและออกทันที)
                local myHum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildWhichIsA("Humanoid")
                if myHum and myHum.Health <= 0 then
                    bossDefeated = true
                    dismissRaidSettlement()
                end

                -- 2. ตรวจสอบบอสที่เคยต่อสู้ว่าตายแล้วหรือไม่ (เฉพาะเมื่อเคยเริ่มสู้แล้ว bossEngaged == true)
                if bossEngaged and not bossDefeated and currentBossGuid then
                    local bossEnt = EnemyManager and EnemyManager.enemyEntitys and EnemyManager.enemyEntitys[currentBossGuid]
                    if not bossEnt or not bossEnt.data or (bossEnt.data.hp and bossEnt.data.hp <= 0) then
                        bossDefeated = true
                    elseif bossEnt.isLive == false or bossEnt.isDeathEffectPlayed == true then
                        bossDefeated = true
                    elseif bossEnt.character and not bossEnt.character.Parent then
                        bossDefeated = true
                    end
                end

                -- 3. ตรวจสอบกล่องสมบัติจริงจาก RaidsManager (เฉพาะเมื่อบอสเริ่มสู้แล้ว)
                local hasOfficialChest = (RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.chest and RaidsManager.raidsMapInfo.chest.Parent ~= nil)
                if bossEngaged and hasOfficialChest then
                    bossDefeated = true
                end

                -- 4. ตรวจสอบหน้าต่างสรุปผลรางวัลหรือหน้าต่างแพ้ (SettlementFrame, Defeat, CloseBtn)
                local isSettlementOpen = isRaidSettlementVisible()
                if isSettlementOpen then
                    bossDefeated = true
                    dismissRaidSettlement()
                end

                -- 5. ตรวจสอบ MonsterCount ใน RaidsFightPanel ถ้ากลายเป็น 0 แสดงว่าเคลียร์มอนหมดแล้ว (เฉพาะเมื่อเคยเริ่มสู้แล้ว)
                if bossEngaged then
                    pcall(function()
                        local pg = LocalPlayer:FindFirstChild("PlayerGui")
                        local rfp = pg and pg:FindFirstChild("RaidsFightPanel")
                        if rfp then
                            local mc = rfp:FindFirstChild("MonsterCount", true)
                            if mc and mc:IsA("TextLabel") and mc.Text == "0" then
                                bossDefeated = true
                            end
                        end
                    end)
                end

                -- 6. ตรวจสอบเวลาเรดหมด (Timeout) จาก raidsMapInfo.closeTime
                if RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.closeTime then
                    if RaidsManager.raidsMapInfo.closeTime <= os.time() then
                        bossDefeated = true
                    end
                end

                -- 7. ในหอคอย Ascension หากเคยพบบอสแล้ว (bossEngaged == true) และบอสหายไปจากแมพเกิน 1 วินาที ถือว่าชนะ
                -- ป้องกันบัคเข้าเรดชั้นใหม่เป็นครั้งแรก แล้วบอสยังโหลดไม่เสร็จ เผลอคิดว่าชนะจนออกเรดทันที!
                if isAscRaid and not bossDefeated then
                    if bossEngaged then
                        local anyAscMob = findTargetRaidEnemy()
                        if not anyAscMob then
                            noTargetCount = noTargetCount + 1
                            if noTargetCount >= 5 then -- 5 ticks = 1.0 วินาที
                                bossDefeated = true
                            end
                        else
                            noTargetCount = 0
                        end
                    end
                    if hasOfficialChest or isSettlementOpen then
                        bossDefeated = true
                    end
                end

                if bossDefeated then
                    local isSettlementNow = isRaidSettlementVisible()
                    if not isSettlementNow then
                        RaidStatusLabel.Text = "Estado: ¡Jefe derrotado! Teletransportando al cofre..."
                        local waitChestStart = tick()
                        while isRaidRunning and (tick() - waitChestStart) < 4.0 do
                            if isRaidSettlementVisible() then
                                break
                            end
                            local chestObj = findChestInRaid()
                            if chestObj then
                                local chestPos = chestObj:GetPivot().Position
                                updateSafePlatform(chestPos)
                                hrp.AssemblyLinearVelocity = Vector3.zero
                                hrp.AssemblyAngularVelocity = Vector3.zero
                                hrp.CFrame = CFrame.new(chestPos + Vector3.new(0, 1.5, 0))

                                -- สัมผัส Touch cylinder ของกล่อง
                                if firetouchinterest and chestObj:FindFirstChild("Part") then
                                    pcall(function()
                                        firetouchinterest(hrp, chestObj.Part, 0)
                                        task.wait(0.05)
                                        firetouchinterest(hrp, chestObj.Part, 1)
                                    end)
                                end

                                -- กด ProximityPrompt หากมี
                                for _, desc in pairs(chestObj:GetDescendants()) do
                                    if desc:IsA("ProximityPrompt") then
                                        pcall(function() fireproximityprompt(desc) end)
                                    end
                                end

                                -- ยิงคำสั่งรับของรางวัลเรด
                                pcall(function()
                                    local slotIdx = (RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.slotIndex)
                                        or (MapManager and MapManager.currentMapData and MapManager.currentMapData.mapSlotInfo and MapManager.currentMapData.mapSlotInfo.slotIndex)
                                    if slotIdx then
                                        if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.GainRaidsRewards then
                                            ProtocolManager.SendMessage(ProtocolManager.Protocols.GainRaidsRewards.Name, slotIdx)
                                        elseif Remotes and Remotes.GainRaidsRewards then
                                            Remotes.GainRaidsRewards:InvokeServer(slotIdx)
                                        end
                                    end
                                end)

                                task.wait(0.2)
                                if not chestObj.Parent or not findChestInRaid() or isRaidSettlementVisible() then
                                    break
                                end
                            end
                            task.wait(0.15)
                        end
                    end

                    raidWinCount = raidWinCount + 1
                    updateInfoStats()
                    if raidTypeIndex == 3 and OPT and OPT.ascQueue and OPT.ascQueue.updateBtnVisuals then
                        pcall(OPT.ascQueue.updateBtnVisuals)
                        saveBotState(isRaidRunning)
                    end

                    RaidStatusLabel.Text = "Estado: Saliendo al mapa principal..."
                    removeSafePlatform()

                    -- [แก้บัคสำคัญ] ใช้ getSafeReturnMapId() ป้องกันส่ง toMapId เป็นแมพที่ยังไม่ได้ปลดล็อคในหอคอย Ascension
                    local cachedSlotIdx = (RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.slotIndex)
                        or (MapManager and MapManager.currentMapData and MapManager.currentMapData.mapSlotInfo and MapManager.currentMapData.mapSlotInfo.slotIndex)
                    local cachedReturnMap = getSafeReturnMapId()

                    -- ซ่อมแซม fromMapId ใน raidsMapInfo ป้องกัน QuitRaidMap ส่ง toMapId = 0 หรือแมพติดล็อค
                    if RaidsManager and RaidsManager.raidsMapInfo then
                        RaidsManager.raidsMapInfo.fromMapId = cachedReturnMap
                    end

                    -- 1. ปิดหน้าต่างสรุปผลรางวัล (Settlement UI / Defeat UI) และกด CloseBtn บน PlayerGui จริง
                    dismissRaidSettlement()

                    -- 2. ออกจากเรดผ่าน RaidsManager ของตัวเกม
                    pcall(function()
                        if RaidsManager and RaidsManager.QuitRaidMap and RaidsManager.raidsMapInfo then
                            RaidsManager.QuitRaidMap()
                        end
                    end)

                    -- 3. ส่งคำสั่ง QuitRaidsMap ไปยัง Server ทุกช่องทางโดยใช้ cachedSlotIdx และ cachedReturnMap
                    pcall(function()
                        if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.QuitRaidsMap then
                            ProtocolManager.SendMessage(ProtocolManager.Protocols.QuitRaidsMap.Name, {
                                currentSlotIndex = cachedSlotIdx,
                                toMapId = cachedReturnMap
                            })
                        end
                    end)
                    pcall(function()
                        if Remotes and Remotes.QuitRaidsMap then
                            Remotes.QuitRaidsMap:InvokeServer({
                                currentSlotIndex = cachedSlotIdx,
                                toMapId = cachedReturnMap
                            })
                        end
                    end)

                    -- 4. สั่งซ่อนหน้าต่าง UI เรด
                    pcall(function()
                        if UIManager and UIManager.HidePanel then
                            UIManager.HidePanel(UIManager.UIPanelName.RaidsFightPanel)
                        end
                    end)

                    -- 5. ตรวจสอบการกลับเข้าแมพหลักแบบ Real-time (รอจนกว่าตัวละครจะหลุดออกจากแมพเรดจริง)
                    local exitAttempts = 0
                    while isRaidRunning do
                        local nowMap = MapManager and MapManager.currentMapData and MapManager.currentMapData.mapSlotInfo and MapManager.currentMapData.mapSlotInfo.mapId
                        if nowMap ~= mapCfg.raidMapId and MapManager and MapManager.IsLoadFinish then
                            break
                        end

                        exitAttempts = exitAttempts + 1
                        if exitAttempts >= 16 then -- ~8 วินาที
                            RaidStatusLabel.Text = "Estado: ¡Tiempo de salida agotado! Teletransportando a un mapa seguro..."
                            teleportToMap(cachedReturnMap)
                            task.wait(2)
                            break
                        end

                        -- ยิงคำสั่งออกจากเรดซ้ำทุกๆ 1 วินาทีหากยังไม่ออก
                        if exitAttempts % 2 == 0 then
                            dismissRaidSettlement()
                            pcall(function()
                                if RaidsManager and RaidsManager.QuitRaidMap then
                                    RaidsManager.QuitRaidMap()
                                end
                            end)
                            pcall(function()
                                if Remotes and Remotes.QuitRaidsMap then
                                    Remotes.QuitRaidsMap:InvokeServer({
                                        currentSlotIndex = cachedSlotIdx,
                                        toMapId = cachedReturnMap
                                    })
                                end
                            end)
                            pcall(function()
                                if ProtocolManager and ProtocolManager.Protocols and ProtocolManager.Protocols.QuitRaidsMap then
                                    ProtocolManager.SendMessage(ProtocolManager.Protocols.QuitRaidsMap.Name, {
                                        currentSlotIndex = cachedSlotIdx,
                                        toMapId = cachedReturnMap
                                    })
                                end
                            end)
                        end

                        -- หากส่งไป 8 รอบ (~4 วินาที) ยังไม่ออก ให้พยายาม teleportToMap ตรงๆ
                        if exitAttempts == 8 then
                            pcall(function()
                                teleportToMap(cachedReturnMap)
                            end)
                        end

                        task.wait(0.15)
                    end

                    break -- จบรอบเรดนี้ เข้าสู่การตรวจหาเรดใหม่ทันที
                end

                -- โจมตีเป้าหมาย (หากเคยเจอบอสแล้ว จะไม่เล็งมอนสเตอร์ตัวเล็กอีก)
                local targetModel, targetEntity, isBoss = findTargetRaidEnemy()

                if targetModel and targetModel.PrimaryPart then
                    noTargetCount = 0
                    -- Nota: el TP al jefe ya se hizo antes de arrancar el Skill Bug.
                    local targetPos = targetModel.PrimaryPart.Position
                    local guid = targetModel:GetAttribute("EnemyGuid") 
                        or (targetEntity and (targetEntity.guid or (targetEntity.data and targetEntity.data.guid))) 
                        or targetModel.Name

                    if isBoss then
                        bossEngaged = true
                        currentBossGuid = guid
                    end

                    -- Solo el jugador se teletransporta al JEFE. A los mobs pequeños
                    -- van las pets, no el personaje (antes saltaba de NPC en NPC).
                    local isNewRaidTarget = (lastNotifiedGuid ~= guid)
                    if isBoss then
                        positionAtTarget(targetModel, hrp, isNewRaidTarget)
                    else
                        hrp.AssemblyLinearVelocity = Vector3.zero
                        hrp.CFrame = CFrame.lookAt(hrp.Position, Vector3.new(targetPos.X, hrp.Position.Y, targetPos.Z))
                    end

                    RaidStatusLabel.Text = isBoss and "Estado: ¡ATACANDO AL JEFE!" or "Estado: Limpiando piso..."

                    -- 1. วาปเงาทุกตัวมาประกบบอสทันที และเริ่มโจมตี
                    deployHeroesToTarget(targetPos, guid)

                    -- 2. กดสกิลผู้เล่นบนหน้าจออัตโนมัติ (เฉพาะในเรดอีเว้นแมพ 1) (Non-blocking)
                    castScreenSkills(guid)

                    -- 3. แจ้งเป้าหมายให้เซิร์ฟเวอร์ (ยิงเฉพาะตอนเปลี่ยนตัวแบบ Asynchronous ป้องกันเน็ตค้าง)
                    if lastNotifiedGuid ~= guid then
                        lastNotifiedGuid = guid
                        task.spawn(function()
                            pcall(function()
                                Remotes.ClickEnemy:InvokeServer({ enemyGuid = guid, enemyPos = targetPos })
                            end)
                            pcall(function()
                                AgentManager.SendEvent(AgentManager.EventNames.ClickEnemy, { enemyGuid = guid, enemyCharacter = targetModel })
                            end)
                        end)
                    end

                    -- 4. ส่ง Packet ดาเมจอาวุธของผู้เล่นและกดตีพื้นฐาน / ปล่อย Angry Skill ทันใจ
                    local attackPacket = { attackEnemyGUID = guid, autoClickEnemyGUID = guid }
                    if Remotes and Remotes.PlayerClickAttack then
                        Remotes.PlayerClickAttack:FireServer(attackPacket)
                    end
                    if Remotes and Remotes.PlayerClickAttackSkill then
                        Remotes.PlayerClickAttackSkill:FireServer(attackPacket)
                    end
                    pcall(function()
                        if ProtocolManager and ProtocolManager.Protocols then
                            if ProtocolManager.Protocols.PlayerClickAttack then
                                ProtocolManager.SendMessage(ProtocolManager.Protocols.PlayerClickAttack.Name, attackPacket)
                            end
                            if ProtocolManager.Protocols.PlayerClickAttackSkill then
                                ProtocolManager.SendMessage(ProtocolManager.Protocols.PlayerClickAttackSkill.Name, attackPacket)
                            end
                        end
                    end)

                    -- บังคับฟันดาบและกดปล่อย Weapon Skill / Angry Skill ทันทีเมื่อเกจครบ 5 ฮิต
                    local mainPanel = UIManager and UIManager.panelDict and UIManager.panelDict[UIManager.UIPanelName.MainPanel]
                    if mainPanel then
                        if mainPanel.weaponSkillBtn and mainPanel.weaponSkillBtn.Visible then
                            mainPanel.isCanClickWeaponSkillBtn = true
                            if mainPanel.weaponSkillTimer then mainPanel.weaponSkillTimer = 0 end
                            pcall(function() mainPanel:OnWeaponSkillBtnClick() end)
                        else
                            mainPanel.isCanClick = true
                            pcall(function() mainPanel:OnPlayerAttackBtnClick() end)
                        end
                    end

                    if BattleService then
                        BattleService.attackEnemyGUID = guid
                        BattleService.attackDebounce = false
                    end
                    if hideDropsEnabled then
                        dismissRewardPopups()
                    end
                else
                    noTargetCount = noTargetCount + 1
                    -- Con Skill Bug ligado, salir apenas aparezca el resultado
                    if (OPT and OPT.sb and OPT.sb.raidLinked and OPT.sb.isRunning) and isRaidSettlementVisible() then
                        RaidStatusLabel.Text = "Estado: ¡Jefe eliminado por Skill Bug! Saliendo..."
                        removeSafePlatform()
                        dismissRaidSettlement()
                        teleportToMap(getSafeReturnMapId())
                        task.wait(1.5)
                        break
                    end
                    local isSettlement = isRaidSettlementVisible()
                    local hasChest = (RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.chest and RaidsManager.raidsMapInfo.chest.Parent ~= nil)

                    -- ใน Ascension Tower:
                    -- 1. ถ้ายังไม่เคยเจอบอสเลย (bossEngaged == false) ห้ามตัดจบเรดเด็ดขาด! ให้รอนานถึง 16 วินาที เพื่อรองรับการโหลด Asset ของชั้นใหม่
                    -- 2. ถ้าเคยเจอบอสแล้ว (bossEngaged == true) ให้รอ ~3.6 วินาที หรือรอจนกว่าจะมีกล่อง/หน้าต่างจบเรด
                    local maxWaitTicks
                    local sbActivo = (OPT and OPT.sb and OPT.sb.raidLinked and OPT.sb.isRunning) or false
                    if sbActivo then
                        -- El Skill Bug/pets matan al jefe antes de que el raid lo alcance:
                        -- esperar solo ~2 s sin objetivo y salir para cerrar la incursión.
                        maxWaitTicks = 10
                    elseif isAscRaid then
                        if bossEngaged then
                            maxWaitTicks = 18 -- ~3.6 s tras matar al jefe
                        else
                            maxWaitTicks = 80 -- ~16 s para piso nuevo
                        end
                    else
                        maxWaitTicks = 35
                    end

                    if noTargetCount >= maxWaitTicks then
                        if bossEngaged or isSettlement or hasChest or sbActivo then
                            RaidStatusLabel.Text = "Estado: ¡Incursión completada! Saliendo..."
                            removeSafePlatform()
                            dismissRaidSettlement()
                            teleportToMap(getSafeReturnMapId())
                            task.wait(1.5)
                            break
                        else
                            -- รอนานเกิน 16 วินาทีแล้วไม่มีมอนสเตอร์จริงๆ
                            RaidStatusLabel.Text = "Estado: ¡Mazmorra vacía! Saliendo..."
                            removeSafePlatform()
                            dismissRaidSettlement()
                            teleportToMap(getSafeReturnMapId())
                            task.wait(1.5)
                            break
                        end
                    else
                        if isAscRaid and not bossEngaged then
                            RaidStatusLabel.Text = string.format("Estado: Cargando jefe de piso (%d s)...", math.floor(noTargetCount * 0.2))
                        else
                            RaidStatusLabel.Text = isAscRaid and "Estado: ¡Jefe derrotado! Esperando salida..." or "Estado: Esperando la siguiente oleada/objetivo..."
                        end
                        task.wait(0.20)
                    end
                end
            end
        end
    end

    -- Si el loop terminó solo (incursión completada), apagar el botón y el Skill Bug
    -- (solo si esta generación sigue siendo la activa)
    if myGen == raidGen then
        if isRaidRunning then
            isRaidRunning = false
            ToggleRaidBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
            ToggleRaidBtn.Text = (OPT and OPT.ascQueue and OPT.ascQueue.getRaidBtnText) and OPT.ascQueue.getRaidBtnText(false) or "INICIAR INCURSIÓN AUTO"
            saveBotState(false)
        end
        if OPT and OPT.sb then
            OPT.sb.raidLinked = false
            OPT.sb.pendingRaidStart = false
            if OPT.sb.isRunning and OPT.sb.stop then OPT.sb.stop() end
        end
        removeSafePlatform()
        RaidStatusLabel.Text = "Estado: Detenido"
    end
end

-- ====================================================================
-- Event ปุ่มเริ่ม/หยุด (Raid & Farm)
-- ====================================================================
ToggleRaidBtn.MouseButton1Click:Connect(function()
    if not isRaidRunning and raidTypeIndex == 3 and OPT and OPT.ascQueue then
        if OPT.ascQueue.hasAnyTarget and not OPT.ascQueue.hasAnyTarget() then
            RaidStatusLabel.Text = "⚠️ ¡Configura la cantidad objetivo (M+..Ω) antes de empezar!"
            if OPT.ascQueue.Modal then
                OPT.ascQueue.Modal.Visible = true
                if OPT.ascQueue.refreshModal then OPT.ascQueue.refreshModal() end
            end
            return
        end
        if OPT.ascQueue.getUnfinishedGoals then
            local _, reason = OPT.ascQueue.getUnfinishedGoals()
            if reason == "ALL_DONE" and OPT.ascQueue.resetSession then
                OPT.ascQueue.resetSession()
            end
        end
        if OPT.ascQueue.updateBtnVisuals then OPT.ascQueue.updateBtnVisuals() end
    end
    isRaidRunning = not isRaidRunning
    if isRaidRunning then
        if isFarmRunning then
            isFarmRunning = false
            ToggleFarmBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
            ToggleFarmBtn.Text = "INICIAR FARMEO DE MAPAS"
            FarmStatusLabel.Text = "Estado: Inactivo"
        end
        if OPT and OPT.sb and OPT.sb.isRunning and OPT.sb.stop then
            OPT.sb.raidLinked = false
            OPT.sb.stop()
        end
        -- En el evento vampiro (Incursión normal, mapa 1) NO se usa Skill Bug:
        -- ese mapa se resuelve con las habilidades de la espada.
        local skipSB = false
        pcall(function()
            -- Solo el evento vampiro REAL (mapas 50001/50403), no cualquier raid normal
            local mid = RaidsManager and RaidsManager.raidsMapInfo and RaidsManager.raidsMapInfo.mapId
            local m2 = MapManager and MapManager.currentMapData and MapManager.currentMapData.mapSlotInfo and MapManager.currentMapData.mapSlotInfo.mapId
            if mid == 50001 or mid == 50403 or m2 == 50001 or m2 == 50403 then skipSB = true end
        end)

        -- Preparar el Skill Bug, pero NO arrancarlo todavía:
        -- primero el raid hace el TP al jefe, recién ahí se sueltan las pets.
        if OPT and OPT.sb then
            OPT.sb.raidLinked = not skipSB
            OPT.sb.pendingRaidStart = not skipSB
            if OPT.sb.updateVisuals then OPT.sb.updateVisuals() end
        end
        ToggleRaidBtn.BackgroundColor3 = Color3.fromRGB(50, 180, 50)
        ToggleRaidBtn.Text = (OPT and OPT.ascQueue and OPT.ascQueue.getRaidBtnText) and OPT.ascQueue.getRaidBtnText(true) or "DETENER INCURSIÓN AUTO"
        saveBotState(true)
        task.spawn(autoRaidLoop)
    else
        ToggleRaidBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
        ToggleRaidBtn.Text = (OPT and OPT.ascQueue and OPT.ascQueue.getRaidBtnText) and OPT.ascQueue.getRaidBtnText(false) or "INICIAR INCURSIÓN AUTO"
        saveBotState(false)
        -- Al detener la incursión también se apaga el Skill Bug ligado
        if OPT and OPT.sb then
            OPT.sb.raidLinked = false
            OPT.sb.pendingRaidStart = false
            if OPT.sb.isRunning and OPT.sb.stop then OPT.sb.stop() end
        end
        removeSafePlatform()
        RaidStatusLabel.Text = "Estado: Inactivo"
    end
end)

ToggleFarmBtn.MouseButton1Click:Connect(function()
    isFarmRunning = not isFarmRunning
    if isFarmRunning then
        if isRaidRunning then
            isRaidRunning = false
            ToggleRaidBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
            ToggleRaidBtn.Text = (OPT and OPT.ascQueue and OPT.ascQueue.getRaidBtnText) and OPT.ascQueue.getRaidBtnText(false) or "INICIAR INCURSIÓN AUTO"
            RaidStatusLabel.Text = "Estado: Inactivo"
            saveBotState(false)
        end
        if OPT and OPT.sb and OPT.sb.isRunning and OPT.sb.stop then
            OPT.sb.raidLinked = false
            OPT.sb.stop()
        end
        ToggleFarmBtn.BackgroundColor3 = Color3.fromRGB(50, 180, 50)
        ToggleFarmBtn.Text = "DETENER FARMEO DE MAPAS"
        task.spawn(autoFarmMapLoop)
    else
        ToggleFarmBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
        ToggleFarmBtn.Text = "INICIAR FARMEO DE MAPAS"
        removeSafePlatform()
        FarmStatusLabel.Text = "Estado: Inactivo"
    end
end)

local shouldAutoResume = loadBotState()
updateSelectors()
updateInfoStats()
updateAutoRejoinButtonVisuals()
updateHideDropsButtonVisuals()
updateQuirkButtonVisuals()
if OPT and OPT.updateHideDamageVisuals then OPT.updateHideDamageVisuals() end
if OPT and OPT.updateHideSkillEffectsVisuals then OPT.updateHideSkillEffectsVisuals() end
if OPT and OPT.db and OPT.db.updateAutoBtnVisuals then OPT.db.updateAutoBtnVisuals() end
if OPT and OPT.db and OPT.db.startLoop then OPT.db.startLoop() end
if OPT and OPT.ascQueue and OPT.ascQueue.updateBtnVisuals then OPT.ascQueue.updateBtnVisuals() end
if OPT and OPT.sb and OPT.sb.updateVisuals then OPT.sb.updateVisuals() end
if BossAlert and BossAlert.updateVisuals then BossAlert.updateVisuals() end
if BossAlert and BossAlert.startLoop then BossAlert.startLoop() end

if autoStartOnJoin then
    AutoStartBtn.BackgroundColor3 = Color3.fromRGB(35, 60, 40)
    AutoStartBtn.Text = "Inicio automático al entrar: ACTIVADO (SÍ)"
    AutoStartBtn.TextColor3 = Color3.fromRGB(120, 255, 150)
else
    AutoStartBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    AutoStartBtn.Text = "Inicio automático al entrar: DESACTIVADO (NO)"
    AutoStartBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
end

if hideDropsEnabled then
    applyDropVisibility()
    dismissAllRewardPopups()
end

if OPT and (OPT.hideDamageEnabled or OPT.hideSkillEffectsEnabled) then
    task.spawn(function()
        if not LocalPlayer.Character then
            LocalPlayer.CharacterAdded:Wait()
        end
        if OPT and OPT.hideDamageEnabled then
            OPT.ensureDamageHook()
            OPT.clearDamagePopups()
        end
        if OPT and OPT.hideSkillEffectsEnabled then
            OPT.ensureSkillEffectsHook()
            OPT.clearSkillEffects()
        end
    end)
end

if shouldAutoResume or (autoStartOnJoin and not (OPT and OPT.db and OPT.db.autoLoop)) then
    task.spawn(function()
        repeat task.wait(1) until LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        task.wait(2)
        if not isRaidRunning and not isFarmRunning and not (OPT and OPT.sb and OPT.sb.isRunning) then
            isRaidRunning = true
            ToggleRaidBtn.BackgroundColor3 = Color3.fromRGB(50, 180, 50)
            ToggleRaidBtn.Text = (OPT and OPT.ascQueue and OPT.ascQueue.getRaidBtnText) and OPT.ascQueue.getRaidBtnText(true) or "DETENER INCURSIÓN AUTO"
            saveBotState(true)
            task.spawn(autoRaidLoop)
        end
    end)
end



-- ====================================================================
-- ENKY HUB: diseno tipo Kuiki GUI (mismo script, solo apariencia)
-- ====================================================================
local okStyle, errStyle = pcall(function()
    local bg      = Color3.fromRGB(28, 28, 30)
    local bg2     = Color3.fromRGB(34, 34, 37)
    local row     = Color3.fromRGB(44, 44, 48)
    local active  = Color3.fromRGB(90, 90, 96)
    local white   = Color3.fromRGB(240, 240, 245)
    local gray    = Color3.fromRGB(165, 165, 175)

    local function corner(obj, r)
        if not obj:FindFirstChildOfClass("UICorner") then
            local c = Instance.new("UICorner", obj)
            c.CornerRadius = UDim.new(0, r or 5)
        end
    end

    -- Ventana
    MainFrame.Size = UDim2.new(0, 540, 0, 380)
    MainFrame.Position = UDim2.new(0.5, -270, 0.5, -190)
    MainFrame.BackgroundColor3 = bg
    corner(MainFrame, 6)

    -- Cabecera
    Header.BackgroundColor3 = bg2
    Header.Size = UDim2.new(1, 0, 0, 28)
    Title.Text = "ENKY HUB"
    Title.TextColor3 = white
    Title.Font = Enum.Font.GothamBold
    Title.TextSize = 12
    Title.Size = UDim2.new(1, -70, 1, 0)
    Title.Position = UDim2.new(0, 14, 0, 0)

    for _, child in ipairs(Header:GetChildren()) do
        if child:IsA("TextButton") then
            child.BackgroundColor3 = Color3.fromRGB(50, 50, 55)
            child.TextColor3 = gray
            child.Font = Enum.Font.GothamBold
            child.TextSize = 10
            corner(child, 4)
        end
    end

    -- Menu lateral
    TabBar.Size = UDim2.new(0, 140, 1, -28)
    TabBar.Position = UDim2.new(0, 0, 0, 28)
    TabBar.BackgroundColor3 = Color3.fromRGB(24, 24, 26)
    TabBar.BackgroundTransparency = 0

    local navs = { TabRaidBtn, TabFarmBtn, TabQuirkBtn, TabSettingBtn, TabInfoBtn }
    local labels = { "[R]  Incursión", "[F]  Granja", "[T]  Tirada", "[S]  Ajustes", "[I]  Info" }
    for i, b in ipairs(navs) do
        b.Size = UDim2.new(1, -12, 0, 34)
        b.Position = UDim2.new(0, 6, 0, 10 + (i - 1) * 42)
        b.BackgroundColor3 = (i == 1) and active or Color3.fromRGB(30, 30, 34)
        b.Text = labels[i]
        b.TextColor3 = (i == 1) and white or gray
        b.Font = Enum.Font.GothamBold
        b.TextSize = 10
        b.TextXAlignment = Enum.TextXAlignment.Left
        corner(b, 6)
    end

    -- Paginas
    for _, p in ipairs({ PageRaid, PageFarm, PageQuirk, PageSettings, PageInfo }) do
        p.Position = UDim2.new(0, 148, 0, 34)
        p.Size = UDim2.new(1, -156, 1, -40)
        p.BackgroundColor3 = Color3.fromRGB(32, 32, 35)
        p.BackgroundTransparency = 0
        corner(p, 6)
        if p:IsA("ScrollingFrame") then
            p.ScrollBarThickness = 5
            p.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 86)
        end
    end

    -- Botonestipo fila
    for _, p in ipairs({ PageRaid, PageFarm, PageQuirk, PageSettings, PageInfo }) do
        for _, obj in ipairs(p:GetDescendants()) do
            if obj:IsA("TextButton") then
                if not obj:FindFirstChildOfClass("UICorner") then corner(obj, 5) end
                obj.Font = Enum.Font.GothamBold
                if obj.TextSize > 10 then obj.TextSize = 10 end
            elseif obj:IsA("TextLabel") then
                obj.TextColor3 = (obj.TextColor3.R > 0.7 and obj.TextColor3.G > 0.7) and white or gray
            end
        end
    end
end)
if not okStyle then
    pcall(function()
        local eg = Instance.new("ScreenGui", game:GetService("CoreGui"))
        local lb = Instance.new("TextLabel", eg)
        lb.Size = UDim2.new(1, 0, 0, 70)
        lb.BackgroundColor3 = Color3.fromRGB(120, 0, 0)
        lb.TextColor3 = Color3.new(1, 1, 1)
        lb.TextSize = 12
        lb.TextWrapped = true
        lb.Text = "ENKY STYLE ERROR: " .. tostring(errStyle)
    end)
end


-- ENKY: tamano compacto y restauracion correcta tras minimizar
pcall(function()
    local W, H = 460, 330
    local function applySize()
        MainFrame.Size = UDim2.new(0, W, 0, H)
        MainFrame.Position = UDim2.new(0.5, -W / 2, 0.5, -H / 2)
    end
    applySize()
end)


-- ====================================================================
-- ENKY HUB: acabado futurista (solo apariencia)
-- ====================================================================
pcall(function()
    local cyan   = Color3.fromRGB(0, 229, 255)
    local purple = Color3.fromRGB(130, 92, 255)
    local white  = Color3.fromRGB(235, 245, 255)
    local muted  = Color3.fromRGB(150, 170, 195)

    local function corner(obj, r)
        if not obj:FindFirstChildOfClass("UICorner") then
            local c = Instance.new("UICorner", obj)
            c.CornerRadius = UDim.new(0, r or 6)
        end
    end
    local function stroke(obj, color, th, trans)
        local s = obj:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke", obj)
        s.Color = color
        s.Thickness = th
        s.Transparency = trans
    end

    -- Ventana con degradado y borde neon
    MainFrame.BackgroundColor3 = Color3.fromRGB(10, 14, 24)
    corner(MainFrame, 8)
    stroke(MainFrame, cyan, 1.5, 0.45)
    local grad = MainFrame:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient", MainFrame)
    grad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(12, 20, 38)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(6, 8, 16))
    })
    grad.Rotation = 35

    -- Cabecera con linea de acento
    Header.BackgroundColor3 = Color3.fromRGB(9, 13, 24)
    local line = Header:FindFirstChild("ENKYLine") or Instance.new("Frame", Header)
    line.Name = "ENKYLine"
    line.Size = UDim2.new(1, 0, 0, 2)
    line.Position = UDim2.new(0, 0, 1, -2)
    line.BackgroundColor3 = cyan
    line.BorderSizePixel = 0
    Title.Text = "ENKY HUB"
    Title.TextColor3 = white
    Title.Font = Enum.Font.GothamBold
    Title.TextSize = 12
    stroke(Title, cyan, 1, 0.8)
    for _, child in ipairs(Header:GetChildren()) do
        if child:IsA("TextButton") then
            child.BackgroundColor3 = Color3.fromRGB(20, 30, 50)
            child.TextColor3 = cyan
            corner(child, 4)
            stroke(child, cyan, 1, 0.7)
        end
    end

    -- Menu lateral
    TabBar.BackgroundColor3 = Color3.fromRGB(8, 12, 22)
    stroke(TabBar, Color3.fromRGB(40, 80, 120), 1, 0.6)
    local tag = TabBar:FindFirstChild("ENKYTag") or Instance.new("TextLabel", TabBar)
    tag.Name = "ENKYTag"
    tag.Size = UDim2.new(1, -10, 0, 14)
    tag.Position = UDim2.new(0, 5, 0, 2)
    tag.BackgroundTransparency = 1
    tag.Text = "// ENKY SYSTEM"
    tag.TextColor3 = purple
    tag.Font = Enum.Font.GothamBold
    tag.TextSize = 8
    tag.TextXAlignment = Enum.TextXAlignment.Left

    local navs = { TabRaidBtn, TabFarmBtn, TabQuirkBtn, TabSettingBtn, TabInfoBtn }
    for i, b in ipairs(navs) do
        b.Position = UDim2.new(0, 6, 0, 18 + (i - 1) * 42)
        b.BackgroundColor3 = Color3.fromRGB(16, 24, 42)
        b.TextColor3 = muted
        b.Font = Enum.Font.GothamBold
        b.TextSize = 10
        corner(b, 6)
        stroke(b, Color3.fromRGB(40, 90, 140), 1, 0.7)
    end

    local bar = TabBar:FindFirstChild("ENKYActiveBar") or Instance.new("Frame", TabBar)
    bar.Name = "ENKYActiveBar"
    bar.Size = UDim2.new(0, 3, 0, 28)
    bar.Position = UDim2.new(0, 6, 0, 25)
    bar.BackgroundColor3 = cyan
    bar.BorderSizePixel = 0
    bar.ZIndex = 10
    for i, b in ipairs(navs) do
        b.MouseButton1Click:Connect(function()
            bar.Position = UDim2.new(0, 6, 0, 25 + (i - 1) * 42)
        end)
    end

    -- Paginas y botones
    for _, p in ipairs({ PageRaid, PageFarm, PageQuirk, PageSettings, PageInfo }) do
        p.BackgroundColor3 = Color3.fromRGB(11, 17, 30)
        stroke(p, Color3.fromRGB(30, 70, 110), 1, 0.65)
        corner(p, 6)
        if p:IsA("ScrollingFrame") then p.ScrollBarImageColor3 = cyan end
        for _, obj in ipairs(p:GetDescendants()) do
            if obj:IsA("TextButton") then
                corner(obj, 5)
                stroke(obj, Color3.fromRGB(40, 90, 140), 1, 0.75)
                obj.TextColor3 = white
                if obj.TextSize > 10 then obj.TextSize = 10 end
            elseif obj:IsA("TextLabel") then
                obj.TextColor3 = muted
            end
        end
    end
end)


-- ENKY: titulo de la seccion de farmeo sobre Skill Bug
pcall(function()
    local hdr = Instance.new("TextLabel", PageFarm)
    hdr.Size = UDim2.new(1, -6, 0, 16)
    hdr.Position = UDim2.new(0, 0, 0, 108)
    hdr.BackgroundTransparency = 1
    hdr.Text = "[F] FARMEO"
    hdr.TextColor3 = Color3.fromRGB(255, 205, 95)
    hdr.Font = Enum.Font.GothamBold
    hdr.TextSize = 10
    hdr.TextXAlignment = Enum.TextXAlignment.Left
end)


-- ENKY: arreglos finales de tamano, titulo y posiciones
pcall(function()
    local W, H = 460, 330
    local function applySize()
        MainFrame.Size = UDim2.new(0, W, 0, H)
        MainFrame.Position = UDim2.new(0.5, -W / 2, 0.5, -H / 2)
    end
    applySize()

    -- titulo de Farmeo arriba del boton de farmeo, mismo estilo que Skill Bug
    for _, child in ipairs(PageFarm:GetChildren()) do
        if child:IsA("TextLabel") and tostring(child.Text):find("FARMEO") then
            child.Position = UDim2.new(0, 0, 0, 76)
            child.TextColor3 = Color3.fromRGB(255, 205, 95)
            child.Font = Enum.Font.GothamBold
            child.TextSize = 10
        elseif child:IsA("Frame") and child.Position.Y.Offset == 124 then
            child.Position = UDim2.new(0, 0, 0, 134)
        elseif child:IsA("TextLabel") and tostring(child.Text):find("Skill Bug") then
            child.Position = UDim2.new(0, 0, 0, 138)
        end
    end
    ToggleFarmBtn.Position = UDim2.new(0, 0, 0, 92)
    if OPT.sb then
        if OPT.sb.Lock1Btn then OPT.sb.Lock1Btn.Position = UDim2.new(0, 0, 0, 157) end
        if OPT.sb.SpeedBtn then OPT.sb.SpeedBtn.Position = UDim2.new(0, 0, 0, 185) end
        if OPT.sb.StatusLabel then OPT.sb.StatusLabel.Position = UDim2.new(0, 0, 0, 210) end
        if OPT.sb.ToggleBtn then OPT.sb.ToggleBtn.Position = UDim2.new(0, 0, 0, 228) end
    end
end)


-- ENKY: minimizar contrae la ventana y restaurar la devuelve completa
pcall(function()
    local W, H = 460, 330
    local function collapse()
        MainFrame.Size = UDim2.new(0, W, 0, 28)
        TabBar.Visible = false
        for _, p in ipairs({ PageRaid, PageFarm, PageQuirk, PageSettings, PageInfo }) do
            p.Visible = false
        end
    end
    local function restore()
        MainFrame.Size = UDim2.new(0, W, 0, H)
        MainFrame.Position = UDim2.new(0.5, -W / 2, 0.5, -H / 2)
        TabBar.Visible = true
        local idx = OPT.currentTab or 1
        for j, p in ipairs({ PageRaid, PageFarm, PageQuirk, PageSettings, PageInfo }) do
            p.Visible = (j == idx)
        end
    end

    if OPT.MinimizeBtn then
        OPT.MinimizeBtn.MouseButton1Click:Connect(function()
            task.defer(function()
                if OPT.MinimizeBtn.Text == "+" then
                    pcall(restore)
                else
                    pcall(collapse)
                end
            end)
        end)
    end
end)


-- ENKY: selector de rango del Skill Bug (500 / 1000 / 2000 / 4000)
pcall(function()
    local ranges = { 500, 1000, 2000, 4000 }
    local idx = 3
    for i, v in ipairs(ranges) do if OPT.sb.range == v then idx = i end end
    OPT.sb.range = ranges[idx]

    if OPT.sb.SpeedBtn then
        OPT.sb.SpeedBtn.Size = UDim2.new(0.48, -6, 0, 22)
        OPT.sb.SpeedBtn.Position = UDim2.new(0, 0, 0, 185)
    end

    local btn = Instance.new("TextButton", PageFarm)
    btn.Size = UDim2.new(0.48, -6, 0, 22)
    btn.Position = UDim2.new(0.5, 0, 0, 185)
    btn.BackgroundColor3 = Color3.fromRGB(20, 50, 100)
    btn.Text = "[R] Rango: " .. ranges[idx] .. " ▾"
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 9
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)
    btn.MouseButton1Click:Connect(function()
        idx = (idx % #ranges) + 1
        OPT.sb.range = ranges[idx]
        btn.Text = "[R] Rango: " .. ranges[idx] .. " ▾"
    end)
end)


-- ENKY: selector manual de distancia de ataque del farmeo (500 / 1000 / 2000 / 4000)
pcall(function()
    local ranges = { 500, 1000, 2000, 4000 }
    local idx = 3
    for i, v in ipairs(ranges) do if ENKY_farmRange == v then idx = i end end
    ENKY_farmRange = ranges[idx]

    local btn = Instance.new("TextButton", PageFarm)
    btn.Size = UDim2.new(0.48, -6, 0, 22)
    btn.Position = UDim2.new(0.5, 0, 0, 30)
    btn.BackgroundColor3 = Color3.fromRGB(20, 50, 100)
    btn.Text = "[D] Dist: " .. ranges[idx] .. " ▾"
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 9
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)
    btn.MouseButton1Click:Connect(function()
        idx = (idx % #ranges) + 1
        ENKY_farmRange = ranges[idx]
        btn.Text = "[D] Dist: " .. ranges[idx] .. " ▾"
    end)
end)


--[[ ==========================================================
     POCIONES VIEJAS DESACTIVADAS (bloque reemplazado al final)
     ==========================================================
-- [P] ENKY: apartado de pociones (PotionMerge, 5 materiales = 1 pucion)
pcall(function()
    local neon  = Color3.fromRGB(0, 229, 255)
    local cardC = Color3.fromRGB(16, 26, 46)
    local white = Color3.new(1, 1, 1)
    local function mk(parent, class, props)
        local o = Instance.new(class, parent)
        for k, v in pairs(props) do o[k] = v end
        return o
    end

    local page = mk(MainFrame, "Frame", {
        Name = "ENKY_PotionsPage", Size = UDim2.new(1, -156, 1, -40),
        Position = UDim2.new(0, 148, 0, 34), BackgroundColor3 = Color3.fromRGB(11, 17, 30),
        BorderSizePixel = 0, Visible = false, ZIndex = 5
    })
    mk(page, "UICorner", { CornerRadius = UDim.new(0, 6) })
    mk(page, "UIStroke", { Color = Color3.fromRGB(30, 70, 110), Thickness = 1, Transparency = 0.65 })

    mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 22), Position = UDim2.new(0, 10, 0, 8),
        BackgroundTransparency = 1, Text = "[P] POCIONES", TextColor3 = neon,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left
    })
    mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 14), Position = UDim2.new(0, 10, 0, 30),
        BackgroundTransparency = 1, Text = "5 materiales = 1 pocion al 100%",
        TextColor3 = Color3.fromRGB(150, 170, 195), Font = Enum.Font.Gotham,
        TextSize = 8, TextXAlignment = Enum.TextXAlignment.Left
    })

    local timesList = { 1, 2, 5, 10 }
    local ti = 1
    local timesBtn = mk(page, "TextButton", {
        Size = UDim2.new(0, 100, 0, 22), Position = UDim2.new(1, -110, 0, 8),
        BackgroundColor3 = Color3.fromRGB(20, 50, 100), Text = "Veces: 1 ▾",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 8
    })
    mk(timesBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    timesBtn.MouseButton1Click:Connect(function()
        ti = (ti % #timesList) + 1
        timesBtn.Text = "Veces: " .. timesList[ti] .. " ▾"
    end)

    local pots = {
        { 10047, "Suerte V1", Color3.fromRGB(90, 50, 140) },
        { 10048, "Dano V1", Color3.fromRGB(140, 45, 60) },
        { 10049, "Oro V1", Color3.fromRGB(150, 110, 30) },
        { 10050, "Suerte V2", Color3.fromRGB(110, 60, 170) },
        { 10051, "Dano V2", Color3.fromRGB(165, 50, 65) },
        { 10052, "Oro V2", Color3.fromRGB(170, 125, 35) }
    }
    local unpackFn = unpack or table.unpack
    for i, p in ipairs(pots) do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        local b = mk(page, "TextButton", {
            Size = UDim2.new(0.47, -4, 0, 56),
            Position = UDim2.new(0.02 + col * 0.5, 0, 0, 56 + row * 66),
            BackgroundColor3 = p[3], Text = "[P]\n" .. p[2],
            TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9,
            TextWrapped = true
        })
        mk(b, "UICorner", { CornerRadius = UDim.new(0, 8) })
        b.MouseButton1Click:Connect(function()
            local n = timesList[ti]
            task.spawn(function()
                for k = 1, n do
                    pcall(function()
                        ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PotionMerge"):InvokeServer(unpackFn({ { id = p[1], count = 5 } }))
                    end)
                    if k < n then task.wait(0.12) end
                end
            end)
            b.Text = "[OK] x" .. n .. "\n" .. p[2]
            task.spawn(function() task.wait(1.2); if b.Parent then b.Text = "[P]\n" .. p[2] end end)
        end)
    end

    -- Acomodar los 6 botones del menu lateral para que el de pociones
    -- nunca quede fuera del area visible (funciona con cualquier tamano).
    local baseNavs = { TabRaidBtn, TabFarmBtn, TabQuirkBtn, TabSettingBtn, TabInfoBtn }
    local function navPos(i) return UDim2.new(0, 6, 0, 8 + (i - 1) * 34) end
    for i, b in ipairs(baseNavs) do
        b.Size = UDim2.new(1, -12, 0, 30)
        b.Position = navPos(i)
    end

    local bar = TabBar:FindFirstChild("ENKYActiveBar")
    local function moveBar(i)
        if bar then bar.Position = UDim2.new(0, 6, 0, 15 + (i - 1) * 34) end
    end
    for i, b in ipairs(baseNavs) do
        b.MouseButton1Click:Connect(function()
            moveBar(i)
            page.Visible = false
        end)
    end

    local navBtn = mk(TabBar, "TextButton", {
        Name = "ENKY_PotionsNav",
        Size = UDim2.new(1, -12, 0, 30), Position = navPos(6),
        BackgroundColor3 = Color3.fromRGB(20, 30, 50), Text = "[P] Pociones",
        TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 10,
        ZIndex = 6
    })
    mk(navBtn, "UICorner", { CornerRadius = UDim.new(0, 6) })
    local oldPages = { PageRaid, PageFarm, PageQuirk, PageSettings, PageInfo }
    navBtn.MouseButton1Click:Connect(function()
        for _, p in ipairs(oldPages) do p.Visible = false end
        page.Visible = true
        OPT.currentTab = 6
        moveBar(6)
    end)

    -- Que se minimice y restaure como las demas pestañas
    if OPT.MinimizeBtn then
        OPT.MinimizeBtn.MouseButton1Click:Connect(function()
            task.defer(function()
                if MainFrame.Size.Y.Offset <= 30 then
                    page.Visible = false
                elseif OPT.currentTab == 6 then
                    page.Visible = true
                end
            end)
        end)
    end
end)
========================================================== ]]


-- ENKY: boton de NoClip
pcall(function()
    local cyan = Color3.fromRGB(0, 229, 255)
    local btn = Instance.new("TextButton", PageSettings)
    btn.Size = UDim2.new(1, -12, 0, 30)
    btn.Position = UDim2.new(0, 6, 0, 300)
    btn.BackgroundColor3 = Color3.fromRGB(20, 30, 50)
    btn.Text = "NOCLIP: OFF"
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 10
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    local st = Instance.new("UIStroke", btn)
    st.Color = Color3.fromRGB(40, 90, 140)
    st.Thickness = 1
    st.Transparency = 0.7

    local on = false
    local saved = {}
    local conn = nil
    local function stop()
        if conn then conn:Disconnect(); conn = nil end
        for part, state in pairs(saved) do
            pcall(function() if part.Parent then part.CanCollide = state end end)
        end
        saved = {}
    end
    local function start()
        stop()
        conn = RunService.RenderStepped:Connect(function()
            pcall(function()
                local ch = LocalPlayer and LocalPlayer.Character
                if not ch then return end
                for _, part in ipairs(ch:GetDescendants()) do
                    if part:IsA("BasePart") then
                        if saved[part] == nil then saved[part] = part.CanCollide end
                        part.CanCollide = false
                    end
                end
            end)
        end)
    end
    OPT.NoClipButtons = { btn }
    local function syncNoClip(b)
        if on then
            b.BackgroundColor3 = Color3.fromRGB(0, 130, 170)
            b.Text = "NOCLIP: ON"
            b.TextColor3 = cyan
        else
            b.BackgroundColor3 = Color3.fromRGB(20, 30, 50)
            b.Text = "NOCLIP: OFF"
            b.TextColor3 = Color3.new(1, 1, 1)
        end
    end
    local function applyNoClipVisual()
        for _, b in ipairs(OPT.NoClipButtons) do pcall(syncNoClip, b) end
    end
    local function toggleNoClip()
        on = not on
        if on then start() else stop() end
        applyNoClipVisual()
    end
    btn.MouseButton1Click:Connect(toggleNoClip)
    OPT.NoClipToggle = toggleNoClip
    OPT.NoClipIsOn = function() return on end
end)


--[[ ==========================================================
     BLOQUE DE POCIONES ANTERIOR DESACTIVADO (reemplazado al final)
     ==========================================================
-- ============================================================
-- ENKY: bloque FINAL de pociones (independiente, con diagnostico)
-- ============================================================
local okPots, errPots = pcall(function()
    local function mk2(parent, class, props)
        local o = Instance.new(class, parent)
        for k, v in pairs(props) do o[k] = v end
        return o
    end

    local function showError(msg)
        pcall(function()
            local lb = TabBar:FindFirstChild("ENKY_PotionsError")
                or mk2(TabBar, "TextLabel", {
                    Name = "ENKY_PotionsError",
                    Size = UDim2.new(1, -12, 0, 60),
                    Position = UDim2.new(0, 6, 1, -64),
                    BackgroundColor3 = Color3.fromRGB(70, 10, 10),
                    TextColor3 = Color3.new(1, 1, 1),
                    Font = Enum.Font.Gotham, TextSize = 8, TextWrapped = true, ZIndex = 20
                })
            lb.Text = "P ERROR: " .. tostring(msg)
        end)
    end

    -- Reacomodar los 6 botones del menu por si otro bloque los movio
    local base = { TabRaidBtn, TabFarmBtn, TabQuirkBtn, TabSettingBtn, TabInfoBtn }
    for i, b in ipairs(base) do
        b.Size = UDim2.new(1, -12, 0, 30)
        b.Position = UDim2.new(0, 6, 0, 8 + (i - 1) * 34)
    end

    local nav = TabBar:FindFirstChild("ENKY_PotionsNav")
    if not nav then
        nav = mk2(TabBar, "TextButton", {
            Name = "ENKY_PotionsNav",
            Size = UDim2.new(1, -12, 0, 30),
            Position = UDim2.new(0, 6, 0, 8 + #base * 34),
            BackgroundColor3 = Color3.fromRGB(20, 30, 50), Text = "[P] Pociones",
            TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 10, ZIndex = 6
        })
        mk2(nav, "UICorner", { CornerRadius = UDim.new(0, 6) })
    end
    nav.Visible = true
    nav.ZIndex = 6

    local page = MainFrame:FindFirstChild("ENKY_PotionsPage")
    if not page then
        page = mk2(MainFrame, "Frame", {
            Name = "ENKY_PotionsPage", Size = UDim2.new(1, -156, 1, -40),
            Position = UDim2.new(0, 148, 0, 34), BackgroundColor3 = Color3.fromRGB(11, 17, 30),
            BorderSizePixel = 0, Visible = false, ZIndex = 5
        })
        mk2(page, "UICorner", { CornerRadius = UDim.new(0, 6) })
        local st0 = mk2(page, "UIStroke", { Color =Color3.fromRGB(30, 70, 110) })
        st0.Thickness = 1
        st0.Transparency = 0.65
        mk2(page, "TextLabel", {
            Size = UDim2.new(1, -20, 0, 22), Position = UDim2.new(0, 10, 0, 8),
            BackgroundTransparency = 1, Text = "[P] POCIONES",
            TextColor3 = Color3.fromRGB(0, 229, 255), Font = Enum.Font.GothamBold,
            TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left
        })
        mk2(page, "TextLabel", {
            Size = UDim2.new(1, -20, 0, 14), Position = UDim2.new(0, 10, 0, 30),
            BackgroundTransparency = 1, Text = "5 materiales = 1 pocion al 100%",
            TextColor3 = Color3.fromRGB(150, 170, 195), Font = Enum.Font.Gotham,
            TextSize = 8, TextXAlignment = Enum.TextXAlignment.Left
        })

        local timesList = { 1, 2, 5, 10 }
        local ti = 1
        local timesBtn = mk2(page, "TextButton", {
            Size = UDim2.new(0, 100, 0, 22), Position = UDim2.new(1, -110, 0, 8),
            BackgroundColor3 = Color3.fromRGB(20, 50, 100), Text = "Veces: 1 ▾",
            TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 8
        })
        mk2(timesBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
        timesBtn.MouseButton1Click:Connect(function()
            ti = (ti % #timesList) + 1
            timesBtn.Text = "Veces: " .. timesList[ti] .. " ▾"
        end)

        local pots2 = {
            { 10047, "Suerte V1", Color3.fromRGB(90, 50, 140) },
            { 10048, "Dano V1", Color3.fromRGB(140, 45, 60) },
            { 10049, "Oro V1", Color3.fromRGB(150, 110, 30) },
            { 10050, "Suerte V2", Color3.fromRGB(110, 60, 170) },
            { 10051, "Dano V2", Color3.fromRGB(165, 50, 65) },
            { 10052, "Oro V2", Color3.fromRGB(170, 125, 35) }
        }
        local unpackFn = unpack or table.unpack
        for i, pot in ipairs(pots2) do
            local col = (i - 1) % 2
            local row = math.floor((i - 1) / 2)
            local b = mk2(page, "TextButton", {
                Size = UDim2.new(0.47, -4, 0, 56),
                Position = UDim2.new(0.02 + col * 0.5, 0, 0, 56 + row * 66),
                BackgroundColor3 = pot[3], Text = "[P]\n" .. pot[2],
                TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold,
                TextSize = 9, TextWrapped = true
            })
            mk2(b, "UICorner", { CornerRadius = UDim.new(0, 8) })
            b.MouseButton1Click:Connect(function()
                local n = timesList[ti]
                task.spawn(function()
                    for k = 1, n do
                        pcall(function()
                            ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PotionMerge"):InvokeServer(unpackFn({ { id = pot[1], count = 5 } }))
                        end)
                        if k < n then task.wait(0.12) end
                    end
                end)
                b.Text = "[OK] x" .. n .. "\n" .. pot[2]
                task.spawn(function() task.wait(1.2); if b.Parent then b.Text = "[P]\n" .. pot[2] end end)
            end)
        end
    end

    -- ZIndex: los hijos deben quedar por encima del fondo, si no se ve todo negro
    pcall(function()
        page.ZIndex = 5
        if not page:FindFirstChildOfClass("UIStroke") then
            local st = Instance.new("UIStroke", page)
            st.Color = Color3.fromRGB(30, 70, 110)
            st.Thickness = 1
            st.Transparency = 0.65
        end
        for _, o in ipairs(page:GetDescendants()) do
            if o:IsA("GuiObject") then o.ZIndex = 6 end
        end
    end)

    local oldPages2 = { PageRaid, PageFarm, PageQuirk, PageSettings, PageInfo }
    nav.MouseButton1Click:Connect(function()
        pcall(function()
            for _, p in ipairs(oldPages2) do p.Visible = false end
            page.Visible = true
            OPT.currentTab = 6
        end)
    end)
    for _, b in ipairs(base) do
        b.MouseButton1Click:Connect(function() pcall(function() page.Visible = false end) end)
    end
end)
if not okPots then
    pcall(function()
        local lb = Instance.new("TextLabel", TabBar)
        lb.Name = "ENKY_PotionsError"
        lb.Size = UDim2.new(1, -12, 0, 60)
        lb.Position = UDim2.new(0, 6, 1, -64)
        lb.BackgroundColor3 = Color3.fromRGB(70, 10, 10)
        lb.TextColor3 = Color3.new(1, 1, 1)
        lb.Font = Enum.Font.Gotham
        lb.TextSize = 8
        lb.TextWrapped = true
        lb.Text = "P ERROR: " .. tostring(errPots)
        lb.ZIndex = 20
    end)
end
========================================================== ]]


-- ============================================================
-- ENKY POCIONES · bloque UNICO y final (reemplaza a los anteriores)
-- ============================================================
local okPF, errPF = pcall(function()
    local function mk(parent, class, props)
        local o = Instance.new(class, parent)
        for k, v in pairs(props) do o[k] = v end
        return o
    end

    local cyan  = Color3.fromRGB(0, 229, 255)
    local white = Color3.new(1, 1, 1)
    local muted = Color3.fromRGB(150, 170, 195)

    -- 6 botones en el menu lateral, siempre visibles
    local base = { TabRaidBtn, TabFarmBtn, TabQuirkBtn, TabSettingBtn, TabInfoBtn }
    for i, b in ipairs(base) do
        b.Size = UDim2.new(1, -12, 0, 30)
        b.Position = UDim2.new(0, 6, 0, 8 + (i - 1) * 34)
    end

    local nav = mk(TabBar, "TextButton", {
        Name = "ENKY_PotionsNavFinal",
        Size = UDim2.new(1, -12, 0, 30),
        Position = UDim2.new(0, 6, 0, 8 + #base * 34),
        BackgroundColor3 = Color3.fromRGB(20, 30, 50),
        Text = "[P] Pociones", TextColor3 = white,
        Font = Enum.Font.GothamBold, TextSize = 10, ZIndex = 6
    })
    mk(nav, "UICorner", { CornerRadius = UDim.new(0, 6) })
    local ns = mk(nav, "UIStroke", { Color =Color3.fromRGB(40, 90, 140) })
    ns.Thickness = 1
    ns.Transparency = 0.7

    -- Pagina con el mismo diseno futurista
    local page = mk(MainFrame, "Frame", {
        Name = "ENKY_PotionsPageFinal",
        Size = UDim2.new(1, -156, 1, -40),
        Position = UDim2.new(0, 148, 0, 34),
        BackgroundColor3 = Color3.fromRGB(11, 17, 30),
        BorderSizePixel = 0, Visible = false, ZIndex = 5
    })
    mk(page, "UICorner", { CornerRadius = UDim.new(0, 6) })
    local ps = mk(page, "UIStroke", { Color =Color3.fromRGB(30, 70, 110) })
    ps.Thickness = 1
    ps.Transparency = 0.65

    mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 22), Position = UDim2.new(0, 10, 0, 8),
        BackgroundTransparency = 1, Text = "[P] POCIONES", TextColor3 = cyan,
        Font = Enum.Font.GothamBold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    mk(page, "TextLabel", {
        Size = UDim2.new(0.55, 0, 0, 14), Position = UDim2.new(0, 10, 0, 30),
        BackgroundTransparency = 1, Text = "5 materiales = 1 pocion al 100%",
        TextColor3 = muted, Font = Enum.Font.Gotham, TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left
    })

    local rs = game:GetService("ReplicatedStorage")

    local status = mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 20), Position = UDim2.new(0, 10, 0, 254),
        BackgroundTransparency = 1, Text = "Listo. Si no funciona, pulsa Test remoto.",
        TextColor3 = cyan, Font = Enum.Font.Gotham, TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
    })

    local testBtn = mk(page, "TextButton", {
        Size = UDim2.new(0, 100, 0, 20), Position = UDim2.new(1, -110, 0, 30),
        BackgroundColor3 = Color3.fromRGB(60, 40, 90), Text = "[?] Test remoto",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 8, ZIndex = 6
    })
    mk(testBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    testBtn.MouseButton1Click:Connect(function()
        local remotes = rs:FindFirstChild("Remotes")
        if not remotes then
            status.TextColor3 = Color3.fromRGB(255, 120, 120)
            status.Text = "ERROR: ReplicatedStorage.Remotes NO existe"
            return
        end
        local r = remotes:FindFirstChild("PotionMerge")
        if r then
            status.TextColor3 = cyan
            status.Text = "OK: PotionMerge existe (" .. r.ClassName .. ")"
        else
            local names = {}
            for _, c in ipairs(remotes:GetChildren()) do
                local n = c.Name:lower()
                if n:find("potion") or n:find("merge") then names[#names + 1] = c.Name end
            end
            status.TextColor3 = Color3.fromRGB(255, 190, 120)
            status.Text = "NO existe PotionMerge. Candidatos: " .. (#names > 0 and table.concat(names, ", ") or "ninguno")
        end
    end)

    local timesList = { 1, 2, 5, 10 }
    local ti = 1
    local timesBtn = mk(page, "TextButton", {
        Size = UDim2.new(0, 100, 0, 22), Position = UDim2.new(1, -110, 0, 8),
        BackgroundColor3 = Color3.fromRGB(20, 50, 100), Text = "Veces: 1 ▾",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 8
    })
    mk(timesBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    timesBtn.MouseButton1Click:Connect(function()
        ti = (ti % #timesList) + 1
        timesBtn.Text = "Veces: " .. timesList[ti] .. " ▾"
    end)

    local pots = {
        { 10047, "Suerte V1", Color3.fromRGB(90, 50, 140) },
        { 10048, "Dano V1", Color3.fromRGB(140, 45, 60) },
        { 10049, "Oro V1", Color3.fromRGB(150, 110, 30) },
        { 10050, "Suerte V2", Color3.fromRGB(110, 60, 170) },
        { 10051, "Dano V2", Color3.fromRGB(165, 50, 65) },
        { 10052, "Oro V2", Color3.fromRGB(170, 125, 35) }
    }
    local unpackFn = unpack or table.unpack

    for i, pot in ipairs(pots) do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        local b = mk(page, "TextButton", {
            Size = UDim2.new(0.47, -4, 0, 56),
            Position = UDim2.new(0.02 + col * 0.5, 0, 0, 56 + row * 66),
            BackgroundColor3 = pot[3], Text = "[P]\n" .. pot[2],
            TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9,
            TextWrapped = true, ZIndex = 6
        })
        mk(b, "UICorner", { CornerRadius = UDim.new(0, 8) })
        local bs = mk(b, "UIStroke", { Color =Color3.fromRGB(40, 90, 140) })
        bs.Thickness = 1
        bs.Transparency = 0.7
        b.MouseButton1Click:Connect(function()
            local n = timesList[ti]
            status.TextColor3 = cyan
            status.Text = "Mergeando " .. pot[2] .. " x" .. n .. "..."
            task.spawn(function()
                for k = 1, n do
                    local ok, err = pcall(function()
                        local remotes = rs:WaitForChild("Remotes", 5)
                        if not remotes then error("No existe Remotes") end
                        local r = remotes:WaitForChild("PotionMerge", 5)
                        if not r then error("No existe PotionMerge") end
                        r:InvokeServer(unpackFn({ { id = pot[1], count = 5 } }))
                    end)
                    if not ok then
                        status.TextColor3 = Color3.fromRGB(255, 120, 120)
                        status.Text = "ERROR: " .. tostring(err)
                        return
                    end
                    if k < n then task.wait(0.12) end
                end
                status.TextColor3 = cyan
                status.Text = "Hecho: " .. pot[2] .. " x" .. n
            end)
            b.Text = "[OK] x" .. n .. "\n" .. pot[2]
            task.spawn(function()
                task.wait(1.2)
                if b.Parent then b.Text = "[P]\n" .. pot[2] end
            end)
        end)
    end

    -- Estilo final: los hijos van encima del fondo (si no, se ve negro)
    pcall(function()
        for _, o in ipairs(page:GetDescendants()) do
            if o:IsA("GuiObject") then o.ZIndex = 6 end
            if o:IsA("TextLabel") then
                o.TextColor3 = (o.TextColor3.R > 0.7 and o.TextColor3.G > 0.7) and white or muted
            elseif o:IsA("TextButton") then
                if not o:FindFirstChildOfClass("UICorner") then
                    mk(o, "UICorner", { CornerRadius = UDim.new(0, 5) })
                end
                if not o:FindFirstChildOfClass("UIStroke") then
                    local s = mk(o, "UIStroke", { Color =Color3.fromRGB(40, 90, 140) })
                    s.Thickness = 1
                    s.Transparency = 0.7
                end
                if o.TextSize > 10 then o.TextSize = 10 end
            end
        end
    end)

    local others = { PageRaid, PageFarm, PageQuirk, PageSettings, PageInfo }
    local function openPots()
        pcall(function()
            for _, p in ipairs(others) do p.Visible = false end
            page.Visible = true
            OPT.currentTab = 6
        end)
    end
    nav.MouseButton1Click:Connect(openPots)

    -- Acceso extra desde Ajustes por si el boton lateral falla
    pcall(function()
        PageSettings.CanvasSize = UDim2.new(0, 0, 0, 380)
        local openBtn = mk(PageSettings, "TextButton", {
            Size = UDim2.new(1, -6, 0, 26), Position = UDim2.new(0, 0, 0, 336),
            BackgroundColor3 = Color3.fromRGB(30, 50, 90), Text = "[P] Abrir Pociones",
            TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 10
        })
        mk(openBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
        openBtn.MouseButton1Click:Connect(openPots)
    end)

    for _, b in ipairs(base) do
        b.MouseButton1Click:Connect(function() pcall(function() page.Visible = false end) end)
    end

    local bar = TabBar:FindFirstChild("ENKYActiveBar")
    if bar then
        for i, b in ipairs(base) do
            b.MouseButton1Click:Connect(function()
                bar.Position = UDim2.new(0, 6, 0, 15 + (i - 1) * 34)
            end)
        end
        nav.MouseButton1Click:Connect(function()
            bar.Position = UDim2.new(0, 6, 0, 15 + #base * 34)
        end)
    end

    if OPT.MinimizeBtn then
        OPT.MinimizeBtn.MouseButton1Click:Connect(function()
            task.defer(function()
                if MainFrame.Size.Y.Offset <= 30 then
                    page.Visible = false
                elseif OPT.currentTab == 6 then
                    page.Visible = true
                end
            end)
        end)
    end
end)
if not okPF then
    pcall(function()
        local lb = Instance.new("TextLabel", TabBar)
        lb.Name = "ENKY_PotionsErrorFinal"
        lb.Size = UDim2.new(1, -12, 0, 70)
        lb.Position = UDim2.new(0, 6, 1, -74)
        lb.BackgroundColor3 = Color3.fromRGB(70, 10, 10)
        lb.TextColor3 = Color3.new(1, 1, 1)
        lb.Font = Enum.Font.Gotham
        lb.TextSize = 8
        lb.TextWrapped = true
        lb.Text = "P ERROR: " .. tostring(errPF)
        lb.ZIndex = 20
    end)
end


-- ENKY: NoClip en la pagina de Incursiones (sincronizado con Ajustes)
pcall(function()
    if not OPT.NoClipToggle then return end
    local btn = Instance.new("TextButton", PageRaid)
    btn.Name = "ENKY_NoClipRaidBtn"
    btn.Size = UDim2.new(1, 0, 0, 26)
    btn.Position = UDim2.new(0, 0, 0, 180)
    btn.BackgroundColor3 = Color3.fromRGB(20, 30, 50)
    btn.Text = "NOCLIP: OFF"
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 10
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    local st = Instance.new("UIStroke", btn)
    st.Color = Color3.fromRGB(40, 90, 140)
    st.Thickness = 1
    st.Transparency = 0.7

    table.insert(OPT.NoClipButtons, btn)
    btn.MouseButton1Click:Connect(function()
        pcall(function() OPT.NoClipToggle() end)
    end)

    -- estado inicial
    if OPT.NoClipIsOn and OPT.NoClipIsOn() then
        btn.BackgroundColor3 = Color3.fromRGB(0, 130, 170)
        btn.Text = "NOCLIP: ON"
        btn.TextColor3 = Color3.fromRGB(0, 229, 255)
    end
end)


--[[ ==========================================================
     DETECTOR DESACTIVADO (reemplazado por la sección TP)
     ==========================================================
-- ============================================================
-- ENKY · NUEVA SECCION: buscador de clases / remotos automatizables
-- ============================================================
local okDet, errDet = pcall(function()
    local function mk(parent, class, props)
        local o = Instance.new(class, parent)
        for k, v in pairs(props) do o[k] = v end
        return o
    end

    local cyan  = Color3.fromRGB(0, 229, 255)
    local white = Color3.new(1, 1, 1)
    local muted = Color3.fromRGB(150, 170, 195)

    -- 7° botón del menú lateral
    local nav = mk(TabBar, "TextButton", {
        Name = "ENKY_DetectorNav",
        Size = UDim2.new(1, -12, 0, 30), Position = UDim2.new(0, 6, 0, 212),
        BackgroundColor3 = Color3.fromRGB(20, 30, 50), Text = "[N] Nuevas clases",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(nav, "UICorner", { CornerRadius = UDim.new(0, 6) })
    local ns = mk(nav, "UIStroke", { Color = Color3.fromRGB(40, 90, 140) })
    ns.Thickness = 1
    ns.Transparency = 0.7

    local page = mk(MainFrame, "ScrollingFrame", {
        Name = "ENKY_DetectorPage",
        Size = UDim2.new(1, -156, 1, -40), Position = UDim2.new(0, 148, 0, 34),
        BackgroundColor3 = Color3.fromRGB(11, 17, 30), BorderSizePixel = 0,
        Visible = false, ZIndex = 5, ScrollBarThickness = 4,
        CanvasSize = UDim2.new(0, 0, 0, 300)
    })
    mk(page, "UICorner", { CornerRadius = UDim.new(0, 6) })
    local ps = mk(page, "UIStroke", { Color = Color3.fromRGB(30, 70, 110) })
    ps.Thickness = 1
    ps.Transparency = 0.65

    mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 22), Position = UDim2.new(0, 10, 0, 6),
        BackgroundTransparency = 1, Text = "[N] DETECTOR DE CLASES / REMOTOS",
        TextColor3 = cyan, Font = Enum.Font.GothamBold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
    })
    mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 14), Position = UDim2.new(0, 10, 0, 28),
        BackgroundTransparency = 1, Text = "Escanea el juego y muestra qué se puede automatizar.",
        TextColor3 = muted, Font = Enum.Font.Gotham, TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
    })

    local scanBtn = mk(page, "TextButton", {
        Size = UDim2.new(0.48, -8, 0, 28), Position = UDim2.new(0, 10, 0, 46),
        BackgroundColor3 = Color3.fromRGB(30, 80, 100), Text = "[?] Escanear juego",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(scanBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    local copyBtn = mk(page, "TextButton", {
        Size = UDim2.new(0.48, -8, 0, 28), Position = UDim2.new(0.52, 0, 0, 46),
        BackgroundColor3 = Color3.fromRGB(60, 40, 90), Text = "[=] Copiar informe",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(copyBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local out = mk(page, "TextLabel", {
        Name = "ENKY_DetectorReport", Size = UDim2.new(1, -20, 0, 300),
        Position = UDim2.new(0, 10, 0, 82), BackgroundColor3 = Color3.fromRGB(16, 26, 46),
        BorderSizePixel = 0, Text = "Pulsa [?] Escanear juego.", TextColor3 = muted,
        Font = Enum.Font.Gotham, TextSize = 8, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 6
    })
    mk(out, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local lastReport = ""

    local function safe(fn, ...)
        local ok, a = pcall(fn, ...)
        if ok then return a end
        return nil
    end
    local function pathOf(obj)
        local parts = {}
        while obj and obj ~= game do
            parts[#parts + 1] = obj.Name
            obj = obj.Parent
        end
        return table.concat(parts, ".")
    end

    scanBtn.MouseButton1Click:Connect(function()
        out.Text = "Escaneando..."
        task.spawn(function()
            local lines = {}
            local function add(s) lines[#lines + 1] = tostring(s) end

            add("=== ENKY DETECTOR ===")
            add("PlaceId: " .. tostring(game.PlaceId))
            add("")

            local remotes, folders, modules, values, tools = {}, {}, {}, {}, {}
            local seen, nodeCount = {}, 0
            local function scanObj(obj, depth)
                if not obj or depth > 9 or nodeCount > 5000 or seen[obj] then return end
                seen[obj] = true
                local children = safe(function() return obj:GetChildren() end)
                if not children then return end
                for _, c in ipairs(children) do
                    nodeCount = nodeCount + 1
                    if nodeCount > 5000 then break end
                    local cls, p = c.ClassName, pathOf(c)
                    if cls == "RemoteEvent" or cls == "RemoteFunction" or cls == "UnreliableRemoteEvent" then
                        remotes[#remotes + 1] = cls .. " | " .. p
                    elseif cls == "ModuleScript" then
                        modules[#modules + 1] = p
                    elseif cls:find("Value$") then
                        local v = safe(function() return c.Value end)
                        values[#values + 1] = p .. " = " .. tostring(v)
                    elseif cls == "Folder" then
                        folders[#folders + 1] = p
                        scanObj(c, depth + 1)
                    elseif cls == "Tool" then
                        tools[#tools + 1] = p
                    else
                        scanObj(c, depth + 1)
                    end
                end
            end

            -- Escanear varios servicios: en algunos juegos los remotes no están
            -- solo en ReplicatedStorage (pueden estar en Workspace u otros).
            for _, svc in ipairs({
                "ReplicatedStorage", "ReplicatedFirst", "Workspace",
                "Players", "StarterGui", "ServerStorage", "Lighting"
            }) do
                local s = safe(function() return game:GetService(svc) end)
                if s then scanObj(s, 0) end
            end

            local RS = safe(function() return game:GetService("ReplicatedStorage") end)
            if RS then
                local rr = RS:FindFirstChild("Remotes")
                add("Remotes root: " .. (rr and pathOf(rr) or "NO encontrado en ReplicatedStorage"))
                local pm = rr and rr:FindFirstChild("PotionMerge")
                add("PotionMerge: " .. (pm and (pm.ClassName .. " | " .. pathOf(pm)) or "NO encontrado"))
                -- En algunos juegos GetChildren() del servicio no devuelve Remotes,
                -- así que se recorre la carpeta obtenida con FindFirstChild.
                if rr then
                    folders[#folders + 1] = pathOf(rr)
                    local function addRemoteTree(o, d)
                        if not o or d > 6 then return end
                        local kids = safe(function() return o:GetChildren() end)
                        if not kids then return end
                        for _, c in ipairs(kids) do
                            local cls = c.ClassName
                            if cls == "RemoteEvent" or cls == "RemoteFunction" or cls == "UnreliableRemoteEvent" then
                                remotes[#remotes + 1] = cls .. " | " .. pathOf(c)
                            else
                                addRemoteTree(c, d + 1)
                            end
                        end
                    end
                    addRemoteTree(rr, 0)
                end
            end

            add("--- REMOTOS (" .. #remotes .. ") ---")
            for i = 1, math.min(#remotes, 250) do add("  " .. remotes[i]) end
            if #remotes > 250 then add("  ... y " .. (#remotes - 250) .. " mas") end

            local groups = {
                { "POCIONES / CRAFT",   { "potion", "merge", "craft", "brew" } },
                { "FARM / DROPS",       { "farm", "collect", "drop", "pickup", "loot" } },
                { "ATAQUE / SKILL",     { "attack", "skill", "damage", "cast", "combat" } },
                { "RECOMPENSAS",        { "daily", "reward", "claim", "spin", "chest", "gift" } },
                { "PROGRESO",           { "level", "exp", "xp", "rank", "upgrade", "quest" } },
                { "MONEDA",             { "gold", "coin", "cash", "money", "gem" } },
                { "EQUIPAR / ITEMS",    { "equip", "inventory", "use", "weapon" } },
                { "HALOS / CHESTS",     { "halo", "headdress", "chest", "draw" } },
            }
            local function matchAny(s, keys)
                s = string.lower(s)
                for _, k in ipairs(keys) do if s:find(k, 1, true) then return true end end
                return false
            end
            add("")
            add("=== AUTOMATIZABLES ===")
            for _, g in ipairs(groups) do
                local hits = {}
                for _, r in ipairs(remotes) do if matchAny(r, g[2]) then hits[#hits + 1] = "REM " .. r end end
                for _, f in ipairs(folders) do if matchAny(f, g[2]) then hits[#hits + 1] = "DIR " .. f end end
                for _, m in ipairs(modules) do if matchAny(m, g[2]) then hits[#hits + 1] = "MOD " .. m end end
                add("[" .. g[1] .. "] " .. #hits)
                for i = 1, math.min(#hits, 20) do add("  " .. hits[i]) end
            end

            add("")
            add("--- CLASES / CARPETAS (" .. #folders .. ") ---")
            for i = 1, math.min(#folders, 80) do add("  " .. folders[i]) end
            add("--- MODULES: " .. #modules .. " | VALUES: " .. #values .. " | TOOLS: " .. #tools .. " ---")
            for i = 1, math.min(#values, 60) do add("  VAL " .. values[i]) end
            add("=== FIN ===")

            lastReport = table.concat(lines, "\n")
            local reportH = math.max(300, #lines * 11 + 20)
            out.Size = UDim2.new(1, -20, 0, reportH)
            out.Text = lastReport
            page.CanvasSize = UDim2.new(0, 0, 0, reportH + 90)
        end)
    end)

    copyBtn.MouseButton1Click:Connect(function()
        if lastReport == "" then
            out.Text = "Primero pulsa [?] Escanear juego."
            return
        end
        if setclipboard then
            pcall(setclipboard, lastReport)
            out.Text = "Informe copiado al portapapeles.\n\n" .. lastReport
        else
            out.Text = "setclipboard no disponible.\n\n" .. lastReport
        end
    end)

    local function showThis()
        for _, p in ipairs({ PageRaid, PageFarm, PageQuirk, PageSettings, PageInfo }) do p.Visible = false end
        local pot = MainFrame:FindFirstChild("ENKY_PotionsPageFinal")
        if pot then pot.Visible = false end
        page.Visible = true
        OPT.currentTab = 7
        local bar = TabBar:FindFirstChild("ENKYActiveBar")
        if bar then bar.Position = UDim2.new(0, 6, 0, 15 + 6 * 34) end
    end
    nav.MouseButton1Click:Connect(showThis)

    for _, b in ipairs({ TabRaidBtn, TabFarmBtn, TabQuirkBtn, TabSettingBtn, TabInfoBtn }) do
        b.MouseButton1Click:Connect(function() page.Visible = false end)
    end
    local potNav = TabBar:FindFirstChild("ENKY_PotionsNavFinal")
    if potNav then potNav.MouseButton1Click:Connect(function() page.Visible = false end) end

    if OPT.MinimizeBtn then
        OPT.MinimizeBtn.MouseButton1Click:Connect(function()
            task.defer(function()
                if MainFrame.Size.Y.Offset <= 30 then
                    page.Visible = false
                elseif OPT.currentTab == 7 then
                    page.Visible = true
                end
            end)
        end)
    end
end)
if not okDet then
    pcall(function()
        local lb = Instance.new("TextLabel", TabBar)
        lb.Size = UDim2.new(1, -12, 0, 40)
        lb.Position = UDim2.new(0, 6, 1, -44)
        lb.BackgroundColor3 = Color3.fromRGB(70, 10, 10)
        lb.TextColor3 = Color3.new(1, 1, 1)
        lb.Font = Enum.Font.Gotham
        lb.TextSize = 8
        lb.TextWrapped = true
        lb.Text = "DET ERROR: " .. tostring(errDet)
        lb.ZIndex = 20
    end)
end
========================================================== ]]


-- ============================================================
-- ENKY · SECCION TP (reemplaza al detector)
-- Capturado del juego:
--   LocalPlayerTeleport:FireServer({mapId=ID})
--   StartLocalPlayerTeleport:FireServer({mapId=ID})
--   LocalPlayerTeleportSuccess:InvokeServer({slotIndex=ID, mapId=ID, teleportId=N})
-- ============================================================
local okTP, errTP = pcall(function()
    local function mk(parent, class, props)
        local o = Instance.new(class, parent)
        for k, v in pairs(props) do o[k] = v end
        return o
    end
    local cyan  = Color3.fromRGB(0, 229, 255)
    local white = Color3.new(1, 1, 1)
    local muted = Color3.fromRGB(150, 170, 195)

    local nav = mk(TabBar, "TextButton", {
        Name = "ENKY_TpNav",
        Size = UDim2.new(1, -12, 0, 30), Position = UDim2.new(0, 6, 0, 212),
        BackgroundColor3 = Color3.fromRGB(20, 30, 50), Text = "[T] TP",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(nav, "UICorner", { CornerRadius = UDim.new(0, 6) })
    local ns = mk(nav, "UIStroke", { Color = Color3.fromRGB(40, 90, 140) })
    ns.Thickness = 1
    ns.Transparency = 0.7

    local page = mk(MainFrame, "ScrollingFrame", {
        Name = "ENKY_TpPage",
        Size = UDim2.new(1, -156, 1, -40), Position = UDim2.new(0, 148, 0, 34),
        BackgroundColor3 = Color3.fromRGB(11, 17, 30), BorderSizePixel = 0,
        Visible = false, ZIndex = 5, ScrollBarThickness = 4,
        CanvasSize = UDim2.new(0, 0, 0, 320)
    })
    mk(page, "UICorner", { CornerRadius = UDim.new(0, 6) })
    local ps = mk(page, "UIStroke", { Color = Color3.fromRGB(30, 70, 110) })
    ps.Thickness = 1
    ps.Transparency = 0.65

    mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 22), Position = UDim2.new(0, 10, 0, 6),
        BackgroundTransparency = 1, Text = "[T] TELEPORT · BYPASS", TextColor3 = cyan,
        Font = Enum.Font.GothamBold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
    })
    mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 14), Position = UDim2.new(0, 10, 0, 28),
        BackgroundTransparency = 1, Text = "Manda el TP directo al mapa, sin pasar por el gate.",
        TextColor3 = muted, Font = Enum.Font.Gotham, TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
    })

    local status = mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 30), Position = UDim2.new(0, 10, 0, 48),
        BackgroundColor3 = Color3.fromRGB(16, 26, 46), Text = "TP: listo",
        TextColor3 = cyan, Font = Enum.Font.Gotham, TextSize = 8,
        TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
    })
    mk(status, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local box = mk(page, "TextBox", {
        Size = UDim2.new(0.48, -8, 0, 28), Position = UDim2.new(0, 10, 0, 86),
        BackgroundColor3 = Color3.fromRGB(20, 30, 50), Text = "50303",
        PlaceholderText = "Map ID", TextColor3 = white,
        Font = Enum.Font.GothamBold, TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6
    })
    mk(box, "UICorner", { CornerRadius = UDim.new(0, 5) })
    local goBtn = mk(page, "TextButton", {
        Size = UDim2.new(0.48, -8, 0, 28), Position = UDim2.new(0.52, 0, 0, 86),
        BackgroundColor3 = Color3.fromRGB(20, 50, 100), Text = "[TP] Ir ahora",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(goBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local byBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 28), Position = UDim2.new(0, 10, 0, 122),
        BackgroundColor3 = Color3.fromRGB(60, 45, 90), Text = "[B] TP BYPASS (reintentar): OFF",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(byBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local succBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 28), Position = UDim2.new(0, 10, 0, 156),
        BackgroundColor3 = Color3.fromRGB(90, 50, 50), Text = "[S] Forzar success: OFF (riesgoso)",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(succBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local restoreBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 30), Position = UDim2.new(0, 10, 0, 190),
        BackgroundColor3 = Color3.fromRGB(40, 90, 60), Text = "[R] ANTI-BUG: restaurar TP normal",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 10, ZIndex = 6
    })
    mk(restoreBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 80), Position = UDim2.new(0, 10, 0, 228),
        BackgroundTransparency = 1,
        Text = "Anti-bug: si el TP normal queda trabado después del bypass, pulsa [R]. Si sigue, rejoinea al servidor. El bypass con reintento NO invoca success; el [S] sí (es el que puede dejar el TP trabado).",
        TextColor3 = muted, Font = Enum.Font.Gotham, TextSize = 8,
        TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 6
    })

    local rsT = game:GetService("ReplicatedStorage")
    local remT = rsT:FindFirstChild("Remotes")
    local tpEv    = remT and remT:FindFirstChild("LocalPlayerTeleport")
    local startEv = remT and remT:FindFirstChild("StartLocalPlayerTeleport")
    local succFn  = remT and remT:FindFirstChild("LocalPlayerTeleportSuccess")

    local bypass, forceSucc = false, false
    local tpId = 100
    local stopFlag = false

    -- Registrar el último success REAL del juego (para restaurar)
    local lastReal = nil
    if hookfunction and succFn then
        pcall(function()
            local old
            old = hookfunction(succFn.InvokeServer, function(self, payload)
                lastReal = payload
                return old(self, payload)
            end)
        end)
    end

    local function currentMapId()
        local id
        pcall(function()
            id = MapManager and MapManager.currentMapData
                and MapManager.currentMapData.mapSlotInfo
                and MapManager.currentMapData.mapSlotInfo.mapId
        end)
        return id or tonumber(box.Text) or 50303
    end

    local function fireTP(id)
        if startEv then pcall(function() startEv:FireServer({ mapId = id }) end) end
        if tpEv then pcall(function() tpEv:FireServer({ mapId = id }) end) end
    end

    local function doTP(goId)
        local id = goId or tonumber(box.Text) or 50303
        status.Text = "Enviando TP a " .. id .. "..."
        fireTP(id)
        if forceSucc and succFn then
            tpId = tpId + 1
            local myId = tpId
            task.spawn(function()
                task.wait(0.4)
                local ok, res = pcall(function()
                    return succFn:InvokeServer({ slotIndex = id, mapId = id, teleportId = myId })
                end)
                status.Text = "Success forzado #" .. myId .. ": "
                    .. (ok and tostring(res) or ("ERR " .. tostring(res)))
            end)
        end
    end

    goBtn.MouseButton1Click:Connect(function() doTP() end)

    byBtn.MouseButton1Click:Connect(function()
        bypass = not bypass
        if bypass then
            byBtn.BackgroundColor3 = Color3.fromRGB(120, 80, 160)
            byBtn.Text = "[B] TP BYPASS (reintentar): ON"
            status.Text = "Reintentando TP cada 0.5 s..."
            stopFlag = false
            local id = tonumber(box.Text) or 50303
            task.spawn(function()
                for _ = 1, 20 do
                    if not bypass or stopFlag then break end
                    doTP(id)
                    task.wait(0.5)
                end
                bypass = false
                byBtn.BackgroundColor3 = Color3.fromRGB(60, 45, 90)
                byBtn.Text = "[B] TP BYPASS (reintentar): OFF"
            end)
        else
            byBtn.BackgroundColor3 = Color3.fromRGB(60, 45, 90)
            byBtn.Text = "[B] TP BYPASS (reintentar): OFF"
            status.Text = "Bypass detenido."
        end
    end)

    succBtn.MouseButton1Click:Connect(function()
        forceSucc = not forceSucc
        if forceSucc then
            succBtn.BackgroundColor3 = Color3.fromRGB(160, 60, 60)
            succBtn.Text = "[S] Forzar success: ON (riesgoso)"
            status.Text = "Forzar success ACTIVADO."
        else
            succBtn.BackgroundColor3 = Color3.fromRGB(90, 50, 50)
            succBtn.Text = "[S] Forzar success: OFF (riesgoso)"
            status.Text = "Forzar success desactivado."
        end
    end)

    restoreBtn.MouseButton1Click:Connect(function()
        stopFlag = true
        bypass = false
        forceSucc = false
        byBtn.BackgroundColor3 = Color3.fromRGB(60, 45, 90)
        byBtn.Text = "[B] TP BYPASS (reintentar): OFF"
        succBtn.BackgroundColor3 = Color3.fromRGB(90, 50, 50)
        succBtn.Text = "[S] Forzar success: OFF (riesgoso)"

        local id = currentMapId()
        status.Text = "Restaurando TP normal (mapa " .. id .. ")..."
        fireTP(id)

        -- Si el juego ya había hecho un success real, lo repetimos con el mismo formato
        task.spawn(function()
            task.wait(1.0)
            if lastReal and succFn then
                local ok, res = pcall(function()
                    return succFn:InvokeServer({
                        slotIndex = lastReal.slotIndex or id,
                        mapId = lastReal.mapId or id,
                        teleportId = lastReal.teleportId or 1
                    })
                end)
                status.Text = "Restaurado con success real: "
                    .. (ok and tostring(res) or ("ERR " .. tostring(res)))
            else
                status.Text = "TP normal reenviado. Si sigue trabado, rejoinea."
            end
        end)
    end)

    local function showThis()
        for _, p in ipairs({ PageRaid, PageFarm, PageQuirk, PageSettings, PageInfo }) do p.Visible = false end
        for _, nm in ipairs({ "ENKY_PotionsPageFinal", "ENKY_HaloPage", "ENKY_RerollPage", "ENKY_OrnPage" }) do
            local p = MainFrame:FindFirstChild(nm)
            if p then p.Visible = false end
        end
        page.Visible = true
        OPT.currentTab = 11
    end
    nav.MouseButton1Click:Connect(showThis)

    for _, b in ipairs({ TabRaidBtn, TabFarmBtn, TabQuirkBtn, TabSettingBtn, TabInfoBtn }) do
        b.MouseButton1Click:Connect(function() page.Visible = false end)
    end
    for _, nm in ipairs({ "ENKY_PotionsNavFinal", "ENKY_HaloNav", "ENKY_RerollNav", "ENKY_OrnNav" }) do
        local b = TabBar:FindFirstChild(nm)
        if b then b.MouseButton1Click:Connect(function() page.Visible = false end) end
    end

    if OPT.MinimizeBtn then
        OPT.MinimizeBtn.MouseButton1Click:Connect(function()
            task.defer(function()
                if MainFrame.Size.Y.Offset <= 30 then
                    page.Visible = false
                elseif OPT.currentTab == 11 then
                    page.Visible = true
                end
            end)
        end)
    end
end)
if not okTP then
    pcall(function()
        local lb = Instance.new("TextLabel", TabBar)
        lb.Size = UDim2.new(1, -12, 0, 40)
        lb.Position = UDim2.new(0, 6, 1, -44)
        lb.BackgroundColor3 = Color3.fromRGB(70, 10, 10)
        lb.TextColor3 = Color3.new(1, 1, 1)
        lb.Font = Enum.Font.Gotham
        lb.TextSize = 8
        lb.TextWrapped = true
        lb.Text = "TP ERROR: " .. tostring(errTP)
        lb.ZIndex = 20
    end)
end


-- ============================================================
-- ENKY · HALOS: daño al pelear / dinero al estar por morir
-- ============================================================
local okHalo, errHalo = pcall(function()
    local function mk(parent, class, props)
        local o = Instance.new(class, parent)
        for k, v in pairs(props) do o[k] = v end
        return o
    end
    local cyan  = Color3.fromRGB(0, 229, 255)
    local white = Color3.new(1, 1, 1)
    local muted = Color3.fromRGB(150, 170, 195)

    local nav = mk(TabBar, "TextButton", {
        Name = "ENKY_HaloNav", Size = UDim2.new(1, -12, 0, 30),
        Position = UDim2.new(0, 6, 0, 246), BackgroundColor3 = Color3.fromRGB(20, 30, 50),
        Text = "[H] Halos", TextColor3 = white, Font = Enum.Font.GothamBold,
        TextSize = 9, ZIndex = 6
    })
    mk(nav, "UICorner", { CornerRadius = UDim.new(0, 6) })
    local ns = mk(nav, "UIStroke", { Color = Color3.fromRGB(40, 90, 140) })
    ns.Thickness = 1
    ns.Transparency = 0.7

    local page = mk(MainFrame, "ScrollingFrame", {
        Name = "ENKY_HaloPage", Size = UDim2.new(1, -156, 1, -40),
        Position = UDim2.new(0, 148, 0, 34), BackgroundColor3 = Color3.fromRGB(11, 17, 30),
        BorderSizePixel = 0, Visible = false, ZIndex = 5, ScrollBarThickness = 4,
        CanvasSize = UDim2.new(0, 0, 0, 640)
    })
    mk(page, "UICorner", { CornerRadius = UDim.new(0, 6) })
    local ps = mk(page, "UIStroke", { Color = Color3.fromRGB(30, 70, 110) })
    ps.Thickness = 1
    ps.Transparency = 0.65

    mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 22), Position = UDim2.new(0, 10, 0, 6),
        BackgroundTransparency = 1, Text = "[H] HALOS · daño / dinero",
        TextColor3 = cyan, Font = Enum.Font.GothamBold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
    })
    mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 14), Position = UDim2.new(0, 10, 0, 28),
        BackgroundTransparency = 1, Text = "Pon los IDs y pulsa Auto. Listar busca halos/chests.",
        TextColor3 = muted, Font = Enum.Font.Gotham, TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
    })

    local function field(label, y, default)
        mk(page, "TextLabel", {
            Size = UDim2.new(0.42, 0, 0, 24), Position = UDim2.new(0, 10, 0, y),
            BackgroundTransparency = 1, Text = label, TextColor3 = muted,
            Font = Enum.Font.GothamBold, TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
        })
        local tb = mk(page, "TextBox", {
            Size = UDim2.new(0.5, -10, 0, 24), Position = UDim2.new(0.46, 0, 0, y),
            BackgroundColor3 = Color3.fromRGB(20, 30, 50), Text = default,
            TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6
        })
        mk(tb, "UICorner", { CornerRadius = UDim.new(0, 5) })
        return tb
    end

    local dmg1 = field("Halo daño 1 ID", 48, "")
    local dmg2 = field("Halo daño 2 ID", 76, "")
    local money = field("Halo dinero ID", 104, "")
    local hpBox = field("Vida % (cambiar)", 132, "35")

    local status = mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 34), Position = UDim2.new(0, 10, 0, 160),
        BackgroundColor3 = Color3.fromRGB(16, 26, 46), Text = "Listo.",
        TextColor3 = cyan, Font = Enum.Font.Gotham, TextSize = 8,
        TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
    })
    mk(status, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local autoBtn = mk(page, "TextButton", {
        Size = UDim2.new(0.48, -8, 0, 28), Position = UDim2.new(0, 10, 0, 200),
        BackgroundColor3 = Color3.fromRGB(30, 80, 100), Text = "[A] AUTO HALO: OFF",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(autoBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    local listBtn = mk(page, "TextButton", {
        Size = UDim2.new(0.48, -8, 0, 28), Position = UDim2.new(0.52, 0, 0, 200),
        BackgroundColor3 = Color3.fromRGB(60, 40, 90), Text = "[L] Listar halos/chests",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(listBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local copyBtn = mk(page, "TextButton", {
        Size = UDim2.new(0.48, -8, 0, 26), Position = UDim2.new(0, 10, 0, 232),
        BackgroundColor3 = Color3.fromRGB(40, 70, 110), Text = "[=] Copiar lista",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(copyBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    local consultBtn = mk(page, "TextButton", {
        Size = UDim2.new(0.48, -8, 0, 26), Position = UDim2.new(0.52, 0, 0, 232),
        BackgroundColor3 = Color3.fromRGB(90, 60, 40), Text = "[?] Consultar IDs",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(consultBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local moneyBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 26), Position = UDim2.new(0, 10, 0, 266),
        BackgroundColor3 = Color3.fromRGB(60, 90, 60), Text = "[M] FORZAR DINERO: OFF",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(moneyBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local moneyIdleOn = false
    local reapplyNow

    local idleBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 26), Position = UDim2.new(0, 10, 0, 470),
        BackgroundColor3 = Color3.fromRGB(50, 60, 90), Text = "[D] Dinero sin enemigos: OFF",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(idleBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    idleBtn.MouseButton1Click:Connect(function()
        moneyIdleOn = not moneyIdleOn
        idleBtn.Text = "[D] Dinero sin enemigos: " .. (moneyIdleOn and "ON" or "OFF")
        idleBtn.BackgroundColor3 = moneyIdleOn and Color3.fromRGB(50, 150, 50) or Color3.fromRGB(50, 60, 90)
    end)

    local reapBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 26), Position = UDim2.new(0, 10, 0, 500),
        BackgroundColor3 = Color3.fromRGB(60, 50, 90), Text = "[R] Reaplicar halos ahora",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(reapBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    reapBtn.MouseButton1Click:Connect(function()
        if reapplyNow then
            reapplyNow()
        else
            status.Text = "Primero activá el auto halo."
        end
    end)

    local chestBtn = mk(page, "TextButton", {
        Size = UDim2.new(0.48, -8, 0, 26), Position = UDim2.new(0, 10, 0, 296),
        BackgroundColor3 = Color3.fromRGB(90, 70, 40), Text = "[K] Key: 1 Bronze ▾",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(chestBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    local testChestBtn = mk(page, "TextButton", {
        Size = UDim2.new(0.48, -8, 0, 26), Position = UDim2.new(0.52, 0, 0, 296),
        BackgroundColor3 = Color3.fromRGB(100, 60, 90), Text = "[?] Probar key",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(testChestBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    local captureBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 26), Position = UDim2.new(0, 10, 0, 356),
        BackgroundColor3 = Color3.fromRGB(120, 50, 50), Text = "[!] Capturar llamada real",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(captureBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    local autoChestBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 26), Position = UDim2.new(0, 10, 0, 326),
        BackgroundColor3 = Color3.fromRGB(40, 70, 110), Text = "[A] AUTO KEY→HALO: OFF",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(autoChestBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local out = mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 90), Position = UDim2.new(0, 10, 0, 386),
        BackgroundColor3 = Color3.fromRGB(16, 26, 46), Text = "",
        TextColor3 = muted, Font = Enum.Font.Gotham, TextSize = 8,
        TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 6
    })
    mk(out, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local RS = game:GetService("ReplicatedStorage")
    local remotes = RS:FindFirstChild("Remotes")
    local useRemote = remotes and remotes:FindFirstChild("UseHalo")

    local function useHalo(id)
        id = tostring(id):match("%d+")
        if not id then return false, "ID inválido" end
        if not useRemote then return false, "UseHalo no existe" end
        local n = tonumber(id)
        local ok = pcall(function() useRemote:InvokeServer(n) end)
        if ok then return true, "UseHalo(" .. id .. ")" end
        ok = pcall(function() useRemote:InvokeServer({ id = n }) end)
        if ok then return true, "UseHalo{id=" .. id .. "}" end
        ok = pcall(function() useRemote:FireServer(n) end)
        if ok then return true, "UseHalo Fire(" .. id .. ")" end
        return false, "UseHalo rechazó el ID " .. id
    end

    -- Config real del juego: PropType 21 = DMG, PropType 1 = Coins
    -- Se carga solo cuando se usa (evita recorrer ReplicatedStorage al iniciar).
    local haloCfg = {}
    local haloCfgLoaded = false
    local function ensureHaloCfg()
        if haloCfgLoaded then return end
        haloCfgLoaded = true
        pcall(function()
            local m = RS:FindFirstChild("Halo", true)
            if m and m:IsA("ModuleScript") then
                local cfg = require(m)
                if type(cfg) == "table" then haloCfg = cfg end
            end
        end)
    end

    local owned = {}
    pcall(function()
        local ev = remotes and remotes:FindFirstChild("UpdateHaloData")
        if ev then
            ev.OnClientEvent:Connect(function(payload)
                pcall(function()
                    if type(payload) ~= "table" then return end
                    local group = payload[1] or payload
                    for k, v in pairs(group) do
                        local id = v.id or tonumber(tostring(k):match("%d+"))
                        if id and v.isExsit then owned[id] = true end
                    end
                end)
            end)
        end
    end)

    local bufferRemote = remotes and remotes:FindFirstChild("BufferHalo")
    local function callHalo(r, id)
        if not r or not id then return false end
        return pcall(function()
            if r:IsA("RemoteFunction") then r:InvokeServer(id) else r:FireServer(id) end
        end)
    end
    -- UpdateHaloData solo manda los halos que cambiaron, no el inventario completo.
    -- Por eso se prueba UseHalo(id) de mayor a menor valor para descubrir cuáles tenés.
    local function bestIds(prop)
        ensureHaloCfg()
        local list = {}
        for id, c in pairs(haloCfg) do
            if type(c) == "table" and c.PropType == prop then
                list[#list + 1] = { id = tonumber(id) or id, val = tonumber(c.PropValue) or 0 }
            end
        end
        table.sort(list, function(a, b) return a.val > b.val end)
        -- Límite de pruebas para no saturar el servidor al iniciar
        local found = {}
        local probes = 0
        for _, e in ipairs(list) do
            if #found >= 2 or probes >= 14 then break end
            probes = probes + 1
            local ok, res = pcall(function() return useRemote:InvokeServer(e.id) end)
            if not (ok and res == true) and bufferRemote then
                ok, res = pcall(function() return bufferRemote:InvokeServer(e.id) end)
            end
            if ok and res == true then found[#found + 1] = e.id end
            task.wait(0.05)
        end
        return found[1], found[2]
    end

    local cachedD1, cachedD2, cachedMoney, cachedMoney2
    local function refreshBest()
        cachedD1, cachedD2 = bestIds(21)       -- daño
        cachedMoney, cachedMoney2 = bestIds(1) -- coins
    end

    local autoOn = false
    local currentMode = ""
    local lastApplyTick = 0
    local lastEquipId, lastBufferId = nil, nil
    local forceMoney = false

    local function setPair(mode, equipId, bufferId)
        local bId = bufferId or equipId
        -- Solo saltear si es exactamente el mismo par y hace poco que lo puse.
        -- Si cambió el ID o quitaron un halo, se reaplica enseguida.
        if currentMode == mode and lastEquipId == equipId and lastBufferId == bId
            and (tick() - lastApplyTick) < 8 then return end
        local okE = callHalo(useRemote, equipId)
        -- Sin segundo ID no se toca el buffer (evita poner el mismo halo dos veces)
        local okB = false
        if bufferId ~= nil then okB = callHalo(bufferRemote, bufferId) end
        if okE or okB then
            currentMode = mode
            lastEquipId, lastBufferId = equipId, bufferId
            lastApplyTick = tick()
            status.TextColor3 = cyan
            status.Text = "Halo " .. mode .. ": equip=" .. tostring(equipId)
                .. " buffer=" .. tostring(bufferId or "-")
        else
            status.TextColor3 = Color3.fromRGB(255, 120, 120)
            status.Text = "No se pudo activar el halo " .. mode
        end
    end

    -- El botón [R] Reaplicar fuerza que el bucle vuelva a poner los halos
    reapplyNow = function()
        lastApplyTick = 0
        currentMode = ""
        status.Text = "Reaplicando halos en el próximo ciclo..."
    end

    local function parseIds(str)
        local ids = {}
        for n in tostring(str or ""):gmatch("%d+") do ids[#ids + 1] = tonumber(n) end
        return ids
    end

    -- Canje de chests (HaloType: 1 Bronze, 2 gold, 3 diamond, 4 Secret)
    local exchangeRemote = remotes and remotes:FindFirstChild("RerollHalo")
    local chestNames = { "Bronze", "gold", "diamond", "Secret" }
    local chestType = 1
    local autoChestOn = false

    -- La máquina del juego llama a RerollHalo con un número (1..4)
    local function doExchange()
        if not exchangeRemote then return false, "RerollHalo no existe" end
        local ok, res = pcall(function() return exchangeRemote:InvokeServer(chestType) end)
        return ok, res
    end

    chestBtn.MouseButton1Click:Connect(function()
        chestType = (chestType % 4) + 1
        chestBtn.Text = "[K] Key: " .. chestType .. " " .. chestNames[chestType] .. " ▾"
        status.Text = "Key seleccionada: " .. chestNames[chestType] .. ". Prueba la key."
    end)

    testChestBtn.MouseButton1Click:Connect(function()
        if not exchangeRemote then
            status.Text = "RerollHalo no existe."
            return
        end
        local lines = {}
        for ht = 1, 4 do
            local ok, res = pcall(function() return exchangeRemote:InvokeServer(ht) end)
            lines[#lines + 1] = ht .. ") " .. chestNames[ht] .. " -> " .. (ok and tostring(res) or ("ERR " .. tostring(res)))
        end
        out.Text = table.concat(lines, "\n")
        out.Size = UDim2.new(1, -20, 0, math.max(90, #lines * 12 + 10))
        page.CanvasSize = UDim2.new(0, 0, 0, 386 + out.Size.Y.Offset + 30)
        status.Text = "Probado con RerollHalo. Probá AUTO KEY→HALO."
    end)

    autoChestBtn.MouseButton1Click:Connect(function()
        autoChestOn = not autoChestOn
        if autoChestOn then
            autoChestBtn.BackgroundColor3 = Color3.fromRGB(50, 150, 50)
            autoChestBtn.Text = "[A] AUTO KEY→HALO: ON"
            task.spawn(function()
                while autoChestOn and page.Parent do
                    local ok, res = doExchange()
                    if ok then
                        status.Text = "Key " .. chestNames[chestType] .. ": " .. tostring(res)
                    else
                        status.Text = tostring(res)
                    end
                    task.wait(3)
                end
            end)
        else
            autoChestBtn.BackgroundColor3 = Color3.fromRGB(40, 70, 110)
            autoChestBtn.Text = "[A] AUTO KEY→HALO: OFF"
            status.Text = "Auto canje detenido."
        end
    end)

    -- Capturar la llamada real que hace el juego al usar la máquina
    captureBtn.MouseButton1Click:Connect(function()
        if not exchangeRemote then
            status.Text = "ExchangeHaloDrawItem no existe."
            return
        end
        local function ser(v, d)
            d = d or 0
            if d > 3 then return "..." end
            if type(v) == "table" then
                local p = {}
                for k, val in pairs(v) do
                    if #p < 20 then p[#p + 1] = tostring(k) .. "=" .. ser(val, d + 1) end
                end
                return "{" .. table.concat(p, ", ") .. "}"
            end
            return tostring(v)
        end
        local hookOld = nil
        local ok = pcall(function()
            local orig = exchangeRemote.InvokeServer
            local hook
            hook = function(self, ...)
                local args = { ... }
                local txt = "CAPTURADO: " .. ser(args)
                out.Text = txt .. "\n" .. out.Text
                out.Size = UDim2.new(1, -20, 0, math.max(90, #out.Text / 60 * 12 + 30))
                page.CanvasSize = UDim2.new(0, 0, 0, 386 + out.Size.Y.Offset + 30)
                if hookOld then return hookOld(self, ...) end
                return orig(self, ...)
            end
            hookOld = orig
            if hookfunction then
                hookfunction(orig, hook)
            else
                exchangeRemote.InvokeServer = hook
            end
        end)
        if ok then
            status.Text = "Capturando. Usá la máquina de halos UNA vez."
        else
            status.Text = "No se pudo enganchar. Usá [?] Probar key."
        end
    end)

    -- El botón de dinero aplica el halo de una vez, aunque el auto esté apagado
    moneyBtn.MouseButton1Click:Connect(function()
        forceMoney = not forceMoney
        currentMode = ""
        if forceMoney then
            moneyBtn.BackgroundColor3 = Color3.fromRGB(50, 150, 50)
            moneyBtn.Text = "[M] FORZAR DINERO: ON"
            if not cachedMoney then refreshBest() end
            local ids = parseIds(money.Text)
            local m1 = ids[1] or cachedMoney or 1
            local m2 = ids[2] or cachedMoney2
            setPair("dinero", m1, m2)
        else
            moneyBtn.BackgroundColor3 = Color3.fromRGB(60, 90, 60)
            moneyBtn.Text = "[M] FORZAR DINERO: OFF"
            status.Text = "Modo dinero desactivado."
        end
    end)

    autoBtn.MouseButton1Click:Connect(function()
        autoOn = not autoOn
        currentMode = ""
        if autoOn then
            -- El auto toma el control: el modo forzado manual se apaga
            forceMoney = false
            moneyBtn.BackgroundColor3 = Color3.fromRGB(60, 90, 60)
            moneyBtn.Text = "[M] FORZAR DINERO: OFF"
            autoBtn.BackgroundColor3 = Color3.fromRGB(50, 180, 50)
            autoBtn.Text = "[A] AUTO HALO: ON"
            status.Text = "Auto Halo activado. Refrescando halos..."
            -- Forzar a que el servidor mande UpdateHaloData para saber qué halos tenés
            pcall(function()
                if useRemote then useRemote:InvokeServer(1) end
                if bufferRemote then bufferRemote:InvokeServer(1) end
            end)
            task.wait(0.5)
            refreshBest()
            local warned = false
            local noEnemyTime = 0
            local lastGuid, lastHp, lastHpT, dps = nil, nil, 0, 0
            task.spawn(function()
                while autoOn and page.Parent do
                    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
                    if hum and hum.MaxHealth > 0 then
                        local pct = (hum.Health / hum.MaxHealth) * 100
                        local limit = tonumber(hpBox.Text) or 35
                        local bestD1, bestD2 = cachedD1, cachedD2  -- DMG
                        local bestMoney, bestMoney2 = cachedMoney, cachedMoney2  -- Coins
                        if not bestD1 and not warned then
                            warned = true
                            status.Text = "Sin halos detectados. Usando 2/5 (daño) y 1 (dinero) o poné IDs."
                        end
                        local equipDmg = (dmg1.Text ~= "" and tonumber(dmg1.Text)) or bestD1 or 2
                        local bufferDmg = (dmg2.Text ~= "" and tonumber(dmg2.Text)) or nil or 5
                        local mIds = parseIds(money.Text)
                        local equipMoney = mIds[1] or bestMoney or 1
                        local bufferMoney = mIds[2] or bestMoney2

                        -- Predicción: medir la vida del NPC y el daño que le hacemos
                        -- para cambiar a halo de dinero justo antes de que muera.
                        local curGuid, curHp = nil, nil
                        pcall(function()
                            if OPT and OPT.sb and OPT.sb.getSortedEnemies then
                                local hrp2 = getRootPart()
                                local enemies = OPT.sb.getSortedEnemies(hrp2 and hrp2.Position)
                                if enemies and #enemies > 0 then
                                    local e = enemies[1]
                                    curGuid, curHp = e.guid or e.name, tonumber(e.hp)
                                end
                            end
                        end)

                        local nowT = tick()
                        local ttl = math.huge -- tiempo estimado para matar al NPC
                        if curGuid and curHp and curHp > 0 then
                            noEnemyTime = 0
                            if lastGuid == curGuid and lastHp and curHp < lastHp then
                                local dt = math.max(nowT - lastHpT, 0.05)
                                local inst = (lastHp - curHp) / dt
                                dps = (dps * 0.6) + (inst * 0.4)
                            elseif lastGuid ~= curGuid then
                                dps = 0
                            end
                            if dps > 0 then ttl = curHp / dps end
                            lastGuid, lastHp, lastHpT = curGuid, curHp, nowT
                        else
                            noEnemyTime = noEnemyTime + 0.25
                            lastGuid, lastHp = nil, nil
                        end

                        local aboutToKill = (ttl <= 1.2)
                        local wantMoney = forceMoney or (pct <= limit) or (moneyIdleOn and noEnemyTime >= 1.5) or aboutToKill
                        if wantMoney and equipMoney then
                            setPair("dinero", equipMoney, bufferMoney)
                        elseif equipDmg then
                            setPair("daño", equipDmg, bufferDmg)
                        end
                    end
                    task.wait(0.25)
                end
            end)
        else
            autoBtn.BackgroundColor3 = Color3.fromRGB(30, 80, 100)
            autoBtn.Text = "[A] AUTO HALO: OFF"
            status.Text = "Auto Halo desactivado."
        end
    end)

    listBtn.MouseButton1Click:Connect(function()
        local lines = {}
        local names = {}
        if remotes then
            for _, c in ipairs(remotes:GetChildren()) do
                local n = c.Name:lower()
                if n:find("halo") or n:find("headdress") or n:find("chest") or n:find("draw") then
                    names[#names + 1] = "REM " .. c.ClassName .. " | " .. c.Name
                end
            end
        end
        for _, o in ipairs(workspace:GetDescendants()) do
            local n = o.Name:lower()
            if n:find("halo") or n:find("headdress") or n:find("chest") then
                names[#names + 1] = "OBJ " .. o.ClassName .. " | " .. o.Name
            end
            if #names > 80 then break end
        end
        lines[1] = "Halos/chests encontrados: " .. #names
        for i = 1, math.min(#names, 40) do lines[#lines + 1] = "  " .. names[i] end
        if #names == 0 then lines[#lines + 1] = "  (usa el detector [N] para ver los remotos halo)" end

        -- Lista completa de halos del juego con sus IDs y efecto
        ensureHaloCfg()
        lines[#lines + 1] = "--- HALOS (ID | efecto | tipo) ---"
        local hlist = {}
        for id, c in pairs(haloCfg) do
            if type(c) == "table" then
                hlist[#hlist + 1] = { id = tonumber(id) or id, desc = tostring(c.Desc or ""), pt = c.PropType or 0, val = tonumber(c.PropValue) or 0 }
            end
        end
        table.sort(hlist, function(a, b)
            if a.pt == b.pt then return a.val > b.val end
            return a.pt < b.pt
        end)
        for i = 1, math.min(#hlist, 70) do
            local h = hlist[i]
            local tag = (h.pt == 1 and "COINS") or (h.pt == 21 and "DMG") or ("T" .. tostring(h.pt))
            lines[#lines + 1] = "  " .. h.id .. " | " .. h.desc .. " | " .. tag
        end
        out.Text = table.concat(lines, "\n")
        page.CanvasSize = UDim2.new(0, 0, 0, math.max(540, #lines * 11 + 490))
        status.Text = "Listado listo. Usa [=] Copiar lista."
    end)

    copyBtn.MouseButton1Click:Connect(function()
        local txt = out.Text
        if txt == "" then
            status.Text = "Primero pulsa [L] Listar halos/chests."
            return
        end
        if setclipboard then
            pcall(setclipboard, txt)
            status.TextColor3 = cyan
            status.Text = "Lista copiada al portapapeles."
        else
            status.TextColor3 = Color3.fromRGB(255, 120, 120)
            status.Text = "setclipboard no disponible en este executor."
        end
    end)

    -- Bypass experimental: intentar equipar/buffear un halo que quizás no tenés.
    -- Se confirma escuchando UpdateHaloData (si el servidor lo aceptó, lo avisa).
    local forceBox = mk(page, "TextBox", {
        Size = UDim2.new(0.28, -6, 0, 24), Position = UDim2.new(0, 10, 0, 534),
        BackgroundColor3 = Color3.fromRGB(20, 30, 50), Text = "61",
        PlaceholderText = "ID", TextColor3 = white,
        Font = Enum.Font.GothamBold, TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6
    })
    mk(forceBox, "UICorner", { CornerRadius = UDim.new(0, 5) })
    local forceBtn = mk(page, "TextButton", {
        Size = UDim2.new(0.35, -6, 0, 24), Position = UDim2.new(0.28, 0, 0, 534),
        BackgroundColor3 = Color3.fromRGB(90, 50, 50), Text = "[!] Forzar halo",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(forceBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    local forceBufBtn = mk(page, "TextButton", {
        Size = UDim2.new(0.35, -6, 0, 24), Position = UDim2.new(0.65, 0, 0, 534),
        BackgroundColor3 = Color3.fromRGB(50, 60, 90), Text = "[!] Forzar buffer",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(forceBufBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local forceStatus = mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 30), Position = UDim2.new(0, 10, 0, 562),
        BackgroundColor3 = Color3.fromRGB(16, 26, 46), Text = "Bypass: esperando...",
        TextColor3 = muted, Font = Enum.Font.Gotham, TextSize = 8,
        TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
    })
    mk(forceStatus, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local function tryForce(useBuffer)
        local id = tonumber(forceBox.Text)
        if not id then forceStatus.Text = "ID inválido." return end
        local target = useBuffer and bufferRemote or useRemote
        if not target then forceStatus.Text = "Remoto no disponible." return end

        local ack = false
        local updEv = remotes and remotes:FindFirstChild("UpdateHaloData")
        local conn = updEv and updEv.OnClientEvent:Connect(function(payload)
            pcall(function()
                local group = payload[1] or payload
                for k, v in pairs(group) do
                    local hid = v.id or tonumber(tostring(k):match("%d+"))
                    if hid == id and (v.isEquip or v.isBuffer or v.isExsit) then
                        ack = true
                    end
                end
            end)
        end)

        forceStatus.TextColor3 = muted
        forceStatus.Text = (useBuffer and "BufferHalo" or "UseHalo") .. "(" .. id .. ") enviado..."
        local ok, res = pcall(function() return target:InvokeServer(id) end)
        task.delay(1.5, function()
            if conn then conn:Disconnect() end
            if ack then
                forceStatus.TextColor3 = cyan
                forceStatus.Text = "BYPASS OK: el servidor aceptó el halo " .. id
                    .. " (" .. (useBuffer and "buffer" or "equip") .. ")"
            elseif ok and res == true then
                forceStatus.TextColor3 = cyan
                forceStatus.Text = "Aceptado (true): halo " .. id
            else
                forceStatus.TextColor3 = Color3.fromRGB(255, 120, 120)
                forceStatus.Text = "Rechazado: " .. tostring(res)
                    .. " (no tenés ese halo o el server lo valida)"
            end
        end)
    end
    forceBtn.MouseButton1Click:Connect(function() tryForce(false) end)
    forceBufBtn.MouseButton1Click:Connect(function() tryForce(true) end)

    -- Detección visible: prueba de mejor a peor y muestra qué IDs respondieron
    local detectBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 26), Position = UDim2.new(0, 10, 0, 600),
        BackgroundColor3 = Color3.fromRGB(40, 70, 110), Text = "[?] Detectar mis halos (daño/dinero)",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(detectBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    detectBtn.MouseButton1Click:Connect(function()
        status.TextColor3 = muted
        status.Text = "Detectando halos..."
        task.spawn(function()
            local d1, d2 = bestIds(21)
            local m1, m2 = bestIds(1)
            out.Text = "Daño:  " .. tostring(d1) .. ", " .. tostring(d2)
                .. "\nDinero: " .. tostring(m1) .. ", " .. tostring(m2)
                .. "\n\nSi falta alguno, ponelo a mano en los campos."
            status.TextColor3 = cyan
            status.Text = "Detección lista."
            -- Dejar puesto el mejor de daño
            if d1 then
                lastApplyTick = 0
                currentMode = ""
                setPair("daño", d1, d2)
            end
        end)
    end)

    consultBtn.MouseButton1Click:Connect(function()
        local lines = {}
        local up = unpack or table.unpack
        local function dump(v, d)
            d = d or 0
            if d > 3 then return "..." end
            if type(v) == "table" then
                local parts = {}
                for k, val in pairs(v) do
                    if #parts < 20 then parts[#parts + 1] = tostring(k) .. "=" .. dump(val, d + 1) end
                end
                return "{" .. table.concat(parts, ", ") .. "}"
            end
            return tostring(v)
        end

        local haloRs = {}
        if remotes then
            for _, c in ipairs(remotes:GetChildren()) do
                local n = c.Name:lower()
                if n:find("halo") or n:find("headdress") then haloRs[#haloRs + 1] = c end
            end
        end
        lines[#lines + 1] = "Remotos HALO exactos: " .. #haloRs
        for i, r in ipairs(haloRs) do
            lines[#lines + 1] = "  " .. i .. ") '" .. r.Name .. "' (" .. r.ClassName .. ")"
        end

        for _, r in ipairs(haloRs) do
            for j, args in ipairs({ {}, { 1 }, { 2 }, { 3 }, { LocalPlayer.UserId }, { LocalPlayer.Name } }) do
                local ok, res = pcall(function()
                    if r:IsA("RemoteFunction") then return r:InvokeServer(up(args)) end
                    r:FireServer(up(args))
                    return "fired"
                end)
                local s = ok and dump(res) or ("ERR " .. dump(res))
                if #s > 220 then s = s:sub(1, 220) .. "..." end
                lines[#lines + 1] = r.Name .. " [" .. j .. "]: " .. s
            end
        end

        local rb = remotes and remotes:FindFirstChild("GetRandomBuffState")
        if rb and rb:IsA("RemoteFunction") then
            local ok, res = pcall(function() return rb:InvokeServer() end)
            lines[#lines + 1] = "GetRandomBuffState dump: " .. (ok and dump(res) or ("ERR " .. dump(res)))
        end

        local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local found = {}
        if pg then
            for _, o in ipairs(pg:GetDescendants()) do
                local insideOurGui = false
                local p = o
                while p do
                    if p == ScreenGui then insideOurGui = true break end
                    p = p.Parent
                end
                if not insideOurGui and (o:IsA("TextLabel") or o:IsA("TextButton")) then
                    local t = tostring(o.Text)
                    if t:lower():find("halo") then found[#found + 1] = t end
                end
                if #found > 30 then break end
            end
        end
        lines[#lines + 1] = "UI del juego con texto Halo: " .. #found
        for i = 1, math.min(#found, 20) do lines[#lines + 1] = "  " .. found[i] end

        out.Text = table.concat(lines, "\n")
        page.CanvasSize = UDim2.new(0, 0, 0, math.max(540, #lines * 12 + 490))
        status.TextColor3 = cyan
        status.Text = "Consulta lista. Copia con [=]."
    end)

    local function showThis()
        for _, p in ipairs({ PageRaid, PageFarm, PageQuirk, PageSettings, PageInfo }) do p.Visible = false end
        local pot = MainFrame:FindFirstChild("ENKY_PotionsPageFinal")
        if pot then pot.Visible = false end
        local tpPage = MainFrame:FindFirstChild("ENKY_TpPage")
        if tpPage then tpPage.Visible = false end
        page.Visible = true
        OPT.currentTab = 8
        local bar = TabBar:FindFirstChild("ENKYActiveBar")
        if bar then bar.Position = UDim2.new(0, 6, 0, 15 + 7 * 34) end
    end
    nav.MouseButton1Click:Connect(showThis)

    for _, b in ipairs({ TabRaidBtn, TabFarmBtn, TabQuirkBtn, TabSettingBtn, TabInfoBtn }) do
        b.MouseButton1Click:Connect(function() page.Visible = false end)
    end
    for _, nm in ipairs({ "ENKY_PotionsNavFinal", "ENKY_TpNav" }) do
        local other = TabBar:FindFirstChild(nm)
        if other then other.MouseButton1Click:Connect(function() page.Visible = false end) end
    end

    if OPT.MinimizeBtn then
        OPT.MinimizeBtn.MouseButton1Click:Connect(function()
            task.defer(function()
                if MainFrame.Size.Y.Offset <= 30 then
                    page.Visible = false
                elseif OPT.currentTab == 8 then
                    page.Visible = true
                end
            end)
        end)
    end
end)
if not okHalo then
    pcall(function()
        local lb = Instance.new("TextLabel", TabBar)
        lb.Size = UDim2.new(1, -12, 0, 40)
        lb.Position = UDim2.new(0, 6, 1, -44)
        lb.BackgroundColor3 = Color3.fromRGB(70, 10, 10)
        lb.TextColor3 = Color3.new(1, 1, 1)
        lb.Font = Enum.Font.Gotham
        lb.TextSize = 8
        lb.TextWrapped = true
        lb.Text = "HALO ERROR: " .. tostring(errHalo)
        lb.ZIndex = 20
    end)
end


-- ============================================================
-- ENKY · sección independiente: REROLL DE HALOS (consume keys)
-- ============================================================
local okRR, errRR = pcall(function()
    local function mk(parent, class, props)
        local o = Instance.new(class, parent)
        for k, v in pairs(props) do o[k] = v end
        return o
    end
    local cyan  = Color3.fromRGB(0, 229, 255)
    local white = Color3.new(1, 1, 1)
    local muted = Color3.fromRGB(150, 170, 195)

    -- Sacar los botones viejos de key que estaban en Halos
    local oldHalo = MainFrame:FindFirstChild("ENKY_HaloPage")
    if oldHalo then
        for _, o in ipairs(oldHalo:GetChildren()) do
            if o:IsA("TextButton") then
                local tx = o.Text:lower()
                if tx:find("key:") or tx:find("probar key") or tx:find("auto key") then
                    o:Destroy()
                end
            end
        end
    end

    -- Reacomodar los 9 botones del menú (espacio 32)
    local spacing = 32
    local navList = { TabRaidBtn, TabFarmBtn, TabQuirkBtn, TabSettingBtn, TabInfoBtn }
    for _, nm in ipairs({ "ENKY_PotionsNavFinal", "ENKY_TpNav", "ENKY_HaloNav" }) do
        local b = TabBar:FindFirstChild(nm)
        if b then navList[#navList + 1] = b end
    end
    local nav = mk(TabBar, "TextButton", {
        Name = "ENKY_RerollNav", Size = UDim2.new(1, -12, 0, 28),
        Position = UDim2.new(0, 6, 0, 8 + #navList * spacing),
        BackgroundColor3 = Color3.fromRGB(20, 30, 50), Text = "[K] Reroll",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(nav, "UICorner", { CornerRadius = UDim.new(0, 6) })
    local ns = mk(nav, "UIStroke", { Color =Color3.fromRGB(40, 90, 140) })
    ns.Thickness = 1
    ns.Transparency = 0.7

    for i, b in ipairs(navList) do
        if b then
            b.Size = UDim2.new(1, -12, 0, 28)
            b.Position = UDim2.new(0, 6, 0, 8 + (i - 1) * spacing)
        end
    end
    navList[#navList + 1] = nav

    local bar = TabBar:FindFirstChild("ENKYActiveBar")
    if bar then
        for i, b in ipairs(navList) do
            if b then
                b.MouseButton1Click:Connect(function()
                    bar.Position = UDim2.new(0, 6, 0, 15 + (i - 1) * spacing)
                end)
            end
        end
    end

    local page = mk(MainFrame, "ScrollingFrame", {
        Name = "ENKY_RerollPage", Size = UDim2.new(1, -156, 1, -40),
        Position = UDim2.new(0, 148, 0, 34), BackgroundColor3 = Color3.fromRGB(11, 17, 30),
        BorderSizePixel = 0, Visible = false, ZIndex = 5, ScrollBarThickness = 4,
        CanvasSize = UDim2.new(0, 0, 0, 260)
    })
    mk(page, "UICorner", { CornerRadius = UDim.new(0, 6) })
    local ps = mk(page, "UIStroke", { Color =Color3.fromRGB(30, 70, 110) })
    ps.Thickness = 1
    ps.Transparency = 0.65

    mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 22), Position = UDim2.new(0, 10, 0, 6),
        BackgroundTransparency = 1, Text = "[K] REROLL DE HALOS", TextColor3 = cyan,
        Font = Enum.Font.GothamBold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
    })
    mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 14), Position = UDim2.new(0, 10, 0, 28),
        BackgroundTransparency = 1, Text = "RerollHalo(1..4): 1 Bronze · 2 Gold · 3 Diamond · 4 Secret",
        TextColor3 = muted, Font = Enum.Font.Gotham, TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
    })

    local status = mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 30), Position = UDim2.new(0, 10, 0, 48),
        BackgroundColor3 = Color3.fromRGB(16, 26, 46), Text = "Listo.",
        TextColor3 = cyan, Font = Enum.Font.Gotham, TextSize = 8,
        TextWrapped = true, ZIndex = 6
    })
    mk(status, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local keyNames = { "Bronze", "Gold", "Diamond", "Secret" }
    local keyType = 1
    local keyBtn = mk(page, "TextButton", {
        Size = UDim2.new(0.48, -8, 0, 28), Position = UDim2.new(0, 10, 0, 86),
        BackgroundColor3 = Color3.fromRGB(90, 70, 40), Text = "[K] Key: 1 " .. keyNames[1] .. " ▾",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(keyBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    local onceBtn = mk(page, "TextButton", {
        Size = UDim2.new(0.48, -8, 0, 28), Position = UDim2.new(0.52, 0, 0, 86),
        BackgroundColor3 = Color3.fromRGB(60, 40, 90), Text = "[!] Probar 1 vez",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(onceBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local toggleBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 30), Position = UDim2.new(0, 10, 0, 122),
        BackgroundColor3 = Color3.fromRGB(30, 80, 100), Text = "[A] AUTO REROLL: OFF",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 10, ZIndex = 6
    })
    mk(toggleBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local speedBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 26), Position = UDim2.new(0, 10, 0, 158),
        BackgroundColor3 = Color3.fromRGB(60, 50, 90), Text = "[=] Velocidad: Normal ▾",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(speedBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local rs2 = game:GetService("ReplicatedStorage")
    local remotes2 = rs2:FindFirstChild("Remotes")
    local rrRemote = remotes2 and remotes2:FindFirstChild("RerollHalo")
    local rrOn = false
    local rrCount = 0
    local speedModes = {
        { name = "Normal", delay = 1.5 },
        { name = "Rápida", delay = 0.5 },
        { name = "TURBO", delay = 0.15 },
    }
    local speedIndex = 1

    speedBtn.MouseButton1Click:Connect(function()
        speedIndex = (speedIndex % #speedModes) + 1
        speedBtn.Text = "[=] Velocidad: " .. speedModes[speedIndex].name .. " ▾"
        status.Text = "Velocidad: " .. speedModes[speedIndex].name
    end)

    local rrPending = false
    local function doReroll()
        if not rrRemote then
            status.Text = "RerollHalo no existe."
            return false
        end
        -- Si el servidor aún no respondió, no acumular llamadas
        if rrPending then return false end
        rrPending = true
        local ok, res = pcall(function() return rrRemote:InvokeServer(keyType) end)
        rrPending = false
        if ok then
            rrCount = rrCount + 1
            status.Text = "Reroll #" .. rrCount .. " (" .. keyNames[keyType] .. "): " .. tostring(res)
        else
            status.Text = "ERR: " .. tostring(res)
        end
        return ok
    end

    keyBtn.MouseButton1Click:Connect(function()
        keyType = (keyType % 4) + 1
        keyBtn.Text = "[K] Key: " .. keyType .. " " .. keyNames[keyType] .. " ▾"
        status.Text = "Key: " .. keyNames[keyType]
    end)
    onceBtn.MouseButton1Click:Connect(function() doReroll() end)

    toggleBtn.MouseButton1Click:Connect(function()
        rrOn = not rrOn
        if rrOn then
            toggleBtn.BackgroundColor3 = Color3.fromRGB(50, 180, 50)
            toggleBtn.Text = "[A] AUTO REROLL: ON"
            status.Text = "Auto reroll iniciado."
            task.spawn(function()
                while rrOn and page.Parent do
                    -- TURBO dispara varias llamadas en paralelo; InvokeServer espera
                    -- al servidor, así que con una sola call "0.15s" se sentía normal.
                    local burst = (speedIndex == 3 and 4) or (speedIndex == 2 and 2) or 1
                    for _ = 1, burst do
                        task.spawn(function() doReroll() end)
                    end
                    task.wait(speedModes[speedIndex].delay)
                end
            end)
        else
            toggleBtn.BackgroundColor3 = Color3.fromRGB(30, 80, 100)
            toggleBtn.Text = "[A] AUTO REROLL: OFF"
            status.Text = "Auto reroll detenido. Total: " .. rrCount
        end
    end)

    local function showThis()
        for _, p in ipairs({ PageRaid, PageFarm, PageQuirk, PageSettings, PageInfo }) do p.Visible = false end
        for _, nm in ipairs({ "ENKY_PotionsPageFinal", "ENKY_TpPage", "ENKY_HaloPage" }) do
            local p = MainFrame:FindFirstChild(nm)
            if p then p.Visible = false end
        end
        page.Visible = true
        OPT.currentTab = 9
        if bar then bar.Position = UDim2.new(0, 6, 0, 15 + 8 * spacing) end
    end
    nav.MouseButton1Click:Connect(showThis)

    for _, b in ipairs({ TabRaidBtn, TabFarmBtn, TabQuirkBtn, TabSettingBtn, TabInfoBtn }) do
        b.MouseButton1Click:Connect(function() page.Visible = false end)
    end
    for _, nm in ipairs({ "ENKY_PotionsNavFinal", "ENKY_TpNav", "ENKY_HaloNav" }) do
        local b = TabBar:FindFirstChild(nm)
        if b then b.MouseButton1Click:Connect(function() page.Visible = false end) end
    end

    if OPT.MinimizeBtn then
        OPT.MinimizeBtn.MouseButton1Click:Connect(function()
            task.defer(function()
                if MainFrame.Size.Y.Offset <= 30 then
                    page.Visible = false
                elseif OPT.currentTab == 9 then
                    page.Visible = true
                end
            end)
        end)
    end
end)
if not okRR then
    pcall(function()
        local lb = Instance.new("TextLabel", TabBar)
        lb.Size = UDim2.new(1, -12, 0, 40)
        lb.Position = UDim2.new(0, 6, 1, -44)
        lb.BackgroundColor3 = Color3.fromRGB(70, 10, 10)
        lb.TextColor3 = Color3.new(1, 1, 1)
        lb.Font = Enum.Font.Gotham
        lb.TextSize = 8
        lb.TextWrapped = true
        lb.Text = "REROLL ERROR: " .. tostring(errRR)
        lb.ZIndex = 20
    end)
end


-- ============================================================
-- ENKY · sección: ORNAMENTOS / HEADGEAR (RerollOrnament)
-- ============================================================
local okOrn, errOrn = pcall(function()
    local function mk(parent, class, props)
        local o = Instance.new(class, parent)
        for k, v in pairs(props) do o[k] = v end
        return o
    end
    local cyan  = Color3.fromRGB(0, 229, 255)
    local white = Color3.new(1, 1, 1)
    local muted = Color3.fromRGB(150, 170, 195)

    -- 10 botones del menú, espaciado 28
    local spacing = 28
    local navs = { TabRaidBtn, TabFarmBtn, TabQuirkBtn, TabSettingBtn, TabInfoBtn }
    for _, nm in ipairs({ "ENKY_PotionsNavFinal", "ENKY_TpNav", "ENKY_HaloNav", "ENKY_RerollNav" }) do
        local b = TabBar:FindFirstChild(nm)
        if b then navs[#navs + 1] = b end
    end
    local nav = mk(TabBar, "TextButton", {
        Name = "ENKY_OrnNav", Size = UDim2.new(1, -12, 0, 26),
        Position = UDim2.new(0, 6, 0, 8 + #navs * spacing),
        BackgroundColor3 = Color3.fromRGB(20, 30, 50), Text = "[O] Ornamentos",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(nav, "UICorner", { CornerRadius = UDim.new(0, 6) })
    local ns = mk(nav, "UIStroke", { Color = Color3.fromRGB(40, 90, 140) })
    ns.Thickness = 1
    ns.Transparency = 0.7

    for i, b in ipairs(navs) do
        if b then
            b.Size = UDim2.new(1, -12, 0, 26)
            b.Position = UDim2.new(0, 6, 0, 8 + (i - 1) * spacing)
        end
    end
    navs[#navs + 1] = nav

    local bar = TabBar:FindFirstChild("ENKYActiveBar")
    if bar then
        for i, b in ipairs(navs) do
            if b then
                b.MouseButton1Click:Connect(function()
                    bar.Position = UDim2.new(0, 6, 0, 13 + (i - 1) * spacing)
                end)
            end
        end
    end

    local page = mk(MainFrame, "ScrollingFrame", {
        Name = "ENKY_OrnPage", Size = UDim2.new(1, -156, 1, -40),
        Position = UDim2.new(0, 148, 0, 34), BackgroundColor3 = Color3.fromRGB(11, 17, 30),
        BorderSizePixel = 0, Visible = false, ZIndex = 5, ScrollBarThickness = 4,
        CanvasSize = UDim2.new(0, 0, 0, 260)
    })
    mk(page, "UICorner", { CornerRadius = UDim.new(0, 6) })
    local ps = mk(page, "UIStroke", { Color = Color3.fromRGB(30, 70, 110) })
    ps.Thickness = 1
    ps.Transparency = 0.65

    mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 22), Position = UDim2.new(0, 10, 0, 6),
        BackgroundTransparency = 1, Text = "[O] ORNAMENTOS / HEADGEAR", TextColor3 = cyan,
        Font = Enum.Font.GothamBold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
    })
    mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 14), Position = UDim2.new(0, 10, 0, 28),
        BackgroundTransparency = 1, Text = "RerollOrnament({machineId=ID, isAuto=false})",
        TextColor3 = muted, Font = Enum.Font.Gotham, TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6
    })

    local status = mk(page, "TextLabel", {
        Size = UDim2.new(1, -20, 0, 30), Position = UDim2.new(0, 10, 0, 48),
        BackgroundColor3 = Color3.fromRGB(16, 26, 46), Text = "Listo.",
        TextColor3 = cyan, Font = Enum.Font.Gotham, TextSize = 8,
        TextWrapped = true, ZIndex = 6
    })
    mk(status, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local machines = {
        { id = 400001, name = "Headdress" },
        { id = 400002, name = "Ornament machine" },
        { id = 400003, name = "Wealth Blessing" },
        { id = 400004, name = "Shadowhunter blessing" },
        { id = 400005, name = "Primordial Blessing" },
        { id = 400006, name = "Monarch Power" },
        { id = 400007, name = "Saiyan Blessings" },
    }
    local mIndex = 1
    local runAll = false

    -- Si una máquina no tiene con qué (keys/materiales), se desactiva sola
    -- y se reintenta a los 20 s.
    local machineState = {}
    for _, m in ipairs(machines) do
        machineState[m.id] = { disabled = false, disabledAt = 0, lastMsg = "" }
    end

    local allBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 26), Position = UDim2.new(0, 10, 0, 222),
        BackgroundColor3 = Color3.fromRGB(70, 60, 40), Text = "[7] TODAS LAS MAQUINAS: OFF",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(allBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    local machineBtn = mk(page, "TextButton", {
        Size = UDim2.new(0.48, -8, 0, 28), Position = UDim2.new(0, 10, 0, 86),
        BackgroundColor3 = Color3.fromRGB(70, 50, 90), Text = "[M] " .. machines[1].name .. " ▾",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(machineBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })
    local idBox = mk(page, "TextBox", {
        Size = UDim2.new(0.48, -8, 0, 28), Position = UDim2.new(0.52, 0, 0, 86),
        BackgroundColor3 = Color3.fromRGB(20, 30, 50), Text = tostring(machines[1].id),
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6
    })
    mk(idBox, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local toggleBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 30), Position = UDim2.new(0, 10, 0, 122),
        BackgroundColor3 = Color3.fromRGB(30, 80, 100), Text = "[A] AUTO ORNAMENTO: OFF",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 10, ZIndex = 6
    })
    mk(toggleBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local ornSpeedBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 26), Position = UDim2.new(0, 10, 0, 158),
        BackgroundColor3 = Color3.fromRGB(60, 50, 90), Text = "[=] Velocidad: Normal ▾",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(ornSpeedBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local autoFlagBtn = mk(page, "TextButton", {
        Size = UDim2.new(1, -20, 0, 26), Position = UDim2.new(0, 10, 0, 190),
        BackgroundColor3 = Color3.fromRGB(70, 60, 40), Text = "[S] isAuto: false ▾",
        TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 9, ZIndex = 6
    })
    mk(autoFlagBtn, "UICorner", { CornerRadius = UDim.new(0, 5) })

    local rs3 = game:GetService("ReplicatedStorage")
    local remotes3 = rs3:FindFirstChild("Remotes")
    local ornRemote = remotes3 and remotes3:FindFirstChild("RerollOrnament")
    local ornOn = false
    local ornCount = 0
    local ornIsAuto = false

    autoFlagBtn.MouseButton1Click:Connect(function()
        ornIsAuto = not ornIsAuto
        autoFlagBtn.Text = "[S] isAuto: " .. tostring(ornIsAuto) .. " ▾"
        status.Text = "isAuto = " .. tostring(ornIsAuto)
    end)
    local ornSpeeds = {
        { name = "Normal", delay = 1.0, burst = 1 },
        { name = "Rápida", delay = 0.4, burst = 2 },
        { name = "TURBO",  delay = 0.08, burst = 5 },
    }
    local ornSpeedIndex = 1

    ornSpeedBtn.MouseButton1Click:Connect(function()
        ornSpeedIndex = (ornSpeedIndex % #ornSpeeds) + 1
        ornSpeedBtn.Text = "[=] Velocidad: " .. ornSpeeds[ornSpeedIndex].name .. " ▾"
        status.Text = "Velocidad: " .. ornSpeeds[ornSpeedIndex].name
    end)

    machineBtn.MouseButton1Click:Connect(function()
        mIndex = (mIndex % #machines) + 1
        machineBtn.Text = "[M] " .. machines[mIndex].name .. " ▾"
        idBox.Text = tostring(machines[mIndex].id)
        status.Text = "Máquina: " .. machines[mIndex].name
    end)

    allBtn.MouseButton1Click:Connect(function()
        runAll = not runAll
        if runAll then
            allBtn.BackgroundColor3 = Color3.fromRGB(150, 120, 40)
            allBtn.Text = "[7] TODAS LAS MAQUINAS: ON"
            -- Reactivar todas al encender
            for _, m in ipairs(machines) do
                local st = machineState[m.id]
                if st then st.disabled = false end
            end
            status.Text = "Se usarán las 7 máquinas."
        else
            allBtn.BackgroundColor3 = Color3.fromRGB(70, 60, 40)
            allBtn.Text = "[7] TODAS LAS MAQUINAS: OFF"
            status.Text = "Solo la máquina seleccionada."
        end
    end)

    local RETRY_AFTER = 20

    local function looksLikeError(res)
        if type(res) ~= "string" then return false end
        local s = string.lower(res)
        return s:find("fail") or s:find("error") or s:find("cannot") or s:find("can't")
            or s:find("not enough") or s:find("insufficient") or res:find("不足")
    end

    -- Evita acumular llamadas si el servidor responde lento
    local ornPending = {}
    local function doOrnOne(id, label, showStatus)
        if ornPending[id] then return end
        ornPending[id] = true
        task.spawn(function()
            local ok, res = pcall(function()
                return ornRemote:InvokeServer({ machineId = id, isAuto = ornIsAuto })
            end)
            ornPending[id] = nil
            local st = machineState[id]
            local failed = (not ok) or looksLikeError(res)
            if failed and st then
                st.disabled = true
                st.disabledAt = tick()
                st.lastMsg = tostring(res)
            elseif st then
                st.disabled = false
            end
            if showStatus then
                if failed then
                    status.Text = label .. " FALLO: " .. tostring(res):sub(1, 70)
                elseif res == nil then
                    status.Text = label .. " enviado OK (sin respuesta = normal, ya consumió)"
                else
                    status.Text = label .. " (" .. id .. "): " .. tostring(res)
                end
            end
        end)
    end

    local function activeMachines()
        local list = {}
        for _, m in ipairs(machines) do
            local st = machineState[m.id]
            if st and st.disabled and (tick() - st.disabledAt) > RETRY_AFTER then
                st.disabled = false
            end
            if not st or not st.disabled then
                list[#list + 1] = m
            end
        end
        return list
    end

    local function doOrn()
        if not ornRemote then status.Text = "RerollOrnament no existe." return false end
        ornCount = ornCount + 1
        local n = ornCount
        if runAll then
            local list = activeMachines()
            if #list == 0 then
                status.Text = "Ninguna máquina disponible. Revisá keys/materiales."
                return false
            end
            for _, m in ipairs(list) do
                doOrnOne(m.id, m.name, false)
            end
            status.Text = "Reroll #" .. n .. " · " .. #list .. "/" .. #machines .. " máquinas activas"
        else
            local id = tonumber(idBox.Text) or machines[mIndex].id
            status.Text = "Rerollando #" .. n .. "..."
            doOrnOne(id, machines[mIndex].name, true)
        end
        return true
    end

    toggleBtn.MouseButton1Click:Connect(function()
        ornOn = not ornOn
        if ornOn then
            toggleBtn.BackgroundColor3 = Color3.fromRGB(50, 180, 50)
            toggleBtn.Text = "[A] AUTO ORNAMENTO: ON"
            status.Text = "Auto ornamento iniciado."
            task.spawn(function()
                while ornOn and page.Parent do
                    local mode = ornSpeeds[ornSpeedIndex]
                    -- Con las 7 máquinas ya va en paralelo: no multiplicar el burst
                    -- y poner un piso de espera para no saturar el servidor.
                    local burst = runAll and 1 or mode.burst
                    local delay = runAll and math.max(mode.delay, 0.35) or mode.delay
                    for _ = 1, burst do
                        task.spawn(function() doOrn() end)
                    end
                    task.wait(delay)
                end
            end)
        else
            toggleBtn.BackgroundColor3 = Color3.fromRGB(30, 80, 100)
            toggleBtn.Text = "[A] AUTO ORNAMENTO: OFF"
            status.Text = "Auto ornamento detenido. Total: " .. ornCount
        end
    end)

    local function showThis()
        for _, p in ipairs({ PageRaid, PageFarm, PageQuirk, PageSettings, PageInfo }) do p.Visible = false end
        for _, nm in ipairs({ "ENKY_PotionsPageFinal", "ENKY_TpPage", "ENKY_HaloPage", "ENKY_RerollPage" }) do
            local p = MainFrame:FindFirstChild(nm)
            if p then p.Visible = false end
        end
        page.Visible = true
        OPT.currentTab = 10
        if bar then bar.Position = UDim2.new(0, 6, 0, 13 + 9 * spacing) end
    end
    nav.MouseButton1Click:Connect(showThis)

    for _, b in ipairs({ TabRaidBtn, TabFarmBtn, TabQuirkBtn, TabSettingBtn, TabInfoBtn }) do
        b.MouseButton1Click:Connect(function() page.Visible = false end)
    end
    for _, nm in ipairs({ "ENKY_PotionsNavFinal", "ENKY_TpNav", "ENKY_HaloNav", "ENKY_RerollNav" }) do
        local b = TabBar:FindFirstChild(nm)
        if b then b.MouseButton1Click:Connect(function() page.Visible = false end) end
    end

    if OPT.MinimizeBtn then
        OPT.MinimizeBtn.MouseButton1Click:Connect(function()
            task.defer(function()
                if MainFrame.Size.Y.Offset <= 30 then
                    page.Visible = false
                elseif OPT.currentTab == 10 then
                    page.Visible = true
                end
            end)
        end)
    end
end)
if not okOrn then
    pcall(function()
        local lb = Instance.new("TextLabel", TabBar)
        lb.Size = UDim2.new(1, -12, 0, 40)
        lb.Position = UDim2.new(0, 6, 1, -44)
        lb.BackgroundColor3 = Color3.fromRGB(70, 10, 10)
        lb.TextColor3 = Color3.new(1, 1, 1)
        lb.Font = Enum.Font.Gotham
        lb.TextSize = 8
        lb.TextWrapped = true
        lb.Text = "ORN ERROR: " .. tostring(errOrn)
        lb.ZIndex = 20
    end)
end


-- ============================================================
-- ENKY · AUTO HÍBRIDO (independiente)
-- Combina el ataque del farmeo + el motor del Skill Bug sobre el
-- mismo NPC. Se prende y empieza a matar solo.
-- ============================================================
pcall(function()
    OPT.hybridFarm = OPT.hybridFarm or false
    OPT.hybridSpeedIndex = OPT.hybridSpeedIndex or 1

    local speeds = {
        { name = "Normal", delay = 0.40 },
        { name = "Rápido", delay = 0.20 },
        { name = "TURBO",  delay = 0.08 },
    }

    -- Igual que las otras secciones: separador + título y botones sueltos
    local sep = Instance.new("Frame", PageFarm)
    sep.Name = "ENKY_HybridSep"
    sep.Size = UDim2.new(1, -6, 0, 1)
    sep.Position = UDim2.new(0, 0, 0, 448)
    sep.BackgroundColor3 = Color3.fromRGB(60, 100, 140)
    sep.BorderSizePixel = 0

    local hdr = Instance.new("TextLabel", PageFarm)
    hdr.Name = "ENKY_HybridHeader"
    hdr.Size = UDim2.new(1, -6, 0, 16)
    hdr.Position = UDim2.new(0, 0, 0, 452)
    hdr.BackgroundTransparency = 1
    hdr.Text = "⚡ Híbrido (farmeo + Skill Bug)"
    hdr.TextColor3 = Color3.fromRGB(255, 205, 95)
    hdr.Font = Enum.Font.GothamBold
    hdr.TextSize = 10
    hdr.TextXAlignment = Enum.TextXAlignment.Left

    local btn = Instance.new("TextButton", PageFarm)
    btn.Name = "ENKY_HybridBtn"
    btn.Size = UDim2.new(1, -6, 0, 26)
    btn.Position = UDim2.new(0, 0, 0, 470)
    btn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    btn.Text = "[H] AUTO HÍBRIDO: OFF"
    btn.TextColor3 = Color3.fromRGB(180, 180, 180)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 10
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)

    local spd = Instance.new("TextButton", PageFarm)
    spd.Name = "ENKY_HybridSpeedBtn"
    spd.Size = UDim2.new(1, -6, 0, 24)
    spd.Position = UDim2.new(0, 0, 0, 498)
    spd.BackgroundColor3 = Color3.fromRGB(50, 55, 75)
    spd.Text = "[=] Vel. Híbrido: " .. speeds[OPT.hybridSpeedIndex].name .. " ▾"
    spd.TextColor3 = Color3.fromRGB(220, 225, 235)
    spd.Font = Enum.Font.GothamBold
    spd.TextSize = 9
    Instance.new("UICorner", spd).CornerRadius = UDim.new(0, 5)

    local hybridOn = false
    local clickCount = 0
    local lastHybridGuid = nil
    local hSkip = {} -- NPCs recién muertos: se evitan un rato para no quedarse en el mismo spawn

    OPT.hybridRange = OPT.hybridRange or 2000
    local hRanges = { 500, 1000, 2000, 4000 }
    local hRangeIdx = 3
    for i, v in ipairs(hRanges) do if OPT.hybridRange == v then hRangeIdx = i end end
    local rangeBtn = Instance.new("TextButton", PageFarm)
    rangeBtn.Name = "ENKY_HybridRangeBtn"
    rangeBtn.Size = UDim2.new(1, -6, 0, 24)
    rangeBtn.Position = UDim2.new(0, 0, 0, 524)
    rangeBtn.BackgroundColor3 = Color3.fromRGB(50, 55, 75)
    rangeBtn.Text = "[R] Rango: " .. hRanges[hRangeIdx] .. " ▾"
    rangeBtn.TextColor3 = Color3.fromRGB(220, 225, 235)
    rangeBtn.Font = Enum.Font.GothamBold
    rangeBtn.TextSize = 9
    rangeBtn.ZIndex = 2
    Instance.new("UICorner", rangeBtn).CornerRadius = UDim.new(0, 5)
    rangeBtn.MouseButton1Click:Connect(function()
        hRangeIdx = (hRangeIdx % #hRanges) + 1
        OPT.hybridRange = hRanges[hRangeIdx]
        rangeBtn.Text = "[R] Rango: " .. hRanges[hRangeIdx] .. " ▾"
    end)

    OPT.hybridMulti = OPT.hybridMulti or false
    local multiBtn = Instance.new("TextButton", PageFarm)
    multiBtn.Name = "ENKY_HybridMultiBtn"
    multiBtn.Size = UDim2.new(1, -6, 0, 24)
    multiBtn.Position = UDim2.new(0, 0, 0, 550)
    multiBtn.BackgroundColor3 = Color3.fromRGB(50, 55, 75)
    multiBtn.TextColor3 = Color3.fromRGB(220, 225, 235)
    multiBtn.Font = Enum.Font.GothamBold
    multiBtn.TextSize = 9
    multiBtn.ZIndex = 2
    Instance.new("UICorner", multiBtn).CornerRadius = UDim.new(0, 5)
    local function paintMulti()
        if OPT.hybridMulti then
            multiBtn.BackgroundColor3 = Color3.fromRGB(80, 60, 120)
            multiBtn.Text = "[M] Multi objetivo (3): SÍ"
        else
            multiBtn.BackgroundColor3 = Color3.fromRGB(50, 55, 75)
            multiBtn.Text = "[M] Multi objetivo (3): NO"
        end
    end
    multiBtn.MouseButton1Click:Connect(function()
        OPT.hybridMulti = not OPT.hybridMulti
        paintMulti()
    end)
    paintMulti()



    spd.MouseButton1Click:Connect(function()
        OPT.hybridSpeedIndex = (OPT.hybridSpeedIndex % #speeds) + 1
        spd.Text = "[=] Vel. Híbrido: " .. speeds[OPT.hybridSpeedIndex].name .. " ▾"
    end)

    local function hybridTick()
        local hrp = getRootPart()
        if not hrp then return end
        ensureManagers()

        local targets = {}
        pcall(function()
            -- Usar el rango propio del híbrido (500/1000/2000/4000)
            local savedRange = OPT.sb.range
            OPT.sb.range = OPT.hybridRange or savedRange
            local enemies = OPT.sb.getSortedEnemies(hrp.Position)
            OPT.sb.range = savedRange
            enemies = enemies or {}

            -- Si el objetivo anterior ya no está, murió: evitar su spawn un rato
            if lastHybridGuid then
                local stillThere = false
                for _, e in ipairs(enemies) do
                    if e.guid == lastHybridGuid then stillThere = true break end
                end
                if not stillThere then hSkip[lastHybridGuid] = tick() end
            end

            local maxTargets = OPT.hybridMulti and 3 or 1
            local fallback = {}
            for _, e in ipairs(enemies) do
                local hp = tonumber(e.hp)
                -- Detectar muerte directo en el modelo aunque hp siga > 0
                local dying = false
                local m = e.model
                if m then
                    if m:GetAttribute("Died") == true then dying = true end
                    local hum = m:FindFirstChildWhichIsA("Humanoid")
                    if hum and hum.Health <= 0 then dying = true end
                    if not dying and m:FindFirstChild("DeathM1", true) then dying = true end
                end
                -- Saltar los que ya murieron aunque el servidor no lo actualizó
                if not dying and ((not hp) or hp > 0) then
                    fallback[#fallback + 1] = e
                    local sk = hSkip[e.guid]
                    local skipped = sk and (tick() - sk) < 12
                    if not skipped and #targets < maxTargets then
                        targets[#targets + 1] = e
                    end
                end
            end
            -- Si todo está evitado, usar los más cercanos igual
            if #targets == 0 then
                for i = 1, math.min(maxTargets, #fallback) do targets[i] = fallback[i] end
            end
        end)
        local target = targets[1]
        if not target then return end

        local guid = target.guid
        local pos = target.pos

        -- Al cambiar de NPC: limpiar estado de heroes para que suelten al muerto
        if lastHybridGuid ~= guid then
            lastHybridGuid = guid
            pcall(function() OPT.sb.clearHeroFlags() end)
            pcall(function() OPT.sb._lastClickGuid = nil end)
        end

        clickCount = clickCount + 1

        -- 1) Ataque estilo Skill Bug (sombras + skills + ult)
        pcall(function()
            OPT.sb.stepTarget(target, true, guid, hrp, true)
        end)

        -- 2) Ataque estilo farmeo (paquete directo + botón de arma)
        pcall(function()
            if Remotes and Remotes.PlayerClickAttack then
                Remotes.PlayerClickAttack:FireServer({ attackEnemyGUID = guid, autoClickEnemyGUID = guid })
            end
        end)
        -- Señal de auto-click skill que usa el propio juego
        pcall(function()
            if Remotes and Remotes.PlayerClickAttackSkill then
                Remotes.PlayerClickAttackSkill:FireServer({ autoClickEnemyGUID = guid })
            end
        end)
        pcall(function()
            local mainPanel = UIManager and UIManager.panelDict and UIManager.panelDict[UIManager.UIPanelName.MainPanel]
            if mainPanel then
                if mainPanel.weaponSkillBtn and mainPanel.weaponSkillBtn.Visible then
                    mainPanel.isCanClickWeaponSkillBtn = true
                    if mainPanel.weaponSkillTimer then mainPanel.weaponSkillTimer = 0 end
                    mainPanel:OnWeaponSkillBtnClick()
                else
                    mainPanel.isCanClick = true
                    mainPanel:OnPlayerAttackBtnClick()
                end
            end
        end)

        -- 3) Desplegar pets en el objetivo
        pcall(function()
            if pos then deployHeroesToTarget(pos, guid) end
        end)

        -- 4) Multi objetivo: las pets van al principal, el jugador golpea a los demás
        if OPT.hybridMulti then
            for i = 2, #targets do
                local ex = targets[i]
                pcall(function()
                    if Remotes and Remotes.PlayerClickAttack then
                        Remotes.PlayerClickAttack:FireServer({ attackEnemyGUID = ex.guid, autoClickEnemyGUID = ex.guid })
                    end
                end)
            end
        end

        if FarmStatusLabel then
            local extra = (OPT.hybridMulti and #targets > 1) and (" x" .. #targets) or ""
            FarmStatusLabel.Text = string.format("Híbrido: %s (HP: %s)%s [#%d]", tostring(target.name), tostring(target.hp or "--"), extra, clickCount)
        end
    end

    btn.MouseButton1Click:Connect(function()
        hybridOn = not hybridOn
        OPT.hybridFarm = hybridOn
        if hybridOn then
            -- Apagar raid/farm/quirk/Skill Bug para no duplicar ataques
            pcall(function() OPT.sb.stopOtherLoops() end)
            if OPT.sb.isRunning and OPT.sb.stop then pcall(function() OPT.sb.stop() end) end
            btn.BackgroundColor3 = Color3.fromRGB(50, 120, 60)
            btn.Text = "[H] AUTO HÍBRIDO: ON"
            btn.TextColor3 = Color3.fromRGB(150, 255, 170)
            task.spawn(function()
                while hybridOn and ScreenGui and ScreenGui.Parent do
                    pcall(hybridTick)
                    task.wait(speeds[OPT.hybridSpeedIndex].delay)
                end
            end)
        else
            btn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
            btn.Text = "[H] AUTO HÍBRIDO: OFF"
            btn.TextColor3 = Color3.fromRGB(180, 180, 180)
            if FarmStatusLabel then FarmStatusLabel.Text = "Estado: Híbrido detenido" end
        end
    end)
end)


-- ============================================================
-- ENKY · restaurar la seccion correcta al des-minimizar
-- (el switchTab original solo conoce las 5 pestañas base)
-- ============================================================
pcall(function()
    if not OPT.MinimizeBtn then return end
    OPT.MinimizeBtn.MouseButton1Click:Connect(function()
        task.defer(function()
            if MainFrame.Size.Y.Offset <= 30 then return end
            local map = {
                [6]  = MainFrame:FindFirstChild("ENKY_PotionsPageFinal"),
                [8]  = MainFrame:FindFirstChild("ENKY_HaloPage"),
                [9]  = MainFrame:FindFirstChild("ENKY_RerollPage"),
                [10] = MainFrame:FindFirstChild("ENKY_OrnPage"),
                [11] = MainFrame:FindFirstChild("ENKY_TpPage"),
            }
            local pg2 = map[OPT.currentTab]
            if pg2 then pg2.Visible = true end
        end)
    end)
end)


-- ============================================================
-- ENKY · unificar el menú lateral (mismo diseño para todos)
-- ============================================================
pcall(function()
    local navs = {
        TabRaidBtn, TabFarmBtn, TabQuirkBtn, TabSettingBtn, TabInfoBtn,
        TabBar:FindFirstChild("ENKY_PotionsNavFinal"),
        TabBar:FindFirstChild("ENKY_TpNav"),
        TabBar:FindFirstChild("ENKY_HaloNav"),
        TabBar:FindFirstChild("ENKY_RerollNav"),
        TabBar:FindFirstChild("ENKY_OrnNav"),
    }
    local spacing, startY = 28, 18
    local bar = TabBar:FindFirstChild("ENKYActiveBar")

    local activeBg   = Color3.fromRGB(50, 55, 75)
    local inactiveBg = Color3.fromRGB(16, 24, 42)
    local activeTxt  = Color3.fromRGB(255, 255, 255)
    local inactiveTxt = Color3.fromRGB(150, 170, 195)

    local all = {}
    for k = 1, #navs do
        local b = navs[k]
        if b then
            all[#all + 1] = b
            local myPos = startY + (#all - 1) * spacing
            b.Size = UDim2.new(1, -12, 0, 26)
            b.Position = UDim2.new(0, 6, 0, myPos)
            b.Font = Enum.Font.GothamBold
            b.TextSize = 9
            b.TextXAlignment = Enum.TextXAlignment.Left
            b.ZIndex = 6
            if not b:FindFirstChildOfClass("UICorner") then
                Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
            end
            local s = b:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke", b)
            s.Color = Color3.fromRGB(40, 90, 140)
            s.Thickness = 1
            s.Transparency = 0.7
        end
    end

    local navSelected = 1
    local function select(i)
        if i < 1 or i > #all then return end
        for j, bb in ipairs(all) do
            bb.BackgroundColor3 = (j == i) and activeBg or inactiveBg
            bb.TextColor3 = (j == i) and activeTxt or inactiveTxt
            -- Mismo diseño exacto en las 10 (tamaño 10 como las originales)
            bb.Font = Enum.Font.GothamBold
            bb.TextSize = 10
            bb.TextXAlignment = Enum.TextXAlignment.Left
        end
        if bar then bar.Position = UDim2.new(0, 6, 0, startY + (i - 1) * spacing + 4) end
    end

    for i, b in ipairs(all) do
        b.MouseButton1Click:Connect(function()
            navSelected = i
            select(i)
        end)
    end
    select(1)

    -- Refuerzo periódico: si otro bloque repinta los botones, se corrige solo
    task.spawn(function()
        while TabBar and TabBar.Parent do
            task.wait(0.4)
            pcall(function()
                if MainFrame.Size.Y.Offset <= 30 then return end
                -- Seguir la sección abierta aunque se abra desde otro botón
                local map = { [6] = 6, [7] = 7, [8] = 8, [9] = 9, [10] = 10, [11] = 7 }
                local idx = map[OPT.currentTab]
                if idx then navSelected = idx end
                select(navSelected)
            end)
        end
    end)
end)


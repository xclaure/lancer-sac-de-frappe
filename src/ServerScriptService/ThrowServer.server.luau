local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local GloveModel = require(ReplicatedStorage:WaitForChild("GloveModel"))
local rng = Random.new()

-- Remotes ------------------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "ThrowRemotes"

local function newRemote(name)
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end

local gaugeStart = newRemote("GaugeStart")     -- serveur -> client : la jauge démarre
local gaugeCancel = newRemote("GaugeCancel")   -- serveur -> client : le joueur a quitté la planche
local gaugeStop = newRemote("GaugeStop")       -- client -> serveur : le joueur a cliqué
local gaugeResult = newRemote("GaugeResult")   -- serveur -> client : position finale du curseur
local punchFired = newRemote("PunchFired")     -- serveur -> tous : animation du coup
local itemResult = newRemote("ItemResult")     -- serveur -> joueur : objet obtenu
local throwResult = newRemote("ThrowResult")   -- serveur -> client : messages
local setPower = newRemote("SetPower")         -- client -> serveur : réglage de la puissance (%)
local buyGlove = newRemote("BuyGlove")         -- client -> serveur : acheter ou équiper un gant
local buyGear = newRemote("BuyGear")           -- client -> serveur : acheter ou équiper un sac de frappe / un haltère
local buyRobux = newRemote("BuyRobux")
local buyPass = newRemote("BuyPass")
local setSetting = newRemote("SetSetting")   -- client -> serveur : réglage (Music, Sfx, LowGfx)
local collectAll = newRemote("CollectAll")     -- client -> serveur : récolter tous les trophées (bouton devant la base)
local confirmLike = newRemote("ConfirmLike")   -- client -> serveur : le joueur indique avoir liké le jeu           -- client -> serveur : acheter un pass (2x Money, 2x Strength)
local holdItem = newRemote("HoldItem")
local sellItem = newRemote("SellItem")         -- client -> serveur : vendre un objet (1 ou tous les exemplaires libres)         -- client -> serveur : objet de l'inventaire pris en main ("" = mains vides)         -- client -> serveur : acheter un gant / sac / haltère en Robux
local trainTick = newRemote("TrainTick")       -- serveur -> client : une répétition d'entraînement
local toggleTraining = newRemote("ToggleTraining") -- client -> serveur : lancer / arrêter l'entraînement
local unlockVitrine = newRemote("UnlockVitrine")   -- client -> serveur : débloquer la prochaine vitrine
local buyEtage = newRemote("BuyEtage")             -- client -> serveur : acheter l'étage VIP de sa base
local placeItem = newRemote("PlaceItem")       -- client -> serveur : placer / retirer un objet
local placeBest = newRemote("PlaceBest")       -- client -> serveur : poser automatiquement les meilleurs trophées
local giftItem = newRemote("GiftItem")         -- client -> serveur : le CRÉATEUR du jeu offre un de ses trophées à un joueur
local slotCollected = newRemote("SlotCollected") -- serveur -> client : pièces récupérées
local sprintRemote = newRemote("Sprint")       -- client -> serveur : le joueur court / ne court plus
local claimDaily = newRemote("ClaimDaily")     -- client -> serveur : récompense de connexion quotidienne
local claimPlay = newRemote("ClaimPlayReward") -- client -> serveur : cadeau de temps de jeu (index 1..6)

remotes.Parent = ReplicatedStorage

-- Gants possédés (masque de bits) et gant équipé
local function ownsGlove(player, tier)
	return bit32.band(player:GetAttribute("GloveMask") or 1, bit32.lshift(1, tier - 1)) ~= 0
end

local function gloveTier(player)
	return math.clamp(player:GetAttribute("GloveTier") or 0, 0, #Config.Gloves) -- 0 = mains nues
end

-- Sacs de frappe (chance) et haltères (vitesse d'entraînement) : même principe que les gants
local GEAR = {
	bag = {mask = "BagMask", tier = "BagTier", list = Config.Bags},
	dumbbell = {mask = "DumbbellMask", tier = "DumbbellTier", list = Config.Dumbbells},
}
local function bagTier(player)
	return math.clamp(player:GetAttribute("BagTier") or 1, 1, #Config.Bags)
end
local function dumbbellTier(player)
	return math.clamp(player:GetAttribute("DumbbellTier") or 1, 1, #Config.Dumbbells)
end

-- Les objets gagnés rejoignent l'inventaire une fois la révélation terminée (pour garder le suspense)
local pendingGrants = {} -- [player] = {[itemId] = nombre}

local function flushGrant(player, itemId)
	local list = pendingGrants[player]
	if not list or (list[itemId] or 0) <= 0 then return end
	list[itemId] -= 1
	local inventory = player:FindFirstChild("Inventory")
	local value = inventory and inventory:FindFirstChild(itemId)
	if value then
		value.Value += 1
	end
end

local function flushAll(player)
	local list = pendingGrants[player]
	if not list then return end
	for itemId, count in pairs(list) do
		for _ = 1, count do
			flushGrant(player, itemId)
		end
	end
end

-- Vitrines de l'étage : l'emplacement n (9 à 14) n'est utilisable que s'il est débloqué
local function slotUnlocked(player, slotIndex)
	if slotIndex <= Config.RingSlots then return true end
	if not player:GetAttribute("Etage") then return false end
	return (slotIndex - Config.RingSlots) <= (player:GetAttribute("Vitrines") or 0)
end

-- L'étage d'une base n'existe dans le monde que si son propriétaire l'a acheté : on le copie depuis ServerStorage
local function etageContainers()
	local ringFolder = workspace:FindFirstChild(Config.RingName)
	local struct = workspace:FindFirstChild("EtageVitrines")
	if not struct then
		struct = Instance.new("Folder")
		struct.Name = "EtageVitrines"
		struct.Parent = workspace
	end
	return ringFolder, struct
end

local function clearEtage(e)
	local ringFolder, struct = etageContainers()
	for _, container in ipairs({ringFolder, struct}) do
		if container then
			for _, child in ipairs(container:GetChildren()) do
				if child:GetAttribute("EtageBase") == e then
					child:Destroy()
				end
			end
		end
	end
end

local function buildEtage(e)
	clearEtage(e)
	local templates = ServerStorage:FindFirstChild("EtageTemplates")
	local template = templates and templates:FindFirstChild("Etage" .. e)
	if not template then return end
	local ringFolder, struct = etageContainers()
	for _, part in ipairs(template:GetChildren()) do
		local c = part:Clone()
		c:SetAttribute("EtageBase", e)
		c.Parent = (part:GetAttribute("Dest") == "Ring" and ringFolder) or struct
	end
end

-- Entraînement (défini plus bas)
local trainState = {}
local stopTraining

-- (les noms de zones sont des plaques collées aux murs, construites dans l'éditeur)

-- Emplacements du ring des trophées ------------------------------------------------
-- Chaque emplacement : Item (id), Base (pièces stockées à l'instant Time), Time (heure serveur).
-- Stock actuel = Base + revenu * temps écoulé, plafonné à SlotCap secondes de revenu.
local function getStored(slot)
	local item = Config.ItemsById[slot.Item.Value]
	if not item then return 0 end
	local rate = Config.GetIncome(item)
	local elapsed = math.max(workspace:GetServerTimeNow() - slot.Time.Value, 0)
	return math.min(slot.Base.Value + rate * elapsed, rate * Config.SlotCap)
end

local function setSlot(slot, itemId, stored)
	slot.Item.Value = itemId
	slot.Base.Value = stored
	slot.Time.Value = workspace:GetServerTimeNow()
end

-- Données des joueurs ------------------------------------------------------
local store = DataStoreService:GetDataStore("BoxingGameV1")

-- Statistiques du joueur (attributs Stat_<clé>, sauvegardées dans "Stats") -----------------------------------------
local STAT_KEYS = {"Throws", "Perfect", "Lucky", "Earned", "BestRange", "BestZone", "Trophies", "Secrets", "Sold"}
local function addStat(player, key, n)
	player:SetAttribute("Stat_" .. key, (player:GetAttribute("Stat_" .. key) or 0) + n)
end
local function maxStat(player, key, v)
	if v > (player:GetAttribute("Stat_" .. key) or 0) then player:SetAttribute("Stat_" .. key, v) end
end

local function loadData(player, coins, strength, inventory, slots)
	local ok, data = pcall(function()
		return store:GetAsync("p_" .. player.UserId)
	end)
	if ok and type(data) == "table" then
		coins.Value = data.Coins or 0
		-- force continue ("Power") ; l'ancienne force en niveaux n'est pas reprise
		strength.Value = math.clamp(math.floor(tonumber(data.Power) or 0), Config.StartStrength, Config.MaxStrength)
		player:SetAttribute("GloveMask", math.max(math.floor(data.GloveMask or 0), 0))
		player:SetAttribute("GloveTier", math.clamp(math.floor(data.GloveTier or 0), 0, #Config.Gloves))
		player:SetAttribute("BagMask", math.max(math.floor(data.BagMask or 1), 1))
		player:SetAttribute("BagTier", math.clamp(math.floor(data.BagTier or 1), 1, #Config.Bags))
		player:SetAttribute("DumbbellMask", math.max(math.floor(data.DumbbellMask or 1), 1))
		player:SetAttribute("DumbbellTier", math.clamp(math.floor(data.DumbbellTier or 1), 1, #Config.Dumbbells))
		player:SetAttribute("PowerPct", math.clamp(math.floor(tonumber(data.PowerPct) or 100), 1, 100))
		player:SetAttribute("TrainXP", math.max(math.floor(data.TrainXP or 0), 0))
		player:SetAttribute("PlayTimeBase", math.max(math.floor(tonumber(data.PlayTime) or 0), 0))
		player:SetAttribute("LikedGame", data.Liked == true)
		player:SetAttribute("DailyLast", math.floor(tonumber(data.DailyLast) or -10))
		player:SetAttribute("DailyStreak", math.clamp(math.floor(tonumber(data.DailyStreak) or 0), 0, 1e6))
		if (tonumber(data.LuckBoostUntil) or 0) > os.time() then player:SetAttribute("LuckBoostUntil", data.LuckBoostUntil) end
		if (tonumber(data.MoneyBoostUntil) or 0) > os.time() then player:SetAttribute("MoneyBoostUntil", data.MoneyBoostUntil) end
		if type(data.Stats) == "table" then
			for _, k in ipairs(STAT_KEYS) do
				if type(data.Stats[k]) == "number" then player:SetAttribute("Stat_" .. k, data.Stats[k]) end
			end
		end
		if type(data.Settings) == "table" then
			for _, k in ipairs({"Music", "Sfx", "LowGfx"}) do
				if type(data.Settings[k]) == "boolean" then player:SetAttribute("Set_" .. k, data.Settings[k]) end
			end
		end
		local hasEtage = data.Etage == true
		player:SetAttribute("Etage", hasEtage)
		player:SetAttribute("Vitrines", hasEtage and math.clamp(math.floor(data.Vitrines or 1), 1, Config.VitrineCount) or 0)
		if data.TutorialDone then
			player:SetAttribute("FirstThrowDone", true)
			player:SetAttribute("TutorialStep", 0)
		else
			player:SetAttribute("TutorialStep", math.clamp(math.floor(tonumber(data.TutorialStep) or 1), 1, Config.TutorialSteps))
		end
		-- trophées déjà découverts (restent visibles dans la Collection même vendus)
		if type(data.Discovered) == "table" then
			local ids = {}
			for _, id in ipairs(data.Discovered) do
				if type(id) == "string" and Config.ItemsById[id] then table.insert(ids, id) end
			end
			player:SetAttribute("Discovered", "," .. table.concat(ids, ",") .. ",")
		end
		if type(data.Items) == "table" then
			for id, count in pairs(data.Items) do
				local value = inventory:FindFirstChild(id)
				if value and type(count) == "number" then
					value.Value = math.max(math.floor(count), 0)
				end
			end
		end
		if type(data.Slots) == "table" then
			local nowEpoch = os.time()
			for i = 1, Config.SlotCount do
				local saved = data.Slots[tostring(i)]
				local slot = slots:FindFirstChild("Slot" .. i)
				local item = type(saved) == "table" and Config.ItemsById[saved.Item]
				if slot and item then
					local rate = Config.GetIncome(item)
					-- revenu hors ligne réduit (Config.OfflineIncomeRate), toujours plafonné à SlotCap
					local stored = (saved.Stored or 0) + rate * Config.OfflineIncomeRate * math.max(nowEpoch - (saved.Saved or nowEpoch), 0)
					setSlot(slot, item.Id, math.min(stored, rate * Config.SlotCap))
				end
			end
		end
	elseif not ok then
		warn("Could not load data (DataStore):", data)
	end
end

local function saveData(player)
	local stats = player:FindFirstChild("leaderstats")
	local inventory = player:FindFirstChild("Inventory")
	if not stats or not inventory then return end
	flushAll(player)
	local items = {}
	for _, value in ipairs(inventory:GetChildren()) do
		if value.Value > 0 then
			items[value.Name] = value.Value
		end
	end
	local slotData = {}
	local slots = player:FindFirstChild("Slots")
	if slots then
		for i = 1, Config.SlotCount do
			local slot = slots:FindFirstChild("Slot" .. i)
			if slot and slot.Item.Value ~= "" then
				slotData[tostring(i)] = {Item = slot.Item.Value, Stored = getStored(slot), Saved = os.time()}
			end
		end
	end
	local ok, err = pcall(function()
		store:SetAsync("p_" .. player.UserId, {
			Coins = stats.Money.Value,
			Power = stats.Strength.Value,
			GloveMask = player:GetAttribute("GloveMask") or 1,
			GloveTier = player:GetAttribute("GloveTier") or 1,
			BagMask = player:GetAttribute("BagMask") or 1,
			BagTier = player:GetAttribute("BagTier") or 1,
			DumbbellMask = player:GetAttribute("DumbbellMask") or 1,
			DumbbellTier = player:GetAttribute("DumbbellTier") or 1,
			PowerPct = player:GetAttribute("PowerPct") or 100,
			TrainXP = player:GetAttribute("TrainXP") or 0,
			Liked = player:GetAttribute("LikedGame") == true,
			DailyLast = player:GetAttribute("DailyLast") or -10,
			DailyStreak = player:GetAttribute("DailyStreak") or 0,
			LuckBoostUntil = player:GetAttribute("LuckBoostUntil") or 0,
			MoneyBoostUntil = player:GetAttribute("MoneyBoostUntil") or 0,
			Settings = {
				Music = player:GetAttribute("Set_Music") ~= false,
				Sfx = player:GetAttribute("Set_Sfx") ~= false,
				LowGfx = player:GetAttribute("Set_LowGfx") == true,
			},
			PlayTime = (player:GetAttribute("PlayTimeBase") or 0) + math.max(os.time() - (player:GetAttribute("JoinedAt") or os.time()), 0),
			Vitrines = player:GetAttribute("Vitrines") or 0,
			Etage = player:GetAttribute("Etage") == true,
			TutorialDone = (player:GetAttribute("TutorialStep") or 0) == 0,
			TutorialStep = player:GetAttribute("TutorialStep") or 0,
			Items = items,
			Slots = slotData,
			Stats = (function()
				local t = {}
				for _, k in ipairs(STAT_KEYS) do t[k] = player:GetAttribute("Stat_" .. k) or 0 end
				return t
			end)(),
			Discovered = (function()
				local ids = {}
				for id in string.gmatch(player:GetAttribute("Discovered") or "", "[^,]+") do table.insert(ids, id) end
				return ids
			end)(),
		})
	end)
	if not ok then
		warn("Could not save data (DataStore):", err)
	end
end

-- Sessions de frappe (une par joueur sur la planche) -----------------------
local sessions = {}      -- [player] = {state, startTime, character, humanoid, glove, saved}
local nextAllowed = {}   -- [player] = os.clock() à partir duquel une jauge peut redémarrer

local function getCharacterParts(player)
	local character = player.Character
	if not character then return end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then return end
	return character, root, humanoid
end

local function findHand(character)
	return character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
end

-- L'animation du bras est jouée par chaque client (voir ThrowClient) d'après
-- l'attribut "ArmPhase" du personnage : windup / throw / cancel
local function setPhase(character, phase)
	character:SetAttribute("ArmPhaseTime", workspace:GetServerTimeNow())
	character:SetAttribute("ArmPhase", phase)
end

-- Gants de boxe portés pendant la jauge (dessin partagé avec le gant lancé : voir GloveModel)
local function findLeftHand(character)
	return character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")
end

local function destroyGloves(session)
	for _, key in ipairs({"glove", "gloveLeft"}) do
		if session[key] then
			session[key]:Destroy()
			session[key] = nil
		end
	end
end

-- Le joueur ne peut pas bouger pendant le coup (jauge + animation)
local function freeze(session)
	local humanoid = session.humanoid
	if not humanoid or session.saved then return end
	session.saved = {humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower}
	humanoid.WalkSpeed = 0
	humanoid.JumpHeight = 0
	humanoid.JumpPower = 0
end

local function unfreeze(session)
	local humanoid, saved = session.humanoid, session.saved
	session.saved = nil
	if humanoid and humanoid.Parent and saved then
		humanoid.WalkSpeed = saved[1]
		humanoid.JumpHeight = saved[2]
		humanoid.JumpPower = saved[3]
	end
end

-- Point de retour derrière la plaque : Part invisible du décor portant l'attribut PlateRespawn = true
local respawnPart
local function respawnCFrame(root)
	if not (respawnPart and respawnPart.Parent) then
		respawnPart = nil
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("BasePart") and d:GetAttribute(Config.Sequence.RespawnTag) == true then
				respawnPart = d
				break
			end
		end
	end
	if respawnPart then
		return respawnPart.CFrame + Vector3.new(0, 3, 0)
	end
	-- repli : ancienne ligne fixe derrière la planche noire
	return CFrame.new(root.Position.X, root.Position.Y + 0.5, Config.RespawnZ)
end

local function clearSession(player, resetArm, tellClient)
	local session = sessions[player]
	if not session then return end
	sessions[player] = nil
	if session.diedConn then
		session.diedConn:Disconnect()
		session.diedConn = nil
	end
	unfreeze(session)
	session.active = false
	destroyGloves(session)
	if session.aura then
		session.aura:Destroy()
		session.aura = nil
	end
	if session.character then
		session.character:SetAttribute("BagActive", false)
		session.character:SetAttribute("Lucky", false)
	end
	if resetArm and session.character then
		local char = session.character
		setPhase(char, "cancel")
		local stamp = char:GetAttribute("ArmPhaseTime")
		task.delay(0.35, function()
			if char.Parent and char:GetAttribute("ArmPhaseTime") == stamp then
				char:SetAttribute("ArmPhase", nil)
			end
		end)
	end
	if tellClient and player.Parent then
		gaugeCancel:FireClient(player)
	end
end

local function startSession(player)
	local character, _, humanoid = getCharacterParts(player)
	if not character then return end
	local session = {
		state = "gauge",
		startTime = workspace:GetServerTimeNow(),
		character = character,
		humanoid = humanoid,
		glove = GloveModel.Attach(findHand(character), 1, gloveTier(player)),
		gloveLeft = GloveModel.Attach(findLeftHand(character), -1, gloveTier(player)),
	}
	sessions[player] = session
	freeze(session)
	-- point de frappe : là où le joueur est arrivé sur la planche (face au couloir). Le sac y est posé et le
	-- joueur y revient en courant (vraie course d'élan, voir plus bas)
	local startRoot = character:FindFirstChild("HumanoidRootPart")
	if startRoot then
		session.strike = CFrame.new(startRoot.Position)
		character:SetAttribute("StrikeCF", session.strike)
	end
	-- frappe chanceuse : tirée dès l'arrivée sur la planche (aura dorée, chance x4 au moment du clic)
	local lucky = rng:NextNumber() < Config.LuckyStrikeChance
	session.lucky = lucky
	character:SetAttribute("Lucky", lucky)
	if lucky then
		local root = character:FindFirstChild("HumanoidRootPart")
		if root then
			local att = Instance.new("Attachment")
			att.Name = "LuckyAura"
			att.Parent = root
			local pe = Instance.new("ParticleEmitter")
			pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			pe.Color = ColorSequence.new(Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 140, 40))
			pe.LightEmission = 1
			pe.Lifetime = NumberRange.new(0.4, 0.8)
			pe.Speed = NumberRange.new(4, 9)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0)})
			pe.Rate = 70
			pe.Parent = att
			session.aura = att
		end
	end
	-- la jauge tourne dès l'entrée sur la plaque ; le joueur ne peut rien faire d'autre que cliquer
	session.gaugeAt = session.startTime
	character:SetAttribute("BagActive", true) -- le coussin apparaît devant lui
	gaugeStart:FireClient(player, session.startTime, session.gaugeAt, lucky)
	-- mort sur la plaque avant le clic : annulation propre (après le clic, la séquence se termine côté serveur)
	session.diedConn = humanoid.Died:Connect(function()
		if sessions[player] == session and session.state == "gauge" then
			clearSession(player, true, true)
			nextAllowed[player] = os.clock() + Config.Cooldown
		end
	end)
	-- pas de clic dans le délai : séquence annulée, contrôles rendus, joueur renvoyé derrière la plaque
	task.delay(Config.Sequence.GaugeTimeout, function()
		if sessions[player] ~= session or session.state ~= "gauge" then return end
		clearSession(player, true, true)
		nextAllowed[player] = os.clock() + Config.Cooldown
		local _, r = getCharacterParts(player)
		if r then
			r.CFrame = respawnCFrame(r)
			r.AssemblyLinearVelocity = Vector3.zero
		end
	end)
end

-- Approche : le client (propriétaire physique du perso) le place quelques studs en arrière et le fait marcher
-- jusqu'au point de frappe ; le serveur autorise la vitesse de marche le temps de l'approche, puis le refige
-- exactement au point de frappe (validation : il ne peut pas aller ailleurs)
local function startApproach(player, session)
	local humanoid, character = session.humanoid, session.character
	if not session.strike or not humanoid or not humanoid.Parent then return end
	session.running = true
	humanoid.WalkSpeed = Config.RunInSpeed
	task.delay(Config.RunTime, function()
		if sessions[player] ~= session then return end
		session.running = false
		if humanoid.Parent then humanoid.WalkSpeed = 0 end
		local r = character:FindFirstChild("HumanoidRootPart")
		if r and (Vector3.new(r.Position.X, 0, r.Position.Z) - Vector3.new(session.strike.Position.X, 0, session.strike.Position.Z)).Magnitude > 1.5 then
			r.CFrame = session.strike -- arrivée hors du point de frappe : recalé
			r.AssemblyLinearVelocity = Vector3.zero
		end
	end)
end

-- Butin -------------------------------------------------------------------------
local function grantItem(player, item, luck, zone, distance, lucky)
	if not player.Parent then return end
	itemResult:FireClient(player, item.Id, luck, zone.Name, distance, lucky == true)
	pendingGrants[player] = pendingGrants[player] or {}
	pendingGrants[player][item.Id] = (pendingGrants[player][item.Id] or 0) + 1
	task.delay(Config.GetRevealDelay(item.Rarity) + 1.65, function()
		flushGrant(player, item.Id)
	end)
end

-- Le joueur clique pour stopper la jauge ----------------------------------------
gaugeStop.OnServerEvent:Connect(function(player, clickTime, aimYaw)
	local session = sessions[player]
	if not session or session.state ~= "gauge" then return end
	if typeof(clickTime) ~= "number" or typeof(aimYaw) ~= "number" then return end
	if clickTime ~= clickTime or aimYaw ~= aimYaw then return end -- NaN

	local character, root = getCharacterParts(player)
	local stats = player:FindFirstChild("leaderstats")
	if not character or not stats then return end
	if not Config.IsOnPlank(root.Position) then return end

	-- Le serveur recalcule la position du curseur à partir de l'heure du clic
	local now = workspace:GetServerTimeNow()
	local gaugeAt = session.gaugeAt or session.startTime
	if now < gaugeAt - 0.05 then return end
	-- le client ne peut dater son clic que très peu dans le passé (latence) : pas de choix du meilleur instant
	clickTime = math.clamp(clickTime, math.max(now - Config.Sequence.ClickWindow, gaugeAt), now)
	local p = Config.GaugePosition(clickTime - gaugeAt)
	local power = Config.GetPowerZone(p, bagTier(player))

	aimYaw = math.clamp(aimYaw, -Config.MaxAimAngle, Config.MaxAimAngle)
	local powerPct = (player:GetAttribute("PowerPct") or 100) / 100
	local distance = Config.GetThrowDistance(stats.Strength.Value, power.Multiplier, powerPct)
	local luck = Config.GetLuck(distance) * Config.GetGlove(gloveTier(player)).Luck
	luck *= Config.LuckEventMult(os.time()) -- événement horaire : chance x2
	luck *= Config.PassMult(player, "Luck") -- pass Robux chance x2
	if (player:GetAttribute("LuckBoostUntil") or 0) > os.time() then
		luck *= Config.LuckBoostMult -- bonus personnel (récompense quotidienne jour 7 / 1 h de jeu)
	end

	-- frappe chanceuse : rare (un peu plus fréquente quand le curseur s'arrête dans PARFAIT), chance x4 et 360°
	local lucky = session.lucky == true -- tirée au début de la session (360° pendant l'approche)
	if lucky then
		luck *= Config.LuckyStrikeMult
	end
	local windup = Config.PunchWindup
	local endZ = math.max(Config.LaunchZ - math.cos(aimYaw) * distance, Config.EndZ)
	local endX = math.clamp(root.Position.X + math.sin(aimYaw) * distance, Config.CorridorMinX, Config.CorridorMaxX)
	local zone = Config.GetZone(endZ)
	local item = Config.RollItem(luck, rng, zone.Index) -- chaque zone a sa rareté
	-- statistiques
	addStat(player, "Throws", 1)
	if p >= Config.PerfectFrom then addStat(player, "Perfect", 1) end
	if lucky then addStat(player, "Lucky", 1) end
	maxStat(player, "BestRange", math.floor(distance))
	maxStat(player, "BestZone", zone.Index)
	local tutorialThrow = player:GetAttribute("TutorialStep") == 1
	if tutorialThrow then
		item = Config.ItemsById[Config.TutorialItem] or item -- tutoriel : le premier coup donne toujours ce trophée
	end
	local target = Vector3.new(endX, zone.FloorY, endZ)

	local flightTime = Config.GetFlightTime(distance)
	local total = windup + flightTime + Config.PunchHold + Config.PunchRetract

	-- Le clic fige le multiplicateur et lance la séquence complète (non interruptible) : approche, préparation,
	-- garde, combo, envol du sac, puis coup final à Config.GaugeDelay (= SequenceConfig.FinalStart)
	local seqDelay = Config.GaugeDelay
	session.state = "sequence"
	if session.diedConn then -- après le clic, une mort n'interrompt plus la séquence : le serveur la termine
		session.diedConn:Disconnect()
		session.diedConn = nil
	end
	player:SetAttribute("FirstThrowDone", true) -- fin de l'aide (flèches) pour ce joueur
	nextAllowed[player] = os.clock() + seqDelay + total + Config.Cooldown
	local seqStart = workspace:GetServerTimeNow()
	setPhase(character, "combo")
	startApproach(player, session)
	gaugeResult:FireClient(player, p, lucky, seqStart)

	task.delay(seqDelay, function()
	if sessions[player] ~= session then return end -- déconnecté : nettoyé par PlayerRemoving
	session.state = "throwing"
	-- le coussin part au coup final
	local launchTime = workspace:GetServerTimeNow() + windup
	character:SetAttribute("ArmHold", flightTime + 0.25)
	character:SetAttribute("Windup", windup)
	character:SetAttribute("Lucky", lucky)
	setPhase(character, "throw")

	punchFired:FireAllClients({
		userId = player.UserId,
		target = target,
		startTime = launchTime,
		flightTime = flightTime,
		itemId = item.Id,
		windup = windup,
		lucky = lucky,
		perfect = p >= Config.PerfectFrom, -- cut-in « ULTRA » sur un clic parfait
		strength = stats.Strength.Value, -- les effets du coup grossissent avec la force
	})

	task.delay(windup, function()
		if character.Parent then
			character:SetAttribute("BagActive", false) -- le coussin quitte le joueur
		end
	end)
	task.delay(windup + flightTime, function()
		grantItem(player, item, luck, zone, distance, lucky)
		addStat(player, "Trophies", 1)
		if item.Rarity == #Config.Rarities then addStat(player, "Secrets", 1) end
	end)
	if tutorialThrow then
		-- étape suivante quand le trophée est arrivé dans l'inventaire et que la caméra est revenue
		task.delay(windup + flightTime + Config.GetRevealDelay(item.Rarity) + 1.8, function()
			if player.Parent and player:GetAttribute("TutorialStep") == 1 then
				player:SetAttribute("TutorialStep", 2)
			end
		end)
	end
	-- quand la révélation est finie et que la caméra revient vers lui, le joueur est replacé
	-- derrière la planche noire : il devra remonter dessus pour frapper à nouveau
	local respawnDelay = windup + flightTime + Config.GetRevealDelay(item.Rarity) + 0.7
	task.delay(respawnDelay, function()
		local currentCharacter, currentRoot = getCharacterParts(player)
		if currentRoot and currentCharacter == character then
			currentRoot.CFrame = respawnCFrame(currentRoot)
			currentRoot.AssemblyLinearVelocity = Vector3.zero
		end
		session.active = false
		destroyGloves(session)
		if session.aura then
			session.aura:Destroy()
			session.aura = nil
		end
		if character.Parent then
			character:SetAttribute("ArmPhase", nil)
			character:SetAttribute("Lucky", false)
		end
		unfreeze(session)
	end)
	task.delay(total, function()
		if sessions[player] == session then
			sessions[player] = nil
		end
	end)
	end)
end)

local armed = {} -- vrai tant que le joueur n'est pas sur la planche : il doit en sortir pour retaper
-- Détection de l'arrivée sur la planche -----------------------------------------
task.spawn(function()
	while true do
		task.wait(0.1)
		for _, player in ipairs(Players:GetPlayers()) do
			local _, root = getCharacterParts(player)
			local onPlank = root ~= nil and Config.IsOnPlank(root.Position)
			local session = sessions[player]
			if onPlank then
				if armed[player] ~= false and not session and os.clock() >= (nextAllowed[player] or 0) then
					armed[player] = false
					startSession(player)
				end
			else
				-- on ne réarme qu'en dehors d'une séquence : pendant la course d'élan le joueur est légitimement
				-- derrière la planche, ça ne doit pas autoriser un nouveau coup (sinon relance auto pendant le vol)
				if not session then
					armed[player] = true
				end
				if session and session.state == "gauge" and not session.running then
					clearSession(player, true, true)
				end
			end
		end
	end
end)

-- Récolte : marcher sur la plaque dorée d'un emplacement ramasse les pièces stockées -----
local ring = workspace:FindFirstChild(Config.RingName)
task.spawn(function()
	while true do
		task.wait(0.25)
		if not ring then
			ring = workspace:FindFirstChild(Config.RingName)
		end
		if ring then
			for _, player in ipairs(Players:GetPlayers()) do
				local _, root = getCharacterParts(player)
				local slots = player:FindFirstChild("Slots")
				local stats = player:FindFirstChild("leaderstats")
				local enclosure = player:GetAttribute("Enclosure")
				if root and slots and stats and enclosure then
					-- tutoriel : pendant l'entraînement, dès que le trophée a assez de pièces, on passe à la récolte
					if player:GetAttribute("TutorialStep") == 3 then
						local tslot = slots:FindFirstChild("Slot" .. (player:GetAttribute("TutorialSlot") or 1))
						local stored = tslot and tslot.Item.Value ~= "" and getStored(tslot) or 0
						if stats.Money.Value + stored >= Config.Gloves[1].Price then
							player:SetAttribute("TutorialStep", 4)
						end
					elseif player:GetAttribute("TutorialStep") == 4 and stats.Money.Value >= Config.Gloves[1].Price then
						player:SetAttribute("TutorialStep", 5) -- déjà récolté : direction la boutique
					end
					for i = 1, Config.SlotCount do
						local pad = ring:FindFirstChild("Pad" .. enclosure .. "_" .. i)
						local slot = slots:FindFirstChild("Slot" .. i)
						if pad and slot and slot.Item.Value ~= "" and slotUnlocked(player, i) then
							local rel = pad.CFrame:PointToObjectSpace(root.Position)
							local half = pad.Size / 2
							if math.abs(rel.X) <= half.X + 0.5 and math.abs(rel.Z) <= half.Z + 0.5 and rel.Y > -1 and rel.Y < 8 then
								local amount = math.floor(getStored(slot) * Config.PassMult(player, "Money"))
								if amount >= 1 then
									stats.Money.Value += amount
									setSlot(slot, slot.Item.Value, 0)
									slotCollected:FireClient(player, i, amount)
									if player:GetAttribute("TutorialStep") == 4 and stats.Money.Value >= Config.Gloves[1].Price then
										player:SetAttribute("TutorialStep", 5)
									end
								end
							end
						end
					end
				end
			end
		end
	end
end)

-- Joueurs ------------------------------------------------------------------------
-- Un enclos par joueur : le premier libre est attribué à l'arrivée et rendu au départ
local enclosureOwner = {}

local function assignEnclosure(player)
	for i = 1, Config.EnclosureCount do
		local owner = enclosureOwner[i]
		if not owner or owner.Parent == nil then
			enclosureOwner[i] = player
			player:SetAttribute("Enclosure", i)
			return
		end
	end
end

Players.PlayerAdded:Connect(function(player)
	assignEnclosure(player)
	local inventory = Instance.new("Folder")
	inventory.Name = "Inventory"
	for _, item in ipairs(Config.Items) do
		local value = Instance.new("IntValue")
		value.Name = item.Id
		value.Value = 0
		value.Parent = inventory
	end

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"

	local coins = Instance.new("NumberValue")
	coins.Name = "Money" -- colonne de la liste des joueurs
	coins.Value = 0
	coins.Parent = stats

	local strength = Instance.new("IntValue")
	strength.Name = "Strength"
	strength.Value = Config.StartStrength -- la force est aussi la portée (range)
	strength.Parent = stats

	local slots = Instance.new("Folder")
	slots.Name = "Slots"
	for i = 1, Config.SlotCount do
		local slot = Instance.new("Folder")
		slot.Name = "Slot" .. i
		local item = Instance.new("StringValue")
		item.Name = "Item"
		item.Value = ""
		item.Parent = slot
		local base = Instance.new("NumberValue")
		base.Name = "Base"
		base.Value = 0
		base.Parent = slot
		local time = Instance.new("NumberValue")
		time.Name = "Time"
		time.Value = 0
		time.Parent = slot
		slot.Parent = slots
	end

	player:SetAttribute("GloveMask", 0) -- nouveau joueur : mains nues
	player:SetAttribute("GloveTier", 0)
	player:SetAttribute("TutorialStep", 1)
	player:SetAttribute("BagMask", 1)
	player:SetAttribute("BagTier", 1)
	player:SetAttribute("DumbbellMask", 1)
	player:SetAttribute("DumbbellTier", 1)
	player:SetAttribute("PowerPct", 100)
	player:SetAttribute("TrainXP", 0)
	player:SetAttribute("PlayTimeBase", 0)
	player:SetAttribute("JoinedAt", os.time())
	player:SetAttribute("DailyLast", -10)
	player:SetAttribute("DailyStreak", 0)
	player:SetAttribute("PlayClaimed", 0) -- cadeaux de temps de jeu réclamés pendant cette session
	player:SetAttribute("Vitrines", 0)
	player:SetAttribute("Etage", false)
	loadData(player, coins, strength, inventory, slots)
	for _, k in ipairs(STAT_KEYS) do
		if player:GetAttribute("Stat_" .. k) == nil then player:SetAttribute("Stat_" .. k, 0) end
	end
	-- argent total récolté : toute hausse de l'argent (revenus, ventes...) ; les achats ne le diminuent pas
	local lastMoney = coins.Value
	coins.Changed:Connect(function(v)
		if v > lastMoney then addStat(player, "Earned", math.floor(v - lastMoney)) end
		lastMoney = v
	end)
	-- Collection : un trophée obtenu une fois reste découvert pour toujours (attribut ",id1,id2,")
	if not player:GetAttribute("Discovered") then player:SetAttribute("Discovered", ",") end
	local function markDiscovered(id)
		local d = player:GetAttribute("Discovered") or ","
		if not string.find(d, "," .. id .. ",", 1, true) then
			player:SetAttribute("Discovered", d .. id .. ",")
		end
	end
	for _, value in ipairs(inventory:GetChildren()) do
		if value.Value > 0 then markDiscovered(value.Name) end
		value.Changed:Connect(function(v)
			if v > 0 then markDiscovered(value.Name) end
		end)
	end
	inventory.Parent = player
	slots.Parent = player
	stats.Parent = player
	-- étage déjà acheté lors d'une partie précédente : il réapparaît
	if player:GetAttribute("Etage") and player:GetAttribute("Enclosure") then
		buildEtage(player:GetAttribute("Enclosure"))
	end

	-- à chaque apparition, le joueur est placé devant son enclos (face à lui)
	local function placeInFront(character)
		local enclosure = player:GetAttribute("Enclosure")
		if not enclosure then return end
		local root = character:WaitForChild("HumanoidRootPart", 5)
		if not root then return end
		task.wait() -- laisse le moteur finir de placer le personnage
		local position = Vector3.new(Config.GetEnclosureX(enclosure), 95, Config.EnclosureSpawnZ)
		character:PivotTo(CFrame.lookAt(position, position + Vector3.new(0, 0, 1)))
	end
	player.CharacterAdded:Connect(placeInFront)
	if player.Character then
		task.spawn(placeInFront, player.Character)
	end

	player.CharacterRemoving:Connect(function()
		clearSession(player, false, true)
		if stopTraining then stopTraining(player) end
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	for i, owner in pairs(enclosureOwner) do
		if owner == player then
			enclosureOwner[i] = nil
			clearEtage(i) -- l'étage disparaît avec son propriétaire
		end
	end
	flushAll(player)
	saveData(player)
	if stopTraining then stopTraining(player) end
	clearSession(player, false, false)
	pendingGrants[player] = nil
	nextAllowed[player] = nil
	armed[player] = nil
end)

-- Récompenses : connexion quotidienne + cadeaux de temps de jeu --------------------------------------------------
local function playerIncome(player)
	local slots = player:FindFirstChild("Slots")
	if not slots then return 0 end
	local total = 0
	for i = 1, Config.SlotCount do
		local s = slots:FindFirstChild("Slot" .. i)
		local item = s and Config.ItemsById[s.Item.Value]
		if item then total += Config.GetIncome(item) end
	end
	return total * Config.PassMult(player, "Money")
end

local rewardBusy = {}
local function giveReward(player, r, label)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	local amount = Config.RewardMoney(r, playerIncome(player))
	local parts = {}
	if amount > 0 then
		stats.Money.Value += amount
		table.insert(parts, "+$" .. Config.Format(amount))
	end
	if r.MoneyBoost then
		local from = math.max(player:GetAttribute("MoneyBoostUntil") or 0, os.time())
		player:SetAttribute("MoneyBoostUntil", from + r.MoneyBoost)
		table.insert(parts, "MONEY x" .. Config.MoneyBoostMult .. " for " .. math.floor(r.MoneyBoost / 60) .. " min!")
	end
	if r.LuckBoost then
		local from = math.max(player:GetAttribute("LuckBoostUntil") or 0, os.time())
		player:SetAttribute("LuckBoostUntil", from + r.LuckBoost)
		table.insert(parts, "LUCK x" .. Config.LuckBoostMult .. " for " .. math.floor(r.LuckBoost / 60) .. " min!")
	end
	throwResult:FireClient(player, label .. ": " .. table.concat(parts, " and "), true)
end

claimDaily.OnServerEvent:Connect(function(player)
	if rewardBusy[player] then return end
	if (player:GetAttribute("TutorialStep") or 0) ~= 0 then
		throwResult:FireClient(player, "Finish the tutorial first.", false)
		return
	end
	local today = Config.DayNumber(os.time())
	local day, available, streak = Config.DailyState(player:GetAttribute("DailyLast") or -10, player:GetAttribute("DailyStreak") or 0, today)
	if not available then return end
	rewardBusy[player] = true
	player:SetAttribute("DailyLast", today)
	player:SetAttribute("DailyStreak", streak + 1)
	giveReward(player, Config.DailyRewards[day], "Day " .. day .. " reward")
	rewardBusy[player] = nil
end)

claimPlay.OnServerEvent:Connect(function(player, index)
	if rewardBusy[player] or type(index) ~= "number" then return end
	if (player:GetAttribute("TutorialStep") or 0) ~= 0 then
		throwResult:FireClient(player, "Finish the tutorial first.", false)
		return
	end
	local claimed = player:GetAttribute("PlayClaimed") or 0
	if index ~= claimed + 1 then return end -- dans l'ordre
	local r = Config.PlayRewards[index]
	if not r then return end
	local played = os.time() - (player:GetAttribute("JoinedAt") or os.time())
	if played < r.At - 2 then return end
	rewardBusy[player] = true
	player:SetAttribute("PlayClaimed", index)
	giveReward(player, r, "Play-time gift")
	rewardBusy[player] = nil
end)

Players.PlayerRemoving:Connect(function(player) rewardBusy[player] = nil end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		saveData(player)
	end
end)

-- Réglage de la puissance : pourcentage de la portée maximale -------------------------------
setPower.OnServerEvent:Connect(function(player, pct)
	if typeof(pct) ~= "number" or pct ~= pct then return end
	player:SetAttribute("PowerPct", math.clamp(math.floor(pct + 0.5), 1, 100))
end)

-- Boutique de gants : acheter (si pas encore possédé) puis équiper -------------------------------
buyGlove.OnServerEvent:Connect(function(player, tier)
	if typeof(tier) ~= "number" or tier % 1 ~= 0 or tier < 1 or tier > #Config.Gloves then return end
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	local glove = Config.Gloves[tier]
	local function tutorialDone()
		-- tutoriel : l'achat des gants rouges est la dernière étape
		local step = player:GetAttribute("TutorialStep") or 0
		if step ~= 0 then
			player:SetAttribute("TutorialStep", 0)
			player:SetAttribute("FirstThrowDone", true)
			task.delay(2.5, function()
				if player.Parent then
					throwResult:FireClient(player, "Tutorial complete! Keep training to punch farther.", true)
				end
			end)
		end
	end
	if ownsGlove(player, tier) then
		player:SetAttribute("GloveTier", tier)
		throwResult:FireClient(player, glove.Name .. " equipped!", true)
		return
	end
	if stats.Money.Value < glove.Price then
		throwResult:FireClient(player, string.format("You need $%s.", Config.Format(glove.Price)), false)
		return
	end
	stats.Money.Value -= glove.Price
	player:SetAttribute("GloveMask", bit32.bor(player:GetAttribute("GloveMask") or 0, bit32.lshift(1, tier - 1)))
	player:SetAttribute("GloveTier", tier)
	throwResult:FireClient(player, string.format("%s purchased! Luck ×%g", glove.Name, glove.Luck), true)
	tutorialDone()
end)

-- Boutiques des sacs de frappe et des haltères : acheter (si pas encore possédé) puis équiper ----------------
buyGear.OnServerEvent:Connect(function(player, category, tier)
	local gear = GEAR[category]
	if not gear or typeof(tier) ~= "number" or tier % 1 ~= 0 or tier < 1 or tier > #gear.list then return end
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	local data = gear.list[tier]
	local stat = category == "bag" and string.format("Multiplier up to ×%d", data.Mult) or ("+" .. Config.Format(data.StrengthPerSec) .. " strength / s")
	local mask = player:GetAttribute(gear.mask) or 1
	if bit32.band(mask, bit32.lshift(1, tier - 1)) ~= 0 then
		player:SetAttribute(gear.tier, tier)
		throwResult:FireClient(player, string.format("%s equipped! %s", data.Name, stat), true)
		return
	end
	if stats.Money.Value < data.Price then
		throwResult:FireClient(player, string.format("You need $%s.", Config.Format(data.Price)), false)
		return
	end
	stats.Money.Value -= data.Price
	player:SetAttribute(gear.mask, bit32.bor(mask, bit32.lshift(1, tier - 1)))
	player:SetAttribute(gear.tier, tier)
	throwResult:FireClient(player, string.format("%s purchased! %s", data.Name, stat), true)
end)

-- Achats en Robux (Developer Products) -------------------------------------------------------------
local MarketplaceService = game:GetService("MarketplaceService")
local ROBUX_CAT = {
	glove = {mask = "GloveMask", tier = "GloveTier", list = Config.Gloves},
	bag = GEAR.bag,
	dumbbell = GEAR.dumbbell,
}
-- productId -> {catégorie, palier}
local productInfo = {}
for category, ids in pairs(Config.DevProducts) do
	for tier, id in ipairs(ids) do
		if id and id ~= 0 then
			productInfo[id] = {category = category, tier = tier}
		end
	end
end

local function ownsTier(player, cat, tier)
	return bit32.band(player:GetAttribute(cat.mask) or 1, bit32.lshift(1, tier - 1)) ~= 0
end

-- donne et équipe le palier (idempotent : un reçu rejoué ne donne rien de plus)
local function grantTier(player, category, tier)
	local cat = ROBUX_CAT[category]
	player:SetAttribute(cat.mask, bit32.bor(player:GetAttribute(cat.mask) or 1, bit32.lshift(1, tier - 1)))
	player:SetAttribute(cat.tier, tier)
end

buyRobux.OnServerEvent:Connect(function(player, category, tier)
	local cat = ROBUX_CAT[category]
	if not cat or typeof(tier) ~= "number" or tier % 1 ~= 0 or tier < 2 or tier > #cat.list then return end
	if ownsTier(player, cat, tier) then
		throwResult:FireClient(player, "You already own " .. cat.list[tier].Name .. ".", false)
		return
	end
	local id = Config.DevProducts[category] and Config.DevProducts[category][tier]
	if not id or id == 0 then
		throwResult:FireClient(player, "Robux purchase is not available yet.", false)
		return
	end
	MarketplaceService:PromptProductPurchase(player, id)
end)

-- productId -> numéro de vitrine vendue en Robux
local vitrineProduct = {}
for index, v in pairs(Config.VitrineRobux) do
	if v.ProductId ~= 0 then vitrineProduct[v.ProductId] = index end
end

MarketplaceService.ProcessReceipt = function(receipt)
	local vIndex = vitrineProduct[receipt.ProductId]
	if vIndex then
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		if not player or not player:FindFirstChild("leaderstats") then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		-- idempotent : un reçu rejoué ne fait rien de plus
		if (player:GetAttribute("Vitrines") or 0) < vIndex then
			if not player:GetAttribute("Etage") then
				player:SetAttribute("Etage", true)
				local e = player:GetAttribute("Enclosure")
				if e then buildEtage(e) end
			end
			player:SetAttribute("Vitrines", vIndex)
		end
		if not pcall(saveData, player) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		throwResult:FireClient(player, string.format("Showcase %d unlocked with Robux!", vIndex), true)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local info = productInfo[receipt.ProductId]
	if not info then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player or not player:FindFirstChild("leaderstats") then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox le renverra à la prochaine connexion
	end
	grantTier(player, info.category, info.tier)
	local ok = pcall(saveData, player)
	if not ok then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	throwResult:FireClient(player, ROBUX_CAT[info.category].list[info.tier].Name .. " purchased with Robux!", true)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Passes (Game Passes) : 2x Money, 2x Strength ---------------------------------------------------------
local passById = {}
for _, gp in ipairs(Config.GamePasses) do
	if gp.Id ~= 0 then
		passById[gp.Id] = gp
	end
end
local function checkPasses(player)
	for _, gp in ipairs(Config.GamePasses) do
		if gp.Id ~= 0 then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, gp.Id)
			if ok and owns then
				player:SetAttribute("Pass_" .. gp.Key, true)
			end
		end
	end
end
Players.PlayerAdded:Connect(checkPasses)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(checkPasses, p)
end
buyPass.OnServerEvent:Connect(function(player, key)
	local gp = typeof(key) == "string" and Config.GamePassByKey[key]
	if not gp then return end
	if player:GetAttribute("Pass_" .. gp.Key) then
		throwResult:FireClient(player, "You already own " .. gp.Name .. "!", true)
		return
	end
	-- paliers dans l'ordre : il faut posséder le palier précédent
	for _, tier in ipairs(Config.PassTiers(gp.Group)) do
		if tier.Mult < gp.Mult and not player:GetAttribute("Pass_" .. tier.Key) then
			throwResult:FireClient(player, "Buy " .. tier.Name .. " first.", false)
			return
		end
	end
	if gp.Id == 0 then
		throwResult:FireClient(player, "Robux purchase is not available yet.", false)
		return
	end
	MarketplaceService:PromptGamePassPurchase(player, gp.Id)
end)
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	local gp = passById[passId]
	if gp and purchased then
		player:SetAttribute("Pass_" .. gp.Key, true)
		throwResult:FireClient(player, gp.Name .. " activated! Thank you!", true)
	end
end)

-- Entraînement : sur le tapis devant la base, les répétitions d'haltères font gagner de la force -------
stopTraining = function(player)
	local st = trainState[player]
	if not st then return end
	trainState[player] = nil
	player:SetAttribute("Training", nil)
	local character = st.character
	if character and character.Parent then
		for _, n in ipairs({"HalterDroit", "HalterGauche"}) do
			local m = character:FindFirstChild(n)
			if m then m:Destroy() end
		end
		if character:GetAttribute("ArmPhase") == "train" then
			setPhase(character, "cancel")
			local stamp = character:GetAttribute("ArmPhaseTime")
			task.delay(0.35, function()
				if character.Parent and character:GetAttribute("ArmPhaseTime") == stamp then
					character:SetAttribute("ArmPhase", nil)
				end
			end)
		end
	end
	local humanoid = st.humanoid
	if humanoid and humanoid.Parent and st.saved then
		humanoid.WalkSpeed = st.saved[1]
		humanoid.JumpHeight = st.saved[2]
		humanoid.JumpPower = st.saved[3]
	end
end

local function startTraining(player, e)
	if trainState[player] or sessions[player] then return end
	if player:GetAttribute("Enclosure") ~= e then return end
	local character, root, humanoid = getCharacterParts(player)
	local zones = workspace:FindFirstChild("ZonesEntrainement")
	local spot = zones and zones:FindFirstChild("TrainSpot" .. e)
	if not character or not spot then return end
	-- l'haltère acheté change l'apparence ET accélère l'entraînement (répétitions plus vives, plus de force par répétition)
	local tier = dumbbellTier(player)
	GloveModel.AttachDumbbell(findHand(character), "HalterDroit", tier)
	GloveModel.AttachDumbbell(findLeftHand(character), "HalterGauche", tier)
	local period = Config.GetRepInterval(tier)
	character:SetAttribute("RepPeriod", period)
	setPhase(character, "train")
	player:SetAttribute("Training", true)
	trainState[player] = {
		character = character, humanoid = humanoid,
		nextRep = os.clock() + period, spot = spot.Position,
		period = period, speed = Config.Dumbbells[tier].StrengthPerSec * period, acc = 0, -- force gagnée par répétition
	}
end

local function doRep(player, gain, st)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	-- la force est un entier : les fractions s'accumulent d'une répétition à l'autre
	st.acc = (st.acc or 0) + (gain or 1) * Config.StrengthPerRep * Config.PassMult(player, "Strength")
	local add = math.floor(st.acc)
	st.acc -= add
	if add < 1 then return end
	local before = stats.Strength.Value
	if before >= Config.MaxStrength then
		st.acc = 0
		if not st.maxNotified then
			st.maxNotified = true
			throwResult:FireClient(player, "MAX STRENGTH reached!", true)
		end
		return
	end
	local after = math.min(before + add, Config.MaxStrength)
	add = after - before
	stats.Strength.Value = after
	local bagMult = Config.Bags[bagTier(player)].Mult
	local zBefore, zAfter = Config.GetReachZone(before, bagMult), Config.GetReachZone(after, bagMult)
	if zAfter > zBefore then
		throwResult:FireClient(player, "You're strong enough to reach " .. Config.Zones[zAfter].Name .. "!", true)
	end
	trainTick:FireClient(player, after, add)
end

-- L'entraînement démarre instantanément quand le joueur entre sur son tapis et s'arrête quand il en sort.
local stillSince = {}
task.spawn(function()
	while true do
		task.wait()
		local zones = workspace:FindFirstChild("ZonesEntrainement")
		for _, player in ipairs(Players:GetPlayers()) do
			local character, root, humanoid = getCharacterParts(player)
			local e = player:GetAttribute("Enclosure")
			local spot = zones and e and zones:FindFirstChild("TrainSpot" .. e)
			local inside = false
			if character and spot and not sessions[player] then
				local rel = root.Position - spot.Position
				inside = math.abs(rel.X) <= 3.9 and math.abs(rel.Z) <= 3.1 and math.abs(rel.Y) <= 6
			end
			-- l'entraînement démarre à la seconde où le joueur met un pied sur le tapis
			if inside then
				if not trainState[player] then
					startTraining(player, e)
				end
			elseif trainState[player] then
				stopTraining(player)
			end
			local st = trainState[player]
			if st and os.clock() >= st.nextRep then
				st.nextRep = math.max(st.nextRep + st.period, os.clock() + st.period * 0.5)
				doRep(player, st.speed, st)
			end
		end
	end
end)

-- Revenu par seconde de chaque base, affiché sur sa bannière -----------------------------------------
task.spawn(function()
	while true do
		task.wait(0.5)
		local ringFolder = workspace:FindFirstChild(Config.RingName)
		if ringFolder then
			for e = 1, Config.EnclosureCount do
				local banner = ringFolder:FindFirstChild("Banniere" .. e)
				local label = banner and banner:FindFirstChild("Revenu", true)
				if label then
					local owner = enclosureOwner[e]
					local slots = owner and owner.Parent and owner:FindFirstChild("Slots")
					if slots then
						local income = 0
						for i = 1, Config.SlotCount do
							local slot = slots:FindFirstChild("Slot" .. i)
							local item = slot and Config.ItemsById[slot.Item.Value]
							if item then
								income += Config.GetIncome(item)
							end
						end
						label.Text = string.format("Income: +%s / s", Config.FormatRate(income * Config.MoneyMult(owner, os.time())))
					else
						label.Text = ""
					end
				end
			end
		end
	end
end)

-- Acheter l'étage VIP : il apparaît au-dessus de la base et sa première vitrine est débloquée ---------
buyEtage.OnServerEvent:Connect(function(player)
	if player:GetAttribute("Etage") then return end
	local e = player:GetAttribute("Enclosure")
	local stats = player:FindFirstChild("leaderstats")
	if not e or not stats then return end
	local cost = Config.VitrineCosts[1]
	if stats.Money.Value < cost then
		throwResult:FireClient(player, string.format("You need $%s for the VIP floor.", Config.Format(cost)), false)
		return
	end
	stats.Money.Value -= cost
	player:SetAttribute("Etage", true)
	player:SetAttribute("Vitrines", 1)
	buildEtage(e)
	throwResult:FireClient(player, "VIP floor unlocked! Climb the ladder.", true)
end)

-- Débloquer la prochaine vitrine de l'étage (dans l'ordre, à partir de 5 millions) ---------------
unlockVitrine.OnServerEvent:Connect(function(player)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	if not player:GetAttribute("Etage") then
		throwResult:FireClient(player, "Buy the VIP floor first (sign in front of your base).", false)
		return
	end
	local unlocked = player:GetAttribute("Vitrines") or 0
	local index = unlocked + 1
	if index > Config.VitrineCount then
		throwResult:FireClient(player, "All showcases are unlocked!", true)
		return
	end
	-- vitrine vendue en Robux : on ouvre la fenêtre d'achat Roblox (débloquée dans ProcessReceipt)
	local rbx = Config.VitrineRobux[index]
	if rbx then
		if rbx.ProductId == 0 then
			throwResult:FireClient(player, "Robux purchase is not available yet.", false)
			return
		end
		game:GetService("MarketplaceService"):PromptProductPurchase(player, rbx.ProductId)
		return
	end
	local cost = Config.VitrineCosts[index]
	if stats.Money.Value < cost then
		throwResult:FireClient(player, string.format("You need $%s for showcase %d.", Config.Format(cost), index), false)
		return
	end
	stats.Money.Value -= cost
	player:SetAttribute("Vitrines", index)
	throwResult:FireClient(player, string.format("Showcase %d unlocked!", index), true)
end)

-- Placer / retirer un objet sur un emplacement -------------------------------------------
placeItem.OnServerEvent:Connect(function(player, slotIndex, itemId)
	if typeof(slotIndex) ~= "number" or slotIndex % 1 ~= 0 or slotIndex < 1 or slotIndex > Config.SlotCount then return end
	if typeof(itemId) ~= "string" then return end
	if not slotUnlocked(player, slotIndex) then return end
	local stats = player:FindFirstChild("leaderstats")
	local inventory = player:FindFirstChild("Inventory")
	local slots = player:FindFirstChild("Slots")
	if not stats or not inventory or not slots then return end

	local _, root = getCharacterParts(player)
	local ringFolder = workspace:FindFirstChild(Config.RingName)
	local enclosure = player:GetAttribute("Enclosure")
	local pedestal = enclosure and ringFolder and ringFolder:FindFirstChild("Pedestal" .. enclosure .. "_" .. slotIndex)
	if not root or not pedestal or (pedestal.Position - root.Position).Magnitude > 40 then return end

	local slot = slots["Slot" .. slotIndex]
	if itemId ~= "" then
		if not Config.ItemsById[itemId] then return end
		local owned = inventory[itemId].Value
		local used = 0
		for i = 1, Config.SlotCount do
			if i ~= slotIndex and slots["Slot" .. i].Item.Value == itemId then
				used += 1
			end
		end
		if owned - used < 1 then return end
	end

	-- les pièces déjà stockées dans l'emplacement sont récupérées avant le changement
	local stored = math.floor(getStored(slot) * Config.PassMult(player, "Money"))
	if stored >= 1 then
		stats.Money.Value += stored
		slotCollected:FireClient(player, slotIndex, stored)
	end
	if itemId ~= "" and player:GetAttribute("TutorialStep") == 2 then
		-- tutoriel : le premier trophée posé contient déjà de quoi acheter les gants rouges
		setSlot(slot, itemId, 0) -- le trophée se remplit normalement ; le joueur s'entraîne en attendant
		player:SetAttribute("TutorialSlot", slotIndex)
		player:SetAttribute("TutorialStep", 3)
		return
	end
	setSlot(slot, itemId, 0)
end)

-- Bouton « Place best » de l'inventaire : les trophées qui rapportent le plus vont sur les emplacements débloqués -----
placeBest.OnServerEvent:Connect(function(player)
	local stats = player:FindFirstChild("leaderstats")
	local inventory = player:FindFirstChild("Inventory")
	local slots = player:FindFirstChild("Slots")
	if not stats or not inventory or not slots then return end
	if (player:GetAttribute("TutorialStep") or 0) ~= 0 then
		throwResult:FireClient(player, "Finish the tutorial first.", false)
		return
	end
	local open = {}
	for i = 1, Config.SlotCount do
		if slotUnlocked(player, i) then table.insert(open, i) end
	end
	-- tous les exemplaires possédés, du plus rentable au moins rentable
	local copies = {}
	for _, value in ipairs(inventory:GetChildren()) do
		local item = Config.ItemsById[value.Name]
		if item then
			for _ = 1, math.min(value.Value, #open) do table.insert(copies, item) end
		end
	end
	table.sort(copies, function(a, b)
		local ia, ib = Config.GetIncome(a), Config.GetIncome(b)
		if ia ~= ib then return ia > ib end
		return a.Id < b.Id
	end)
	local want = {} -- [itemId] = nombre d'exemplaires à exposer
	for k = 1, math.min(#open, #copies) do
		local id = copies[k].Id
		want[id] = (want[id] or 0) + 1
	end
	-- on garde ce qui est déjà bien placé, on remplace le reste
	local toChange = {}
	for _, i in ipairs(open) do
		local id = slots["Slot" .. i].Item.Value
		if id ~= "" and (want[id] or 0) > 0 then
			want[id] -= 1
		else
			table.insert(toChange, i)
		end
	end
	local queue = {}
	for k = 1, math.min(#open, #copies) do
		local id = copies[k].Id
		if (want[id] or 0) > 0 then
			want[id] -= 1
			table.insert(queue, id)
		end
	end
	local changed = 0
	for n, i in ipairs(toChange) do
		local id = queue[n]
		if not id then break end
		local slot = slots["Slot" .. i]
		-- l'argent stocké dans l'emplacement est récupéré avant l'échange
		local stored = math.floor(getStored(slot) * Config.PassMult(player, "Money"))
		if stored >= 1 then
			stats.Money.Value += stored
			slotCollected:FireClient(player, i, stored)
		end
		setSlot(slot, id, 0)
		changed += 1
	end
	if changed > 0 then
		throwResult:FireClient(player, string.format("Placed your best trophies (%d changed)!", changed), true)
	elseif #copies == 0 then
		throwResult:FireClient(player, "You have no trophies yet.", false)
	else
		throwResult:FireClient(player, "Your best trophies are already placed!", true)
	end
end)

-- Cadeaux : SEUL le créateur du jeu peut offrir ses propres trophées (rien d'autre) à un joueur du serveur ------------
local function isCreator(player)
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	local ok, rank = pcall(player.GetRankInGroup, player, game.CreatorId)
	return ok and rank == 255
end
local function flagCreator(player)
	if isCreator(player) then player:SetAttribute("IsCreator", true) end
end
Players.PlayerAdded:Connect(flagCreator)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(flagCreator, p) end

local lastGift = {}
local MessagingService = game:GetService("MessagingService")
local giftStore = DataStoreService:GetDataStore("CreatorGiftsV1")

-- donne au joueur les cadeaux qui l'attendent (envoyés pendant qu'il était hors ligne ou dans un autre serveur)
local claiming = {}
local function claimGifts(target)
	if claiming[target] then return end
	claiming[target] = true
	local got
	local ok = pcall(function()
		giftStore:UpdateAsync("g_" .. target.UserId, function(old)
			got = old
			if type(old) ~= "table" or #old == 0 then return nil end -- rien à prendre : on n'écrit pas
			return {}
		end)
	end)
	claiming[target] = nil
	if not ok or type(got) ~= "table" then return end
	local inv = target:FindFirstChild("Inventory")
	if not inv then return end
	for _, g in ipairs(got) do
		local item = type(g) == "table" and Config.ItemsById[g.id]
		local n = item and math.clamp(math.floor(tonumber(g.n) or 1), 1, 1000)
		if item and inv:FindFirstChild(item.Id) then
			inv[item.Id].Value += n
			throwResult:FireClient(target, string.format("GIFT! The creator gave you %s%s!", n > 1 and (n .. " x ") or "", item.Name), true)
		end
	end
	if #got > 0 then task.spawn(function() pcall(saveData, target) end) end
end
-- à l'arrivée d'un joueur (une fois son inventaire créé)
Players.PlayerAdded:Connect(function(p)
	if p:WaitForChild("Inventory", 30) then task.wait(2) claimGifts(p) end
end)
-- livraison instantanée si le joueur est dans un autre serveur
pcall(function()
	MessagingService:SubscribeAsync("CreatorGift", function(msg)
		local p = Players:GetPlayerByUserId(tonumber(msg.Data) or 0)
		if p then claimGifts(p) end
	end)
end)

-- target : UserId (joueur du serveur) ou pseudo (n'importe quel joueur Roblox, même hors ligne / autre serveur)
giftItem.OnServerEvent:Connect(function(player, target, itemId, amount)
	if not isCreator(player) then return end -- vérifié côté serveur : personne d'autre ne peut offrir
	if typeof(itemId) ~= "string" then return end
	amount = (typeof(amount) == "number" and amount % 1 == 0) and math.clamp(amount, 1, 1000) or 1
	if lastGift[player] and os.clock() - lastGift[player] < 1 then return end
	lastGift[player] = os.clock()
	local item = Config.ItemsById[itemId]
	if not item then return end
	local userId, name
	if typeof(target) == "number" then
		userId = target
	elseif typeof(target) == "string" then
		local clean = target:gsub("^%s*@?", ""):gsub("%s+$", "")
		if clean == "" or #clean > 20 then return end
		local ok, id = pcall(Players.GetUserIdFromNameAsync, Players, clean)
		if not ok or not id then
			throwResult:FireClient(player, "Player \"" .. clean .. "\" not found.", false)
			return
		end
		userId, name = id, clean
	else
		return
	end
	if userId == player.UserId then return end
	local myInv, mySlots = player:FindFirstChild("Inventory"), player:FindFirstChild("Slots")
	if not myInv or not mySlots then return end
	-- seuls les exemplaires libres (pas posés sur un socle) peuvent être offerts
	local placed = 0
	for i = 1, Config.SlotCount do
		local slot = mySlots:FindFirstChild("Slot" .. i)
		if slot and slot.Item.Value == itemId then placed += 1 end
	end
	local free = myInv[itemId].Value - placed
	if free < amount then
		throwResult:FireClient(player, "Not enough free copies (take it off its pedestal first).", false)
		return
	end
	local here = Players:GetPlayerByUserId(userId)
	local label = string.format("%s%s", amount > 1 and (amount .. " x ") or "", item.Name)
	if here and here:FindFirstChild("Inventory") then
		-- dans ce serveur : tout de suite
		myInv[itemId].Value -= amount
		here.Inventory[itemId].Value += amount
		throwResult:FireClient(here, "GIFT! The creator gave you " .. label .. "!", true)
		throwResult:FireClient(player, "Gift sent: " .. label .. " to " .. here.DisplayName .. "!", true)
		task.spawn(function() pcall(saveData, here) end)
	else
		-- ailleurs ou hors ligne : mis de côté dans le DataStore, donné dès qu'il est en jeu
		local ok = pcall(function()
			giftStore:UpdateAsync("g_" .. userId, function(old)
				old = type(old) == "table" and old or {}
				if #old >= 200 then return nil end
				table.insert(old, {id = itemId, n = amount})
				return old
			end)
		end)
		if not ok then
			throwResult:FireClient(player, "Gift failed (DataStore unavailable). Try again later.", false)
			return
		end
		myInv[itemId].Value -= amount
		pcall(function() MessagingService:PublishAsync("CreatorGift", tostring(userId)) end)
		throwResult:FireClient(player, "Gift sent: " .. label .. " to @" .. (name or tostring(userId)) .. " (delivered when they play)!", true)
	end
	if player:GetAttribute("HeldItem") == itemId and free - amount < 1 then player:SetAttribute("HeldItem", "") end
	task.spawn(function() pcall(saveData, player) end)
end)
Players.PlayerRemoving:Connect(function(p) lastGift[p] = nil end)

-- Boutique de revente : prix selon la rareté ; seuls les exemplaires qui ne sont pas posés sur un socle se vendent --
sellItem.OnServerEvent:Connect(function(player, itemId, amount)
	if typeof(itemId) ~= "string" then return end
	-- « Sell everything » : tous les exemplaires libres (pas posés sur un socle) de tous les objets
	if itemId == "*" then
		local inventory = player:FindFirstChild("Inventory")
		local slots = player:FindFirstChild("Slots")
		local stats = player:FindFirstChild("leaderstats")
		if not inventory or not slots or not stats then return end
		if (player:GetAttribute("TutorialStep") or 0) ~= 0 then
			throwResult:FireClient(player, "Finish the tutorial before selling items.", false)
			return
		end
		local placedBy = {}
		for i = 1, Config.SlotCount do
			local slot = slots:FindFirstChild("Slot" .. i)
			local id = slot and slot.Item.Value or ""
			if id ~= "" then placedBy[id] = (placedBy[id] or 0) + 1 end
		end
		local count, gain = 0, 0
		for _, value in ipairs(inventory:GetChildren()) do
			local item = Config.ItemsById[value.Name]
			local free = item and (value.Value - (placedBy[value.Name] or 0)) or 0
			if free > 0 then
				value.Value -= free
				count += free
				gain += Config.GetSellPrice(item) * free
			end
		end
		if count == 0 then
			throwResult:FireClient(player, "Nothing to sell: items on pedestals are kept.", false)
			return
		end
		stats.Money.Value += gain
		addStat(player, "Sold", count)
		local held = player:GetAttribute("HeldItem")
		if held and held ~= "" and not placedBy[held] then
			player:SetAttribute("HeldItem", "")
		end
		throwResult:FireClient(player, string.format("Sold %d items for $%s!", count, Config.Format(gain)), true)
		return
	end
	local item = Config.ItemsById[itemId]
	local inventory = player:FindFirstChild("Inventory")
	local slots = player:FindFirstChild("Slots")
	local stats = player:FindFirstChild("leaderstats")
	local value = inventory and inventory:FindFirstChild(itemId)
	if not item or not value or not slots or not stats then return end
	if (player:GetAttribute("TutorialStep") or 0) ~= 0 then
		throwResult:FireClient(player, "Finish the tutorial before selling items.", false)
		return
	end
	local placed = 0
	for i = 1, Config.SlotCount do
		local slot = slots:FindFirstChild("Slot" .. i)
		if slot and slot.Item.Value == itemId then placed += 1 end
	end
	local free = value.Value - placed
	local n = (amount == "all") and free or math.min(1, free)
	if n < 1 then
		throwResult:FireClient(player, "Take it back from its pedestal before selling it.", false)
		return
	end
	value.Value -= n
	local gain = Config.GetSellPrice(item) * n
	stats.Money.Value += gain
	addStat(player, "Sold", n)
	if player:GetAttribute("HeldItem") == itemId and value.Value - placed < 1 then
		player:SetAttribute("HeldItem", "")
	end
	throwResult:FireClient(player, string.format("Sold %s%s for $%s!", n > 1 and (n .. " x ") or "", item.Name, Config.Format(gain)), true)
end)

-- Objet tenu en main : visible par tous (chaque client l'affiche d'après l'attribut HeldItem du joueur) -------
holdItem.OnServerEvent:Connect(function(player, itemId)
	if typeof(itemId) ~= "string" then return end
	if itemId ~= "" then
		local inventory = player:FindFirstChild("Inventory")
		local value = inventory and inventory:FindFirstChild(itemId)
		if not Config.ItemsById[itemId] or not value or value.Value < 1 then
			itemId = ""
		end
	end
	player:SetAttribute("HeldItem", itemId)
end)

-- Stations d'entraînement : le tapis devant chaque base prend les couleurs de l'haltère équipé par son
-- propriétaire, et un râtelier expose cet haltère (base libre : haltère de base).
-- Les stations sont rangées dans ReplicatedStorage (invisibles) : seul le propriétaire de la base en affiche
-- une copie chez lui (voir ThrowClient), les autres joueurs ne la voient pas -----------------------------------
local stationFolder = ReplicatedStorage:FindFirstChild("StationsEntrainement")
if not stationFolder then
	stationFolder = Instance.new("Folder")
	stationFolder.Name = "StationsEntrainement"
	stationFolder.Parent = ReplicatedStorage
end
local stationTier = {}
local function buildStation(e, tier)
	tier = math.clamp(tier or 1, 1, #Config.Dumbbells)
	if stationTier[e] == tier and stationFolder:FindFirstChild("Station" .. e) then return end
	stationTier[e] = tier
	local old = stationFolder:FindFirstChild("Station" .. e)
	if old then old:Destroy() end
	local zones = workspace:FindFirstChild("ZonesEntrainement")
	local spot = zones and zones:FindFirstChild("TrainSpot" .. e)
	if not spot then return end
	local data = Config.Dumbbells[tier]
	local main, accent = data.Main, data.Accent
	local neon = data.Neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
	local model = Instance.new("Model")
	model.Name = "Station" .. e
	local floorY = 91.97
	local cx, cz = spot.Position.X, spot.Position.Z
	local function part(name, size, cf, color, material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	-- tapis : fond sombre, damier aux couleurs de l'haltère, bordure lumineuse
	local W, D = 8.2, 6.6
	part("TapisBase", Vector3.new(W, 0.1, D), CFrame.new(cx, floorY + 0.05, cz), Color3.fromRGB(22, 22, 30))
	for gx = 0, 3 do
		for gz = 0, 2 do
			if (gx + gz) % 2 == 0 then
				part("Case", Vector3.new(W / 4 - 0.1, 0.06, (D - 0.6) / 3 - 0.1),
					CFrame.new(cx - W / 2 + (gx + 0.5) * W / 4, floorY + 0.13, cz - (D - 0.6) / 2 + (gz + 0.5) * (D - 0.6) / 3),
					main:Lerp(Color3.new(0, 0, 0), 0.35))
			end
		end
	end
	for _, sz in ipairs({-1, 1}) do
		part("Bord", Vector3.new(W + 0.3, 0.16, 0.3), CFrame.new(cx, floorY + 0.12, cz + sz * D / 2), accent, Enum.Material.Neon)
	end
	for _, sx in ipairs({-1, 1}) do
		part("Bord", Vector3.new(0.3, 0.16, D), CFrame.new(cx + sx * W / 2, floorY + 0.12, cz), accent, Enum.Material.Neon)
	end
	-- râtelier à côté du tapis (côté extérieur de la base) avec l'haltère équipé
	local rx = cx + W / 2 + 1.4
	for _, sz in ipairs({-1.7, 1.7}) do
		part("Montant", Vector3.new(0.4, 4.6, 0.4), CFrame.new(rx, floorY + 2.3, cz + sz), Color3.fromRGB(40, 40, 48))
		part("Pied", Vector3.new(1.6, 0.3, 0.6), CFrame.new(rx, floorY + 0.15, cz + sz), Color3.fromRGB(40, 40, 48))
	end
	for k, y in ipairs({1.4, 3.0}) do
		part("Support", Vector3.new(1.3, 0.2, 3.8), CFrame.new(rx, floorY + y, cz), main, neon)
		part("Liseré", Vector3.new(1.32, 0.06, 3.82), CFrame.new(rx, floorY + y + 0.13, cz), accent, Enum.Material.Neon)
		local db = GloveModel.BuildDumbbell(model, tier)
		db:ScaleTo(0.7)
		for _, d in ipairs(db:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		local _, size = db:GetBoundingBox()
		db:PivotTo(CFrame.new(rx, floorY + y + 0.1 + size.Y / 2, cz) * CFrame.Angles(0, math.pi / 2, 0))
	end
	-- enseigne au-dessus du râtelier
	local sign = part("Enseigne", Vector3.new(0.3, 1.3, 4.2), CFrame.new(rx, floorY + 5.3, cz), Color3.fromRGB(18, 18, 26))
	part("EnseigneLiseré", Vector3.new(0.34, 1.42, 4.34), CFrame.new(rx + 0.02, floorY + 5.3, cz), accent, Enum.Material.Neon).Transparency = 0.2
	sign.Size = Vector3.new(0.4, 1.3, 4.2)
	for _, face in ipairs({Enum.NormalId.Left, Enum.NormalId.Right}) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = Vector2.new(420, 130)
		gui.LightInfluence = 0
		gui.Parent = sign
		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Size = UDim2.new(1, 0, 0.58, 0)
		title.Font = Enum.Font.Arcade
		title.TextScaled = true
		title.Text = "TRAINING"
		title.TextColor3 = accent
		title.Parent = gui
		local sub = Instance.new("TextLabel")
		sub.BackgroundTransparency = 1
		sub.Position = UDim2.new(0, 0, 0.58, 0)
		sub.Size = UDim2.new(1, 0, 0.36, 0)
		sub.Font = Enum.Font.Arcade
		sub.TextScaled = true
		sub.Text = string.upper(data.Name) .. "  +" .. Config.Format(data.StrengthPerSec) .. "/S"
		sub.TextColor3 = Color3.new(1, 1, 1)
		sub.Parent = gui
	end
	model.Parent = stationFolder
end

for e = 1, Config.EnclosureCount do
	buildStation(e, 1)
end
local function watchStation(player)
	local function refresh()
		local e = player:GetAttribute("Enclosure")
		if e then
			buildStation(e, player:GetAttribute("DumbbellTier") or 1)
		end
	end
	player:GetAttributeChangedSignal("DumbbellTier"):Connect(refresh)
	player:GetAttributeChangedSignal("Enclosure"):Connect(refresh)
	refresh()
end
Players.PlayerAdded:Connect(watchStation)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(watchStation, p)
end
Players.PlayerRemoving:Connect(function(player)
	local e = player:GetAttribute("Enclosure")
	if e then
		task.defer(buildStation, e, 1) -- la base redevient libre : haltère de base
	end
end)

-- Classements (panneaux à droite du lobby) : argent, revenu par seconde, force, temps de jeu ----------------
-- Classements mondiaux (OrderedDataStore) ; si le service est indisponible (Studio), on classe les joueurs du serveur.
local LB_KEYS = {"Money", "Income", "Strength", "Time"}
local lbStores = {}
for _, key in ipairs(LB_KEYS) do
	local ok, st = pcall(function()
		return DataStoreService:GetOrderedDataStore("LB_" .. key .. "_V1")
	end)
	lbStores[key] = ok and st or nil
end
local function playerIncome(player)
	local slots = player:FindFirstChild("Slots")
	if not slots then return 0 end
	local income = 0
	for i = 1, Config.SlotCount do
		local slot = slots:FindFirstChild("Slot" .. i)
		local item = slot and Config.ItemsById[slot.Item.Value]
		if item then
			income += Config.GetIncome(item)
		end
	end
	return income * Config.PassMult(player, "Money")
end
local function playTime(player)
	return (player:GetAttribute("PlayTimeBase") or 0) + math.max(os.time() - (player:GetAttribute("JoinedAt") or os.time()), 0)
end
local function lbValue(player, key)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return nil end
	if key == "Money" then return stats.Money.Value
	elseif key == "Income" then return playerIncome(player)
	elseif key == "Strength" then return stats.Strength.Value
	else return playTime(player) end
end
local function lbFormat(key, v)
	if key == "Money" then return "$" .. Config.Format(v)
	elseif key == "Income" then return "$" .. Config.Format(v) .. "/s"
	elseif key == "Strength" then return Config.Format(v)
	end
	local h = math.floor(v / 3600)
	local m = math.floor((v % 3600) / 60)
	return h > 0 and string.format("%dh %02dm", h, m) or string.format("%dm", m)
end
local nameCache = {}
local function nameOf(userId)
	if nameCache[userId] then return nameCache[userId] end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		nameCache[userId] = p.Name
		return p.Name
	end
	local ok, n = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	nameCache[userId] = ok and n or "Player"
	return nameCache[userId]
end
local function drawBoard(key, entries)
	local folder = workspace:FindFirstChild("Leaderboards")
	local board = folder and folder:FindFirstChild("Board_" .. key)
	local gui = board and board:FindFirstChild("LB", true)
	if not gui then return end
	for r = 1, 10 do
		local row = gui:FindFirstChild("Row" .. r)
		if row then
			local e = entries[r]
			-- (FindFirstChild : « Name » est aussi une propriété de l'instance)
			row:FindFirstChild("Name").Text = e and e.name or "---"
			row:FindFirstChild("Value").Text = e and lbFormat(key, e.value) or ""
		end
	end
end
local function localEntries(key)
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local v = lbValue(p, key)
		if v then
			table.insert(list, {name = p.Name, value = v})
		end
	end
	table.sort(list, function(a, b) return a.value > b.value end)
	return list
end
local function refreshBoards(saveScores)
	for _, key in ipairs(LB_KEYS) do
		local store = lbStores[key]
		local entries
		if store then
			if saveScores then
				for _, p in ipairs(Players:GetPlayers()) do
					local v = lbValue(p, key)
					if v then
						pcall(store.SetAsync, store, "u" .. p.UserId, math.floor(math.min(v, 9e15)))
					end
				end
			end
			local ok, pages = pcall(store.GetSortedAsync, store, false, 10)
			if ok and pages then
				entries = {}
				for _, item in ipairs(pages:GetCurrentPage()) do
					local uid = tonumber(tostring(item.key):match("%d+"))
					table.insert(entries, {name = uid and nameOf(uid) or "Player", value = item.value})
				end
			end
		end
		drawBoard(key, entries or localEntries(key))
	end
end
task.spawn(function()
	task.wait(5)
	local n = 0
	while true do
		-- scores envoyés toutes les 60 s ; affichage rafraîchi toutes les 15 s
		local ok, err = pcall(refreshBoards, n % 4 == 0)
		if not ok then warn("Leaderboards:", err) end
		n += 1
		task.wait(15)
	end
end)

-- Bouton « Collect All » : récolte d'un coup l'argent de tous les trophées posés.
-- Débloqué quand le joueur est dans le groupe du jeu (Config.GroupId) et a liké le jeu
-- (Roblox ne permet pas de vérifier un like : le joueur le confirme lui-même).
local GroupService = game:GetService("GroupService")
local function inGroup(player)
	if Config.GroupId == 0 then return true end
	local ok, groups = pcall(GroupService.GetGroupsAsync, GroupService, player.UserId)
	if ok and type(groups) == "table" then
		for _, g in ipairs(groups) do
			if g.Id == Config.GroupId then return true end
		end
		return false
	end
	local ok2, res = pcall(player.IsInGroup, player, Config.GroupId)
	return ok2 and res == true
end
local function refreshUnlock(player)
	local g = inGroup(player)
	player:SetAttribute("InGroup", g)
	player:SetAttribute("CollectAllUnlocked", g and player:GetAttribute("LikedGame") == true)
end
Players.PlayerAdded:Connect(function(player)
	player:GetAttributeChangedSignal("LikedGame"):Connect(function()
		refreshUnlock(player)
	end)
	task.wait(2)
	refreshUnlock(player)
end)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(refreshUnlock, p)
end
confirmLike.OnServerEvent:Connect(function(player)
	player:SetAttribute("LikedGame", true)
	refreshUnlock(player)
end)
local lastCollectAll = {}
collectAll.OnServerEvent:Connect(function(player, e)
	if typeof(e) ~= "number" or player:GetAttribute("Enclosure") ~= e then return end
	if os.clock() - (lastCollectAll[player] or 0) < 1 then return end
	lastCollectAll[player] = os.clock()
	refreshUnlock(player) -- le joueur vient peut-être de rejoindre le groupe
	if not player:GetAttribute("CollectAllUnlocked") then
		return -- le client affiche la fenêtre de déblocage
	end
	local slots = player:FindFirstChild("Slots")
	local stats = player:FindFirstChild("leaderstats")
	if not slots or not stats then return end
	local total = 0
	for i = 1, Config.SlotCount do
		local slot = slots:FindFirstChild("Slot" .. i)
		if slot and slot.Item.Value ~= "" and slotUnlocked(player, i) then
			local amount = math.floor(getStored(slot) * Config.PassMult(player, "Money"))
			if amount >= 1 then
				stats.Money.Value += amount
				setSlot(slot, slot.Item.Value, 0)
				slotCollected:FireClient(player, i, amount)
				total += amount
			end
		end
	end
	if total > 0 then
		throwResult:FireClient(player, string.format("Collected $%s from all your trophies!", Config.Format(total)), true)
		if player:GetAttribute("TutorialStep") == 4 and stats.Money.Value >= Config.Gloves[1].Price then
			player:SetAttribute("TutorialStep", 5)
		end
	else
		throwResult:FireClient(player, "Nothing to collect yet.", false)
	end
end)
Players.PlayerRemoving:Connect(function(player)
	lastCollectAll[player] = nil
end)

-- Réglages du joueur (musique, effets sonores, graphismes réduits) : simples attributs sauvegardés
setSetting.OnServerEvent:Connect(function(player, key, value)
	if (key == "Music" or key == "Sfx" or key == "LowGfx") and typeof(value) == "boolean" then
		player:SetAttribute("Set_" .. key, value)
	end
end)

-- Sprint : maintenir Maj pour courir plus vite ------------------------------------------------
local WALK_SPEED, SPRINT_SPEED = 16, 26
sprintRemote.OnServerEvent:Connect(function(player, on)
	if typeof(on) ~= "boolean" then return end
	player:SetAttribute("Sprinting", on)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end
	local speed = on and SPRINT_SPEED or WALK_SPEED
	local session = sessions[player] or trainState[player]
	if session and session.saved then
		session.saved[1] = speed -- le joueur est bloqué : la vitesse sera rendue à la fin du coup
	else
		humanoid.WalkSpeed = speed
	end
end)

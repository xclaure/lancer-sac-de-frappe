-- Configuration partagée du jeu de boxe (serveur + client)
local Config = {}

Config.MapName = "Throw food for animals V1-- by kiwirblxx "

-- La planche noire est le seul endroit où l'on peut frapper
Config.PlankName = "PlancheNoire"

-- Ligne de départ et limites du couloir de jeu
Config.LaunchZ = 1378        -- la distance du coup est mesurée à partir de cette ligne
Config.EndZ = -1838           -- farthest landing point: just before the foot of the volcano that overflows onto the track
Config.CorridorMinX = -82
Config.CorridorMaxX = -8

Config.MaxAimAngle = math.rad(25) -- visée gauche/droite max (avec la caméra)
Config.FollowCamera = true
Config.RespawnZ = 1392               -- après le coup, le joueur est replacé derrière la planche noire

-- Ring des trophées : emplacements où l'on place des objets pour gagner des pièces
Config.RingSlots = 8              -- emplacements sur le ring
Config.VitrineCount = 6           -- vitrines à débloquer à l'étage (emplacements 9 à 14)
Config.SlotCount = Config.RingSlots + Config.VitrineCount -- emplacements par base
Config.VitrineCosts = {5000000, 15000000, 45000000, 135000000, 400000000, 1200000000} -- prix de chaque vitrine, dans l'ordre
-- vitrines vendues en Robux au lieu de l'argent du jeu : [numéro] = {Price = R$, ProductId = Developer Product (0 = pas encore créé)}
Config.VitrineRobux = {
	[6] = {Price = 29, ProductId = 3737381003},
}
Config.EnclosureCount = 4         -- enclos = joueurs maximum par serveur
Config.SlotCap = 3600            -- stockage max par emplacement : 1 heure de revenu
Config.OfflineIncomeRate = 0.1   -- hors ligne, les trophées rapportent 10 % de leur revenu normal
Config.RingName = "RingTrophees" -- dossier du Workspace

-- Les enclos sont alignés derrière la planche : le joueur apparaît juste devant le sien
Config.EnclosureSpawnZ = 1413
function Config.GetEnclosureX(enclosure)
	return -45.35 + (enclosure - 2.5) * 62
end        -- la caméra suit le gant pendant le coup

-- Jauge de puissance : le curseur va et vient, sa position au moment du clic
-- donne le multiplicateur appliqué à la force.
Config.GaugePeriod = 1.8
-- Zones de la jauge : le multiplicateur va de x1 à x(N). Avec le sac de base la jauge est en x1 et x2 ; chaque sac acheté
-- ajoute une zone (x3, x4, ... jusqu'à x9). La zone x1 est la plus grande, chaque zone au-dessus est plus petite.
local GAUGE_PALETTE = {
	{0.00, Color3.fromRGB(220, 60, 60)},    -- red
	{0.25, Color3.fromRGB(240, 140, 50)},   -- orange
	{0.50, Color3.fromRGB(245, 215, 60)},   -- yellow
	{0.75, Color3.fromRGB(90, 200, 90)},    -- green
	{1.00, Color3.fromRGB(190, 90, 255)},   -- violet
}
-- couleur de la jauge à une hauteur t (0 = bas, 1 = haut)
function Config.GaugeColorAt(t)
	t = math.clamp(t, 0, 1)
	for i = 2, #GAUGE_PALETTE do
		local a, b = GAUGE_PALETTE[i - 1], GAUGE_PALETTE[i]
		if t <= b[1] then
			return a[2]:Lerp(b[2], (t - a[1]) / (b[1] - a[1]))
		end
	end
	return GAUGE_PALETTE[#GAUGE_PALETTE][2]
end
-- Multiplicateur continu : x1 tout en bas de la jauge, il monte avec le curseur (x1.3, x1.6...),
-- et la bande PERFECT tout en haut donne le maximum du sac (x2 avec le sac de base, jusqu'à x9).
Config.PerfectFrom = 0.92 -- début de la bande PERFECT (fraction de la hauteur de la jauge)
function Config.GetMaxMultiplier(tier)
	tier = math.clamp(math.floor(tier or 1), 1, 8)
	local bag = Config.Bags and Config.Bags[tier]
	return bag and bag.Mult or tier + 1
end
-- deux zones seulement pour l'affichage : la barre continue, puis la bande PERFECT
local powerZoneCache = {}
function Config.GetPowerZones(tier)
	tier = math.clamp(math.floor(tier or 1), 1, 8)
	local cached = powerZoneCache[tier]
	if cached then return cached end
	local max = Config.GetMaxMultiplier(tier)
	local zones = {
		{Max = Config.PerfectFrom, Multiplier = 1, Label = "", Color = Config.GaugeColorAt(0.5)},
		{Max = 1, Multiplier = max, Label = "PERFECT", Color = Config.GaugeColorAt(1), Perfect = true},
	}
	powerZoneCache[tier] = zones
	return zones
end
Config.PowerZones = Config.GetPowerZones(1) -- (sac de base : x1 et x2)

-- Animation du coup de poing
Config.WindupAngle = math.rad(-55)  -- bras en arrière
Config.ThrowAngle = math.rad(90)    -- bras tendu vers l'avant
-- Le coup : quelques coups rapides dans le coussin, puis un coup final qui l'envoie au loin
-- (GaugeDelay et PunchWindup sont calculés plus bas par la bibliothèque PunchAnimations)
Config.GaugeDelay = 2.3            -- le joueur s'avance, enchaîne quelques coups, puis la jauge arrive pour le coup final
Config.PunchWindup = 0.6 -- (remplacé)           -- du clic au contact : le coup final, joué au ralenti (le poing se charge longtemps)
-- Frappe chanceuse : rare, elle multiplie la chance par 4 et déclenche un 360° avant le coup final
Config.LuckyStrikeChance = 0.04     -- probabilité à chaque coup
Config.LuckyStrikePerfect = 0.08    -- probabilité quand le curseur s'arrête dans la zone PARFAIT
Config.LuckyStrikeMult = 4          -- multiplicateur de chance

-- Événement horaire : chance x2 pendant les 5 premières minutes de chaque heure (heure UTC, la même dans tous les serveurs)
Config.LuckEvent = {Every = 3600, Duration = 300, Mult = 2}
-- t = heure Unix (os.time() sur le serveur, workspace:GetServerTimeNow() sur le client)
function Config.LuckEventInfo(t)
	local e = Config.LuckEvent
	local into = t % e.Every
	if into < e.Duration then
		return true, e.Duration - into -- actif, secondes restantes
	end
	return false, e.Every - into -- inactif, secondes avant le prochain
end
function Config.LuckEventMult(t)
	return (Config.LuckEventInfo(t)) and Config.LuckEvent.Mult or 1
end
-- Récompenses : connexion quotidienne (série de 7 jours, jour UTC) et cadeaux de temps de jeu (par session)
-- Argent = max(Money, revenu par seconde du joueur x Minutes x 60) pour rester utile à tous les niveaux.
Config.DailyRewards = {
	{Money = 100, Minutes = 3},
	{Money = 250, Minutes = 5},
	{Money = 500, Minutes = 8},
	{Money = 1000, Minutes = 10},
	{Money = 2500, Minutes = 15},
	{Money = 5000, Minutes = 20},
	{Money = 15000, Minutes = 30, LuckBoost = 15 * 60}, -- jour 7 : + chance x2 personnelle 15 min
}
Config.PlayRewards = {
	{At = 5 * 60, Money = 50, Minutes = 2},
	{At = 10 * 60, Money = 100, Minutes = 3},
	{At = 20 * 60, Money = 250, Minutes = 4},
	{At = 30 * 60, MoneyBoost = 5 * 60}, -- 30 min : argent x2 pendant 5 min (pas d'argent direct)
	{At = 45 * 60, Money = 1000, Minutes = 8},
	{At = 60 * 60, LuckBoost = 10 * 60}, -- 1 h : chance x2 personnelle 10 min (pas d'argent direct)
}
Config.LuckBoostMult = 2
Config.MoneyBoostMult = 2
-- multiplicateur d'argent récolté : pass Money x bonus temporaire (attribut MoneyBoostUntil, heure Unix)
function Config.MoneyMult(player, t)
	local m = Config.PassMult(player, "Money")
	if player and (player:GetAttribute("MoneyBoostUntil") or 0) > t then m *= Config.MoneyBoostMult end
	return m
end
function Config.RewardMoney(r, incomePerSec)
	if not r.Money then return 0 end
	return math.max(r.Money, math.floor((incomePerSec or 0) * r.Minutes * 60))
end
-- jour UTC (nombre entier) pour la série quotidienne
function Config.DayNumber(t)
	return math.floor(t / 86400)
end
-- prochain jour de la série à réclamer (1..7) et s'il est disponible
function Config.DailyState(lastDay, streak, today)
	if lastDay == today then
		return (streak % #Config.DailyRewards) + 1, false, streak
	end
	if lastDay == today - 1 then
		return (streak % #Config.DailyRewards) + 1, true, streak
	end
	return 1, true, 0 -- série perdue (ou premier jour)
end
Config.LuckyIntro = 1.4             -- frappe chanceuse : 360° façon manga pendant que le joueur s'avance (avant le combo)
-- SÉQUENCE DU COUP (course d'élan, gauche, droite, uppercut qui fait décoller le sac, jauge pendant qu'il flotte,
-- coup final quand il retombe) : le calendrier est CALCULÉ par la bibliothèque d'animations (PunchAnimations)
-- -> remplacer une animation ne demande pas de toucher à ces lignes.
local PunchAnimations = require(script.Parent:WaitForChild("PunchAnimations"))
Config.ComboHits = PunchAnimations.Timeline.Hits -- instants d'impact gauche, droite, uppercut
Config.GaugeDelay = PunchAnimations.Timeline.GaugeDelay -- la jauge arrive quand le sac est au sommet
Config.PunchWindup = PunchAnimations.Timeline.Windup -- du clic à l'impact du coup final
Config.RunTime = PunchAnimations.Run.Duration -- course d'élan jusqu'au sac
Config.RunDistance = PunchAnimations.Run.Distance -- le joueur recule de ça puis court jusqu'au point de frappe
Config.RunInSpeed = PunchAnimations.Run.Speed
function Config.RunLunge() return 0 end -- (vraie course : plus de décalage visuel du corps)
Config.Sequence = PunchAnimations.Seq -- réglages de la plaque / jauge / séquence (ReplicatedStorage.SequenceConfig)
Config.Cooldown = Config.Sequence.Cooldown
Config.JuggleHeight = Config.Sequence.JuggleHeight -- hauteur prise par le sac après l'uppercut (studs)
-- hauteur du sac au-dessus de sa place normale pendant le combo (t depuis le début de la séquence)
function Config.BagJuggleY(t)
	local up = Config.ComboHits[#Config.ComboHits]
	if t <= up then return 0 end
	local rise = math.max(Config.GaugeDelay - up, 0.1)
	if t < Config.GaugeDelay then
		local s = (t - up) / rise
		return Config.JuggleHeight * (1 - (1 - s) ^ 2) -- monte en ralentissant
	end
	return Config.JuggleHeight + 0.18 * math.sin((t - Config.GaugeDelay) * 2.2) -- flotte au ralenti (jauge)
end
-- après le clic : le sac retombe (accélère) jusqu'au poing, contact à t = windup
function Config.BagFallY(t, windup)
	local u = math.clamp(t / math.max(windup or Config.PunchWindup, 0.05), 0, 1)
	return Config.JuggleHeight * (1 - u * u)
end
Config.SuperCutIn = 0.4 -- durée de la charge accroupie (et du cut-in s'il est réactivé) après le clic (le coup part ensuite, contact à PunchWindup)
Config.PunchHold = 0.3
Config.PunchRetract = 0.45

-- vol du coussin : un seul arc de cercle sur toute la durée du vol (plus d'arrêt en l'air ni de chute verticale)
Config.FlightTravel = 1.0
Config.FlightHang = 0
-- phase « on regarde partir le coussin » depuis le joueur : il monte en cloche en avançant peu,
-- puis il file vraiment quand la caméra le suit
Config.FlightWatch = 1.0
function Config.FlightWatchTime(flight)
	return math.min(Config.FlightWatch, flight * Config.FlightTravel * 0.4)
end
-- avancée horizontale (0 à 1) du coussin après t secondes de vol
function Config.FlightProgress(t, flight, distance)
	local te = flight * Config.FlightTravel
	if t <= 0 then return 0 end
	if t >= te then return 1 end
	local w = Config.FlightWatchTime(flight)
	-- pendant qu'on le regarde depuis le joueur, le coussin part à vitesse modérée (au plus ~140 studs)
	local fw = distance > 0 and math.min(140, distance * 0.12) / distance or 0
	if t < w then
		return fw * (t / w)
	end
	local b = (t - w) / math.max(te - w, 0.01)
	-- accélère puis ralentit un peu, sans jamais s'arrêter (vitesse jamais nulle à l'arrivée)
	return fw + (1 - fw) * (0.5 * b + 0.25 * (1 - math.cos(math.pi * b)))
end
Config.CameraZoom = 1.3 -- recul de toutes les caméras des animations (1 = distance d'origine)
-- puissance visuelle du coup (0 à 1) selon la force : 20 de force = 0, 50M = 1 (échelle logarithmique)
function Config.GetPunchPower(strength)
	return math.clamp(math.log10(math.max(strength or 0, 1) / 20) / math.log10(50000000 / 20), 0, 1)
end
function Config.GetFlightTime(distance)
	return math.clamp(1.5 + distance / 800, 1.7, 5.5) -- vol plus posé : on a le temps de voir le coussin partir
end

-- Durée entre l'impact et la fin de la révélation de l'objet (suspense + coloration)
Config.RouletteTime = 2.2 -- défilement de silhouettes noires avant la révélation
function Config.GetRevealDelay(rarity)
	return 1.35 + 0.58 * rarity + Config.RouletteTime
end

-- Force : un nombre (pas de niveaux) qui monte à chaque répétition d'entraînement.
-- Pas de zones à débloquer : la force donne la portée (« Range »), donc jusqu'où le joueur peut frapper.
-- Portée en unités de jeu, chaque zone couvre une plage :
--   zone 1 : 100 - 200, zone 2 : 200 - 2 000, zone 3 : 2 000 - 20 000, zone 4 : 20 000 - 200 000,
--   zone 5 : 200 000 - 1M, zone 6 : 1M - 10M, zone 7 : 10M - 100M
-- (dans une zone, la position du coussin suit la portée sur une échelle logarithmique).
-- Avec l'haltère de base et le sac de base (x2), il faut toujours ~2 min pour atteindre Harbor Docks
-- ... ~1 h 55 pour Volcano Arena.
Config.StrengthPerRep = 1 -- multiplié par la force par seconde de l'haltère
Config.StartStrength = 20 -- force d'un nouveau joueur
Config.MaxStrength = 60000000 -- force maximale (60M)
-- La force EST la portée : 1 de force = 1 de « range ». Chaque zone couvre une plage de portée :
Config.ZoneRanges = {100, 200, 2000, 20000, 200000, 1000000, 10000000, 100000000}
function Config.GetRange(strength)
	return math.max(strength or 0, 0)
end
function Config.GetStrengthForRange(range)
	return math.max(range, 0)
end
-- portée (unités) -> distance réelle en studs depuis la planche
function Config.RangeToDistance(range)
	local R = Config.ZoneRanges
	if range <= R[1] then
		return 120 * math.max(range, 0) / R[1] -- coup sous 100 : début de Back Alley
	end
	for i, zone in ipairs(Config.Zones) do
		local lo, hi = R[i], R[i + 1]
		if range < hi or i == #Config.Zones then
			local d0 = i == 1 and 120 or (Config.LaunchZ - zone.StartZ)
			local d1 = Config.LaunchZ - (i == #Config.Zones and Config.EndZ or zone.MinZ)
			local f = math.clamp(math.log(range / lo) / math.log(hi / lo), 0, 1)
			return d0 + (d1 - d0) * f
		end
	end
	return Config.LaunchZ - Config.EndZ
end
-- un coup ne peut jamais dépasser ReachCap x la portée de base : un meilleur sac aide à frapper loin
-- plus souvent, mais c'est l'entraînement qui décide jusqu'où le joueur peut aller
Config.ReachCap = 2.6
-- portée maximale réelle avec le sac donné (multiplicateur max du sac, plafonné par ReachCap), en unités
function Config.GetReach(strength, bagMult)
	return Config.GetRange(strength) * math.min(bagMult or 2, Config.ReachCap)
end
-- zone la plus lointaine que le joueur peut atteindre avec sa force et son sac
function Config.GetReachZone(strength, bagMult)
	local reach = Config.GetReach(strength, bagMult)
	local k = 1
	for i = 1, #Config.Zones do
		if reach >= Config.ZoneRanges[i] then k = i end
	end
	return k
end
-- force nécessaire pour atteindre le début d'une zone avec le sac donné
function Config.GetStrengthToReach(zoneIndex, bagMult)
	local r = Config.ZoneRanges[math.clamp(zoneIndex, 1, #Config.ZoneRanges)]
	return math.ceil(Config.GetStrengthForRange(r / math.min(bagMult or 2, Config.ReachCap)))
end
-- portée d'un coup (unités) : portée x multiplicateur de la jauge x puissance choisie, plafonnée par la force
function Config.GetThrowRange(strength, mult, powerPct)
	local base = Config.GetRange(strength)
	return math.min(base * mult * powerPct, base * Config.ReachCap)
end
-- distance réelle (studs) d'un coup
function Config.GetThrowDistance(strength, mult, powerPct)
	return Config.RangeToDistance(Config.GetThrowRange(strength, mult, powerPct))
end
function Config.GetMaxDistance(strength)
	return Config.RangeToDistance(Config.GetRange(strength) * Config.ReachCap)
end

-- Raretés ------------------------------------------------------------------------
-- Weight : poids de base ; Income : pièces par seconde et par exemplaire possédé
Config.Rarities = {
	{Id = "common",    Name = "Common",     Color = Color3.fromRGB(190, 190, 200), Weight = 60,   Income = 2,    Metal = Color3.fromRGB(150, 100, 60),  MetalMaterial = Enum.Material.Metal},
	{Id = "uncommon",  Name = "Uncommon",   Color = Color3.fromRGB(90, 210, 110),  Weight = 25,   Income = 50,    Metal = Color3.fromRGB(205, 127, 50),  MetalMaterial = Enum.Material.Metal},
	{Id = "rare",      Name = "Rare",       Color = Color3.fromRGB(70, 150, 255),  Weight = 9,    Income = 10,   Metal = Color3.fromRGB(205, 208, 220), MetalMaterial = Enum.Material.Metal},
	{Id = "veryrare",  Name = "Super Rare",   Color = Color3.fromRGB(50, 215, 230),  Weight = 4,    Income = 300,   Metal = Color3.fromRGB(255, 200, 40),  MetalMaterial = Enum.Material.Metal},
	{Id = "ultrarare", Name = "Epic",       Color = Color3.fromRGB(180, 90, 255),  Weight = 1.5,  Income = 500,  Metal = Color3.fromRGB(170, 235, 255), MetalMaterial = Enum.Material.Metal},
	{Id = "legendary", Name = "Legendary",  Color = Color3.fromRGB(255, 170, 30),  Weight = 0.25, Income = 1000,  Metal = Color3.fromRGB(255, 160, 30),  MetalMaterial = Enum.Material.Metal},
	{Id = "mythic",    Name = "Mythic",     Color = Color3.fromRGB(255, 60, 100),  Weight = 0.05, Income = 5000, Metal = Color3.fromRGB(255, 70, 110),  MetalMaterial = Enum.Material.Neon},
	{Id = "secret",    Name = "Secret",     Color = Color3.fromRGB(240, 240, 255), Weight = 0.005, Income = 15000, Metal = Color3.fromRGB(245, 245, 255), MetalMaterial = Enum.Material.Neon},
}

local rarityCaps = {"COMMON", "UNCOMMON", "RARE", "SUPER RARE", "EPIC", "LEGENDARY", "MYTHIC", "SECRET"}
for i, r in ipairs(Config.Rarities) do
	r.Caps = rarityCaps[i]
end

-- Chance : plus le coup va loin, plus les raretés élevées sont favorisées.
-- poids(rareté i) = Weight * chance ^ ((i - 1) * LuckExponent)
Config.LuckDistance = 120
Config.LuckExponent = 0.35
Config.LuckStrength = 0.55 -- seule une partie de la chance brute compte : les raretés montent plus doucement

function Config.GetLuck(distance)
	return 1 + distance / Config.LuckDistance
end

-- Objets : 3 types (médaille, trophée, ceinture) pour chacune des 8 raretés
local itemNames = {
	{"Participation Medal", "Small Trophy", "Training Belt", "Plaster Statuette", "Hanging Wooden Gloves", "Club Ring"},
	{"Bronze Medal", "Neighborhood Cup", "Amateur Belt", "Bronze Statuette", "Bronze Gloves", "Neighborhood Ring"},
	{"Silver Medal", "Silver Cup", "Regional Belt", "Silver Statuette", "Hanging Silver Gloves", "Regional Ring"},
	{"Gold Medal", "Gold Trophy", "National Belt", "Gold Statue", "Hanging Gold Gloves", "National Ring"},
	{"Platinum Medal", "Platinum Trophy", "Continental Belt", "Platinum Statue", "Hanging Platinum Gloves", "Continental Ring"},
	{"Olympic Medal", "World Trophy", "World Belt", "World Statue", "Olympic Gloves", "World Ring"},
	{"Eternal Champion Medal", "King of the Ring Trophy", "King of Fists Belt", "King of the Ring Statue", "King of Fists Gloves", "King's Ring"},
	{"Medal of Infinity", "Cosmic Trophy", "God of the Ring Belt", "Cosmic Statue", "Gloves of Infinity", "Ring of the Boxing God"},
}
local kinds = {"medal", "trophy", "belt", "statue", "gloves", "ring"}

-- Dans une même rareté, le 1er objet est le plus fréquent et le plus modeste, le 6e le plus rare et le plus rentable :
-- revenu de x1 à x4 (Commun : 2 à 8 pièces/s ; Peu commun : 3 à 12 ; Rare : 10 à 40 ; etc.)
Config.ItemWeights = {32, 24, 18, 13, 8, 5} -- poids de tirage du 1er au 6e objet d'une rareté
-- revenu par seconde : du 1er objet (le plus courant) au 6e (le plus rare) de chaque rareté
Config.IncomeRanges = {
	{2, 10},          -- Common
	{10, 50},         -- Uncommon
	{50, 300},        -- Rare
	{300, 500},       -- Super Rare
	{500, 1000},      -- Epic
	{1000, 5000},     -- Legendary
	{5000, 15000},    -- Mythic
	{15000, 50000},   -- Secret
}
-- arrondi lisible : 7, 25, 340, 2 150, 26 450...
local function niceRound(v)
	local step = v < 20 and 1 or v < 200 and 5 or v < 2000 and 10 or 50
	return math.max(math.floor(v / step + 0.5) * step, 1)
end

Config.Items = {}
Config.ItemsById = {}
Config.ItemsByRarity = {}
for rarity = 1, #Config.Rarities do
	Config.ItemsByRarity[rarity] = {}
	for k, kind in ipairs(kinds) do
		local steps = #kinds - 1
		local range = Config.IncomeRanges[rarity]
		local income = niceRound(range[1] * (range[2] / range[1]) ^ ((k - 1) / steps)) -- entier, réparti du min au max
		local item = {
			Id = kind .. "_" .. rarity,
			Name = itemNames[rarity][k],
			Kind = kind,
			Rarity = rarity,
			Order = k,
			Weight = Config.ItemWeights[k] or 1,
			Income = income,
			Index = #Config.Items + 1,
		}
		table.insert(Config.Items, item)
		table.insert(Config.ItemsByRarity[rarity], item)
		Config.ItemsById[item.Id] = item
	end
end

function Config.GetIncome(item)
	return item.Income
end

-- Revente : un objet se vend 10 fois ce qu'il rapporte par seconde
Config.SellMultiplier = 10
function Config.GetSellPrice(item)
	return Config.GetIncome(item) * Config.SellMultiplier
end

-- Chaque zone a sa rareté : zone 1 = Commun, zone 2 = Peu commun, zone 3 = Rare... zone 8 = Secret.
-- Dans une zone on obtient surtout la rareté de la zone ; la rareté juste en dessous reste possible et la rareté
-- juste au-dessus s'y débloque (avec moins de chance) ; jamais plus haut. Poids relatifs (total 100) :
-- (2026-11-29 : la rareté du dessus était trop facile, 30 à 57 % ; son poids passe de 20 à 2)
Config.ZoneOdds = {
	[1] = {[1] = 90, [2] = 6},
	[2] = {[1] = 15, [2] = 60, [3] = 2},
	[3] = {[2] = 20, [3] = 60, [4] = 2},
	[4] = {[3] = 20, [4] = 60, [5] = 2},
	[5] = {[4] = 20, [5] = 60, [6] = 2},
	[6] = {[5] = 20, [6] = 60, [7] = 2},
	[7] = {[6] = 20, [7] = 80, [8] = 0.05}, -- dernière zone : le Secret existe, mais il est extrêmement rare (recalculé juste en dessous)
}

-- Secrets : le dernier (celui qui rapporte le plus) garde exactement sa chance d'origine (Secret à 0.05) ;
-- les autres sont un peu plus fréquents, d'autant plus qu'ils rapportent moins : chance x (revenu max / revenu)^SecretBoostExp
Config.SecretBoostExp = 0.5
do
	local base = Config.ZoneOdds[7][8]
	local pool = Config.ItemsByRarity[#Config.Rarities]
	local maxIncome = pool[#pool].Income
	local total = 0
	for k, item in ipairs(pool) do
		local abs = base * (Config.ItemWeights[k] / 100) * (maxIncome / item.Income) ^ Config.SecretBoostExp
		item.Weight = abs * 1000
		total += abs
	end
	Config.ZoneOdds[7][8] = total
end

-- La chance (zone x gants x sac) fait glisser les probabilités vers la rareté la plus haute autorisée dans la zone,
-- sans jamais dépasser le plafond de la zone.
function Config.GetRarityChances(luck, zoneIndex)
	zoneIndex = math.clamp(zoneIndex or 1, 1, #Config.Rarities)
	local odds = Config.ZoneOdds[zoneIndex]
	local boost = (1 + (luck - 1) * Config.LuckStrength) ^ Config.LuckExponent -- >= 1
	local chances, total = {}, 0
	for i = 1, #Config.Rarities do
		chances[i] = 0
	end
	for rarity, weight in pairs(odds) do
		local w = weight * boost ^ (rarity - zoneIndex)
		if rarity == #Config.Rarities then
			w = weight * boost ^ 0.5 -- Secret : la chance ne l'aide que très peu
		end
		chances[rarity] = w
		total += w
	end
	for i = 1, #chances do
		chances[i] /= total
	end
	return chances
end

-- rng : un objet Random (côté serveur) ; zoneIndex : zone où le coussin atterrit
function Config.RollItem(luck, rng, zoneIndex)
	local chances = Config.GetRarityChances(luck, zoneIndex)
	local roll, acc, rarity = rng:NextNumber(), 0, zoneIndex or 1
	for i, c in ipairs(chances) do
		if c > 0 then
			acc += c
			rarity = i
			if roll <= acc then
				break
			end
		end
	end
	local pool = Config.ItemsByRarity[rarity]
	local total = 0
	for _, item in ipairs(pool) do
		total += item.Weight
	end
	local pick, acc2 = rng:NextNumber() * total, 0
	for _, item in ipairs(pool) do
		acc2 += item.Weight
		if pick <= acc2 then
			return item
		end
	end
	return pool[#pool]
end

-- Format lisible des grands nombres : 1234 -> 1.2K
function Config.Format(n)
	n = math.floor(n)
	local suffixes = {"", "K", "M", "B", "T"}
	local i, v = 1, n
	while v >= 1000 and i < #suffixes do
		v /= 1000
		i += 1
	end
	if i == 1 then
		return tostring(n)
	end
	local s = string.format("%.1f", v)
	s = s:gsub("%.0$", "")
	return s .. suffixes[i]
end

-- Revenus par seconde : toujours des nombres entiers, avec des espaces entre les milliers (ex. 11 900)
function Config.FormatRate(n)
	n = math.floor(n + 0.5)
	local s = tostring(n)
	local formatted = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (formatted:gsub("^ ", ""))
end

-- Zones : lieux de boxe de plus en plus prestigieux (Z décroissant)
Config.Zones = {
	{Name = "Back Alley",      Folder = "Forest",    MaxZ = 1378, MinZ = 928,  FloorY = 74.83, Color = Color3.fromRGB(240, 200, 120)},
	{Name = "Harbor Docks",    Folder = "Savana",    MaxZ = 928,  MinZ = 492,  FloorY = 72.08, Color = Color3.fromRGB(255, 150, 70)},
	{Name = "Night Market",    Folder = "Desert",    MaxZ = 492,  MinZ = 54,   FloorY = 69.08, Color = Color3.fromRGB(90, 160, 255)},
	{Name = "Dojo Gate",       Folder = "Jungle",    MaxZ = 54,   MinZ = -382, FloorY = 65.83, Color = Color3.fromRGB(255, 90, 90)},
	{Name = "Neon Rooftop",    Folder = "Ocean",     MaxZ = -382, MinZ = -818, FloorY = 62.83, Color = Color3.fromRGB(70, 200, 230)},
	{Name = "Mountain Shrine", Folder = "Mountains", MaxZ = -818, MinZ = -1318, FloorY = 59.83, Color = Color3.fromRGB(120, 220, 120)},
	{Name = "Volcano Arena",   Folder = "Taiga",     MaxZ = -1318, MinZ = -1880, FloorY = 56.83, Color = Color3.fromRGB(230, 200, 255)},
}

-- Chance par zone : elle monte de x1 (devant la planche) à x20 (fond du couloir)
local luckEdges = {1, 2, 3.5, 5.5, 8, 12, 16, 20}
for i, zone in ipairs(Config.Zones) do
	zone.Index = i
	zone.LuckFrom = luckEdges[i]
	zone.LuckTo = luckEdges[i + 1]
	zone.StartZ = math.min(zone.MaxZ, Config.LaunchZ)
end

-- (indice de zone, avancement 0..1 dans la zone) pour une distance de coup
function Config.GetZoneProgress(distance)
	local z = math.max(Config.LaunchZ - distance, Config.EndZ)
	for i, zone in ipairs(Config.Zones) do
		if z <= zone.StartZ and z > zone.MinZ then
			return i, (zone.StartZ - z) / (zone.StartZ - zone.MinZ)
		end
	end
	return #Config.Zones, 1
end

-- la chance suit la zone atteinte : elle évolue progressivement à l'intérieur de chaque zone
function Config.GetLuck(distance)
	local i, f = Config.GetZoneProgress(distance)
	local zone = Config.Zones[i]
	return zone.LuckFrom + (zone.LuckTo - zone.LuckFrom) * f
end

local zoneCaps = {"NEIGHBORHOOD GYM", "STREET RING", "LOCAL CLUB", "REGIONAL ARENA", "NATIONAL CHAMPIONSHIP", "WORLD STADIUM", "TEMPLE OF LEGENDS"}
for i, zone in ipairs(Config.Zones) do
	zone.Caps = zoneCaps[i]
end

function Config.GetZone(z)
	for _, zone in ipairs(Config.Zones) do
		if z <= zone.MaxZ and z > zone.MinZ then
			return zone
		end
	end
	return Config.Zones[#Config.Zones]
end

-- Position du curseur (0 à 1) après t secondes : aller-retour continu
function Config.GaugePosition(t)
	local u = (t % Config.GaugePeriod) / Config.GaugePeriod * 2
	if u <= 1 then
		return u
	end
	return 2 - u
end

-- Résultat de la jauge pour une position p (0 = bas, 1 = haut) : multiplicateur arrondi au dixième
function Config.GetPowerZone(p, tier)
	p = math.clamp(p, 0, 1)
	local max = Config.GetMaxMultiplier(tier)
	local perfect = p >= Config.PerfectFrom
	local mult = perfect and max or math.floor((1 + p * (max - 1)) * 10 + 0.5) / 10
	if not perfect then mult = math.min(mult, max - 0.1) end
	return {
		Multiplier = mult,
		Label = perfect and "PERFECT" or "",
		Color = Config.GaugeColorAt(p),
		Perfect = perfect,
	}
end

-- "x1.6", "x2" : pas de décimale inutile
function Config.FormatMultiplier(m)
	if m == math.floor(m) then return string.format("%d", m) end
	return string.format("%.1f", m)
end

function Config.IsOnPlank(position)
	local plank = workspace:FindFirstChild(Config.PlankName)
	if not plank then return false end
	local rel = plank.CFrame:PointToObjectSpace(position)
	local half = plank.Size / 2
	return math.abs(rel.X) <= half.X + 1
		and math.abs(rel.Z) <= half.Z + 1
		and rel.Y >= 0 and rel.Y <= 10
end

-- Gants : de plus en plus chers, ils augmentent la chance (multiplicateur appliqué à la chance du coup)
local C3 = Color3.fromRGB
Config.Gloves = {
	{Name = "Red Boxing Gloves", Price = 50,         Luck = 1, Kind = "boxing",   Main = C3(205, 35, 45),   Deep = C3(140, 18, 28),   Accent = C3(255, 255, 255), Cuff = C3(250, 250, 250)},
	{Name = "Blue Boxing Gloves",  Price = 3000,      Luck = 2, Kind = "boxing",   Main = C3(45, 105, 230),  Deep = C3(28, 65, 160),   Accent = C3(255, 255, 255), Cuff = C3(250, 250, 250)},
	{Name = "Hand Wraps",      Price = 20000,     Luck = 3, Kind = "wraps",    Main = C3(240, 240, 245), Deep = C3(200, 200, 210), Accent = C3(215, 45, 55),   Cuff = C3(255, 255, 255)},
	{Name = "MMA Gloves",            Price = 100000,    Luck = 4, Kind = "mma",      Main = C3(45, 45, 52),    Deep = C3(25, 25, 30),    Accent = C3(215, 45, 55),   Cuff = C3(30, 30, 36)},
	{Name = "Combat Straps",     Price = 600000,    Luck = 5, Kind = "straps",   Main = C3(35, 35, 42),    Deep = C3(20, 20, 26),    Accent = C3(200, 205, 220), Cuff = C3(35, 35, 42)},
	{Name = "Brass Knuckles",      Price = 4000000,   Luck = 6, Kind = "knuckles", Main = C3(200, 206, 222), Deep = C3(90, 95, 110),   Accent = C3(255, 205, 60),  Cuff = C3(60, 62, 72),
		Fx = {Sparkles = Color3.fromRGB(255, 240, 170), Rate = 5, Trail = Color3.fromRGB(230, 235, 255)}},
	{Name = "Golden Gloves",           Price = 40000000,  Luck = 7, Kind = "boxing",   Main = C3(255, 200, 40),  Deep = C3(200, 140, 20),  Accent = C3(255, 250, 200), Cuff = C3(110, 65, 20), Material = Enum.Material.Metal, Reflect = 0.3,
		Fx = {Light = Color3.fromRGB(255, 200, 80), Sparkles = Color3.fromRGB(255, 225, 120), Rate = 12, Trail = Color3.fromRGB(255, 210, 90)}},
	{Name = "Cosmic Gloves",      Price = 500000000, Luck = 8, Kind = "boxing",   Main = C3(70, 45, 170),   Deep = C3(30, 18, 90),    Accent = C3(255, 100, 215), Cuff = C3(255, 100, 215), Neon = true, Reflect = 0.2,
		Fx = {Light = Color3.fromRGB(255, 100, 230), Sparkles = Color3.fromRGB(255, 160, 240), Rate = 28, Trail = Color3.fromRGB(255, 90, 220), Aura = true}},
}

-- Sacs de frappe : chacun ajoute 1 au multiplicateur maximum de la jauge (Mult = x2 pour le sac de base, jusqu'à x9)
-- Sans gants : le joueur commence à mains nues (palier 0) ; les gants rouges s'achètent pendant le tutoriel
Config.BareFists = {Name = "Bare Fists", Price = 0, Luck = 1}
function Config.GetGlove(tier)
	return (tier and tier >= 1 and Config.Gloves[tier]) or Config.BareFists
end

-- Tutoriel de première partie (~1 min) : 1 frapper, 2 poser le trophée, 3 récolter, 4 acheter les gants rouges,
-- 5 s'entraîner sur son tapis jusqu'à TutorialTrainGoal de force
Config.TutorialSteps = 5
Config.TutorialTrainGoal = 10
Config.TutorialItem = "trophy_1" -- le premier coup donne toujours ce trophée
Config.TutorialCoins = 50          -- le premier trophée posé contient déjà de quoi acheter les gants rouges

Config.Bags = {
	{Name = "Red Training Bag", Price = 0,         Mult = 2, Main = C3(200, 34, 44),  Light = C3(226, 62, 70),   Cap = C3(24, 24, 28),   Strap = C3(24, 24, 28),   Accent = C3(255, 205, 60)},
	{Name = "Blue Bag",                 Price = 4000,      Mult = 3, Main = C3(45, 105, 225), Light = C3(80, 140, 245),  Cap = C3(18, 22, 40),   Strap = C3(18, 22, 40),   Accent = C3(240, 245, 255)},
	{Name = "Black & Red Bag",        Price = 25000,     Mult = 4, Main = C3(38, 38, 44),   Light = C3(64, 64, 72),    Cap = C3(200, 34, 44),  Strap = C3(200, 34, 44),  Accent = C3(235, 235, 240)},
	{Name = "Green Bag",                 Price = 150000,    Mult = 5, Main = C3(40, 170, 95),  Light = C3(70, 200, 120),  Cap = C3(18, 40, 28),   Strap = C3(18, 40, 28),   Accent = C3(255, 230, 120)},
	{Name = "Silver Bag",             Price = 800000,    Mult = 6, Main = C3(205, 210, 225), Light = C3(235, 238, 248), Cap = C3(58, 60, 76),  Strap = C3(58, 60, 76),   Accent = C3(90, 160, 255), Reflect = 0.25},
	{Name = "Golden Bag",                 Price = 5000000,   Mult = 7, Main = C3(255, 200, 40), Light = C3(255, 225, 120), Cap = C3(110, 65, 20), Strap = C3(110, 65, 20),  Accent = C3(255, 250, 200), Material = Enum.Material.Metal, Reflect = 0.3,
		Fx = {Light = C3(255, 200, 80), Sparkles = C3(255, 225, 120), Rate = 10}},
	{Name = "Crystal Bag",           Price = 50000000,  Mult = 8, Main = C3(150, 230, 255), Light = C3(205, 245, 255), Cap = C3(60, 120, 170), Strap = C3(60, 120, 170), Accent = C3(255, 255, 255), Material = Enum.Material.Ice,
		Fx = {Light = C3(150, 230, 255), Sparkles = C3(200, 245, 255), Rate = 14}},
	{Name = "Cosmic Bag",             Price = 700000000, Mult = 9, Main = C3(70, 45, 170),  Light = C3(105, 75, 215),  Cap = C3(20, 12, 60),  Strap = C3(255, 100, 215), Accent = C3(255, 100, 215), Neon = true,
		Fx = {Light = C3(255, 100, 230), Sparkles = C3(255, 160, 240), Rate = 24, Aura = true}},
}

-- Haltères : chacun donne une quantité de force (= portée) par seconde d'entraînement (StrengthPerSec).
-- Chaque haltère est calibré pour franchir une zone avec le sac de base (PERFECT x2) : il faut une force de
-- 100 (Harbor Docks), 1 000, 10 000, 100 000, 500 000, 5M (Volcano Arena), puis 50M (fond du volcan).
--   haltère 1 (gratuit, +1/s) : 20 -> 100 en ~1 min 20     haltère 2 (+5/s) : -> 1 000 en ~3 min
--   haltère 3 (+40/s) : -> 10 000 en ~3 min 45           haltère 4 (+300/s) : -> 100 000 en ~5 min
--   haltère 5 (+1 000/s) : -> 500 000 en ~6 min 40         haltère 6 (+10 000/s) : -> 5M en ~7 min 30
--   haltère 7 (+80 000/s) : -> 50M en ~9 min 20            haltère 8 (+250 000/s) : encore plus loin
-- (Speed ne sert plus qu'à la cadence de l'animation)
local DUMBBELL_SPS = {1, 5, 40, 300, 1000, 10000, 80000, 250000}
Config.Dumbbells = {
	{Name = "Cast Iron Dumbbell",            Price = 0,         Speed = 1, Main = C3(60, 60, 68),    Accent = C3(150, 150, 160)},
	{Name = "Blue Dumbbell",                Price = 3000,      Speed = 2, Main = C3(45, 105, 225),  Accent = C3(240, 245, 255)},
	{Name = "Green Dumbbell",                Price = 18000,     Speed = 3, Main = C3(40, 170, 95),   Accent = C3(255, 230, 120)},
	{Name = "Black & Red Dumbbell",       Price = 100000,    Speed = 4, Main = C3(30, 30, 36),    Accent = C3(215, 45, 55)},
	{Name = "Silver Dumbbell",            Price = 600000,    Speed = 5, Main = C3(205, 210, 225), Accent = C3(90, 160, 255), Reflect = 0.25},
	{Name = "Golden Dumbbell",                Price = 4000000,   Speed = 6, Main = C3(255, 200, 40),  Accent = C3(255, 250, 200), Material = Enum.Material.Metal, Reflect = 0.3,
		Fx = {Light = C3(255, 200, 80), Sparkles = C3(255, 225, 120), Rate = 10}},
	{Name = "Crystal Dumbbell",          Price = 40000000,  Speed = 7, Main = C3(150, 230, 255), Accent = C3(255, 255, 255), Material = Enum.Material.Ice,
		Fx = {Light = C3(150, 230, 255), Sparkles = C3(200, 245, 255), Rate = 14}},
	{Name = "Cosmic Dumbbell",            Price = 600000000, Speed = 8, Main = C3(70, 45, 170),   Accent = C3(255, 100, 215), Neon = true,
		Fx = {Light = C3(255, 100, 230), Sparkles = C3(255, 160, 240), Rate = 24, Aura = true}},
}
-- Achats en Robux : chaque niveau d'équipement peut aussi s'acheter en Robux (Developer Products).
-- Le niveau 1 est gratuit. Les prix montent d'environ x2 par niveau (les pièces montent de x5 à x10).
Config.RobuxPrices = {
	glove    = {0, 9, 29, 69, 149, 299, 599, 1200},
	bag      = {0, 9, 29, 69, 149, 299, 599, 1200}, -- mêmes prix que les gants
	dumbbell = {0, 9, 29, 69, 149, 299, 599, 1200}, -- mêmes prix que les gants
}
-- Bouton « Collect All » devant chaque base : se débloque en rejoignant le groupe et en likant le jeu.
-- GroupId = 0 : groupe pas encore configuré (l'étape du groupe est alors ignorée).
Config.GroupId = 258570215 -- communauté Roblox du jeu

-- Passes (Game Passes, payés une seule fois en Robux) : boosts permanents.
-- Id = 0 : pass pas encore créé sur le Creator Dashboard (le bouton reste grisé).
Config.GamePasses = {
	-- argent : 3 paliers (x2, x4, x6) à acheter dans l'ordre (chaque pass remplace le précédent)
	{Key = "Money2x", Group = "Money", Mult = 2, Price = 9,  Id = 2099161631},
	{Key = "Money4x", Group = "Money", Mult = 4, Price = 29, Id = 2100007855},
	{Key = "Money6x", Group = "Money", Mult = 6, Price = 89, Id = 2099653860},
	-- force
	{Key = "Strength2x", Group = "Strength", Mult = 2, Price = 79, Id = 2102136995},
	-- chance (multiplie la chance de chaque coup, comme les gants)
	{Key = "Luck2x", Group = "Luck", Mult = 2, Price = 99, Id = 2099138469},
}
Config.PassGroups = {
	Money = {Name = "Money Boost", Desc = "Your trophies earn more money, forever. Upgrade up to x6!", Color = Color3.fromRGB(255, 205, 60)},
	Strength = {Name = "Strength Boost", Desc = "Double strength per second when you train, forever.", Color = Color3.fromRGB(90, 230, 120)},
	Luck = {Name = "Luck Boost", Desc = "Double luck on every punch, forever. Rarer trophies!", Color = Color3.fromRGB(80, 200, 255)},
}
Config.GamePassByKey = {}
for _, gp in ipairs(Config.GamePasses) do
	gp.Name = "x" .. gp.Mult .. " " .. gp.Group
	Config.GamePassByKey[gp.Key] = gp
end
-- passes d'un groupe, du plus petit au plus grand multiplicateur
function Config.PassTiers(group)
	local list = {}
	for _, gp in ipairs(Config.GamePasses) do
		if gp.Group == group then table.insert(list, gp) end
	end
	table.sort(list, function(x, y) return x.Mult < y.Mult end)
	return list
end
-- multiplicateur d'un groupe pour un joueur : le meilleur pass possédé (attribut Pass_<Key> posé par le serveur)
function Config.PassMult(player, group)
	local best = 1
	if not player then return best end
	for _, gp in ipairs(Config.GamePasses) do
		if gp.Group == group and player:GetAttribute("Pass_" .. gp.Key) == true then
			best = math.max(best, gp.Mult)
		end
	end
	return best
end

-- IDs des Developer Products (Creator Dashboard > Monetization > Developer Products).
-- 0 = produit pas encore créé : le bouton Robux reste grisé pour ce niveau.
Config.DevProducts = {
	glove    = {0, 3737100787, 3737100977, 3737101114, 3737101292, 3737101373, 3737101450, 3737101554}, -- 2 Blue, 3 Hand Wraps, 4 MMA, 5 Straps, 6 Brass Knuckles, 7 Golden, 8 Cosmic
	bag      = {0, 3737102035, 3737102158, 3737102283, 3737102357, 3737102454, 3737102528, 3737102705}, -- 2 Blue, 3 Black & Red, 4 Green, 5 Silver, 6 Golden, 7 Crystal, 8 Cosmic
	dumbbell = {0, 3737102848, 3737103032, 3737103125, 3737103214, 3737103320, 3737103382, 3737103488}, -- 2 Blue, 3 Green, 4 Black & Red, 5 Silver, 6 Golden, 7 Crystal, 8 Cosmic
}

for i, d in ipairs(Config.Dumbbells) do
	d.StrengthPerSec = DUMBBELL_SPS[i] or d.Speed
end

-- durée d'une répétition selon l'haltère (de plus en plus vive)
function Config.GetRepInterval(tier)
	return Config.RepInterval / (1 + 0.12 * ((tier or 1) - 1))
end

-- Entraînement : la force ne s'achète plus, elle se gagne en s'entraînant sur le tapis devant sa base
Config.RepInterval = 0.8


-- Réglage de la puissance : pourcentage de la portée maximale utilisé pour le coup
Config.PowerSteps = {100, 75, 50, 25}

return Config

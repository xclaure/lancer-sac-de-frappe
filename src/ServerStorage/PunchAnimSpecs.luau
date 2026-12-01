--[[
	PunchAnimSpecs : DESCRIPTION des animations du coup (images clés), lue par PunchAnimAuthoring.
	Chaque pose : bassin (Root pos/rot), buste (Waist), tête (Neck), poings placés par IK (Hands : position
	du poing + cible du coude), pieds plantés par IK (Feet : position + orientation). Positions dans le repère
	du HumanoidRootPart (x = droite, y = haut, z- = avant). Garde orthodoxe : pied et poing GAUCHES devant.
	Easing d'une image clé = courbe vers l'image clé suivante.
]]
local V = Vector3.new
local S = {}

local function copy(t)
	local o = {}
	for k, v in pairs(t) do
		o[k] = type(v) == "table" and copy(v) or v
	end
	return o
end
-- pose dérivée : part de `base` et remplace ce qui est donné
local function with(base, changes)
	local o = copy(base)
	for k, v in pairs(changes) do
		if k == "LockArms" then o.LockArms = v continue end
		if type(v) == "table" and type(o[k]) == "table" and not (typeof(v) == "Vector3") then
			for k2, v2 in pairs(v) do
				if type(v2) == "table" and type(o[k][k2]) == "table" then
					for k3, v3 in pairs(v2) do o[k][k2][k3] = v3 end
				else
					o[k][k2] = v2
				end
			end
		else
			o[k] = v
		end
	end
	return o
end
S.with = with

local FEET = {Left = {pos = V(-0.55, -3.0, -0.85), yaw = -15}, Right = {pos = V(0.8, -3.0, 0.85), yaw = -50}}

-- GARDE : poings devant le visage, coudes serrés, buste penché, genoux fléchis
S.GUARD = {
	Root = {pos = V(0, -0.4, 0.05), rot = V(0, -32, 0)},
	Waist = V(-10, -6, 0), Neck = V(-8, 38, 0),
	Hands = {
		Right = {pos = V(0.32, 0.95, -0.85), elbow = V(0.75, 0.1, -0.4)},
		Left = {pos = V(-0.18, 1.1, -1.45), elbow = V(-0.55, 0.3, -0.85)},
	},
	Feet = FEET,
}
local G = S.GUARD

local C3, IO, OUT = Enum.PoseEasingStyle.Cubic, Enum.PoseEasingDirection.InOut, Enum.PoseEasingDirection.Out
local LIN = Enum.PoseEasingStyle.Linear

S.Clips = {}

-- garde en boucle : le boxeur respire et rebondit légèrement sur ses appuis
S.Clips.Guard = {
	loop = true, priority = Enum.AnimationPriority.Action,
	keys = {
		{t = 0, pose = G, style = C3, dir = IO},
		{t = 0.6, pose = with(G, {Root = {pos = V(0, -0.5, 0.05), rot = V(0, -30, 0)}, Waist = V(-12, -7, 0),
			Hands = {Right = {pos = V(0.32, 0.88, -0.85)}, Left = {pos = V(-0.18, 1.03, -1.42)}}}), style = C3, dir = IO},
		{t = 1.2, pose = G},
	},
}

-- (2026-12-01, joueur : animations IMPRESSIONNANTES pour les edits TikTok, quitte à être plus longues)
-- Principes : anticipation marquée, exagération, gros arcs, temps suspendus, rotation complète du corps,
-- poses finales lisibles (silhouettes fortes).

-- pieds sous un corps en l'air : positions tournées avec le bassin, genoux ramenés (tuck)
local function airFeet(yaw, rootY, tuck)
	local r = CFrame.fromOrientation(0, math.rad(yaw), 0)
	local y = rootY - 3.0 + tuck
	return {
		Right = {pos = r * V(0.55, 0, 0.35) + V(0, y, 0), yaw = yaw},
		Left = {pos = r * V(-0.55, 0, -0.35) + V(0, y + 0.25, 0), yaw = yaw},
	}
end

-- GAUCHE (jab) : sec et rapide, l'épaule pousse, petit pas ; le poing droit protège le menton
local JAB_HIT = with(G, {
	Root = {pos = V(0, -0.5, -0.4), rot = V(0, -48, 0)},
	Waist = V(-16, -12, 0), Neck = V(-8, 58, 0),
	Hands = {Left = {pos = V(-0.08, 1.15, -3.2), elbow = V(-0.35, 1.0, -1.9), poleWeight = 0.1},
		Right = {pos = V(0.3, 0.98, -0.9)}},
	Feet = {Left = {pos = V(-0.55, -3.0, -1.25), yaw = -15}},
})
S.Clips.Jab = {
	priority = Enum.AnimationPriority.Action2, hit = 0.12,
	keys = {
		{t = 0, pose = G, style = C3, dir = IO},
		{t = 0.05, pose = with(G, {Root = {pos = V(0, -0.48, 0.08), rot = V(0, -30, 0)},
			Hands = {Left = {pos = V(-0.22, 1.02, -1.25)}}}), style = C3, dir = OUT},
		{t = 0.12, pose = JAB_HIT, style = C3, dir = OUT},
		{t = 0.17, pose = with(JAB_HIT, {Hands = {Left = {pos = V(-0.1, 1.13, -2.95)}}}), style = C3, dir = IO},
		{t = 0.34, pose = G},
	},
}

-- DROITE : lourde. Charge sur la jambe arrière, hanches puis épaules qui tournent à fond, grande fente,
-- talon arrière qui pivote, tête qui suit le coup ; le bras dépasse un peu la cible puis revient
local CROSS_HIT = with(G, {
	Root = {pos = V(0, -0.6, -0.65), rot = V(0, 22, 0)},
	Waist = V(-20, 18, 0), Neck = V(-6, -36, 0),
	Hands = {Right = {pos = V(0.0, 1.05, -3.3), elbow = V(0.4, 1.0, -1.9), poleWeight = 0.1},
		Left = {pos = V(-0.35, 0.95, -1.1), elbow = V(-0.7, 0.15, -0.6)}},
	Feet = {Left = {pos = V(-0.55, -3.0, -1.35), yaw = -10}, Right = {pos = V(0.8, -2.85, 0.85), yaw = 10}},
})
S.Clips.Cross = {
	priority = Enum.AnimationPriority.Action2, hit = 0.2,
	keys = {
		{t = 0, pose = G, style = C3, dir = IO},
		{t = 0.09, pose = with(G, {Root = {pos = V(0, -0.55, 0.2), rot = V(0, -46, 0)}, Waist = V(-8, -10, 0),
			Hands = {Right = {pos = V(0.45, 0.88, -0.55)}}}), style = C3, dir = Enum.PoseEasingDirection.In},
		{t = 0.2, pose = CROSS_HIT, style = C3, dir = OUT},
		{t = 0.27, pose = with(CROSS_HIT, {Root = {pos = V(0, -0.62, -0.7), rot = V(0, 28, 0)}, Hands = {Right = {pos = V(0.02, 1.03, -3.15)}}}), style = C3, dir = IO},
		{t = 0.55, pose = G},
	},
}

-- UPPERCUT SAUTÉ EN VRILLE : grosse plongée (le corps s'enroule), explosion vers le haut au contact (le poing
-- part du genou jusqu'au ciel), le corps décolle et fait un tour complet en montant, puis réception amortie
local UP_CROUCH = with(G, {
	Root = {pos = V(0, -1.15, 0.1), rot = V(0, -58, 0)},
	Waist = V(-26, -14, 10), Neck = V(4, 50, 0),
	Hands = {Right = {pos = V(0.65, -0.55, -0.55), elbow = V(0.95, -0.2, 0.0)},
		Left = {pos = V(-0.2, 1.0, -1.3)}},
	Feet = {Left = {pos = V(-0.6, -3.0, -0.95), yaw = -20}, Right = {pos = V(0.85, -3.0, 0.9), yaw = -55}},
})
local UP_HIT = with(G, {
	Root = {pos = V(0, 0.55, -0.35), rot = V(0, 40, 0)},
	Waist = V(10, 12, -6), Neck = V(14, -30, 0),
	Hands = {Right = {pos = V(0.0, 2.85, -1.0), elbow = V(0.2, 1.9, -0.85), poleWeight = 0.1},
		Left = {pos = V(-1.0, 0.3, 0.6), elbow = V(-1.0, 0.6, 0.1)}},
	Feet = {Left = {pos = V(-0.5, -2.6, -0.7), yaw = 0}, Right = {pos = V(0.6, -2.4, 0.6), yaw = 20}},
})
local function upAir(yaw, y, tuck)
	-- tout tourne avec le corps : poing droit tendu vers le ciel, bras gauche écarté pour l'équilibre
	local r = CFrame.fromOrientation(0, math.rad(yaw), 0)
	local function at(v) return r * v + V(0, y, -0.3) end
	return with(UP_HIT, {
		Root = {pos = V(0, y, -0.3), rot = V(0, yaw, 0)},
		Waist = V(6, 0, -4), Neck = V(10, 0, 0),
		Hands = {Right = {pos = at(V(0.55, 2.45, -0.3)), elbow = at(V(0.7, 1.7, -0.2)), poleWeight = 0.1},
			Left = {pos = at(V(-1.6, 1.0, 0.1)), elbow = at(V(-1.3, 1.5, 0.15)), poleWeight = 0.15}},
		Feet = airFeet(yaw, y, tuck),
	})
end
local UP_LAND = with(G, {
	Root = {pos = V(0, -1.0, 0.05), rot = V(0, 328, 0)},
	Waist = V(-20, -6, 0), Neck = V(-4, 38, 0),
	Hands = {Right = {pos = V(0.5, 0.6, -0.7)}, Left = {pos = V(-0.3, 0.8, -1.3)}},
})
S.Clips.Uppercut = {
	priority = Enum.AnimationPriority.Action2, hit = 0.42,
	keys = {
		{t = 0, pose = G, style = C3, dir = IO},
		{t = 0.2, pose = UP_CROUCH, style = C3, dir = Enum.PoseEasingDirection.In},
		{t = 0.42, pose = UP_HIT, style = C3, dir = OUT},
		{t = 0.53, pose = upAir(130, 1.6, 0.7), style = LIN},
		{t = 0.66, pose = upAir(245, 2.3, 1.0), style = C3, dir = OUT},
		{t = 0.8, pose = upAir(328, 1.5, 0.8), style = C3, dir = Enum.PoseEasingDirection.In},
		{t = 0.94, pose = UP_LAND, style = C3, dir = OUT},
		{t = 1.2, pose = with(G, {Root = {rot = V(0, 328, 0)}})},
	},
}

-- CHARGE façon lanceur (pendant que le sac flotte) : dos presque tourné au sac, genou avant levé,
-- poing droit armé loin derrière, bras gauche tendu qui vise ; le corps tremble de puissance
local CHARGE = with(G, {
	Root = {pos = V(0, -0.55, 0.55), rot = V(0, -92, 0)},
	Waist = V(-8, -16, 6), Neck = V(-4, 75, 0),
	Hands = {Right = {pos = V(1.35, 1.25, 1.1), elbow = V(1.2, 0.3, 0.6)},
		Left = {pos = V(-0.3, 1.45, -2.05), elbow = V(-0.55, 1.1, -1.4)}},
	Feet = {Left = {pos = V(-0.35, -2.45, -0.5), yaw = -60}, Right = {pos = V(0.75, -3.0, 0.95), yaw = -90}},
})
S.CHARGE = CHARGE
S.Clips.Charge = {
	loop = true, priority = Enum.AnimationPriority.Action2,
	-- respiration / tremblement : seul le corps bouge, les bras gardent la pose de base (LockArms)
	keys = {
		{t = 0, pose = CHARGE, style = C3, dir = IO},
		{t = 0.12, pose = with(CHARGE, {Root = {pos = V(0.03, -0.6, 0.57)}, LockArms = CHARGE}), style = C3, dir = IO},
		{t = 0.24, pose = with(CHARGE, {Root = {pos = V(-0.02, -0.57, 0.55)}, LockArms = CHARGE}), style = C3, dir = IO},
		{t = 0.7, pose = with(CHARGE, {Root = {pos = V(0, -0.65, 0.6), rot = V(0, -96, 0)}, LockArms = CHARGE}), style = C3, dir = IO},
		{t = 0.82, pose = with(CHARGE, {Root = {pos = V(0.03, -0.62, 0.6), rot = V(0, -95, 0)}, LockArms = CHARGE}), style = C3, dir = IO},
		{t = 1.4, pose = CHARGE},
	},
}

-- COUP FINAL : le pied avant se plante loin devant, tout le corps se déroule d'un coup (de -92° à +50°),
-- le bras part à fond et la jambe arrière décolle derrière dans l'élan ; pose de héros tenue
local FINAL_PLANT = with(CHARGE, {
	Root = {pos = V(0, -0.75, 0.1), rot = V(0, -80, 0)},
	Waist = V(-14, -20, 4), Neck = V(-4, 72, 0),
	Hands = {Right = {pos = V(1.45, 1.2, 1.25)}},
	Feet = {Left = {pos = V(-0.6, -3.0, -1.9), yaw = -20}, Right = {pos = V(0.75, -3.0, 0.95), yaw = -90}},
})
local FINAL_HIT = with(G, {
	Root = {pos = V(0, -0.5, -0.95), rot = V(0, 48, 0)},
	Waist = V(-16, 22, 0), Neck = V(-6, -50, 0),
	Hands = {Right = {pos = V(-0.05, 1.0, -4.0), elbow = V(0.2, 1.0, -2.8), poleWeight = 0.1},
		Left = {pos = V(-0.2, 0.9, -1.6), elbow = V(-0.75, 0.2, -1.2)}},
	Feet = {Left = {pos = V(-0.6, -3.0, -1.9), yaw = -5}, Right = {pos = V(0.75, -2.72, 0.75), yaw = 30}},
})
local FINAL_HOLD = with(FINAL_HIT, {
	Root = {pos = V(0, -0.55, -1.0), rot = V(0, 52, 0)},
	Hands = {Right = {pos = V(-0.05, 1.0, -4.05)}},
	Feet = {Right = {pos = V(0.8, -2.78, 0.8), yaw = 35}},
})
S.Clips.Final = {
	priority = Enum.AnimationPriority.Action3, hit = 0.55,
	keys = {
		{t = 0, pose = CHARGE, style = C3, dir = IO},
		{t = 0.3, pose = FINAL_PLANT, style = C3, dir = Enum.PoseEasingDirection.In},
		{t = 0.55, pose = FINAL_HIT, style = C3, dir = OUT},
		{t = 0.7, pose = with(FINAL_HIT, {Root = {pos = V(0, -0.52, -1.02), rot = V(0, 56, 0)}, Hands = {Right = {pos = V(-0.08, 1.02, -4.1)}}}), style = C3, dir = IO},
		{t = 1.3, pose = FINAL_HOLD},
	},
}
S.FINAL_HIT = FINAL_HIT

-- RETOUR EN GARDE : la jambe arrière revient au sol, le pied avant recule, garde
S.Clips.Recover = {
	priority = Enum.AnimationPriority.Action3,
	keys = {
		{t = 0, pose = FINAL_HOLD, style = C3, dir = IO},
		{t = 0.35, pose = with(G, {Root = {pos = V(0, -0.6, -0.6), rot = V(0, 0, 0)}, Feet = {Left = {pos = V(-0.6, -3.0, -1.5), yaw = -10}, Right = {pos = V(0.75, -3.0, 1.0), yaw = -20}}}), style = C3, dir = IO},
		{t = 0.8, pose = G},
	},
}

return S

--[[
	CharacterAnimSpecs : animations du personnage HORS coup de poing (images clés, lues par PunchAnimAuthoring).
	Clips partiels : `joints` = articulations animées ; les autres reçoivent un poids 0 (la locomotion continue).
]]
local S = require(script.Parent.PunchAnimSpecs)
local V = Vector3.new
local with = S.with
local C3, IO = Enum.PoseEasingStyle.Cubic, Enum.PoseEasingDirection.InOut
local OUT, IN = Enum.PoseEasingDirection.Out, Enum.PoseEasingDirection.In
local ARMS = {"RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist"}

local X = {}

-- pose debout neutre (bras le long du corps)
local STAND = {
	Root = {pos = V(0, 0, 0), rot = V(0, 0, 0)},
	Hands = {Right = {pos = V(1.45, -0.85, 0.05), elbow = V(1.45, 0.1, 0.1)},
		Left = {pos = V(-1.45, -0.85, 0.05), elbow = V(-1.45, 0.1, 0.1)}},
	Feet = {Right = {pos = V(0.5, -3.0, 0), yaw = 0}, Left = {pos = V(-0.5, -3.0, 0), yaw = 0}},
}
X.STAND = STAND

-- CURL D'HALTÈRES (boucle, bras seulement) : coudes collés au corps, un bras monte pendant que l'autre descend
local R_DOWN = {pos = V(1.15, -0.75, -0.3), elbow = V(1.2, 0.15, 0.15)}
local R_UP = {pos = V(1.0, 0.95, -0.45), elbow = V(1.2, 0.15, 0.15)}
local L_DOWN = {pos = V(-1.15, -0.75, -0.3), elbow = V(-1.2, 0.15, 0.15)}
local L_UP = {pos = V(-1.0, 0.95, -0.45), elbow = V(-1.2, 0.15, 0.15)}
local CURL_A = with(STAND, {Hands = {Right = R_UP, Left = L_DOWN}})
local CURL_B = with(STAND, {Hands = {Right = R_DOWN, Left = L_UP}})
X.Training = {
	loop = true, priority = Enum.AnimationPriority.Action, joints = ARMS,
	keys = {
		{t = 0, pose = CURL_A, style = C3, dir = IO},
		{t = 0.5, pose = CURL_B, style = C3, dir = IO},
		{t = 1.0, pose = CURL_A},
	},
}

-- OBJET TENU À DEUX MAINS devant la poitrine (boucle, bras seulement, légère respiration)
local HOLD = with(STAND, {Hands = {Right = {pos = V(0.5, 0.15, -1.3), elbow = V(1.1, -0.2, -0.4)},
	Left = {pos = V(-0.5, 0.15, -1.3), elbow = V(-1.1, -0.2, -0.4)}}})
local HOLD_UP = with(HOLD, {Hands = {Right = {pos = V(0.5, 0.22, -1.32)}, Left = {pos = V(-0.5, 0.22, -1.32)}}})
X.HOLD = HOLD
X.Hold = {
	loop = true, priority = Enum.AnimationPriority.Action, joints = ARMS,
	keys = {
		{t = 0, pose = HOLD, style = C3, dir = IO},
		{t = 1.1, pose = HOLD_UP, style = C3, dir = IO},
		{t = 2.2, pose = HOLD},
	},
}

-- INCLINAISONS dans les virages (buste et tête seulement, mélangées à la marche / course)
local function lean(side)
	local p = with(STAND, {Waist = V(-4, 6 * side, 12 * side), Neck = V(0, -3 * side, -7 * side)})
	return {
		loop = true, priority = Enum.AnimationPriority.Movement, joints = {"Waist", "Neck"},
		keys = {{t = 0, pose = p, style = C3, dir = IO}, {t = 1, pose = p}},
	}
end
X.LeanLeft = lean(1)
X.LeanRight = lean(-1)

-- RÉCEPTION LOURDE (corps entier, courte) : amorti profond puis retour
local LAND_DOWN = with(STAND, {
	Root = {pos = V(0, -1.05, 0.1), rot = V(0, 0, 0)},
	Waist = V(-22, 0, 0), Neck = V(12, 0, 0),
	Hands = {Right = {pos = V(1.35, -1.2, -0.7), elbow = V(1.5, -0.3, -0.1)},
		Left = {pos = V(-1.35, -1.2, -0.7), elbow = V(-1.5, -0.3, -0.1)}},
})
X.LandHeavy = {
	priority = Enum.AnimationPriority.Action2,
	keys = {
		{t = 0, pose = STAND, style = C3, dir = OUT},
		{t = 0.09, pose = LAND_DOWN, style = C3, dir = IO},
		{t = 0.5, pose = STAND},
	},
}

-- INTRO DE LA FRAPPE CHANCEUSE (1,4 s) : il se ramasse, tourne sur lui-même avec un petit bond poing armé,
-- retombe et fait une pose de puissance (bras pliés, poings serrés), puis se remet en garde
local G = S.GUARD
local function spin(yaw, y)
	local r = CFrame.fromOrientation(0, math.rad(yaw), 0)
	local function at(v) return r * v + V(0, y, 0) end
	return with(G, {
		Root = {pos = V(0, y, 0), rot = V(0, yaw, 0)},
		Waist = V(-6, 0, 0), Neck = V(0, 0, 0),
		Hands = {Right = {pos = at(V(0.6, 0.95, 0.3)), elbow = at(V(0.95, 0.2, 0.4)), poleWeight = 0.1},
			Left = {pos = at(V(-0.25, 1.05, -1.1)), elbow = at(V(-0.6, 0.3, -0.7)), poleWeight = 0.1}},
		Feet = {Right = {pos = at(V(0.55, -3.0 - y + 0.35 * math.min(y, 1), 0.3)), yaw = yaw},
			Left = {pos = at(V(-0.55, -3.0 - y + 0.35 * math.min(y, 1), -0.3)), yaw = yaw}},
	})
end
local FLEX = with(G, {
	Root = {pos = V(0, -0.5, 0.05), rot = V(0, -15, 0)},
	Waist = V(-4, -4, 0), Neck = V(-4, 18, 0),
	Hands = {Right = {pos = V(1.25, 1.25, -0.35), elbow = V(1.75, 0.6, 0.0)},
		Left = {pos = V(-1.25, 1.25, -0.35), elbow = V(-1.75, 0.6, 0.0)}},
})
X.LuckyIntro = {
	priority = Enum.AnimationPriority.Action2,
	keys = {
		{t = 0, pose = G, style = C3, dir = IO},
		{t = 0.22, pose = with(G, {Root = {pos = V(0, -0.85, 0.1), rot = V(0, -62, 0)}, Waist = V(-18, -10, 0)}), style = C3, dir = IN},
		{t = 0.42, pose = spin(58, 0.45), style = Enum.PoseEasingStyle.Linear},
		{t = 0.6, pose = spin(178, 0.7), style = Enum.PoseEasingStyle.Linear},
		{t = 0.78, pose = spin(298, 0.4), style = C3, dir = OUT},
		{t = 0.92, pose = with(G, {Root = {pos = V(0, -0.8, 0.05), rot = V(0, 328, 0)}}), style = C3, dir = OUT},
		{t = 1.12, pose = FLEX, style = C3, dir = IO},
		{t = 1.4, pose = G},
	},
}

return X

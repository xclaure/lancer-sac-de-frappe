--[[
	AnimationPriorities : ordre des couches d'animation du framework (une seule source de vérité).
	Roblox mélange les pistes par priorité : une couche haute masque les couches basses au prorata de son poids.
	ATTENTION : Enum.AnimationPriority.Core vaut 1000 mais c'est la priorité la PLUS BASSE -> utiliser Rank().
]]
local P = Enum.AnimationPriority

local AnimationPriorities = {
	Mood = P.Core,         -- expressions du visage
	Idle = P.Idle,         -- respiration, variantes d'attente
	Locomotion = P.Movement, -- marche, course, saut, chute, escalade, nage
	Lean = P.Movement,     -- inclinaisons (virages), mélangées avec la locomotion
	Hold = P.Action,       -- objet tenu (bras seulement, compatible avec la marche)
	Emote = P.Action,      -- émotes (interrompues par le mouvement)
	Training = P.Action,   -- haltères
	Reaction = P.Action2,  -- réactions courtes (réception lourde...)
	Combat = P.Action2,    -- combo de coups
	Finisher = P.Action3,  -- coup final
	Override = P.Action4,  -- réservé
}

local RANK = {
	[P.Core] = 0, [P.Idle] = 1, [P.Movement] = 2, [P.Action] = 3,
	[P.Action2] = 4, [P.Action3] = 5, [P.Action4] = 6,
}

-- rang réel d'une priorité (comparable avec < >)
function AnimationPriorities.Rank(priority)
	return RANK[priority] or 0
end

return AnimationPriorities

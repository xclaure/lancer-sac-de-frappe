--[[
	PunchAnimations : BIBLIOTHÈQUE des animations du coup de poing (données uniquement, aucun déclenchement ici).

	Pour remplacer / améliorer une animation (créée dans l'Animation Editor, Moon Animator ou le générateur) :
	  1. publie-la (R15) sur le compte du créateur du jeu ;
	  2. remplace son Id ci-dessous ;
	  3. règle Start / Stop (extrait à jouer, en secondes dans le clip ; 0 / Length pour un clip dédié)
	     et Hit (instant du contact dans le clip ; si le clip a un marqueur "Hit", mets son temps ici) ;
	  4. les pas et fentes du clip (translation du bassin) sont conservés ; le contrôleur ajoute seulement
	     l'avancée de la course d'élan (PA.Run).
	Le calendrier du jeu (instants des coups, arrivée de la jauge, durée du coup final) est CALCULÉ à partir
	de ces données : serveur, caméra et sac restent synchronisés sans toucher à leur code.

	Priorités : Movement (course) < Action (garde) < Action2 (coups, charge) < Action3 (coup final, retour).
	Tout est joué à vitesse naturelle par l'Animator, avec des fondus (Fade) entre les phases.
]]

local PA = {}

-- Clips créés dans Blender (blender/build_punch_anims.py : courbes Back pour les coups, Quint pour l'anticipation,
-- follow-through après chaque coup, marqueur "Hit" à l'impact), un jeu R15 (Id) et un jeu R6 simplifié (R6Id).
-- Le rig n'est jamais forcé : AnimationController lit Humanoid.RigType au chargement.
local function rbx(id) return "rbxassetid://" .. id end
PA.Clips = {
	-- approche : marche native de Roblox ; sa vitesse de lecture suit la vitesse réelle du corps
	Run = {Id = rbx(913402848), R6Id = rbx(180426354), Looped = true, Priority = Enum.AnimationPriority.Movement, Fade = 0.15,
		StudsPerSecond = 8},
	-- préparation : remonte les gants, secoue la tête, roule le cou
	Prep = {Id = rbx(75832359119748), R6Id = rbx(123452247371253), Start = 0, Stop = 1.5, HoldAtEnd = true, Priority = Enum.AnimationPriority.Action, Fade = 0.2},
	-- garde en boucle, rebond sur les pieds
	Guard = {Id = rbx(137539462765246), R6Id = rbx(94948462956961), Looped = true, Priority = Enum.AnimationPriority.Action, Fade = 0.2},
	Jab = {Id = rbx(84604514658308), R6Id = rbx(108780322850807), Start = 0, Stop = 0.55, Hit = 0.25, Priority = Enum.AnimationPriority.Action2, Fade = 0.08},
	-- double gauche : même clip que Jab, piste séparée (enchaînement sans coupure)
	Jab2 = {Id = rbx(84604514658308), R6Id = rbx(108780322850807), Start = 0, Stop = 0.55, Hit = 0.25, Priority = Enum.AnimationPriority.Action2, Fade = 0.06},
	Uppercut = {Id = rbx(123186815109062), R6Id = rbx(83611692684718), Start = 0, Stop = 0.8, Hit = 0.33, Priority = Enum.AnimationPriority.Action2, Fade = 0.1},
	-- armé pendant l'envol du sac : boucle de respiration
	Charge = {Id = rbx(110516587170253), R6Id = rbx(94693123005831), Looped = true, Priority = Enum.AnimationPriority.Action2, Fade = 0.2},
	-- coup final : l'impact (Hit) arrive quand le sac retombe à hauteur du poing ; le poing reste tendu
	Final = {Id = rbx(78352282518543), R6Id = rbx(98803777225620), Start = 0, Stop = 1.3, Hit = 0.45, HoldAtEnd = true, Priority = Enum.AnimationPriority.Action3, Fade = 0.12},
	Recover = {Id = rbx(122928717579693), R6Id = rbx(109506143487892), Start = 0, Stop = 0.8, HoldAtEnd = true, Priority = Enum.AnimationPriority.Action3, Fade = 0.15},
	-- frappe chanceuse (intro) : pas encore de clip dédié -> garde
	LuckyIntro = nil,
}

-- Le calendrier de la séquence (approche, préparation, garde, impacts, coup final) vient de SequenceConfig.
local Seq = require(script.Parent:WaitForChild("SequenceConfig"))
PA.Seq = Seq

-- approche : le personnage recule physiquement de Distance studs puis marche (Humanoid:MoveTo) jusqu'au
-- point de frappe ; la locomotion joue la marche à la bonne vitesse.
PA.Run = {
	Distance = Seq.Approach.Distance,
	Speed = Seq.Approach.Distance / Seq.Approach.Duration,
	Duration = Seq.Approach.Duration,
	From = -Seq.Approach.Distance, To = 0,
}

-- position (avance, studs) du corps pendant la course : rapide au départ puis freine
function PA.RunOffset(t)
	local k = math.clamp(t / PA.Run.Duration, 0, 1)
	return PA.Run.To + (PA.Run.From - PA.Run.To) * (1 - k) ^ 2
end
-- vitesse (studs/s) du corps pendant la course
function PA.RunSpeed(t)
	local k = math.clamp(t / PA.Run.Duration, 0, 1)
	return 2 * (PA.Run.To - PA.Run.From) * (1 - k) / PA.Run.Duration
end

-- CALENDRIER calculé (temps depuis le début de la séquence)
local function buildTimeline()
	local tl = {Hits = {}, Steps = {}}
	for i, step in ipairs(Seq.Hits) do
		local clip = PA.Clips[step.Clip]
		local start = step.HitT - (clip.Hit - clip.Start) -- le clip démarre pour que son impact tombe sur HitT
		tl.Hits[i] = step.HitT
		tl.Steps[i] = {Clip = step.Clip, StartT = start, HitT = step.HitT}
	end
	local up = PA.Clips[Seq.Hits[#Seq.Hits].Clip]
	tl.ChargeT = tl.Steps[#tl.Steps].StartT + (up.Stop - up.Start) -- fin de l'uppercut -> charge
	tl.GaugeDelay = Seq.FinalStart -- début du coup final (le sac redescend)
	tl.Windup = PA.Clips.Final.Hit - PA.Clips.Final.Start -- du clic à l'impact final
	tl.RecoverTime = PA.Clips.Recover.Stop - PA.Clips.Recover.Start
	return tl
end
PA.Timeline = buildTimeline()

-- Quel clip doit jouer, et à quel endroit du clip, à l'instant t de la phase ?
-- phase = attribut ArmPhase ("luckyspin", "combo", "throw"), hold = durée où le poing reste tendu.
-- Renvoie nom du clip, temps attendu dans le clip, temps écoulé depuis le début de cette étape.
function PA.Sample(phase, t, hold)
	local tl = PA.Timeline
	if phase == "luckyspin" then
		local c = PA.Clips.LuckyIntro and "LuckyIntro" or "Guard"
		return c, nil, t
	elseif phase == "combo" then
		if t < PA.Run.Duration then
			return nil -- approche : vraie marche, jouée par la locomotion
		elseif t < Seq.PrepEnd and t < tl.Steps[1].StartT then
			return "Prep", t - PA.Run.Duration, t - PA.Run.Duration -- préparation (gants, tête, cou)
		end
		for i = #tl.Steps, 1, -1 do
			local s = tl.Steps[i]
			if t >= s.StartT then
				if i == #tl.Steps and t >= tl.ChargeT then
					return "Charge", nil, t - tl.ChargeT
				end
				local clip = PA.Clips[s.Clip]
				return s.Clip, clip.Start + (t - s.StartT), t - s.StartT
			end
		end
		return "Guard", nil, t
	elseif phase == "throw" then
		if t < tl.Windup + (hold or 0.3) then
			return "Final", PA.Clips.Final.Start + t, t
		end
		local r = t - tl.Windup - (hold or 0.3)
		if r < tl.RecoverTime then
			return "Recover", PA.Clips.Recover.Start + r, r
		end
	end
	return nil
end

return PA

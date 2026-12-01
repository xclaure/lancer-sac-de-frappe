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

PA.RigType = Enum.HumanoidRigType.R15 -- le jeu force le R15 (Paramètres du jeu > Avatar)

-- Animations créées image clé par image clé (outil ServerStorage.PunchAnimAuthoring + données
-- ServerStorage.PunchAnimSpecs, sources dans ServerStorage.PunchAnimationSources), publiées sur le compte du créateur.
PA.Clips = {
	-- course d'élan : l'animation de course native de Roblox (R15). Sa vitesse de lecture suit la vitesse
	-- réelle du corps (StudsPerSecond à vitesse 1) pour que les pieds ne glissent pas.
	Run = {Id = "rbxassetid://913376220", Looped = true, Priority = Enum.AnimationPriority.Movement, Fade = 0.15,
		StudsPerSecond = 16},
	-- garde en boucle (le clip boucle tout seul)
	Guard = {Id = "rbxassetid://95427849531736", Looped = true, Priority = Enum.AnimationPriority.Action, Fade = 0.2},
	Jab = {Id = "rbxassetid://138543479981094", Start = 0, Stop = 0.34, Hit = 0.12, Priority = Enum.AnimationPriority.Action2, Fade = 0.08},
	Cross = {Id = "rbxassetid://115238251110054", Start = 0, Stop = 0.55, Hit = 0.2, Priority = Enum.AnimationPriority.Action2, Fade = 0.08},
	Uppercut = {Id = "rbxassetid://131766985855827", Start = 0, Stop = 1.2, Hit = 0.42, Priority = Enum.AnimationPriority.Action2, Fade = 0.1},
	-- armé pendant la jauge (le sac flotte) : boucle de respiration
	Charge = {Id = "rbxassetid://132861748983696", Looped = true, Priority = Enum.AnimationPriority.Action2, Fade = 0.2},
	-- coup final : l'impact (Hit) arrive pile quand le sac retombe à hauteur du poing ; le poing reste tendu
	Final = {Id = "rbxassetid://99507017332514", Start = 0, Stop = 1.3, Hit = 0.55, HoldAtEnd = true, Priority = Enum.AnimationPriority.Action3, Fade = 0.12},
	Recover = {Id = "rbxassetid://103903533869863", Start = 0, Stop = 0.8, HoldAtEnd = true, Priority = Enum.AnimationPriority.Action3, Fade = 0.15},
	-- double gauche : même clip que Jab, piste séparée (enchaînement sans coupure)
	Jab2 = {Id = "rbxassetid://138543479981094", Start = 0, Stop = 0.34, Hit = 0.12, Priority = Enum.AnimationPriority.Action2, Fade = 0.06},
	-- frappe chanceuse (intro) : pas encore de clip dédié -> garde
	LuckyIntro = nil,
}

-- enchaînement du combo (après la course) : coups et écart entre deux impacts (s)
PA.Combo = {
	{Clip = "Jab", Gap = 0.2}, -- impact 0,2 s après la fin de la course
	{Clip = "Jab2", Gap = 0.24}, -- double gauche
	{Clip = "Cross", Gap = 0.32},
	{Clip = "Uppercut", Gap = 0.55}, -- uppercut sauté en vrille, démarre après l'impact de la droite
}

PA.Run = {
	-- VRAIE course d'élan : le personnage recule physiquement de Distance studs puis court (Humanoid:MoveTo) à
	-- Speed studs/s jusqu'au point de frappe ; la locomotion joue la course native à la bonne vitesse.
	Distance = 8,
	Speed = 16,
	Duration = 0.55, -- Distance / Speed + marge d'arrivée
	From = -8, To = 0, -- (compatibilité : avancée visuelle négligeable, plus utilisée pour déplacer le corps)
}
PA.JuggleRise = 0.75 -- l'uppercut fait monter le sac pendant ce temps ; la jauge arrive au sommet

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
	local hit = PA.Run.Duration
	for i, step in ipairs(PA.Combo) do
		local clip = PA.Clips[step.Clip]
		hit += step.Gap
		local start = hit - (clip.Hit - clip.Start) -- le clip démarre pour que son impact tombe sur `hit`
		tl.Hits[i] = hit
		tl.Steps[i] = {Clip = step.Clip, StartT = start, HitT = hit}
	end
	local up = PA.Clips[PA.Combo[#PA.Combo].Clip]
	tl.ChargeT = tl.Steps[#tl.Steps].StartT + (up.Stop - up.Start) -- fin de l'uppercut -> charge
	tl.GaugeDelay = hit + PA.JuggleRise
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
		if t < tl.Steps[1].StartT and t < PA.Run.Duration then
			return nil -- course d'élan : vraie course, jouée par la locomotion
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

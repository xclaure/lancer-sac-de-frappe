--[[
	AnimationLibrary : TOUTES les animations du personnage (données uniquement).
	Remplacer une animation = changer son Id ici (publiée sur le compte du créateur du jeu, rig R15).
	Une entrée sans Id (nil) est ignorée proprement par le contrôleur (jamais d'Id inventé).

	Champs : Id | Variants = {{Id, Weight}}, Priority, Looped, Group, Markers = {"Hit"}, Fade
	Groupes : Locomotion, Lean, Mood, Emote, Tool, Hold, Training, Reaction, Punch

	Locomotion / émotes / outils / humeur : animations NATIVES de Roblox (Id relevés dans le script Animate
	par défaut du jeu). Coup de poing : clips créés image clé par image clé (ReplicatedStorage.PunchAnimations).
]]
local AP = require(script.Parent.AnimationPriorities)
local PunchAnimations = require(script.Parent.Parent:WaitForChild("PunchAnimations"))

local function rbx(id) return "rbxassetid://" .. id end

local L = {}

-- LOCOMOTION (natives Roblox)
L.Idle = {Variants = {{Id = rbx(507766388), Weight = 9}, {Id = rbx(507766666), Weight = 1}}, Priority = AP.Idle, Looped = true, Group = "Locomotion"}
-- R6Id : version R6 (animations natives R6 de Roblox), choisie à l'exécution selon Humanoid.RigType
L.Idle.R6Id = rbx(180435571)
L.Walk = {Id = rbx(913402848), R6Id = rbx(180426354), Priority = AP.Locomotion, Looped = true, Group = "Locomotion"}
L.Run = {Id = rbx(913376220), R6Id = rbx(132554555853488), Priority = AP.Locomotion, Looped = true, Group = "Locomotion"}
L.Jump = {Id = rbx(507765000), R6Id = rbx(125750702), Priority = AP.Locomotion, Looped = false, Group = "Locomotion"}
L.Fall = {Id = rbx(507767968), R6Id = rbx(180436148), Priority = AP.Locomotion, Looped = true, Group = "Locomotion"}
L.Climb = {Id = rbx(507765644), R6Id = rbx(180436334), Priority = AP.Locomotion, Looped = true, Group = "Locomotion"}
L.Swim = {Id = rbx(913384386), Priority = AP.Locomotion, Looped = true, Group = "Locomotion"}
L.SwimIdle = {Id = rbx(913389285), Priority = AP.Locomotion, Looped = true, Group = "Locomotion"}
L.Sit = {Id = rbx(2506281703), Priority = AP.Locomotion, Looped = true, Group = "Locomotion"}

-- INCLINAISONS dans les virages (buste seulement, mélangées à la locomotion) : clips du jeu
L.LeanLeft = {Id = rbx(119708042881769), Priority = AP.Lean, Looped = true, Group = "Lean"}
L.LeanRight = {Id = rbx(85169992816630), Priority = AP.Lean, Looped = true, Group = "Lean"}

-- HUMEUR (visage, natif)
L.Mood = {Id = rbx(14618196485), Priority = AP.Mood, Looped = true, Group = "Mood"}

-- ÉMOTES (natives ; /e nom dans le chat ou roue d'émotes)
L.wave = {Id = rbx(507770239), Priority = AP.Emote, Looped = false, Group = "Emote"}
L.point = {Id = rbx(507770453), Priority = AP.Emote, Looped = false, Group = "Emote"}
L.cheer = {Id = rbx(507770677), Priority = AP.Emote, Looped = false, Group = "Emote"}
L.laugh = {Id = rbx(507770818), Priority = AP.Emote, Looped = false, Group = "Emote"}
L.dance = {Variants = {{Id = rbx(507771019), Weight = 10}, {Id = rbx(507771955), Weight = 10}, {Id = rbx(507772104), Weight = 10}}, Priority = AP.Emote, Looped = true, Group = "Emote"}
L.dance2 = {Variants = {{Id = rbx(507776043), Weight = 10}, {Id = rbx(507776720), Weight = 10}, {Id = rbx(507776879), Weight = 10}}, Priority = AP.Emote, Looped = true, Group = "Emote"}
L.dance3 = {Variants = {{Id = rbx(507777268), Weight = 10}, {Id = rbx(507777451), Weight = 10}, {Id = rbx(507777623), Weight = 10}}, Priority = AP.Emote, Looped = true, Group = "Emote"}

-- OUTILS (natifs)
L.ToolNone = {Id = rbx(507768375), Priority = AP.Idle, Looped = true, Group = "Tool"}
L.ToolSlash = {Id = rbx(522635514), Priority = AP.Emote, Looped = false, Group = "Tool"}
L.ToolLunge = {Id = rbx(522638767), Priority = AP.Emote, Looped = false, Group = "Tool"}

-- ACTIONS DU JEU (clips du jeu)
L.Hold = {Id = rbx(75108369430543), R6Id = rbx(81912092406313), Priority = AP.Hold, Looped = true, Group = "Hold"}         -- objet tenu à deux mains (bras)
L.Training = {Id = rbx(114456805912568), R6Id = rbx(70992353855233), Priority = AP.Training, Looped = true, Group = "Training"} -- curl d'haltères
L.LuckyIntro = {Id = rbx(111429594948521), Priority = AP.Combat, Looped = false, Group = "Punch"}   -- intro de la frappe chanceuse

-- RÉACTIONS (clips du jeu)
L.LandHeavy = {Id = rbx(100393212848649), Priority = AP.Reaction, Looped = false, Group = "Reaction"}

-- COUP DE POING : clips définis dans PunchAnimations, préfixés "Punch."
for name, clip in pairs(PunchAnimations.Clips) do
	L["Punch." .. name] = {
		Id = clip.Id, R6Id = clip.R6Id, Priority = clip.Priority, Looped = clip.Looped == true and clip.Start == nil,
		Group = "Punch", Markers = clip.Hit and {"Hit"} or nil, Fade = clip.Fade,
		Segment = clip, -- infos d'extrait (Start/Stop/Hit/HoldAtEnd...) pour l'ActionController
	}
end

local AnimationLibrary = {Clips = L}

function AnimationLibrary.Get(name)
	return L[name]
end

-- branche un clip publié plus tard (sans toucher au code)
function AnimationLibrary.SetId(name, id)
	if L[name] then L[name].Id = id end
end

return AnimationLibrary

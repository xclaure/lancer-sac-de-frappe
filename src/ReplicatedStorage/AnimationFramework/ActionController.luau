--[[
	ActionController : actions du personnage, avec gestion des interruptions.
	  1. SÉQUENCE DE COUP (attribut ArmPhase validé par le serveur) : PunchAnimations.Sample donne le clip et le
	     temps attendus ; on enchaîne les clips avec des fondus, on recale seulement en cas de dérive (> tolérance),
	     on gère extraits en boucle / maintien sur la dernière image. Elle interrompt toute autre action.
	  2. ENTRAÎNEMENT (ArmPhase "train") : clip Training en boucle, cadence = période de répétition de l'haltère.
	  3. OBJET TENU (HeldItem) : clip Hold (bras), compatible avec la locomotion (joué en même temps).
	  4. ÉMOTES : PlayEmote (roue d'émotes / chat). Interrompues par le mouvement ou une action.
]]
local Config = require(script.Parent.AnimationConfig)
local Library = require(script.Parent.AnimationLibrary)
local PunchAnimations = require(script.Parent.Parent:WaitForChild("PunchAnimations"))

local ActionController = {}
ActionController.__index = ActionController

local PUNCH_PHASES = {combo = true, throw = true, luckyspin = true, cancel = true}

function ActionController.new(anim, state)
	local self = setmetatable({
		Anim = anim,
		State = state,
		PunchCurrent = nil, -- nom du clip de coup en cours ("Punch.Jab"...)
		Emote = nil,
	}, ActionController)
	anim:PreloadGroup("Punch")
	anim:Load("Training")
	anim:Load("Hold")
	return self
end

-- ÉMOTES ------------------------------------------------------------------------------------------------
-- name = nom d'émote de la bibliothèque ("wave", "dance"...) ou Animation (roue d'émotes)
function ActionController:PlayEmote(emote)
	local s = self.State
	if s.Action or s.Locomotion ~= "Idle" then return false end
	local a = self.Anim
	self:StopEmote(0.1)
	if typeof(emote) == "Instance" and emote:IsA("Animation") then
		local ok, track = pcall(function() return a.Animator:LoadAnimation(emote) end)
		if not ok or not track then return false end
		track.Priority = Enum.AnimationPriority.Action
		track:Play(0.1)
		self.Emote = {Track = track}
		return true, track
	end
	local def = Library.Get(emote)
	if not def or def.Group ~= "Emote" then return false end
	local track = a:Play(emote, {Fade = 0.1, Restart = true})
	if track then
		self.Emote = {Name = emote}
		return true, track
	end
	return false
end

function ActionController:StopEmote(fade)
	local e = self.Emote
	if not e then return end
	if e.Track then e.Track:Stop(fade or 0.2) e.Track:Destroy() end
	if e.Name then self.Anim:Stop(e.Name, fade or 0.2) end
	self.Emote = nil
end

-- SÉQUENCE DE COUP --------------------------------------------------------------------------------------
function ActionController:_punch(phase, t, hold)
	local a = self.Anim
	local name, clipTime
	if PUNCH_PHASES[phase] then
		name, clipTime = PunchAnimations.Sample(phase, t, hold)
	end
	local full = name and ("Punch." .. name) or nil
	if phase == "luckyspin" and a:Has("LuckyIntro") then
		full, clipTime = "LuckyIntro", t
	end
	if not full then
		if self.PunchCurrent then
			a:StopGroup("Punch", 0.3)
			self.PunchCurrent = nil
		end
		return false
	end
	local def = Library.Get(full)
	local seg = def and def.Segment or {}
	if full ~= self.PunchCurrent then
		-- nouvelle étape : fondu depuis la précédente
		local fade = (def and def.Fade) or 0.15
		a:StopGroup("Punch", fade, full)
		local track = a:Play(full, {Fade = fade, Restart = true, TimePosition = clipTime or seg.Start})
		if not track then return false end
		self.PunchCurrent = full
		return true
	end
	local track = a:Get(full)
	if not track then
		a:Play(full, {Fade = 0.1, Restart = true, TimePosition = clipTime or seg.Start})
		return true
	end
	if name == "Run" then
		-- course d'élan : la foulée suit la vitesse du corps (pieds qui ne glissent pas)
		track:AdjustSpeed(math.max(PunchAnimations.RunSpeed(t), 3) / (seg.StudsPerSecond or Config.RunAnimSpeed))
		return true
	end
	if not seg.Start then return true end -- clip qui boucle librement (garde, charge)
	local pos = track.TimePosition
	if seg.HoldAtEnd and ((clipTime and clipTime >= seg.Stop) or pos >= seg.Stop) then
		if track.Speed ~= 0 then track:AdjustSpeed(0) end
		if math.abs(pos - seg.Stop) > 0.02 then track.TimePosition = seg.Stop end
		return true
	end
	if track.Speed == 0 then track:AdjustSpeed(1) end
	if clipTime and math.abs(pos - clipTime) > Config.ActionResyncTolerance then
		track.TimePosition = math.clamp(clipTime, 0, track.Length - 0.01) -- recalage sur le calendrier serveur
	elseif not seg.HoldAtEnd and pos >= seg.Stop then
		track:AdjustSpeed(0) -- fin de l'extrait : l'étape suivante prend le relais par fondu
	end
	return true
end

function ActionController:Update(dt)
	local s, a = self.State, self.Anim
	local phase = s.Action
	-- 1. coup (prioritaire, interrompt le reste)
	local punching = self:_punch(phase, s.ActionTime, s.ActionHold)
	if punching or PUNCH_PHASES[phase] then
		self:StopEmote(0.1)
		a:Stop("Training", 0.2)
		a:Stop("Hold", 0.2)
		return
	end
	-- 2. entraînement
	if phase == "train" then
		self:StopEmote(0.1)
		local track = a:Play("Training", {Fade = 0.15})
		if track and track.Length > 0 and s.RepPeriod and s.RepPeriod > 0 then
			track:AdjustSpeed(track.Length / s.RepPeriod) -- un cycle de curl = une répétition
		end
	else
		a:Stop("Training", 0.2)
	end
	-- 3. objet tenu (en même temps que la marche)
	if s.Holding and phase == nil then
		a:Play("Hold", {Fade = 0.2})
	else
		a:Stop("Hold", 0.2)
	end
	-- 4. émote interrompue par le mouvement ou une action
	if self.Emote and (phase ~= nil or s.Speed > Config.EmoteStopSpeed or s.Locomotion ~= "Idle") then
		self:StopEmote(0.2)
	end
end

return ActionController

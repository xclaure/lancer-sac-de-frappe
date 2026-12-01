--[[
	LocomotionController : déplacements du personnage (remplace le script Animate natif sans en perdre les
	fonctions). Idle avec variantes, mélange idle / marche / course piloté par la vitesse LISSÉE (accélération et
	décélération progressives), vitesse de lecture égale à la vitesse réelle (pieds qui ne glissent pas), saut,
	chute, escalade, nage, assis, outil, inclinaisons dans les virages (clips Lean, si publiés).
	Toutes les poses viennent des animations ; ce module ne règle que poids, vitesses et transitions.
]]
local Config = require(script.Parent.AnimationConfig)

local LocomotionController = {}
LocomotionController.__index = LocomotionController

function LocomotionController.new(anim, state)
	local self = setmetatable({
		Anim = anim,
		State = state,
		Mode = nil,       -- "Ground" | "Jump" | "Fall" | "Climb" | "Swim" | "Sit" | "Dead"
		Lean = 0,
		JumpTime = 0,
		NextIdleVariant = os.clock() + 8,
	}, LocomotionController)
	anim:PreloadGroup("Locomotion")
	anim:PreloadGroup("Lean")
	-- (l'humeur du visage est jouée par Roblox lui-même via Animate.mood : pas de doublon ici)
	return self
end

local function clamp01(x) return math.clamp(x, 0, 1) end

function LocomotionController:_enterMode(mode)
	if self.Mode == mode then return end
	local a = self.Anim
	self.Mode = mode
	if mode ~= "Ground" then
		for _, n in ipairs({"Idle", "Walk", "Run"}) do a:Stop(n, Config.FadeLocomotion) end
	end
	for _, n in ipairs({"Jump", "Fall", "Climb", "Swim", "SwimIdle", "Sit"}) do
		if not (mode == "Swim" and (n == "Swim" or n == "SwimIdle")) and n ~= mode then
			a:Stop(n, mode == "Ground" and 0.15 or Config.FallFade)
		end
	end
	if mode == "Jump" then
		self.JumpTime = os.clock()
		a:Play("Jump", {Fade = Config.JumpFade, Restart = true})
	elseif mode == "Fall" then
		a:Play("Fall", {Fade = Config.FallFade})
	elseif mode == "Climb" then
		a:Play("Climb", {Fade = 0.1})
	elseif mode == "Sit" then
		a:Play("Sit", {Fade = 0.5})
	end
end

function LocomotionController:Update(dt)
	local s, a = self.State, self.Anim
	local loco = s.Locomotion
	if loco == "Dead" then
		self:_enterMode("Dead")
		return
	end
	if loco == "Jump" then
		self:_enterMode("Jump")
		if os.clock() - self.JumpTime > Config.JumpToFall then self:_enterMode("Fall") end
	elseif loco == "Fall" then
		if self.Mode ~= "Jump" or os.clock() - self.JumpTime > Config.JumpToFall then
			self:_enterMode("Fall")
		end
	elseif loco == "Climb" then
		self:_enterMode("Climb")
		local t = a:Get("Climb")
		if t then t:AdjustSpeed(s.ClimbSpeed / 5) end
	elseif loco == "Swim" then
		self:_enterMode("Swim")
		if s.RawSpeed > 1 then
			a:Stop("SwimIdle", 0.4)
			local t = a:Play("Swim", {Fade = 0.4})
			if t then t:AdjustSpeed(s.RawSpeed / 12) end
		else
			a:Stop("Swim", 0.4)
			a:Play("SwimIdle", {Fade = 0.4})
		end
	elseif loco == "Sit" then
		self:_enterMode("Sit")
	else
		self:_enterMode("Ground")
		self:_ground(dt)
	end
	-- outil tenu (anim native "toolnone")
	if s.HasTool then a:Play("ToolNone", {Fade = 0.1}) else a:Stop("ToolNone", 0.1) end
end

-- mélange idle / marche / course selon la vitesse lissée
function LocomotionController:_ground(dt)
	local s, a = self.State, self.Anim
	local speed = s.Speed
	local move = clamp01((speed - Config.IdleBelow) / math.max(Config.MoveFullAt - Config.IdleBelow, 0.01))
	local run = clamp01((speed - Config.RunBlendFrom) / math.max(Config.RunBlendTo - Config.RunBlendFrom, 0.01))
	local wIdle, wWalk, wRun = 1 - move, move * (1 - run), move * run
	local function drive(name, w, playSpeed, fade)
		if w > 0.02 then
			local t = a:Play(name, {Fade = fade, Weight = math.max(w, 0.001)})
			if t then
				t:AdjustWeight(math.max(w, 0.001), 0.1)
				if playSpeed then t:AdjustSpeed(playSpeed) end
			end
		else
			a:Stop(name, fade)
		end
	end
	drive("Idle", wIdle, nil, Config.FadeIdle)
	local ps = math.max(speed, 0)
	drive("Walk", wWalk, math.max(ps / Config.WalkAnimSpeed, Config.MinPlaybackSpeed), Config.FadeLocomotion)
	drive("Run", wRun, math.max(ps / Config.RunAnimSpeed, Config.MinPlaybackSpeed), Config.FadeLocomotion)
	-- idle vivant : de temps en temps, une autre variante (fondu)
	if wIdle > 0.9 and os.clock() > self.NextIdleVariant then
		local r = Config.IdleVariantInterval
		self.NextIdleVariant = os.clock() + r[1] + math.random() * (r[2] - r[1])
		a:Reroll("Idle", 0.6)
	end
	-- inclinaison dans les virages (proportionnelle à la rotation et à la vitesse)
	local target = 0
	if speed > Config.LeanMinSpeed then
		target = math.clamp(s.TurnRate / Config.LeanTurnRateFull, -1, 1) * Config.LeanMaxWeight * clamp01(speed / Config.RunBlendTo)
	end
	self.Lean += (target - self.Lean) * math.min(1, dt * Config.LeanSmoothing)
	local l = self.Lean
	if l > 0.03 then
		local t = a:Play("LeanLeft", {Fade = 0.15, Weight = l}) if t then t:AdjustWeight(l, 0.1) end
		a:Stop("LeanRight", 0.15)
	elseif l < -0.03 then
		local t = a:Play("LeanRight", {Fade = 0.15, Weight = -l}) if t then t:AdjustWeight(-l, 0.1) end
		a:Stop("LeanLeft", 0.15)
	else
		a:Stop("LeanLeft", 0.2)
		a:Stop("LeanRight", 0.2)
	end
end

return LocomotionController

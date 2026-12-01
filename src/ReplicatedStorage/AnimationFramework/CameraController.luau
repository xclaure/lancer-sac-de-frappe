--[[
	CameraController : retours visuels SUBTILS de la caméra 3e personne, synchronisés avec le personnage
	(joueur local uniquement). Ressorts amortis qui reviennent toujours à zéro : aucun mouvement permanent.
	  - réception d'une chute : la caméra plonge légèrement (Humanoid.CameraOffset) puis revient
	  - pleine course : champ de vision un peu plus large (retiré à l'arrêt)
	  - marqueur "Hit" d'une animation : petit à-coup
	Ne fait RIEN quand la caméra est pilotée par une cinématique (CameraType ~= Custom) ou pendant une action.
]]
local Config = require(script.Parent.AnimationConfig)
local Events = require(script.Parent.AnimationEvents)

local CameraController = {}
CameraController.__index = CameraController

function CameraController.new(state)
	local self = setmetatable({
		State = state,
		Dip = 0, DipVel = 0,
		Kick = 0, KickVel = 0,
		FovApplied = 0,
		Connections = {},
	}, CameraController)
	table.insert(self.Connections, Events.Connect("Landed", function(character, fallSpeed)
		if character == state.Character and fallSpeed > 20 then
			self.DipVel -= Config.CameraLandDip * math.clamp(fallSpeed / 60, 0.3, 1) * 12
		end
	end))
	table.insert(self.Connections, Events.Connect("Marker", function(character, _, marker)
		if character == state.Character and marker == "Hit" then
			self.KickVel += Config.CameraHitKick * 25
		end
	end))
	return self
end

local function spring(x, v, k, dt)
	-- ressort critique : revient à 0 sans osciller indéfiniment
	local acc = -k * k * x - 2 * k * v
	v += acc * dt
	x += v * dt
	return x, v
end

function CameraController:Update(dt)
	local cam = workspace.CurrentCamera
	local s = self.State
	local hum = s.Humanoid
	if not cam or not hum.Parent then return end
	local free = cam.CameraType == Enum.CameraType.Custom and s.Action == nil
	self.Dip, self.DipVel = spring(self.Dip, self.DipVel, Config.CameraLandRecovery, dt)
	self.Kick, self.KickVel = spring(self.Kick, self.KickVel, 14, dt)
	if free then
		hum.CameraOffset = Vector3.new(0, self.Dip, -self.Kick)
	elseif hum.CameraOffset ~= Vector3.zero then
		hum.CameraOffset = Vector3.zero
	end
	-- champ de vision : bonus proportionnel à la course, appliqué en relatif et toujours retiré
	local want = 0
	if free and s.Locomotion == "Move" then
		want = Config.CameraRunFovBonus * math.clamp((s.Speed - Config.RunBlendFrom) / math.max(Config.RunBlendTo - Config.RunBlendFrom, 0.01), 0, 1)
	end
	if not free then
		if self.FovApplied ~= 0 then
			cam.FieldOfView -= self.FovApplied
			self.FovApplied = 0
		end
		return
	end
	local nextBonus = self.FovApplied + (want - self.FovApplied) * math.min(1, dt * Config.CameraFovSmoothing)
	if math.abs(nextBonus) < 0.01 then nextBonus = 0 end
	if nextBonus ~= self.FovApplied then
		cam.FieldOfView += nextBonus - self.FovApplied
		self.FovApplied = nextBonus
	end
end

function CameraController:Destroy()
	for _, c in ipairs(self.Connections) do c:Disconnect() end
	local cam = workspace.CurrentCamera
	if cam and self.FovApplied ~= 0 then cam.FieldOfView -= self.FovApplied end
	if self.State.Humanoid.Parent then self.State.Humanoid.CameraOffset = Vector3.zero end
end

return CameraController

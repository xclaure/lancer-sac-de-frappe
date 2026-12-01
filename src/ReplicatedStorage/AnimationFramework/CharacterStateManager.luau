--[[
	CharacterStateManager : état du personnage, déduit de l'Humanoid (physique) et des attributs posés par le
	SERVEUR (qui valide les actions). Ne joue aucune animation : il informe les contrôleurs.

	  Locomotion : "Idle" | "Move" | "Jump" | "Fall" | "Climb" | "Swim" | "Sit" | "Dead"
	  Speed      : vitesse horizontale lissée (accélération / décélération)
	  TurnRate   : vitesse de rotation (rad/s, + = vers la gauche)
	  Action     : attribut ArmPhase du personnage ("combo", "throw", "luckyspin", "cancel", "train") ou nil
	  ActionTime : temps depuis le début de l'action (horloge serveur, identique pour tous les clients)
	  Holding    : le joueur tient un objet (attribut HeldItem)
	Émet AnimationEvents "StateChanged" et "Landed".
]]
local Players = game:GetService("Players")
local Config = require(script.Parent.AnimationConfig)
local Events = require(script.Parent.AnimationEvents)

local CharacterStateManager = {}
CharacterStateManager.__index = CharacterStateManager

local HST = Enum.HumanoidStateType

function CharacterStateManager.new(character)
	local self = setmetatable({
		Character = character,
		Humanoid = character:WaitForChild("Humanoid"),
		Root = character:WaitForChild("HumanoidRootPart"),
		Player = Players:GetPlayerFromCharacter(character),
		Locomotion = "Idle",
		Speed = 0,
		RawSpeed = 0,
		TurnRate = 0,
		ClimbSpeed = 0,
		Action = nil,
		ActionTime = 0,
		ActionHold = 0.3,
		Holding = false,
		FallSpeed = 0,
		Connections = {},
		_lastYaw = nil,
	}, CharacterStateManager)
	local hum = self.Humanoid
	table.insert(self.Connections, hum.StateChanged:Connect(function(_, new)
		self:_onHumanoidState(new)
	end))
	table.insert(self.Connections, hum.Climbing:Connect(function(speed)
		self.ClimbSpeed = speed
	end))
	self:_onHumanoidState(hum:GetState())
	return self
end

function CharacterStateManager:_set(kind, value)
	local old = self[kind]
	if old ~= value then
		self[kind] = value
		Events.Fire("StateChanged", self.Character, kind, value, old)
	end
end

function CharacterStateManager:_onHumanoidState(s)
	if s == HST.Jumping then
		self:_set("Locomotion", "Jump")
	elseif s == HST.Freefall then
		if self.Locomotion ~= "Jump" then self:_set("Locomotion", "Fall") end
	elseif s == HST.Climbing then
		self:_set("Locomotion", "Climb")
	elseif s == HST.Swimming then
		self:_set("Locomotion", "Swim")
	elseif s == HST.Seated then
		self:_set("Locomotion", "Sit")
	elseif s == HST.Dead then
		self:_set("Locomotion", "Dead")
	elseif s == HST.Landed then
		Events.Fire("Landed", self.Character, self.FallSpeed)
		self:_set("Locomotion", self.RawSpeed > Config.IdleBelow and "Move" or "Idle")
	elseif s == HST.Running or s == HST.RunningNoPhysics then
		self:_set("Locomotion", self.RawSpeed > Config.IdleBelow and "Move" or "Idle")
	end
end

function CharacterStateManager:Update(dt)
	local root = self.Root
	if not root.Parent then return end
	local v = root.AssemblyLinearVelocity
	local flat = Vector3.new(v.X, 0, v.Z).Magnitude
	-- un perso figé par le jeu (WalkSpeed 0) ne « marche » pas, même s'il glisse un peu : arrêt immédiat
	local frozen = self.Humanoid.WalkSpeed <= 0
	if frozen then flat = 0 end
	self.RawSpeed = flat
	if frozen then
		self.Speed = 0
	else
		self.Speed += (flat - self.Speed) * math.min(1, dt * Config.SpeedSmoothing)
	end
	if v.Y < 0 then self.FallSpeed = -v.Y end
	-- rotation
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	if self._lastYaw and dt > 0 then
		local d = yaw - self._lastYaw
		if d > math.pi then d -= 2 * math.pi elseif d < -math.pi then d += 2 * math.pi end
		self.TurnRate = d / dt
	end
	self._lastYaw = yaw
	-- marche / arrêt (au sol)
	if self.Locomotion == "Idle" or self.Locomotion == "Move" then
		self:_set("Locomotion", flat > Config.IdleBelow and "Move" or "Idle")
	elseif self.Locomotion == "Jump" and v.Y < 0 then
		self:_set("Locomotion", "Fall")
	end
	-- action validée par le serveur (attributs répliqués)
	local ch = self.Character
	local phase = ch:GetAttribute("ArmPhase")
	local stamp = ch:GetAttribute("ArmPhaseTime")
	self.ActionTime = stamp and (workspace:GetServerTimeNow() - stamp) or 0
	self.ActionHold = ch:GetAttribute("ArmHold") or 0.3
	self.RepPeriod = ch:GetAttribute("RepPeriod")
	self:_set("Action", phase)
	local held = self.Player and (self.Player:GetAttribute("HeldItem") or "") ~= ""
	self:_set("Holding", held == true)
	self.HasTool = ch:FindFirstChildOfClass("Tool") ~= nil
end

function CharacterStateManager:Destroy()
	for _, c in ipairs(self.Connections) do c:Disconnect() end
	self.Connections = {}
end

return CharacterStateManager

-- Bruit de pas unique (béton) pour tous les personnages, au rythme de la marche ou de la course
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local STEP_ID = "rbxassetid://74849259058998" -- Footsteps Concrete Walking Loop

local sounds = setmetatable({}, {__mode = "k"})
local function soundFor(character)
	local s = sounds[character]
	if s and s.Parent then return s end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	s = Instance.new("Sound")
	s.Name = "Footsteps"
	s.SoundId = STEP_ID
	s.Looped = true
	s.Volume = 0.45
	s.RollOffMinDistance = 8
	s.RollOffMaxDistance = 70
	s.Parent = root
	sounds[character] = s
	return s
end

RunService.Heartbeat:Connect(function()
	local muted = player:GetAttribute("Set_Sfx") == false
	for _, plr in ipairs(Players:GetPlayers()) do
		local character = plr.Character
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if hum and root then
			-- coupe le son de pas par défaut de Roblox (« Running », qui change de son selon le matériau)
			local default = root:FindFirstChild("Running")
			if default and default:IsA("Sound") and default.Volume > 0 then default.Volume = 0 end
			local s = soundFor(character)
			if s then
				local v = root.AssemblyLinearVelocity
				local speed = Vector3.new(v.X, 0, v.Z).Magnitude
				local moving = not muted and speed > 2 and hum.FloorMaterial ~= Enum.Material.Air and hum.Health > 0
					and character:GetAttribute("ArmPhase") == nil
				if moving then
					s.PlaybackSpeed = math.clamp(speed / 16, 0.8, 1.6)
					if not s.IsPlaying then s:Resume() if not s.IsPlaying then s:Play() end end
				elseif s.IsPlaying then
					s:Pause()
				end
			end
		end
	end
end)

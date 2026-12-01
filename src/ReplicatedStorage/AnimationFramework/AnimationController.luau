--[[
	AnimationController : gestion des pistes d'UN personnage (client du joueur propriétaire).
	- Charge les animations de la bibliothèque via l'Animator (une piste par clip / variante, en cache).
	- Play / Stop avec fondus, vitesse, poids ; mélange géré par Roblox selon les priorités.
	- Variantes pondérées (idle, danses...) tirées au hasard.
	- Relaie les marqueurs des clips (ex. "Hit") vers AnimationEvents.
	Aucune articulation n'est pilotée en Lua : tout passe par Animator / AnimationTrack.
]]
local Library = require(script.Parent.AnimationLibrary)
local Events = require(script.Parent.AnimationEvents)

local AnimationController = {}
AnimationController.__index = AnimationController

function AnimationController.new(character)
	local hum = character:WaitForChild("Humanoid", 10)
	local animator = hum and (hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 5))
	local self = setmetatable({
		Character = character,
		Humanoid = hum,
		Animator = animator,
		Tracks = {},      -- [nom] = {piste, ...} (une par variante)
		Active = {},      -- [nom] = piste en cours
		Connections = {},
	}, AnimationController)
	return self
end

local function pickVariant(list)
	local total = 0
	for _, v in ipairs(list) do total += v.Weight or 1 end
	local r = math.random() * total
	for i, v in ipairs(list) do
		r -= v.Weight or 1
		if r <= 0 then return i end
	end
	return 1
end

-- charge (une fois) les pistes d'un clip ; renvoie la liste ou nil si le clip n'a pas d'Id
function AnimationController:Load(name)
	local cached = self.Tracks[name]
	if cached ~= nil then
		return cached or nil
	end
	local def = Library.Get(name)
	if not def or not self.Animator then
		self.Tracks[name] = false
		return nil
	end
	-- le rig n'est jamais forcé : un avatar R6 reçoit la version R6 du clip (R6Id), sinon le clip est ignoré
	local humanoid = self.Character and self.Character:FindFirstChildOfClass("Humanoid")
	local isR6 = humanoid ~= nil and humanoid.RigType == Enum.HumanoidRigType.R6
	local ids
	if isR6 then
		ids = def.R6Id and {{Id = def.R6Id, Weight = 1}} or {}
	else
		ids = def.Variants or (def.Id and {{Id = def.Id, Weight = 1}}) or {}
	end
	local list = {}
	for _, v in ipairs(ids) do
		if v.Id then
			local anim = Instance.new("Animation")
			anim.Name = name
			anim.AnimationId = v.Id
			local ok, track = pcall(function() return self.Animator:LoadAnimation(anim) end)
			if ok and track then
				track.Priority = def.Priority
				track.Looped = def.Looped == true
				for _, marker in ipairs(def.Markers or {}) do
					table.insert(self.Connections, track:GetMarkerReachedSignal(marker):Connect(function(value)
						Events.Fire("Marker", self.Character, name, marker, value)
					end))
				end
				table.insert(list, {Track = track, Weight = v.Weight or 1})
			end
		end
	end
	if #list == 0 then
		self.Tracks[name] = false
		return nil
	end
	self.Tracks[name] = list
	return list
end

function AnimationController:Has(name)
	return self:Load(name) ~= nil
end

-- joue un clip. opts : Fade, Speed, Weight, TimePosition, Restart (relance même s'il joue déjà)
function AnimationController:Play(name, opts)
	opts = opts or {}
	local list = self:Load(name)
	if not list then return nil end
	local def = Library.Get(name)
	local fade = opts.Fade or def.Fade or 0.2
	local current = self.Active[name]
	if current and current.IsPlaying and not opts.Restart then
		if opts.Speed then current:AdjustSpeed(opts.Speed) end
		if opts.Weight then current:AdjustWeight(opts.Weight, fade) end
		return current
	end
	if current and current.IsPlaying then
		current:Stop(fade)
	end
	local entry = list[#list > 1 and pickVariant(list) or 1]
	local track = entry.Track
	track:Play(fade, opts.Weight or 1, opts.Speed or 1)
	if opts.TimePosition then
		track.TimePosition = math.clamp(opts.TimePosition, 0, math.max(track.Length - 0.01, 0))
	end
	self.Active[name] = track
	Events.Fire("ClipStarted", self.Character, name)
	return track
end

function AnimationController:Stop(name, fade)
	local track = self.Active[name]
	if track then
		if track.IsPlaying then
			track:Stop(fade or 0.2)
		end
		self.Active[name] = nil
		Events.Fire("ClipStopped", self.Character, name)
	end
end

-- arrête tous les clips d'un groupe (sauf `except`)
function AnimationController:StopGroup(group, fade, except)
	for name in pairs(self.Active) do
		local def = Library.Get(name)
		if def and def.Group == group and name ~= except then
			self:Stop(name, fade)
		end
	end
end

function AnimationController:Get(name)
	local t = self.Active[name]
	return (t and t.IsPlaying) and t or nil
end

-- variante suivante d'un clip à variantes (ex. idle) avec un fondu
function AnimationController:Reroll(name, fade)
	if self.Active[name] then
		self:Play(name, {Restart = true, Fade = fade})
	end
end

function AnimationController:PreloadGroup(group)
	for name, def in pairs(Library.Clips) do
		if def.Group == group then self:Load(name) end
	end
end

function AnimationController:Destroy()
	for _, c in ipairs(self.Connections) do c:Disconnect() end
	for _, list in pairs(self.Tracks) do
		if list then
			for _, e in ipairs(list) do e.Track:Stop(0) e.Track:Destroy() end
		end
	end
	self.Tracks, self.Active = {}, {}
end

return AnimationController

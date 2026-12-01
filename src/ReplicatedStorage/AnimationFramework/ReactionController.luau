--[[
	ReactionController : réactions courtes du personnage à des événements (système générique).
	Règles = {événement -> réaction} ; une réaction ne joue pas pendant une action du jeu, respecte un délai
	minimal, et n'existe que si son clip est publié (bibliothèque). Ajouter une réaction = une règle + un clip.
]]
local Config = require(script.Parent.AnimationConfig)
local Events = require(script.Parent.AnimationEvents)

local ReactionController = {}
ReactionController.__index = ReactionController

function ReactionController.new(anim, state)
	local self = setmetatable({
		Anim = anim,
		State = state,
		Last = 0,
		Connections = {},
	}, ReactionController)
	-- réception lourde après une grande chute
	table.insert(self.Connections, Events.Connect("Landed", function(character, fallSpeed)
		if character == state.Character and fallSpeed >= Config.HeavyLandSpeed then
			self:Trigger("LandHeavy")
		end
	end))
	return self
end

function ReactionController:Trigger(name, opts)
	local s = self.State
	if s.Action ~= nil then return false end -- jamais pendant une action validée par le serveur
	if os.clock() - self.Last < Config.ReactionCooldown then return false end
	if not self.Anim:Has(name) then return false end
	self.Last = os.clock()
	self.Anim:Play(name, {Fade = (opts and opts.Fade) or 0.08, Restart = true})
	Events.Fire("Reaction", s.Character, name)
	return true
end

function ReactionController:Destroy()
	for _, c in ipairs(self.Connections) do c:Disconnect() end
end

return ReactionController

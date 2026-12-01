--[[
	AnimationEvents : bus d'événements du framework (client).
	Canaux :
	  "Marker"       (character, clipName, markerName, value)  marqueur atteint dans une animation (ex. "Hit")
	  "StateChanged" (character, kind, newValue, oldValue)     kind = "Locomotion" | "Action" | "Holding"
	  "Landed"       (character, fallSpeed)
	  "Reaction"     (character, reactionName)
	  "ClipStarted" / "ClipStopped" (character, clipName)
	Usage : local conn = AnimationEvents.Connect("Marker", function(...) end) ; conn:Disconnect()
]]
local AnimationEvents = {}

local channels = {} -- [nom] = {fonctions}

function AnimationEvents.Connect(channel, fn)
	local list = channels[channel]
	if not list then
		list = {}
		channels[channel] = list
	end
	table.insert(list, fn)
	return {
		Disconnect = function()
			local i = table.find(list, fn)
			if i then table.remove(list, i) end
		end,
	}
end

function AnimationEvents.Fire(channel, ...)
	local list = channels[channel]
	if not list then return end
	for _, fn in ipairs(table.clone(list)) do
		local ok, err = pcall(fn, ...)
		if not ok then
			warn("AnimationEvents[" .. channel .. "] :", err)
		end
	end
end

return AnimationEvents

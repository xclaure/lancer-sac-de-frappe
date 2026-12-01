--[[
	Animate (remplace le script Animate natif de Roblox) : lance le framework d'animation
	(ReplicatedStorage.AnimationFramework) pour ce personnage et conserve les émotes :
	  - roue d'émotes Roblox : BindableFunction "PlayEmote" (même contrat que le script natif)
	  - chat : /e wave, /e dance, /emote cheer...
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local character = script.Parent
local player = Players.LocalPlayer
local Framework = require(ReplicatedStorage:WaitForChild("AnimationFramework"):WaitForChild("Framework"))

local rig = Framework.Start(character)

-- roue d'émotes : la plateforme appelle character.Animate.PlayEmote:Invoke(emote)
local playEmote = Instance.new("BindableFunction")
playEmote.Name = "PlayEmote"
playEmote.OnInvoke = function(emote)
	if not rig then return false end
	return rig.Action:PlayEmote(emote)
end
playEmote.Parent = script

-- émotes par le chat
player.Chatted:Connect(function(msg)
	if not rig then return end
	local name = msg:match("^/e%s+(%S+)") or msg:match("^/emote%s+(%S+)")
	if name then
		rig.Action:PlayEmote(string.lower(name))
	end
end)

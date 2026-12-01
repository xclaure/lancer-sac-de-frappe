--!strict
-- ForceR6 : tous les personnages du jeu sont en R6 (demande du créateur), quel que soit le réglage d'avatar.
-- Au spawn, un personnage R15 est remplacé par un R6 construit avec la MÊME apparence (HumanoidDescription),
-- au même endroit. Les scripts de StarterCharacterScripts sont recopiés (assigner Character ne le fait pas).

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")

local function toR6(player: Player, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType == Enum.HumanoidRigType.R6 then
		return
	end
	local ok, description = pcall(function()
		return humanoid:GetAppliedDescription()
	end)
	if not ok or not description then
		warn("[ForceR6] description introuvable pour", player.Name, description)
		return
	end
	local built, r6 = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R6)
	end)
	if not built or not r6 then
		warn("[ForceR6] création du R6 impossible pour", player.Name, r6)
		return
	end
	r6.Name = player.Name
	for _, child in StarterPlayer.StarterCharacterScripts:GetChildren() do
		local builtIn = r6:FindFirstChild(child.Name) -- le modèle R6 de Roblox a son propre "Animate" : le nôtre le remplace
		if builtIn then
			builtIn:Destroy()
		end
		child:Clone().Parent = r6
	end
	r6:PivotTo(character:GetPivot())
	if character.Parent == nil or player.Character ~= character then
		r6:Destroy() -- le joueur est parti ou a déjà réapparu entre-temps
		return
	end
	player.Character = r6
	r6.Parent = workspace
	character:Destroy()
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		task.defer(toR6, player, character) -- après l'insertion du modèle par Roblox
	end)
	if player.Character then
		task.defer(toR6, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

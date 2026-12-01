--[[
	Framework : assemble les modules pour le personnage du joueur local et les met à jour chaque image.
	Lancé par StarterCharacterScripts.Animate (qui remplace le script Animate natif de Roblox).

	  AnimationPriorities  couches de priorité
	  AnimationConfig      réglages
	  AnimationEvents      bus d'événements (marqueurs, changements d'état, réceptions)
	  AnimationLibrary     toutes les animations (Id)
	  AnimationController  pistes d'un personnage (Animator / AnimationTrack)
	  CharacterStateManager état (Humanoid + attributs validés par le serveur)
	  LocomotionController idle / marche / course / saut / chute / escalade / nage / assis / outil / virages
	  ActionController     séquence de coups, entraînement, objet tenu, émotes (interruptions)
	  ReactionController   réactions courtes (réception lourde...)
	  CameraController     retours visuels subtils (joueur local)

	Multijoueur : chaque client anime SON personnage ; Roblox réplique les pistes aux autres joueurs.
	Le serveur valide les actions (attributs ArmPhase / ArmPhaseTime / HeldItem) : le client ne fait que les jouer.
]]
local RunService = game:GetService("RunService")

local AnimationController = require(script.Parent.AnimationController)
local CharacterStateManager = require(script.Parent.CharacterStateManager)
local LocomotionController = require(script.Parent.LocomotionController)
local ActionController = require(script.Parent.ActionController)
local ReactionController = require(script.Parent.ReactionController)
local CameraController = require(script.Parent.CameraController)

local Framework = {}
local instances = setmetatable({}, {__mode = "k"}) -- [personnage] = rig

function Framework.Start(character)
	if instances[character] then return instances[character] end
	local anim = AnimationController.new(character)
	if not anim.Animator then
		warn("AnimationFramework : pas d'Animator sur", character:GetFullName())
		return nil
	end
	local state = CharacterStateManager.new(character)
	local rig = {
		Character = character,
		Anim = anim,
		State = state,
		Locomotion = LocomotionController.new(anim, state),
		Action = ActionController.new(anim, state),
		Reaction = ReactionController.new(anim, state),
		Camera = CameraController.new(state),
	}
	instances[character] = rig
	-- Stepped : l'état et les poids sont réglés avant que l'Animator n'avance les pistes de cette image
	rig.Conn = RunService.Stepped:Connect(function(_, dt)
		if not character.Parent then
			Framework.Stop(character)
			return
		end
		local ok, err = pcall(function()
			state:Update(dt)
			rig.Locomotion:Update(dt)
			rig.Action:Update(dt)
			rig.Camera:Update(dt)
		end)
		if not ok then warn("AnimationFramework :", err) end
	end)
	return rig
end

function Framework.Get(character)
	return instances[character]
end

function Framework.Stop(character)
	local rig = instances[character]
	if not rig then return end
	instances[character] = nil
	if rig.Conn then rig.Conn:Disconnect() end
	rig.Reaction:Destroy()
	rig.Camera:Destroy()
	rig.State:Destroy()
	rig.Anim:Destroy()
end

return Framework

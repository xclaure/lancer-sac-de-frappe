local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local ItemVisuals = require(ReplicatedStorage:WaitForChild("ItemVisuals"))
local GloveModel = require(ReplicatedStorage:WaitForChild("GloveModel"))
local GameSounds = require(ReplicatedStorage:WaitForChild("GameSounds"))
local remotes = ReplicatedStorage:WaitForChild("ThrowRemotes")
local gaugeStart = remotes:WaitForChild("GaugeStart")
local gaugeCancel = remotes:WaitForChild("GaugeCancel")
local gaugeStop = remotes:WaitForChild("GaugeStop")
local gaugeResult = remotes:WaitForChild("GaugeResult")
local punchFired = remotes:WaitForChild("PunchFired")
local itemResult = remotes:WaitForChild("ItemResult")
local throwResult = remotes:WaitForChild("ThrowResult")
local setPower = remotes:WaitForChild("SetPower")
local buyGlove = remotes:WaitForChild("BuyGlove")
local buyGear = remotes:WaitForChild("BuyGear")
local buyRobux = remotes:WaitForChild("BuyRobux")
local trainTick = remotes:WaitForChild("TrainTick")
local unlockVitrine = remotes:WaitForChild("UnlockVitrine")
local buyEtage = remotes:WaitForChild("BuyEtage")

local player = Players.LocalPlayer
local stats = player:WaitForChild("leaderstats")
local coins = stats:WaitForChild("Money")
local strength = stats:WaitForChild("Strength")
local inventory = player:WaitForChild("Inventory")
local slotsFolder = player:WaitForChild("Slots")

local hideMarker, markStart, runMarker -- définies avec la barre des zones
local flyToHotbar, notifyNewItem -- définies avec l'inventaire

-- Interface ----------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "ThrowGui"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

-- échelle de l'interface (réduite sur téléphone, voir la fin du script). Les tailles « Absolute » sont déjà
-- réduites : pour remplir un CanvasSize (qui sera réduit à son tour), il faut les diviser par cette échelle
local function screenScale()
	local u = gui:FindFirstChild("ScreenScale")
	return (u and u.Scale > 0) and u.Scale or 1
end

-- la jauge vit dans son propre écran : le reste de l'interface disparaît pendant la séquence du coup
local gaugeGui = Instance.new("ScreenGui")
gaugeGui.Name = "ThrowGaugeGui"
gaugeGui.ResetOnSpawn = false
gaugeGui.DisplayOrder = 5
gaugeGui.Parent = player:WaitForChild("PlayerGui")

-- retour de la caméra sur le joueur : l'interface réapparaît
ItemVisuals.OnCameraReturn = function()
	gui.Enabled = true
end

local function round(inst, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function newLabel(parent, size, pos, text, textSize)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Font = Enum.Font.GothamBold
	l.TextSize = textSize
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.Parent = parent
	return l
end

local function newButton(text, size, color)
	local b = Instance.new("TextButton")
	b.Size = size
	b.Font = Enum.Font.GothamBold
	b.TextSize = 18
	b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = color
	b.AutoButtonColor = true
	b.Text = text
	round(b, 12)
	return b
end

-- Argent (en bas à droite), force (en bas à gauche) et réglage de la puissance ----------------------------
local HUD_BG = Color3.fromRGB(18, 18, 26)
local GOLD = Color3.fromRGB(255, 205, 60)

local function hudFrame(size, anchor, position)
	local f = Instance.new("Frame")
	f.AnchorPoint = anchor
	f.Position = position
	f.Size = size
	f.BackgroundColor3 = HUD_BG
	f.BackgroundTransparency = 0.1
	f.Parent = gui
	round(f, 16)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 0.75
	stroke.Parent = f
	return f, stroke
end

local function gloveLuck()
	return Config.GetGlove(player:GetAttribute("GloveTier") or 0).Luck
end

-- argent
local moneyFrame, moneyStroke = hudFrame(UDim2.fromOffset(250, 66), Vector2.new(1, 1), UDim2.new(1, -16, 1, -16))
moneyStroke.Color = GOLD
moneyStroke.Transparency = 0.4
local moneyScale = Instance.new("UIScale")
moneyScale.Parent = moneyFrame

local coinIcon = Instance.new("Frame")
coinIcon.Size = UDim2.fromOffset(44, 44)
coinIcon.Position = UDim2.fromOffset(12, 11)
coinIcon.BackgroundColor3 = Color3.fromRGB(255, 200, 50)
coinIcon.Parent = moneyFrame
round(coinIcon, 22)
local coinStroke = Instance.new("UIStroke")
coinStroke.Thickness = 3
coinStroke.Color = Color3.fromRGB(190, 130, 20)
coinStroke.Parent = coinIcon
local coinMark = Instance.new("TextLabel")
coinMark.Size = UDim2.fromScale(1, 1)
coinMark.BackgroundTransparency = 1
coinMark.Font = Enum.Font.GothamBlack
coinMark.TextSize = 26
coinMark.TextColor3 = Color3.fromRGB(150, 95, 10)
coinMark.Text = "$"
coinMark.Parent = coinIcon

local coinsCaption = newLabel(moneyFrame, UDim2.new(1, -76, 0, 16), UDim2.fromOffset(66, 8), "MONEY", 15)
coinsCaption.TextColor3 = Color3.fromRGB(170, 170, 190)
local coinsLabel = newLabel(moneyFrame, UDim2.new(1, -76, 0, 32), UDim2.fromOffset(66, 24), "0", 28)
coinsLabel.Font = Enum.Font.GothamBlack
coinsLabel.TextColor3 = GOLD

local function popCoins(amount)
	GameSounds.UI("Coin", 0.5, 1 + math.min(amount / 1e6, 0.2))
	moneyScale.Scale = 1.1
	TweenService:Create(moneyScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	-- gain d'argent façon arcade : « +$X » doré, contour sombre, qui jaillit puis monte en s'effaçant
	local floating = newLabel(gui, UDim2.fromOffset(220, 32), UDim2.new(1, -30, 1, -96), "+$" .. Config.Format(amount), 26)
	floating.AnchorPoint = Vector2.new(1, 1)
	floating.TextXAlignment = Enum.TextXAlignment.Right
	floating.Font = Enum.Font.Arcade
	floating.TextColor3 = Color3.fromRGB(255, 215, 60)
	floating.TextStrokeColor3 = Color3.fromRGB(60, 30, 0)
	floating.TextStrokeTransparency = 0
	local pop = Instance.new("UIScale")
	pop.Scale = 1.7
	pop.Parent = floating
	TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	TweenService:Create(floating, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = UDim2.new(1, -30, 1, -146), TextTransparency = 1, TextStrokeTransparency = 1,
	}):Play()
	task.delay(1.2, function()
		floating:Destroy()
	end)
end

-- force
local strengthFrame = hudFrame(UDim2.fromOffset(290, 60), Vector2.new(0, 1), UDim2.new(0, 16, 1, -16))
local strCaption = newLabel(strengthFrame, UDim2.fromOffset(120, 16), UDim2.fromOffset(14, 8), "STRENGTH", 14)
strCaption.TextColor3 = Color3.fromRGB(170, 170, 190)
local levelLabel = newLabel(strengthFrame, UDim2.fromOffset(140, 30), UDim2.fromOffset(14, 22), "0", 26)
levelLabel.Font = Enum.Font.GothamBlack
local rangeLabel = newLabel(strengthFrame, UDim2.fromOffset(130, 30), UDim2.new(1, -144, 0, 24), "", 14)
rangeLabel.TextXAlignment = Enum.TextXAlignment.Right
rangeLabel.TextColor3 = Color3.fromRGB(200, 200, 215)
local xpTrack = Instance.new("Frame")
xpTrack.Size = UDim2.fromOffset(262, 14)
xpTrack.Position = UDim2.fromOffset(14, 58)
xpTrack.BackgroundColor3 = Color3.fromRGB(40, 40, 54)
xpTrack.BorderSizePixel = 0
xpTrack.ClipsDescendants = true
xpTrack.Parent = strengthFrame
xpTrack.Visible = false -- seule la force est affichée (pas de barre de progression vers une zone)
round(xpTrack, 7)
local xpFill = Instance.new("Frame")
xpFill.Size = UDim2.fromScale(0, 1)
xpFill.BackgroundColor3 = Color3.fromRGB(80, 210, 120)
xpFill.BorderSizePixel = 0
xpFill.Parent = xpTrack
round(xpFill, 7)
local xpText = Instance.new("TextLabel")
xpText.Size = UDim2.fromScale(1, 1)
xpText.BackgroundTransparency = 1
xpText.Font = Enum.Font.GothamBold
xpText.TextSize = 11
xpText.TextColor3 = Color3.new(1, 1, 1)
xpText.TextStrokeTransparency = 0.5
xpText.ZIndex = 3
xpText.Parent = xpTrack

-- réglage de la puissance (au-dessus de la force) : curseur à faire glisser ou pourcentage exact à écrire
local powerFrame = hudFrame(UDim2.fromOffset(290, 66), Vector2.new(0, 1), UDim2.new(0, 16, 1, -86))
local powerTitle = newLabel(powerFrame, UDim2.fromOffset(150, 18), UDim2.fromOffset(14, 8), "POWER", 15)
powerTitle.Font = Enum.Font.GothamBlack
powerTitle.TextColor3 = Color3.fromRGB(170, 170, 190)

local powerBox = Instance.new("TextBox")
powerBox.Size = UDim2.fromOffset(62, 28)
powerBox.Position = UDim2.new(1, -92, 0, 4)
powerBox.BackgroundColor3 = Color3.fromRGB(40, 40, 56)
powerBox.Font = Enum.Font.GothamBlack
powerBox.TextSize = 18
powerBox.TextColor3 = Color3.new(1, 1, 1)
powerBox.PlaceholderText = "1-100"
powerBox.ClearTextOnFocus = true
powerBox.Text = "100"
powerBox.Parent = powerFrame
round(powerBox, 8)
local pctSign = newLabel(powerFrame, UDim2.fromOffset(18, 28), UDim2.new(1, -26, 0, 4), "%", 18)
pctSign.Font = Enum.Font.GothamBlack

-- zone du curseur (grande, pour être facile à saisir) avec la barre dessinée au centre
local track = Instance.new("TextButton")
track.AutoButtonColor = false
track.Text = ""
track.BackgroundTransparency = 1
track.Size = UDim2.fromOffset(262, 26)
track.Position = UDim2.fromOffset(14, 34)
track.Parent = powerFrame
local powerBar = Instance.new("Frame")
powerBar.AnchorPoint = Vector2.new(0, 0.5)
powerBar.Position = UDim2.fromScale(0, 0.5)
powerBar.Size = UDim2.new(1, 0, 0, 10)
powerBar.BackgroundColor3 = Color3.fromRGB(40, 40, 54)
powerBar.BorderSizePixel = 0
powerBar.Parent = track
round(powerBar, 5)
local powerFill = Instance.new("Frame")
powerFill.Size = UDim2.fromScale(1, 1)
powerFill.BorderSizePixel = 0
powerFill.Parent = powerBar
round(powerFill, 5)
local knob = Instance.new("Frame")
knob.AnchorPoint = Vector2.new(0.5, 0.5)
knob.Size = UDim2.fromOffset(20, 20)
knob.Position = UDim2.fromScale(1, 0.5)
knob.BackgroundColor3 = Color3.new(1, 1, 1)
knob.ZIndex = 3
knob.Parent = track
round(knob, 10)
local knobStroke = Instance.new("UIStroke")
knobStroke.Thickness = 2
knobStroke.Color = Color3.fromRGB(20, 20, 28)
knobStroke.Parent = knob

local function updatePowerUI(pct)
	local f = (pct - 1) / 99
	powerFill.Size = UDim2.fromScale(f, 1)
	knob.Position = UDim2.fromScale(f, 0.5)
	powerFill.BackgroundColor3 = Color3.fromRGB(230, 90, 70):Lerp(Color3.fromRGB(70, 200, 110), pct / 100)
	if not powerBox:IsFocused() then
		powerBox.Text = tostring(pct)
	end
end

local function applyPower(value, send)
	local pct = math.clamp(math.floor(value + 0.5), 1, 100)
	player:SetAttribute("PowerPct", pct) -- affichage immédiat
	if send then
		setPower:FireServer(pct)
	end
end

local draggingPower = false
local function powerFromX(x)
	local rel = (x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1)
	return 1 + math.clamp(rel, 0, 1) * 99
end
track.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		draggingPower = true
		applyPower(powerFromX(input.Position.X), false)
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if draggingPower and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		applyPower(powerFromX(input.Position.X), false)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if draggingPower and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		draggingPower = false
		setPower:FireServer(player:GetAttribute("PowerPct") or 100)
	end
end)
powerBox.FocusLost:Connect(function()
	local typed = tonumber((powerBox.Text:gsub("[^%d%.]", "")))
	if typed then
		applyPower(typed, true)
	end
	updatePowerUI(player:GetAttribute("PowerPct") or 100)
end)

-- Jauge de puissance : verticale, à droite. Style pixel / bloc comme les gants : angles droits, barre faite de
-- rangées de pixels, bordure épaisse, police arcade. Aucun texte à côté de la barre. -----------------------------
local GAUGE_W, GAUGE_H = 84, 440
local BAR_W, BAR_H = GAUGE_W - 12, 428 -- remplit l'intérieur du contour blanc (6 px de marge)
local BAR_X = (GAUGE_W - BAR_W) / 2
local PIXEL_DARK = Color3.fromRGB(12, 12, 20)
local PIXEL_GOLD = Color3.fromRGB(255, 205, 60)

local gaugeGlow = Instance.new("Frame")
gaugeGlow.AnchorPoint = Vector2.new(0.5, 0.5)
gaugeGlow.Position = UDim2.new(0.5, 340, 0.5, 24)
gaugeGlow.Size = UDim2.fromOffset(GAUGE_W + 28, GAUGE_H + 28)
gaugeGlow.BackgroundColor3 = PIXEL_GOLD
gaugeGlow.BackgroundTransparency = 0.9
gaugeGlow.BorderSizePixel = 0
gaugeGlow.Visible = false
gaugeGlow.Parent = gaugeGui
round(gaugeGlow, 70)
local glowScale = Instance.new("UIScale")
glowScale.Parent = gaugeGlow

local gaugeFrame = Instance.new("Frame")
gaugeFrame.AnchorPoint = Vector2.new(0.5, 0.5)
gaugeFrame.Position = UDim2.new(0.5, 340, 0.5, 24)
gaugeFrame.Size = UDim2.fromOffset(GAUGE_W, GAUGE_H)
gaugeFrame.BackgroundColor3 = Color3.fromRGB(26, 28, 44)
gaugeFrame.BorderSizePixel = 0
gaugeFrame.Visible = false
gaugeFrame.Parent = gaugeGui
round(gaugeFrame, GAUGE_W / 2)
local gaugeScale = Instance.new("UIScale")
gaugeScale.Parent = gaugeFrame
gaugeFrame:GetPropertyChangedSignal("Visible"):Connect(function()
	gaugeGlow.Visible = gaugeFrame.Visible
end)
-- bordure épaisse en deux couches : noir à l'extérieur, blanc à l'intérieur (angles droits)
local outerStroke = Instance.new("UIStroke")
outerStroke.Thickness = 5
outerStroke.Color = PIXEL_DARK
outerStroke.LineJoinMode = Enum.LineJoinMode.Round
outerStroke.Parent = gaugeFrame
local innerFrame = Instance.new("Frame")
innerFrame.Position = UDim2.fromOffset(6, 6)
innerFrame.Size = UDim2.new(1, -12, 1, -12)
innerFrame.BackgroundTransparency = 1
innerFrame.BorderSizePixel = 0
innerFrame.Parent = gaugeFrame
round(innerFrame, GAUGE_W / 2 - 6)
local innerStroke = Instance.new("UIStroke")
innerStroke.Thickness = 3
innerStroke.Color = Color3.new(1, 1, 1)
innerStroke.LineJoinMode = Enum.LineJoinMode.Round
innerStroke.Parent = innerFrame
-- la barre : rangées de pixels empilées de bas (faible) en haut (PARFAIT), séparées par de fins interstices
local barHolder = Instance.new("Frame")
barHolder.AnchorPoint = Vector2.new(0, 0.5)
barHolder.Position = UDim2.new(0, BAR_X, 0.5, 0)
barHolder.Size = UDim2.fromOffset(BAR_W, BAR_H)
barHolder.BackgroundColor3 = PIXEL_DARK
barHolder.BorderSizePixel = 0
barHolder.ClipsDescendants = true
barHolder.Parent = gaugeFrame
round(barHolder, BAR_W / 2)

-- La barre : les rangées sont coupées par les coins arrondis du support (extrémités en arcs de cercle).
local ROW_TARGET = 13
local barRows = Instance.new("Frame")
barRows.Size = UDim2.fromScale(1, 1)
barRows.BackgroundTransparency = 1
barRows.Parent = barHolder
local stars = {}
local perfectGlow
local builtTier

local function currentBagTier()
	return math.clamp(player:GetAttribute("BagTier") or 1, 1, #Config.Bags)
end

-- Géométrie de la capsule : les rangées sont découpées à la main pour suivre les arcs de cercle des extrémités
-- (les conteneurs de Roblox ne coupent pas leurs enfants selon les coins arrondis).
local CAP_R = BAR_W / 2
local function halfWidthAt(d) -- demi-largeur de la capsule à une distance d de l'extrémité la plus proche
	if d >= CAP_R then return CAP_R end
	d = math.max(d, 0)
	return math.sqrt(CAP_R * CAP_R - (CAP_R - d) ^ 2)
end
local function sliceHalfWidth(yTop, h) -- pour une tranche entre yTop et yTop + h (depuis le haut de la barre)
	return halfWidthAt(math.min(yTop, BAR_H - (yTop + h)))
end

local function buildBar(tier)
	if builtTier == tier then return end
	builtTier = tier
	barRows:ClearAllChildren()
	table.clear(stars)
	local zones = Config.GetPowerZones(tier)
	local previousMax = 0
	local topZoneHeight = 0
	for index, zone in ipairs(zones) do
		local yBottom = BAR_H * previousMax
		local yTop = BAR_H * zone.Max
		local rows = math.max(1, math.floor((yTop - yBottom) / ROW_TARGET + 0.5))
		local step = (yTop - yBottom) / rows
		for i = 1, rows do
			local y0 = yBottom + (i - 1) * step
			local rowH = math.max(step - 2, 2)
			local rowBottomY = BAR_H - y0 - 1 -- depuis le haut
			local rowTopY = rowBottomY - rowH
			local rowColor = Config.GaugeColorAt((y0 + step / 2) / BAR_H)
			local fill = i % 2 == 0 and rowColor:Lerp(Color3.new(1, 1, 1), 0.1) or rowColor
			local lightColor = rowColor:Lerp(Color3.new(1, 1, 1), 0.45)
			local shadeColor = rowColor:Lerp(Color3.new(0, 0, 0), 0.35)
			local function slice(y, h)
				local w = math.floor(sliceHalfWidth(y, h) * 2)
				if w < 2 then return end
				local piece = Instance.new("Frame")
				piece.AnchorPoint = Vector2.new(0.5, 0)
				piece.Position = UDim2.new(0.5, 0, 0, y)
				piece.Size = UDim2.fromOffset(w, h)
				piece.BackgroundColor3 = fill
				piece.BorderSizePixel = 0
				piece.Parent = barRows
				if w > 18 then
					-- biseau pixel : colonne claire à gauche, colonne sombre à droite
					local light = Instance.new("Frame")
					light.Size = UDim2.new(0, 5, 1, 0)
					light.BackgroundColor3 = lightColor
					light.BorderSizePixel = 0
					light.Parent = piece
					local shade = Instance.new("Frame")
					shade.AnchorPoint = Vector2.new(1, 0)
					shade.Position = UDim2.fromScale(1, 0)
					shade.Size = UDim2.new(0, 5, 1, 0)
					shade.BackgroundColor3 = shadeColor
					shade.BorderSizePixel = 0
					shade.Parent = piece
				end
			end
			if rowTopY >= CAP_R and rowBottomY <= BAR_H - CAP_R then
				slice(rowTopY, rowH) -- au milieu : une seule pièce
			else
				-- près des extrémités : fines tranches de 2 px qui épousent l'arc de cercle
				local y = rowTopY
				while y < rowBottomY - 0.01 do
					local h = math.min(2, rowBottomY - y)
					slice(y, h)
					y += h
				end
			end
		end
		-- fin trait entre deux multiplicateurs
		if index < #zones then
			local ySep = BAR_H - yTop
			local half = sliceHalfWidth(ySep - 1.5, 3)
			if half > 2 then
				local sep = Instance.new("Frame")
				sep.AnchorPoint = Vector2.new(0.5, 0.5)
				sep.Position = UDim2.new(0.5, 0, 0, ySep)
				sep.Size = UDim2.fromOffset(math.floor(half * 2), 3)
				sep.BackgroundColor3 = PIXEL_DARK
				sep.BorderSizePixel = 0
				sep.ZIndex = 2
				sep.Parent = barRows
			end
		end
		if index == #zones then
			topZoneHeight = yTop - yBottom
		end
		previousMax = zone.Max
	end

	-- quelques pixels blancs scintillent dans la zone du haut
	local starRng = Random.new(7)
	for i = 1, 5 do
		local y = math.floor(starRng:NextNumber(2, math.max(topZoneHeight - 8, 4)))
		local half = sliceHalfWidth(y, 6) - 8
		if half > 4 then
			local star = Instance.new("Frame")
			star.Size = UDim2.fromOffset(6, 6)
			star.Position = UDim2.fromOffset(math.floor(BAR_W / 2 + starRng:NextNumber(-half, half) - 3), y)
			star.BackgroundColor3 = Color3.new(1, 1, 1)
			star.BackgroundTransparency = 1
			star.BorderSizePixel = 0
			star.ZIndex = 5
			star.Parent = barRows
			table.insert(stars, {frame = star, phase = i * 1.3})
		end
	end
end
buildBar(currentBagTier())
player:GetAttributeChangedSignal("BagTier"):Connect(function()
	buildBar(currentBagTier())
end)

-- curseur : barre blanche franche, pointes en escalier (pixel art) de chaque côté
local cursorLayer = Instance.new("Frame")
cursorLayer.AnchorPoint = Vector2.new(0, 0.5)
cursorLayer.Position = UDim2.new(0, 0, 0.5, 0)
cursorLayer.Size = UDim2.fromOffset(GAUGE_W, BAR_H)
cursorLayer.BackgroundTransparency = 1
cursorLayer.ZIndex = 5
cursorLayer.Parent = gaugeFrame

local cursor = Instance.new("Frame")
cursor.AnchorPoint = Vector2.new(0.5, 0.5)
cursor.Size = UDim2.fromOffset(BAR_W + 18, 6) -- dépasse de 9 px de chaque côté
cursor.Position = UDim2.new(0, GAUGE_W / 2, 1, 0)
cursor.BackgroundColor3 = Color3.new(1, 1, 1)
cursor.BorderSizePixel = 0
cursor.ZIndex = 6
cursor.Parent = cursorLayer
round(cursor, 3)
local cursorStroke = Instance.new("UIStroke")
cursorStroke.Thickness = 2
cursorStroke.Color = PIXEL_DARK
cursorStroke.LineJoinMode = Enum.LineJoinMode.Round
cursorStroke.Parent = cursor

-- 0 = bas de la barre, 1 = haut
local function setCursor(p)
	cursor.Position = UDim2.new(0, GAUGE_W / 2, 1 - p, 0)
end

-- titre au-dessus de la jauge (consigne, puis résultat après le clic) et rappel des touches en dessous : police arcade
local titleLabel = newLabel(gaugeFrame, UDim2.fromOffset(440, 40), UDim2.new(0.5, 0, 0, -18), "PUNCH!", 30)
titleLabel.AnchorPoint = Vector2.new(0.5, 1)
titleLabel.TextXAlignment = Enum.TextXAlignment.Center
titleLabel.Font = Enum.Font.Arcade
titleLabel.TextStrokeTransparency = 1
local titleStroke = Instance.new("UIStroke")
titleStroke.Thickness = 3
titleStroke.Color = PIXEL_DARK
titleStroke.LineJoinMode = Enum.LineJoinMode.Round
titleStroke.Parent = titleLabel
local hintLabel = newLabel(gaugeFrame, UDim2.fromOffset(240, 22), UDim2.new(0.5, 0, 1, 16), "CLICK  OR  PRESS E", 16)
hintLabel.AnchorPoint = Vector2.new(0.5, 0)
hintLabel.TextXAlignment = Enum.TextXAlignment.Center
hintLabel.Font = Enum.Font.Arcade
hintLabel.TextColor3 = Color3.fromRGB(225, 225, 240)
hintLabel.TextStrokeTransparency = 1
local hintStroke = Instance.new("UIStroke")
hintStroke.Thickness = 2
hintStroke.Color = PIXEL_DARK
hintStroke.LineJoinMode = Enum.LineJoinMode.Round
hintStroke.Parent = hintLabel

-- apparition : la jauge « s'ouvre » au coup final ; petit rebond au clic
local function showGauge()
	buildBar(currentBagTier())
	gaugeFrame.Visible = true
	gaugeScale.Scale = 0.6
	TweenService:Create(gaugeScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	titleLabel.TextTransparency = 1
	TweenService:Create(titleLabel, TweenInfo.new(0.4), {TextTransparency = 0}):Play()
end
local function pulseGauge()
	gaugeScale.Scale = 1.12
	TweenService:Create(gaugeScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
end

RunService.RenderStepped:Connect(function()
	if not gaugeFrame.Visible then return end
	local now = os.clock()
	-- clignotement « à pas » (4 images par seconde) plutôt qu'un fondu : plus pixel
	local blink = math.floor(now * 4) % 2
	if perfectGlow then
		perfectGlow.BackgroundTransparency = blink == 0 and 0.86 or 0.95
	end
	gaugeGlow.BackgroundTransparency = 0.9 + 0.03 * blink
	glowScale.Scale = gaugeScale.Scale
	for _, st in ipairs(stars) do
		st.frame.BackgroundTransparency = (math.floor(now * 5 + st.phase) % 3 == 0) and 0 or 1
	end
end)

-- Message central (améliorations, erreurs)
local toastLabel = Instance.new("TextLabel")
toastLabel.AnchorPoint = Vector2.new(0.5, 0)
toastLabel.Position = UDim2.new(0.5, 0, 0.27, 0)
toastLabel.Size = UDim2.fromOffset(560, 50)
toastLabel.BackgroundTransparency = 1
toastLabel.Font = Enum.Font.GothamBlack
toastLabel.TextSize = 30
toastLabel.TextTransparency = 1
toastLabel.TextStrokeTransparency = 1
toastLabel.Parent = gui

local toastId = 0
local function toast(text, good)
	toastId += 1
	local myId = toastId
	toastLabel.Text = text
	-- messages façon arcade : police pixel, contour noir ; l'argent gagné est en or
	toastLabel.Font = Enum.Font.Arcade
	toastLabel.TextStrokeColor3 = Color3.fromRGB(10, 8, 20)
	toastLabel.TextColor3 = (good and text:find("%$")) and Color3.fromRGB(255, 215, 60) or (good and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 110, 110))
	toastLabel.TextTransparency = 0
	toastLabel.TextStrokeTransparency = 0
	local tpop = toastLabel:FindFirstChild("ArcadePop") or Instance.new("UIScale")
	tpop.Name = "ArcadePop"
	tpop.Parent = toastLabel
	tpop.Scale = 1.35
	TweenService:Create(tpop, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	task.delay(2.5, function()
		if toastId == myId then
			TweenService:Create(toastLabel, TweenInfo.new(0.5), {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
		end
	end)
end
throwResult.OnClientEvent:Connect(toast)

-- Annonce de l'objet obtenu
local popup = Instance.new("Frame")
popup.AnchorPoint = Vector2.new(0.5, 0)
popup.Position = UDim2.new(0.5, 0, 0, 108)
popup.Size = UDim2.fromOffset(500, 128)
popup.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
popup.BackgroundTransparency = 0.1
popup.Visible = false
popup.Parent = gui
round(popup, 16)
local popupStroke = Instance.new("UIStroke")
popupStroke.Thickness = 4
popupStroke.Parent = popup
local popupRarity = newLabel(popup, UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 8), "", 18)
popupRarity.TextXAlignment = Enum.TextXAlignment.Center
local popupName = newLabel(popup, UDim2.new(1, -20, 0, 40), UDim2.fromOffset(10, 30), "", 32)
popupName.TextXAlignment = Enum.TextXAlignment.Center
popupName.Font = Enum.Font.GothamBlack
local popupInfo = newLabel(popup, UDim2.new(1, -20, 0, 48), UDim2.fromOffset(10, 74), "", 16)
popupInfo.TextXAlignment = Enum.TextXAlignment.Center
popupInfo.TextColor3 = Color3.fromRGB(210, 210, 220)

local popupId = 0
local function showItemPopup(itemId, luck, zoneName, distance, lucky)
	local item = Config.ItemsById[itemId]
	if not item then return end
	local rarity = Config.Rarities[item.Rarity]
	popupId += 1
	local myId = popupId
	-- skin arcade : bordure noire, liseré et bandeau à la couleur de la rareté
	local liner = popup:FindFirstChild("ArcadeLiner")
	local linerStroke = liner and liner:FindFirstChildOfClass("UIStroke")
	if linerStroke then
		linerStroke.Color = rarity.Color
		popupStroke.Color = Color3.fromRGB(10, 8, 20)
		local band = popup:FindFirstChild("ArcadeBand")
		if band then band.BackgroundColor3 = rarity.Color end
	else
		popupStroke.Color = rarity.Color
	end
	popupRarity.Text = rarity.Caps
	-- son de révélation : carillon, plus une fanfare pour les objets légendaires et au-delà
	GameSounds.UI("Chime", 0.6, 0.9 + 0.05 * item.Rarity)
	if item.Rarity >= 6 then task.delay(0.15, function() GameSounds.UI("Sting", 0.7) end) end
	popupRarity.TextColor3 = rarity.Color
	popupName.Text = item.Name
	popupName.TextColor3 = rarity.Color
	popupInfo.Text = (lucky and "LUCKY PUNCH x4!\n" or "") .. string.format("%s  -  Luck x%.1f\n+$%s / s once placed on a pedestal", zoneName, luck, Config.FormatRate(Config.GetIncome(item)))
	popup.Visible = true
	-- sous la barre des zones et sous le bandeau du tutoriel
	-- sur téléphone la bannière du tutoriel est plus bas (sous les panneaux) : l'annonce descend aussi
	local popupY = (player:GetAttribute("TutorialStep") or 0) ~= 0 and (player:GetAttribute("MobileUI") and 252 or 186) or 108
	popup.Position = UDim2.new(0.5, 0, 0, popupY - 28)
	TweenService:Create(popup, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(0.5, 0, 0, popupY)}):Play()
	task.delay(3.4, function()
		if popupId == myId then
			popup.Visible = false
		end
	end)
end
itemResult.OnClientEvent:Connect(function(itemId, luck, zoneName, distance, lucky)
	-- l'annonce attend la fin de la révélation pour garder le suspense
	local item = Config.ItemsById[itemId]
	local delay = item and ItemVisuals.GetRevealDelay(item.Rarity) or 0
	if notifyNewItem then
		notifyNewItem(itemId)
	end
	task.delay(delay + 0.75, function()
		showItemPopup(itemId, luck, zoneName, distance, lucky)
		if item and flyToHotbar then
			flyToHotbar(item)
		end
	end)
end)

punchFired.OnClientEvent:Connect(function(info)
	ItemVisuals.PlayPunch(info)
	if info.userId == player.UserId then
		runMarker(info)
	end
end)

-- Collection ------------------------------------------------------------------
local collectionButton = newButton("Collection", UDim2.fromOffset(160, 46), Color3.fromRGB(60, 110, 200))
collectionButton.Name = "CollectionButton"
collectionButton.AnchorPoint = Vector2.new(0, 0.5)
collectionButton.Position = UDim2.new(0, 16, 0.5, -30)
collectionButton.Parent = gui

local glovesButton = newButton("Shops", UDim2.fromOffset(160, 46), Color3.fromRGB(190, 90, 60))
glovesButton.Name = "ShopsButton"
glovesButton.AnchorPoint = Vector2.new(0, 0.5)
glovesButton.Position = UDim2.new(0, 16, 0.5, 26)
glovesButton.TextSize = 15
glovesButton.Parent = gui

local panel = Instance.new("Frame")
panel.Name = "CollectionWindow"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(580, 500)
panel.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
panel.Active = true
panel.Visible = false
panel.Parent = gui
round(panel, 16)
local panelStroke = Instance.new("UIStroke")
panelStroke.Thickness = 3
panelStroke.Color = Color3.fromRGB(90, 90, 110)
panelStroke.Parent = panel

local panelTitle = newLabel(panel, UDim2.new(1, -80, 0, 36), UDim2.fromOffset(16, 10), "", 26)
panelTitle.Font = Enum.Font.GothamBlack
local panelSub = newLabel(panel, UDim2.new(1, -32, 0, 22), UDim2.fromOffset(16, 46), "", 16)
panelSub.TextColor3 = Color3.fromRGB(120, 255, 140)

local closeButton = newButton("X", UDim2.fromOffset(40, 36), Color3.fromRGB(190, 60, 60))
closeButton.Position = UDim2.new(1, -52, 0, 10)
closeButton.Parent = panel
closeButton.Activated:Connect(function()
	panel.Visible = false
end)
collectionButton.Activated:Connect(function()
	panel.Visible = not panel.Visible
end)

local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(12, 76)
list.Size = UDim2.new(1, -24, 1, -88)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = panel
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.Parent = list

local sortedItems = table.clone(Config.Items)
table.sort(sortedItems, function(a, b)
	if a.Rarity ~= b.Rarity then
		return a.Rarity > b.Rarity
	end
	return a.Index < b.Index
end)

local rows = {}
for order, item in ipairs(sortedItems) do
	local rarity = Config.Rarities[item.Rarity]
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -8, 0, 54)
	row.BackgroundColor3 = Color3.fromRGB(32, 32, 44)
	row.LayoutOrder = order
	row.Parent = list
	round(row, 10)

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 6, 1, -12)
	bar.Position = UDim2.fromOffset(8, 6)
	bar.BackgroundColor3 = rarity.Color
	bar.BorderSizePixel = 0
	bar.Parent = row
	round(bar, 3)

	local nameLabel = newLabel(row, UDim2.new(0.58, 0, 0, 26), UDim2.fromOffset(24, 5), item.Name, 18)
	local rarityLabel = newLabel(row, UDim2.new(0.58, 0, 0, 18), UDim2.fromOffset(24, 30), rarity.Caps, 13)
	rarityLabel.TextColor3 = rarity.Color
	local countLabel = newLabel(row, UDim2.fromOffset(60, 26), UDim2.new(1, -150, 0, 5), "", 20)
	countLabel.TextXAlignment = Enum.TextXAlignment.Right
	local incomeText = newLabel(row, UDim2.fromOffset(130, 18), UDim2.new(1, -150, 0, 30), "", 13)
	incomeText.TextXAlignment = Enum.TextXAlignment.Right
	incomeText.TextColor3 = Color3.fromRGB(120, 255, 140)

	rows[item.Id] = {item = item, name = nameLabel, rarity = rarityLabel, count = countLabel, income = incomeText}
end

local function totalIncome()
	local sum = 0
	for i = 1, Config.SlotCount do
		local slot = slotsFolder:FindFirstChild("Slot" .. i)
		local item = slot and Config.ItemsById[slot.Item.Value]
		if item then
			sum += Config.GetIncome(item)
		end
	end
	return sum * Config.MoneyMult(player, workspace:GetServerTimeNow())
end

local function refreshCollection()
	local owned = 0
	local discovered = player:GetAttribute("Discovered") or ""
	for _, entry in pairs(rows) do
		local n = inventory[entry.item.Id].Value
		-- un trophée découvert une fois reste affiché, même s'il a été vendu depuis
		local found = n > 0 or string.find(discovered, "," .. entry.item.Id .. ",", 1, true) ~= nil
		if found then owned += 1 end
		-- tant que l'objet n'a jamais été obtenu : nom et revenu cachés (seule la rareté reste visible)
		local hidden = not found
		entry.name.Text = hidden and "???" or entry.item.Name
		entry.name.TextTransparency = n > 0 and 0 or 0.55
		entry.count.Text = n > 0 and ("x" .. n) or ""
		entry.income.Text = hidden and "" or string.format("+%s/s each", Config.FormatRate(Config.GetIncome(entry.item) * Config.MoneyMult(player, workspace:GetServerTimeNow())))
	end
	panelTitle.Text = string.format("Collection  %d / %d", owned, #Config.Items)
	panelSub.Text = string.format("Income from your slots: +$%s / second", Config.FormatRate(totalIncome()))
end

local lastCoins = coins.Value
local function refresh()
	local level = strength.Value
	local pct = player:GetAttribute("PowerPct") or 100
	coinsLabel.Text = Config.Format(coins.Value)
	if coins.Value > lastCoins + 0.5 then
		popCoins(coins.Value - lastCoins)
	end
	lastCoins = coins.Value
	-- force continue : la barre montre la progression vers la prochaine zone à débloquer
	levelLabel.Text = Config.Format(level) -- la force est aussi la portée (range)
	local bagMult = Config.Bags[math.clamp(player:GetAttribute("BagTier") or 1, 1, #Config.Bags)].Mult
	rangeLabel.Text = "" -- force = portée : un seul nombre affiché
	-- progression vers la prochaine zone que la force permettra d'atteindre (avec le sac équipé)
	local reachZone = Config.GetReachZone(level, bagMult)
	if reachZone >= #Config.Zones then
		xpFill.Size = UDim2.fromScale(1, 1)
		xpText.Text = "YOU CAN REACH EVERY ZONE"
	else
		local from = reachZone > 1 and Config.GetStrengthToReach(reachZone, bagMult) or 0
		local to = Config.GetStrengthToReach(reachZone + 1, bagMult)
		xpFill.Size = UDim2.fromScale(math.clamp((level - from) / math.max(to - from, 1), 0, 1), 1)
		xpText.Text = string.format("%s / %s to reach %s", Config.FormatRate(level), Config.FormatRate(to), Config.Zones[reachZone + 1].Name)
	end
	updatePowerUI(pct)
end

coins.Changed:Connect(refresh)
strength.Changed:Connect(refresh)
player:GetAttributeChangedSignal("PowerPct"):Connect(refresh)
player:GetAttributeChangedSignal("TrainXP"):Connect(refresh)
player:GetAttributeChangedSignal("BagTier"):Connect(refresh)
for _, value in ipairs(inventory:GetChildren()) do
	value.Changed:Connect(function()
		refreshCollection()
		refresh()
	end)
end
player:GetAttributeChangedSignal("Discovered"):Connect(refreshCollection)
refreshCollection()
refresh()

-- Barre des zones (en haut) : couleur et nom de chaque zone ------------------------------------
local zoneBar = Instance.new("Frame")
zoneBar.AnchorPoint = Vector2.new(0.5, 0)
zoneBar.Position = UDim2.new(0.5, 0, 0, 22)
zoneBar.Size = UDim2.new(0.68, 0, 0, 58)
zoneBar.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
zoneBar.BorderSizePixel = 0
zoneBar.Parent = gui
-- collée le plus haut possible : on remonte dans la zone de la barre Roblox (centrée, elle ne touche pas
-- ses boutons dans les coins), en gardant 24 px au-dessus pour la photo du joueur qui dépasse pendant le lancer
local ZONEBAR_TOP = 24
local function placeZoneBar()
	local inset = game:GetService("GuiService"):GetGuiInset()
	-- l'interface peut être réduite (téléphone) : on divise par l'échelle pour garder la même place à l'écran ;
	-- sur téléphone la barre est décalée à droite pour ne pas passer sous les boutons Roblox (menu, chat, micro)
	local sc = gui:FindFirstChild("ScreenScale")
	local s = sc and sc.Scale or 1
	local mobile = player:GetAttribute("MobileUI") == true
	zoneBar.Position = UDim2.new(mobile and 0.6 or 0.5, 0, 0, (ZONEBAR_TOP - inset.Y) / s)
	zoneBar.Size = UDim2.new(mobile and 0.55 or 0.68, 0, 0, 58)
	if placeTutorialBanner then placeTutorialBanner(inset.Y, s, mobile) end
end
placeZoneBar()
task.spawn(function()
	for _ = 1, 10 do -- l'encart de la barre Roblox peut changer au chargement
		task.wait(0.5)
		placeZoneBar()
	end
end)
local zoneBarSize = Instance.new("UISizeConstraint")
zoneBarSize.MinSize = Vector2.new(560, 58)
zoneBarSize.MaxSize = Vector2.new(900, 58)
zoneBarSize.Parent = zoneBar
local zoneBarStroke = Instance.new("UIStroke")
zoneBarStroke.Thickness = 2
zoneBarStroke.Color = Color3.new(1, 1, 1)
zoneBarStroke.Parent = zoneBar

local zoneCount = #Config.Zones
for i, zone in ipairs(Config.Zones) do
	local seg = Instance.new("Frame")
	seg.BorderSizePixel = 0
	seg.BackgroundColor3 = zone.Color
	seg.Position = UDim2.fromScale((i - 1) / zoneCount, 0)
	seg.Size = UDim2.fromScale(1 / zoneCount, 1)
	seg.Parent = zoneBar

	-- le texte occupe toute la hauteur de la barre : plus grand, donc plus lisible
	local nameText = Instance.new("TextLabel")
	nameText.BackgroundTransparency = 1
	nameText.Position = UDim2.fromScale(0.03, 0)
	nameText.Size = UDim2.fromScale(0.94, 1)
	nameText.Font = Enum.Font.GothamBlack
	nameText.TextSize = 15
	nameText.TextWrapped = true
	nameText.TextXAlignment = Enum.TextXAlignment.Center
	nameText.TextYAlignment = Enum.TextYAlignment.Center
	nameText.TextColor3 = Color3.new(1, 1, 1)
	nameText.Text = zone.Name
	nameText.Parent = seg
	-- contour noir épais : le texte blanc reste lisible sur toutes les couleurs de zone
	local nameStroke = Instance.new("UIStroke")
	nameStroke.Thickness = 2.5
	nameStroke.Color = Color3.fromRGB(10, 10, 16)
	nameStroke.LineJoinMode = Enum.LineJoinMode.Round
	nameStroke.Parent = nameText
end

-- repère : la photo de profil du joueur défile le long de la barre pendant le coup,
-- avec le compteur de chance qui augmente en dessous
local zoneMarker = Instance.new("Frame")
zoneMarker.BackgroundTransparency = 1
zoneMarker.Size = UDim2.fromOffset(0, 0)
zoneMarker.Position = UDim2.fromScale(0, 0)
zoneMarker.ZIndex = 5
zoneMarker.Visible = false
zoneMarker.Parent = zoneBar

local avatarImage = Instance.new("ImageLabel")
avatarImage.AnchorPoint = Vector2.new(0.5, 0.5)
avatarImage.Size = UDim2.fromOffset(46, 46)
avatarImage.Position = UDim2.fromOffset(0, 2) -- dépasse au-dessus de la barre
avatarImage.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
avatarImage.ZIndex = 6
avatarImage.Parent = zoneMarker
round(avatarImage, 23)
local avatarStroke = Instance.new("UIStroke")
avatarStroke.Thickness = 3
avatarStroke.Color = Color3.new(1, 1, 1)
avatarStroke.Parent = avatarImage

task.spawn(function()
	local ok, content = pcall(function()
		return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
	end)
	if ok then
		avatarImage.Image = content
	end
end)

local markerLabel = Instance.new("TextLabel")
markerLabel.AnchorPoint = Vector2.new(0.5, 0)
markerLabel.Position = UDim2.fromOffset(0, 64)
markerLabel.Size = UDim2.fromOffset(84, 32)
markerLabel.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
markerLabel.Font = Enum.Font.GothamBlack
markerLabel.TextSize = 20
markerLabel.TextColor3 = Color3.new(1, 1, 1)
markerLabel.ZIndex = 6
markerLabel.Parent = zoneMarker
round(markerLabel, 8)
local markerLabelStroke = Instance.new("UIStroke")
markerLabelStroke.Thickness = 2
markerLabelStroke.Color = Color3.new(1, 1, 1)
markerLabelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
markerLabelStroke.Parent = markerLabel

local markerAnim
local function setMarker(progress, luck)
	zoneMarker.Position = UDim2.fromScale(progress, 0)
	markerLabel.Text = string.format("x%.1f", luck)
end

function hideMarker()
	if markerAnim then
		markerAnim:Disconnect()
		markerAnim = nil
	end
	zoneMarker.Visible = false
end

-- la jauge vient d'être stoppée : la photo attend au départ de la barre
function markStart()
	hideMarker()
	setMarker(0, 1)
	zoneMarker.Visible = true
end

-- le coup part : la photo avance avec le gant, la chance monte en continu
function runMarker(info)
	local dist = math.max(Config.LaunchZ - info.target.Z, 0)
	if markerAnim then
		markerAnim:Disconnect()
	end
	zoneMarker.Visible = true
	markerAnim = RunService.RenderStepped:Connect(function()
		local t = workspace:GetServerTimeNow() - info.startTime
		local f
		if t <= 0 then
			f = 0
		elseif t < info.flightTime then
			local u = t / info.flightTime
			f = Config.FlightProgress(t, info.flightTime, dist) -- même avancée que le coussin
		else
			f = 1
		end
		local d = dist * f
		local index, fraction = Config.GetZoneProgress(d)
		setMarker((index - 1 + fraction) / zoneCount, Config.GetLuck(d) * gloveLuck() * Config.LuckEventMult(workspace:GetServerTimeNow()) * Config.PassMult(player, "Luck") * (((player:GetAttribute("LuckBoostUntil") or 0) > workspace:GetServerTimeNow()) and Config.LuckBoostMult or 1))
		if f >= 1 then
			markerAnim:Disconnect()
			markerAnim = nil
		end
	end)
end

-- Jauge : démarre quand le joueur arrive sur la planche ------------------------------
local active = false
local stopped = false
local startTime = 0
local sessionId = 0

local function setAutoRotate(value)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutoRotate = value
	end
end

local function hideGauge(keepFacing)
	active = false
	gaugeFrame.Visible = false
	-- pendant la séquence, le perso garde son orientation (sinon il se tourne vers la caméra mise en scène,
	-- qui se recale sur lui : rotation en boucle). Elle est rendue à la fin de la séquence.
	if not keepFacing then
		setAutoRotate(true)
	end
end

gaugeStart.OnClientEvent:Connect(function(serverStartTime, gaugeAt, lucky)
	sessionId += 1
	-- toute l'interface disparaît jusqu'au retour de la caméra sur le joueur (sécurité : retour forcé après 40 s)
	gui.Enabled = false
	local mySession = sessionId
	task.delay(40, function()
		if sessionId == mySession then
			gui.Enabled = true
		end
	end)
	active = true
	stopped = false
	startTime = gaugeAt or serverStartTime -- la jauge tourne dès l'entrée sur la plaque
	titleLabel.Text = "PUNCH!"
	titleLabel.TextColor3 = Color3.new(1, 1, 1)
	gaugeFrame.Visible = false
	hideMarker()

	-- le joueur se met face au couloir et attend le clic
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		root.CFrame = CFrame.new(root.Position)
	end
	setAutoRotate(false)
end)

-- Après le clic : approche réelle (le client est propriétaire physique de son perso) puis séquence mise en scène
local function startSequence(seqStart, lucky)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local strike = character and character:GetAttribute("StrikeCF")
	if root and humanoid and typeof(strike) == "CFrame" then
		local mySession = sessionId
		root.CFrame = CFrame.new(strike.Position + Vector3.new(0, 0, Config.RunDistance))
		root.AssemblyLinearVelocity = Vector3.zero
		-- l'Humanoid s'arrête ~0,8 stud avant sa cible : on vise un peu plus loin pour qu'il s'arrête pile au point de frappe
		humanoid:MoveTo(strike.Position - Vector3.new(0, 0, 0.8))
		task.delay(Config.RunTime, function()
			if sessionId == mySession and root.Parent and (root.Position - strike.Position).Magnitude > 0.6 then
				root.CFrame = strike -- arrivée pile au point de frappe
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end)
	end
	ItemVisuals.StartCombo(seqStart, seqStart + Config.GaugeDelay, lucky)
end

gaugeCancel.OnClientEvent:Connect(function()
	ItemVisuals.CancelCombo(true)
	ItemVisuals.ExitFocus()
	hideGauge()
	gui.Enabled = true
end)
player.CharacterAdded:Connect(function()
	ItemVisuals.CancelCombo(true)
	ItemVisuals.ExitFocus()
	hideGauge()
	gui.Enabled = true
end)

local function currentPosition()
	return Config.GaugePosition(workspace:GetServerTimeNow() - startTime)
end

local function getAim()
	local look = workspace.CurrentCamera.CFrame.LookVector
	local yaw = math.atan2(look.X, -look.Z)
	return math.clamp(yaw, -Config.MaxAimAngle, Config.MaxAimAngle)
end

local function stopGauge()
	if not active or stopped or not gaugeFrame.Visible then return end
	stopped = true
	local clickTime = workspace:GetServerTimeNow()
	setCursor(Config.GaugePosition(clickTime - startTime))
	gaugeStop:FireServer(clickTime, 0)
end

gaugeResult.OnClientEvent:Connect(function(p, lucky, seqStart)
	if not active then return end
	stopped = true
	startSequence(seqStart or workspace:GetServerTimeNow(), lucky)
	local zone = Config.GetPowerZone(p, currentBagTier())
	local distance = Config.GetThrowDistance(strength.Value, zone.Multiplier, (player:GetAttribute("PowerPct") or 100) / 100)
	setCursor(p)
	-- le sac de frappe augmente le multiplicateur de la frappe
	titleLabel.Text = lucky and "LUCKY PUNCH  ×4!" or (zone.Label ~= "" and (zone.Label .. "  •  ") or "") .. "Multiplier ×" .. Config.FormatMultiplier(zone.Multiplier)
	markStart()
	titleLabel.TextColor3 = lucky and Color3.fromRGB(255, 215, 80) or zone.Color
	pulseGauge()
	if zone.Perfect then
		-- clic parfait : gros « PERFECT! » (sauf si le cut-in SUPER est actif : il devient « ULTRA PUNCH! »)
		-- (2026-11-30, joueur : pas de texte ni de gros effet lumineux) : plus de bandeau PERFECT! ni de flash
		ItemVisuals.Shake(0.7, 0.25)
	end
	local id = sessionId
	task.delay(Config.GaugeDelay + Config.PunchWindup + Config.GetFlightTime(distance) + Config.PunchHold, function()
		if sessionId == id then
			setAutoRotate(true)
		end
	end)
	-- la jauge ne reste qu'un instant après le clic : elle a disparu avant que le coussin ne parte
	task.delay(0.22, function() -- la jauge s'efface dès le début de la séquence
		if sessionId == id then
			hideGauge(true)
		end
	end)
end)

local function isStopInput(input)
	local t = input.UserInputType
	return t == Enum.UserInputType.MouseButton1
		or t == Enum.UserInputType.Touch
		or input.KeyCode == Enum.KeyCode.E
		or input.KeyCode == Enum.KeyCode.ButtonR2 -- manette
		or input.KeyCode == Enum.KeyCode.ButtonX
		or input.KeyCode == Enum.KeyCode.ButtonA
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if isStopInput(input) then
		stopGauge()
	end
end)

RunService.RenderStepped:Connect(function()
	if active and not stopped then
		-- la jauge apparaît au moment du coup final
		if not gaugeFrame.Visible and workspace:GetServerTimeNow() >= startTime then
			showGauge()
		end
		setCursor(currentPosition())
	end
end)

-- Enclos du ring des trophées : objets exposés, choix de l'objet, récolte ---------------------
do
	local ProximityPromptService = game:GetService("ProximityPromptService")
	local placeItem = remotes:WaitForChild("PlaceItem")
	local slotCollected = remotes:WaitForChild("SlotCollected")
	local ring = workspace:WaitForChild(Config.RingName, 20)

	local accents = {
		Color3.fromRGB(215, 40, 50), Color3.fromRGB(40, 100, 230),
		Color3.fromRGB(50, 170, 90), Color3.fromRGB(160, 80, 230),
	}

	-- message à la récolte
	slotCollected.OnClientEvent:Connect(function(_, amount)
		toast(string.format("+$%s collected!", Config.Format(amount)), true)
	end)

	-- enclos du joueur (affiché sous le tableau des pièces)
	local enclosureLabel = newLabel(gui, UDim2.fromOffset(300, 24), UDim2.fromOffset(14, 14), "", 17)
	enclosureLabel.TextStrokeTransparency = 0.4
	enclosureLabel.Visible = false -- plus de texte « Ta base » en haut

	-- Panneau d'achat de l'étage VIP : copie locale, visible seulement par le propriétaire de la base
	local panelTemplates = ReplicatedStorage:WaitForChild("PanneauxEtageGabarits")
	local clientPanels = Instance.new("Folder")
	clientPanels.Name = "ClientPanneauEtage"
	clientPanels.Parent = workspace
	local panelBuiltFor
	local panelGui, panelButton, panelStroke
	local function buildPanel()
		local e = player:GetAttribute("Enclosure")
		if e == panelBuiltFor then return end
		panelBuiltFor = e
		clientPanels:ClearAllChildren()
		if panelGui then
			panelGui:Destroy()
			panelGui, panelButton = nil, nil
		end
		local template = e and panelTemplates:FindFirstChild("Etage" .. e)
		if not template then return end
		local board
		for _, part in ipairs(template:GetChildren()) do
			local clone = part:Clone()
			clone.Parent = clientPanels
			if clone:IsA("BasePart") and clone.Name:match("^Panneau%d+$") then
				board = clone
			end
		end
		-- plus de touche E : on retire l'ancienne invite et l'ancien texte
		for _, d in ipairs(clientPanels:GetDescendants()) do
			if d:IsA("ProximityPrompt") or d:IsA("SurfaceGui") then
				d:Destroy()
			end
		end
		if not board then return end

		-- bouton vert posé sur le panneau : on clique dessus (ou on le touche sur mobile) pour acheter
		panelGui = Instance.new("SurfaceGui")
		panelGui.Name = "BoutonEtage"
		panelGui.Adornee = board
		panelGui.Face = Enum.NormalId.Front
		panelGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		panelGui.PixelsPerStud = 40
		panelGui.LightInfluence = 0
		panelGui.ResetOnSpawn = false
		panelGui.Active = true
		panelGui.Parent = player:WaitForChild("PlayerGui")

		local button = Instance.new("TextButton")
		button.Name = "Acheter"
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Position = UDim2.fromScale(0.5, 0.5)
		button.Size = UDim2.fromScale(0.9, 0.78)
		button.BackgroundColor3 = Color3.fromRGB(60, 190, 95)
		button.AutoButtonColor = false
		button.Font = Enum.Font.GothamBlack
		button.TextScaled = true
		button.TextColor3 = Color3.new(1, 1, 1)
		button.Text = Config.Format(Config.VitrineCosts[1])
		button.Parent = panelGui
		round(button, 22)
		local textPad = Instance.new("UIPadding")
		textPad.PaddingTop = UDim.new(0.14, 0)
		textPad.PaddingBottom = UDim.new(0.14, 0)
		textPad.Parent = button
		local textStroke = Instance.new("UIStroke")
		textStroke.Thickness = 2.5
		textStroke.Color = Color3.fromRGB(10, 70, 30)
		textStroke.Parent = button
		panelStroke = textStroke
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Thickness = 5
		edge.Color = Color3.fromRGB(255, 255, 255)
		edge.Parent = button
		local shine = Instance.new("UIGradient")
		shine.Rotation = 90
		shine.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 150, 150))
		shine.Parent = button

		button.MouseEnter:Connect(function()
			TweenService:Create(button, TweenInfo.new(0.12), {Size = UDim2.fromScale(0.94, 0.82)}):Play()
		end)
		button.MouseLeave:Connect(function()
			TweenService:Create(button, TweenInfo.new(0.12), {Size = UDim2.fromScale(0.9, 0.78)}):Play()
		end)
		button.Activated:Connect(function()
			TweenService:Create(button, TweenInfo.new(0.08), {Size = UDim2.fromScale(0.84, 0.72)}):Play()
			task.delay(0.1, function()
				if button.Parent then
					TweenService:Create(button, TweenInfo.new(0.12), {Size = UDim2.fromScale(0.9, 0.78)}):Play()
				end
			end)
			-- avant l'étage : on achète l'étage (5M) ; ensuite le même panneau débloque les vitrines suivantes
			if player:GetAttribute("Etage") == true then
				unlockVitrine:FireServer()
			else
				buyEtage:FireServer()
			end
		end)
		panelButton = button
	end
	buildPanel()
	player:GetAttributeChangedSignal("Enclosure"):Connect(buildPanel)

	-- Inventaire : barre en bas au centre. Les objets gagnés arrivent ici ; on en choisit un puis on le
	-- pose sur un piédestal avec la touche E.
	local selectedId -- objet pris en main (nil = mains vides)
	local holdRemote = remotes:WaitForChild("HoldItem")
	local lastHeld = nil
	local justAdded = {}   -- [objet] = instant d'arrivée : la case « saute » quand l'objet apparaît
	local currentList = {}
	local refreshInventoryWindow -- fenêtre Inventaire (sac à dos), définie plus bas

	local hotbar = Instance.new("Frame")
	hotbar.AnchorPoint = Vector2.new(0.5, 1)
	hotbar.Position = UDim2.new(0.5, 0, 1, -14)
	hotbar.Size = UDim2.fromOffset(9 * 62 + 8 * 6 + 16, 78) -- 9 cases de 62 px
	hotbar.BackgroundColor3 = Color3.fromRGB(18, 18, 26)
	hotbar.BackgroundTransparency = 0.12
	hotbar.Parent = gui
	round(hotbar, 18)
	local hotStroke = Instance.new("UIStroke")
	hotStroke.Thickness = 2
	hotStroke.Color = Color3.new(1, 1, 1)
	hotStroke.Transparency = 0.75
	hotStroke.Parent = hotbar

	local hotList = Instance.new("Frame")
	hotList.Size = UDim2.new(1, -16, 1, -8)
	hotList.Position = UDim2.fromOffset(8, 4)
	hotList.BackgroundTransparency = 1
	hotList.BorderSizePixel = 0
	hotList.Parent = hotbar
	local hotLayout = Instance.new("UIListLayout")
	hotLayout.FillDirection = Enum.FillDirection.Horizontal
	hotLayout.Padding = UDim.new(0, 6)
	hotLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	hotLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	hotLayout.SortOrder = Enum.SortOrder.LayoutOrder
	hotLayout.Parent = hotList

	local hotEmpty = newLabel(hotbar, UDim2.new(1, -24, 1, 0), UDim2.fromOffset(12, 0), "Inventory empty: punch from the black plank to win trophies!", 15)
	hotEmpty.TextXAlignment = Enum.TextXAlignment.Center
	hotEmpty.TextWrapped = true
	hotEmpty.TextColor3 = Color3.fromRGB(170, 170, 190)

	local hotMore = newLabel(gui, UDim2.fromOffset(200, 16), UDim2.new(0.5, (9 * 62 + 8 * 6 + 16) / 2 - 200, 1, -94), "", 12)
	hotMore.AnchorPoint = Vector2.new(0, 1)
	hotMore.TextXAlignment = Enum.TextXAlignment.Right
	hotMore.TextColor3 = Color3.fromRGB(190, 190, 210)
	hotMore.TextStrokeTransparency = 0.4
	local selLabel = newLabel(gui, UDim2.fromOffset(640, 22), UDim2.new(0.5, 0, 1, -104), "", 15)
	selLabel.AnchorPoint = Vector2.new(0.5, 1)
	selLabel.TextXAlignment = Enum.TextXAlignment.Center
	selLabel.TextStrokeTransparency = 0.3

	local function placedCount(id)
		local n = 0
		for i = 1, Config.SlotCount do
			local slot = slotsFolder:FindFirstChild("Slot" .. i)
			if slot and slot.Item.Value == id then
				n += 1
			end
		end
		return n
	end
	local function availableOf(item)
		return inventory[item.Id].Value - placedCount(item.Id)
	end

	-- icône 3D d'un objet (ViewportFrame)
	local function makeIcon(item, parent)
		local vp = Instance.new("ViewportFrame")
		vp.BackgroundTransparency = 1
		vp.Size = UDim2.fromScale(1, 1)
		vp.Ambient = Color3.fromRGB(190, 190, 205)
		vp.LightColor = Color3.new(1, 1, 1)
		vp.LightDirection = Vector3.new(0.3, -0.6, 1)
		vp.Parent = parent
		local model = ItemVisuals.BuildItem(item)
		model.Parent = vp
		local cf, size = model:GetBoundingBox()
		local camera = Instance.new("Camera")
		camera.FieldOfView = 30
		local dist = (size.Magnitude / 2) / math.tan(math.rad(15)) * 1.05
		camera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, size.Y * 0.12, -dist), cf.Position)
		camera.Parent = vp
		vp.CurrentCamera = camera
		return vp
	end

	local SLOT_COUNT, SLOT_SIZE = 9, 62
	local hotOffset = 0 -- décalage de la fenêtre de 9 cases quand il y a plus de 9 objets (scroll)

	local function rebuildHotbar()
		for _, child in ipairs(hotList:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local list = {}
		for _, item in ipairs(sortedItems) do
			local available = availableOf(item)
			if available > 0 then
				table.insert(list, {item = item, count = available})
			end
		end
		local valid = false
		for _, e in ipairs(list) do
			if e.item.Id == selectedId then valid = true end
		end
		if not valid then
			selectedId = nil -- l'objet tenu n'est plus disponible (posé sur un socle) : mains vides
		end
		-- la barre montre les 9 premiers objets ; les suivants sont dans l'inventaire (bouton sac à dos)
		hotOffset = 0
		local visible = {}
		for i = 1, SLOT_COUNT do
			visible[i] = list[i]
		end
		currentList = visible -- touches 1 à 9 = les 9 cases affichées
		hotEmpty.Visible = false
		if #list > SLOT_COUNT then
			hotMore.Text = string.format("+%d in backpack", #list - SLOT_COUNT)
		else
			hotMore.Text = ""
		end

		for order = 1, SLOT_COUNT do
			local e = visible[order]
			if not e then
				-- case vide, prête à accueillir un trophée
				local empty = Instance.new("Frame")
				empty.Name = "Vide" .. order
				empty.Size = UDim2.fromOffset(SLOT_SIZE, SLOT_SIZE)
				empty.LayoutOrder = order
				empty.BackgroundColor3 = Color3.fromRGB(30, 30, 44)
				empty.BackgroundTransparency = 0.4
				empty.Parent = hotList
				round(empty, 12)
				local emptyStroke = Instance.new("UIStroke")
				emptyStroke.Thickness = 1.5
				emptyStroke.Color = Color3.new(1, 1, 1)
				emptyStroke.Transparency = 0.82
				emptyStroke.Parent = empty
				local emptyKey = newLabel(empty, UDim2.fromOffset(20, 14), UDim2.new(1, -24, 0, 3), tostring(order), 11)
				emptyKey.TextXAlignment = Enum.TextXAlignment.Right
				emptyKey.TextColor3 = Color3.fromRGB(140, 140, 160)
				emptyKey.TextStrokeTransparency = 1
				continue
			end
			local item, count = e.item, e.count
			local rarity = Config.Rarities[item.Rarity]
			local selected = item.Id == selectedId

			local button = Instance.new("TextButton")
			button.Name = item.Id
			button.Size = UDim2.fromOffset(SLOT_SIZE, SLOT_SIZE)
			button.LayoutOrder = order
			button.Text = ""
			button.AutoButtonColor = false
			button.BackgroundColor3 = rarity.Color:Lerp(Color3.new(0, 0, 0), 0.72)
			button.Parent = hotList
			round(button, 12)
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = selected and 3 or 2
			stroke.Color = selected and Color3.new(1, 1, 1) or rarity.Color
			stroke.Parent = button

			makeIcon(item, button)

			if count > 1 then
				local countLabel = newLabel(button, UDim2.fromOffset(34, 16), UDim2.fromOffset(4, 2), "x" .. count, 13)
				countLabel.Font = Enum.Font.GothamBlack
				countLabel.TextStrokeTransparency = 0.3
				countLabel.ZIndex = 4
			end
			local incomeText = newLabel(button, UDim2.fromOffset(58, 13), UDim2.new(1, -61, 1, -15), "+" .. Config.FormatRate(Config.GetIncome(item)) .. "/s", 10)
			incomeText.TextXAlignment = Enum.TextXAlignment.Right
			incomeText.TextColor3 = Color3.fromRGB(120, 255, 140)
			incomeText.TextStrokeTransparency = 0.3
			incomeText.ZIndex = 4
			local keyText = newLabel(button, UDim2.fromOffset(20, 14), UDim2.new(1, -24, 0, 3), tostring(order), 11)
			keyText.TextXAlignment = Enum.TextXAlignment.Right
			keyText.TextColor3 = Color3.fromRGB(200, 200, 215)
			keyText.TextStrokeTransparency = 0.4
			keyText.ZIndex = 4

			button.Activated:Connect(function()
				-- clic : prendre l'objet en main ; re-clic : le ranger
				selectedId = (selectedId ~= item.Id) and item.Id or nil
				rebuildHotbar()
			end)

			-- un objet qui vient d'arriver « saute » dans sa case
			if justAdded[item.Id] and os.clock() - justAdded[item.Id] < 5 then
				justAdded[item.Id] = nil
				local scale = Instance.new("UIScale")
				scale.Scale = 0.5
				scale.Parent = button
				TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
				stroke.Thickness = 6
				TweenService:Create(stroke, TweenInfo.new(0.6), {Thickness = selected and 3 or 2}):Play()
			end
		end

		-- aucun texte au-dessus de la barre : seul le contour blanc indique l'objet tenu
		selLabel.Text = ""
		if selectedId ~= lastHeld then
			lastHeld = selectedId
			holdRemote:FireServer(selectedId or "")
		end
		if refreshInventoryWindow then refreshInventoryWindow() end
	end

	function notifyNewItem(itemId)
		justAdded[itemId] = os.clock()
	end

	-- l'objet gagné s'envole vers l'inventaire
	function flyToHotbar(item)
		local fly = makeIcon(item, gui)
		fly.AnchorPoint = Vector2.new(0.5, 0.5)
		fly.Size = UDim2.fromOffset(170, 170)
		fly.Position = UDim2.fromScale(0.5, 0.42)
		fly.ZIndex = 30
		TweenService:Create(fly, TweenInfo.new(0.75, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {
			Position = UDim2.new(0.5, 0, 1, -53),
			Size = UDim2.fromOffset(56, 56),
		}):Play()
		task.delay(0.85, function()
			fly:Destroy()
		end)
	end


	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		-- manette : R1 = objet suivant, L1 = objet précédent (au bout de la liste : mains vides)
		if input.KeyCode == Enum.KeyCode.ButtonR1 or input.KeyCode == Enum.KeyCode.ButtonL1 then
			local sw = gui:FindFirstChild("ShopWindow")
			if sw and sw.Visible then return end -- dans la boutique, L1/R1 changent d'onglet
			local count = #currentList
			if count == 0 then return end
			local idx = 0
			for i, entry in ipairs(currentList) do
				if entry.item.Id == selectedId then idx = i end
			end
			idx += (input.KeyCode == Enum.KeyCode.ButtonR1) and 1 or -1
			if idx < 0 then idx = count end
			selectedId = (idx >= 1 and idx <= count) and currentList[idx].item.Id or nil
			rebuildHotbar()
			return
		end
		local n = input.KeyCode.Value - Enum.KeyCode.One.Value + 1
		if n >= 1 and n <= 9 and currentList[n] then
			local id = currentList[n].item.Id
			selectedId = (selectedId ~= id) and id or nil
			rebuildHotbar()
		end
	end)

	-- Inventaire : bouton carré avec un sac à dos en pixel art (à côté des réglages) ------------------------
	do
		local placeBestRemote = remotes:WaitForChild("PlaceBest")
		local invBtn = newButton("", UDim2.fromOffset(46, 46), Color3.fromRGB(28, 26, 44))
		invBtn.Name = "InventoryButton"
		invBtn.AnchorPoint = Vector2.new(0, 0.5)
		invBtn.Position = UDim2.new(0, 72, 0.5, -86) -- à droite du bouton Réglages
		invBtn.Parent = gui
		local BAG = {
			"...XXXXX...",
			"..X.....X..",
			".XXXXXXXXX.",
			"XBBBBBBBBBX",
			"XBBBBBBBBBX",
			"XBYYYYYYYBX",
			"XBYBBOBBYBX",
			"XBYYYYYYYBX",
			"XBBBBBBBBBX",
			"XBBBBBBBBBX",
			".XXXXXXXXX.",
		}
		local COLORS = {
			X = Color3.fromRGB(90, 52, 26), B = Color3.fromRGB(176, 108, 52),
			Y = Color3.fromRGB(120, 72, 34), O = Color3.fromRGB(255, 205, 60),
		}
		local PX = 3
		local icon = Instance.new("Frame")
		icon.Name = "BagIcon"
		icon.BackgroundTransparency = 1
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = UDim2.fromOffset(#BAG[1] * PX, #BAG * PX)
		icon.ZIndex = 3
		icon.Parent = invBtn
		for r, line in ipairs(BAG) do
			for c = 1, #line do
				local ch = line:sub(c, c)
				if COLORS[ch] then
					local px = Instance.new("Frame")
					px.BorderSizePixel = 0
					px.Size = UDim2.fromOffset(PX, PX)
					px.Position = UDim2.fromOffset((c - 1) * PX, (r - 1) * PX)
					px.BackgroundColor3 = COLORS[ch]
					px.ZIndex = 3
					px.Parent = icon
				end
			end
		end
		local bagScale = Instance.new("UIScale")
		bagScale.Parent = icon
		invBtn.MouseEnter:Connect(function() bagScale.Scale = 1.12 end)
		invBtn.MouseLeave:Connect(function() bagScale.Scale = 1 end)
		-- petit compteur d'objets en plus des 9 de la barre
		local badge = newLabel(invBtn, UDim2.fromOffset(26, 18), UDim2.new(1, -14, 0, -8), "", 13)
		badge.Name = "Badge"
		badge.Font = Enum.Font.Arcade
		badge.TextXAlignment = Enum.TextXAlignment.Center
		badge.BackgroundColor3 = Color3.fromRGB(230, 50, 60)
		badge.BackgroundTransparency = 0
		badge.ZIndex = 6
		badge.Visible = false

		local win = Instance.new("Frame")
		win.Name = "InventoryWindow"
		win.AnchorPoint = Vector2.new(0.5, 0.5)
		win.Position = UDim2.fromScale(0.5, 0.48)
		win.Size = UDim2.fromOffset(600, 450)
		win.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
		win.Active = true
		win.Visible = false
		win.Parent = gui
		round(win, 16)
		local title = newLabel(win, UDim2.new(1, -370, 0, 36), UDim2.fromOffset(16, 12), "Inventory", 26)
		title.Font = Enum.Font.GothamBlack
		local close = newButton("X", UDim2.fromOffset(40, 40), Color3.fromRGB(190, 50, 50))
		close.Position = UDim2.new(1, -52, 0, 12)
		close.Parent = win
		close.Activated:Connect(function() win.Visible = false end)
		local best = newButton("PLACE BEST", UDim2.fromOffset(170, 40), Color3.fromRGB(0, 170, 90))
		best.Name = "PlaceBest"
		best.Position = UDim2.new(1, -232, 0, 12)
		best.Font = Enum.Font.Arcade
		best.Parent = win
		best.Activated:Connect(function() placeBestRemote:FireServer() end)

		-- Cadeau (créateur du jeu uniquement ; le serveur revérifie) : offrir le trophée tenu à un joueur du serveur
		local giftRemote = remotes:WaitForChild("GiftItem")
		local gift = newButton("GIFT", UDim2.fromOffset(110, 40), Color3.fromRGB(170, 70, 220))
		gift.Name = "GiftButton"
		gift.Position = UDim2.new(1, -350, 0, 12)
		gift.Font = Enum.Font.Arcade
		gift.Visible = player:GetAttribute("IsCreator") == true
		gift.Parent = win
		player:GetAttributeChangedSignal("IsCreator"):Connect(function()
			gift.Visible = player:GetAttribute("IsCreator") == true
		end)
		local picker = Instance.new("Frame")
		picker.Name = "GiftPicker"
		picker.Size = UDim2.fromScale(1, 1)
		picker.BackgroundColor3 = Color3.fromRGB(10, 8, 20)
		picker.BackgroundTransparency = 0
		picker.BorderSizePixel = 0
		picker.Active = true
		picker.ZIndex = 20
		picker.Visible = false
		picker.Parent = win
		local pickTitle = newLabel(picker, UDim2.new(1, -140, 0, 30), UDim2.fromOffset(16, 14), "", 18)
		pickTitle.Font = Enum.Font.Arcade
		pickTitle.TextColor3 = Color3.fromRGB(230, 170, 255)
		pickTitle.ZIndex = 21
		local pickClose = newButton("CANCEL", UDim2.fromOffset(110, 36), Color3.fromRGB(190, 50, 50))
		pickClose.Position = UDim2.new(1, -126, 0, 10)
		pickClose.Font = Enum.Font.Arcade
		pickClose.ZIndex = 21
		pickClose.Parent = picker
		pickClose.Activated:Connect(function() picker.Visible = false end)
		-- n'importe quel joueur Roblox : pseudo (reçu tout de suite s'il joue, sinon à sa prochaine connexion)
		local nameBox = Instance.new("TextBox")
		nameBox.Name = "GiftName"
		nameBox.Size = UDim2.new(1, -160, 0, 38)
		nameBox.Position = UDim2.fromOffset(16, 54)
		nameBox.BackgroundColor3 = Color3.fromRGB(30, 26, 54)
		nameBox.BorderSizePixel = 0
		nameBox.Font = Enum.Font.Arcade
		nameBox.TextSize = 18
		nameBox.TextColor3 = Color3.new(1, 1, 1)
		nameBox.PlaceholderText = "Username (any player)"
		nameBox.PlaceholderColor3 = Color3.fromRGB(140, 140, 170)
		nameBox.Text = ""
		nameBox.ClearTextOnFocus = false
		nameBox.ZIndex = 21
		nameBox.Parent = picker
		local boxStroke = Instance.new("UIStroke")
		boxStroke.Color = Color3.fromRGB(170, 70, 220)
		boxStroke.Thickness = 2
		boxStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		boxStroke.Parent = nameBox
		local sendName = newButton("SEND", UDim2.fromOffset(120, 38), Color3.fromRGB(60, 170, 90))
		sendName.Position = UDim2.new(1, -136, 0, 54)
		sendName.Font = Enum.Font.Arcade
		sendName.ZIndex = 21
		sendName.Parent = picker
		local orLabel = newLabel(picker, UDim2.new(1, -32, 0, 18), UDim2.fromOffset(16, 98), "or pick a player in this server:", 13)
		orLabel.TextColor3 = Color3.fromRGB(170, 170, 195)
		orLabel.ZIndex = 21
		local pickList = Instance.new("ScrollingFrame")
		pickList.Position = UDim2.fromOffset(16, 120)
		pickList.Size = UDim2.new(1, -32, 1, -136)
		pickList.BackgroundTransparency = 1
		pickList.BorderSizePixel = 0
		pickList.ScrollBarThickness = 6
		pickList.ZIndex = 21
		pickList.Parent = picker
		local pickLayout = Instance.new("UIListLayout")
		pickLayout.Padding = UDim.new(0, 6)
		pickLayout.Parent = pickList
		pickLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			pickList.CanvasSize = UDim2.fromOffset(0, pickLayout.AbsoluteContentSize.Y / screenScale() + 8)
		end)
		local function openPicker()
			local item = selectedId and Config.ItemsById[selectedId]
			if not item then
				toast("Click a trophy first, then GIFT.", false)
				return
			end
			for _, ch in ipairs(pickList:GetChildren()) do
				if ch:IsA("GuiObject") then ch:Destroy() end
			end
			pickTitle.Text = "Gift " .. item.Name .. " to:"
			local n = 0
			for _, other in ipairs(Players:GetPlayers()) do
				if other ~= player then
					n += 1
					local b = newButton(other.DisplayName .. "  (@" .. other.Name .. ")", UDim2.new(1, -8, 0, 40), Color3.fromRGB(60, 60, 90))
					b.Font = Enum.Font.Arcade
					b.ZIndex = 22
					b.Parent = pickList
					b.Activated:Connect(function()
						giftRemote:FireServer(other.UserId, item.Id, 1)
						picker.Visible = false
					end)
				end
			end
			if n == 0 then
				local l = newLabel(pickList, UDim2.new(1, -8, 0, 40), UDim2.new(), "No other players in this server.", 16)
				l.TextXAlignment = Enum.TextXAlignment.Center
				l.ZIndex = 22
			end
			picker.Visible = true
		end
		gift.Activated:Connect(openPicker)
		sendName.Activated:Connect(function()
			local item = selectedId and Config.ItemsById[selectedId]
			local name = nameBox.Text:gsub("^%s*@?", ""):gsub("%s+$", "")
			if not item or name == "" then return end
			giftRemote:FireServer(name, item.Id, 1)
			picker.Visible = false
		end)
		win:GetPropertyChangedSignal("Visible"):Connect(function()
			if not win.Visible then picker.Visible = false end
		end)
		local hint = newLabel(win, UDim2.new(1, -32, 0, 18), UDim2.fromOffset(16, 56), "Puts your highest-income trophies on your pedestals. Click an item to hold it.", 13)
		hint.TextColor3 = Color3.fromRGB(170, 170, 195)
		hint.TextWrapped = true

		local scroll = Instance.new("ScrollingFrame")
		scroll.Name = "Items"
		scroll.Position = UDim2.fromOffset(16, 82)
		scroll.Size = UDim2.new(1, -32, 1, -98)
		scroll.BackgroundColor3 = Color3.fromRGB(14, 12, 26)
		scroll.BorderSizePixel = 0
		scroll.ScrollBarThickness = 8
		scroll.ScrollingDirection = Enum.ScrollingDirection.Y
		scroll.CanvasSize = UDim2.new()
		scroll.Parent = win
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 8); pad.PaddingLeft = UDim.new(0, 8); pad.PaddingRight = UDim.new(0, 8)
		pad.Parent = scroll
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(78, 78)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = scroll
		-- taille du contenu calculée à la main (AutomaticCanvasSize ne marche pas bien pour une liste cachée)
		grid:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			scroll.CanvasSize = UDim2.fromOffset(0, grid.AbsoluteContentSize.Y / screenScale() + 16)
		end)
		local emptyText = newLabel(win, UDim2.new(1, -32, 0, 40), UDim2.fromOffset(16, 110), "No trophies yet: punch from the black plank!", 16)
		emptyText.TextXAlignment = Enum.TextXAlignment.Center
		emptyText.TextColor3 = Color3.fromRGB(170, 170, 190)
		emptyText.ZIndex = 5

		local lastKey
		refreshInventoryWindow = function()
			-- objets disponibles (pas posés), du plus rentable au moins rentable
			local list, total = {}, 0
			for _, item in ipairs(sortedItems) do
				local n = availableOf(item)
				if n > 0 then
					table.insert(list, {item = item, count = n})
					total += 1
				end
			end
			badge.Text = total > SLOT_COUNT and ("+" .. (total - SLOT_COUNT)) or ""
			badge.Visible = total > SLOT_COUNT
			if not win.Visible then lastKey = nil return end
			table.sort(list, function(a, b)
				local ia, ib = Config.GetIncome(a.item), Config.GetIncome(b.item)
				if ia ~= ib then return ia > ib end
				return a.item.Id < b.item.Id
			end)
			local parts = {tostring(selectedId)}
			for _, e in ipairs(list) do table.insert(parts, e.item.Id .. "=" .. e.count) end
			local key = table.concat(parts, ",")
			if key == lastKey then return end -- rien n'a changé : on ne reconstruit pas les icônes 3D
			lastKey = key
			for _, child in ipairs(scroll:GetChildren()) do
				if child:IsA("GuiButton") then child:Destroy() end
			end
			emptyText.Visible = #list == 0
			for order, e in ipairs(list) do
				local item = e.item
				local rarity = Config.Rarities[item.Rarity]
				local cell = Instance.new("TextButton")
				cell.Name = item.Id
				cell.Text = ""
				cell.AutoButtonColor = false
				cell.LayoutOrder = order
				cell.BackgroundColor3 = rarity.Color:Lerp(Color3.new(0, 0, 0), 0.72)
				cell.BorderSizePixel = 0
				cell.Parent = scroll
				local st = Instance.new("UIStroke")
				st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				st.Thickness = item.Id == selectedId and 3 or 2
				st.Color = item.Id == selectedId and Color3.new(1, 1, 1) or rarity.Color
				st.Parent = cell
				makeIcon(item, cell)
				if e.count > 1 then
					local c = newLabel(cell, UDim2.fromOffset(40, 16), UDim2.fromOffset(4, 2), "x" .. e.count, 13)
					c.Font = Enum.Font.Arcade
					c.TextStrokeTransparency = 0.2
					c.ZIndex = 4
				end
				local inc = newLabel(cell, UDim2.new(1, -6, 0, 14), UDim2.new(0, 3, 1, -16), "+" .. Config.FormatRate(Config.GetIncome(item)) .. "/s", 11)
				inc.TextXAlignment = Enum.TextXAlignment.Right
				inc.TextColor3 = Color3.fromRGB(120, 255, 140)
				inc.TextStrokeTransparency = 0.2
				inc.ZIndex = 4
				cell.Activated:Connect(function()
					selectedId = (selectedId ~= item.Id) and item.Id or nil
					rebuildHotbar()
				end)
			end
		end
		invBtn.Activated:Connect(function()
			win.Visible = not win.Visible
			lastKey = nil
			refreshInventoryWindow()
		end)
		task.defer(refreshInventoryWindow)
	end

	local function myEnclosure()
		return player:GetAttribute("Enclosure")
	end

	-- l'invite d'un piédestal pose l'objet choisi (ou reprend celui qui y est)
	ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
		if who ~= player then return end
		if prompt.Name == "EtagePrompt" then
			return -- géré par la copie locale du panneau
		end
		if prompt.Name ~= "SlotPrompt" then return end
		local pedestal = prompt.Parent
		if not pedestal or pedestal:GetAttribute("Enclosure") ~= myEnclosure() then return end
		local slotIndex = pedestal:GetAttribute("Slot")
		-- vitrine verrouillée : l'invite sert à la débloquer (dans l'ordre)
		if slotIndex > Config.RingSlots then
			local unlocked = player:GetAttribute("Vitrines") or 0
			local n = slotIndex - Config.RingSlots
			if n > unlocked then
				if n == unlocked + 1 then
					unlockVitrine:FireServer()
				else
					toast("Unlock the previous showcase first", false)
				end
				return
			end
		end
		local slotFolder = slotsFolder:FindFirstChild("Slot" .. slotIndex)
		local current = slotFolder and slotFolder.Item.Value or ""
		local item = selectedId and Config.ItemsById[selectedId]
		if item and current ~= item.Id and availableOf(item) > 0 then
			placeItem:FireServer(slotIndex, item.Id)
		elseif current ~= "" then
			placeItem:FireServer(slotIndex, "")
			toast("Item returned to your inventory", true)
		else
			toast("Select an item in your inventory first (bottom)", false)
		end
	end)

	for _, value in ipairs(inventory:GetChildren()) do
		value.Changed:Connect(rebuildHotbar)
	end
	-- tutoriel : le premier trophée est déjà sélectionné, il suffit d'utiliser un socle
	local function tutorialSelect()
		local v = inventory:FindFirstChild(Config.TutorialItem)
		if player:GetAttribute("TutorialStep") == 2 and v and v.Value > 0 and selectedId ~= Config.TutorialItem then
			selectedId = Config.TutorialItem
			rebuildHotbar()
		end
	end
	player:GetAttributeChangedSignal("TutorialStep"):Connect(tutorialSelect)
	if inventory:FindFirstChild(Config.TutorialItem) then
		inventory[Config.TutorialItem].Changed:Connect(tutorialSelect)
	end
	tutorialSelect()
	for i = 1, Config.SlotCount do
		local slot = slotsFolder:WaitForChild("Slot" .. i)
		slot.Item.Changed:Connect(function()
			refresh()
			refreshCollection()
			rebuildHotbar()
		end)
	end
	rebuildHotbar()

	-- objets exposés sur les piédestaux (visibles par tous les joueurs) ----------------
	if ring then
		local itemsFolder = Instance.new("Folder")
		itemsFolder.Name = "ClientEnclosItems"
		itemsFolder.Parent = workspace

		local displays = {}   -- displays[enclos][emplacement]
		local signs = {}      -- panneaux de propriétaire par enclos
		local SCALE = 1.0

		local function makeBillboard(adornee, width, height, offsetY, maxDistance)
			local bb = Instance.new("BillboardGui")
			bb.Adornee = adornee
			bb.Size = UDim2.fromOffset(width, height)
			bb.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
			bb.MaxDistance = maxDistance
			bb.AlwaysOnTop = false
			bb.Parent = gui
			return bb
		end

		for e = 1, Config.EnclosureCount do
			displays[e] = {}
		end

		-- Les éléments de la salle peuvent arriver après le démarrage (streaming) : on les relie dès qu'ils existent.
		local function ensureDisplay(e, s)
			local d = displays[e][s]
			if d then
				if d.pedestal and d.pedestal.Parent then return d end
				-- le socle a disparu (étage supprimé) : on nettoie pour le recréer plus tard
				if d.billboard then d.billboard:Destroy() end
				if d.model then d.model:Destroy() end
				displays[e][s] = nil
				d = nil
			end
			local pedestal = ring:FindFirstChild("Pedestal" .. e .. "_" .. s)
			if not pedestal then return nil end
			local bb = makeBillboard(pedestal, 220, 44, 13, 90)
			bb.Enabled = false
			local nameLabel = newLabel(bb, UDim2.new(1, 0, 0.55, 0), UDim2.new(), "", 15)
			nameLabel.TextXAlignment = Enum.TextXAlignment.Center
			nameLabel.TextStrokeTransparency = 0.2
			local storedLabel = newLabel(bb, UDim2.new(1, 0, 0.45, 0), UDim2.fromScale(0, 0.55), "", 14)
			storedLabel.TextXAlignment = Enum.TextXAlignment.Center
			storedLabel.TextColor3 = Color3.fromRGB(120, 255, 140)
			storedLabel.TextStrokeTransparency = 0.2
			d = {
				pedestal = pedestal, billboard = bb, nameLabel = nameLabel, storedLabel = storedLabel,
				prompt = pedestal:FindFirstChild("SlotPrompt"), itemId = "", model = nil,
			}
			displays[e][s] = d
			return d
		end

		local function ensureSign(e)
			if signs[e] then return signs[e] end
			local banner = ring:FindFirstChild("Banniere" .. e)
			local label = banner and banner:FindFirstChild("Joueur", true)
			if label then
				signs[e] = label
			end
			return label
		end

		local function ownerOf(e)
			for _, other in ipairs(Players:GetPlayers()) do
				if other:GetAttribute("Enclosure") == e then
					return other
				end
			end
		end

		local function storedOf(slotFolder, item)
			local rate = Config.GetIncome(item)
			local elapsed = math.max(workspace:GetServerTimeNow() - slotFolder.Time.Value, 0)
			return math.min(slotFolder.Base.Value + rate * elapsed, rate * Config.SlotCap)
		end

		task.spawn(function()
			while true do
				local mine = myEnclosure()
				local selItem = selectedId and Config.ItemsById[selectedId]
				if mine then
					enclosureLabel.Text = string.format("Your base: #%d", mine)
					enclosureLabel.TextColor3 = accents[mine]
				else
					enclosureLabel.Text = "Server full: no base"
					enclosureLabel.TextColor3 = Color3.fromRGB(255, 120, 120)
				end

				for e = 1, Config.EnclosureCount do
					local owner = ownerOf(e)
					local sign = ensureSign(e)
					if sign then
						sign.Text = owner and owner.DisplayName or "Free"
					end
					local ownerSlots = owner and owner:FindFirstChild("Slots")

					-- bouton d'achat de l'étage VIP (devant la base, côté opposé à l'entraînement)
					if panelButton and mine == e then
						local hasEtage = owner ~= nil and owner:GetAttribute("Etage") == true
						-- prochain achat : l'étage (vitrine 1), puis les vitrines 2 à 6 dans l'ordre
						local nextIndex = hasEtage and ((owner:GetAttribute("Vitrines") or 1) + 1) or 1
						local nextCost = Config.VitrineCosts[nextIndex]
						local nextRobux = nextCost and Config.VitrineRobux[nextIndex]
						panelButton.Visible = true
						if not nextCost then
							panelButton.Text = "ALL UNLOCKED"
						elseif nextRobux then
							panelButton.Text = "SHOWCASE " .. nextIndex .. "\nR$ " .. nextRobux.Price
						elseif hasEtage then
							panelButton.Text = "SHOWCASE " .. nextIndex .. "\n$" .. Config.Format(nextCost)
						else
							panelButton.Text = Config.Format(nextCost)
						end
						local affordable = nextCost ~= nil and (nextRobux ~= nil or coins.Value >= nextCost)
						panelButton.BackgroundColor3 = affordable and Color3.fromRGB(60, 190, 95) or Color3.fromRGB(110, 110, 120)
						if panelStroke then
							panelStroke.Color = affordable and Color3.fromRGB(10, 70, 30) or Color3.fromRGB(40, 40, 48)
						end
					end
					for s = 1, Config.SlotCount do
						local d = ensureDisplay(e, s)
						if d then
							local slotFolder = ownerSlots and ownerSlots:FindFirstChild("Slot" .. s)
							local itemId = slotFolder and slotFolder.Item.Value or ""
							local item = Config.ItemsById[itemId]

							if d.itemId ~= itemId then
								d.itemId = itemId
								if d.model then
									d.model:Destroy()
									d.model = nil
								end
								if item then
									local model = ItemVisuals.BuildItem(item)
									model.Parent = itemsFolder
									model:ScaleTo(SCALE)
									d.model = model
								end
							end

							-- vitrines de l'étage : volet fermé tant qu'elles ne sont pas débloquées (chez le propriétaire)
							local locked = false
							if s > Config.RingSlots then
								local unlockedCount = owner and owner:GetAttribute("Vitrines") or 0
								locked = (s - Config.RingSlots) > unlockedCount
								if not d.cover or not d.cover.Parent then
									d.cover = ring:FindFirstChild("VitrineVolet" .. e .. "_" .. s)
								end
								if d.cover then
									d.cover.Transparency = locked and 0 or 1
									for _, g in ipairs(d.cover:GetChildren()) do
										if g:IsA("SurfaceGui") then g.Enabled = locked end
									end
								end
							end

							if d.prompt then
								d.prompt.Enabled = (mine == e)
								if mine == e and locked then
									local n = s - Config.RingSlots
									if n == (owner:GetAttribute("Vitrines") or 0) + 1 then
										local rbx = Config.VitrineRobux[n]
										d.prompt.ActionText = rbx and ("Unlock showcase: R$ " .. rbx.Price) or ("Unlock showcase: $" .. Config.Format(Config.VitrineCosts[n]))
									else
										d.prompt.ActionText = "Locked: unlock the previous one first"
									end
								elseif mine == e then
									if selItem and itemId ~= selItem.Id and availableOf(selItem) > 0 then
										d.prompt.ActionText = "Place: " .. selItem.Name
									elseif item then
										d.prompt.ActionText = "Take item back"
									else
										d.prompt.ActionText = "Select an item (bottom)"
									end
								end
							end
							d.billboard.Enabled = item ~= nil

							-- plaque verte au sol : « $ » quand l'emplacement est vide, sinon l'argent à récolter
							if not d.padLabel or not d.padLabel.Parent then
								local pad = ring:FindFirstChild("Pad" .. e .. "_" .. s)
								d.padLabel = pad and pad:FindFirstChild("Texte", true)
							end
							if d.padLabel then
								if item and mine == e then
									d.padLabel.Text = Config.Format(storedOf(slotFolder, item)) .. " $"
								else
									d.padLabel.Text = "$"
								end
							end
							if item then
								local rarity = Config.Rarities[item.Rarity]
								d.nameLabel.Text = item.Name
								d.nameLabel.TextColor3 = rarity.Color
								d.storedLabel.Text = (mine == e) and string.format("Stored: %s", Config.Format(storedOf(slotFolder, item))) or ""
							end
						end
					end
				end
				task.wait(0.25)
			end
		end)

		RunService.RenderStepped:Connect(function()
			local t = os.clock()
			for e = 1, Config.EnclosureCount do
				for s = 1, Config.SlotCount do
					local d = displays[e][s]
					if d and d.model and d.model.Parent then
						-- l'objet est posé sur son piédestal, immobile, face à l'entrée de la base
						local top = d.pedestal.Position.Y + d.pedestal.Size.Y / 2 + 0.05
						d.model:PivotTo(CFrame.new(d.pedestal.Position.X, top, d.pedestal.Position.Z))
					end
				end
			end
		end)
	end
end

-- Boutiques : gants, sacs de frappe et haltères. Chaque stand du mur ouvre sa propre boutique ---------------------
do
	local shop = Instance.new("Frame")
	shop.Name = "ShopWindow"
	shop.AnchorPoint = Vector2.new(0.5, 0.5)
	shop.Position = UDim2.fromScale(0.5, 0.5)
	shop.Size = UDim2.fromOffset(640, 540)
	shop.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	shop.Active = true
	shop.Visible = false
	shop.Parent = gui
	round(shop, 16)
	local shopStroke = Instance.new("UIStroke")
	shopStroke.Thickness = 3
	shopStroke.Color = Color3.fromRGB(190, 90, 60)
	shopStroke.Parent = shop

	local shopTitle = newLabel(shop, UDim2.new(1, -80, 0, 36), UDim2.fromOffset(16, 10), "Shop", 26)
	shopTitle.Font = Enum.Font.GothamBlack
	local shopSub = newLabel(shop, UDim2.new(1, -32, 0, 22), UDim2.fromOffset(16, 46), "", 15)
	shopSub.TextColor3 = Color3.fromRGB(190, 190, 205)
	local shopClose = newButton("X", UDim2.fromOffset(40, 36), Color3.fromRGB(190, 60, 60))
	shopClose.Position = UDim2.new(1, -52, 0, 10)
	shopClose.Parent = shop
	shopClose.Activated:Connect(function()
		shop.Visible = false
	end)

	-- les trois catégories d'équipement
	local CATEGORIES = {
		{
			id = "glove", label = "Gloves", title = "Glove Shop", list = Config.Gloves,
			sub = "The pricier the gloves, the better your luck.",
			mask = "GloveMask", tier = "GloveTier", noun = "Equipped", ownedNoun = "Owned",
			stat = function(d) return string.format("Luck ×%g", d.Luck) end,
			color = function(d) return d.Main end,
			buy = function(t) buyGlove:FireServer(t) end,
			preview = function(vp, t) return GloveModel.Build(vp, 1, t) end,
			cam = Vector3.new(-0.3, 0.1, 1), zoom = 1.8,
		},
		{
			id = "bag", label = "Punching Bags", title = "Punching Bag Shop", list = Config.Bags,
			sub = "Each bag adds 1 to the gauge's maximum multiplier (×2 with the starter bag, up to ×9).",
			mask = "BagMask", tier = "BagTier", noun = "Equipped", ownedNoun = "Owned",
			stat = function(d) return string.format("Multiplier ×1 to ×%d", d.Mult) end,
			color = function(d) return d.Main end,
			buy = function(t) buyGear:FireServer("bag", t) end,
			preview = function(vp, t) return ItemVisuals.BuildBag(vp, t) end,
			cam = Vector3.new(-0.3, 0.1, -1), zoom = 1.45,
		},
		{
			id = "dumbbell", label = "Dumbbells", title = "Dumbbell Shop", list = Config.Dumbbells,
			sub = "Each dumbbell gives more strength per second: enough to reach the next zone.",
			mask = "DumbbellMask", tier = "DumbbellTier", noun = "Equipped", ownedNoun = "Owned",
			stat = function(d) return "+" .. Config.Format(d.StrengthPerSec) .. " STR / s" end,
			color = function(d) return d.Main end,
			buy = function(t) buyGear:FireServer("dumbbell", t) end,
			preview = function(vp, t) return GloveModel.BuildDumbbell(vp, t) end,
			cam = Vector3.new(-0.2, 0.25, 1), zoom = 1.3,
		},
	}
	local activeId = "glove"
	local tabButtons = {}
	local lists = {}
	local rows = {} -- rows[catégorie][palier]

	for index, cat in ipairs(CATEGORIES) do
		-- onglet
		local tab = newButton(cat.label, UDim2.fromOffset(196, 34), Color3.fromRGB(60, 62, 84))
		tab.Position = UDim2.fromOffset(12 + (index - 1) * 204, 76)
		tab.Parent = shop
		tabButtons[cat.id] = tab

		-- liste défilante de la catégorie
		local list = Instance.new("ScrollingFrame")
		list.Position = UDim2.fromOffset(12, 120)
		list.Size = UDim2.new(1, -24, 1, -132)
		list.BackgroundTransparency = 1
		list.BorderSizePixel = 0
		list.ScrollBarThickness = 6
		-- hauteur de défilement calculée à la main : AutomaticCanvasSize ne se met pas à jour
		-- pour une liste créée cachée (sacs, haltères), on ne pouvait pas descendre
		list.AutomaticCanvasSize = Enum.AutomaticSize.None
		list.CanvasSize = UDim2.new()
		list.Visible = false
		list.Parent = shop
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 8)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = list
		local function fitCanvas()
			list.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y / screenScale() + 8)
		end
		layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fitCanvas)
		list:GetPropertyChangedSignal("Visible"):Connect(fitCanvas)
		task.defer(fitCanvas)
		lists[cat.id] = list
		rows[cat.id] = {}

		for tier, data in ipairs(cat.list) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 104)
			row.BackgroundColor3 = Color3.fromRGB(32, 32, 44)
			row.LayoutOrder = tier
			row.Parent = list
			round(row, 12)

			local vp = Instance.new("ViewportFrame")
			vp.Size = UDim2.fromOffset(92, 92)
			vp.Position = UDim2.fromOffset(8, 6)
			vp.BackgroundColor3 = Color3.fromRGB(14, 14, 20)
			vp.Ambient = Color3.fromRGB(170, 170, 185)
			vp.LightColor = Color3.new(1, 1, 1)
			vp.LightDirection = Vector3.new(0.3, -0.6, cat.cam.Z > 0 and 1 or -1)
			vp.Parent = row
			round(vp, 10)
			local model = cat.preview(vp, tier)
			local cf, size = model:GetBoundingBox()
			local vpCamera = Instance.new("Camera")
			vpCamera.FieldOfView = 30
			local dist = (size.Magnitude / 2) / math.tan(math.rad(15)) * cat.zoom
			vpCamera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(cat.cam.X * dist, cat.cam.Y * dist, cat.cam.Z * dist), cf.Position)
			vpCamera.Parent = vp
			vp.CurrentCamera = vpCamera

			local nameLabel = newLabel(row, UDim2.new(1, -270, 0, 28), UDim2.fromOffset(112, 10), data.Name, 20)
			nameLabel.Font = Enum.Font.GothamBlack
			nameLabel.TextColor3 = cat.color(data):Lerp(Color3.new(1, 1, 1), 0.35)
			local statLabel = newLabel(row, UDim2.new(1, -270, 0, 22), UDim2.fromOffset(112, 40), cat.stat(data), 16)
			statLabel.TextColor3 = Color3.fromRGB(120, 255, 140)
			local priceLabel = newLabel(row, UDim2.new(1, -270, 0, 22), UDim2.fromOffset(112, 66), "", 16)
			priceLabel.TextColor3 = Color3.fromRGB(255, 215, 80)

			local button = newButton("", UDim2.fromOffset(130, 40), Color3.fromRGB(60, 170, 90))
			button.AnchorPoint = Vector2.new(1, 0.5)
			button.Position = UDim2.new(1, -12, 0.5, 0)
			button.Parent = row
			button.Activated:Connect(function()
				cat.buy(tier)
			end)
			-- second bouton : le même palier en Robux (niveaux 2 à 8)
			local robuxPrice = Config.RobuxPrices[cat.id] and Config.RobuxPrices[cat.id][tier] or 0
			local robuxId = Config.DevProducts[cat.id] and Config.DevProducts[cat.id][tier] or 0
			local robuxButton
			if robuxPrice > 0 then
				robuxButton = newButton("\u{E002} " .. Config.Format(robuxPrice), UDim2.fromOffset(130, 34), Color3.fromRGB(0, 160, 90))
				robuxButton.AnchorPoint = Vector2.new(1, 0)
				robuxButton.Position = UDim2.new(1, -12, 0.5, 5)
				robuxButton.Parent = row
				robuxButton.Activated:Connect(function()
					buyRobux:FireServer(cat.id, tier)
				end)
				-- avec deux boutons, le bouton pièces remonte
				button.AnchorPoint = Vector2.new(1, 1)
				button.Position = UDim2.new(1, -12, 0.5, -1)
				row.Size = UDim2.new(1, -8, 0, 118)
			end
			rows[cat.id][tier] = {model = model, price = priceLabel, button = button, robux = robuxButton, robuxReady = robuxId ~= 0, data = data}
		end
	end

	local function refreshShop()
		for _, cat in ipairs(CATEGORIES) do
			local mask = player:GetAttribute(cat.mask) or 1
			local equipped = player:GetAttribute(cat.tier) or 1
			for tier, r in pairs(rows[cat.id]) do
				local owned = bit32.band(mask, bit32.lshift(1, tier - 1)) ~= 0
				if r.robux then
					r.robux.Visible = not owned
					r.robux.BackgroundColor3 = r.robuxReady and Color3.fromRGB(0, 160, 90) or Color3.fromRGB(100, 100, 112)
					local b = r.button
					b.AnchorPoint = owned and Vector2.new(1, 0.5) or Vector2.new(1, 1)
					b.Position = owned and UDim2.new(1, -12, 0.5, 0) or UDim2.new(1, -12, 0.5, -1)
				end
				if tier == equipped then
					r.price.Text = cat.noun
					r.button.Text = "Equipped"
					r.button.BackgroundColor3 = Color3.fromRGB(70, 80, 110)
				elseif owned then
					r.price.Text = cat.ownedNoun
					r.button.Text = "Equip"
					r.button.BackgroundColor3 = Color3.fromRGB(60, 110, 200)
				else
					r.price.Text = "$" .. Config.Format(r.data.Price)
					r.button.Text = "Buy"
					r.button.BackgroundColor3 = coins.Value >= r.data.Price and Color3.fromRGB(60, 170, 90) or Color3.fromRGB(100, 100, 112)
				end
			end
		end
	end

	local function selectCategory(id)
		activeId = id
		for _, cat in ipairs(CATEGORIES) do
			local active = cat.id == id
			lists[cat.id].Visible = active
			tabButtons[cat.id].BackgroundColor3 = active and Color3.fromRGB(190, 90, 60) or Color3.fromRGB(60, 62, 84)
			if active then
				shopTitle.Text = cat.title
				shopSub.Text = cat.sub
			end
		end
	end
	for _, cat in ipairs(CATEGORIES) do
		tabButtons[cat.id].Activated:Connect(function()
			selectCategory(cat.id)
		end)
	end
	selectCategory("glove")

	local function openShop(id)
		selectCategory(id or activeId)
		shop.Visible = true
		refreshShop()
	end
	glovesButton.Activated:Connect(function()
		if shop.Visible then
			shop.Visible = false
		else
			openShop(activeId)
		end
	end)
	-- manette : croix haut = boutiques ; gâchettes L1/R1 changent d'onglet quand la boutique est ouverte
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.DPadUp and not game:GetService("GuiService").SelectedObject then
			if shop.Visible then shop.Visible = false else openShop(activeId) end
		elseif shop.Visible and (input.KeyCode == Enum.KeyCode.ButtonL1 or input.KeyCode == Enum.KeyCode.ButtonR1) then
			local ids = {}
			for _, cat in ipairs(CATEGORIES) do table.insert(ids, cat.id) end
			local cur = table.find(ids, activeId) or 1
			cur += (input.KeyCode == Enum.KeyCode.ButtonR1) and 1 or -1
			cur = (cur - 1) % #ids + 1
			selectCategory(ids[cur])
		end
	end)
	-- chaque stand du mur ouvre SA boutique : gants, sacs de frappe ou haltères
	local standCategory = {StandGants = "glove", StandSacs = "bag", StandHalteres = "dumbbell"}
	game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, who)
		if who == player and prompt.Name == "ShopPrompt" then
			local stand = prompt.Parent and prompt.Parent.Parent
			openShop(stand and standCategory[stand.Name] or "glove")
		end
	end)
	coins.Changed:Connect(refreshShop)
	for _, cat in ipairs(CATEGORIES) do
		player:GetAttributeChangedSignal(cat.mask):Connect(refreshShop)
		player:GetAttributeChangedSignal(cat.tier):Connect(refreshShop)
	end
	refreshShop()

	-- les équipements tournent doucement dans leur vitrine
	RunService.RenderStepped:Connect(function()
		if shop.Visible then
			local angle = os.clock() * 1.2
			for _, r in pairs(rows[activeId]) do
				r.model:PivotTo(CFrame.Angles(0, angle, 0))
			end
		end
	end)
end

-- Entraînement : le tapis et les haltères n'existent que chez le propriétaire de la base (copie locale),
-- message d'aide et gain de force à chaque répétition -------------------------------------------------
do
	local templates = ReplicatedStorage:WaitForChild("TrainingStations")
	local toggleTraining = remotes:WaitForChild("ToggleTraining")
	local clientFolder = Instance.new("Folder")
	clientFolder.Name = "ClientTraining"
	clientFolder.Parent = workspace

	-- la station (tapis + râtelier aux couleurs de l'haltère équipé) est construite par le serveur dans
	-- ReplicatedStorage.StationsEntrainement ; seul le propriétaire de la base en affiche une copie
	local stations = ReplicatedStorage:WaitForChild("StationsEntrainement")
	local builtFor
	local function build(force)
		local e = player:GetAttribute("Enclosure")
		local template = e and stations:FindFirstChild("Station" .. e)
		if template == builtFor and not force then return end
		builtFor = template
		clientFolder:ClearAllChildren()
		if not template then return end
		local station = template:Clone()
		station.Parent = clientFolder
		for _, d in ipairs(station:GetDescendants()) do
			if d:IsA("ProximityPrompt") then
				d.Triggered:Connect(function()
					toggleTraining:FireServer(e)
				end)
			end
		end
	end
	build()
	player:GetAttributeChangedSignal("Enclosure"):Connect(function() build() end)
	stations.ChildAdded:Connect(function() task.defer(build) end)
	stations.ChildRemoved:Connect(function() task.defer(build) end)

	local hint = newLabel(gui, UDim2.fromOffset(620, 26), UDim2.new(0.5, 0, 1, -134), "Training in progress: step off the mat to stop", 18)
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.TextXAlignment = Enum.TextXAlignment.Center
	hint.TextColor3 = Color3.fromRGB(255, 215, 80)
	hint.TextStrokeTransparency = 0.3
	hint.Visible = false

	trainTick.OnClientEvent:Connect(function(_, added)
		local gain = added or 1
		local floating = newLabel(gui, UDim2.fromOffset(160, 26), UDim2.new(0, 40, 1, -170), "+" .. Config.Format(gain) .. " STRENGTH", 20)
		floating.Font = Enum.Font.Arcade
		floating.TextColor3 = Color3.fromRGB(120, 255, 140)
		floating.TextStrokeColor3 = Color3.fromRGB(10, 40, 10)
		floating.TextStrokeTransparency = 0
		TweenService:Create(floating, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(0, 40, 1, -214), TextTransparency = 1, TextStrokeTransparency = 1,
		}):Play()
		task.delay(1, function()
			floating:Destroy()
		end)
	end)

	task.spawn(function()
		while true do
			local training = player:GetAttribute("Training") == true
			hint.Visible = training
			for _, d in ipairs(clientFolder:GetDescendants()) do
				if d:IsA("ProximityPrompt") then
					d.ActionText = training and "Stop training" or "Train"
				end
			end
			task.wait(0.3)
		end
	end)
end

-- Sprint : Verr. Maj (Caps Lock) active / désactive la course (bouton Sprint sur mobile, L3 à la manette) ------------
-- (Maj est rendu au Shift Lock de Roblox)
do
	local sprintRemote = remotes:WaitForChild("Sprint")
	local sprinting = false

	local function setSprint(on)
		if sprinting == on then return end
		sprinting = on
		sprintRemote:FireServer(on)
	end

	-- Caps Lock = interrupteur (comme le voyant du clavier) : une pression pour courir, une autre pour marcher
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.CapsLock then
			setSprint(not sprinting)
		end
	end)
	-- manette : clic du stick gauche (L3) pour courir ; la course s'arrête quand le joueur s'immobilise
	local padSprint = false
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.ButtonL3 then
			padSprint = not sprinting
			setSprint(padSprint)
		end
	end)
	task.spawn(function()
		local stillFor = 0
		while true do
			task.wait(0.2)
			if padSprint then
				local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if hum and hum.MoveDirection.Magnitude < 0.1 then
					stillFor += 0.2
					if stillFor >= 0.6 then
						padSprint = false
						setSprint(false)
					end
				else
					stillFor = 0
				end
			else
				stillFor = 0
			end
		end
	end)

	-- après un respawn, la vitesse repart de zéro : on renvoie l'état si Maj est toujours tenu
	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		if sprinting then
			sprintRemote:FireServer(true)
		end
	end)

	if UserInputService.TouchEnabled then
		local button = newButton("Sprint", UDim2.fromOffset(110, 50), Color3.fromRGB(60, 110, 200))
		button.Name = "SprintButton"
		button.AnchorPoint = Vector2.new(1, 1)
		button.Position = UDim2.new(1, -16, 1, -96)
		button.Parent = gui
		button.Activated:Connect(function()
			setSprint(not sprinting)
			button.BackgroundColor3 = sprinting and Color3.fromRGB(60, 170, 90) or Color3.fromRGB(60, 110, 200)
		end)
	end
end

-- Animation du corps : entièrement jouée par ReplicatedStorage.AnimationFramework (lancé par
-- StarterCharacterScripts.Animate) via l'Animator ; la course d'élan est une vraie course (voir gaugeStart).

-- Objet tenu en main : chaque client l'affiche pour tous les joueurs, d'après l'attribut HeldItem ----------
do
	local held = {} -- [joueur] = {id, model, character}
	local HELD_SCALE = 0.3
	local function clearHeld(st)
		if st and st.model then
			st.model:Destroy()
		end
	end
	local function heldFolder()
		local f = workspace:FindFirstChild("ClientFX")
		if not f then
			f = Instance.new("Folder")
			f.Name = "ClientFX"
			f.Parent = workspace
		end
		return f
	end
	RunService.RenderStepped:Connect(function()
		for _, other in ipairs(Players:GetPlayers()) do
			local character = other.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local id = other:GetAttribute("HeldItem") or ""
			local busy = character and character:GetAttribute("ArmPhase") ~= nil -- coup ou entraînement : mains occupées
			local want = (root and id ~= "" and not busy) and id or ""
			local st = held[other]
			if not st or st.id ~= want or st.character ~= character or (st.model and not st.model.Parent) then
				clearHeld(st)
				st = {id = want, character = character}
				held[other] = st
				local item = Config.ItemsById[want]
				if item and root then
					local model = ItemVisuals.BuildItem(item)
					model:ScaleTo(HELD_SCALE)
					model.Parent = heldFolder()
					st.model = model
				end
			end
			if st.model and root then
				-- tenu devant soi, à hauteur des mains, face vers l'avant
				st.model:PivotTo(root.CFrame * CFrame.new(0, -0.55, -1.75))
			end
		end
		for p, st in pairs(held) do
			if not p.Parent then
				clearHeld(st)
				held[p] = nil
			end
		end
	end)
end

do
-- Flèches d'aide : seulement avant le premier lancer, elles guident le joueur vers la planche ----
local ARROW_COLOR = Color3.new(1, 1, 1)      -- flèche blanche
local OUTLINE_COLOR = Color3.new(0, 0, 0)    -- contour noir
local OUTLINE = 0.35                         -- épaisseur du contour (studs), identique tout autour
local ARROW_COUNT = 9
local ARROW_SPACING = 9

local arrowsFolder = Instance.new("Folder")
arrowsFolder.Name = "ClientArrows"
arrowsFolder.Parent = workspace

local function newArrowPart(parent, className, size, cf, color)
	local p = Instance.new(className)
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Flèche à bords arrondis : tête triangulaire + corps rectangulaire.
-- Chaque forme = (forme rétrécie de RHO) + (bandes sur les bords) + (disques aux coins),
-- ce qui donne des coins arrondis de rayon RHO. Le contour noir est la même construction
-- avec un rayon RHO + OUTLINE, posée juste dessous : épaisseur identique partout.
local RHO = 0.45 -- rayon des coins arrondis

-- Flèche pixel (style arcade) : blocs jaunes, la pointe vers -Z
local ARROW_PIXELS = {
	"...X...",
	"..XXX..",
	".XXXXX.",
	"XXXXXXX",
	"..XXX..",
	"..XXX..",
	"..XXX..",
}
local function buildArrow()
	local px, h = 0.62, 0.12
	local model = Instance.new("Model")
	local parts = {}
	local rows, cols = #ARROW_PIXELS, #ARROW_PIXELS[1]
	local mainPart
	for r, line in ipairs(ARROW_PIXELS) do
		for c = 1, cols do
			if line:sub(c, c) == "X" then
				local x = (c - (cols + 1) / 2) * px
				local z = (r - (rows + 1) / 2) * px
				-- flèche entièrement jaune (pixels légèrement plus grands que la grille : pas de joints visibles)
				local p = newArrowPart(model, "Part", Vector3.new(px + 0.02, h, px + 0.02), CFrame.new(x, 0, z), Color3.fromRGB(255, 205, 40))
				p.Material = Enum.Material.Neon
				table.insert(parts, p)
				if r == 4 and c == 4 then mainPart = p end
			end
		end
	end
	model.PrimaryPart = mainPart
	model.Parent = arrowsFolder
	return {model = model, parts = parts, transparency = 1}
end

local arrows = {}
for _ = 1, ARROW_COUNT do
	table.insert(arrows, buildArrow())
end

local function setArrowTransparency(arrow, t)
	if math.abs(arrow.transparency - t) < 0.01 then return end
	arrow.transparency = t
	for _, part in ipairs(arrow.parts) do
		part.Transparency = t
	end
end

-- Tutoriel : bandeau d'instructions + cible des flèches selon l'étape
local TUTORIAL_TEXT = {
	"Step on the black plank and punch the bag!",
	"You got a trophy! Press E at a pedestal in your ring to place it.",
	"Trophy money: $%s / $%s. Train on your mat while you wait!",
	"Your trophy made enough money! Walk on the gold pad in front of it to collect it.",
	"Buy the Red Boxing Gloves at the Glove Shop ($50).",
}
-- pièces que le trophée du tutoriel a déjà produites (+ pièces déjà en poche)
local function tutorialCoins()
	local slots = player:FindFirstChild("Slots")
	local slot = slots and slots:FindFirstChild("Slot" .. (player:GetAttribute("TutorialSlot") or 1))
	local item = slot and Config.ItemsById[slot.Item.Value]
	local stored = 0
	if item then
		local rate = Config.GetIncome(item)
		stored = math.min(slot.Base.Value + rate * math.max(workspace:GetServerTimeNow() - slot.Time.Value, 0), rate * Config.SlotCap)
	end
	return math.floor(coins.Value + stored)
end
local tutBanner = Instance.new("Frame")
tutBanner.Name = "TutorialBanner"
tutBanner.AnchorPoint = Vector2.new(0.5, 0)
tutBanner.Position = UDim2.new(0.5, 0, 0, 150)
-- juste sous la barre des zones
function placeTutorialBanner(insetY, s, mobile)
	if mobile then
		tutBanner.Position = UDim2.new(0.5, 0, 0, 172) -- téléphone : sous les panneaux du haut
	else
		tutBanner.Position = UDim2.new(0.5, 0, 0, (24 - insetY) / (s or 1) + 58 + 14)
	end
end
placeTutorialBanner(game:GetService("GuiService"):GetGuiInset().Y)
tutBanner.Size = UDim2.fromOffset(680, 72)
tutBanner.BackgroundColor3 = Color3.fromRGB(16, 14, 30)
tutBanner.BackgroundTransparency = 0
tutBanner.Visible = false
tutBanner.Parent = gui
round(tutBanner, 12)
local tutStroke = Instance.new("UIStroke")
tutStroke.Thickness = 3
tutStroke.Color = Color3.fromRGB(255, 210, 60)
tutStroke.Parent = tutBanner
local tutStep = newLabel(tutBanner, UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 9), "", 16)
tutStep.TextXAlignment = Enum.TextXAlignment.Center
tutStep.TextColor3 = Color3.fromRGB(255, 210, 60)
tutStep.Font = Enum.Font.GothamBlack
local tutText = newLabel(tutBanner, UDim2.new(1, -24, 0, 36), UDim2.fromOffset(12, 31), "", 17)
tutText.TextXAlignment = Enum.TextXAlignment.Center
tutText.Font = Enum.Font.GothamBold
tutText.TextWrapped = true
tutText.TextScaled = true -- police arcade plus large : le texte s'adapte sur 2 lignes si besoin
local tutTextMax = Instance.new("UITextSizeConstraint")
tutTextMax.MaxTextSize = 19
tutTextMax.MinTextSize = 11
tutTextMax.Parent = tutText
local function refreshTutorial()
	local step = player:GetAttribute("TutorialStep") or 0
	tutBanner.Visible = step >= 1 and step <= Config.TutorialSteps
	if tutBanner.Visible then
		tutStep.Text = string.format("TUTORIAL  %d / %d", step, Config.TutorialSteps)
		local price = Config.Gloves[1].Price
		tutText.Text = string.format(TUTORIAL_TEXT[step], Config.FormatRate(math.min(tutorialCoins(), price)), Config.FormatRate(price))
	end
end
local lastTutStep
player:GetAttributeChangedSignal("TutorialStep"):Connect(function()
	refreshTutorial()
	local step = player:GetAttribute("TutorialStep") or 0
	if step ~= lastTutStep and tutBanner.Visible then
		tutBanner.Size = UDim2.fromOffset(680, 72)
		TweenService:Create(tutBanner, TweenInfo.new(0.25, Enum.EasingStyle.Back), {Size = UDim2.fromOffset(700, 76)}):Play()
	end
	lastTutStep = step
end)
strength.Changed:Connect(refreshTutorial)
refreshTutorial()
-- le compteur de pièces du trophée avance pendant l'entraînement
task.spawn(function()
	while true do
		task.wait(0.25)
		if player:GetAttribute("TutorialStep") == 3 then
			refreshTutorial()
		elseif (player:GetAttribute("TutorialStep") or 0) == 0 then
			break
		end
	end
end)

local function tutorialTarget(step)
	local ringFolder = workspace:FindFirstChild(Config.RingName)
	local e = player:GetAttribute("Enclosure")
	if step == 1 then
		return workspace:FindFirstChild(Config.PlankName)
	elseif step == 2 then
		return ringFolder and e and ringFolder:FindFirstChild("Pedestal" .. e .. "_1")
	elseif step == 3 then
		local mats = workspace:FindFirstChild("ZonesEntrainement")
		return mats and e and mats:FindFirstChild("TrainSpot" .. e)
	elseif step == 4 then
		return ringFolder and e and ringFolder:FindFirstChild("Pad" .. e .. "_" .. (player:GetAttribute("TutorialSlot") or 1))
	elseif step == 5 then
		local stand = workspace:FindFirstChild("StandsGants") and workspace.StandsGants:FindFirstChild("StandGants")
		return stand and stand:FindFirstChild("Comptoir")
	end
end

local arrowsDone = false
local arrowRayParams = RaycastParams.new()
arrowRayParams.FilterType = Enum.RaycastFilterType.Exclude
local lastGroundY = 0

RunService.RenderStepped:Connect(function()
	if arrowsDone then return end

	local step = player:GetAttribute("TutorialStep") or 0
	if step == 0 then
		arrowsDone = true
		arrowsFolder:Destroy()
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local targetPart = tutorialTarget(step)

	local shown = false
	if root and targetPart and gui.Enabled and not (step == 1 and Config.IsOnPlank(root.Position)) then
		-- les flèches pointent vers la cible de l'étape du tutoriel
		local target = targetPart.Position
		local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
		local dist = flat.Magnitude

		if dist > 6 then
			shown = true
			local dir = flat.Unit
			local maxAlong = math.min(dist - 3, 4 + ARROW_COUNT * ARROW_SPACING)
			local offset = (os.clock() * 7) % ARROW_SPACING -- les flèches avancent vers la planche
			arrowRayParams.FilterDescendantsInstances = {character, arrowsFolder}

			for i, arrow in ipairs(arrows) do
				local along = 4 + (i - 1) * ARROW_SPACING + offset
				if along > maxAlong then
					setArrowTransparency(arrow, 1)
				else
					local x = root.Position.X + dir.X * along
					local z = root.Position.Z + dir.Z * along
					local hit = workspace:Raycast(Vector3.new(x, root.Position.Y + 15, z), Vector3.new(0, -60, 0), arrowRayParams)
					if hit then
						lastGroundY = hit.Position.Y
					end
					local pos = Vector3.new(x, lastGroundY + 0.1, z)
					arrow.model:PivotTo(CFrame.lookAt(pos, pos + dir))

					setArrowTransparency(arrow, 0) -- toujours pleinement opaque
				end
			end
		end
	end

	if not shown then
		for _, arrow in ipairs(arrows) do
			setArrowTransparency(arrow, 1)
		end
	end
end)

end

-- Passes Robux : boosts permanents 2x Money et 2x Strength -----------------------------------------------------
do
	local buyPass = remotes:WaitForChild("BuyPass")
	local passButton = newButton("Passes", UDim2.fromOffset(160, 46), Color3.fromRGB(150, 70, 220))
	passButton.Name = "PassesButton"
	passButton.AnchorPoint = Vector2.new(0, 0.5)
	passButton.Position = UDim2.new(0, 16, 0.5, 82)
	passButton.TextSize = 15
	passButton.Parent = gui

	local win = Instance.new("Frame")
	win.Name = "PassWindow"
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.fromScale(0.5, 0.5)
	win.Size = UDim2.fromOffset(830, 340)
	win.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	win.Active = true
	win.Visible = false
	win.Parent = gui
	round(win, 16)
	local title = newLabel(win, UDim2.new(1, -80, 0, 36), UDim2.fromOffset(16, 12), "Robux Passes", 26)
	title.Font = Enum.Font.GothamBlack
	local sub = newLabel(win, UDim2.new(1, -32, 0, 22), UDim2.fromOffset(16, 48), "Permanent boosts, bought once.", 15)
	sub.TextColor3 = Color3.fromRGB(190, 190, 210)
	local close = newButton("X", UDim2.fromOffset(40, 40), Color3.fromRGB(190, 50, 50))
	close.Position = UDim2.new(1, -52, 0, 12)
	close.Parent = win
	close.Activated:Connect(function() win.Visible = false end)
	passButton.Activated:Connect(function() win.Visible = not win.Visible end)

	-- une carte par groupe : elle propose toujours le palier suivant (x2 -> x3 ... -> x6 pour l'argent)
	local cards = {}
	for i, group in ipairs({"Money", "Strength", "Luck"}) do
		local info = Config.PassGroups[group]
		local card = Instance.new("Frame")
		card.Size = UDim2.fromOffset(250, 236)
		card.Position = UDim2.fromOffset(20 + (i - 1) * 270, 86)
		card.BackgroundColor3 = Color3.fromRGB(14, 12, 26)
		card.BorderSizePixel = 0
		card.Parent = win
		local cs = Instance.new("UIStroke")
		cs.Thickness = 3
		cs.Color = info.Color
		cs.Parent = card
		local icon = Instance.new("Frame")
		icon.Size = UDim2.fromOffset(84, 84)
		icon.Position = UDim2.new(0.5, -42, 0, 14)
		icon.BackgroundColor3 = info.Color
		icon.BorderSizePixel = 0
		icon.Parent = card
		local is = Instance.new("UIStroke")
		is.Thickness = 3
		is.Color = Color3.fromRGB(10, 8, 20)
		is.Parent = icon
		local iconText = newLabel(icon, UDim2.fromScale(1, 1), UDim2.new(), "x2", 40)
		iconText.Font = Enum.Font.Arcade
		iconText.TextXAlignment = Enum.TextXAlignment.Center
		iconText.TextColor3 = Color3.fromRGB(20, 14, 30)
		local name = newLabel(card, UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 106), info.Name, 20)
		name.TextXAlignment = Enum.TextXAlignment.Center
		name.TextColor3 = info.Color
		name.Font = Enum.Font.Arcade
		local desc = newLabel(card, UDim2.new(1, -20, 0, 44), UDim2.fromOffset(10, 134), info.Desc, 14)
		desc.TextXAlignment = Enum.TextXAlignment.Center
		desc.TextWrapped = true
		desc.TextColor3 = Color3.fromRGB(205, 205, 220)
		local buy = newButton("", UDim2.new(1, -24, 0, 42), Color3.fromRGB(0, 170, 90))
		buy.Position = UDim2.new(0, 12, 1, -52)
		buy.Font = Enum.Font.Arcade
		buy.TextScaled = true -- « x3 > x4  R$ 35 » tient toujours dans le bouton
		local buyMax = Instance.new("UITextSizeConstraint")
		buyMax.MaxTextSize = 18
		buyMax.Parent = buy
		local buyPad = Instance.new("UIPadding")
		buyPad.PaddingLeft = UDim.new(0, 8)
		buyPad.PaddingRight = UDim.new(0, 8)
		buyPad.PaddingTop = UDim.new(0, 8)
		buyPad.PaddingBottom = UDim.new(0, 8)
		buyPad.Parent = buy
		buy.Parent = card
		local c = {group = group, buy = buy, iconText = iconText, next = nil}
		buy.Activated:Connect(function()
			if c.next then
				buyPass:FireServer(c.next.Key)
			end
		end)
		cards[i] = c
	end

	-- badge « xN » sur les panneaux argent / force quand un pass est actif
	local function badge(parent, color)
		local b = newLabel(parent, UDim2.fromOffset(46, 22), UDim2.new(1, -54, 0, 6), "x2", 18)
		b.Font = Enum.Font.Arcade
		b.TextXAlignment = Enum.TextXAlignment.Center
		b.BackgroundTransparency = 0
		b.BackgroundColor3 = color
		b.TextColor3 = Color3.fromRGB(20, 14, 30)
		b.ZIndex = 5
		b.Visible = false
		local st = Instance.new("UIStroke")
		st.Thickness = 2
		st.Color = Color3.fromRGB(10, 8, 20)
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = b
		return b
	end
	local moneyBadge = badge(moneyFrame, Config.PassGroups.Money.Color)
	local strengthBadge = badge(strengthFrame, Config.PassGroups.Strength.Color)

	local function refresh()
		for _, c in ipairs(cards) do
			local current = Config.PassMult(player, c.group)
			c.next = nil
			for _, gp in ipairs(Config.PassTiers(c.group)) do
				if gp.Mult > current then
					c.next = gp
					break
				end
			end
			if not c.next then
				c.iconText.Text = "x" .. current
				c.buy.Text = current > 1 and ("x" .. current .. "  MAX") or "OWNED"
				c.buy.BackgroundColor3 = Color3.fromRGB(70, 70, 90)
			else
				c.iconText.Text = "x" .. c.next.Mult
				local label = (current > 1 and ("x" .. current .. " > x" .. c.next.Mult .. "  ") or "") .. "R$ " .. c.next.Price
				c.buy.Text = c.next.Id == 0 and (label .. " (SOON)") or label
				c.buy.BackgroundColor3 = c.next.Id == 0 and Color3.fromRGB(80, 80, 95) or Color3.fromRGB(0, 170, 90)
			end
		end
		local mm, sm = Config.PassMult(player, "Money"), Config.PassMult(player, "Strength")
		moneyBadge.Text = "x" .. mm
		moneyBadge.Visible = mm > 1
		strengthBadge.Text = "x" .. sm
		strengthBadge.Visible = sm > 1
	end
	for _, gp in ipairs(Config.GamePasses) do
		player:GetAttributeChangedSignal("Pass_" .. gp.Key):Connect(refresh)
	end
	refresh()
end

-- Bouton « Collect All » devant la base : débloqué en rejoignant le groupe et en likant le jeu ---------------
do
	local collectAll = remotes:WaitForChild("CollectAll")
	local confirmLike = remotes:WaitForChild("ConfirmLike")
	local GroupService = game:GetService("GroupService")

	local win = Instance.new("Frame")
	win.Name = "UnlockWindow"
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.fromScale(0.5, 0.5)
	win.Size = UDim2.fromOffset(520, 300)
	win.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	win.Active = true
	win.Visible = false
	win.Parent = gui
	round(win, 16)
	local title = newLabel(win, UDim2.new(1, -80, 0, 36), UDim2.fromOffset(16, 12), "FREE OFFER: Collect All", 26)
	title.Font = Enum.Font.GothamBlack
	local sub = newLabel(win, UDim2.new(1, -32, 0, 22), UDim2.fromOffset(16, 48), "Unlock a pad that collects ALL your trophies at once!", 15)
	sub.TextColor3 = Color3.fromRGB(190, 190, 210)
	local close = newButton("X", UDim2.fromOffset(40, 40), Color3.fromRGB(190, 50, 50))
	close.Position = UDim2.new(1, -52, 0, 12)
	close.Parent = win
	close.Activated:Connect(function() win.Visible = false end)

	local function stepRow(y, text, buttonText, color)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -32, 0, 76)
		row.Position = UDim2.fromOffset(16, y)
		row.BackgroundColor3 = Color3.fromRGB(14, 12, 26)
		row.BorderSizePixel = 0
		row.Parent = win
		local st = Instance.new("UIStroke")
		st.Thickness = 2
		st.Color = color
		st.Parent = row
		local status = newLabel(row, UDim2.fromOffset(56, 56), UDim2.fromOffset(10, 10), "--", 22)
		status.Font = Enum.Font.Arcade
		status.TextXAlignment = Enum.TextXAlignment.Center
		status.BackgroundTransparency = 0
		status.BackgroundColor3 = Color3.fromRGB(60, 60, 75)
		local label = newLabel(row, UDim2.new(1, -250, 1, -16), UDim2.fromOffset(78, 8), text, 16)
		label.Font = Enum.Font.Arcade
		label.TextWrapped = true
		local btn = newButton(buttonText, UDim2.fromOffset(150, 46), color)
		btn.Position = UDim2.new(1, -162, 0, 15)
		btn.Font = Enum.Font.Arcade
		btn.TextColor3 = Color3.fromRGB(20, 14, 30)
		btn.Parent = row
		return status, btn
	end
	local groupStatus, joinBtn = stepRow(86, "Join our Roblox group", "JOIN", Color3.fromRGB(80, 200, 255))
	local likeStatus, likeBtn = stepRow(174, "Like the game (thumbs up on the game page)", "I LIKED IT!", Color3.fromRGB(90, 230, 120))
	-- pas encore de groupe Roblox (Config.GroupId = 0) : seule l'étape du like est affichée
	local hasGroup = Config.GroupId ~= 0
	if not hasGroup then
		groupStatus.Parent.Visible = false
		likeStatus.Parent.Position = UDim2.fromOffset(16, 100)
	end
	local done = newLabel(win, UDim2.new(1, -32, 0, 28), UDim2.fromOffset(16, 260), "", 18)
	done.Font = Enum.Font.Arcade
	done.TextXAlignment = Enum.TextXAlignment.Center
	done.TextColor3 = GOLD

	local function setStatus(lbl, ok)
		lbl.Text = ok and "OK" or "--"
		lbl.BackgroundColor3 = ok and Color3.fromRGB(0, 170, 90) or Color3.fromRGB(60, 60, 75)
	end
	local function refresh()
		local g = player:GetAttribute("InGroup") == true
		local l = player:GetAttribute("LikedGame") == true
		setStatus(groupStatus, g)
		setStatus(likeStatus, l)
		joinBtn.Visible = not g
		likeBtn.Visible = not l
		local unlocked = player:GetAttribute("CollectAllUnlocked") == true
		done.Text = unlocked and "UNLOCKED! A green pad appeared in front of your ring." or (hasGroup and "Complete both steps to unlock." or "Like the game to unlock.")
		-- texte de l'enseigne de sa propre base
		local folder = workspace:FindFirstChild("ClientCollectPad")
		local e = player:GetAttribute("Enclosure")
		if folder then
			for _, m in ipairs(folder:GetChildren()) do
				local mine = m:GetAttribute("Enclosure") == e
				local prompt = m:FindFirstChild("CollectPrompt", true)
				if prompt then prompt.Enabled = mine end
				local subLabel = m:FindFirstChild("Sub", true)
				if subLabel and mine then
					subLabel.Text = unlocked and "STEP HERE TO COLLECT EVERYTHING" or (hasGroup and "JOIN THE GROUP + LIKE TO UNLOCK" or "LIKE THE GAME TO UNLOCK")
				end
			end
		end
	end
	for _, attr in ipairs({"InGroup", "LikedGame", "CollectAllUnlocked", "Enclosure"}) do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	task.defer(refresh)

	joinBtn.Activated:Connect(function()
		if Config.GroupId ~= 0 then
			pcall(GroupService.PromptJoinAsync, GroupService, Config.GroupId)
		end
		collectAll:FireServer(player:GetAttribute("Enclosure") or 0) -- le serveur revérifie le groupe
	end)
	likeBtn.Activated:Connect(function()
		confirmLike:FireServer()
	end)

	-- plaque verte au sol devant l'entrée du ring : marcher dessus récolte tout (ou ouvre la fenêtre de déblocage)
	-- la plaque n'existe que chez le propriétaire de la base (copie locale, comme la station d'entraînement)
	local templates = ReplicatedStorage:WaitForChild("CollectPads")
	local folder = Instance.new("Folder")
	folder.Name = "ClientCollectPad"
	folder.Parent = workspace
	local function buildPad()
		folder:ClearAllChildren()
		local e = player:GetAttribute("Enclosure")
		local t = e and templates:FindFirstChild("CollectAll" .. e)
		-- la plaque n'apparaît qu'une fois l'offre débloquée (groupe + like)
		if t and player:GetAttribute("CollectAllUnlocked") then
			t:Clone().Parent = folder
		end
		refresh()
	end
	buildPad()
	player:GetAttributeChangedSignal("Enclosure"):Connect(buildPad)
	player:GetAttributeChangedSignal("CollectAllUnlocked"):Connect(buildPad)
	local onPad = false
	local lastUnlockPopup = -100
	task.spawn(function()
		while folder do
			task.wait(0.15)
			local e = player:GetAttribute("Enclosure")
			local m = e and folder:FindFirstChild("CollectAll" .. e)
			local top = m and m:FindFirstChild("Dessus")
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local inside = false
			if top and root then
				local rel = top.CFrame:PointToObjectSpace(root.Position)
				local half = top.Size / 2
				inside = math.abs(rel.X) <= half.X + 0.6 and math.abs(rel.Z) <= half.Z + 0.6 and rel.Y > -1 and rel.Y < 7
			end
			if inside and not onPad then
				if player:GetAttribute("CollectAllUnlocked") then
					collectAll:FireServer(e)
				elseif os.clock() - lastUnlockPopup > 30 then
					-- verrouillé : la fenêtre ne s'ouvre qu'une fois toutes les 30 s (on passe souvent sur la plaque)
					lastUnlockPopup = os.clock()
					refresh()
					win.Visible = true
					collectAll:FireServer(e) -- au cas où le joueur vient de rejoindre le groupe
				end
			end
			onPad = inside
		end
	end)
	-- pop-up d'offre sur l'écran du joueur (après le tutoriel, tant que ce n'est pas débloqué) :
	-- un clic dessus ouvre la fenêtre de l'offre
	local offerScale = Instance.new("UIScale")
	offerScale.Parent = win
	local pop = Instance.new("TextButton")
	pop.Name = "OfferPopup"
	pop.AnchorPoint = Vector2.new(1, 0.5)
	pop.Position = UDim2.new(1, -16, 0.5, -60)
	pop.Size = UDim2.fromOffset(230, 74)
	pop.BackgroundColor3 = Color3.fromRGB(22, 18, 42)
	pop.BorderSizePixel = 0
	pop.AutoButtonColor = true
	pop.Text = ""
	pop.Visible = false
	pop.Parent = gui
	local popStroke = Instance.new("UIStroke")
	popStroke.Thickness = 3
	popStroke.Color = Color3.fromRGB(10, 8, 20)
	popStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	popStroke.Parent = pop
	local gift = Instance.new("Frame")
	gift.Size = UDim2.fromOffset(54, 54)
	gift.Position = UDim2.fromOffset(10, 10)
	gift.BackgroundColor3 = Color3.fromRGB(40, 230, 110)
	gift.BorderSizePixel = 0
	gift.Parent = pop
	local giftStroke = Instance.new("UIStroke")
	giftStroke.Thickness = 2
	giftStroke.Color = Color3.fromRGB(10, 8, 20)
	giftStroke.Parent = gift
	local giftText = newLabel(gift, UDim2.fromScale(1, 1), UDim2.new(), "FREE", 16)
	giftText.Font = Enum.Font.Arcade
	giftText.TextXAlignment = Enum.TextXAlignment.Center
	giftText.TextColor3 = Color3.fromRGB(15, 40, 20)
	local popTitle = newLabel(pop, UDim2.new(1, -80, 1, -20), UDim2.fromOffset(72, 10), "COLLECT ALL", 20)
	popTitle.Font = Enum.Font.Arcade
	popTitle.TextColor3 = GOLD
	popTitle.TextWrapped = true
	local popLiner = Instance.new("Frame")
	popLiner.Size = UDim2.new(1, -6, 1, -6)
	popLiner.Position = UDim2.fromOffset(3, 3)
	popLiner.BackgroundTransparency = 1
	popLiner.Parent = pop
	local popLinerStroke = Instance.new("UIStroke")
	popLinerStroke.Thickness = 2
	popLinerStroke.Color = GOLD
	popLinerStroke.Parent = popLiner
	local popScale = Instance.new("UIScale")
	popScale.Parent = pop

	pop.Activated:Connect(function()
		refresh()
		win.Visible = true
		offerScale.Scale = 0.6
		TweenService:Create(offerScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	end)
	local function updatePop()
		local show = (player:GetAttribute("TutorialStep") or 0) == 0 and player:GetAttribute("CollectAllUnlocked") == false
		if show and not pop.Visible then
			-- arrivée : glisse depuis le bord de l'écran
			pop.Position = UDim2.new(1, 260, 0.5, -60)
			pop.Visible = true
			TweenService:Create(pop, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(1, -16, 0.5, -60)}):Play()
		elseif not show then
			pop.Visible = false
		end
	end
	player:GetAttributeChangedSignal("TutorialStep"):Connect(updatePop)
	player:GetAttributeChangedSignal("CollectAllUnlocked"):Connect(updatePop)
	task.defer(updatePop)
	-- le pop-up « respire » pour attirer l'œil
	RunService.RenderStepped:Connect(function()
		if pop.Visible then
			popScale.Scale = 1 + 0.04 * math.sin(os.clock() * 4)
			giftText.Rotation = 6 * math.sin(os.clock() * 3)
		end
	end)
	player:GetAttributeChangedSignal("CollectAllUnlocked"):Connect(function()
		if player:GetAttribute("CollectAllUnlocked") and win.Visible then
			task.delay(1.2, function() win.Visible = false end)
		end
	end)
end

-- Réglages : musique, effets sonores, graphismes réduits (sauvegardés par le serveur) ---------------------------
do
	local setSetting = remotes:WaitForChild("SetSetting")
	local Lighting = game:GetService("Lighting")
	-- petit bouton carré avec un engrenage en pixel art (sans texte), au-dessus des autres boutons
	local btn = newButton("", UDim2.fromOffset(46, 46), Color3.fromRGB(28, 26, 44))
	btn.Name = "SettingsButton"
	btn.AnchorPoint = Vector2.new(0, 0.5)
	btn.Position = UDim2.new(0, 16, 0.5, -86)
	btn.Parent = gui
	local GEAR = {
		"....XXX....",
		".XX.XXX.XX.",
		".XXXXXXXXX.",
		"..XXOOOXX..",
		"XXXO...OXXX",
		"XXXO...OXXX",
		"XXXO...OXXX",
		"..XXOOOXX..",
		".XXXXXXXXX.",
		".XX.XXX.XX.",
		"....XXX....",
	}
	local PX = 3
	local icon = Instance.new("Frame")
	icon.Name = "GearIcon"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromOffset(#GEAR[1] * PX, #GEAR * PX)
	icon.ZIndex = 3
	icon.Parent = btn
	for r, line in ipairs(GEAR) do
		for c = 1, #line do
			local ch = line:sub(c, c)
			if ch ~= "." then
				local px = Instance.new("Frame")
				px.BorderSizePixel = 0
				px.Size = UDim2.fromOffset(PX, PX)
				px.Position = UDim2.fromOffset((c - 1) * PX, (r - 1) * PX)
				px.BackgroundColor3 = ch == "O" and Color3.fromRGB(60, 150, 255) or Color3.fromRGB(205, 210, 222)
				px.ZIndex = 3
				px.Parent = icon
			end
		end
	end
	local gearScale = Instance.new("UIScale")
	gearScale.Parent = icon
	btn.MouseEnter:Connect(function() gearScale.Scale = 1.12 end)
	btn.MouseLeave:Connect(function() gearScale.Scale = 1 end)

	local win = Instance.new("Frame")
	win.Name = "SettingsWindow"
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.fromScale(0.5, 0.5)
	win.Size = UDim2.fromOffset(460, 300)
	win.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	win.Active = true
	win.Visible = false
	win.Parent = gui
	round(win, 16)
	local title = newLabel(win, UDim2.new(1, -80, 0, 36), UDim2.fromOffset(16, 12), "Settings", 26)
	title.Font = Enum.Font.GothamBlack
	local close = newButton("X", UDim2.fromOffset(40, 40), Color3.fromRGB(190, 50, 50))
	close.Position = UDim2.new(1, -52, 0, 12)
	close.Parent = win
	close.Activated:Connect(function() win.Visible = false end)
	btn.Activated:Connect(function() win.Visible = not win.Visible end)

	local ROWS = {
		{key = "Music", label = "Music", default = true},
		{key = "Sfx", label = "Sound effects", default = true},
		{key = "LowGfx", label = "Low graphics (better performance)", default = false},
	}
	local function value(row)
		local v = player:GetAttribute("Set_" .. row.key)
		if v == nil then return row.default end
		return v
	end

	-- graphismes réduits : ombres, flou, rayons, particules et lumières du décor coupés (rétablis ensuite)
	local saved = {}
	local function applyLowGfx(on)
		ItemVisuals.LowGraphics = on
		Lighting.GlobalShadows = not on
		for _, e in ipairs(Lighting:GetChildren()) do
			if e:IsA("BloomEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect") then
				if on then
					if saved[e] == nil then saved[e] = e.Enabled end
					e.Enabled = false
				elseif saved[e] ~= nil then
					e.Enabled = saved[e]
				end
			end
		end
		for _, root in ipairs({workspace}) do
			for _, d in ipairs(root:GetDescendants()) do
				if d:IsA("ParticleEmitter") or d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") then
					local char = d:FindFirstAncestorWhichIsA("Model")
					if not (char and char:FindFirstChildOfClass("Humanoid")) then
						if on then
							if saved[d] == nil then saved[d] = d.Enabled end
							d.Enabled = false
						elseif saved[d] ~= nil then
							d.Enabled = saved[d]
						end
					end
				end
			end
		end
		if not on then table.clear(saved) end
	end

	local function apply()
		GameSounds.SetMusicEnabled(value(ROWS[1]))
		GameSounds.SetSfxEnabled(value(ROWS[2]))
		applyLowGfx(value(ROWS[3]))
	end

	local buttons = {}
	for i, row in ipairs(ROWS) do
		local r = Instance.new("Frame")
		r.Size = UDim2.new(1, -32, 0, 62)
		r.Position = UDim2.fromOffset(16, 62 + (i - 1) * 74)
		r.BackgroundColor3 = Color3.fromRGB(14, 12, 26)
		r.BorderSizePixel = 0
		r.Parent = win
		local l = newLabel(r, UDim2.new(1, -150, 1, 0), UDim2.fromOffset(14, 0), row.label, 17)
		l.Font = Enum.Font.Arcade
		l.TextWrapped = true
		local b = newButton("", UDim2.fromOffset(110, 42), Color3.fromRGB(0, 170, 90))
		b.Position = UDim2.new(1, -122, 0, 10)
		b.Font = Enum.Font.Arcade
		b.Parent = r
		buttons[row.key] = b
		b.Activated:Connect(function()
			local v = not value(row)
			player:SetAttribute("Set_" .. row.key, v) -- affichage immédiat
			setSetting:FireServer(row.key, v)
			apply()
		end)
	end
	local function refresh()
		for _, row in ipairs(ROWS) do
			local on = value(row)
			local b = buttons[row.key]
			b.Text = on and "ON" or "OFF"
			b.BackgroundColor3 = on and Color3.fromRGB(0, 170, 90) or Color3.fromRGB(120, 60, 60)
		end
	end
	for _, row in ipairs(ROWS) do
		player:GetAttributeChangedSignal("Set_" .. row.key):Connect(function() refresh() apply() end)
	end
	-- les décors créés plus tard (bases, stations...) respectent aussi le mode graphismes réduits
	workspace.DescendantAdded:Connect(function(d)
		if ItemVisuals.LowGraphics and (d:IsA("ParticleEmitter") or d:IsA("PointLight") or d:IsA("SpotLight")) then
			task.defer(function()
				local char = d:FindFirstAncestorWhichIsA("Model")
				if not (char and char:FindFirstChildOfClass("Humanoid")) then d.Enabled = false end
			end)
		end
	end)
	refresh()
	task.delay(3, apply) -- après le chargement des données

	task.defer(function()
		task.wait(0.5)
		local arc = gui:FindFirstChild("SettingsButton")
		if arc then
			-- même style arcade que les autres boutons
			local st = arc:FindFirstChildOfClass("UICorner") if st then st:Destroy() end
		end
	end)
end


-- Boutique de revente : le joueur vend ses objets (ceux qui ne sont pas posés sur un socle), prix selon la rareté ---
do
	local sellRemote = remotes:WaitForChild("SellItem")
	local inventoryF = player:WaitForChild("Inventory")
	local slotsF = player:WaitForChild("Slots")
	local win = Instance.new("Frame")
	win.Name = "SellWindow"
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.fromScale(0.5, 0.5)
	win.Size = UDim2.fromOffset(660, 540)
	win.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	win.Active = true
	win.Visible = false
	win.Parent = gui
	round(win, 16)
	newLabel(win, UDim2.new(1, -80, 0, 36), UDim2.fromOffset(16, 10), "Sell Shop", 26)
	local sub = newLabel(win, UDim2.new(1, -32, 0, 22), UDim2.fromOffset(16, 46), "Sell your items for money. The rarer, the pricier! (items on pedestals are kept)", 15)
	sub.TextColor3 = Color3.fromRGB(190, 190, 210)
	-- « tout vendre » (avec confirmation)
	local sellEverything = newButton("SELL ALL", UDim2.fromOffset(240, 40), Color3.fromRGB(210, 70, 50))
	sellEverything.Name = "SellEverything"
	sellEverything.Position = UDim2.new(1, -304, 0, 12)
	sellEverything.TextSize = 15
	sellEverything.Parent = win

	-- fenêtre de confirmation (par-dessus la boutique)
	local confirm = Instance.new("Frame")
	confirm.Name = "ConfirmSell"
	confirm.Size = UDim2.fromScale(1, 1)
	confirm.BackgroundColor3 = Color3.new(0, 0, 0)
	confirm.BackgroundTransparency = 0.35
	confirm.BorderSizePixel = 0
	confirm.Active = true
	confirm.ZIndex = 20
	confirm.Visible = false
	confirm.Parent = win
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromOffset(440, 200)
	box.BackgroundColor3 = Color3.fromRGB(22, 18, 42)
	box.BorderSizePixel = 0
	box.ZIndex = 21
	box.Parent = confirm
	local boxStroke = Instance.new("UIStroke")
	boxStroke.Thickness = 3
	boxStroke.Color = Color3.fromRGB(255, 120, 60)
	boxStroke.Parent = box
	local qTitle = newLabel(box, UDim2.new(1, -24, 0, 30), UDim2.fromOffset(12, 14), "ARE YOU SURE?", 24)
	qTitle.Font = Enum.Font.Arcade
	qTitle.TextXAlignment = Enum.TextXAlignment.Center
	qTitle.TextColor3 = Color3.fromRGB(255, 205, 60)
	qTitle.ZIndex = 22
	local qText = newLabel(box, UDim2.new(1, -32, 0, 70), UDim2.fromOffset(16, 50), "", 16)
	qText.TextXAlignment = Enum.TextXAlignment.Center
	qText.TextWrapped = true
	qText.ZIndex = 22
	local yes = newButton("YES, SELL", UDim2.fromOffset(170, 44), Color3.fromRGB(60, 170, 90))
	yes.Position = UDim2.new(0.5, -184, 1, -60)
	yes.Font = Enum.Font.Arcade
	yes.ZIndex = 22
	yes.Parent = box
	local no = newButton("CANCEL", UDim2.fromOffset(170, 44), Color3.fromRGB(190, 50, 50))
	no.Position = UDim2.new(0.5, 14, 1, -60)
	no.Font = Enum.Font.Arcade
	no.ZIndex = 22
	no.Parent = box
	for _, b in ipairs({yes, no}) do
		local c = b:FindFirstChildOfClass("UICorner") if c then c:Destroy() end
		local st = Instance.new("UIStroke")
		st.Thickness = 2
		st.Color = Color3.fromRGB(8, 6, 16)
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = b
	end
	local pending
	local function askConfirm(text, action)
		qText.Text = text
		pending = action
		confirm.Visible = true
	end
	yes.Activated:Connect(function()
		confirm.Visible = false
		local a = pending
		pending = nil
		if a then a() end
	end)
	no.Activated:Connect(function()
		confirm.Visible = false
		pending = nil
	end)
	win:GetPropertyChangedSignal("Visible"):Connect(function()
		if not win.Visible then confirm.Visible = false; pending = nil end
	end)
	local close = newButton("X", UDim2.fromOffset(40, 40), Color3.fromRGB(190, 50, 50))
	close.Position = UDim2.new(1, -52, 0, 12)
	close.Parent = win
	close.Activated:Connect(function() win.Visible = false end)
	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(12, 80)
	list.Size = UDim2.new(1, -24, 1, -92)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = win
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	local emptyText = newLabel(list, UDim2.new(1, 0, 0, 60), UDim2.new(), "Nothing to sell yet: punch the bag to win items!", 16)
	emptyText.TextXAlignment = Enum.TextXAlignment.Center
	emptyText.LayoutOrder = 1e6

	local function placedCount(id)
		local n = 0
		for i = 1, Config.SlotCount do
			local slot = slotsF:FindFirstChild("Slot" .. i)
			if slot and slot.Item.Value == id then n += 1 end
		end
		return n
	end
	local function icon(item, parent)
		local vp = Instance.new("ViewportFrame")
		vp.Size = UDim2.fromOffset(72, 72)
		vp.Position = UDim2.fromOffset(6, 6)
		vp.BackgroundColor3 = Color3.fromRGB(12, 10, 22)
		vp.Ambient = Color3.fromRGB(190, 190, 205)
		vp.LightDirection = Vector3.new(0.3, -0.6, 1)
		vp.Parent = parent
		local model = ItemVisuals.BuildItem(item)
		model.Parent = vp
		local cf, size = model:GetBoundingBox()
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		local dist = (size.Magnitude / 2) / math.tan(math.rad(15)) * 1.05
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, size.Y * 0.12, -dist), cf.Position)
		cam.Parent = vp
		vp.CurrentCamera = cam
	end
	local rows = {}
	local function rebuild()
		for _, r in ipairs(rows) do r:Destroy() end
		table.clear(rows)
		local n = 0
		for _, item in ipairs(Config.Items) do
			local v = inventoryF:FindFirstChild(item.Id)
			local free = v and (v.Value - placedCount(item.Id)) or 0
			if free > 0 then
				n += 1
				local rarity = Config.Rarities[item.Rarity]
				local price = Config.GetSellPrice(item)
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -8, 0, 84)
				row.BackgroundColor3 = rarity.Color:Lerp(Color3.new(0, 0, 0), 0.82)
				row.LayoutOrder = -(item.Rarity * 10 + item.Order)
				row.Parent = list
				local edge = Instance.new("Frame")
				edge.Size = UDim2.new(0, 5, 1, 0)
				edge.BackgroundColor3 = rarity.Color
				edge.BorderSizePixel = 0
				edge.Parent = row
				icon(item, row)
				local name = newLabel(row, UDim2.new(1, -330, 0, 24), UDim2.fromOffset(88, 8), item.Name, 18)
				name.TextColor3 = rarity.Color
				name.Font = Enum.Font.Arcade
				local tag = newLabel(row, UDim2.new(1, -330, 0, 18), UDim2.fromOffset(88, 34), rarity.Caps .. "   x" .. free, 14)
				tag.TextColor3 = Color3.fromRGB(200, 200, 215)
				local priceL = newLabel(row, UDim2.new(1, -330, 0, 20), UDim2.fromOffset(88, 56), "$" .. Config.Format(price) .. " each", 15)
				priceL.TextColor3 = Color3.fromRGB(255, 205, 60)
				local sell1 = newButton("Sell 1", UDim2.fromOffset(110, 34), Color3.fromRGB(60, 170, 90))
				sell1.Position = UDim2.new(1, -236, 0.5, -17)
				sell1.Parent = row
				sell1.Activated:Connect(function() sellRemote:FireServer(item.Id, 1) end)
				local sellAll = newButton("Sell all  $" .. Config.Format(price * free), UDim2.fromOffset(112, 34), Color3.fromRGB(210, 110, 40))
				sellAll.TextSize = 13
				sellAll.Position = UDim2.new(1, -120, 0.5, -17)
				sellAll.Parent = row
				sellAll.Activated:Connect(function()
					askConfirm(string.format("Sell %d x %s for $%s?", free, item.Name, Config.Format(price * free)), function()
						sellRemote:FireServer(item.Id, "all")
					end)
				end)
				table.insert(rows, row)
				-- style arcade : angles droits, bordure noire
				for _, d in ipairs(row:GetDescendants()) do
					if d:IsA("UICorner") then d:Destroy() end
					if d:IsA("TextButton") then
						d.Font = Enum.Font.Arcade
						local st = Instance.new("UIStroke")
						st.Thickness = 2
						st.Color = Color3.fromRGB(8, 6, 16)
						st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
						st.Parent = d
					end
				end
			end
		end
		emptyText.Visible = n == 0
		-- total de tout ce qui peut être vendu
		local totalCount, totalGain = 0, 0
		for _, item in ipairs(Config.Items) do
			local v = inventoryF:FindFirstChild(item.Id)
			local free = v and (v.Value - placedCount(item.Id)) or 0
			if free > 0 then
				totalCount += free
				totalGain += Config.GetSellPrice(item) * free
			end
		end
		sellEverything.Text = totalCount > 0 and ("SELL ALL  $" .. Config.Format(totalGain)) or "SELL ALL"
		sellEverything.BackgroundColor3 = totalCount > 0 and Color3.fromRGB(210, 70, 50) or Color3.fromRGB(90, 90, 100)
		sellEverything:SetAttribute("Count", totalCount)
		sellEverything:SetAttribute("Gain", totalGain)
	end
	sellEverything.Activated:Connect(function()
		local count = sellEverything:GetAttribute("Count") or 0
		if count < 1 then return end
		askConfirm(string.format("Sell ALL %d items (not on pedestals) for $%s? This cannot be undone.", count, Config.Format(sellEverything:GetAttribute("Gain") or 0)), function()
			sellRemote:FireServer("*", "all")
		end)
	end)
	game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, who)
		if who == player and prompt.Name == "SellPrompt" then
			rebuild()
			win.Visible = true
		end
	end)
	local function refreshIfOpen()
		if win.Visible then rebuild() end
	end
	for _, v in ipairs(inventoryF:GetChildren()) do v.Changed:Connect(refreshIfOpen) end
	for i = 1, Config.SlotCount do
		local slot = slotsF:WaitForChild("Slot" .. i)
		slot.Item.Changed:Connect(refreshIfOpen)
	end
end

-- Habillage arcade de l'interface : angles droits, épaisse bordure noire, liseré néon, ombre portée pixel,
-- police arcade pour les titres et les chiffres (argent, force, puissance, collection, boutique, boutons) ----------
do
	local DARK = Color3.fromRGB(8, 6, 16)
	local BG = Color3.fromRGB(22, 18, 42)
	local function shadowFor(frame, offset)
		local sh = Instance.new("Frame")
		sh.Name = frame.Name .. "Shadow"
		sh.AnchorPoint = frame.AnchorPoint
		sh.Size = frame.Size
		sh.Position = frame.Position + UDim2.fromOffset(offset, offset)
		sh.BackgroundColor3 = DARK
		sh.BackgroundTransparency = 0.25
		sh.BorderSizePixel = 0
		sh.ZIndex = math.max(frame.ZIndex - 1, 0)
		sh.Visible = frame.Visible
		sh.Parent = frame.Parent
		frame:GetPropertyChangedSignal("Visible"):Connect(function() sh.Visible = frame.Visible end)
		frame:GetPropertyChangedSignal("Position"):Connect(function() sh.Position = frame.Position + UDim2.fromOffset(offset, offset) end)
		frame:GetPropertyChangedSignal("Size"):Connect(function() sh.Size = frame.Size end)
		return sh
	end
	local function skinText(d)
		if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
			if d.Font == Enum.Font.GothamBlack or d.TextSize >= 15 then
				d.Font = Enum.Font.Arcade
				d.TextSize = math.floor(d.TextSize * 1.1 + 0.5)
			end
		end
	end
	local function arcadeize(root, accent, opts)
		if not root then return end
		opts = opts or {}
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("UICorner") then
				d:Destroy()
			else
				skinText(d)
				if d:IsA("TextButton") and not d:FindFirstChildOfClass("UIStroke") and d.BackgroundTransparency < 1 then
					local st = Instance.new("UIStroke")
					st.Thickness = 2
					st.Color = DARK
					st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					st.Parent = d
				end
			end
		end
		local corner = root:FindFirstChildOfClass("UICorner")
		if corner then corner:Destroy() end
		skinText(root)
		if not opts.keepColor then
			root.BackgroundColor3 = BG
			root.BackgroundTransparency = 0
		end
		local stroke = root:FindFirstChildOfClass("UIStroke")
		if not stroke then
			stroke = Instance.new("UIStroke")
			stroke.Parent = root
		end
		stroke.Thickness = 3
		stroke.Color = DARK
		stroke.Transparency = 0
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		-- liseré néon à l'intérieur de la bordure noire
		local inner = Instance.new("Frame")
		inner.Name = "ArcadeLiner"
		inner.Size = UDim2.new(1, -6, 1, -6)
		inner.Position = UDim2.fromOffset(3, 3)
		inner.BackgroundTransparency = 1
		inner.Active = false
		inner.ZIndex = root.ZIndex
		inner.Parent = root
		local liner = Instance.new("UIStroke")
		liner.Thickness = 2
		liner.Color = accent
		liner.Parent = inner
		-- bandeau clair en haut, comme une borne d'arcade
		if not opts.noBand then
			local band = Instance.new("Frame")
			band.Name = "ArcadeBand"
			band.Size = UDim2.new(1, -6, 0, 4)
			band.Position = UDim2.fromOffset(3, 3)
			band.BackgroundColor3 = accent
			band.BorderSizePixel = 0
			band.ZIndex = root.ZIndex
			band.Parent = root
		end
		shadowFor(root, opts.shadow or 5)
	end

	task.defer(function()
		local GOLD = Color3.fromRGB(255, 205, 60)
		arcadeize(moneyFrame, GOLD)
		arcadeize(strengthFrame, Color3.fromRGB(90, 230, 120))
		arcadeize(powerFrame, Color3.fromRGB(70, 220, 255))
		-- pièce pixel : carré doré aux coins coupés
		coinIcon.BackgroundColor3 = GOLD
		for _, k in ipairs({{0, 0}, {1, 0}, {0, 1}, {1, 1}}) do
			local cut = Instance.new("Frame")
			cut.AnchorPoint = Vector2.new(k[1], k[2])
			cut.Position = UDim2.fromScale(k[1], k[2])
			cut.Size = UDim2.fromOffset(7, 7)
			cut.BackgroundColor3 = Color3.fromRGB(22, 18, 42)
			cut.BorderSizePixel = 0
			cut.ZIndex = coinIcon.ZIndex + 2
			cut.Parent = coinIcon
		end
		coinMark.Font = Enum.Font.Arcade
		coinsCaption.TextColor3 = GOLD
		coinsLabel.Font = Enum.Font.Arcade
		coinsLabel.TextSize = 32
		coinsLabel.TextStrokeTransparency = 0
		coinsLabel.TextStrokeColor3 = Color3.fromRGB(90, 50, 0)
		strCaption.TextColor3 = Color3.fromRGB(90, 230, 120)
		levelLabel.TextStrokeTransparency = 0
		powerTitle.TextColor3 = Color3.fromRGB(70, 220, 255)
		arcadeize(gui:FindFirstChild("CollectionButton"), Color3.fromRGB(150, 200, 255), {keepColor = true, noBand = true, shadow = 4})
		arcadeize(gui:FindFirstChild("ShopsButton"), Color3.fromRGB(255, 190, 120), {keepColor = true, noBand = true, shadow = 4})
		arcadeize(gui:FindFirstChild("CollectionWindow"), Color3.fromRGB(90, 160, 255), {shadow = 7})
		arcadeize(gui:FindFirstChild("ShopWindow"), Color3.fromRGB(255, 140, 60), {shadow = 7})
		arcadeize(gui:FindFirstChild("SellWindow"), Color3.fromRGB(90, 230, 120), {shadow = 7})
		arcadeize(gui:FindFirstChild("TutorialBanner"), GOLD, {shadow = 6})
		arcadeize(gui:FindFirstChild("PassesButton"), Color3.fromRGB(220, 160, 255), {keepColor = true, noBand = true, shadow = 4})
		arcadeize(gui:FindFirstChild("PassWindow"), Color3.fromRGB(200, 110, 255), {shadow = 7})
		arcadeize(gui:FindFirstChild("UnlockWindow"), GOLD, {shadow = 7})
		arcadeize(gui:FindFirstChild("SettingsWindow"), Color3.fromRGB(160, 170, 200), {shadow = 7})
		arcadeize(gui:FindFirstChild("SettingsButton"), Color3.fromRGB(190, 200, 220), {keepColor = true, noBand = true, shadow = 4})
		arcadeize(gui:FindFirstChild("InventoryButton"), Color3.fromRGB(255, 190, 110), {keepColor = true, noBand = true, shadow = 4})
		arcadeize(gui:FindFirstChild("InventoryWindow"), Color3.fromRGB(255, 170, 80), {shadow = 7})
		-- annonce de l'objet obtenu (les couleurs suivent la rareté, voir showItemPopup)
		arcadeize(popup, Color3.new(1, 1, 1), {shadow = 6})
		popupName.Font = Enum.Font.Arcade
		popupName.TextSize = 30
		popupName.TextStrokeTransparency = 0
		popupName.TextStrokeColor3 = Color3.fromRGB(10, 8, 20)
		popupInfo.Font = Enum.Font.Arcade
		popupInfo.TextSize = 16
		popupRarity.Font = Enum.Font.Arcade
		popupRarity.TextSize = 18
		-- barre des zones : bordure noire épaisse, séparations pixel, noms en police arcade
		local zc = zoneBar:FindFirstChildOfClass("UICorner")
		if zc then zc:Destroy() end
		zoneBarStroke.Thickness = 3
		zoneBarStroke.Color = DARK
		for k, seg in ipairs(zoneBar:GetChildren()) do
			if seg:IsA("Frame") and seg ~= zoneMarker then
				local cornerSeg = seg:FindFirstChildOfClass("UICorner")
				if cornerSeg then cornerSeg:Destroy() end
				local sep = Instance.new("Frame")
				sep.Name = "ArcadeSep"
				sep.BorderSizePixel = 0
				sep.BackgroundColor3 = DARK
				sep.Size = UDim2.new(0, 3, 1, 0)
				sep.Position = UDim2.new(1, -1, 0, 0)
				sep.ZIndex = 2
				sep.Parent = seg
				local hl = Instance.new("Frame") -- reflet clair en haut de chaque case
				hl.Name = "ArcadeHighlight"
				hl.BorderSizePixel = 0
				hl.BackgroundColor3 = Color3.new(1, 1, 1)
				hl.BackgroundTransparency = 0.65
				hl.Size = UDim2.new(1, 0, 0, 5)
				hl.Parent = seg
				for _, t in ipairs(seg:GetChildren()) do
					if t:IsA("TextLabel") then
						t.Font = Enum.Font.Arcade
						t.TextScaled = true
						local lim = Instance.new("UITextSizeConstraint")
						lim.MaxTextSize = 17
						lim.Parent = t
						t.ZIndex = 3
					end
				end
			end
		end
		shadowFor(zoneBar, 4)
		-- repère du joueur : avatar carré, compteur de chance en police arcade
		local ac = avatarImage:FindFirstChildOfClass("UICorner")
		if ac then ac:Destroy() end
		avatarStroke.Color = DARK
		local mc = markerLabel:FindFirstChildOfClass("UICorner")
		if mc then mc:Destroy() end
		markerLabel.Font = Enum.Font.Arcade
		markerLabel.TextSize = 20
		markerLabel.BackgroundColor3 = BG
		markerLabel.TextColor3 = GOLD
		markerLabelStroke.Thickness = 3
		markerLabelStroke.Color = DARK
	end)
end

-- Manette : raccourcis, navigation dans les fenêtres et aide à l'écran ------------------------------------------
do
	local GuiService = game:GetService("GuiService")
	local WINDOWS = {"ShopWindow", "CollectionWindow", "PassWindow", "SellWindow", "UnlockWindow", "SettingsWindow"}
	local function isGamepad()
		local t = UserInputService:GetLastInputType()
		return t.Name:sub(1, 7) == "Gamepad"
	end
	local function openWindow()
		for _, n in ipairs(WINDOWS) do
			local w = gui:FindFirstChild(n)
			if w and w.Visible then return w end
		end
	end
	-- à l'ouverture d'une fenêtre à la manette, on sélectionne son premier bouton (croix + A pour naviguer / valider)
	local function selectFirst(w)
		local best, bestY, bestX
		for _, d in ipairs(w:GetDescendants()) do
			if d:IsA("GuiButton") and d.Visible and d.Text ~= "X" and d.AbsoluteSize.X > 0 then
				local p = d.AbsolutePosition
				if not best or p.Y < bestY - 2 or (math.abs(p.Y - bestY) <= 2 and p.X < bestX) then
					best, bestY, bestX = d, p.Y, p.X
				end
			end
		end
		GuiService.SelectedObject = best
	end
	for _, n in ipairs(WINDOWS) do
		task.spawn(function()
			local w = gui:WaitForChild(n, 30)
			if not w then return end
			w:GetPropertyChangedSignal("Visible"):Connect(function()
				if w.Visible and isGamepad() then
					task.defer(selectFirst, w)
				elseif not w.Visible and GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(w) then
					GuiService.SelectedObject = nil
				end
			end)
		end)
	end
	local POWER_STEPS = {25, 50, 75, 100}
	UserInputService.InputBegan:Connect(function(input)
		local key = input.KeyCode
		if key == Enum.KeyCode.ButtonB then
			-- B : ferme la fenêtre ouverte
			local w = openWindow()
			if w then
				w.Visible = false
				GuiService.SelectedObject = nil
			end
			return
		end
		if GuiService.SelectedObject then return end -- la croix navigue dans la fenêtre
		if key == Enum.KeyCode.DPadDown then
			panel.Visible = not panel.Visible -- collection
		elseif key == Enum.KeyCode.ButtonY then
			local w = gui:FindFirstChild("PassWindow")
			if w then w.Visible = not w.Visible end
		elseif key == Enum.KeyCode.ButtonSelect then
			local pop = gui:FindFirstChild("OfferPopup")
			local w = gui:FindFirstChild("UnlockWindow")
			if pop and pop.Visible and w then w.Visible = true end
		elseif key == Enum.KeyCode.DPadLeft or key == Enum.KeyCode.DPadRight then
			-- croix gauche / droite : puissance du coup 25 / 50 / 75 / 100 %
			local pct = player:GetAttribute("PowerPct") or 100
			local idx = 4
			for i, v in ipairs(POWER_STEPS) do
				if pct <= v then idx = i break end
			end
			idx = math.clamp(idx + (key == Enum.KeyCode.DPadRight and 1 or -1), 1, #POWER_STEPS)
			applyPower(POWER_STEPS[idx], true)
		end
	end)

	-- aide manette (visible seulement quand on joue à la manette)
	local help = Instance.new("TextLabel")
	help.Name = "GamepadHelp"
	help.AnchorPoint = Vector2.new(1, 1)
	help.Position = UDim2.new(1, -16, 1, -92)
	help.Size = UDim2.fromOffset(250, 150)
	help.BackgroundColor3 = Color3.fromRGB(22, 18, 42)
	help.BackgroundTransparency = 0.15
	help.BorderSizePixel = 0
	help.Font = Enum.Font.Arcade
	help.TextSize = 14
	help.TextColor3 = Color3.new(1, 1, 1)
	help.TextXAlignment = Enum.TextXAlignment.Left
	help.TextYAlignment = Enum.TextYAlignment.Top
	help.Text = "  R2 / X  PUNCH\n  L1 / R1  ITEMS\n  UP  SHOPS    DOWN  COLLECTION\n  LEFT / RIGHT  POWER\n  Y  PASSES    L3  SPRINT\n  B  CLOSE"
	help.Visible = false
	help.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.Parent = help
	local hs = Instance.new("UIStroke")
	hs.Thickness = 2
	hs.Color = Color3.fromRGB(70, 230, 255)
	hs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	hs.Parent = help
	-- l'aide n'apparaît que pendant le tutoriel ET quand le joueur joue réellement à la manette
	-- (dernière entrée = manette) ; elle disparaît dès qu'il reprend la souris ou le clavier
	local function updateHelp()
		local usingPad = isGamepad()
		local inTutorial = (player:GetAttribute("TutorialStep") or 0) ~= 0
		help.Visible = usingPad and inTutorial
	end
	UserInputService.LastInputTypeChanged:Connect(updateHelp)
	UserInputService.GamepadDisconnected:Connect(updateHelp)
	player:GetAttributeChangedSignal("TutorialStep"):Connect(updateHelp)
	updateHelp()
end

-- Sons d'interface : un clic sur chaque bouton ; musique d'ambiance douce -----------------------------------
do
	local hooked = setmetatable({}, {__mode = "k"})
	local function hook(b)
		if b:IsA("GuiButton") and not hooked[b] then
			hooked[b] = true
			b.Activated:Connect(function()
				GameSounds.UI("Click", 0.35)
			end)
		end
	end
	for _, g in ipairs({gui, player.PlayerGui}) do
		for _, d in ipairs(g:GetDescendants()) do hook(d) end
		g.DescendantAdded:Connect(hook)
	end
	GameSounds.StartMusic(0.07)
end


-- Statistiques du joueur : bouton carré (graphique en pixel art) à droite du sac à dos + fenêtre -------------------
do
	local DARK = Color3.fromRGB(8, 6, 16)
	local ACCENT = Color3.fromRGB(110, 220, 255)
	local function arcadeBox(f, accent, thick)
		local c = f:FindFirstChildOfClass("UICorner") if c then c:Destroy() end
		local st = Instance.new("UIStroke")
		st.Thickness = thick or 3
		st.Color = DARK
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = f
		local inner = Instance.new("Frame")
		inner.Name = "ArcadeLiner"
		inner.Size = UDim2.new(1, -6, 1, -6)
		inner.Position = UDim2.fromOffset(3, 3)
		inner.BackgroundTransparency = 1
		inner.Active = false
		inner.Parent = f
		local liner = Instance.new("UIStroke")
		liner.Thickness = 2
		liner.Color = accent
		liner.Parent = inner
	end

	local btn = newButton("", UDim2.fromOffset(46, 46), Color3.fromRGB(28, 26, 44))
	btn.Name = "StatsButton"
	btn.AnchorPoint = Vector2.new(0, 0.5)
	btn.Position = UDim2.new(0, 128, 0.5, -86) -- à droite du sac à dos
	btn.Parent = gui
	arcadeBox(btn, ACCENT)
	local CHART = {
		".........CC.",
		"......YY.CC.",
		"......YY.CC.",
		"...GG.YY.CC.",
		"...GG.YY.CC.",
		"RR.GG.YY.CC.",
		"RR.GG.YY.CC.",
		"RR.GG.YY.CC.",
		"XXXXXXXXXXXX",
	}
	local COLORS = {
		R = Color3.fromRGB(240, 80, 90), G = Color3.fromRGB(90, 230, 120),
		Y = Color3.fromRGB(255, 205, 60), C = Color3.fromRGB(110, 220, 255),
		X = Color3.fromRGB(205, 210, 222),
	}
	local PX = 3
	local icon = Instance.new("Frame")
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromOffset(12 * PX, #CHART * PX)
	icon.ZIndex = 3
	icon.Parent = btn
	for r, line in ipairs(CHART) do
		for c = 1, #line do
			local col = COLORS[line:sub(c, c)]
			if col then
				local px = Instance.new("Frame")
				px.BorderSizePixel = 0
				px.Size = UDim2.fromOffset(PX, PX)
				px.Position = UDim2.fromOffset((c - 1) * PX, (r - 1) * PX)
				px.BackgroundColor3 = col
				px.ZIndex = 3
				px.Parent = icon
			end
		end
	end
	local iconScale = Instance.new("UIScale")
	iconScale.Parent = icon
	btn.MouseEnter:Connect(function() iconScale.Scale = 1.12 end)
	btn.MouseLeave:Connect(function() iconScale.Scale = 1 end)

	local win = Instance.new("Frame")
	win.Name = "StatsWindow"
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.fromScale(0.5, 0.48)
	win.Size = UDim2.fromOffset(520, 470)
	win.BackgroundColor3 = Color3.fromRGB(22, 18, 42)
	win.BorderSizePixel = 0
	win.Active = true
	win.Visible = false
	win.Parent = gui
	arcadeBox(win, ACCENT)
	local band = Instance.new("Frame")
	band.Size = UDim2.new(1, -6, 0, 4)
	band.Position = UDim2.fromOffset(3, 3)
	band.BackgroundColor3 = ACCENT
	band.BorderSizePixel = 0
	band.Parent = win
	local title = newLabel(win, UDim2.new(1, -80, 0, 36), UDim2.fromOffset(18, 14), "Your Stats", 28)
	title.Font = Enum.Font.Arcade
	local close = newButton("X", UDim2.fromOffset(40, 40), Color3.fromRGB(190, 50, 50))
	close.Position = UDim2.new(1, -54, 0, 12)
	close.Font = Enum.Font.Arcade
	close.Parent = win
	arcadeBox(close, Color3.fromRGB(255, 120, 120), 2)
	close.Activated:Connect(function() win.Visible = false end)
	btn.Activated:Connect(function() win.Visible = not win.Visible end)

	local ROWS = {
		{"Punches thrown", function(a) return Config.FormatRate(a.Throws) end},
		{"PERFECT hits", function(a) return Config.FormatRate(a.Perfect) .. (a.Throws > 0 and string.format("  (%d%%)", math.floor(a.Perfect / a.Throws * 100 + 0.5)) or "") end},
		{"Lucky Punches", function(a) return Config.FormatRate(a.Lucky) end},
		{"Trophies won", function(a) return Config.FormatRate(a.Trophies) end},
		{"Secret trophies won", function(a) return Config.FormatRate(a.Secrets) end},
		{"Collection", function(a) return a.Found .. " / " .. #Config.Items end},
		{"Farthest zone", function(a) return a.BestZone > 0 and Config.Zones[a.BestZone].Name or "-" end},
		{"Best punch range", function(a) return Config.Format(a.BestRange) end},
		{"Total money earned", function(a) return "$" .. Config.Format(a.Earned) end},
		{"Trophies sold", function(a) return Config.FormatRate(a.Sold) end},
		{"Play time", function(a) return a.Time end},
	}
	local values = {}
	for i, row in ipairs(ROWS) do
		local r = Instance.new("Frame")
		r.Size = UDim2.new(1, -36, 0, 30)
		r.Position = UDim2.fromOffset(18, 58 + (i - 1) * 36)
		r.BackgroundColor3 = (i % 2 == 0) and Color3.fromRGB(30, 26, 54) or Color3.fromRGB(16, 14, 30)
		r.BorderSizePixel = 0
		r.Parent = win
		local l = newLabel(r, UDim2.new(0.6, -10, 1, 0), UDim2.fromOffset(10, 0), row[1], 16)
		l.Font = Enum.Font.Arcade
		l.TextColor3 = Color3.fromRGB(200, 200, 220)
		local v = newLabel(r, UDim2.new(0.4, -10, 1, 0), UDim2.new(0.6, 0, 0, 0), "", 17)
		v.Font = Enum.Font.Arcade
		v.TextXAlignment = Enum.TextXAlignment.Right
		v.TextColor3 = Color3.fromRGB(255, 205, 60)
		values[i] = v
	end

	local function playTime()
		local sec = (player:GetAttribute("PlayTimeBase") or 0) + math.max(workspace:GetServerTimeNow() - (player:GetAttribute("JoinedAt") or workspace:GetServerTimeNow()), 0)
		sec = math.floor(sec)
		local h, m = sec // 3600, (sec % 3600) // 60
		if h > 0 then return string.format("%dh %02dm", h, m) end
		return string.format("%dm %02ds", m, sec % 60)
	end
	local function refreshStats()
		local a = {}
		for _, k in ipairs({"Throws", "Perfect", "Lucky", "Earned", "BestRange", "BestZone", "Trophies", "Secrets", "Sold"}) do
			a[k] = player:GetAttribute("Stat_" .. k) or 0
		end
		local found = 0
		local disc = player:GetAttribute("Discovered") or ""
		for _, item in ipairs(Config.Items) do
			if inventory[item.Id].Value > 0 or string.find(disc, "," .. item.Id .. ",", 1, true) then found += 1 end
		end
		a.Found = found
		a.Time = playTime()
		for i, row in ipairs(ROWS) do values[i].Text = row[2](a) end
	end
	task.spawn(function()
		while true do
			if win.Visible then refreshStats() end
			task.wait(1)
		end
	end)
	win:GetPropertyChangedSignal("Visible"):Connect(function() if win.Visible then refreshStats() end end)
end

-- Événement horaire « LUCK x2 » : panneau en haut à droite (compte à rebours) + annonce au début --------------
do
	local panel = Instance.new("Frame")
	panel.Name = "LuckEvent"
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -16, 0, 30)
	panel.Size = UDim2.fromOffset(230, 58)
	panel.BackgroundColor3 = Color3.fromRGB(22, 18, 42)
	panel.BorderSizePixel = 0
	panel.Parent = gui
	local edge = Instance.new("UIStroke")
	edge.Thickness = 3
	edge.Color = Color3.fromRGB(8, 6, 16)
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Parent = panel
	local inner = Instance.new("Frame")
	inner.Size = UDim2.new(1, -6, 1, -6)
	inner.Position = UDim2.fromOffset(3, 3)
	inner.BackgroundTransparency = 1
	inner.Parent = panel
	local liner = Instance.new("UIStroke")
	liner.Thickness = 2
	liner.Parent = inner
	local title = newLabel(panel, UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 5), "", 18)
	title.Font = Enum.Font.Arcade
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.TextStrokeTransparency = 0
	title.TextStrokeColor3 = Color3.fromRGB(10, 8, 20)
	local timer = newLabel(panel, UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 31), "", 15)
	timer.Font = Enum.Font.Arcade
	timer.TextXAlignment = Enum.TextXAlignment.Center
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local GOLD, GREY = Color3.fromRGB(255, 205, 60), Color3.fromRGB(170, 170, 195)
	local wasActive = nil
	local function mmss(sec)
		sec = math.max(math.floor(sec), 0)
		return string.format("%02d:%02d", sec // 60, sec % 60)
	end
	-- panneaux du lobby (en haut des murs de chaque côté de l'entrée du couloir) : mis à jour par chaque client
	local signsFolder = workspace:WaitForChild("EventSigns", 10)
	local lastSign = -1
	local function updateSigns(active, left)
		if not signsFolder then return end
		local sec = math.floor(left)
		if sec == lastSign then return end
		lastSign = sec
		for _, m in ipairs(signsFolder:GetChildren()) do
			local sg = m:FindFirstChild("Panneau") and m.Panneau:FindFirstChild("Affiche")
			local frame = m:FindFirstChild("Cadre")
			if sg then
				sg.Title.Text = active and ("LUCK x" .. Config.LuckEvent.Mult .. " ACTIVE!") or ("NEXT LUCK x" .. Config.LuckEvent.Mult)
				sg.Title.TextColor3 = active and Color3.fromRGB(255, 225, 90) or Color3.fromRGB(255, 205, 60)
				sg.Timer.Text = (active and "ENDS IN " or "IN ") .. mmss(left)
				sg.Timer.TextColor3 = active and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(230, 230, 245)
			end
			if frame then
				frame.Color = active and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 205, 60)
			end
		end
	end
	RunService.RenderStepped:Connect(function()
		local active, left = Config.LuckEventInfo(workspace:GetServerTimeNow())
		updateSigns(active, left)
		if active then
			title.Text = "LUCK x" .. Config.LuckEvent.Mult .. " EVENT!"
			title.TextColor3 = GOLD
			timer.Text = "ends in " .. mmss(left)
			timer.TextColor3 = Color3.fromRGB(255, 240, 180)
			liner.Color = GOLD
			scale.Scale = 1 + 0.04 * math.sin(os.clock() * 5)
		else
			title.Text = "NEXT LUCK x" .. Config.LuckEvent.Mult
			title.TextColor3 = GREY
			timer.Text = "in " .. mmss(left)
			timer.TextColor3 = GREY
			liner.Color = Color3.fromRGB(90, 90, 120)
			scale.Scale = 1
		end
		if wasActive == false and active then
			-- début de l'événement : annonce à l'écran
			ItemVisuals.Banner("LUCK x" .. Config.LuckEvent.Mult .. "!", GOLD, Color3.fromRGB(120, 60, 0))
			GameSounds.UI("Chime", 0.6)
			toast("Luck x" .. Config.LuckEvent.Mult .. " event for " .. math.floor(Config.LuckEvent.Duration / 60) .. " minutes!", true)
		end
		wasActive = active
	end)
end

-- Récompenses : connexion quotidienne (calendrier) + cadeaux de temps de jeu (paquet cadeau) ------------------------
do
	local DARK = Color3.fromRGB(8, 6, 16)
	local GOLDC = Color3.fromRGB(255, 205, 60)
	local GREEN = Color3.fromRGB(70, 200, 90)
	local claimDailyRemote = remotes:WaitForChild("ClaimDaily")
	local claimPlayRemote = remotes:WaitForChild("ClaimPlayReward")
	local slotsFolder = player:WaitForChild("Slots")

	local function arcadeBox(f, accent, thick)
		local c = f:FindFirstChildOfClass("UICorner") if c then c:Destroy() end
		local st = Instance.new("UIStroke")
		st.Thickness = thick or 3
		st.Color = DARK
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = f
		local inner = Instance.new("Frame")
		inner.Name = "ArcadeLiner"
		inner.Size = UDim2.new(1, -6, 1, -6)
		inner.Position = UDim2.fromOffset(3, 3)
		inner.BackgroundTransparency = 1
		inner.Active = false
		inner.Parent = f
		local liner = Instance.new("UIStroke")
		liner.Thickness = 2
		liner.Color = accent
		liner.Parent = inner
		return liner
	end
	local function pixelIcon(parent, rows, colors, px)
		local icon = Instance.new("Frame")
		icon.BackgroundTransparency = 1
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = UDim2.fromOffset(#rows[1] * px, #rows * px)
		icon.ZIndex = 3
		icon.Parent = parent
		for r, line in ipairs(rows) do
			for c = 1, #line do
				local col = colors[line:sub(c, c)]
				if col then
					local p = Instance.new("Frame")
					p.BorderSizePixel = 0
					p.Size = UDim2.fromOffset(px, px)
					p.Position = UDim2.fromOffset((c - 1) * px, (r - 1) * px)
					p.BackgroundColor3 = col
					p.ZIndex = 3
					p.Parent = icon
				end
			end
		end
		local s = Instance.new("UIScale")
		s.Parent = icon
		return icon, s
	end
	local function hudButton(name, x, accent, rows, colors)
		local b = newButton("", UDim2.fromOffset(46, 46), Color3.fromRGB(28, 26, 44))
		b.Name = name
		b.AnchorPoint = Vector2.new(0, 0.5)
		b.Position = UDim2.new(0, x, 0.5, -86)
		b.Parent = gui
		arcadeBox(b, accent)
		local _, s = pixelIcon(b, rows, colors, 3)
		b.MouseEnter:Connect(function() s.Scale = 1.12 end)
		b.MouseLeave:Connect(function() s.Scale = 1 end)
		local badge = Instance.new("TextLabel")
		badge.Name = "Badge"
		badge.Size = UDim2.fromOffset(20, 20)
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = UDim2.new(1, -2, 0, 2)
		badge.BackgroundColor3 = Color3.fromRGB(230, 40, 50)
		badge.BorderSizePixel = 0
		badge.Font = Enum.Font.Arcade
		badge.TextSize = 16
		badge.TextColor3 = Color3.new(1, 1, 1)
		badge.Text = "!"
		badge.ZIndex = 5
		badge.Visible = false
		badge.Parent = b
		local bs = Instance.new("UIStroke")
		bs.Thickness = 2
		bs.Color = DARK
		bs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		bs.Parent = badge
		return b, badge
	end
	local function newWindow(name, w, h, accent, titleText)
		local win = Instance.new("Frame")
		win.Name = name
		win.AnchorPoint = Vector2.new(0.5, 0.5)
		win.Position = UDim2.fromScale(0.5, 0.48)
		win.Size = UDim2.fromOffset(w, h)
		win.BackgroundColor3 = Color3.fromRGB(22, 18, 42)
		win.BorderSizePixel = 0
		win.Active = true
		win.Visible = false
		win.Parent = gui
		arcadeBox(win, accent)
		local band = Instance.new("Frame")
		band.Size = UDim2.new(1, -6, 0, 4)
		band.Position = UDim2.fromOffset(3, 3)
		band.BackgroundColor3 = accent
		band.BorderSizePixel = 0
		band.Parent = win
		local title = newLabel(win, UDim2.new(1, -80, 0, 36), UDim2.fromOffset(18, 14), titleText, 28)
		title.Font = Enum.Font.Arcade
		local close = newButton("X", UDim2.fromOffset(40, 40), Color3.fromRGB(190, 50, 50))
		close.Position = UDim2.new(1, -54, 0, 12)
		close.Font = Enum.Font.Arcade
		close.Parent = win
		arcadeBox(close, Color3.fromRGB(255, 120, 120), 2)
		close.Activated:Connect(function() win.Visible = false end)
		return win
	end
	local function card(parent, size, pos)
		local c = Instance.new("Frame")
		c.Size = size
		c.Position = pos
		c.BackgroundColor3 = Color3.fromRGB(16, 14, 30)
		c.BorderSizePixel = 0
		c.Parent = parent
		local liner = arcadeBox(c, Color3.fromRGB(90, 90, 120), 2)
		return c, liner
	end
	local function arcadeText(parent, size, pos, text, ts, color)
		local l = newLabel(parent, size, pos, text, ts)
		l.Font = Enum.Font.Arcade
		l.TextXAlignment = Enum.TextXAlignment.Center
		l.TextColor3 = color or Color3.new(1, 1, 1)
		l.TextStrokeTransparency = 0.2
		l.TextStrokeColor3 = DARK
		return l
	end
	local function income()
		local total = 0
		for i = 1, Config.SlotCount do
			local s = slotsFolder:FindFirstChild("Slot" .. i)
			local item = s and Config.ItemsById[s.Item.Value]
			if item then total += Config.GetIncome(item) end
		end
		return total * Config.PassMult(player, "Money")
	end
	local function hms(sec)
		sec = math.max(math.floor(sec), 0)
		if sec >= 3600 then return string.format("%d:%02d:%02d", sec // 3600, (sec % 3600) // 60, sec % 60) end
		return string.format("%02d:%02d", sec // 60, sec % 60)
	end
	local function inTutorial() return (player:GetAttribute("TutorialStep") or 0) ~= 0 end

	-- « Daily Rewards » : 7 jours ---------------------------------------------------------------
	local CAL = {
		".R.....R..",
		"RRRRRRRRRR",
		"RRRRRRRRRR",
		"WWWWWWWWWW",
		"WGWWGWWGWW",
		"WWWWWWWWWW",
		"WGWWGWWYYW",
		"WWWWWWWYYW",
		"WWWWWWWWWW",
	}
	local dailyBtn, dailyBadge = hudButton("DailyButton", 184, GOLDC, CAL, {
		R = Color3.fromRGB(230, 60, 70), W = Color3.fromRGB(235, 235, 245),
		G = Color3.fromRGB(150, 150, 170), Y = GOLDC,
	})
	local dailyWin = newWindow("DailyWindow", 600, 330, GOLDC, "Daily Rewards")
	local dSub = newLabel(dailyWin, UDim2.new(1, -36, 0, 20), UDim2.fromOffset(18, 52), "Come back every day! Missing a day restarts the streak.", 14)
	dSub.Font = Enum.Font.Arcade
	dSub.TextColor3 = Color3.fromRGB(190, 190, 215)
	local dayCards = {}
	for i, r in ipairs(Config.DailyRewards) do
		local c, liner = card(dailyWin, UDim2.fromOffset(74, 150), UDim2.fromOffset(18 + (i - 1) * 81, 84))
		if r.LuckBoost then c.BackgroundColor3 = Color3.fromRGB(52, 40, 12) end
		arcadeText(c, UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 8), "DAY " .. i, 17, r.LuckBoost and GOLDC or Color3.new(1, 1, 1))
		local money = arcadeText(c, UDim2.new(1, -6, 0, 22), UDim2.fromOffset(3, 50), "", 15, GOLDC)
		money.TextScaled = true
		local extra = arcadeText(c, UDim2.new(1, -6, 0, 34), UDim2.fromOffset(3, 76), r.LuckBoost and "+ LUCK x" .. Config.LuckBoostMult or "", 13, Color3.fromRGB(120, 255, 140))
		extra.TextWrapped = true
		local state = arcadeText(c, UDim2.new(1, 0, 0, 20), UDim2.new(0, 0, 1, -28), "", 14)
		dayCards[i] = {frame = c, liner = liner, money = money, state = state}
	end
	local dClaim = newButton("CLAIM!", UDim2.fromOffset(220, 46), GREEN)
	dClaim.AnchorPoint = Vector2.new(0.5, 0)
	dClaim.Position = UDim2.new(0.5, 0, 0, 260)
	dClaim.Font = Enum.Font.Arcade
	dClaim.TextSize = 24
	dClaim.Parent = dailyWin
	arcadeBox(dClaim, Color3.fromRGB(170, 255, 170), 3)
	dClaim.Activated:Connect(function()
		if dClaim.Active then claimDailyRemote:FireServer() end
	end)

	local function dailyInfo()
		local now = workspace:GetServerTimeNow()
		local today = Config.DayNumber(now)
		local day, available, streak = Config.DailyState(player:GetAttribute("DailyLast") or -10, player:GetAttribute("DailyStreak") or 0, today)
		local nDays = #Config.DailyRewards
		local done -- jours déjà réclamés dans le cycle affiché
		if available then done = day - 1 else done = ((streak - 1) % nDays) + 1 end
		return day, available, done, (today + 1) * 86400 - now
	end
	local function refreshDaily()
		local day, available, done, untilNext = dailyInfo()
		local inc = income()
		for i, r in ipairs(Config.DailyRewards) do
			local dc = dayCards[i]
			dc.money.Text = "$" .. Config.Format(Config.RewardMoney(r, inc))
			if i <= done then
				dc.state.Text = "CLAIMED"
				dc.state.TextColor3 = Color3.fromRGB(120, 255, 140)
				dc.liner.Color = Color3.fromRGB(70, 160, 90)
				dc.frame.BackgroundTransparency = 0.35
			elseif available and i == day then
				dc.state.Text = "TODAY"
				dc.state.TextColor3 = GOLDC
				dc.liner.Color = GOLDC
				dc.frame.BackgroundTransparency = 0
			else
				dc.state.Text = ""
				dc.liner.Color = Color3.fromRGB(90, 90, 120)
				dc.frame.BackgroundTransparency = 0
			end
		end
		if available then
			dClaim.Text = inTutorial() and "FINISH TUTORIAL" or "CLAIM DAY " .. day
			dClaim.BackgroundColor3 = inTutorial() and Color3.fromRGB(80, 80, 100) or GREEN
			dClaim.Active = not inTutorial()
		else
			dClaim.Text = "NEXT IN " .. hms(untilNext)
			dClaim.BackgroundColor3 = Color3.fromRGB(80, 80, 100)
			dClaim.Active = false
		end
		dailyBadge.Visible = available and not inTutorial()
	end
	dailyBtn.Activated:Connect(function() dailyWin.Visible = not dailyWin.Visible end)

	-- « Play-Time Gifts » : 6 cadeaux par session --------------------------------------------------
	local BOX = {
		"..Y....Y..",
		"...Y..Y...",
		"RRRRYYRRRR",
		"RRRRYYRRRR",
		".PPPYYPPP.",
		".PPPYYPPP.",
		".PPPYYPPP.",
		".PPPYYPPP.",
		".PPPYYPPP.",
	}
	local giftBtn, giftBadge = hudButton("GiftsButton", 240, Color3.fromRGB(255, 120, 200), BOX, {
		R = Color3.fromRGB(255, 90, 170), P = Color3.fromRGB(200, 60, 140), Y = GOLDC,
	})
	local giftTimer = newLabel(giftBtn, UDim2.new(1, 10, 0, 14), UDim2.new(0, -5, 1, 2), "", 13)
	giftTimer.Font = Enum.Font.Arcade
	giftTimer.TextXAlignment = Enum.TextXAlignment.Center
	giftTimer.TextStrokeTransparency = 0
	giftTimer.TextStrokeColor3 = DARK
	local giftWin = newWindow("GiftsWindow", 520, 360, Color3.fromRGB(255, 120, 200), "Play-Time Gifts")
	local gSub = newLabel(giftWin, UDim2.new(1, -36, 0, 20), UDim2.fromOffset(18, 52), "Stay in the game to unlock more gifts!", 14)
	gSub.Font = Enum.Font.Arcade
	gSub.TextColor3 = Color3.fromRGB(190, 190, 215)
	local giftCards = {}
	for i, r in ipairs(Config.PlayRewards) do
		local col, row = (i - 1) % 3, (i - 1) // 3
		local c, liner = card(giftWin, UDim2.fromOffset(152, 128), UDim2.fromOffset(18 + col * 164, 84 + row * 136))
		if r.LuckBoost then c.BackgroundColor3 = Color3.fromRGB(52, 40, 12) end
		arcadeText(c, UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 8), r.At >= 3600 and "1 HOUR" or (r.At // 60) .. " MIN", 17, r.LuckBoost and GOLDC or Color3.new(1, 1, 1))
		local money = arcadeText(c, UDim2.new(1, -10, 0, 22), UDim2.fromOffset(5, 36), "", 18, GOLDC)
		money.TextScaled = true
		if r.MoneyBoost or r.LuckBoost then c.BackgroundColor3 = Color3.fromRGB(52, 40, 12) end
		local boostLine = r.MoneyBoost and (math.floor(r.MoneyBoost / 60) .. " MIN") or r.LuckBoost and (math.floor(r.LuckBoost / 60) .. " MIN") or ""
		arcadeText(c, UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 60), boostLine, 14, Color3.fromRGB(120, 255, 140))
		local b = newButton("", UDim2.new(1, -20, 0, 32), Color3.fromRGB(80, 80, 100))
		b.Position = UDim2.new(0, 10, 1, -42)
		b.Font = Enum.Font.Arcade
		b.TextSize = 16
		b.Parent = c
		arcadeBox(b, Color3.fromRGB(200, 200, 220), 2)
		b.Activated:Connect(function()
			if b.Active then claimPlayRemote:FireServer(i) end
		end)
		giftCards[i] = {liner = liner, money = money, button = b, frame = c}
	end
	local readyNotified = {}
	local function refreshGifts()
		local played = workspace:GetServerTimeNow() - (player:GetAttribute("JoinedAt") or workspace:GetServerTimeNow())
		local claimed = player:GetAttribute("PlayClaimed") or 0
		local inc = income()
		local anyReady, nextLeft = false, nil
		for i, r in ipairs(Config.PlayRewards) do
			local gc = giftCards[i]
			if r.Money then
				gc.money.Text = "$" .. Config.Format(Config.RewardMoney(r, inc))
			elseif r.MoneyBoost then
				gc.money.Text = "MONEY x" .. Config.MoneyBoostMult
			else
				gc.money.Text = "LUCK x" .. Config.LuckBoostMult
			end
			local b = gc.button
			if i <= claimed then
				b.Text = "CLAIMED"
				b.BackgroundColor3 = Color3.fromRGB(40, 90, 50)
				b.Active = false
				gc.liner.Color = Color3.fromRGB(70, 160, 90)
				gc.frame.BackgroundTransparency = 0.35
			elseif played >= r.At then
				anyReady = true
				local canClaim = i == claimed + 1 and not inTutorial()
				b.Text = inTutorial() and "TUTORIAL" or (canClaim and "CLAIM!" or "READY")
				b.BackgroundColor3 = canClaim and GREEN or Color3.fromRGB(80, 80, 100)
				b.Active = canClaim
				gc.liner.Color = GOLDC
				gc.frame.BackgroundTransparency = 0
				if not readyNotified[i] and not inTutorial() then
					readyNotified[i] = true
					toast("A play-time gift is ready!", true)
				end
			else
				b.Text = hms(r.At - played)
				b.BackgroundColor3 = Color3.fromRGB(80, 80, 100)
				b.Active = false
				gc.liner.Color = Color3.fromRGB(90, 90, 120)
				gc.frame.BackgroundTransparency = 0
				if not nextLeft then nextLeft = r.At - played end
			end
		end
		giftBadge.Visible = anyReady and not inTutorial()
		if anyReady and not inTutorial() then
			giftTimer.Text = "READY!"
			giftTimer.TextColor3 = Color3.fromRGB(120, 255, 140)
		elseif nextLeft then
			giftTimer.Text = hms(nextLeft)
			giftTimer.TextColor3 = Color3.fromRGB(230, 230, 245)
		else
			giftTimer.Text = ""
		end
	end
	giftBtn.Activated:Connect(function() giftWin.Visible = not giftWin.Visible end)
	-- une seule des deux fenêtres à la fois
	dailyWin:GetPropertyChangedSignal("Visible"):Connect(function() if dailyWin.Visible then giftWin.Visible = false end end)
	giftWin:GetPropertyChangedSignal("Visible"):Connect(function() if giftWin.Visible then dailyWin.Visible = false end end)

	-- chance x2 personnelle (jour 7 / 1 h de jeu) : petit panneau sous l'événement horaire
	local boost = Instance.new("Frame")
	boost.Name = "LuckBoost"
	boost.AnchorPoint = Vector2.new(1, 0)
	boost.Position = UDim2.new(1, -16, 0, 96)
	boost.Size = UDim2.fromOffset(230, 30)
	boost.BackgroundColor3 = Color3.fromRGB(40, 30, 10)
	boost.BorderSizePixel = 0
	boost.Visible = false
	boost.Parent = gui
	arcadeBox(boost, GOLDC, 3)
	local boostText = arcadeText(boost, UDim2.new(1, -10, 1, 0), UDim2.fromOffset(5, 0), "", 15, GOLDC)

	local autoOpened = false
	task.spawn(function()
		task.wait(3)
		while true do
			refreshDaily()
			refreshGifts()
			local now = workspace:GetServerTimeNow()
			local luckLeft = (player:GetAttribute("LuckBoostUntil") or 0) - now
			local moneyLeft = (player:GetAttribute("MoneyBoostUntil") or 0) - now
			local lines = {}
			if moneyLeft > 0 then table.insert(lines, "MONEY x" .. Config.MoneyBoostMult .. " " .. hms(moneyLeft)) end
			if luckLeft > 0 then table.insert(lines, "LUCK x" .. Config.LuckBoostMult .. " " .. hms(luckLeft)) end
			boost.Visible = #lines > 0
			boost.Size = UDim2.fromOffset(230, 8 + 22 * math.max(#lines, 1))
			boostText.Text = "YOUR " .. table.concat(lines, "\nYOUR ")
			-- à l'arrivée : la fenêtre quotidienne s'ouvre seule si la récompense du jour attend (après le tutoriel)
			if not autoOpened and dailyBadge.Visible then
				autoOpened = true
				dailyWin.Visible = true
			end
			task.wait(1)
		end
	end)
	for _, a in ipairs({"DailyLast", "DailyStreak", "PlayClaimed", "TutorialStep"}) do
		player:GetAttributeChangedSignal(a):Connect(function()
			refreshDaily()
			refreshGifts()
		end)
	end
	player:GetAttributeChangedSignal("DailyLast"):Connect(function()
		GameSounds.UI("Coin", 0.6)
	end)
	player:GetAttributeChangedSignal("PlayClaimed"):Connect(function()
		GameSounds.UI("Coin", 0.6)
	end)
end

-- Une seule fenêtre ouverte à la fois : en ouvrir une ferme les autres -------------------------------------------
do
	local WINDOWS = {"ShopWindow", "CollectionWindow", "InventoryWindow", "PassWindow", "UnlockWindow",
		"SettingsWindow", "SellWindow", "StatsWindow", "DailyWindow", "GiftsWindow"}
	task.delay(1, function()
		local list = {}
		for _, n in ipairs(WINDOWS) do
			local w = gui:FindFirstChild(n, true)
			if w and w:IsA("GuiObject") then table.insert(list, w) end
		end
		for _, w in ipairs(list) do
			w:GetPropertyChangedSignal("Visible"):Connect(function()
				if not w.Visible then return end
				for _, other in ipairs(list) do
					if other ~= w and other.Visible then other.Visible = false end
				end
			end)
		end
	end)
end

-- Adaptation téléphone / petits écrans ----------------------------------------------------------------------
-- Toute l'interface est réduite selon la taille de l'écran (UIScale : les éléments restent collés à leurs bords).
-- Sur téléphone, les panneaux du bas sont déplacés pour libérer le joystick (bas gauche) et le saut (bas droite).
do
	local function isMobile()
		if player:GetAttribute("ForceMobileUI") == true then return true end
		-- écran tactile sans souris (certains téléphones Android déclarent un clavier), ou dernier contrôle = toucher
		if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then return true end
		return UserInputService:GetLastInputType() == Enum.UserInputType.Touch
	end
	local scales = {}
	for _, sg in ipairs({gui, gaugeGui}) do
		local u = Instance.new("UIScale")
		u.Name = "ScreenScale"
		u.Parent = sg
		table.insert(scales, u)
	end
	-- positions d'origine (bureau) et positions téléphone (en unités avant réduction)
	local moves = {}
	local function move(obj, mobilePos)
		if obj then table.insert(moves, {obj = obj, desktop = obj.Position, mobile = mobilePos}) end
	end
	local function setup()
		move(powerFrame, UDim2.new(0, 16, 0, 30 + 66))          -- en haut à gauche, sous la barre de Roblox
		move(strengthFrame, UDim2.new(0, 16, 0, 30 + 66 + 8 + 60))
		move(moneyFrame, UDim2.new(1, -16, 0, 30 + 66))        -- en haut à droite
		move(gui:FindFirstChild("SprintButton"), UDim2.new(1, -178, 1, -46)) -- à gauche du bouton de saut
		move(gui:FindFirstChild("LuckEvent"), UDim2.new(1, -16, 0, 104)) -- sous l'argent (en haut à droite)
		move(gui:FindFirstChild("LuckBoost"), UDim2.new(1, -16, 0, 170))
		-- (barre des zones et bannière du tutoriel : placées par placeZoneBar, qui tient compte du mode téléphone)
		-- colonne de boutons de gauche : juste sous les panneaux force / puissance
		for _, n in ipairs({"SettingsButton", "InventoryButton", "StatsButton", "DailyButton", "GiftsButton", "CollectionButton", "ShopsButton", "PassesButton"}) do
			local b = gui:FindFirstChild(n)
			if b then move(b, b.Position + UDim2.fromOffset(0, 6)) end
		end
	end
	local function apply()
		local vp = workspace.CurrentCamera.ViewportSize
		local mobile = isMobile()
		local fit = math.min(vp.X / 1100, vp.Y / 620)
		local s = mobile and math.clamp(fit, 0.5, 1) or math.clamp(fit, 0.7, 1)
		local dbg = player:GetAttribute("DebugUIScale") -- test dans Studio
		if typeof(dbg) == "number" then s = dbg end
		for _, u in ipairs(scales) do u.Scale = s end
		player:SetAttribute("MobileUI", mobile)
		for _, m in ipairs(moves) do
			if m.obj.Parent then m.obj[m.prop or "Position"] = mobile and m.mobile or m.desktop end
		end
		placeZoneBar()
	end
	task.delay(1, function()
		setup()
		apply()
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(apply)
		player:GetAttributeChangedSignal("ForceMobileUI"):Connect(apply)
		player:GetAttributeChangedSignal("DebugUIScale"):Connect(apply)
		UserInputService.LastInputTypeChanged:Connect(apply)
	end)
end

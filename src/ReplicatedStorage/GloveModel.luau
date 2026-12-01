-- Gants et équipements de combat, construits en blocs pour rester dans le style du personnage Roblox.
-- Repère de la main : le poignet est en haut (y = 0), la main pend selon -Y, l'avant (jointures) est -Z.
-- side : 1 = main droite, -1 = main gauche (le pouce est du côté du corps).
local Config = require(script.Parent:WaitForChild("GameConfig"))

local GloveModel = {}

local function definition(kind, side, tier, skin)
	local data = Config.Gloves[tier] or Config.Gloves[1]
	local main, deep, accent, cuffColor = data.Main, data.Deep, data.Accent, data.Cuff
	local inward = -side
	local list = {}
	local V = Vector3.new
	local function add(size, pos, color, material, reflect)
		list[#list + 1] = {size = size, cf = CFrame.new(pos), color = color, material = material, reflect = reflect}
	end
	local shiny = data.Reflect or 0.05
	local accentMat = data.Neon and Enum.Material.Neon or nil
	local mainMat = data.Material

	if kind == "boxing" then
		local w = 1.95
		add(V(1.3, 0.75, 1.3), V(0, -0.12, 0), cuffColor, mainMat)
		add(V(1.5, 0.16, 1.5), V(0, -0.58, 0), accent, accentMat)
		add(V(w, 1.9, 1.75), V(0, -1.62, 0.05), main, mainMat, shiny)
		add(V(w - 0.2, 1.0, 0.45), V(0, -2.0, -0.98), main:Lerp(Color3.new(1, 1, 1), 0.2), mainMat, shiny)
		add(V(w - 0.35, 0.3, 1.55), V(0, -0.78, 0.05), deep)
		add(V(0.62, 1.2, 0.82), V(inward * (w / 2 + 0.05), -1.3, -0.45), deep, mainMat)
		add(V(0.64, 0.5, 0.84), V(inward * (w / 2 + 0.05), -2.0, -0.45), deep, mainMat)
		add(V(0.12, 0.7, 0.7), V(side * (w / 2 + 0.04), -1.55, 0), accent, accentMat)
		if data.Neon or data.Material then
			add(V(w + 0.04, 0.12, 1.8), V(0, -1.15, 0.05), accent, accentMat or Enum.Material.Neon)
			add(V(w + 0.04, 0.12, 1.8), V(0, -2.2, 0.05), accent, accentMat or Enum.Material.Neon)
		end
	elseif kind == "wraps" then
		-- bandes de mains : poignet blanc, main nue, trois bandes enroulées séparées par des interstices (aucune face au même niveau)
		add(V(1.28, 0.55, 1.28), V(0, -0.1, 0), cuffColor)
		add(V(1.36, 0.14, 1.36), V(0, -0.38, 0), accent)
		add(V(1.3, 1.5, 1.26), V(0, -1.15, 0), skin)
		for i, y in ipairs({-0.75, -1.1, -1.45}) do
			add(V(1.42, 0.24, 1.38), V(0, y, 0), i == 2 and accent or main)
		end
		add(V(1.42, 0.12, 1.38), V(0, -1.78, 0), accent)
		add(V(0.45, 0.85, 0.5), V(inward * 0.9, -1.0, -0.4), skin)
		add(V(1.2, 0.4, 0.14), V(0, -1.55, -0.7), accent)
	elseif kind == "mma" then
		-- gants MMA ajustés sur la vraie main (1 x 0.3 x 1) : poignet, coque rembourrée, doigts courts qui dépassent
		add(V(1.14, 0.5, 1.14), V(0, 0.32, 0), cuffColor)
		add(V(0.46, 0.26, 0.08), V(0, 0.32, -0.6), accent)
		add(V(1.18, 0.62, 1.14), V(0, -0.2, 0.02), main)
		add(V(1.2, 0.42, 0.32), V(0, -0.32, -0.6), main:Lerp(Color3.new(1, 1, 1), 0.12))
		add(V(1.22, 0.1, 0.34), V(0, -0.08, -0.6), accent)
		for _, x in ipairs({-0.39, -0.13, 0.13, 0.39}) do
			add(V(0.2, 0.2, 0.22), V(x, -0.6, -0.4), skin)
		end
		add(V(0.3, 0.5, 0.32), V(inward * 0.64, -0.3, -0.32), main)
		add(V(0.08, 0.4, 0.8), V(side * 0.6, -0.2, 0.05), accent)
	elseif kind == "knuckles" then
		-- poing américain : un poing à peine plus gros que la main, la barre métallique sur les jointures
		add(V(1.12, 0.42, 1.12), V(0, 0.3, 0), cuffColor)
		add(V(1.06, 0.66, 1.04), V(0, -0.22, 0.02), skin)
		add(V(1.24, 0.4, 0.26), V(0, -0.3, -0.6), main, Enum.Material.Metal, 0.35)
		for _, x in ipairs({-0.42, -0.14, 0.14, 0.42}) do
			add(V(0.22, 0.24, 0.08), V(x, -0.3, -0.76), deep)
		end
		add(V(1.0, 0.18, 0.22), V(0, -0.56, -0.38), main, Enum.Material.Metal, 0.35)
		add(V(0.9, 0.2, 0.24), V(0, -0.5, 0.46), main, Enum.Material.Metal, 0.35)
		add(V(0.34, 0.14, 0.06), V(0, -0.14, -0.75), accent, Enum.Material.Neon)
		add(V(0.28, 0.46, 0.3), V(inward * 0.6, -0.26, -0.3), skin)
	elseif kind == "straps" then
		add(V(1.3, 1.4, 1.25), V(0, -1.1, 0), skin)
		add(V(1.32, 0.8, 1.32), V(0, -0.2, 0), main)
		for _, y in ipairs({-0.72, -1.3}) do
			add(V(1.38, 0.24, 1.33), V(0, y, 0), main)
			add(V(0.34, 0.28, 0.12), V(0, y, -0.7), accent, Enum.Material.Metal, 0.4)
		end
		add(V(0.2, 1.0, 1.3), V(0.3, -1.0, 0), deep)
		add(V(0.45, 0.85, 0.5), V(inward * 0.88, -1.0, -0.4), skin)
	end
	return list
end

local function makePart(d)
	local p = Instance.new("Part")
	p.Size = d.size
	p.Color = d.color
	p.Material = d.material or Enum.Material.SmoothPlastic
	p.Reflectance = d.reflect or 0
	if d.shape then
		p.Shape = d.shape
	end
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

-- Effets des paliers les plus chers : lumière, étincelles, traînée de coup, aura
local function addEffects(anchor, fx)
	if not fx then return end
	if fx.Light then
		local light = Instance.new("PointLight")
		light.Color = fx.Light
		light.Brightness = fx.Aura and 2.2 or 1.4
		light.Range = fx.Aura and 14 or 10
		light.Parent = anchor
	end
	if fx.Sparkles then
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Color = ColorSequence.new(fx.Sparkles)
		pe.LightEmission = 1
		pe.Rate = fx.Rate or 8
		pe.Lifetime = NumberRange.new(0.5, 1.1)
		pe.Speed = NumberRange.new(0.5, 3)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0)})
		pe.Acceleration = Vector3.new(0, 1.5, 0)
		pe.Parent = anchor
	end
	if fx.Aura then
		local stars = Instance.new("ParticleEmitter")
		stars.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		stars.Color = ColorSequence.new(Color3.new(1, 1, 1), fx.Sparkles or Color3.new(1, 1, 1))
		stars.LightEmission = 1
		stars.Rate = 10
		stars.Lifetime = NumberRange.new(1.0, 1.8)
		stars.Speed = NumberRange.new(1, 2.5)
		stars.SpreadAngle = Vector2.new(60, 60)
		stars.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0)})
		stars.Acceleration = Vector3.new(0, 3, 0)
		stars.Rotation = NumberRange.new(0, 360)
		stars.RotSpeed = NumberRange.new(-60, 60)
		stars.Parent = anchor
	end
	if fx.Trail then
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0.95, 0, 0)
		a0.Parent = anchor
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(-0.95, 0, 0)
		a1.Parent = anchor
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Lifetime = 0.45
		trail.LightEmission = 1
		trail.Color = ColorSequence.new(fx.Trail)
		trail.Transparency = NumberSequence.new(0.1, 1)
		trail.Parent = anchor
	end
end

-- Équipement porté : soudé à la main du personnage
function GloveModel.Attach(hand, side, tier)
	if not hand or tier == 0 then return nil end -- palier 0 : mains nues
	local data = Config.Gloves[tier or 1] or Config.Gloves[1]
	local model = Instance.new("Model")
	model.Name = side == 1 and "GantDroit" or "GantGauche"
	-- gants de boxe portés : plus compacts que le modèle d'exposition (sinon ils paraissent énormes),
	-- remontés pour bien envelopper le poing
	local worn = data.Kind == "boxing" and 0.68 or 1
	local lift = data.Kind == "boxing" and 0.3 or 0
	for _, d in ipairs(definition(data.Kind, side, tier or 1, hand.Color)) do
		if worn ~= 1 then
			d.size = d.size * worn
			d.cf = CFrame.new(d.cf.Position * worn + Vector3.new(0, lift, 0)) * d.cf.Rotation
		end
		local p = makePart(d)
		p.Massless = true
		p.CFrame = hand.CFrame * d.cf
		local weld = Instance.new("Weld")
		weld.Part0 = hand
		weld.Part1 = p
		weld.C0 = d.cf
		weld.Parent = p
		p.Parent = model
	end
	if data.Fx then
		local anchor = makePart({size = Vector3.new(0.2, 0.2, 0.2), color = Color3.new(1, 1, 1)})
		anchor.Name = "EffetsGant"
		anchor.Transparency = 1
		anchor.Massless = true
		local c0 = CFrame.new(0, -1.7 * worn + lift, -0.2)
		anchor.CFrame = hand.CFrame * c0
		local weld = Instance.new("Weld")
		weld.Part0 = hand
		weld.Part1 = anchor
		weld.C0 = c0
		weld.Parent = anchor
		anchor.Parent = model
		addEffects(anchor, data.Fx)
	end
	model.Parent = hand.Parent
	return model
end

-- Modèle d'exposition (boutique, vitrines) : debout, poing en haut, face vers +Z, pivot au centre
function GloveModel.Build(parent, side, tier)
	local data = Config.Gloves[tier or 1] or Config.Gloves[1]
	local model = Instance.new("Model")
	model.Name = "GantExposition"
	local pivot = Instance.new("Part")
	pivot.Name = "Pivot"
	pivot.Size = Vector3.new(0.2, 0.2, 0.2)
	pivot.Transparency = 1
	pivot.Anchored = true
	pivot.CanCollide = false
	pivot.CanQuery = false
	pivot.CanTouch = false
	pivot.CFrame = CFrame.new()
	pivot.Parent = model
	local flip = CFrame.Angles(math.pi, 0, 0) * CFrame.new(0, 1.25, 0)
	for _, d in ipairs(definition(data.Kind, side or 1, tier or 1, Color3.fromRGB(234, 184, 146))) do
		local p = makePart(d)
		p.Anchored = true
		p.CFrame = flip * d.cf
		p.Parent = model
	end
	if data.Fx then
		local anchor = makePart({size = Vector3.new(0.2, 0.2, 0.2), color = Color3.new(1, 1, 1)})
		anchor.Name = "EffetsGant"
		anchor.Transparency = 1
		anchor.Anchored = true
		anchor.CFrame = flip * CFrame.new(0, -1.7, -0.2)
		anchor.Parent = model
		addEffects(anchor, data.Fx)
	end
	model.PrimaryPart = pivot
	model.Parent = parent
	return model
end

-- Haltères : barre en acier, deux disques de la couleur du palier, liseré et colliers ------------------------------
local function dumbbellDefinition(tier)
	tier = Config.Dumbbells[tier] and tier or 1
	local data = Config.Dumbbells[tier]
	local list = {}
	local V = Vector3.new
	local CYL, BLK, BALL = Enum.PartType.Cylinder, Enum.PartType.Block, Enum.PartType.Ball
	local MET, NEON = Enum.Material.Metal, Enum.Material.Neon
	local steel = Color3.fromRGB(150, 150, 160)
	local dark = Color3.fromRGB(40, 40, 46)
	local accentMat = data.Neon and NEON or MET
	local function add(shape, size, cf, color, material, reflect)
		if typeof(cf) == "Vector3" then
			cf = CFrame.new(cf)
		end
		list[#list + 1] = {shape = shape, size = size, cf = cf, color = color, material = material, reflect = reflect}
	end

	-- haltères en voxels : chaque palier a sa propre forme (et ses couleurs)
	local SM = Enum.Material.SmoothPlastic
	local GLASS = Enum.Material.Glass
	local steelC = Color3.fromRGB(170, 172, 182)
	local white = Color3.new(1, 1, 1)
	local main, accent = data.Main, data.Accent
	local function at(x, y, z) return CFrame.new(x, y or 0, z or 0) end
	-- disque pixel (axe X) : carré + deux barres en croix
	local function disc(x, d, t, color, mat)
		add(BLK, V(t, d * 0.72, d * 0.72), at(x), color, mat)
		add(BLK, V(t, d, d * 0.42), at(x), color, mat)
		add(BLK, V(t, d * 0.42, d), at(x), color, mat)
	end
	-- hexagone (axe X) : trois barres à 60°
	local function hexa(x, d, t, color, mat)
		for k = 0, 2 do
			add(BLK, V(t, d * 0.5, d * 0.87), at(x) * CFrame.Angles(math.rad(60 * k), 0, 0), color, mat)
		end
	end
	-- anneau ajouré (axe X) : huit segments
	local function ring(x, d, t, w, color, mat)
		for k = 0, 7 do
			local ang = k * math.pi / 4
			add(BLK, V(t, w, d * 0.42), at(x) * CFrame.Angles(ang, 0, 0) * CFrame.new(0, d / 2 - w / 2, 0), color, mat)
		end
	end
	-- boule voxel : cube + trois barres
	local function ball(cf, d, color, mat)
		add(BLK, V(d * 0.72, d * 0.72, d * 0.72), cf, color, mat)
		add(BLK, V(d, d * 0.42, d * 0.42), cf, color, mat)
		add(BLK, V(d * 0.42, d, d * 0.42), cf, color, mat)
		add(BLK, V(d * 0.42, d * 0.42, d), cf, color, mat)
	end
	local function bar(len, thick, color)
		add(BLK, V(len, thick, thick), at(0), color or steelC, SM)
	end
	local function grip(len)
		add(BLK, V(len, 0.3, 0.3), at(0), dark, SM)
		for x = -len / 2 + 0.15, len / 2 - 0.1, 0.3 do
			add(BLK, V(0.06, 0.32, 0.32), at(x), steelC, SM)
		end
	end

	for _, side in ipairs({-1, 1}) do
		local S = side
		if tier == 1 then
			-- classique : un gros disque rond de chaque côté
			disc(S * 0.8, 1.3, 0.45, main, SM)
			add(BLK, V(0.14, 0.42, 0.42), at(S * 0.5), steelC, SM)
			add(BLK, V(0.14, 0.42, 0.42), at(S * 1.1), steelC, SM)
		elseif tier == 2 then
			-- têtes hexagonales en caoutchouc, marquage blanc
			hexa(S * 0.85, 1.35, 0.6, main, SM)
			add(BLK, V(0.04, 0.3, 0.3), at(S * 1.17), white, SM)
		elseif tier == 3 then
			-- têtes carrées « pro » avec biseaux et bande
			add(BLK, V(0.7, 1.0, 1.0), at(S * 0.85), main, SM)
			add(BLK, V(0.56, 1.16, 0.86), at(S * 0.85), main, SM)
			add(BLK, V(0.56, 0.86, 1.16), at(S * 0.85), main, SM)
			add(BLK, V(0.12, 1.18, 1.18), at(S * 0.85), accent, SM)
			add(BLK, V(0.1, 0.36, 0.36), at(S * 1.22), steelC, SM)
		elseif tier == 4 then
			-- barre olympique : longs manchons, disques fins rouges et noirs, serre-disques
			add(BLK, V(1.3, 0.3, 0.3), at(S * 1.35), steelC, SM)
			add(BLK, V(0.12, 0.5, 0.5), at(S * 0.66), steelC, SM)
			local x = 0.8
			for k, d in ipairs({1.7, 1.45, 1.2, 0.95}) do
				disc(S * x, d, 0.16, k % 2 == 1 and main or accent, SM)
				x += 0.19
			end
			add(BLK, V(0.16, 0.5, 0.5), at(S * (x + 0.04)), accent, SM)
			add(BLK, V(0.1, 0.62, 0.12), at(S * (x + 0.04)), dark, SM)
		elseif tier == 5 then
			-- disques ajourés avec anneau néon au centre, écrou étoile
			for k, x in ipairs({0.72, 1.02}) do
				ring(S * x, 1.55 - (k - 1) * 0.2, 0.22, 0.32, main, SM)
				disc(S * x, 0.55, 0.24, steelC, SM)
			end
			ring(S * 0.87, 1.0, 0.08, 0.14, accent, Enum.Material.Neon)
			add(BLK, V(0.2, 0.4, 0.4), at(S * 1.25), steelC, SM)
			for k = 0, 3 do
				add(BLK, V(0.16, 0.12, 0.42), at(S * 1.27) * CFrame.Angles(k * math.pi / 4, 0, 0), dark, SM)
			end
		elseif tier == 6 then
			-- têtes rondes dorées ornées, cerclées de néon, avec des pointes
			ball(at(S * 0.95), 1.35, main, SM)
			disc(S * 0.95, 1.42, 0.14, accent, Enum.Material.Neon)
			for k = 0, 3 do
				local ang = k * math.pi / 2
				add(BLK, V(0.22, 0.22, 0.22), at(S * 0.95, math.cos(ang) * 0.82, math.sin(ang) * 0.82), accent, SM)
			end
			add(BLK, V(0.3, 0.3, 0.3), at(S * 1.72), accent, Enum.Material.Neon)
			add(BLK, V(0.12, 0.5, 0.5), at(S * 0.25), main, SM)
		elseif tier == 7 then
			-- têtes de cristal taillé : losange étagé, cœur lumineux, éclats
			local x0 = S * 0.95
			for k, w in ipairs({0.45, 0.85, 1.25, 0.85, 0.45}) do
				add(BLK, V(0.22, w, w), at(x0 + S * (k - 3) * 0.2) * CFrame.Angles(math.rad(45), 0, 0), main, GLASS)
			end
			add(BLK, V(0.3, 0.4, 0.4), at(x0), white, Enum.Material.Neon)
			for k = 0, 2 do
				add(BLK, V(0.14, 0.55, 0.14), at(x0, 0.75, 0) * CFrame.Angles(0, 0, math.rad(-25 + 25 * k)), accent, GLASS)
			end
		else
			-- cosmique : deux planètes à anneau incliné, et des étoiles
			local cf = at(S * 1.0)
			ball(cf, 1.25, main, SM)
			add(BLK, V(0.5, 0.5, 0.5), cf * CFrame.new(0, 0.2, -0.45), main:Lerp(white, 0.25), SM)
			for k = 0, 9 do
				local ang = k / 10 * 2 * math.pi
				add(BLK, V(0.22, 0.22, 0.22), cf * CFrame.Angles(0, 0, math.rad(25 * S)) * CFrame.new(math.cos(ang) * 0.3, 0, math.sin(ang) * 1.0) * CFrame.new(0, math.cos(ang) * 0, 0) * CFrame.new(0, 0, 0), accent, Enum.Material.Neon)
			end
			for k = 0, 2 do
				local ang = k * 2.1
				add(BLK, V(0.16, 0.16, 0.16), at(S * 1.0, math.cos(ang) * 1.2, math.sin(ang) * 1.2), white, Enum.Material.Neon)
			end
		end
	end
	-- barres / poignées selon le palier
	if tier == 4 then
		bar(2.0, 0.2) grip(0.9)
	elseif tier == 8 then
		bar(1.6, 0.16, accent) grip(0.7)
	elseif tier == 6 then
		bar(1.6, 0.22, main) grip(0.8)
	else
		bar(1.6, 0.22) grip(0.8)
	end
	return list, data
end

-- Haltère tenu en main pendant l'entraînement (name : nom du modèle sur le personnage)
function GloveModel.AttachDumbbell(hand, name, tier)
	if not hand then return nil end
	local list, data = dumbbellDefinition(tier or 1)
	local model = Instance.new("Model")
	model.Name = name
	local scale = 0.8
	for _, d in ipairs(list) do
		d.size = d.size * scale
		local offset = CFrame.new(0, -0.35, 0) * CFrame.new(d.cf.Position * scale) * d.cf.Rotation
		local p = makePart(d)
		p.Massless = true
		p.CFrame = hand.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0 = hand
		weld.Part1 = p
		weld.C0 = offset
		weld.Parent = p
		p.Parent = model
	end
	if data.Fx then
		local anchor = makePart({size = Vector3.new(0.2, 0.2, 0.2), color = Color3.new(1, 1, 1)})
		anchor.Name = "EffetsHaltere"
		anchor.Transparency = 1
		anchor.Massless = true
		local c0 = CFrame.new(0, -0.35, 0)
		anchor.CFrame = hand.CFrame * c0
		local weld = Instance.new("Weld")
		weld.Part0 = hand
		weld.Part1 = anchor
		weld.C0 = c0
		weld.Parent = anchor
		anchor.Parent = model
		addEffects(anchor, data.Fx)
	end
	model.Parent = hand.Parent
	return model
end

-- Haltère d'exposition (boutique) : couché, pivot au centre
function GloveModel.BuildDumbbell(parent, tier)
	local list, data = dumbbellDefinition(tier or 1)
	local model = Instance.new("Model")
	model.Name = "HalterExposition"
	local pivot = Instance.new("Part")
	pivot.Name = "Pivot"
	pivot.Size = Vector3.new(0.2, 0.2, 0.2)
	pivot.Transparency = 1
	pivot.Anchored = true
	pivot.CanCollide = false
	pivot.CanQuery = false
	pivot.CanTouch = false
	pivot.CFrame = CFrame.new()
	pivot.Parent = model
	for _, d in ipairs(list) do
		local p = makePart(d)
		p.Anchored = true
		p.CFrame = d.cf
		p.Parent = model
	end
	model.PrimaryPart = pivot
	model.Parent = parent
	return model
end

return GloveModel

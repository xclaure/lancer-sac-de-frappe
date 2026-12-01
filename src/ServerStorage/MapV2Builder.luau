--[[
	MapV2Builder : nouvel habillage du couloir (2026-12-01, inspiré des jeux de lancer populaires).
	Le couloir et la piste ne changent pas (gameplay identique) : les hauts murs deviennent des FALAISES à la
	hauteur du lobby, dont le dessus est un PLATEAU décoré selon le thème de la zone (on voit loin, beaucoup de
	ciel). Panneaux de zone en bois au début de chaque zone.
	BuildZone(i, theme) : sauvegarde l'ancien habillage de la zone dans ServerStorage.DecorBackup.PreV2_<zone>,
	puis construit workspace.MapV2.Zone<i>.
]]
local M = {}

local C3 = Color3.fromRGB
local V = Vector3.new
local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon

M.LEFT_X = -85.4   -- face intérieure du mur gauche
M.RIGHT_X = -5.4   -- face intérieure du mur droit
M.FLOOR_TOP = 75.1 -- dessus de la piste
M.TOP = 91.9       -- dessus des plateaux (= sol du lobby)
M.OUT_LEFT = -250  -- bord extérieur des plateaux (où commencent les montagnes)
M.OUT_RIGHT = 160

local function part(parent, size, cf, color, mat, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = typeof(cf) == "Vector3" and CFrame.new(cf) or cf
	p.Color = color
	p.Material = mat or SMOOTH
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = size.Magnitude > 6
	if props then for k, v in pairs(props) do p[k] = v end end
	p.Parent = parent
	return p
end
M.part = part

local function folder(parent, name)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- panneau de texte (SurfaceGui) sur la face avant (-Z ou +Z selon l'orientation de la pièce)
local function label(p, face, lines, textColor, bg, font)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0.2
	sg.Parent = p
	-- fond (hors de la liste) puis conteneur des lignes de texte
	local holder = Instance.new("Frame")
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundColor3 = bg or C3(0, 0, 0)
	holder.BackgroundTransparency = bg and 0 or 1
	holder.BorderSizePixel = 0
	holder.Parent = sg
	local list = Instance.new("UIListLayout")
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = holder
	for _, l in ipairs(lines) do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.86, l.h or 0.45)
		t.Font = font or Enum.Font.Arcade
		t.TextScaled = true
		t.Text = l.text
		t.TextColor3 = l.color or textColor
		local s = Instance.new("UIStroke")
		s.Thickness = 3
		s.Color = C3(20, 12, 8)
		s.Parent = t
		t.Parent = holder
	end
	return sg
end
M.label = label

-- sauvegarde de l'ancien habillage : murs, décor des murs / au-dessus du lobby ; la piste et les objets posés
-- dessus (cônes, caisses, Landmarks) restent
function M.BackupZone(zoneFolder)
	local backups = game.ServerStorage:FindFirstChild("DecorBackup") or folder(game.ServerStorage, "DecorBackup")
	local name = "PreV2_" .. zoneFolder.Name
	if backups:FindFirstChild(name) then return backups[name] end
	local bk = folder(backups, name)
	if zoneFolder:FindFirstChild("WallSegments") then zoneFolder.WallSegments.Parent = bk end
	if zoneFolder:FindFirstChild("RetroFill") then zoneFolder.RetroFill.Parent = bk end
	local rd = zoneFolder:FindFirstChild("RetroDecor")
	if rd then
		local moved = folder(bk, "RetroDecorWalls")
		for _, c in ipairs(rd:GetChildren()) do
			if c.Name ~= "Landmarks" and c.Name ~= "Stands" and c.Name ~= "Sentier" and c.Name ~= "VolcanicGround" and c.Name ~= "VolcanoRocks" and c.Name ~= "ToriiModel" then
				local keep = false
				if c:IsA("BasePart") then
					local p = c.Position
					-- objet sur la piste (pas dans un mur, pas en hauteur) : on le garde
					keep = p.X > M.LEFT_X + 1 and p.X < M.RIGHT_X - 1 and p.Y < M.FLOOR_TOP + 8
				end
				if not keep then c.Parent = moved end
			end
		end
	end
	return bk
end

---------------------------------------------------------------------------------------------------------------
-- STRUCTURE COMMUNE : falaise (bloc plein + parement), rebord, dalle du plateau
---------------------------------------------------------------------------------------------------------------
-- side = -1 (gauche) / 1 (droite) ; renvoie x intérieur, x extérieur, signe vers l'extérieur
local function sideInfo(side)
	if side < 0 then return M.LEFT_X, M.OUT_LEFT, -1 end
	return M.RIGHT_X, M.OUT_RIGHT, 1
end
M.sideInfo = sideInfo

-- bloc plein sous le plateau (invisible à part sa face intérieure, recouverte par le parement)
function M.cliffBody(parent, side, z0, z1, color)
	local xin, xout = sideInfo(side)
	local w = math.abs(xout - xin)
	local cx = (xin + xout) / 2
	local h = M.TOP - (M.FLOOR_TOP - 1.3)
	part(parent, V(w, h, math.abs(z1 - z0)), V(cx, M.FLOOR_TOP - 1.3 + h / 2, (z0 + z1) / 2), color)
end

-- parement de briques sur la face intérieure (rangées de 2 studs, briques de 6 décalées d'une rangée à l'autre)
function M.brickFace(parent, side, z0, z1, colors, rng, brickLen, rowH, depth)
	local xin, _, s = sideInfo(side)
	brickLen, rowH, depth = brickLen or 6, rowH or 2, depth or 0.35
	local zmin, zmax = math.min(z0, z1), math.max(z0, z1)
	local row = 0
	local y = M.FLOOR_TOP
	while y + rowH <= M.TOP - 0.2 do
		local off = (row % 2) * brickLen / 2
		local z = zmin - off
		while z < zmax do
			local a, b = math.max(z, zmin), math.min(z + brickLen, zmax)
			if b - a > 0.3 then
				local c = colors[rng:NextInteger(1, #colors)]
				part(parent, V(depth, rowH - 0.25, b - a - 0.25), V(xin - s * depth / 2, y + rowH / 2, (a + b) / 2), c) -- dépasse de la falaise côté piste
			end
			z += brickLen
		end
		y += rowH
		row += 1
	end
end

-- rebord en haut de la falaise (déborde légèrement au-dessus de la piste)
function M.curb(parent, side, z0, z1, color, jointColor, seg)
	local xin, _, s = sideInfo(side)
	seg = seg or 8
	local zmin, zmax = math.min(z0, z1), math.max(z0, z1)
	local z = zmin
	local i = 0
	while z < zmax do
		local b = math.min(z + seg, zmax)
		part(parent, V(2.4, 0.9, b - z - 0.15), V(xin + s * 0.7, M.TOP + 0.35, (z + b) / 2), (i % 2 == 0) and color or jointColor)
		z = b
		i += 1
	end
end

-- dalle du plateau à carreaux (bande parallèle à la piste) : du décalage a au décalage b depuis le bord
function M.tiles(parent, side, z0, z1, a, b, tile, c1, c2, thick)
	local xin, _, s = sideInfo(side)
	thick = thick or 0.3
	local zmin, zmax = math.min(z0, z1), math.max(z0, z1)
	local cols = math.max(1, math.floor((b - a) / tile + 0.5))
	local cw = (b - a) / cols
	local iz = 0
	local z = zmin
	while z < zmax do
		local ze = math.min(z + tile, zmax)
		for ic = 0, cols - 1 do
			local d0 = a + ic * cw
			local x = xin + s * (d0 + cw / 2)
			part(parent, V(cw, thick, ze - z), V(x, M.TOP + thick / 2, (z + ze) / 2), ((ic + iz) % 2 == 0) and c1 or c2)
		end
		z = ze
		iz += 1
	end
end

-- bande unie du plateau
function M.strip(parent, side, z0, z1, a, b, color, thick, yOff)
	local xin, _, s = sideInfo(side)
	thick = thick or 0.3
	part(parent, V(b - a, thick, math.abs(z1 - z0)), V(xin + s * (a + b) / 2, M.TOP + (yOff or 0) + thick / 2, (z0 + z1) / 2), color)
end

-- panneau de zone en bois : deux poteaux + planche, lisible depuis la piste (face vers +Z = vers le joueur)
function M.zoneSign(parent, side, z, number, name, accent)
	local xin, _, s = sideInfo(side)
	local x = xin + s * 5
	local wood, dark = C3(150, 96, 52), C3(96, 58, 30)
	local m = Instance.new("Model")
	m.Name = "ZoneSign"
	-- poteaux DERRIÈRE la planche (sinon ils masquent le texte)
	for _, dx in ipairs({-4.2, 4.2}) do
		part(m, V(0.9, 7.5, 0.9), V(x + dx, M.TOP + 3.75, z - 0.75), dark)
	end
	local board = part(m, V(10.5, 4.2, 0.6), V(x, M.TOP + 6.2, z), wood)
	part(m, V(11.3, 0.5, 0.8), V(x, M.TOP + 8.45, z - 0.1), dark)
	part(m, V(11.3, 0.5, 0.8), V(x, M.TOP + 3.95, z - 0.1), dark)
	label(board, Enum.NormalId.Back, {
		{text = "ZONE " .. number, h = 0.3, color = accent},
		{text = string.upper(name), h = 0.5, color = C3(255, 248, 230)},
	}, C3(255, 255, 255), C3(70, 44, 24))
	m.Parent = parent
	return m
end

---------------------------------------------------------------------------------------------------------------
-- THÈME 1 : BACK ALLEY (ruelle de ville)
---------------------------------------------------------------------------------------------------------------
local function streetLamp(parent, side, z)
	local xin, _, s = sideInfo(side)
	local x = xin + s * 2.6
	local pole = C3(52, 58, 72)
	part(parent, V(0.7, 13, 0.7), V(x, M.TOP + 6.5, z), pole)
	part(parent, V(1.4, 0.6, 1.4), V(x, M.TOP + 0.3, z), pole)
	-- bras penché au-dessus de la piste
	part(parent, V(5.5, 0.45, 0.45), V(x - s * 2.6, M.TOP + 12.8, z), pole)
	local head = part(parent, V(1.8, 0.7, 1.4), V(x - s * 5.1, M.TOP + 12.35, z), C3(255, 236, 170), NEON)
	local l = Instance.new("SpotLight")
	l.Face = Enum.NormalId.Bottom
	l.Range = 26
	l.Brightness = 1.6
	l.Angle = 80
	l.Color = C3(255, 230, 170)
	l.Parent = head
end

local function trashBin(parent, x, z, color)
	part(parent, V(1.6, 2.2, 1.6), V(x, M.TOP + 1.1 + 0.3, z), color)
	part(parent, V(1.9, 0.3, 1.9), V(x, M.TOP + 2.35 + 0.3, z), color:Lerp(C3(0, 0, 0), 0.3))
end

local function hydrant(parent, x, z)
	local red = C3(220, 50, 45)
	part(parent, V(0.9, 1.6, 0.9), V(x, M.TOP + 1.1, z), red)
	part(parent, V(1.5, 0.4, 0.5), V(x, M.TOP + 1.3, z), red)
	part(parent, V(1.1, 0.35, 1.1), V(x, M.TOP + 2.05, z), C3(240, 200, 60))
end

local function billboard(parent, side, z, lines, frameColor)
	local xin, _, s = sideInfo(side)
	local x = xin + s * 9
	local metal = C3(60, 64, 78)
	for _, dz in ipairs({-4, 4}) do
		part(parent, V(0.6, 12, 0.6), V(x, M.TOP + 6, z + dz), metal)
	end
	-- panneau tourné vers la piste (face intérieure)
	local board = part(parent, V(0.6, 6, 13), V(x, M.TOP + 14, z), frameColor)
	part(parent, V(0.8, 6.6, 13.6), V(x + s * 0.15, M.TOP + 14, z), C3(30, 30, 40))
	label(board, side < 0 and Enum.NormalId.Right or Enum.NormalId.Left, lines, C3(255, 255, 255), frameColor)
end

-- immeuble coloré : façade tournée vers la piste, fenêtres, enseigne néon au rez-de-chaussée, toit
local function building(parent, side, zc, len, depth, height, color, rng, setback)
	local xin, _, s = sideInfo(side)
	local front = xin + s * setback          -- x de la façade
	local cx = front + s * depth / 2
	local body = part(parent, V(depth, height, len), V(cx, M.TOP + height / 2, zc), color)
	body.CastShadow = true
	-- corniche
	part(parent, V(depth + 0.8, 0.8, len + 0.8), V(cx, M.TOP + height + 0.4, zc), color:Lerp(C3(255, 255, 255), 0.25))
	-- fenêtres (façade côté piste)
	local floors = math.floor((height - 4) / 4.5)
	local cols = math.max(1, math.floor((len - 4) / 5))
	for f = 1, floors do
		for c = 1, cols do
			local zz = zc - len / 2 + 2 + (c - 0.5) * ((len - 4) / cols)
			local lit = rng:NextNumber() < 0.55
			local wc = lit and C3(255, 226, 140) or C3(90, 140, 200)
			part(parent, V(0.3, 2.4, 2.4), V(front - s * 0.1, M.TOP + 2 + f * 4.5, zz), wc, lit and NEON or SMOOTH)
			part(parent, V(0.4, 0.3, 2.9), V(front - s * 0.12, M.TOP + 0.65 + f * 4.5, zz), C3(235, 235, 240))
		end
	end
	-- rez-de-chaussée : vitrine + store + enseigne néon
	local neonColors = {C3(255, 70, 200), C3(70, 230, 255), C3(255, 210, 60), C3(120, 255, 120)}
	part(parent, V(0.3, 2.6, len * 0.6), V(front - s * 0.1, M.TOP + 1.6, zc), C3(120, 190, 230))
	local awn = part(parent, V(2.4, 0.4, len * 0.7), V(front - s * 1.1, M.TOP + 3.4, zc), neonColors[rng:NextInteger(1, 4)]:Lerp(C3(255, 255, 255), 0.2))
	awn.CFrame = awn.CFrame * CFrame.Angles(0, 0, math.rad(-12 * s))
	if rng:NextNumber() < 0.6 then
		part(parent, V(0.35, 1.2, math.min(len * 0.5, 9)), V(front - s * 0.25, M.TOP + 4.6, zc), neonColors[rng:NextInteger(1, 4)], NEON)
	end
	-- toit : climatiseurs / château d'eau
	for i = 1, rng:NextInteger(1, 3) do
		part(parent, V(2.4, 1.6, 2.4), V(cx + s * rng:NextNumber(-depth / 3, depth / 3), M.TOP + height + 1.6, zc + rng:NextNumber(-len / 3, len / 3)), C3(190, 195, 205))
	end
	if rng:NextNumber() < 0.3 then
		local wx, wz = cx, zc
		for _, d in ipairs({{-1.5, -1.5}, {1.5, -1.5}, {-1.5, 1.5}, {1.5, 1.5}}) do
			part(parent, V(0.4, 4, 0.4), V(wx + d[1], M.TOP + height + 2.8, wz + d[2]), C3(80, 60, 45))
		end
		part(parent, V(4.4, 4, 4.4), V(wx, M.TOP + height + 6.8, wz), C3(140, 96, 60))
		part(parent, V(5, 1.2, 5), V(wx, M.TOP + height + 9.4, wz), C3(90, 60, 40))
	end
end

function M.BuildBackAlley(parent, z0, z1, rng)
	local BRICKS = {C3(178, 72, 58), C3(160, 62, 52), C3(190, 88, 66), C3(150, 58, 50)}
	local BUILD = {C3(235, 120, 95), C3(80, 175, 190), C3(240, 200, 95), C3(150, 120, 210), C3(120, 200, 140), C3(235, 150, 190)}
	for _, side in ipairs({-1, 1}) do
		local f = folder(parent, side < 0 and "Left" or "Right")
		M.cliffBody(f, side, z0, z1, C3(70, 40, 36))
		M.brickFace(f, side, z0, z1, BRICKS, rng)
		task.wait()
		M.curb(f, side, z0, z1, C3(200, 200, 205), C3(175, 175, 182))
		-- trottoir (0..12), rue (12..34) avec marquage, trottoir (34..40)
		M.tiles(f, side, z0, z1, 0.4, 12, 6, C3(205, 205, 210), C3(188, 188, 196))
		M.strip(f, side, z0, z1, 12, 34, C3(58, 60, 72), 0.25)
		local xin, _, s = sideInfo(side)
		local zz = math.min(z0, z1) + 3
		while zz < math.max(z0, z1) - 3 do
			part(f, V(0.6, 0.05, 6), V(xin + s * 23, M.TOP + 0.27, zz + 3), C3(255, 214, 70))
			zz += 14
		end
		M.tiles(f, side, z0, z1, 34, 40, 6, C3(205, 205, 210), C3(188, 188, 196))
		local xin0, xout0 = sideInfo(side)
		M.strip(f, side, z0, z1, 40, math.abs(xout0 - xin0), C3(96, 150, 80), 0.25) -- herbe au fond
		task.wait()
		-- immeubles en retrait (au-delà de la rue)
		local z = math.min(z0, z1) + 2
		while z < math.max(z0, z1) - 12 do
			local len = rng:NextNumber(22, 40)
			if z + len > math.max(z0, z1) - 2 then len = math.max(z0, z1) - 2 - z end
			if len > 12 then
				building(f, side, z + len / 2, len, rng:NextNumber(18, 26), rng:NextInteger(3, 6) * 4.5 + 4, BUILD[rng:NextInteger(1, #BUILD)], rng, 41)
			end
			z += len + rng:NextNumber(3, 8)
			task.wait()
		end
		-- lampadaires, poubelles, bornes à incendie sur le trottoir
		local zl = math.min(z0, z1) + 18
		while zl < math.max(z0, z1) - 10 do
			streetLamp(f, side, zl)
			if rng:NextNumber() < 0.6 then trashBin(f, xin + s * rng:NextNumber(6, 10), zl + rng:NextNumber(4, 10), ({C3(70, 140, 80), C3(60, 90, 160), C3(90, 90, 100)})[rng:NextInteger(1, 3)]) end
			if rng:NextNumber() < 0.35 then hydrant(f, xin + s * 8, zl - rng:NextNumber(5, 10)) end
			zl += 36
		end
		-- panneaux d'affichage tournés vers la piste
		local posters = {
			{{text = "FIGHT NIGHT", h = 0.45, color = C3(255, 230, 80)}, {text = "TONIGHT", h = 0.3}},
			{{text = "PUNCH CLUB", h = 0.45, color = C3(120, 240, 255)}, {text = "OPEN 24/7", h = 0.3}},
			{{text = "NO RULES", h = 0.45, color = C3(255, 120, 200)}, {text = "JUST PUNCH", h = 0.3}},
		}
		local zb = math.min(z0, z1) + (side < 0 and 120 or 200)
		local k = side < 0 and 1 or 2
		while zb < math.max(z0, z1) - 40 do
			billboard(f, side, zb, posters[k], ({C3(40, 30, 70), C3(20, 60, 70), C3(70, 25, 50)})[k])
			k = k % #posters + 1
			zb += 170
		end
	end
end

-- construit une zone : sauvegarde l'ancien habillage, puis le nouveau dans workspace.MapV2.Zone<i>
function M.BuildZone(i, zoneFolder, z0, z1, number, name, accent)
	M.BackupZone(zoneFolder)
	local root = workspace:FindFirstChild("MapV2") or folder(workspace, "MapV2")
	local old = root:FindFirstChild("Zone" .. i)
	if old then old:Destroy() end
	local zf = Instance.new("Folder")
	zf.Name = "Zone" .. i
	local rng = Random.new(1000 + i)
	if i == 1 then
		M.BuildBackAlley(zf, z0, z1, rng)
	end
	for _, side in ipairs({-1, 1}) do
		M.zoneSign(zf, side, math.max(z0, z1) - 14, number, name, accent)
	end
	zf.Parent = root
	return zf
end

return M

--[[
	MapStyler : nouveau DESIGN des zones (2026-12-01, inspiré des jeux de lancer populaires), SANS toucher à la
	géométrie (les murs, la piste, les objets restent exactement où ils sont).
	  - Recolor(zoneFolder, palette) : remplace les couleurs par une palette plus vive ; la couleur d'origine
	    est gardée dans l'attribut "V1Color" (RestoreColors la remet).
	  - ZoneSigns(zone) : panneaux en bois « ZONE n / NOM » au pied des deux murs, à l'entrée de la zone.
	  - Daylight() : lumière de plein jour (réglages d'origine gardés dans l'attribut "V1" de Lighting).
]]
local HttpService = game:GetService("HttpService")
local M = {}
local C3 = Color3.fromRGB
local V = Vector3.new

M.LEFT_X, M.RIGHT_X = -85.4, -5.4

local function key(c)
	return string.format("%d,%d,%d", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end
M.key = key

-- palette = {["r,g,b"] = Color3, ...} (couleurs d'origine -> nouvelles)
function M.Recolor(root, palette)
	local n = 0
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("BasePart") then
			local orig = p:GetAttribute("V1Color") or p.Color
			local new = palette[key(orig)]
			if new then
				if not p:GetAttribute("V1Color") then p:SetAttribute("V1Color", p.Color) end
				p.Color = new
				n += 1
			end
		end
	end
	return n
end

function M.RestoreColors(root)
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("BasePart") and p:GetAttribute("V1Color") then
			p.Color = p:GetAttribute("V1Color")
			p:SetAttribute("V1Color", nil)
		end
	end
end

local function part(parent, size, pos, color)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = CFrame.new(pos)
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- panneau de zone en bois, posé sur la piste contre le mur (face vers +Z = vers le joueur qui arrive)
function M.ZoneSign(parent, x, floorY, z, number, name, accent)
	local wood, dark, board = C3(176, 112, 60), C3(104, 64, 34), C3(70, 44, 26)
	local m = Instance.new("Model")
	m.Name = "ZoneSign"
	for _, dx in ipairs({-4.6, 4.6}) do
		part(m, V(1, 9, 1), V(x + dx, floorY + 4.5, z - 0.8), dark)
	end
	local b = part(m, V(12, 5, 0.7), V(x, floorY + 6.6, z), board)
	part(m, V(12.8, 0.6, 0.9), V(x, floorY + 9.4, z - 0.1), wood)
	part(m, V(12.8, 0.6, 0.9), V(x, floorY + 3.8, z - 0.1), wood)
	for _, dx in ipairs({-6.1, 6.1}) do
		part(m, V(0.6, 5.6, 0.9), V(x + dx, floorY + 6.6, z - 0.1), wood)
	end
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0.15
	sg.Parent = b
	local holder = Instance.new("Frame")
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.Parent = sg
	local list = Instance.new("UIListLayout")
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = holder
	for _, l in ipairs({{text = "ZONE " .. number, h = 0.3, color = accent}, {text = string.upper(name), h = 0.46, color = C3(255, 248, 232)}}) do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.84, l.h)
		t.Font = Enum.Font.Arcade
		t.TextScaled = true
		t.Text = l.text
		t.TextColor3 = l.color
		local s = Instance.new("UIStroke")
		s.Thickness = 3
		s.Color = C3(24, 14, 8)
		s.Parent = t
		t.Parent = holder
	end
	m.Parent = parent
	return m
end

-- un panneau de chaque côté, au pied des murs, `ahead` studs après le début de la zone
function M.ZoneSigns(zoneFolder, zStart, floorY, number, name, accent, ahead)
	local old = zoneFolder:FindFirstChild("ZoneSigns")
	if old then old:Destroy() end
	local f = Instance.new("Folder")
	f.Name = "ZoneSigns"
	local z = zStart - (ahead or 14)
	M.ZoneSign(f, M.LEFT_X + 7.5, floorY, z, number, name, accent)
	M.ZoneSign(f, M.RIGHT_X - 7.5, floorY, z, number, name, accent)
	f.Parent = zoneFolder
	return f
end

-- lumière de plein jour (ciel clair, peu de brume, ombres moins sombres)
function M.Daylight()
	local L = game.Lighting
	local atm = L:FindFirstChildOfClass("Atmosphere")
	if not L:GetAttribute("V1") then
		local v1 = {
			Brightness = L.Brightness, Ambient = key(L.Ambient), OutdoorAmbient = key(L.OutdoorAmbient),
			ColorShift_Top = key(L.ColorShift_Top), ExposureCompensation = L.ExposureCompensation,
		}
		if atm then
			v1.Atm = {Density = atm.Density, Offset = atm.Offset, Color = key(atm.Color), Decay = key(atm.Decay), Glare = atm.Glare, Haze = atm.Haze}
		end
		L:SetAttribute("V1", HttpService:JSONEncode(v1))
	end
	L.Brightness = 3.6
	L.OutdoorAmbient = C3(150, 150, 165)
	L.Ambient = C3(95, 95, 110)
	L.ColorShift_Top = C3(255, 244, 226)
	L.ExposureCompensation = 0.15
	if atm then
		atm.Density = 0.24
		atm.Offset = 0.05
		atm.Color = C3(205, 228, 255)
		atm.Decay = C3(150, 196, 255)
		atm.Glare = 0.25
		atm.Haze = 0.8
	end
end

-- ===== v3 (2026-12-01) : style "plots Roblox" partout =====
M.STUD_IMG = "rbxassetid://85919489034855" -- image perso (Decal 126737538698589)

-- texture de plots sur une face
local function studFace(p, face, spt)
	for _, t in ipairs(p:GetChildren()) do
		if t:IsA("Texture") and t.Name == "Studs" and t.Face == face then return false end
	end
	local t = Instance.new("Texture")
	t.Name = "Studs"; t.Face = face; t.Texture = M.STUD_IMG
	t.StudsPerTileU = spt or 2; t.StudsPerTileV = spt or 2
	t.Parent = p
	return true
end
M.studFace = studFace

local FACES = {
	{Enum.NormalId.Top, Vector3.yAxis}, {Enum.NormalId.Bottom, -Vector3.yAxis},
	{Enum.NormalId.Right, Vector3.xAxis}, {Enum.NormalId.Left, -Vector3.xAxis},
	{Enum.NormalId.Back, Vector3.zAxis}, {Enum.NormalId.Front, -Vector3.zAxis},
}
local function faceDims(size, normal)
	if normal == Enum.NormalId.Top or normal == Enum.NormalId.Bottom then return size.X, size.Z end
	if normal == Enum.NormalId.Right or normal == Enum.NormalId.Left then return size.Z, size.Y end
	return size.X, size.Y
end

local function skippable(p)
	if not p:IsA("Part") and not p:IsA("WedgePart") and not p:IsA("CornerWedgePart") then return true end
	if p:IsA("Part") and p.Shape ~= Enum.PartType.Block then return true end
	if p.Material == Enum.Material.Neon or p.Material == Enum.Material.Glass or p.Material == Enum.Material.ForceField then return true end
	if p.Transparency > 0.4 then return true end
	if p:FindFirstChildWhichIsA("SurfaceGui") or p:FindFirstChildWhichIsA("Decal") then return true end
	return false
end

-- plots sur les faces visibles : dessus, face tournee vers l'axe du couloir, face tournee vers +Z (camera du joueur)
function M.Studify(root, opts)
	opts = opts or {}
	local cx = opts.centerX or -45.35
	local n, k = 0, 0
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("BasePart") and not skippable(p) and not (opts.exclude and opts.exclude(p)) then
			local toC = Vector3.new(p.Position.X < cx and 1 or -1, 0, 0)
			for _, f in ipairs(FACES) do
				local w = p.CFrame:VectorToWorldSpace(f[2])
				if w.Y > 0.7 or w:Dot(toC) > 0.7 or w.Z > 0.7 then
					local a, b = faceDims(p.Size, f[1])
					if a >= 1 and b >= 1 and a * b >= 2 then
						if studFace(p, f[1], opts.spt) then n += 1 end
					end
				end
			end
		end
		k += 1
		if k % 1500 == 0 then task.wait() end
	end
	return n
end

-- couleurs plus vives (valeur et saturation), originale dans V1Color
function M.Brighten(root, vMul, sMul, exclude)
	local n, k = 0, 0
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("BasePart") and p.Material ~= Enum.Material.Neon and not p:GetAttribute("V1Color") and not (exclude and exclude(p)) then
			local h, s, v = p.Color:ToHSV()
			p:SetAttribute("V1Color", p.Color)
			p.Color = Color3.fromHSV(h, math.min(1, s * (sMul or 1.15)), math.min(1, v * (vMul or 1.35) + 0.04))
			n += 1
		end
		k += 1
		if k % 2000 == 0 then task.wait() end
	end
	return n
end

-- sous-zones : damier bicolore a plots sur chaque FloorSegment ; cols = {{a, b}, {a, b}, {a, b}} du debut (+Z) a la fin
function M.SubZoneFloors(zoneFolder, cols)
	local segs = {}
	for _, p in ipairs(zoneFolder.FloorSegments:GetChildren()) do
		if p:IsA("BasePart") and p.Size.X > 70 then table.insert(segs, p) end
	end
	table.sort(segs, function(a, b) return a.Position.Z > b.Position.Z end)
	local old = zoneFolder:FindFirstChild("SubZones"); if old then old:Destroy() end
	local root = Instance.new("Folder"); root.Name = "SubZones"
	for i, seg in ipairs(segs) do
		local c = cols[i] or cols[#cols]
		local top = seg.Position.Y + seg.Size.Y / 2
		local z0, z1 = seg.Position.Z - seg.Size.Z / 2, seg.Position.Z + seg.Size.Z / 2
		local x0, W = seg.Position.X - seg.Size.X / 2, seg.Size.X
		local m = Instance.new("Model"); m.Name = "Floor" .. i
		local function tile(x, z, sx, sz, color, y)
			local p = Instance.new("Part")
			p.Anchored = true; p.Size = Vector3.new(sx, 0.2, sz); p.CFrame = CFrame.new(x, y, z)
			p.Color = color; p.Material = Enum.Material.SmoothPlastic
			p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
			p.Parent = m
			studFace(p, Enum.NormalId.Top, 2.5)
		end
		tile(x0 + W / 2, (z0 + z1) / 2, W, z1 - z0, c[1], top + 0.07)
		local nx, nz = 8, math.max(1, math.floor((z1 - z0) / 10 + 0.5))
		local sx, sz = W / nx, (z1 - z0) / nz
		for ix = 0, nx - 1 do
			for iz = 0, nz - 1 do
				if (ix + iz) % 2 == 0 then tile(x0 + (ix + 0.5) * sx, z1 - (iz + 0.5) * sz, sx, sz, c[2], top + 0.12) end
			end
		end
		m.Parent = root
	end
	root.Parent = zoneFolder
	return #segs
end

-- debris au sol -> ServerStorage.DecorBackup.FloorDebris_<zone> (petits objets poses sur la piste)
function M.RemoveDebris(zoneFolder, floorTop, extraFolders)
	local bk = game.ServerStorage.DecorBackup:FindFirstChild("FloorDebris_" .. zoneFolder.Name)
	if not bk then bk = Instance.new("Folder"); bk.Name = "FloorDebris_" .. zoneFolder.Name; bk.Parent = game.ServerStorage.DecorBackup end
	local n = 0
	local rd = zoneFolder:FindFirstChild("RetroDecor")
	if rd then
		for _, p in ipairs(rd:GetChildren()) do
			if p:IsA("BasePart") and (p.Name == "Px" or p.Name == "Fx") then
				local bot = p.Position.Y - p.Size.Y / 2
				if bot > floorTop - 1 and bot < floorTop + 5 and p.Position.X > -84 and p.Position.X < -6.7 and p.Size.Y < 5 then
					p.Parent = bk; n += 1
				end
			end
		end
		for _, name in ipairs(extraFolders or {}) do
			local f = rd:FindFirstChild(name)
			if f then f.Parent = bk; n += 1 end
		end
	end
	return n
end

return M

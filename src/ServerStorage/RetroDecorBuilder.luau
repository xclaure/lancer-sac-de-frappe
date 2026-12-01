-- Retro arcade fighting-game decor builder (edit-time tool, not used at runtime)
-- require(game.ServerStorage.RetroDecorBuilder).BuildZone(i) / .BuildEnd()
local B = {}
local Config = require(game.ReplicatedStorage.GameConfig:Clone()) -- fresh copy: Studio caches required modules
local MAP = workspace["Throw food for animals V1-- by kiwirblxx "]

local LF, RF = -85.354, -5.354   -- inner wall faces (corridor sides)
local LO, RO = -115.354, 24.646  -- outer wall faces (upper facades)
B.CX = -45.354

local SM = Enum.Material.SmoothPlastic
local NE = Enum.Material.Neon
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
B.rgb = rgb

local function P(parent, size, pos, color, mat, name)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = typeof(pos) == "CFrame" and pos or CFrame.new(pos)
	p.Color = color
	p.Material = mat or SM
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Name = name or "Px"
	p.Parent = parent
	return p
end
B.P = P

-- x of a point at distance d in front of a face (toward the corridor)
local function sx(side, face, d)
	local f
	if face == "outer" then f = side < 0 and LO or RO else f = side < 0 and LF or RF end
	return f + (side < 0 and 1 or -1) * d
end
local sx_ = sx
-- block standing on y0, depth dx (away from face), centred d from face
local function BK(par, side, face, d, y0, z, dx, dy, dz, col, mat, name)
	return P(par, Vector3.new(dx, dy, dz), Vector3.new(sx(side, face, d), y0 + dy / 2, z), col, mat, name)
end
B.BK = BK

local function light(part, col, range, bright)
	local l = Instance.new("PointLight")
	l.Color = col
	l.Range = range or 14
	l.Brightness = bright or 1.5
	l.Shadows = false
	l.Parent = part
end

local function sign(par, side, face, d, yc, z, w, h, bg, border, lines)
	BK(par, side, face, d, yc - (h + 1.2) / 2, z, 0.5, h + 1.2, w + 1.2, border)
	local p = BK(par, side, face, d + 0.35, yc - h / 2, z, 0.3, h, w, bg, SM, "Sign")
	local g = Instance.new("SurfaceGui")
	g.Face = side < 0 and Enum.NormalId.Right or Enum.NormalId.Left
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 20
	g.LightInfluence = 0
	g.Parent = p
	local total = 0
	for _, ln in ipairs(lines) do total += ln[3] end
	local y = 0.06
	for _, ln in ipairs(lines) do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.92, 0.88 * ln[3] / total)
		t.Position = UDim2.fromScale(0.04, y)
		y += 0.88 * ln[3] / total
		t.Font = Enum.Font.Arcade
		t.TextScaled = true
		t.Text = ln[1]
		t.TextColor3 = ln[2]
		t.TextStrokeTransparency = 0
		t.TextStrokeColor3 = rgb(10, 10, 16)
		t.Parent = g
	end
	return p
end
B.Sign = sign

---------------------------------------------------------------- geometry
function B.Geo(i)
	local z = Config.Zones[i]
	local folder = MAP[z.Folder]
	local g = {i = i, zone = z, folder = folder, floors = {}, zmin = math.huge, zmax = -math.huge}
	for _, p in ipairs(folder.FloorSegments:GetChildren()) do
		if p:IsA("BasePart") and p.Name ~= "CrossLine" then
			table.insert(g.floors, p)
			g.zmin = math.min(g.zmin, p.Position.Z - p.Size.Z / 2)
			g.zmax = math.max(g.zmax, p.Position.Z + p.Size.Z / 2)
			g.F = p.Position.Y + p.Size.Y / 2
		end
	end
	g.wallTop = g.F + 41
	g.ledge = g.F + 45
	g.roof = g.F + 76
	g.roofCap = g.F + 80
	g.zc = (g.zmin + g.zmax) / 2
	g.len = g.zmax - g.zmin
	return g
end

---------------------------------------------------------------- structure restyle
local function restyle(g, th)
	for _, d in ipairs(g.folder.WallSegments:GetDescendants()) do
		if d:IsA("Texture") or d:IsA("Decal") or d:IsA("SurfaceAppearance") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Material = SM
			if d:IsA("UnionOperation") then d.UsePartColor = true end
			local inner = math.abs(d.Position.X - B.CX) < 72
			local cap = d.Name ~= "Wall"
			if inner then d.Color = cap and th.cap or th.inner
			else d.Color = cap and th.roofCap or th.facadeCol end
		end
	end
	for _, p in ipairs(g.folder.FloorSegments:GetChildren()) do
		if p:IsA("BasePart") then
			for _, c in ipairs(p:GetChildren()) do
				if c:IsA("Texture") or c:IsA("Decal") then c:Destroy() end
			end
			if p.Name == "CrossLine" then
				p.Color = th.trim
			else
				p.Material = SM
				p.Color = th.floorA
			end
		end
	end
end

-- floor overlay: checker or stripes of big "pixels"
local function floorPixels(g, par, th)
	local y = g.F + 0.06
	for _, f in ipairs(g.floors) do
		local z0, z1 = f.Position.Z - f.Size.Z / 2, f.Position.Z + f.Size.Z / 2
		local nx = th.tilesX or 8
		local nz = th.tilesZ or 7
		local w, l = 80 / nx, (z1 - z0) / nz
		for a = 0, nx - 1 do
			for b = 0, nz - 1 do
				local on
				if th.floorPattern == "stripes" then on = a % 2 == 0 and b == 0 else on = (a + b) % 2 == 0 end
				if on then
					local len = th.floorPattern == "stripes" and (z1 - z0) or l
					local zc = th.floorPattern == "stripes" and (z0 + z1) / 2 or z0 + (b + 0.5) * l
					P(par, Vector3.new(w - 0.2, 0.1, len - 0.2), Vector3.new(-85.354 + (a + 0.5) * w, y, zc), th.floorB)
				end
			end
		end
	end
	-- dark border along the wall bases
	for _, side in ipairs({-1, 1}) do
		BK(par, side, "inner", 1, g.F, g.zc, 2, 0.14, g.len, th.edge or rgb(15, 15, 22))
	end
end

-- inner wall face pattern
local function wallGrid(g, par, side, o)
	local H = g.wallTop - g.F
	local rows = math.floor(H / o.h)
	local hh = H / rows
	local cols = math.max(1, math.floor(g.len / o.w))
	local w = g.len / cols
	local rng = Random.new(g.i * 31 + side + 7)
	for r = 0, rows - 1 do
		local off = (o.offset and r % 2 == 1) and w / 2 or 0
		for c = 0, cols - 1 do
			local zc = g.zmax - (c + 0.5) * w - off
			if zc - w / 2 >= g.zmin - 0.01 and (not o.pick or o.pick(r, c, rng)) then
				BK(par, side, "inner", 0.1, g.F + r * hh + (o.gap or 0) / 2, zc, 0.2, hh - (o.gap or 0), w - (o.gap or 0), o.color(r, c, rng))
			end
		end
	end
end

local function trims(g, par, th)
	for _, side in ipairs({-1, 1}) do
		BK(par, side, "inner", 0.25, g.wallTop - 1.2, g.zc, 0.5, 0.8, g.len, th.trim, NE, "Trim")
		BK(par, side, "inner", 0.25, g.F, g.zc, 0.5, 1.6, g.len, th.edge or rgb(15, 15, 22), SM, "Base")
		BK(par, side, "outer", 0.25, g.roof - 1.4, g.zc, 0.5, 1, g.len, th.trim, NE, "Trim")
	end
end

local function stageSigns(g, par, th)
	local r = Config.Rarities[g.i]
	for _, side in ipairs({-1, 1}) do
		sign(par, side, "outer", 0.6, g.ledge + 17, g.zc, 40, 11, th.signBg or rgb(16, 16, 26), th.signBorder or th.trim, {
			{"STAGE " .. g.i, rgb(255, 230, 90), 1},
			{string.upper(g.zone.Name), rgb(255, 255, 255), 1.6},
			{string.upper(r.Name), r.Color, 0.9},
		})
	end
end

---------------------------------------------------------------- props
local function lamp(par, side, z, y0, col)
	BK(par, side, "outer", 3, y0, z, 1, 11, 1, rgb(25, 25, 32))
	BK(par, side, "outer", 5, y0 + 10.4, z, 4, 0.8, 0.8, rgb(25, 25, 32))
	local h = BK(par, side, "outer", 6.5, y0 + 9, z, 2, 1.4, 2, col, NE)
	light(h, col, 16, 1.2)
end
B.Lamp = lamp

local function crate(par, side, d, y0, z, s, col)
	col = col or rgb(170, 115, 55)
	BK(par, side, "outer", d, y0, z, s, s, s, col)
	local dark = col:Lerp(rgb(0, 0, 0), 0.45)
	BK(par, side, "outer", d, y0 + s * 0.42, z, s + 0.1, s * 0.16, s + 0.1, dark)
	BK(par, side, "outer", d, y0, z, s + 0.1, s * 0.12, s + 0.1, dark)
	BK(par, side, "outer", d, y0 + s * 0.88, z, s + 0.1, s * 0.12, s + 0.1, dark)
end
B.Crate = crate

local function barrel(par, side, d, y0, z, col)
	BK(par, side, "outer", d, y0, z, 3, 4, 3, col)
	local dark = col:Lerp(rgb(0, 0, 0), 0.5)
	BK(par, side, "outer", d, y0 + 0.7, z, 3.1, 0.5, 3.1, dark)
	BK(par, side, "outer", d, y0 + 2.8, z, 3.1, 0.5, 3.1, dark)
	BK(par, side, "outer", d, y0 + 4, z, 2.4, 0.1, 2.4, dark)
end

-- grand sapin pixel : tronc, étages aux bords arrondis en escalier, neige sur chaque étage (cf = pied de l'arbre)
local function bigPine(par, cf, s, rng)
	local function blk(sx, sy, sz, x, y, z, col)
		return P(par, Vector3.new(sx, sy, sz), cf * CFrame.new(x, y, z), col)
	end
	local trunkH = 4 * s
	blk(1.5 * s, trunkH, 1.5 * s, 0, trunkH / 2, 0, rgb(92, 58, 36))
	blk(0.5 * s, trunkH, 1.52 * s, 0.5 * s, trunkH / 2, 0, rgb(70, 44, 28))
	local y = trunkH - 0.6 * s
	local greens = {rgb(26, 88, 56), rgb(34, 108, 66)}
	for k, w in ipairs({9, 7.6, 6.2, 4.8, 3.4, 2}) do
		local h = 2.3 * s
		local W = w * s
		local col = greens[k % 2 + 1]
		blk(W * 0.95, 0.3 * s, W * 0.95, 0, y + 0.15 * s, 0, rgb(18, 60, 40))           -- ombre sous l'étage
		blk(W * 0.78, h, W * 0.78, 0, y + h / 2, 0, col)
		blk(W, h * 0.55, W * 0.46, 0, y + h * 0.28, 0, col)
		blk(W * 0.46, h * 0.55, W, 0, y + h * 0.28, 0, col)
		-- neige : plaque sur le dessus et quelques blocs sur les bords
		blk(W * 0.62, 0.32 * s, W * 0.62, rng:NextNumber(-0.2, 0.2) * s, y + h + 0.16 * s, rng:NextNumber(-0.2, 0.2) * s, rgb(240, 245, 255))
		for q = 1, 3 do
			local a = rng:NextNumber(0, math.pi * 2)
			local r = W * 0.42
			blk(0.9 * s, 0.35 * s, 0.9 * s, math.cos(a) * r, y + h * 0.55 + 0.18 * s, math.sin(a) * r, rgb(235, 242, 255))
		end
		y += h * 0.82
	end
	blk(0.9 * s, 1.1 * s, 0.9 * s, 0, y + 0.55 * s, 0, rgb(240, 245, 255))
end
-- petit buisson enneigé (cf = pied du buisson)
local function snowBush(par, cf, s, rng)
	local function blk(sx, sy, sz, x, y, z, col)
		return P(par, Vector3.new(sx, sy, sz), cf * CFrame.new(x, y, z), col)
	end
	local greens = {rgb(40, 112, 62), rgb(32, 96, 56), rgb(48, 124, 70)}
	blk(2.2 * s, 1.3 * s, 2.0 * s, 0, 0.65 * s, 0, greens[1])
	for q = 1, rng:NextInteger(2, 3) do
		local sz = rng:NextNumber(1.1, 1.6) * s
		local x, z = rng:NextNumber(-1.3, 1.3) * s, rng:NextNumber(-1.1, 1.1) * s
		blk(sz, sz * 0.85, sz, x, sz * 0.42, z, greens[rng:NextInteger(1, 3)])
		if rng:NextNumber() < 0.6 then
			blk(sz * 0.7, 0.2 * s, sz * 0.7, x, sz * 0.85 + 0.1 * s, z, rgb(240, 245, 255))
		end
	end
	blk(1.5 * s, 0.22 * s, 1.3 * s, 0.1 * s, 1.3 * s + 0.11 * s, 0, rgb(240, 245, 255))
	for q = 1, 2 do
		blk(0.3 * s, 0.3 * s, 0.3 * s, rng:NextNumber(-1, 1) * s, rng:NextNumber(0.5, 1.1) * s, -1.0 * s, rgb(200, 40, 50))
	end
end
B.BigPine, B.SnowBush = bigPine, snowBush

local function pine(par, side, d, y0, z, s)
	s = s or 1
	BK(par, side, "outer", d, y0, z, 1.6 * s, 3 * s, 1.6 * s, rgb(90, 55, 35))
	local y = y0 + 3 * s
	for k, w in ipairs({8, 6, 4, 2}) do
		BK(par, side, "outer", d, y, z, w * s, 2.6 * s, w * s, k % 2 == 0 and rgb(30, 100, 60) or rgb(36, 120, 70))
		BK(par, side, "outer", d, y + 2.6 * s, z, (w - 1) * s, 0.5 * s, (w - 1) * s, rgb(240, 245, 255))
		y += 2.6 * s
	end
end

local function stoneLantern(par, side, d, y0, z)
	local st = rgb(150, 150, 160)
	BK(par, side, "outer", d, y0, z, 4, 1, 4, st)
	BK(par, side, "outer", d, y0 + 1, z, 1.6, 3, 1.6, st)
	BK(par, side, "outer", d, y0 + 4, z, 3.2, 0.8, 3.2, st)
	local f = BK(par, side, "outer", d, y0 + 4.8, z, 2.2, 2, 2.2, rgb(255, 210, 110), NE)
	light(f, rgb(255, 200, 120), 12, 1)
	BK(par, side, "outer", d, y0 + 6.8, z, 4.4, 0.8, 4.4, st)
	BK(par, side, "outer", d, y0 + 7.6, z, 2.4, 0.8, 2.4, st)
end

local function gate(par, side, d, y0, z, col)
	for _, dz in ipairs({-7, 7}) do
		BK(par, side, "outer", d, y0, z + dz, 1.6, 15, 1.6, col)
		BK(par, side, "outer", d, y0, z + dz, 2.4, 1.2, 2.4, rgb(30, 25, 25))
	end
	BK(par, side, "outer", d, y0 + 11, z, 1.2, 1.2, 15, col)
	BK(par, side, "outer", d, y0 + 15, z, 2, 1.4, 20, rgb(30, 25, 25))
	BK(par, side, "outer", d, y0 + 14.2, z, 1.8, 0.8, 18, col)
end

local function brazier(par, side, d, y0, z)
	local dk = rgb(30, 25, 25)
	BK(par, side, "outer", d, y0, z, 1.2, 4, 1.2, dk)
	BK(par, side, "outer", d, y0 + 4, z, 4.4, 1.4, 4.4, dk)
	BK(par, side, "outer", d, y0 + 5.4, z, 3.4, 1.4, 3.4, rgb(255, 110, 20), NE)
	BK(par, side, "outer", d, y0 + 6.8, z, 2.2, 1.4, 2.2, rgb(255, 170, 40), NE)
	local f = BK(par, side, "outer", d, y0 + 8.2, z, 1, 1.2, 1, rgb(255, 235, 120), NE)
	light(f, rgb(255, 130, 40), 18, 2)
end

local function paperLantern(par, side, d, y, z, col)
	BK(par, side, "outer", d, y, z, 2.2, 0.4, 2.2, rgb(25, 20, 20))
	BK(par, side, "outer", d, y + 0.4, z, 2.6, 2.6, 2.6, col, NE)
	BK(par, side, "outer", d, y + 3, z, 2.2, 0.4, 2.2, rgb(25, 20, 20))
end

---------------------------------------------------------------- themes
local T = {}

-- 1 BACK ALLEY: brick, fire escapes, lit windows, dumpsters, street lamps
T[1] = {
	floorA = rgb(58, 56, 70), floorB = rgb(74, 72, 90), tilesX = 8, tilesZ = 7,
	inner = rgb(55, 28, 32), cap = rgb(40, 40, 52), facadeCol = rgb(120, 52, 56), roofCap = rgb(40, 40, 52),
	trim = rgb(255, 170, 60),
	wall = function(g, par, side)
		wallGrid(g, par, side, {w = 8, h = 4, offset = true, gap = 0.6, color = function(r, c, rng)
			return rng:NextNumber() < 0.5 and rgb(150, 62, 52) or rgb(128, 50, 44)
		end})
	end,
	facade = function(g, par, side)
		local rng = Random.new(100 + side)
		for z = g.zmax - 8, g.zmin + 8, -10 do
			if math.abs(z - g.zc) > 24 then
				for _, y in ipairs({g.ledge + 8, g.ledge + 19}) do
					local lit = rng:NextNumber() < 0.45
					BK(par, side, "outer", 0.2, y - 0.5, z, 0.4, 7, 6, rgb(35, 30, 40))
					BK(par, side, "outer", 0.35, y, z, 0.4, 6, 5, lit and rgb(255, 214, 110) or rgb(40, 50, 90), lit and NE or SM)
					BK(par, side, "outer", 0.5, y + 2.8, z, 0.4, 0.4, 5, rgb(35, 30, 40))
					BK(par, side, "outer", 0.5, y, z, 0.4, 6, 0.4, rgb(35, 30, 40))
				end
			end
		end
		-- fire escapes
		for z = g.zmax - 30, g.zmin + 20, -60 do
			if math.abs(z - g.zc) < 32 then continue end
			local m = rgb(30, 30, 36)
			for _, y in ipairs({g.ledge + 6.5, g.ledge + 17.5}) do
				BK(par, side, "outer", 2.5, y, z, 5, 0.4, 14, m)
				BK(par, side, "outer", 5, y + 0.4, z, 0.3, 3, 14, m)
				for dz = -6, 6, 2 do BK(par, side, "outer", 4.8, y + 0.4, z + dz, 0.3, 3, 0.3, m) end
			end
			for y = g.ledge, g.ledge + 17, 1.5 do BK(par, side, "outer", 3.5, y, z + 7.5, 1.6, 0.25, 0.3, m) end
		end
		-- graffiti pixel blobs on the facade
		for k = 1, 3 do
			local z = g.zmax - 25 - k * 55 + side * 12
			local col = ({rgb(255, 80, 160), rgb(60, 220, 255), rgb(150, 255, 80)})[k]
			for a = 0, 7 do for b = 0, 4 do
				if rng:NextNumber() < 0.65 then BK(par, side, "inner", 0.3, g.F + 14 + b * 2, z + a * 2, 0.3, 2, 2, col) end
			end end
		end
	end,
	props = function(g, par, side)
		for z = g.zmax - 15, g.zmin + 10, -40 do lamp(par, side, z, g.ledge, rgb(255, 200, 110)) end
		for z = g.zmax - 35, g.zmin + 10, -45 do
			BK(par, side, "outer", 4, g.ledge, z, 6, 4.5, 9, rgb(40, 110, 70))
			BK(par, side, "outer", 4, g.ledge + 4.5, z, 6.4, 0.6, 9.4, rgb(25, 60, 40))
			BK(par, side, "outer", 4, g.ledge, z + 7.5, 3, 4, 3, rgb(120, 125, 135))
			BK(par, side, "outer", 4, g.ledge + 4, z + 7.5, 3.4, 0.5, 3.4, rgb(80, 85, 95))
			crate(par, side, 3.5, g.ledge, z - 8, 3.5)
		end
	end,
}

-- 2 HARBOR DOCKS: planks, stacked shipping containers, cranes, barrels
T[2] = {
	floorA = rgb(130, 88, 50), floorB = rgb(152, 106, 62), floorPattern = "stripes", tilesX = 16,
	inner = rgb(80, 62, 45), cap = rgb(150, 150, 155), facadeCol = rgb(50, 80, 110), roofCap = rgb(35, 50, 70),
	trim = rgb(255, 210, 0),
	wall = function(g, par, side)
		wallGrid(g, par, side, {w = 4, h = 41, gap = 0.5, pick = function(r, c) return c % 2 == 0 end, color = function(r, c, rng)
			return rng:NextNumber() < 0.5 and rgb(110, 84, 58) or rgb(98, 74, 50)
		end})
		-- hazard stripes under the trim
		for z = g.zmax - 1.5, g.zmin + 1.5, -3 do
			BK(par, side, "inner", 0.3, g.wallTop - 3.6, z, 0.3, 2, 1.5, rgb(25, 25, 25))
		end
		BK(par, side, "inner", 0.2, g.wallTop - 3.6, g.zc, 0.3, 2, g.len, rgb(255, 200, 0))
	end,
	facade = function(g, par, side)
		local cols = {rgb(200, 60, 50), rgb(40, 110, 200), rgb(240, 140, 40), rgb(50, 160, 90), rgb(230, 230, 230)}
		local rng = Random.new(200 + side)
		local craneZ = g.zc + 34 * side
		for tier = 0, 1 do
			for z = g.zmax - 7, g.zmin + 7, -13 do
				if math.abs(z - g.zc) > 26 and math.abs(z - craneZ) > 10 then
					local col = cols[rng:NextInteger(1, #cols)]
					local y0 = g.ledge + tier * 8
					BK(par, side, "outer", 3.5, y0, z, 7, 7.8, 12.6, col)
					local dk = col:Lerp(rgb(0, 0, 0), 0.35)
					for dz = -5, 5, 2.5 do BK(par, side, "outer", 7.1, y0 + 0.6, z + dz, 0.2, 6.6, 0.5, dk) end
				end
			end
		end
		-- crane
		local y = g.ledge
		local zc = craneZ
		local yel = rgb(250, 195, 20)
		local dk = rgb(40, 40, 40)
		-- base on the ledge, tower, cabin
		BK(par, side, "outer", 5, y, zc, 6, 1.2, 6, rgb(60, 60, 70))
		BK(par, side, "outer", 5, y + 1.2, zc, 2.4, 42, 2.4, yel)
		for k = 0, 9 do BK(par, side, "outer", 5, y + 3 + k * 4, zc, 2.6, 0.4, 2.6, dk) end
		BK(par, side, "outer", 6.5, y + 36, zc, 4, 3.6, 3.6, rgb(60, 60, 70))
		BK(par, side, "outer", 8.55, y + 36.8, zc, 0.1, 2, 2.8, rgb(150, 220, 255))
		-- jib pointing over the middle of the corridor, counterweight behind
		BK(par, side, "outer", 27, y + 42, zc, 48, 2, 2, yel)
		for d = 8, 50, 4 do BK(par, side, "outer", d, y + 41.8, zc, 0.4, 2.4, 2.2, dk) end
		BK(par, side, "outer", 2, y + 39.6, zc, 3, 2.4, 3, rgb(70, 70, 80))
		-- trolley, cable and hook
		local hd = 44
		BK(par, side, "outer", hd, y + 41, zc, 2.4, 1, 2.4, dk)
		BK(par, side, "outer", hd, y + 26, zc, 0.25, 15, 0.25, dk)
		BK(par, side, "outer", hd, y + 24.6, zc, 1.6, 1.4, 1.6, yel)
		BK(par, side, "outer", hd, y + 23, zc, 0.5, 1.6, 0.5, dk)
		BK(par, side, "outer", hd + (side < 0 and 0.5 or -0.5), y + 22.6, zc, 1.2, 0.5, 0.5, dk)
	end,
	props = function(g, par, side)
		for z = g.zmax - 20, g.zmin + 10, -32 do
			if math.abs(z - g.zc) > 22 and math.abs(z - (g.zc + 34 * side)) > 9 then
				barrel(par, side, 10, g.ledge, z, rgb(40, 90, 160))
				barrel(par, side, 10, g.ledge, z + 3.5, rgb(190, 60, 40))
				crate(par, side, 11, g.ledge, z - 4.5, 4)
			end
		end
		for z = g.zmax - 10, g.zmin + 5, -24 do
			BK(par, side, "outer", 27, g.ledge, z, 2, 2, 2, rgb(40, 40, 46))
			BK(par, side, "outer", 27, g.ledge + 2, z, 2.6, 0.6, 2.6, rgb(40, 40, 46))
		end
	end,
}

-- 3 NIGHT MARKET: stalls, striped awnings, lantern strings
T[3] = {
	floorA = rgb(120, 48, 42), floorB = rgb(150, 70, 52), tilesX = 8, tilesZ = 7,
	inner = rgb(50, 30, 40), cap = rgb(70, 35, 35), facadeCol = rgb(55, 32, 58), roofCap = rgb(35, 20, 35),
	trim = rgb(255, 80, 80),
	wall = function(g, par, side)
		local cols = {rgb(170, 70, 55), rgb(190, 145, 60), rgb(70, 110, 160), rgb(60, 140, 105)}
		wallGrid(g, par, side, {w = 14, h = 3.4, gap = 0.5, pick = function(r, c) return r < 10 end, color = function(r, c, rng)
			local col = cols[c % #cols + 1]
			return r % 2 == 0 and col or col:Lerp(rgb(0, 0, 0), 0.18)
		end})
		for z = g.zmax, g.zmin, -14 do BK(par, side, "inner", 0.4, g.F, z, 0.6, 41, 1.2, rgb(35, 25, 30)) end
		for z = g.zmax - 7, g.zmin, -14 do
			BK(par, side, "inner", 0.5, g.F + 35.5, z, 0.4, 3.6, 10, rgb(240, 230, 200))
			BK(par, side, "inner", 0.7, g.F + 36.6, z, 0.2, 1.4, 7, rgb(200, 50, 50))
		end
	end,
	facade = function(g, par, side)
		local cols = {rgb(255, 60, 60), rgb(255, 200, 60), rgb(255, 120, 40)}
		local k = 0
		for z = g.zmax - 3, g.zmin + 3, -5 do
			k += 1
			local sag = math.abs(math.sin(k * 0.45)) * 1.5
			paperLantern(par, side, 2, g.roof - 7 - sag, z, cols[k % 3 + 1])
		end
		BK(par, side, "outer", 2, g.roof - 3.6, g.zc, 0.2, 0.2, g.len, rgb(20, 20, 20))
		-- vertical banners
		for z = g.zmax - 20, g.zmin + 15, -30 do
			if math.abs(z - g.zc) > 25 then
				local col = cols[(math.floor(z) % 3) + 1]
				BK(par, side, "outer", 0.4, g.ledge + 9, z, 0.4, 13, 4, col)
				BK(par, side, "outer", 0.6, g.ledge + 11, z, 0.3, 9, 2, rgb(255, 240, 200))
			end
		end
	end,
	props = function(g, par, side)
		for z = g.zmax - 14, g.zmin + 10, -28 do
			if math.abs(z - g.zc) > 22 then
				BK(par, side, "outer", 8, g.ledge, z, 6, 3.4, 12, rgb(120, 80, 50))
				BK(par, side, "outer", 11.2, g.ledge, z, 0.3, 3.4, 12, rgb(90, 60, 38))
				for _, dz in ipairs({-5.6, 5.6}) do BK(par, side, "outer", 10.6, g.ledge, z + dz, 0.8, 8, 0.8, rgb(60, 40, 30)) end
				for k = 0, 5 do
					BK(par, side, "outer", 8, g.ledge + 8, z - 5 + k * 2, 8, 0.7, 2, k % 2 == 0 and rgb(220, 40, 40) or rgb(250, 245, 235))
				end
				for k = 0, 3 do
					BK(par, side, "outer", 8, g.ledge + 3.4, z - 3.6 + k * 2.4, 1.6, 1.2, 1.6, ({rgb(255, 210, 60), rgb(120, 220, 90), rgb(255, 120, 60), rgb(240, 80, 120)})[k + 1])
				end
			end
		end
	end,
}

-- 4 DOJO GATE: shoji wall, red pillars, eaves, paper lanterns, bamboo
T[4] = {
	floorA = rgb(176, 166, 100), floorB = rgb(196, 186, 122), tilesX = 4, tilesZ = 4,
	inner = rgb(70, 40, 25), cap = rgb(45, 45, 56), facadeCol = rgb(160, 40, 35), roofCap = rgb(40, 40, 50),
	trim = rgb(255, 70, 40), edge = rgb(60, 35, 20),
	wall = function(g, par, side)
		wallGrid(g, par, side, {w = 3.5, h = 4.1, gap = 0.5, color = function(r, c, rng)
			return (r % 5 == 0) and rgb(110, 70, 40) or rgb(238, 230, 205)
		end, pick = function(r, c) return r >= 1 end})
		for z = g.zmax - 6, g.zmin, -12 do BK(par, side, "inner", 0.4, g.F, z, 0.6, 41, 1.6, rgb(60, 32, 20)) end
	end,
	facade = function(g, par, side)
		for z = g.zmax - 10, g.zmin + 5, -20 do
			if math.abs(z - g.zc) < 23 then continue end
			BK(par, side, "outer", 1.5, g.ledge, z, 3, 31, 3, rgb(200, 45, 35))
			BK(par, side, "outer", 1.5, g.ledge, z, 3.6, 1.2, 3.6, rgb(30, 25, 25))
		end
		BK(par, side, "outer", 1.2, g.ledge + 24, g.zmax - (g.zmax - g.zc - 22) / 2, 2.4, 1.6, g.zmax - g.zc - 22, rgb(60, 32, 20))
		BK(par, side, "outer", 1.2, g.ledge + 24, g.zmin + (g.zc - 22 - g.zmin) / 2, 2.4, 1.6, g.zc - 22 - g.zmin, rgb(60, 32, 20))
		-- stepped eaves at the roof line
		BK(par, side, "outer", 3, g.roof - 2, g.zc, 6, 1.4, g.len, rgb(40, 40, 50))
		BK(par, side, "outer", 5.5, g.roof - 3, g.zc, 5, 1, g.len, rgb(55, 55, 68))
		for z = g.zmax - 2, g.zmin + 2, -4 do BK(par, side, "outer", 7.5, g.roof - 3.6, z, 1, 0.6, 1, rgb(230, 190, 80)) end
		for z = g.zmax - 20, g.zmin + 10, -20 do
			if math.abs(z - g.zc) > 22 then
				paperLantern(par, side, 6, g.roof - 9, z, rgb(255, 70, 50))
				BK(par, side, "outer", 6, g.roof - 6, z, 0.2, 2.5, 0.2, rgb(20, 20, 20))
			end
		end
	end,
	props = function(g, par, side)
		local rng = Random.new(400 + side)
		for z = g.zmax - 12, g.zmin + 8, -26 do
			if math.abs(z - g.zc) > 22 then
				for k = 1, 4 do
					local h = rng:NextInteger(10, 17)
					local dz, dd = rng:NextNumber(-3, 3), rng:NextNumber(5, 9)
					BK(par, side, "outer", dd, g.ledge, z + dz, 0.9, h, 0.9, rgb(90, 170, 70))
					for y = 3, h - 1, 3 do BK(par, side, "outer", dd, g.ledge + y, z + dz, 1.05, 0.3, 1.05, rgb(50, 110, 40)) end
					BK(par, side, "outer", dd, g.ledge + h, z + dz, 2.4, 0.4, 1.2, rgb(70, 150, 60))
				end
			end
		end
	end,
}

-- 5 NEON ROOFTOP: dark city, neon strips, water towers, AC units, antennas
T[5] = {
	floorA = rgb(34, 34, 46), floorB = rgb(46, 46, 62), tilesX = 8, tilesZ = 7,
	inner = rgb(28, 28, 42), cap = rgb(70, 70, 82), facadeCol = rgb(24, 24, 44), roofCap = rgb(16, 16, 28),
	trim = rgb(60, 230, 255),
	wall = function(g, par, side)
		BK(par, side, "inner", 0.2, g.F + 12, g.zc, 0.3, 0.6, g.len, rgb(255, 60, 200), NE)
		BK(par, side, "inner", 0.2, g.F + 26, g.zc, 0.3, 0.6, g.len, rgb(60, 230, 255), NE)
		wallGrid(g, par, side, {w = 10, h = 41, gap = 8.5, color = function() return rgb(40, 40, 60) end})
	end,
	facade = function(g, par, side)
		local rng = Random.new(500 + side)
		local cols = {rgb(60, 230, 255), rgb(255, 60, 200), rgb(255, 230, 80), rgb(40, 50, 90), rgb(40, 50, 90)}
		for z = g.zmax - 2, g.zmin + 2, -3.2 do
			if math.abs(z - g.zc) > 23 then
				for y = g.ledge + 3, g.roof - 5, 3.5 do
					local col = cols[rng:NextInteger(1, #cols)]
					BK(par, side, "outer", 0.25, y, z, 0.3, 2, 1.8, col, col.R + col.G + col.B > 1 and NE or SM)
				end
			end
		end
	end,
	props = function(g, par, side)
		for z = g.zmax - 25, g.zmin + 15, -50 do
			if math.abs(z - g.zc) > 20 then
				local d = 9
				for _, o in ipairs({{-2.4, -2.4}, {-2.4, 2.4}, {2.4, -2.4}, {2.4, 2.4}}) do
					BK(par, side, "outer", d + o[1], g.ledge, z + o[2], 0.6, 7, 0.6, rgb(50, 45, 45))
				end
				BK(par, side, "outer", d, g.ledge + 7, z, 7, 7, 7, rgb(140, 95, 60))
				for y = 1, 6, 2.5 do BK(par, side, "outer", d, g.ledge + 7 + y, z, 7.2, 0.4, 7.2, rgb(70, 50, 35)) end
				BK(par, side, "outer", d, g.ledge + 14, z, 5, 1.2, 5, rgb(70, 50, 35))
				BK(par, side, "outer", d, g.ledge + 15.2, z, 2.5, 1.2, 2.5, rgb(70, 50, 35))
			end
		end
		for z = g.zmax - 10, g.zmin + 5, -18 do
			if math.abs(z - g.zc) > 20 then
				BK(par, side, "outer", 18, g.ledge, z, 4, 3, 5, rgb(150, 155, 165))
				BK(par, side, "outer", 16, g.ledge + 0.5, z, 0.2, 2, 3, rgb(60, 60, 70))
			end
		end
		for z = g.zmax - 40, g.zmin + 10, -60 do
			if math.abs(z - g.zc) < 25 then z += 30 end
			BK(par, side, "outer", 4, g.ledge, z, 0.4, 16, 0.4, rgb(70, 70, 80))
			BK(par, side, "outer", 4, g.ledge + 10, z, 0.3, 0.3, 4, rgb(70, 70, 80))
			local r = BK(par, side, "outer", 4, g.ledge + 16, z, 0.9, 0.9, 0.9, rgb(255, 40, 40), NE)
		end
	end,
}

-- 6 MOUNTAIN SHRINE: stone blocks, snow, pines, stone lanterns, shrine gates
T[6] = {
	floorA = rgb(118, 118, 128), floorB = rgb(134, 134, 146), tilesX = 8, tilesZ = 7,
	inner = rgb(80, 80, 92), cap = rgb(240, 245, 255), facadeCol = rgb(92, 96, 112), roofCap = rgb(240, 245, 255),
	trim = rgb(150, 220, 255),
	wall = function(g, par, side)
		wallGrid(g, par, side, {w = 12, h = 6.8, offset = true, gap = 0.7, color = function(r, c, rng)
			local v = rng:NextInteger(98, 124)
			return rgb(v, v, v + 10)
		end})
	end,
	facade = function(g, par, side)
		local rng = Random.new(600 + side)
		BK(par, side, "outer", 0.5, g.roof - 3, g.zc, 1, 3, g.len, rgb(240, 245, 255))
		for z = g.zmax - 1, g.zmin + 1, -2 do
			local h = rng:NextInteger(0, 3)
			if h > 0 then BK(par, side, "outer", 0.5, g.roof - 3 - h, z, 1, h, 2, rgb(240, 245, 255)) end
		end
		-- distant mountain silhouette (pixel steps)
		for z = g.zmax - 4, g.zmin + 4, -8 do
			if math.abs(z - g.zc) > 24 then
				local h = 6 + math.abs(math.sin(z * 0.05)) * 12
				BK(par, side, "outer", 0.2, g.ledge + 2, z, 0.3, h, 8, rgb(70, 74, 92))
				BK(par, side, "outer", 0.25, g.ledge + 2 + h - 2, z, 0.3, 2, 6, rgb(235, 240, 255))
			end
		end
	end,
	props = function(g, par, side)
		-- peu d'arbres mais grands, et des petits buissons entre eux
		local rng = Random.new(660 + side)
		local gateZ = -1e9 -- les petits portiques sont remplacés par le grand portique au milieu de la piste
		local pines = {}
		for z = g.zmax - 20 - (side > 0 and 30 or 0), g.zmin + 15, -70 do
			if math.abs(z - g.zc) > 32 and math.abs(z - gateZ) > 16 then
				bigPine(par, CFrame.new(sx(side, "outer", 14), g.ledge, z), rng:NextNumber(1.6, 2.1), rng)
				table.insert(pines, z)
			end
		end
		for z = g.zmax - 6, g.zmin + 6, -14 do
			local near = math.abs(z - gateZ) < 12
			for _, pz in ipairs(pines) do if math.abs(z - pz) < 9 then near = true end end
			if not near then
				snowBush(par, CFrame.new(sx(side, "outer", rng:NextNumber(22, 27)), g.ledge, z + rng:NextNumber(-3, 3)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), rng:NextNumber(0.8, 1.2), rng)
			end
		end
		for z = g.zmax - 33, g.zmin + 10, -30 do
			if math.abs(z - g.zc) > 24 then stoneLantern(par, side, 20, g.ledge, z) end
		end
	end,
}

-- 7 VOLCANO ARENA: basalt, lava cracks and falls, braziers, banners
T[7] = {
	floorA = rgb(44, 34, 34), floorB = rgb(60, 46, 42), tilesX = 8, tilesZ = 7,
	inner = rgb(40, 30, 30), cap = rgb(30, 24, 24), facadeCol = rgb(38, 28, 28), roofCap = rgb(24, 18, 18),
	trim = rgb(255, 110, 30), signBorder = rgb(255, 110, 30),
	wall = function(g, par, side)
		wallGrid(g, par, side, {w = 9, h = 5.1, offset = true, gap = 0.9, color = function(r, c, rng)
			local v = rng:NextInteger(50, 72)
			return rgb(v, v * 0.8, v * 0.75)
		end})
		local rng = Random.new(700 + side)
		for z = g.zmax - 15, g.zmin + 10, -26 do
			local y, zz = g.F + 2, z
			for k = 1, 9 do
				BK(par, side, "inner", 0.3, y, zz, 0.3, 4.5, 1.2, rgb(255, 100, 20), NE)
				y += 4
				zz += rng:NextInteger(-1, 1) * 1.2
			end
		end
	end,
	facade = function(g, par, side)
		for z = g.zmax - 30, g.zmin + 10, -55 do
			if math.abs(z - g.zc) > 26 then
				BK(par, side, "outer", 0.4, g.ledge, z, 0.6, 31, 5, rgb(255, 120, 20), NE)
				BK(par, side, "outer", 0.6, g.ledge, z, 0.4, 31, 2, rgb(255, 210, 80), NE)
				BK(par, side, "outer", 1, g.ledge, z, 4, 1.5, 9, rgb(255, 90, 20), NE)
			end
		end
		for z = g.zmax - 57, g.zmin + 30, -55 do
			if math.abs(z - g.zc) > 26 then
				BK(par, side, "outer", 0.4, g.roof - 20, z, 0.3, 18, 7, rgb(150, 20, 25))
				BK(par, side, "outer", 0.6, g.roof - 20, z, 0.3, 1, 7, rgb(255, 200, 60))
				BK(par, side, "outer", 0.6, g.roof - 12, z, 0.3, 4, 4, rgb(255, 200, 60))
			end
		end
	end,
	props = function(g, par, side)
		for z = g.zmax - 15, g.zmin + 10, -30 do
			if math.abs(z - g.zc) > 22 then brazier(par, side, 8, g.ledge, z) end
		end
		local rng = Random.new(710 + side)
		for z = g.zmax - 30, g.zmin + 10, -30 do
			if math.abs(z - g.zc) > 22 then
				for k = 1, 3 do
					local h = rng:NextInteger(3, 8)
					BK(par, side, "outer", rng:NextNumber(4, 14), g.ledge, z + rng:NextNumber(-4, 4), 2, h, 2, rgb(30, 24, 24))
				end
			end
		end
	end,
}
B.Themes = T

---------------------------------------------------------------- track (corridor floor + lower walls)
-- The bag lands anywhere between X -82 and -8 and flies up to 110 studs high:
-- floor art stays flat (0.05 thick), props hug the walls (< 3 studs deep), wall items are mounted on the inner faces.
local function FL(par, g, x, z, sx, sz, col, mat, lift)
	return P(par, Vector3.new(sx, 0.05, sz), Vector3.new(x, g.F + 0.16 + (lift or 0), z), col, mat)
end
local function blob(par, g, x, z, r, col, rng, mat, lift)
	local c = 1.5
	for a = -r, r do
		for b = -r, r do
			if a * a + b * b <= r * r + rng:NextNumber(-0.6, 0.9) then
				local xx = math.clamp(x + a * c, -84, -6.7)
				FL(par, g, xx, z + b * c, c, c, col, mat, lift)
			end
		end
	end
end
local function ring(par, g, x, z, r, w, col, mat)
	for k = 0, 31 do
		local a = k / 32 * math.pi * 2
		FL(par, g, x + math.cos(a) * r, z + math.sin(a) * r, w, w, col, mat)
	end
end
-- wall-mounted item on an inner face
local function WI(par, side, d, y0, z, dx, dy, dz, col, mat)
	return BK(par, side, "inner", d, y0, z, dx, dy, dz, col, mat)
end
local function poster(par, g, side, z, y, w, h, bg, border, lines)
	return sign(par, side, "inner", 0.3, y, z, w, h, bg, border, lines)
end
local function wallLamp(par, g, side, z, y, col)
	WI(par, side, 0.4, y, z, 0.8, 1, 2.4, rgb(30, 30, 36))
	WI(par, side, 1.2, y + 1, z, 1.6, 0.6, 2.4, rgb(30, 30, 36))
	local h = WI(par, side, 1.2, y + 0.2, z, 1.2, 0.8, 1.6, col, NE)
	light(h, col, 14, 1)
end
local function cone(par, g, side, z)
	WI(par, side, 1.5, g.F, z, 2.2, 0.4, 2.2, rgb(240, 110, 30))
	WI(par, side, 1.5, g.F + 0.4, z, 1.5, 1, 1.5, rgb(255, 130, 40))
	WI(par, side, 1.5, g.F + 1.4, z, 1.1, 0.5, 1.1, rgb(245, 245, 245))
	WI(par, side, 1.5, g.F + 1.9, z, 0.7, 0.8, 0.7, rgb(255, 130, 40))
end

local TR = {}

TR[1] = function(g, par, rng) -- Back Alley
	for z = g.zmax - 30, g.zmin + 15, -55 do
		local x = rng:NextNumber(-70, -20)
		FL(par, g, x, z, 6, 6, rgb(40, 40, 48))
		for k = -2, 2 do FL(par, g, x, z + k * 1.1, 5, 0.3, rgb(70, 70, 80), SM, 0.02) end
	end
	for z = g.zmax - 55, g.zmin + 15, -50 do blob(par, g, rng:NextNumber(-70, -20), z, 3, rgb(70, 90, 130), rng, SM) end
	for _, side in ipairs({-1, 1}) do
		local x = side < 0 and -82.5 or -8.2
		for z = g.zmax - 6, g.zmin + 6, -12 do FL(par, g, x, z, 0.5, 6, rgb(230, 200, 60)) end
		for z = g.zmax - 18 - (side > 0 and 9 or 0), g.zmin + 10, -36 do
			WI(par, side, 1.4, g.F, z, 2.4, 2, 2.6, rgb(25, 25, 30))
			WI(par, side, 1.2, g.F + 2, z + 0.4, 1.8, 1.2, 1.6, rgb(35, 35, 40))
		end
		for z = g.zmax - 30, g.zmin + 10, -45 do cone(par, g, side, z) end
		local texts = {{"FIGHT NIGHT", rgb(255, 80, 160)}, {"PUNCH CLUB", rgb(60, 220, 255)}, {"NO RULES", rgb(255, 210, 60)}, {"ROUND 2", rgb(150, 255, 80)}}
		local k = 0
		for z = g.zmax - 25, g.zmin + 15, -40 do
			k += 1
			local t = texts[(k + (side > 0 and 2 or 0)) % #texts + 1]
			poster(par, g, side, z, g.F + 10, 7, 9, rgb(20, 18, 30), t[2], {{t[1], t[2], 1.4}, {"TONIGHT", rgb(255, 255, 255), 0.8}})
		end
		for z = g.zmax - 45, g.zmin + 10, -40 do wallLamp(par, g, side, z, g.F + 28, rgb(255, 200, 110)) end
		for z = g.zmax - 12, g.zmin + 5, -70 do WI(par, side, 0.6, g.F, z, 1, 41, 1, rgb(90, 95, 105)) end
	end
end

TR[2] = function(g, par, rng) -- Harbor Docks
	for z = g.zmax - 25, g.zmin + 15, -45 do
		local x = rng:NextNumber(-68, -22)
		FL(par, g, x, z, 8, 8, rgb(110, 115, 125))
		for _, o in ipairs({{-3.4, -3.4}, {3.4, -3.4}, {-3.4, 3.4}, {3.4, 3.4}}) do FL(par, g, x + o[1], z + o[2], 0.6, 0.6, rgb(60, 60, 70), SM, 0.02) end
	end
	for _, side in ipairs({-1, 1}) do
		for z = g.zmax - 14 - (side > 0 and 10 or 0), g.zmin + 10, -28 do
			WI(par, side, 1.5, g.F, z, 2.6, 2.6, 2.6, rgb(170, 115, 55))
			WI(par, side, 1.5, g.F + 1.1, z, 2.7, 0.4, 2.7, rgb(110, 70, 35))
			WI(par, side, 1.3, g.F, z + 3, 2.2, 3, 2.2, rgb(40, 90, 160))
			WI(par, side, 1.3, g.F + 2.4, z + 3, 2.3, 0.3, 2.3, rgb(20, 45, 80))
			WI(par, side, 1.3, g.F, z - 2.8, 2.4, 1.2, 2.4, rgb(70, 160, 200))
		end
		-- rope coils on the floor by the wall
		for z = g.zmax - 40, g.zmin + 10, -50 do
			local x = side < 0 and -83 or -7.7
			for k = 0, 11 do
				local a = k / 12 * math.pi * 2
				P(par, Vector3.new(0.6, 0.5, 0.6), Vector3.new(x + math.cos(a) * 1.2 * (side < 0 and 1 or 1), g.F + 0.4, z + math.sin(a) * 1.6), rgb(200, 170, 110))
			end
		end
		-- life rings and lamps on the wall
		for z = g.zmax - 30, g.zmin + 10, -40 do
			local y = g.F + 14
			for k = 0, 7 do
				local a = k / 8 * math.pi * 2
				WI(par, side, 0.5, y + math.sin(a) * 2 - 0.5, z + math.cos(a) * 2, 0.6, 1.1, 1.1, k % 2 == 0 and rgb(230, 40, 40) or rgb(245, 245, 245))
			end
		end
		for z = g.zmax - 10, g.zmin + 5, -40 do wallLamp(par, g, side, z, g.F + 26, rgb(255, 230, 150)) end
		for z = g.zmax - 50, g.zmin + 10, -60 do
			WI(par, side, 0.3, g.F + 8, z, 0.3, 22, 0.4, rgb(200, 170, 110))
			WI(par, side, 0.3, g.F + 8, z + 3, 0.3, 18, 0.4, rgb(200, 170, 110))
		end
	end
end

TR[3] = function(g, par, rng) -- Night Market
	local rugs = {{rgb(150, 40, 50), rgb(230, 180, 60)}, {rgb(40, 70, 140), rgb(230, 230, 240)}, {rgb(40, 110, 80), rgb(240, 200, 90)}}
	local k = 0
	for z = g.zmax - 30, g.zmin + 20, -38 do
		k += 1
		local c = rugs[k % #rugs + 1]
		local x = rng:NextNumber(-62, -28)
		FL(par, g, x, z, 16, 10, c[1])
		FL(par, g, x, z, 12, 6, c[2], SM, 0.02)
		FL(par, g, x, z, 10, 4, c[1], SM, 0.04)
	end
	local fruit = {rgb(255, 140, 40), rgb(230, 40, 40), rgb(250, 220, 60), rgb(120, 200, 70)}
	for _, side in ipairs({-1, 1}) do
		for z = g.zmax - 10 - (side > 0 and 7 or 0), g.zmin + 8, -20 do
			WI(par, side, 1.4, g.F, z, 2.6, 1.6, 2.6, rgb(170, 130, 70))
			for a = 0, 3 do WI(par, side, 1 + (a % 2) * 0.9, g.F + 1.6, z - 0.5 + math.floor(a / 2) * 1, 0.8, 0.8, 0.8, fruit[(a + math.floor(z)) % 4 + 1]) end
			WI(par, side, 1.4, g.F, z + 3.5, 1.6, 2, 1.6, rgb(120, 60, 40))
			WI(par, side, 1.4, g.F + 2, z + 3.5, 2, 0.4, 2, rgb(150, 80, 50))
		end
		local texts = {{"HOT FOOD", rgb(255, 120, 60)}, {"SNACKS", rgb(255, 220, 80)}, {"TEA", rgb(120, 230, 140)}, {"NOODLES", rgb(255, 90, 120)}}
		local j = 0
		for z = g.zmax - 20, g.zmin + 15, -35 do
			j += 1
			local t = texts[(j + (side > 0 and 1 or 0)) % #texts + 1]
			poster(par, g, side, z, g.F + 23, 9, 4, rgb(30, 15, 20), t[2], {{t[1], t[2], 1}})
		end
		for z = g.zmax - 6, g.zmin + 4, -7 do
			local col = ({rgb(255, 60, 60), rgb(255, 200, 60), rgb(255, 120, 40)})[math.floor(z) % 3 + 1]
			WI(par, side, 1.5, g.F + 30, z, 0.2, 2, 0.2, rgb(20, 20, 20))
			WI(par, side, 1.5, g.F + 28, z, 1.6, 2, 1.6, col, NE)
		end
	end
end

TR[4] = function(g, par, rng) -- Dojo Gate
	for z = g.zmax - 45, g.zmin + 30, -70 do ring(par, g, B.CX, z, 14, 1.6, rgb(200, 45, 35)) end
	for _, side in ipairs({-1, 1}) do
		for z = g.zmax - 20 - (side > 0 and 12 or 0), g.zmin + 10, -40 do
			-- taiko drum
			WI(par, side, 1.5, g.F, z, 0.8, 0.8, 2.6, rgb(60, 32, 20))
			WI(par, side, 1.5, g.F + 0.8, z, 2.6, 2.4, 2.6, rgb(150, 60, 35))
			WI(par, side, 1.5, g.F + 3.2, z, 2.4, 0.2, 2.4, rgb(235, 220, 190))
			for _, dy in ipairs({1, 2.8}) do WI(par, side, 1.5, g.F + dy, z, 2.7, 0.2, 2.7, rgb(220, 180, 60)) end
			-- weapon rack
			WI(par, side, 0.8, g.F, z + 6, 1, 5, 0.6, rgb(90, 55, 30))
			WI(par, side, 0.8, g.F, z + 10, 1, 5, 0.6, rgb(90, 55, 30))
			WI(par, side, 1, g.F + 4, z + 8, 1.2, 0.5, 4.6, rgb(90, 55, 30))
			for q = 0, 2 do WI(par, side, 1.4, g.F + 0.5, z + 7 + q, 0.3, 6, 0.3, rgb(200, 170, 120)) end
		end
		for z = g.zmax - 14, g.zmin + 8, -30 do
			WI(par, side, 0.5, g.F + 30, z, 0.3, 0.8, 3.6, rgb(60, 32, 20))
			WI(par, side, 0.4, g.F + 18, z, 0.3, 12, 3, rgb(240, 232, 210))
			WI(par, side, 0.5, g.F + 18, z, 0.3, 0.8, 3.6, rgb(60, 32, 20))
			for q = 0, 3 do WI(par, side, 0.55, g.F + 20 + q * 2.4, z + rng:NextNumber(-0.6, 0.6), 0.2, 1.6, 1, rgb(20, 20, 20)) end
		end
	end
end

TR[5] = function(g, par, rng) -- Neon Rooftop
	for z = g.zmax - 60, g.zmin + 40, -110 do
		ring(par, g, B.CX, z, 12, 1.4, rgb(230, 230, 240))
		FL(par, g, B.CX - 4, z, 1.6, 10, rgb(230, 230, 240))
		FL(par, g, B.CX + 4, z, 1.6, 10, rgb(230, 230, 240))
		FL(par, g, B.CX, z, 8, 1.6, rgb(230, 230, 240))
	end
	for z = g.zmax - 20, g.zmin + 10, -30 do
		for q = 0, 2 do
			local zz = z - q * 2.5
			FL(par, g, B.CX - 2, zz + 1, 4.6, 1, rgb(60, 230, 255), NE)
			FL(par, g, B.CX + 2, zz + 1, 4.6, 1, rgb(60, 230, 255), NE)
		end
	end
	for _, side in ipairs({-1, 1}) do
		for z = g.zmax - 12 - (side > 0 and 8 or 0), g.zmin + 8, -30 do
			WI(par, side, 1.5, g.F, z, 2.8, 2.2, 3.4, rgb(150, 155, 165))
			WI(par, side, 0.1, g.F + 0.4, z, 0.2, 1.4, 2.4, rgb(60, 60, 70))
			WI(par, side, 1.4, g.F, z + 4, 2.2, 1.6, 2.2, rgb(60, 50, 45))
			WI(par, side, 1.4, g.F + 1.6, z + 4, 2.4, 0.3, 2.4, rgb(255, 200, 40))
		end
		local texts = {{"ARCADE", rgb(255, 60, 200)}, {"24H", rgb(60, 230, 255)}, {"NOODLES", rgb(255, 230, 80)}, {"KARAOKE", rgb(150, 255, 120)}}
		local j = 0
		for z = g.zmax - 25, g.zmin + 15, -38 do
			j += 1
			local t = texts[(j + (side > 0 and 2 or 0)) % #texts + 1]
			poster(par, g, side, z, g.F + 18, 12, 5, rgb(12, 10, 24), t[2], {{t[1], t[2], 1}})
		end
		for z = g.zmax - 6, g.zmin + 4, -16 do
			WI(par, side, 0.3, g.F + 4, z, 0.4, 3, 4, rgb(70, 70, 82))
			for q = 0, 3 do WI(par, side, 0.5, g.F + 4.4 + q * 0.7, z, 0.2, 0.3, 3.6, rgb(40, 40, 50)) end
		end
	end
end

TR[6] = function(g, par, rng) -- Mountain Shrine
	-- grand portique rouge en travers de la piste, au milieu de la scène (décor sans collision)
	do
		local z = g.zc
		local red, dark, stone = rgb(205, 38, 34), rgb(32, 26, 26), rgb(120, 120, 132)
		local H = 46
		for _, x in ipairs({-80.5, -10.2}) do
			P(par, Vector3.new(5, 2.2, 5), Vector3.new(x, g.F + 1.1, z), stone)
			P(par, Vector3.new(3.2, H, 3.2), Vector3.new(x, g.F + H / 2, z), red)
			P(par, Vector3.new(3.6, 1, 3.6), Vector3.new(x, g.F + 2.7, z), dark)
		end
		local cx = (-80.5 - 10.2) / 2
		-- poutre basse rouge et poutre haute sombre aux bouts relevés
		P(par, Vector3.new(80, 2.4, 2.4), Vector3.new(cx, g.F + H - 9, z), red)
		P(par, Vector3.new(92, 2.6, 3.4), Vector3.new(cx, g.F + H + 0.6, z), red)
		P(par, Vector3.new(96, 1.4, 4.0), Vector3.new(cx, g.F + H + 2.6, z), dark)
		for _, sd in ipairs({-1, 1}) do
			P(par, Vector3.new(4, 1.4, 4.0), Vector3.new(cx + sd * 47, g.F + H + 3.6, z), dark)
			P(par, Vector3.new(2.5, 1.2, 4.0), Vector3.new(cx + sd * 49, g.F + H + 4.6, z), dark)
		end
		-- plaque dorée entre les poutres
		P(par, Vector3.new(8, 7.4, 0.8), Vector3.new(cx, g.F + H - 3.5, z), rgb(255, 200, 60), NE)
		P(par, Vector3.new(6.6, 6, 1), Vector3.new(cx, g.F + H - 3.5, z), dark)
		P(par, Vector3.new(1.6, 1.6, 1.1), Vector3.new(cx, g.F + H - 3.5, z), rgb(255, 200, 60), NE)
		-- corde sacrée et papiers blancs sous la poutre basse
		P(par, Vector3.new(70, 1.1, 1.1), Vector3.new(cx, g.F + H - 11.4, z), rgb(205, 180, 120))
		for x = cx - 30, cx + 30, 7.5 do
			for q = 0, 2 do
				P(par, Vector3.new(0.9, 1.3, 0.15), Vector3.new(x + (q % 2) * 0.6, g.F + H - 12.9 - q * 1.3, z - 0.2), rgb(250, 250, 250))
			end
		end
		-- deux lanternes suspendues
		for _, sd in ipairs({-1, 1}) do
			local lx = cx + sd * 22
			P(par, Vector3.new(0.25, 4, 0.25), Vector3.new(lx, g.F + H - 13.8, z), dark)
			local lamp = P(par, Vector3.new(2.4, 3, 2.4), Vector3.new(lx, g.F + H - 17.3, z), rgb(255, 120, 60), NE)
			light(lamp, rgb(255, 150, 80), 22, 1.5)
			P(par, Vector3.new(2.8, 0.4, 2.8), Vector3.new(lx, g.F + H - 15.6, z), dark)
			P(par, Vector3.new(2.8, 0.4, 2.8), Vector3.new(lx, g.F + H - 19, z), dark)
		end
	end
	for z = g.zmax - 8, g.zmin + 8, -9 do
		FL(par, g, B.CX + rng:NextNumber(-3, 3), z, rng:NextNumber(5, 7), rng:NextNumber(3.5, 4.5), rgb(160, 160, 172))
	end
	for z = g.zmax - 20, g.zmin + 10, -26 do blob(par, g, rng:NextNumber(-78, -12), z, 2, rgb(240, 245, 255), rng) end
	for _, side in ipairs({-1, 1}) do
		for z = g.zmax - 14 - (side > 0 and 11 or 0), g.zmin + 8, -26 do
			local y = g.F
			snowBush(par, CFrame.new(sx_(side, "inner", 4.5), y, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), rng:NextNumber(0.7, 1.0), rng)
			WI(par, side, 4.5, y, z + 4, 2.2, 1, 2.6, rgb(120, 120, 132))
			WI(par, side, 4.5, y + 1, z + 4, 1.8, 0.3, 2.2, rgb(240, 245, 255))
		end
		-- sacred rope with paper streamers along the wall
		WI(par, side, 3.4, g.F + 30, g.zc, 1, 1, g.len, rgb(200, 175, 120))
		for z = g.zmax - 4, g.zmin + 4, -8 do
			for q = 0, 2 do WI(par, side, 3.5, g.F + 28.6 - q * 1.2, z + (q % 2) * 0.6, 0.15, 1.2, 0.8, rgb(250, 250, 250)) end
		end
		for z = g.zmax - 24, g.zmin + 10, -36 do
			for q = 0, 2 do WI(par, side, 3.3, g.F + 15, z + q * 2.2, 0.3, 2.6, 1.8, rgb(170, 120, 70)) end
			WI(par, side, 3.4, g.F + 18, z + 2.2, 0.2, 0.3, 7, rgb(60, 40, 30))
		end
	end
end

TR[7] = function(g, par, rng) -- Volcano Arena
	for z = g.zmax - 20, g.zmin + 10, -32 do
		local x, zz = rng:NextNumber(-75, -15), z
		for q = 1, 8 do
			FL(par, g, x, zz, 1.2, 2.4, rgb(255, 100, 20), NE)
			x = math.clamp(x + rng:NextNumber(-2, 2), -82, -8)
			zz -= 2.2
		end
	end
	for z = g.zmax - 40, g.zmin + 20, -60 do
		local x = rng:NextNumber(-66, -24)
		blob(par, g, x, z, 4, rgb(60, 30, 25), rng)
		blob(par, g, x, z, 2, rgb(255, 120, 20), rng, NE, 0.03)
	end
	for _, side in ipairs({-1, 1}) do
		for z = g.zmax - 10 - (side > 0 and 9 or 0), g.zmin + 8, -22 do
			for q = 1, 3 do
				local h = rng:NextNumber(2, 5)
				WI(par, side, rng:NextNumber(3.6, 5), g.F, z + q * 1.3, 1, h, 1, rgb(60, 30, 90))
			end
		end
		for z = g.zmax - 22, g.zmin + 10, -30 do
			WI(par, side, 0.6, g.F + 14, z, 1, 3, 1, rgb(40, 30, 28))
			WI(par, side, 1, g.F + 17, z, 1.6, 0.6, 1.6, rgb(40, 30, 28))
			WI(par, side, 1, g.F + 17.6, z, 1.2, 1.2, 1.2, rgb(255, 120, 20), NE)
			local f = WI(par, side, 1, g.F + 18.8, z, 0.7, 1, 0.7, rgb(255, 220, 90), NE)
			light(f, rgb(255, 130, 40), 14, 1.2)
		end
		for z = g.zmax - 36, g.zmin + 15, -45 do
			for q = 0, 8 do WI(par, side, 3.3, g.F + 34 - q * 1.6, z + (q % 2) * 0.2, 0.4, 1.4, q % 2 == 0 and 0.8 or 0.3, rgb(35, 30, 30)) end
		end
	end
end
B.Track = TR

---------------------------------------------------------------- animated effects (built-in particle textures only)
local TEX = {
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
}
local function emitter(part, o)
	local e = Instance.new("ParticleEmitter")
	e.Texture = TEX[o.tex or "spark"]
	e.Color = ColorSequence.new(o.c1, o.c2 or o.c1)
	e.Size = NumberSequence.new(o.s or 0.6, o.s2 or 0)
	e.Lifetime = NumberRange.new(o.l1 or 1, o.l2 or o.l1 or 2)
	e.Rate = o.rate or 10
	e.Speed = NumberRange.new(o.v1 or 2, o.v2 or o.v1 or 4)
	e.SpreadAngle = Vector2.new(o.spread or 10, o.spread or 10)
	e.Acceleration = o.acc or Vector3.zero
	e.LightEmission = o.glow or 0
	e.Transparency = NumberSequence.new(o.t0 or 0, 1)
	e.EmissionDirection = o.dir or Enum.NormalId.Top
	e.Drag = o.drag or 0
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Parent = part
	return e
end
-- invisible emitter box
local function src(par, size, pos)
	local p = P(par, size, pos, rgb(0, 0, 0))
	p.Transparency = 1
	p.Name = "Fx"
	return p
end
local function sideFx(par, side, face, d, y, z, sx, sy, sz)
	return src(par, Vector3.new(sx, sy, sz), Vector3.new(sx_(side, face, d), y, z))
end

local FX = {}
FX[1] = function(g, par, rng) -- steam from manholes / vents
	for z = g.zmax - 30, g.zmin + 15, -55 do
		local p = src(par, Vector3.new(4, 0.2, 4), Vector3.new(rng:NextNumber(-70, -20), g.F + 0.3, z))
		emitter(p, {tex = "smoke", c1 = rgb(200, 200, 215), s = 2, s2 = 5, l1 = 2, l2 = 3.5, rate = 4, v1 = 2, v2 = 4, t0 = 0.6, spread = 15})
	end
end
FX[2] = function(g, par, rng) -- sea spray over the dock edges
	for _, side in ipairs({-1, 1}) do
		for z = g.zmax - 20, g.zmin + 10, -35 do
			local p = src(par, Vector3.new(2, 0.2, 8), Vector3.new(side < 0 and -83 or -7.7, g.F + 0.3, z))
			emitter(p, {c1 = rgb(200, 235, 255), s = 0.4, s2 = 0, l1 = 0.8, l2 = 1.4, rate = 12, v1 = 6, v2 = 9, acc = Vector3.new(0, -18, 0), spread = 25, glow = 0.3})
		end
	end
end
FX[3] = function(g, par, rng) -- food steam from the stalls
	for _, side in ipairs({-1, 1}) do
		for z = g.zmax - 10 - (side > 0 and 7 or 0), g.zmin + 8, -40 do
			local p = src(par, Vector3.new(1.5, 0.2, 1.5), Vector3.new(sx_(side, "inner", 1.4), g.F + 2.2, z + 3.5))
			emitter(p, {tex = "smoke", c1 = rgb(240, 240, 240), s = 0.8, s2 = 2.5, l1 = 1.5, l2 = 2.5, rate = 5, v1 = 1.5, v2 = 3, t0 = 0.5})
		end
	end
end
FX[4] = function(g, par, rng) -- petals drifting down from the eaves
	for _, side in ipairs({-1, 1}) do
		local p = src(par, Vector3.new(4, 0.2, g.len), Vector3.new(sx_(side, "inner", 4), g.wallTop + 2, g.zc))
		emitter(p, {c1 = rgb(255, 170, 200), c2 = rgb(255, 220, 235), s = 0.35, s2 = 0.3, l1 = 5, l2 = 7, rate = 18, v1 = 0.5, v2 = 1.5, acc = Vector3.new(side < 0 and 1.2 or -1.2, -2.5, 0), dir = Enum.NormalId.Bottom, spread = 40, t0 = 0})
	end
end
FX[5] = function(g, par, rng) -- neon sparks from the signs
	for _, side in ipairs({-1, 1}) do
		for z = g.zmax - 25, g.zmin + 15, -76 do
			local p = src(par, Vector3.new(1, 0.2, 10), Vector3.new(sx_(side, "inner", 1), g.F + 15.4, z))
			emitter(p, {c1 = rgb(120, 240, 255), c2 = rgb(255, 120, 230), s = 0.3, s2 = 0, l1 = 0.6, l2 = 1, rate = 6, v1 = 4, v2 = 7, acc = Vector3.new(0, -30, 0), spread = 35, glow = 1, dir = Enum.NormalId.Bottom})
		end
	end
end
FX[6] = function(g, par, rng) -- light snowfall over the shrine
	local p = src(par, Vector3.new(80, 0.2, g.len), Vector3.new(B.CX, g.roofCap + 6, g.zc))
	emitter(p, {c1 = rgb(255, 255, 255), s = 0.35, s2 = 0.3, l1 = 8, l2 = 10, rate = 60, v1 = 2, v2 = 4, acc = Vector3.new(0.6, -1.5, 0), dir = Enum.NormalId.Bottom, spread = 30, t0 = 0})
end
FX[7] = function(g, par, rng) -- flowing lava: falls down the walls into channels, embers rising
	for _, side in ipairs({-1, 1}) do
		-- lava channel along the wall base (inside the 3-stud margin the bag never reaches)
		BK(par, side, "inner", 4.4, g.F + 0.02, g.zc, 2.6, 0.2, g.len, rgb(255, 110, 20), NE)
		BK(par, side, "inner", 5.8, g.F + 0.02, g.zc, 0.3, 0.5, g.len, rgb(30, 22, 22))
		local ch = sideFx(par, side, "inner", 4.4, g.F + 0.4, g.zc, 2.4, 0.2, g.len)
		emitter(ch, {tex = "fire", c1 = rgb(255, 160, 40), c2 = rgb(200, 40, 10), s = 0.8, s2 = 0, l1 = 0.5, l2 = 0.9, rate = 40, v1 = 1, v2 = 2.5, glow = 1, spread = 20})
		-- lavafalls on the corridor walls
		for z = g.zmax - 30, g.zmin + 15, -50 do
			BK(par, side, "inner", 0.35, g.F, z, 0.4, 41, 3, rgb(255, 100, 15), NE)
			BK(par, side, "inner", 0.5, g.F, z, 0.3, 41, 1.2, rgb(255, 200, 70), NE)
			local top = sideFx(par, side, "inner", 0.9, g.wallTop - 0.5, z, 0.8, 0.4, 2.6)
			emitter(top, {tex = "fire", c1 = rgb(255, 200, 60), c2 = rgb(255, 70, 10), s = 1.4, s2 = 0.6, l1 = 1.6, l2 = 2, rate = 30, v1 = 2, v2 = 4, acc = Vector3.new(0, -22, 0), glow = 1, dir = Enum.NormalId.Bottom, spread = 4})
			local l = top:Clone()
			l:ClearAllChildren()
			l.Parent = par
			light(l, rgb(255, 110, 30), 20, 2)
			BK(par, side, "inner", 1.6, g.F + 0.02, z, 3.2, 0.2, 2.6, rgb(255, 110, 20), NE)
			local splash = sideFx(par, side, "inner", 1.6, g.F + 0.4, z, 2, 0.2, 3)
			emitter(splash, {tex = "spark", c1 = rgb(255, 220, 90), c2 = rgb(255, 80, 10), s = 0.4, s2 = 0, l1 = 0.4, l2 = 0.8, rate = 25, v1 = 6, v2 = 10, acc = Vector3.new(0, -35, 0), glow = 1, spread = 50})
		end
		-- lavafalls on the upper facades flow too
		for z = g.zmax - 30, g.zmin + 10, -55 do
			if math.abs(z - g.zc) > 26 then
				local f = sideFx(par, side, "outer", 1.2, g.roof - 1, z, 1, 0.4, 4)
				emitter(f, {tex = "fire", c1 = rgb(255, 200, 60), c2 = rgb(255, 70, 10), s = 2, s2 = 1, l1 = 1.4, l2 = 1.8, rate = 25, v1 = 3, v2 = 5, acc = Vector3.new(0, -20, 0), glow = 1, dir = Enum.NormalId.Bottom, spread = 4})
			end
		end
	end
	-- embers rising from the floor lava pools
	local p = src(par, Vector3.new(76, 0.2, g.len), Vector3.new(B.CX, g.F + 0.4, g.zc))
	emitter(p, {c1 = rgb(255, 180, 60), c2 = rgb(255, 60, 10), s = 0.25, s2 = 0, l1 = 3, l2 = 5, rate = 25, v1 = 3, v2 = 6, acc = Vector3.new(0, 1, 0), glow = 1, spread = 20})
end
B.Fx = FX

---------------------------------------------------------------- objects lying on the track (no collision, low)
-- each builder gets a base CFrame on the floor (random yaw) and places blocks relative to it
local function O(par, base, off, size, col, mat)
	return P(par, size, base * CFrame.new(off), col, mat)
end
local V = Vector3.new
local MID = {}

local function crateAt(par, b, s, col)
	col = col or rgb(170, 115, 55)
	local dk = col:Lerp(rgb(0, 0, 0), 0.45)
	O(par, b, V(0, s / 2, 0), V(s, s, s), col)
	O(par, b, V(0, s * 0.5, 0), V(s + 0.1, s * 0.16, s + 0.1), dk)
	O(par, b, V(0, s * 0.06, 0), V(s + 0.1, s * 0.12, s + 0.1), dk)
	O(par, b, V(0, s * 0.94, 0), V(s + 0.1, s * 0.12, s + 0.1), dk)
end
local function barrelAt(par, b, col)
	local dk = col:Lerp(rgb(0, 0, 0), 0.5)
	O(par, b, V(0, 2, 0), V(3, 4, 3), col)
	O(par, b, V(0, 0.9, 0), V(3.1, 0.5, 3.1), dk)
	O(par, b, V(0, 3.1, 0), V(3.1, 0.5, 3.1), dk)
end
local function tireStack(par, b, n)
	for k = 0, n - 1 do
		O(par, b, V(0, 0.6 + k * 1.2, 0), V(3.4, 1.1, 3.4), rgb(28, 28, 32))
		O(par, b, V(0, 0.6 + k * 1.2, 0), V(1.6, 1.15, 1.6), rgb(60, 60, 66))
	end
end
local function coneAt(par, b)
	O(par, b, V(0, 0.2, 0), V(2.2, 0.4, 2.2), rgb(240, 110, 30))
	O(par, b, V(0, 0.9, 0), V(1.5, 1, 1.5), rgb(255, 130, 40))
	O(par, b, V(0, 1.65, 0), V(1.1, 0.5, 1.1), rgb(245, 245, 245))
	O(par, b, V(0, 2.3, 0), V(0.7, 0.8, 0.7), rgb(255, 130, 40))
end
local function rockAt(par, b, rng, col)
	local s = rng:NextNumber(1.6, 3.4)
	O(par, b, V(0, s * 0.4, 0), V(s * 1.4, s * 0.8, s), col)
	O(par, b, V(s * 0.2, s * 0.95, 0.1), V(s * 0.8, s * 0.5, s * 0.7), col:Lerp(rgb(255, 255, 255), 0.08))
end
local function ropeCoil(par, b)
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		O(par, b, V(math.cos(a) * 1.4, 0.3, math.sin(a) * 1.4), V(0.7, 0.6, 0.7), rgb(200, 170, 110))
	end
	O(par, b, V(0, 0.85, 0), V(1.8, 0.5, 1.8), rgb(185, 155, 100))
end
local function pallet(par, b)
	for k = -1, 1 do O(par, b, V(0, 0.3, k * 1.6), V(5, 0.6, 0.8), rgb(160, 120, 70)) end
	for k = -2, 2 do O(par, b, V(k * 1.1, 0.75, 0), V(0.8, 0.3, 4.4), rgb(180, 140, 85)) end
end
local function dummy(par, b)
	O(par, b, V(0, 0.3, 0), V(3, 0.6, 3), rgb(70, 45, 30))
	O(par, b, V(0, 2.4, 0), V(0.6, 4, 0.6), rgb(110, 70, 40))
	O(par, b, V(0, 3.6, 0), V(2, 2.4, 1.4), rgb(210, 180, 100))
	O(par, b, V(0, 5.3, 0), V(1.3, 1.3, 1.3), rgb(220, 190, 110))
	O(par, b, V(0, 4.1, 0), V(4, 0.5, 0.5), rgb(110, 70, 40))
	O(par, b, V(0, 3.2, 0), V(2.1, 0.3, 1.5), rgb(200, 45, 35))
end
local function acAt(par, b)
	O(par, b, V(0, 1.4, 0), V(4, 2.8, 3), rgb(150, 155, 165))
	O(par, b, V(0, 1.4, -1.55), V(2.4, 2, 0.1), rgb(60, 60, 70))
	O(par, b, V(0, 1.4, -1.6), V(0.4, 2, 0.1), rgb(110, 110, 120))
end
local function spoolAt(par, b)
	O(par, b, V(0, 1.6, -1), V(3.2, 3.2, 0.4), rgb(150, 105, 60))
	O(par, b, V(0, 1.6, 1), V(3.2, 3.2, 0.4), rgb(150, 105, 60))
	O(par, b, V(0, 1.6, 0), V(2, 2, 1.6), rgb(30, 30, 34))
end
local function smallPine(par, b)
	O(par, b, V(0, 0.7, 0), V(0.8, 1.4, 0.8), rgb(90, 55, 35))
	for q, w in ipairs({2.8, 2, 1.2}) do
		O(par, b, V(0, 2.1 + (q - 1) * 1.4, 0), V(w, 1.4, w), rgb(36, 120, 70))
		O(par, b, V(0, 2.9 + (q - 1) * 1.4, 0), V(w - 0.4, 0.25, w - 0.4), rgb(240, 245, 255))
	end
end
local function crystal(par, b, rng)
	for k = 1, 3 do
		local h = rng:NextNumber(2, 5)
		O(par, b * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-20, 20))), V(rng:NextNumber(-1, 1), h / 2, rng:NextNumber(-1, 1)), V(0.9, h, 0.9), rgb(70, 35, 110))
	end
	O(par, b, V(0, 0.15, 0), V(2.8, 0.3, 2.8), rgb(255, 110, 20), NE)
end
local function fruitCrate(par, b, rng)
	O(par, b, V(0, 0.8, 0), V(3, 1.6, 2.2), rgb(170, 130, 70))
	local fruit = {rgb(255, 140, 40), rgb(230, 40, 40), rgb(250, 220, 60), rgb(120, 200, 70)}
	local f = fruit[rng:NextInteger(1, 4)]
	for a = -1, 1 do for c = 0, 1 do O(par, b, V(a * 0.9, 1.9, c * 0.9 - 0.45), V(0.8, 0.8, 0.8), f) end end
end
local function stool(par, b)
	for _, o in ipairs({{-0.7, -0.7}, {0.7, -0.7}, {-0.7, 0.7}, {0.7, 0.7}}) do O(par, b, V(o[1], 0.9, o[2]), V(0.3, 1.8, 0.3), rgb(110, 60, 35)) end
	O(par, b, V(0, 1.9, 0), V(2, 0.3, 2), rgb(200, 60, 40))
end
local function trashBag(par, b, rng)
	O(par, b, V(0, 0.9, 0), V(2.4, 1.8, 2), rgb(25, 25, 30))
	O(par, b, V(0, 2, 0), V(0.8, 0.6, 0.8), rgb(35, 35, 40))
	if rng:NextNumber() < 0.5 then O(par, b, V(1.9, 0.7, 0.4), V(1.8, 1.4, 1.6), rgb(30, 30, 36)) end
end
local function box(par, b, rng)
	local s = rng:NextNumber(1.6, 2.6)
	O(par, b, V(0, s / 2, 0), V(s * 1.3, s, s), rgb(190, 150, 95))
	O(par, b, V(0, s + 0.02, 0), V(0.4, 0.05, s), rgb(220, 200, 150))
end
local function drum(par, b)
	O(par, b, V(0, 1.5, 0), V(2.6, 2.6, 2.6), rgb(150, 60, 35))
	O(par, b, V(0, 2.85, 0), V(2.4, 0.2, 2.4), rgb(235, 220, 190))
	O(par, b, V(0, 0.2, 0), V(2.8, 0.4, 2.8), rgb(60, 32, 20))
end
local function matStack(par, b)
	for k = 0, 2 do O(par, b, V(0, 0.25 + k * 0.5, 0), V(4, 0.5, 6), k % 2 == 0 and rgb(196, 186, 122) or rgb(60, 110, 60)) end
end
local function snowPile(par, b, rng)
	O(par, b, V(0, 0.5, 0), V(4, 1, 3), rgb(240, 245, 255))
	O(par, b, V(0.3, 1.2, 0), V(2.4, 0.8, 2), rgb(250, 252, 255))
end
local function lavaRock(par, b, rng)
	rockAt(par, b, rng, rgb(45, 34, 32))
	O(par, b, V(0, 0.05, 0), V(3.6, 0.1, 3.2), rgb(255, 100, 15), NE)
end

MID[1] = {function(p, b, r) trashBag(p, b, r) end, function(p, b, r) tireStack(p, b, r:NextInteger(1, 3)) end, coneAt, box, function(p, b, r) crateAt(p, b, 3) end}
MID[2] = {function(p, b, r) crateAt(p, b, r:NextNumber(2.5, 3.5)) end, function(p, b, r) barrelAt(p, b, ({rgb(40, 90, 160), rgb(190, 60, 40), rgb(60, 140, 80)})[r:NextInteger(1, 3)]) end, ropeCoil, pallet}
MID[3] = {fruitCrate, stool, box, function(p, b, r) crateAt(p, b, 2.4, rgb(150, 90, 50)) end}
MID[4] = {dummy, drum, matStack}
MID[5] = {acAt, spoolAt, coneAt, function(p, b, r) barrelAt(p, b, rgb(60, 60, 70)) end}
MID[6] = {function(p, b, r) rockAt(p, b, r, rgb(130, 130, 142)) end, function(p, b, r) snowBush(p, b, r:NextNumber(0.6, 0.9), r) end, snowPile}
MID[7] = {lavaRock, crystal, function(p, b, r) rockAt(p, b, r, rgb(50, 38, 36)) end}

-- The wall caps (GrassTop unions) collide as a Box whose top is ~4 studs above their visible shape:
-- hide them (collision kept) and show a flat slab exactly where the collision surface is.
local function capSlabs(g, par, th)
	for _, d in ipairs(g.folder.WallSegments:GetDescendants()) do
		if d:IsA("UnionOperation") and d.Name == "GrassTop" then
			d.Transparency = 1
			local inner = math.abs(d.Position.X - B.CX) < 72
			local s = P(par, Vector3.new(d.Size.X, 4, d.Size.Z), d.CFrame * CFrame.new(0, d.Size.Y / 2 - 2, 0), inner and th.cap or th.roofCap, SM, "Cap")
			s.CastShadow = true
		end
	end
end

---------------------------------------------------------------- cliffs: break the straight walls (stages 6 and 7)
local RELIEF = {
	[6] = {rock = {rgb(110, 112, 126), rgb(96, 98, 112), rgb(126, 128, 140)}, top = rgb(240, 245, 255), vein = nil,
		clearInner = function(g) return {} end,
		clearOuter = function(g) return {} end},
	[7] = {rock = {rgb(46, 36, 34), rgb(58, 44, 40), rgb(38, 30, 30)}, top = nil, vein = rgb(255, 100, 15),
		clearInner = function(g)
			local t = {}
			for z = g.zmax - 30, g.zmin + 15, -50 do table.insert(t, {z, 3.5}) end -- lavafalls run in crevices
			for z = g.zmax - 22, g.zmin + 10, -30 do table.insert(t, {z, 1.5}) end -- torches
			return t
		end,
		clearOuter = function(g)
			local t = {}
			for z = g.zmax - 30, g.zmin + 10, -55 do table.insert(t, {z, 5}) end -- facade lavafalls
			for z = g.zmax - 57, g.zmin + 30, -55 do table.insert(t, {z, 4.5}) end -- banners
			return t
		end},
}
local function clearAt(list, z)
	for _, c in ipairs(list) do
		if math.abs(z - c[1]) < c[2] then return true end
	end
	return false
end

local function cliffs(g, par, rng)
	local R = RELIEF[g.i]
	if not R then return end
	local function rock() return R.rock[rng:NextInteger(1, #R.rock)] end
	local clearIn, clearOut = R.clearInner(g), R.clearOuter(g)
	for _, side in ipairs({-1, 1}) do
		-- corridor walls: columns of rock of varying depth, ragged top edge
		local z = g.zmax
		while z > g.zmin + 0.5 do
			local w = math.min(rng:NextNumber(3, 7), z - g.zmin)
			local zc = z - w / 2
			if not clearAt(clearIn, zc) then
				local y = g.F
				local topY = g.wallTop + rng:NextNumber(-2, 5)
				while y < topY - 0.5 do
					local h = math.min(rng:NextNumber(4, 9), topY - y)
					local d = rng:NextNumber(0.6, 3)
					BK(par, side, "inner", d / 2 - 0.05, y, zc, d, h, w + 0.2, rock())
					y += h
				end
				if R.top and topY > g.wallTop then
					BK(par, side, "inner", 0.8, topY, zc, 1.8, 0.6, w + 0.3, R.top)
				end
				if R.vein and rng:NextNumber() < 0.25 then
					BK(par, side, "inner", rng:NextNumber(0.8, 2.6), g.F + rng:NextNumber(4, 30), zc, 0.3, rng:NextNumber(3, 8), 0.5, R.vein, NE)
				end
			end
			z -= w
		end
		-- upper level: stepped rock masses against the facades, rising above the roofs
		z = g.zmax - 2
		while z > g.zmin + 4 do
			local w = rng:NextNumber(8, 16)
			local zc = z - w / 2
			local nearSign = math.abs(zc - g.zc) < 23 + w / 2
			if not clearAt(clearOut, zc) then
				local peak = nearSign and (g.ledge + rng:NextNumber(2, 5)) or (g.roofCap + rng:NextNumber(-4, 30))
				local y = g.ledge
				local depth = rng:NextNumber(5, 8)
				local ww = w
				while y < peak - 0.5 do
					local h = math.min(rng:NextNumber(5, 10), peak - y)
					BK(par, side, "outer", depth / 2, y, zc + rng:NextNumber(-1, 1), depth, h, ww, rock())
					y += h
					depth = math.max(depth * rng:NextNumber(0.7, 0.9), 2)
					ww = math.max(ww * rng:NextNumber(0.7, 0.88), 3)
				end
				if R.top and peak > g.roof then
					BK(par, side, "outer", depth / 2, peak, zc, depth + 0.4, 1, ww + 0.6, R.top)
					BK(par, side, "outer", depth / 2, peak - 2.5, zc, depth + 0.2, 2.5, ww * 0.6, R.top)
				end
				if R.vein and peak > g.roof then
					BK(par, side, "outer", depth / 2, peak, zc, depth * 0.6, 0.4, ww * 0.5, R.vein, NE)
					BK(par, side, "outer", depth + 0.1, g.ledge + 4, zc, 0.3, peak - g.ledge - 6, 0.8, R.vein, NE)
				end
			end
			z -= w + rng:NextNumber(0, 6)
		end
	end
end

local function scatter(g, par, rng)
	local list = MID[g.i]
	if not list then return end
	local zStart = g.i == 1 and g.zmax - 18 or g.zmax - 4
	local z = zStart
	while z > g.zmin + 4 do
		local n = rng:NextInteger(1, 2)
		for k = 1, n do
			local x = rng:NextNumber(-78, -12)
			local zz = z + rng:NextNumber(-4, 4)
			local base = CFrame.new(x, g.F + 0.11, zz) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
			list[rng:NextInteger(1, #list)](par, base, rng)
		end
		z -= rng:NextNumber(12, 18)
	end
end

-- fill holes in the corridor walls / ledges so the ledge is a continuous surface at F+45
local function fillGaps(g, th)
	local old = g.folder:FindFirstChild("RetroFill")
	if old then old:Destroy() end
	local fill = Instance.new("Folder")
	fill.Name = "RetroFill"
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = {g.folder.WallSegments}
	local function solid(size, pos, col)
		local p = P(fill, size, pos, col, SM, "Fill")
		p.CanCollide = true
		p.CanQuery = true
		return p
	end
	for _, side in ipairs({-1, 1}) do
		local xc = side < 0 and (LO + LF) / 2 or (RO + RF) / 2
		local run
		local function flush()
			if not run then return end
			local z0, z1, base = run[1] + 1, run[2] - 1, run[3]
			local len = z0 - z1
			if len > 0.5 then
				local zc = (z0 + z1) / 2
				if base < g.wallTop - 0.5 then
					solid(Vector3.new(30, g.wallTop - g.F, len), Vector3.new(xc, (g.F + g.wallTop) / 2, zc), th.inner)
				end
				solid(Vector3.new(30, 4, len), Vector3.new(xc, g.wallTop + 2, zc), th.cap)
			end
			run = nil
		end
		for z = g.zmax - 0.5, g.zmin + 0.5, -1 do
			local r = workspace:Raycast(Vector3.new(xc, g.F + 150, z), Vector3.new(0, -200, 0), rp)
			local h = r and (r.Position.Y - g.F) or -99
			if h < 44.5 then
				if run then run[2] = z; run[3] = math.min(run[3], r and r.Position.Y or -99)
				else run = {z, z, r and r.Position.Y or -99} end
			else
				flush()
			end
		end
		flush()
	end
	fill.Parent = g.folder
	return #fill:GetChildren()
end

---------------------------------------------------------------- build
function B.BuildZone(i)
	local g = B.Geo(i)
	local th = T[i]
	local old = g.folder:FindFirstChild("RetroDecor")
	if old then old:Destroy() end
	restyle(g, th)
	fillGaps(g, th)
	local par = Instance.new("Folder")
	par.Name = "RetroDecor"
	floorPixels(g, par, th)
	for _, side in ipairs({-1, 1}) do
		th.wall(g, par, side)
		th.facade(g, par, side)
		th.props(g, par, side)
	end
	if TR[i] then TR[i](g, par, Random.new(i * 1000 + 3)) end
	if FX[i] then FX[i](g, par, Random.new(i * 2000 + 5)) end
	scatter(g, par, Random.new(i * 3000 + 9))
	cliffs(g, par, Random.new(i * 4000 + 11))
	capSlabs(g, par, th)
	trims(g, par, th)
	stageSigns(g, par, th)
	par.Parent = g.folder
	return #par:GetChildren()
end

function B.BuildEnd()
	local g = B.Geo(#Config.Zones)
	local old = workspace:FindFirstChild("RetroEndWall")
	if old then old:Destroy() end
	local par = Instance.new("Folder")
	par.Name = "RetroEndWall"
	par.Parent = workspace
	local function fxAt(part, o)
		local e = Instance.new("ParticleEmitter")
		e.Texture = o.tex
		e.Color = ColorSequence.new(o.c1, o.c2 or o.c1)
		e.Size = NumberSequence.new(o.s, o.s2)
		e.Lifetime = NumberRange.new(o.l1, o.l2)
		e.Rate = o.rate
		e.Speed = NumberRange.new(o.v1, o.v2)
		e.SpreadAngle = Vector2.new(o.spread or 10, o.spread or 10)
		e.Acceleration = o.acc or Vector3.zero
		e.LightEmission = o.glow or 0
		e.Transparency = NumberSequence.new(o.t0 or 0, 1)
		e.EmissionDirection = o.dir or Enum.NormalId.Top
		e.RotSpeed = NumberRange.new(-30, 30)
		e.Parent = part
		return e
	end
	local SMOKE, FIRE, SPARK = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/fire_main.dds", "rbxasset://textures/particles/sparkles_main.dds"
	local LAVA, LAVA2, CRUST = rgb(255, 100, 15), rgb(255, 190, 60), rgb(70, 30, 20)
	local X0, X1 = -220.35, 129.65          -- exactly the map width
	local zFront = g.zmin - 0.4             -- the rock starts right where the floor ends
	local roofTop = g.roofCap               -- the massif is at least as high as the outer walls

	-- invisible collider: nothing can pass the end of the track
	local wall = P(par, Vector3.new(X1 - X0, roofTop - g.F + 8, 4), Vector3.new((X0 + X1) / 2, (g.F - 4 + roofTop + 4) / 2, zFront - 6), rgb(30, 24, 24), SM, "EndWall")
	wall.Transparency = 1
	wall.CanCollide = true

	local rng = Random.new(999)
	local rocks = {}
	local function rockCol(t)
		local v = 36 + t * 18 + rng:NextNumber(-4, 4)
		return rgb(v + 8, v, v - 2)
	end
	local function R(size, cf, col)
		local p = P(par, size, cf, col)
		table.insert(rocks, p)
		return p
	end

	-- blocky but natural volcano: a heightfield of square rock columns (all from the floor, no overhang)
	-- with an irregular footprint, radial ridges, bumps, a jagged crater notched where the lava spills,
	-- a small parasitic cone, and a gully carved by the lava flow
	-- the volcano's foot overflows onto the end of the track (a half-circle over the corridor and its walls)
	local OVER = 42
	local vz = zFront - 149 + OVER
	local Rb, Hpeak = 150, 200
	local footZ = vz + Rb - 2
	local craterR = 15
	local rimH = Hpeak * (1 - craterR / Rb) ^ 1.15
	local xBottom = B.CX + 22
	local zStart = vz + craterR - 3
	local function pathX(zz)
		local u = math.clamp((zz - zStart) / (footZ - zStart), 0, 1)
		return B.CX + (xBottom - B.CX) * u ^ 1.2 + math.sin(u * 9) * 5 * (1 - u * 0.6)
	end
	local cone2 = {x = B.CX - 52, z = vz + 70, r = 30, h = 26}
	local function heightAt(x, zz)
		local dx, dz = x - B.CX, zz - vz
		local d = math.sqrt(dx * dx + dz * dz)
		local a = math.atan2(dx, dz)
		local Rm = Rb * (1 + 0.12 * math.noise(math.cos(a) * 1.6, math.sin(a) * 1.6, 3.1))
		local f = math.max(0, 1 - d / Rm)
		local h = Hpeak * f ^ 1.15
		h += 12 * math.noise(a * 3.2, 1.7) * f                       -- radial ridges / valleys
		h += 7 * math.noise(x * 0.045, zz * 0.045, 5.5) * math.min(1, f * 3) -- bumps
		-- crater with a jagged rim, notched toward the track where the lava spills out
		local rimR = craterR + 3 * math.noise(a * 2.5, 8.8)
		if d < rimR + 4 then
			local notch = math.abs(a) < 0.35 and 9 or 0
			local rim = rimH + 3 * math.noise(a * 4, 2.2) - notch
			if d < rimR then
				h = rim - (rimR - d) * 1.6
			else
				h = math.max(h, rim - (d - rimR) * 2)
			end
		end
		-- parasitic cone on the flank
		local d2 = math.sqrt((x - cone2.x) ^ 2 + (zz - cone2.z) ^ 2)
		if d2 < cone2.r then
			h = math.max(h, Hpeak * math.max(0, 1 - d / Rm) ^ 1.15 + cone2.h * (1 - d2 / cone2.r) ^ 1.4)
		end
		-- gully carved by the lava
		if zz > zStart then
			local gx = math.abs(x - pathX(zz))
			if gx < 6 then h -= 3.5 * (1 - gx / 6) end
		end
		return h
	end
	local C = 5
	local nx = math.ceil((X1 - X0) / C)
	local cw = (X1 - X0) / nx
	local zBack = vz - Rb * 1.15
	local count = 0
	for ix = 0, nx - 1 do
		local xc = X0 + (ix + 0.5) * cw
		local gridTop = zFront + math.ceil((footZ + 20 - zFront) / C) * C -- grid aligned on zFront (lava riser snapping)
		local iz = 0
		while true do
			local zc = gridTop - (iz + 0.5) * C
			if zc < zBack then break end
			local h = heightAt(xc, zc)
			if h > 0.4 then
				local t = math.clamp(h / Hpeak, 0, 1)
				local v = 34 + t * 22 + 8 * math.noise(xc * 0.08, zc * 0.08, 7.7)
				local col = rgb(v + 8, v, v - 2)
				local dCr = math.sqrt((xc - B.CX) ^ 2 + (zc - vz) ^ 2)
				if dCr < craterR + 14 then col = col:Lerp(rgb(120, 45, 28), 0.45 * (1 - dCr / (craterR + 14))) end
				if zc > zStart and math.abs(xc - pathX(zc)) < 9 then col = col:Lerp(rgb(95, 35, 22), 0.3) end -- heat-stained gully
				if t > 0.75 and math.noise(xc * 0.2, zc * 0.2, 1.1) > 0.25 then col = col:Lerp(rgb(110, 105, 100), 0.35) end -- ash
				R(Vector3.new(cw + 0.04, h + 4, C + 0.04), Vector3.new(xc, g.F - 4 + (h + 4) / 2, zc), col)
				count += 1
			end
			iz += 1
		end
		if ix % 6 == 5 then task.wait() end
	end
	local peak = g.F + rimH
	-- lava lake in the crater
	local lake = P(par, Vector3.new(craterR * 1.5, 1, craterR * 1.5), Vector3.new(B.CX, g.F + rimH - craterR * 1.1, vz), LAVA, NE, "Crater")
	light(lake, rgb(255, 120, 40), 60, 4)
	fxAt(lake, {tex = SMOKE, c1 = rgb(80, 70, 70), c2 = rgb(35, 30, 30), s = 14, s2 = 40, l1 = 8, l2 = 12, rate = 8, v1 = 12, v2 = 18, spread = 12, t0 = 0.25, acc = Vector3.new(2, 0, 0)})
	fxAt(lake, {tex = SPARK, c1 = rgb(255, 200, 80), c2 = rgb(255, 60, 10), s = 1.2, s2 = 0, l1 = 2, l2 = 3.5, rate = 30, v1 = 28, v2 = 42, spread = 25, glow = 1, acc = Vector3.new(0, -25, 0)})
	fxAt(lake, {tex = FIRE, c1 = rgb(255, 180, 60), c2 = rgb(255, 60, 10), s = 6, s2 = 0, l1 = 0.8, l2 = 1.4, rate = 25, v1 = 3, v2 = 6, spread = 30, glow = 1})
	-- ground probe on the rock surface
	for _, p in ipairs(rocks) do p.CanQuery = true end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = rocks
	local function groundAt(x, zz)
		local hit = workspace:Raycast(Vector3.new(x, g.F + 400, zz), Vector3.new(0, -500, 0), rp)
		return hit and hit.Position.Y or g.F
	end
	-- realistic lava: width that breathes, hot-to-cool colour gradient, ragged crust banks,
	-- floating crust plates, and a scrolling fire texture (Beam) so it visibly flows
	local HOT, MIDC, COOL = rgb(255, 225, 120), rgb(255, 120, 20), rgb(190, 40, 10)
	local function lavaCol(t) -- t = 0 at the crater, 1 at the end of the river
		if t < 0.5 then return HOT:Lerp(MIDC, t / 0.5) end
		return MIDC:Lerp(COOL, (t - 0.5) / 0.5)
	end
	local lrng = Random.new(31337)
	local beamHolder = P(par, Vector3.new(1, 1, 1), Vector3.new(B.CX, g.F, zFront + 5), rgb(0, 0, 0), SM, "LavaBeams")
	beamHolder.Transparency = 1
	local lastAtt
	local function beamPoint(pos, normal, side, w, t, reset)
		local att = Instance.new("Attachment")
		att.WorldCFrame = CFrame.fromMatrix(pos + normal * 0.35, normal, side)
		att.Parent = beamHolder
		if lastAtt and not reset then
			for layer = 1, 2 do
				local bm = Instance.new("Beam")
				bm.Attachment0 = lastAtt.att
				bm.Attachment1 = att
				bm.FaceCamera = false
				bm.Width0 = lastAtt.w * (layer == 1 and 0.9 or 0.45)
				bm.Width1 = w * (layer == 1 and 0.9 or 0.45)
				bm.Texture = FIRE
				bm.TextureMode = Enum.TextureMode.Wrap
				bm.TextureLength = layer == 1 and 7 or 4
				bm.TextureSpeed = layer == 1 and 0.55 or 0.9
				bm.LightEmission = 1
				bm.LightInfluence = 0
				bm.Brightness = 3
				bm.Color = ColorSequence.new(lavaCol(lastAtt.t):Lerp(rgb(255, 255, 200), layer == 2 and 0.4 or 0), lavaCol(t):Lerp(rgb(255, 255, 200), layer == 2 and 0.4 or 0))
				bm.Transparency = NumberSequence.new(layer == 1 and 0.15 or 0.35)
				bm.ZOffset = layer * 0.05
				bm.Segments = 2
				bm.Parent = beamHolder
			end
		end
		lastAtt = {att = att, w = w, t = t}
	end
	-- one stretch of lava: centre, local axes (normal = up out of the surface, dir = downstream), length
	local function lavaPiece(center, normal, dir, w, len, t)
		local side = dir:Cross(normal).Unit
		local fwd = normal:Cross(side).Unit
		local cf = CFrame.fromMatrix(center, side, normal, -fwd)
		local col = lavaCol(t)
		P(par, Vector3.new(w + 1.2, 0.2, len), cf * CFrame.new(0, -0.08, 0), col:Lerp(CRUST, 0.75)) -- dark bed
		P(par, Vector3.new(w, 0.3, len), cf, col, NE)
		P(par, Vector3.new(w * lrng:NextNumber(0.25, 0.4), 0.34, len), cf * CFrame.new(lrng:NextNumber(-w * 0.15, w * 0.15), 0, 0), col:Lerp(HOT, 0.55), NE)
		-- ragged cooled banks
		for _, sgn in ipairs({-1, 1}) do
			local n = lrng:NextInteger(1, 2)
			for k = 1, n do
				local cw, cl = lrng:NextNumber(0.8, 2), lrng:NextNumber(len * 0.35, len * 0.9)
				P(par, Vector3.new(cw, lrng:NextNumber(0.35, 0.75), cl), cf * CFrame.new(sgn * (w / 2 + cw / 2 - lrng:NextNumber(0.2, 0.7)), 0.1, lrng:NextNumber(-len / 3, len / 3)), CRUST:Lerp(rgb(20, 14, 12), lrng:NextNumber()))
			end
		end
		-- crust plates drifting on the surface, more of them as the lava cools
		if lrng:NextNumber() < 0.15 + t * 0.4 then
			local ps = lrng:NextNumber(0.8, 2.2)
			P(par, Vector3.new(ps, 0.25, ps * lrng:NextNumber(0.7, 1.4)), cf * CFrame.new(lrng:NextNumber(-w / 4, w / 4), 0.2, lrng:NextNumber(-len / 3, len / 3)) * CFrame.Angles(0, lrng:NextNumber(0, 3), 0), rgb(40, 22, 16))
		end
		return side
	end
	-- lava flow: spills through the crater notch and runs down the gully, hugging every tread and riser
	local samples = {}
	local zz = zStart
	while zz <= footZ + 18 do
		local x = pathX(zz)
		table.insert(samples, Vector3.new(x, math.max(groundAt(x, zz), g.F), zz))
		if zz > zFront and samples[#samples].Y <= g.F + 0.2 then break end
		zz += 0.6
	end
	local lavaEnd = samples[#samples]
	local slopeLen = 0
	for i = 2, #samples do slopeLen += (samples[i] - samples[i - 1]).Magnitude end
	local totalLen = slopeLen + 30 + 20
	local travelled = 0
	local function widthAt(i) return (4 + 3 * (i / #samples)) * (0.8 + 0.45 * (math.noise(i * 0.05, 3.3) + 0.5)) end
	for i = 1, #samples do
		local p = samples[i]
		local t = travelled / totalLen
		local w = widthAt(i)
		local col = lavaCol(t)
		local cf = CFrame.new(p)
		P(par, Vector3.new(w + 1.2, 0.2, 0.75), cf * CFrame.new(0, 0.1, 0), col:Lerp(CRUST, 0.75))
		P(par, Vector3.new(w, 0.3, 0.75), cf * CFrame.new(0, 0.2, 0), col, NE)
		P(par, Vector3.new(w * 0.32, 0.34, 0.75), cf * CFrame.new(math.noise(i * 0.1, 5) * w * 0.25, 0.22, 0), col:Lerp(HOT, 0.55), NE)
		if i > 1 then
			local q = samples[i - 1]
			local drop = q.Y - p.Y
			if drop > 0.25 then
				local zr = zFront - math.floor((zFront - (q.Z + p.Z) / 2) / C + 0.5) * C
				local rc = CFrame.new((q.X + p.X) / 2, p.Y + drop / 2 + 0.2, zr + 0.25)
				P(par, Vector3.new(w + 1.2, drop + 0.4, 0.2), rc * CFrame.new(0, 0, -0.1), col:Lerp(CRUST, 0.75))
				P(par, Vector3.new(w, drop + 0.4, 0.3), rc, col, NE)
				P(par, Vector3.new(w * 0.32, drop + 0.4, 0.34), rc, col:Lerp(HOT, 0.55), NE)
			end
			travelled += (p - q).Magnitude
		end
		if i % 3 == 0 then
			for _, sgn in ipairs({-1, 1}) do
				local cw2 = lrng:NextNumber(0.8, 1.8)
				P(par, Vector3.new(cw2, lrng:NextNumber(0.35, 0.7), lrng:NextNumber(1, 2.2)), cf * CFrame.new(sgn * (w / 2 + cw2 / 2 - 0.4), 0.25, 0), CRUST:Lerp(rgb(20, 14, 12), lrng:NextNumber()))
			end
		end
		if lrng:NextNumber() < 0.05 + t * 0.15 then
			local ps = lrng:NextNumber(0.6, 1.6)
			P(par, Vector3.new(ps, 0.2, ps), cf * CFrame.new(lrng:NextNumber(-w / 4, w / 4), 0.4, 0) * CFrame.Angles(0, lrng:NextNumber(0, 3), 0), rgb(40, 22, 16))
		end
		if i % 4 == 1 or i == #samples then
			beamPoint(p + Vector3.new(0, 0.3, 0), Vector3.yAxis, Vector3.xAxis, w, t, i == 1)
		end
	end
	-- glow along the slope
	for i = 1, #samples, 30 do
		local e = P(par, Vector3.new(2, 0.2, 2), samples[i] + Vector3.new(0, 1, 0), LAVA)
		e.Transparency = 1
		light(e, rgb(255, 110, 30), 24, 2)
		fxAt(e, {tex = FIRE, c1 = rgb(255, 190, 60), c2 = rgb(220, 50, 10), s = 2, s2 = 0, l1 = 0.6, l2 = 1.2, rate = 10, v1 = 1, v2 = 3, glow = 1, spread = 20})
	end
	travelled = slopeLen
	for _, p in ipairs(rocks) do p.CanQuery = false end

	-- lava river on the track, winding back into the arena, with side rivulets, ending in a pool
	local pos = Vector3.new(lavaEnd.X, g.F + 0.22, lavaEnd.Z)
	local riverLen, seg = 30, 3
	local nSeg = riverLen / seg
	local prev = pos
	local branchAt = {[5] = -1, [10] = 1}
	for k = 1, nSeg do
		local u = k / nSeg
		local nx = math.clamp(pos.X - 14 * u + math.sin(u * 5) * 5, -72, -18)
		local nxt = Vector3.new(nx, g.F + 0.22, pos.Z + k * seg)
		local dir = (nxt - prev).Unit
		local t = (travelled + k * seg) / totalLen
		local w = (7.5 - u * 2.5) * (0.8 + 0.45 * (math.noise(u * 9, 7.7) + 0.5))
		local side = lavaPiece((prev + nxt) / 2, Vector3.yAxis, dir, w, (nxt - prev).Magnitude + 0.5, t)
		beamPoint(prev, Vector3.yAxis, side, w, t, k == 1)
		if k % 6 == 0 then
			local e = P(par, Vector3.new(w, 0.2, seg), CFrame.lookAt((prev + nxt) / 2 + Vector3.new(0, 0.3, 0), nxt + Vector3.new(0, 0.3, 0)), LAVA)
			e.Transparency = 1
			fxAt(e, {tex = FIRE, c1 = lavaCol(t), c2 = rgb(200, 40, 10), s = 1.4, s2 = 0, l1 = 0.6, l2 = 1.1, rate = 12, v1 = 1, v2 = 3, glow = 1, spread = 20})
			fxAt(e, {tex = SPARK, c1 = rgb(255, 200, 80), c2 = rgb(255, 60, 10), s = 0.3, s2 = 0, l1 = 2, l2 = 3.5, rate = 5, v1 = 2, v2 = 5, glow = 1, spread = 25})
			if k % 12 == 0 then light(e, rgb(255, 110, 30), 22, 2) end
		end
		-- a thin rivulet splits off and dies out
		if branchAt[k] then
			local bdir = (CFrame.fromAxisAngle(Vector3.yAxis, math.rad(40 * branchAt[k])) * dir)
			local bp = nxt
			for j = 1, 5 do
				local bw = w * 0.45 * (1 - j / 6)
				local bn = bp + bdir * 2.5 + Vector3.new(lrng:NextNumber(-0.4, 0.4), 0, 0)
				bn = Vector3.new(math.clamp(bn.X, -80, -10), bn.Y, bn.Z)
				lavaPiece((bp + bn) / 2, Vector3.yAxis, (bn - bp).Unit, bw, 2.8, math.min(t + 0.15, 1))
				bp = bn
			end
		end
		prev = nxt
	end
	beamPoint(prev, Vector3.yAxis, Vector3.xAxis, 4, 1)
	-- big blocky lava pool at the foot of the volcano: ragged pixel edge, crusted rim, hot centre, plates
	local rrng = Random.new(777)
	local pc = Vector3.new(math.clamp(prev.X - 4, -66, -24), g.F, prev.Z + 8)
	local RX, RZ = 15, 10
	for ax = -RX, RX, 1.5 do for bz = -RZ, RZ, 1.5 do
		local r = (ax / RX) ^ 2 + (bz / RZ) ^ 2 + math.noise(ax * 0.18, bz * 0.18, 2.2) * 0.35
		if r <= 1 then
			local x = math.clamp(pc.X + ax, -84, -6.5)
			local edge = r > 0.8
			local col = edge and rgb(45, 24, 18):Lerp(rgb(25, 16, 14), rrng:NextNumber()) or lavaCol(math.clamp(0.7 + r * 0.3, 0, 1)):Lerp(HOT, math.max(0, 0.45 - r))
			P(par, Vector3.new(1.55, edge and 0.45 or 0.3, 1.55), Vector3.new(x, g.F + (edge and 0.25 or 0.2), pc.Z + bz), col, edge and SM or NE)
			if not edge and rrng:NextNumber() < 0.07 then
				local ps = rrng:NextNumber(1, 2.6)
				P(par, Vector3.new(ps, 0.25, ps * rrng:NextNumber(0.6, 1.2)), CFrame.new(x, g.F + 0.42, pc.Z + bz) * CFrame.Angles(0, rrng:NextNumber(0, 3), 0), rgb(40, 22, 16))
			end
		end
	end end
	local glow = P(par, Vector3.new(RX * 2, 0.2, RZ * 2), pc + Vector3.new(0, 0.6, 0), LAVA)
	glow.Transparency = 1
	light(glow, rgb(255, 110, 30), 36, 3)
	fxAt(glow, {tex = FIRE, c1 = rgb(255, 180, 60), c2 = rgb(220, 50, 10), s = 2, s2 = 0, l1 = 0.6, l2 = 1.2, rate = 30, v1 = 1, v2 = 3, glow = 1, spread = 25})
	fxAt(glow, {tex = SPARK, c1 = rgb(255, 210, 90), c2 = rgb(255, 60, 10), s = 0.35, s2 = 0, l1 = 2, l2 = 4, rate = 12, v1 = 3, v2 = 7, glow = 1, spread = 30})
	fxAt(glow, {tex = SMOKE, c1 = rgb(90, 80, 80), c2 = rgb(40, 35, 35), s = 3, s2 = 9, l1 = 3, l2 = 5, rate = 3, v1 = 2, v2 = 4, t0 = 0.5, spread = 20})
	for _, p in ipairs(rocks) do p.CanQuery = false end
	return #par:GetChildren()
end

---------------------------------------------------------------- lobby, bases, shops, VIP
-- flat pixel look: no tiled textures, flat materials, arcade font on world signs
function B.RetroPass(roots)
	local n = 0
	for _, root in ipairs(roots) do
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("Texture") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				if d.Material ~= NE and d.Material ~= Enum.Material.Glass and d.Material ~= Enum.Material.ForceField then
					d.Material = SM
				end
				if d:IsA("UnionOperation") then d.UsePartColor = true end
				n += 1
			elseif (d:IsA("TextLabel") or d:IsA("TextButton")) and d:FindFirstAncestorWhichIsA("SurfaceGui") then
				d.Font = Enum.Font.Arcade
			end
		end
	end
	return n
end

local function cabinet(par, pos, facing, col)
	-- facing: unit vector the screen looks toward
	local cf = CFrame.lookAt(pos, pos + facing)
	local function box(off, size, c, mat)
		return P(par, size, cf * CFrame.new(off), c, mat)
	end
	local dk = rgb(20, 20, 28)
	box(Vector3.new(0, 3, 0), Vector3.new(4, 6, 3.6), dk)
	box(Vector3.new(0, 7.5, 0.6), Vector3.new(4, 3, 2.4), dk)
	box(Vector3.new(0, 9.6, 0.4), Vector3.new(4, 1.2, 2.8), col, NE)
	box(Vector3.new(-2.05, 5, 0), Vector3.new(0.15, 10.4, 3.8), col)
	box(Vector3.new(2.05, 5, 0), Vector3.new(0.15, 10.4, 3.8), col)
	local scr = box(Vector3.new(0, 7.4, -0.65), Vector3.new(3.2, 2.4, 0.1), rgb(40, 200, 255), NE)
	light(scr, rgb(80, 200, 255), 10, 1)
	box(Vector3.new(0, 5.6, -1.4), Vector3.new(3.6, 0.6, 1.6), rgb(50, 50, 64))
	box(Vector3.new(-0.8, 6.1, -1.5), Vector3.new(0.3, 0.6, 0.3), rgb(30, 30, 30))
	box(Vector3.new(-0.8, 6.5, -1.5), Vector3.new(0.6, 0.4, 0.6), rgb(230, 40, 40))
	for k = 0, 2 do box(Vector3.new(0.4 + k * 0.55, 6, -1.6), Vector3.new(0.4, 0.2, 0.4), ({rgb(255, 210, 40), rgb(60, 200, 90), rgb(60, 140, 255)})[k + 1], NE) end
end

function B.BuildLobby()
	local old = workspace:FindFirstChild("RetroLobby")
	if old then old:Destroy() end
	local par = Instance.new("Folder")
	par.Name = "RetroLobby"
	local lobby = MAP.Lobby
	local floor = lobby.Grass
	for _, c in ipairs(floor:GetChildren()) do if c:IsA("Texture") or c:IsA("Decal") then c:Destroy() end end
	floor.Material = SM
	floor.Color = rgb(34, 30, 58)
	local top = floor.Position.Y + floor.Size.Y / 2
	local x0, z0 = floor.Position.X - floor.Size.X / 2, floor.Position.Z - floor.Size.Z / 2
	local t = 10
	for a = 0, math.floor(floor.Size.X / t) - 1 do
		for b = 0, math.floor(floor.Size.Z / t) - 1 do
			local x, z = x0 + (a + 0.5) * t, z0 + (b + 0.5) * t
			local onCarpet = math.abs(x - B.CX) < 9 and z < 1476
			if (a + b) % 2 == 0 and not onCarpet then
				P(par, Vector3.new(t - 0.3, 0.1, t - 0.3), Vector3.new(x, top + 0.05, z), rgb(48, 42, 82))
			end
		end
	end
	-- walls: flat dark with neon trims
	for _, w in ipairs(lobby.Walls:GetChildren()) do
		if w:IsA("BasePart") then
			for _, c in ipairs(w:GetChildren()) do if c:IsA("Texture") or c:IsA("Decal") then c:Destroy() end end
			w.Material = SM
			w.Color = rgb(40, 34, 66)
		end
	end
	local back = workspace.DecorLobby:FindFirstChild("MurFond")
	if back then
		for _, c in ipairs(back:GetChildren()) do if c:IsA("Texture") or c:IsA("Decal") then c:Destroy() end end
		back.Material = SM
		back.Color = rgb(40, 34, 66)
		-- pixel crowd silhouettes along the back wall top
		local rng = Random.new(77)
		local zf = back.Position.Z - back.Size.Z / 2 - 0.2
		local ytop = back.Position.Y + back.Size.Y / 2
		for x = back.Position.X - back.Size.X / 2 + 2, back.Position.X + back.Size.X / 2 - 2, 3 do
			local h = rng:NextInteger(3, 5)
			local c = ({rgb(70, 60, 110), rgb(85, 70, 130), rgb(60, 52, 96)})[rng:NextInteger(1, 3)]
			P(par, Vector3.new(2.4, h, 0.3), Vector3.new(x, ytop - 3.5 + h / 2, zf), c)
			P(par, Vector3.new(1.6, 1.6, 0.3), Vector3.new(x, ytop - 3.5 + h + 0.9, zf), c)
		end
		P(par, Vector3.new(back.Size.X, 0.8, 0.3), Vector3.new(back.Position.X, ytop - 4.2, zf - 0.1), rgb(255, 60, 200), NE)
		P(par, Vector3.new(back.Size.X, 0.8, 0.3), Vector3.new(back.Position.X, back.Position.Y - back.Size.Y / 2 + 0.6, zf - 0.1), rgb(60, 230, 255), NE)
	end
	-- big arcade title over the corridor entrance (front wall, facing the lobby)
	local s = P(par, Vector3.new(80, 14, 0.6), Vector3.new(B.CX, 127.6, 1384.4), rgb(16, 14, 30), SM, "Sign")
	P(par, Vector3.new(81.6, 15.6, 0.4), Vector3.new(B.CX, 127.6, 1384.1), rgb(255, 60, 200), NE)
	P(par, Vector3.new(81.6, 15.6, 1.2), Vector3.new(B.CX, 127.6, 1383.3), rgb(24, 20, 40))
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 20
	g.LightInfluence = 0
	g.Parent = s
	local function line(txt, y, h, col)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(0.94, h)
		l.Position = UDim2.fromScale(0.03, y)
		l.Font = Enum.Font.Arcade
		l.TextScaled = true
		l.Text = txt
		l.TextColor3 = col
		l.TextStrokeTransparency = 0
		l.TextStrokeColor3 = rgb(10, 10, 16)
		l.Parent = g
	end
	line("ROUND 1", 0.06, 0.3, rgb(255, 230, 90))
	line("PUNCH!", 0.36, 0.6, rgb(255, 255, 255))
	-- arcade cabinets on both lobby sides
	local cols = {rgb(255, 60, 200), rgb(60, 230, 255), rgb(255, 210, 40)}
	for k = 0, 2 do
		cabinet(par, Vector3.new(-166, top, 1398 + k * 6), Vector3.new(1, 0, 0), cols[k + 1])
		cabinet(par, Vector3.new(75.5, top, 1396 + k * 6), Vector3.new(-1, 0, 0), cols[3 - k])
	end
	par.Parent = workspace
	return #par:GetChildren()
end

return B

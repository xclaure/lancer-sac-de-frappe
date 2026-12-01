--[[ ZoneProps : gros décors au sol, intégrés le long des murs (style blocs à plots), centre de la piste dégagé.
	Build(zoneIndex, zoneFolder) -> <zone>.GroundProps ]]
local S = require(game:GetService("ServerStorage").MapStyler:Clone())
local M = {}
local C3, V, CF = Color3.fromRGB, Vector3.new, CFrame.new
local SP = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon

-- b(size, pos, color, [mat], [rotY deg]) ; pos = centre relatif au pied du décor (y = 0 au sol), x vers le CENTRE du couloir
local function b(sx, sy, sz, x, y, z, col, mat, ry) return {V(sx, sy, sz), V(x, y, z), col, mat or SP, ry or 0} end

local function tree(trunk, leaves, h)
	h = h or 9
	return {
		b(1.6, h, 1.6, 0, h/2, 0, trunk),
		b(8, 3, 8, 0, h + 0.5, 0, leaves), b(6, 2.5, 6, 0, h + 3.2, 0, leaves),
		b(3.5, 2, 3.5, 0, h + 5.4, 0, leaves),
	}
end
local function crates(c1, c2)
	return { b(4, 4, 4, 0, 2, 0, c1), b(4, 4, 4, 0.3, 2, 4.2, c2, nil, 8), b(3.6, 3.6, 3.6, 0.2, 5.8, 2, c1, nil, -12) }
end
local function rockPile(c1, c2, s)
	s = s or 1
	return { b(6*s, 3.5*s, 5*s, 0, 1.75*s, 0, c1, nil, 10), b(4*s, 3*s, 4*s, 1.5*s, 1.5*s, 3.5*s, c2, nil, -20), b(3*s, 2.4*s, 3*s, 0, 4.3*s, 0.5*s, c2, nil, 30) }
end

M.CATALOG = {
	[1] = { -- Back Alley
		function() return { b(4, 4, 9, 0, 2, 0, C3(60,150,90)), b(4.4, 0.6, 9.4, 0, 4.3, 0, C3(40,110,64)), b(0.6, 1.2, 1.2, 2.2, 2.6, -2.5, C3(30,30,36)), b(0.6, 1.2, 1.2, 2.2, 2.6, 2.5, C3(30,30,36)) } end, -- benne
		function() return crates(C3(200,150,90), C3(176,126,72)) end,
		function() return { b(2, 0.6, 2, 0, 0.3, 0, C3(200,40,40)), b(1.4, 3, 1.4, 0, 1.9, 0, C3(230,50,50)), b(2.2, 0.6, 0.8, 0, 2.6, 0, C3(230,50,50)), b(1.6, 0.8, 1.6, 0, 3.8, 0, C3(250,200,60)) } end, -- borne incendie
		function() return { b(3, 3, 3, 0, 1.5, 0, C3(60,110,220)), b(3, 3, 3, 0, 1.5, 3.4, C3(60,110,220)), b(3, 3, 3, 0, 4.5, 1.7, C3(240,190,50)) } end, -- barils
	},
	[2] = { -- Harbor Docks
		function() return crates(C3(214,170,110), C3(70,140,200)) end,
		function() return { b(2.4, 3, 2.4, 0, 1.5, 0, C3(40,44,56)), b(3.2, 0.8, 3.2, 0, 3.4, 0, C3(40,44,56)) } end, -- bitte d'amarrage
		function() return { b(5, 1, 5, 0, 0.5, 0, C3(230,60,60)), b(3, 1.02, 3, 0, 0.52, 0, C3(245,245,245)), b(5.2, 0.4, 1, 0, 1.1, 0, C3(245,245,245)), b(1, 0.4, 5.2, 0, 1.1, 0, C3(245,245,245)) } end, -- bouée
		function() return { b(3, 3, 3, 0, 1.5, 0, C3(220,120,40)), b(3, 3, 3, 0, 1.5, 3.4, C3(60,170,190)), b(3, 3, 3, 0, 4.5, 1.7, C3(220,120,40)) } end, -- barils
		function() return { b(2, 7, 2, 0, 3.5, 0, C3(150,104,60)), b(2, 5, 2, 0.2, 2.5, 2.4, C3(170,120,70)), b(2, 6, 2, -0.2, 3, -2.4, C3(140,96,56)) } end, -- pilotis
	},
	[3] = { -- Night Market
		function() return { b(1, 9, 1, 0, 4.5, 0, C3(60,40,30)), b(3, 3.6, 3, 1.4, 7.4, 0, C3(230,50,50)), b(3.2, 0.5, 3.2, 1.4, 9.4, 0, C3(250,200,60)), b(2, 2, 2, 1.4, 7.4, 0, C3(255,210,90), NEON) } end, -- lanterne
		function() return { b(4, 4, 4, 0, 2, 0, C3(230,70,90)), b(4.2, 0.8, 4.2, 0, 4.2, 0, C3(250,210,70)), b(3, 3, 3, 0.2, 1.5, 4.2, C3(90,180,230)), b(3.2, 0.6, 3.2, 0.2, 3.2, 4.2, C3(250,210,70)), b(2.4, 2.4, 2.4, 0, 5.8, 0.6, C3(140,220,120), nil, 15) } end, -- cadeaux
		function() return { b(5, 2.4, 4, 0, 1.2, 0, C3(170,120,70)), b(2, 1.6, 2, -1.1, 3.2, -0.8, C3(240,140,40)), b(2, 1.6, 2, 1.1, 3.2, 0.9, C3(230,60,60)), b(2, 1.6, 2, -1, 3.2, 1.1, C3(120,200,80)) } end, -- cagette de fruits
		function() return { b(3, 2.4, 3, 0, 1.2, 0, C3(250,210,80)), b(2.4, 2.4, 2.4, 0, 3.6, 0, C3(250,240,220)), b(0.8, 2.4, 0.8, 0.9, 3.8, -1.4, C3(250,240,220)), b(0.8, 0.8, 0.8, 1.25, 4, 0.4, C3(30,30,30)), b(0.8, 0.8, 0.8, 1.25, 4, -0.4, C3(30,30,30)) } end, -- chat porte-bonheur
	},
	[4] = { -- Dojo Gate
		function() return { b(3, 1, 3, 0, 0.5, 0, C3(150,150,160)), b(1.4, 3, 1.4, 0, 2.5, 0, C3(160,160,170)), b(3, 2, 3, 0, 5, 0, C3(150,150,160)), b(2, 1.4, 2, 0, 5, 0, C3(255,200,110), NEON), b(4.2, 0.8, 4.2, 0, 6.4, 0, C3(130,130,140)), b(1.4, 1, 1.4, 0, 7.3, 0, C3(130,130,140)) } end, -- lanterne de pierre
		function() local t = {} for i = 0, 4 do local h = 8 + (i % 3) * 3 table.insert(t, b(1.2, h, 1.2, (i % 2) * 1.6 - 0.8, h/2, i * 1.5 - 3, C3(110,190,90))) table.insert(t, b(1.4, 0.4, 1.4, (i % 2) * 1.6 - 0.8, h * 0.6, i * 1.5 - 3, C3(80,150,70))) end return t end, -- bambous
		function() local t = tree(C3(120,80,50), C3(230,140,180), 6) table.insert(t, 1, b(4, 1.2, 4, 0, 0.6, 0, C3(150,150,160))) return t end, -- cerisier
		function() return rockPile(C3(140,140,150), C3(120,124,134), 0.9) end,
	},
	[5] = { -- Neon Rooftop
		function() return { b(4, 3.4, 6, 0, 1.7, 0, C3(180,186,200)), b(0.2, 2.4, 2.4, 2.05, 1.8, -1.4, C3(80,84,96)), b(0.2, 2.4, 2.4, 2.05, 1.8, 1.4, C3(80,84,96)) } end, -- clim
		function() return { b(1.8, 6, 1.8, 0, 3, 0, C3(150,156,170)), b(1.8, 1.8, 4, 0, 6.9, 1.1, C3(150,156,170)), b(2.4, 0.6, 2.4, 0, 0.3, 0, C3(90,94,106)) } end, -- tuyau d'aération
		function() return { b(3, 3, 3, 0, 1.5, 0, C3(40,30,70)), b(2.4, 2.4, 2.4, 0, 1.5, 0, C3(255,60,220), NEON), b(3, 0.4, 3, 0, 3.2, 0, C3(40,30,70)) } end, -- cube néon
		function() return { b(3.4, 7, 3, 0, 3.5, 0, C3(30,30,40)), b(0.2, 2.2, 2.2, 1.75, 5, 0, C3(90,240,255), NEON), b(0.2, 2.6, 2.6, 1.75, 2, 0, C3(255,60,220), NEON) } end, -- enceinte
	},
	[6] = { -- Mountain Shrine
		function() return { b(1.6, 3, 1.6, 0, 1.5, 0, C3(110,70,40)), b(8, 3, 8, 0, 4, 0, C3(50,140,80)), b(6, 3, 6, 0, 6.6, 0, C3(60,160,90)), b(4, 3, 4, 0, 9.2, 0, C3(70,175,100)), b(2, 2.4, 2, 0, 11.6, 0, C3(240,248,255)) } end, -- sapin
		function() return rockPile(C3(150,156,170), C3(240,246,255), 1) end,
		function() return { b(3.4, 3.4, 3.4, 0, 1.7, 0, C3(245,250,255)), b(2.6, 2.6, 2.6, 0, 4.7, 0, C3(245,250,255)), b(1.8, 1.8, 1.8, 0, 6.9, 0, C3(245,250,255)), b(0.6, 0.6, 1, 1.1, 7, 0, C3(240,130,40)), b(2.2, 0.6, 2.2, 0, 8.1, 0, C3(40,40,50)) } end, -- bonhomme de neige
		function() return { b(3, 1, 3, 0, 0.5, 0, C3(170,170,180)), b(1.2, 3, 1.2, 0, 2.5, 0, C3(180,180,190)), b(2.6, 1.6, 2.6, 0, 4.8, 0, C3(180,180,190)), b(1.6, 1, 1.6, 0, 4.8, 0, C3(255,200,110), NEON), b(3.4, 0.6, 3.4, 0, 5.9, 0, C3(240,246,255)) } end, -- lanterne enneigée
	},
	[7] = { -- Volcano Arena
		function() return rockPile(C3(70,60,64), C3(96,82,84), 1.2) end,
				function() return { b(6, 2.6, 6, 0, 1.3, 0, C3(60,52,56)), b(4, 0.4, 0.6, 0, 2.65, 0, C3(255,120,30), NEON), b(0.6, 0.4, 3, 1, 2.65, 1, C3(255,120,30), NEON), b(3, 2, 3, -0.6, 3.6, -0.5, C3(84,72,74)) } end, -- roche fissurée
		function() return { b(1.4, 5, 1.4, 0, 2.5, 0, C3(50,44,46)), b(4, 0.8, 1, 0, 4, 0, C3(50,44,46)), b(1, 0.8, 4, 0, 3, 0, C3(50,44,46)) } end, -- arbre calciné
	},
}

local function overlaps(cf, size, ignore)
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = ignore
	for _, p in ipairs(workspace:GetPartBoundsInBox(cf, size, op)) do
		if p.CanCollide or p.Transparency < 0.5 then return true end
	end
	return false
end

function M.Build(i, F, spacing, scale)
	scale = scale or 1.6
	local old = F:FindFirstChild("GroundProps"); if old then old:Destroy() end
	local segs = {}
	for _, p in ipairs(F.FloorSegments:GetChildren()) do if p:IsA("BasePart") and p.Size.X > 70 then table.insert(segs, p) end end
	table.sort(segs, function(a, c) return a.Position.Z > c.Position.Z end)
	local floorY = segs[1].Position.Y + segs[1].Size.Y / 2 + 0.22 -- dessus du damier
	local zTop = segs[1].Position.Z + segs[1].Size.Z / 2
	local zBot = segs[#segs].Position.Z - segs[#segs].Size.Z / 2
	local lines = {}
	for _, p in ipairs(F.FloorSegments:GetChildren()) do if p.Name == "CrossLine" then table.insert(lines, p.Position.Z) end end
	local folder = Instance.new("Folder"); folder.Name = "GroundProps"
	local cat = M.CATALOG[i]
	local rng = Random.new(1000 + i)
	local ignore = {F.SubZones, F.FloorSegments, F:FindFirstChild("ZoneSigns") or F.SubZones}
	local z, side, k, placed = zTop - 30, 1, 0, 0
	while z > zBot + 12 do
		local nearLine = false
		for _, lz in ipairs(lines) do if math.abs(lz - z) < 8 then nearLine = true end end
		if not nearLine then
			k += 1
			local parts = cat[(k - 1) % #cat + 1]()
			for _, d in ipairs(parts) do d[1] = d[1] * scale; d[2] = d[2] * scale end
			-- emprise
			local minX, maxX, minZ, maxZ, maxY = 1e9, -1e9, 1e9, -1e9, 0
			for _, d in ipairs(parts) do
				minX = math.min(minX, d[2].X - d[1].X/2); maxX = math.max(maxX, d[2].X + d[1].X/2)
				minZ = math.min(minZ, d[2].Z - d[1].Z/2); maxZ = math.max(maxZ, d[2].Z + d[1].Z/2)
				maxY = math.max(maxY, d[2].Y + d[1].Y/2)
			end
			-- côté gauche (side 1) : x vers +X ; droite : x vers -X
			local wallX = side == 1 and -85.4 or -5.4
			local baseX = wallX + side * (1.2 - minX)
			local baseZ = z + rng:NextNumber(-4, 4)
			local cx = baseX + side * (minX + maxX) / 2
			local box = CF(cx, floorY + maxY/2 + 0.3, baseZ + (minZ + maxZ)/2)
			if not overlaps(box, V(maxX - minX, maxY - 0.4, maxZ - minZ), ignore) then
				local m = Instance.new("Model"); m.Name = "Prop"
				local rot = rng:NextNumber(-12, 12)
				local origin = CF(baseX, floorY, baseZ) * CFrame.Angles(0, math.rad(rot), 0)
				for _, d in ipairs(parts) do
					local p = Instance.new("Part")
					p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
					p.Size = d[1]; p.Color = d[3]; p.Material = d[4]
					p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
					p.CFrame = origin * CF(side * d[2].X, d[2].Y, d[2].Z) * CFrame.Angles(0, math.rad(d[5]), 0)
					p.Parent = m
				end
				m.Parent = folder
				placed += 1
			end
			side = -side
		end
		z -= spacing or 18
	end
	folder.Parent = F
	S.Studify(folder, {spt = 1})
	return placed
end

-- arbres / grands éléments thématiques pour le DERNIER ÉTAGE (dessus des murs)
M.TOP_EXTRA = {
	[1] = function() return { b(6, 1, 6, 0, 0.5, 0, C3(150,150,160)), b(1, 10, 1, -2.4, 5, -2.4, C3(90,90,100)), b(1, 10, 1, 2.4, 5, 2.4, C3(90,90,100)), b(1, 10, 1, -2.4, 5, 2.4, C3(90,90,100)), b(1, 10, 1, 2.4, 5, -2.4, C3(90,90,100)), b(7, 7, 7, 0, 13, 0, C3(170,110,70)), b(7.6, 1.4, 7.6, 0, 17.2, 0, C3(120,76,48)) } end, -- château d'eau
	[2] = function() return { b(3, 24, 3, 0, 12, 0, C3(240,240,240)), b(3.2, 3, 3.2, 0, 8, 0, C3(230,60,60)), b(3.2, 3, 3.2, 0, 16, 0, C3(230,60,60)), b(5, 4, 5, 0, 26, 0, C3(60,60,70)), b(3.6, 3, 3.6, 0, 26, 0, C3(255,230,120), NEON), b(5.4, 1, 5.4, 0, 28.5, 0, C3(230,60,60)) } end, -- phare
	[3] = function() return { b(1.2, 14, 1.2, 0, 7, 0, C3(60,40,30)), b(10, 0.8, 0.8, 0, 13, 0, C3(60,40,30)), b(2.6, 3.2, 2.6, -3.6, 11, 0, C3(230,50,50)), b(2.6, 3.2, 2.6, 0, 10.6, 0, C3(250,200,60)), b(2.6, 3.2, 2.6, 3.6, 11, 0, C3(230,50,50)) } end, -- guirlande de lanternes
	[4] = function() return { b(1.6, 12, 1.6, -5, 6, 0, C3(200,50,40)), b(1.6, 12, 1.6, 5, 6, 0, C3(200,50,40)), b(14, 1.4, 2, 0, 12.6, 0, C3(40,30,30)), b(12, 1.2, 1.6, 0, 10.4, 0, C3(200,50,40)) } end, -- torii
	[5] = function() return { b(1, 16, 1, 0, 8, 0, C3(80,84,96)), b(6, 0.6, 0.6, 0, 12, 0, C3(80,84,96)), b(4, 0.6, 0.6, 0, 15, 0, C3(80,84,96)), b(1.2, 1.2, 1.2, 0, 16.6, 0, C3(255,60,60), NEON), b(8, 5, 0.8, 0, 6, 2, C3(30,20,50)), b(7, 4, 0.2, 0, 6, 2.5, C3(90,240,255), NEON) } end, -- antenne + panneau néon
	[6] = function() return { b(2, 4, 2, 0, 2, 0, C3(110,70,40)), b(12, 4, 12, 0, 6, 0, C3(50,140,80)), b(9, 4, 9, 0, 9.6, 0, C3(60,160,90)), b(6, 4, 6, 0, 13.2, 0, C3(70,175,100)), b(3, 3, 3, 0, 16.4, 0, C3(240,248,255)) } end, -- grand sapin
	[7] = function() return { b(10, 6, 9, 0, 3, 0, C3(70,60,64), nil, 12), b(7, 5, 7, 2, 8, 1, C3(90,78,80), nil, -18), b(4, 4, 4, 0, 12, 0, C3(110,94,96), nil, 30), b(5, 0.4, 0.8, 0, 6.05, 0, C3(255,120,30), NEON) } end, -- gros rocher volcanique
}

-- décors épars sur le dessus des murs (les deux côtés), hauteur trouvée par raycast
function M.BuildTop(i, F, count, scale)
	scale = scale or 2.2
	local old = F:FindFirstChild("TopProps"); if old then old:Destroy() end
	local segs = {}
	for _, p in ipairs(F.FloorSegments:GetChildren()) do if p:IsA("BasePart") and p.Size.X > 70 then table.insert(segs, p) end end
	table.sort(segs, function(a, c) return a.Position.Z > c.Position.Z end)
	local floorTop = segs[1].Position.Y + segs[1].Size.Y / 2
	local zTop = segs[1].Position.Z + segs[1].Size.Z / 2
	local zBot = segs[#segs].Position.Z - segs[#segs].Size.Z / 2
	local folder = Instance.new("Folder"); folder.Name = "TopProps"
	local cat = {}
	for _, f in ipairs(M.CATALOG[i]) do table.insert(cat, f) end
	table.insert(cat, M.TOP_EXTRA[i]); table.insert(cat, M.TOP_EXTRA[i])
	local rng = Random.new(5000 + i)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {folder}
	local placed, tries = 0, 0
	while placed < count and tries < count * 8 do
		tries += 1
		local side = rng:NextNumber() < 0.5 and -1 or 1
		local x = side < 0 and rng:NextNumber(-225, -122) or rng:NextNumber(38, 132)
		local z = rng:NextNumber(zBot + 6, zTop - 6)
		local r = workspace:Raycast(Vector3.new(x, floorTop + 300, z), Vector3.new(0, -400, 0), params)
		if r and not r.Instance:IsA("Terrain") and math.abs(r.Position.Y - (floorTop + 80)) < 1.5 and math.abs(r.Normal.Y) > 0.95 then
			local isExtra = rng:NextNumber() < 0.35
			local parts = isExtra and M.TOP_EXTRA[i]() or cat[rng:NextInteger(1, #cat)]()
			local sc = isExtra and 1.3 or scale
			local minX, maxX, minZ, maxZ, maxY = 1e9, -1e9, 1e9, -1e9, 0
			for _, d in ipairs(parts) do
				d[1] = d[1] * sc; d[2] = d[2] * sc
				minX = math.min(minX, d[2].X - d[1].X/2); maxX = math.max(maxX, d[2].X + d[1].X/2)
				minZ = math.min(minZ, d[2].Z - d[1].Z/2); maxZ = math.max(maxZ, d[2].Z + d[1].Z/2)
				maxY = math.max(maxY, d[2].Y + d[1].Y/2)
			end
			local box = CF(x + (minX + maxX)/2, r.Position.Y + maxY/2 + 0.3, z + (minZ + maxZ)/2)
			local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude; op.FilterDescendantsInstances = {r.Instance}
			local hit = false
			for _, p in ipairs(workspace:GetPartBoundsInBox(box, V(maxX - minX + 2, maxY - 0.4, maxZ - minZ + 2), op)) do
				if p.Transparency < 0.5 then hit = true break end
			end
			if not hit then
				local m = Instance.new("Model"); m.Name = "Prop"
				local origin = CF(x, r.Position.Y, z) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0)
				for _, d in ipairs(parts) do
					local p = Instance.new("Part")
					p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
					p.Size = d[1]; p.Color = d[3]; p.Material = d[4]
					p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
					p.CFrame = origin * CF(d[2].X, d[2].Y, d[2].Z) * CFrame.Angles(0, math.rad(d[5]), 0)
					p.Parent = m
				end
				m.Parent = folder
				placed += 1
			end
		end
	end
	folder.Parent = F
	S.Studify(folder, {spt = 1})
	return placed, tries
end

return M

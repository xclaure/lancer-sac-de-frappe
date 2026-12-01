-- Effets visuels côté client : objets 3D, coup de poing élastique, impact
local ItemVisuals = {}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Config = require(script.Parent:WaitForChild("GameConfig"))
local GameSounds = require(script.Parent:WaitForChild("GameSounds"))
-- synchronisation par événements : impacts du combo déclenchés par le marqueur "Hit" des animations du
-- joueur local (AnimationFramework) ; le calendrier serveur reste en secours et pour les autres joueurs
local localHitQueue = {}
do
	local ok, AnimationEvents = pcall(function()
		return require(script.Parent:WaitForChild("AnimationFramework", 5):WaitForChild("AnimationEvents"))
	end)
	if ok and AnimationEvents and game:GetService("RunService"):IsClient() then
		AnimationEvents.Connect("Marker", function(character, clip, marker)
			local lp = game:GetService("Players").LocalPlayer
			if marker == "Hit" and lp and character == lp.Character and clip:sub(1, 6) == "Punch." and clip ~= "Punch.Final" then
				table.insert(localHitQueue, clip)
			end
		end)
	end
end
local GloveModel = require(script.Parent:WaitForChild("GloveModel"))

local BLOCK, BALL, CYL = Enum.PartType.Block, Enum.PartType.Ball, Enum.PartType.Cylinder
local V = Vector3.new

-- couleurs de la traînée du coussin en vol, selon le sac équipé (après le blanc de tête)
local BAG_TRAILS
do
local C = Color3.fromRGB
BAG_TRAILS = {
	{C(255, 80, 80), C(255, 205, 60)},                    -- 1 Red Training Bag : rouge → or
	{C(90, 150, 255), C(200, 230, 255)},                   -- 2 Blue Bag : bleu → bleu clair
	{C(225, 40, 50), C(40, 40, 48)},                       -- 3 Black & Red : rouge → noir
	{C(80, 230, 130), C(255, 230, 120)},                   -- 4 Green : vert → jaune
	{C(215, 225, 245), C(90, 160, 255)},                   -- 5 Silver : argent → bleu
	{C(255, 215, 70), C(255, 140, 20)},                    -- 6 Golden : or → orange
	{C(150, 230, 255), C(215, 250, 255)},                  -- 7 Crystal : bleu glacier
	{C(255, 100, 215), C(130, 80, 240), C(80, 220, 255)}, -- 8 Cosmic : rose → violet → cyan
}
end

local fxFolder
local function getFolder()
	if fxFolder and fxFolder.Parent then
		return fxFolder
	end
	fxFolder = workspace:FindFirstChild("ClientFX")
	if not fxFolder then
		fxFolder = Instance.new("Folder")
		fxFolder.Name = "ClientFX"
		fxFolder.Parent = workspace
	end
	return fxFolder
end

-- style arcade pixel : aplats de couleur (seuls le néon et le verre gardent leur matière)
local function flatMat(material)
	if material == Enum.Material.Neon or material == Enum.Material.Glass then return material end
	return Enum.Material.SmoothPlastic
end

local function mk(parent, shape, size, cf, color, material)
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = flatMat(material)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Objets 3D : médailles, trophées et ceintures, avec un dessin différent par rareté -----------------
-- Convention : l'origine du modèle est au centre de la base, l'objet monte vers +Y, la face avant est -Z.
local PI = math.pi
local C3 = Color3.fromRGB

-- disque en "cercle pixel" : un carré et deux barres en croix (silhouette en escalier)
local function disc(parent, axis, diameter, thickness, cf, color, mat)
	local rot = axis == "Y" and CFrame.new() or CFrame.Angles(PI / 2, 0, 0)
	local base = cf * rot
	if diameter < 1.2 then
		return mk(parent, BLOCK, V(diameter * 0.85, thickness, diameter * 0.85), base, color, mat)
	end
	local main = mk(parent, BLOCK, V(diameter * 0.72, thickness, diameter * 0.72), base, color, mat)
	mk(parent, BLOCK, V(diameter, thickness, diameter * 0.42), base, color, mat)
	mk(parent, BLOCK, V(diameter * 0.42, thickness, diameter), base, color, mat)
	return main
end

-- disque d'une seule pièce pour les effets animés (onde de choc, cratère) : il s'agrandit et s'efface en entier
local function fxDisc(parent, axis, diameter, thickness, cf, color, mat)
	local rot = axis == "Y" and CFrame.Angles(0, 0, PI / 2) or CFrame.Angles(0, PI / 2, 0)
	return mk(parent, CYL, V(thickness, diameter, diameter), cf * rot, color, mat)
end

-- "boule" en voxels : un cube central et trois barres en croix (un seul cube pour les petites billes)
local function ellipsoid(parent, size, cf, color, mat)
	if math.max(size.X, size.Y, size.Z) < 1.3 then
		return mk(parent, BLOCK, size * 0.85, cf, color, mat)
	end
	local main = mk(parent, BLOCK, size * 0.72, cf, color, mat)
	mk(parent, BLOCK, V(size.X, size.Y * 0.42, size.Z * 0.42), cf, color, mat)
	mk(parent, BLOCK, V(size.X * 0.42, size.Y, size.Z * 0.42), cf, color, mat)
	mk(parent, BLOCK, V(size.X * 0.42, size.Y * 0.42, size.Z), cf, color, mat)
	return main
end

-- emblèmes pixel-art (7 x 7), un par rareté : carré, étoile, gant, éclair, diamant, flamme, couronne, explosion
local EMBLEMS = {
	{".......", ".XXXXX.", ".X...X.", ".X.X.X.", ".X...X.", ".XXXXX.", "......."},
	{"...X...", "...X...", "XXXXXXX", ".XXXXX.", "..XXX..", ".XX.XX.", "X.....X"},
	{".XXXX..", "XXXXXX.", "XXXXXXX", "XXXXXXX", ".XXXXX.", "..XXX..", "..XXX.."},
	{"....XX.", "...XX..", "..XX...", ".XXXXX.", "...XX..", "..XX...", ".XX...."},
	{"..XXX..", ".XXXXX.", "XXXXXXX", ".XXXXX.", "..XXX..", "...X...", "......."},
	{"...X...", "..XX...", "..XXX.X", ".XXXXXX", "XXXXXXX", "XXXXXXX", ".XXXXX."},
	{"X..X..X", "X.XXX.X", "XXXXXXX", "XXXXXXX", ".XXXXX.", ".......", "......."},
	{"X..X..X", ".X.X.X.", "..XXX..", "XXXXXXX", "..XXX..", ".X.X.X.", "X..X..X"},
}
-- dessine l'emblème sur une face (plan XY de cf), en relief vers -Z
local function emblem(parent, cf, size, R, color, mat)
	local pat = EMBLEMS[math.clamp(R, 1, #EMBLEMS)]
	local px = size / 7
	for row = 1, 7 do
		local line = pat[row]
		for col = 1, 7 do
			if line:sub(col, col) == "X" then
				mk(parent, BLOCK, V(px * 0.96, px * 0.96, 0.12), cf * CFrame.new((col - 4) * px, (4 - row) * px, -0.06), color, mat)
			end
		end
	end
end

-- anneau horizontal (autour de Y) fait de petits blocs ou de billes
local function ringY(parent, cf, radius, tube, count, color, mat, beads)
	for i = 0, count - 1 do
		local a = i / count * 2 * PI
		local at = cf * CFrame.new(math.cos(a) * radius, 0, math.sin(a) * radius)
		if beads then
			ellipsoid(parent, V(tube, tube, tube), at, color, mat)
		else
			mk(parent, BLOCK, V(2 * PI * radius / count * 1.12, tube, tube), at * CFrame.Angles(0, -(a + PI / 2), 0), color, mat)
		end
	end
end

-- anneau vertical, face à l'avant (plan XY)
local function ringZ(parent, cf, radius, tube, count, color, mat, beads)
	for i = 0, count - 1 do
		local a = i / count * 2 * PI
		local at = cf * CFrame.new(math.cos(a) * radius, math.sin(a) * radius, 0)
		if beads then
			ellipsoid(parent, V(tube, tube, tube), at, color, mat)
		else
			mk(parent, BLOCK, V(2 * PI * radius / count * 1.12, tube, tube), at * CFrame.Angles(0, 0, a + PI / 2), color, mat)
		end
	end
end

-- bande horizontale (sangle) : segments plats autour de Y
local function bandY(parent, cf, radius, height, thickness, count, color, mat)
	for i = 0, count - 1 do
		local a = i / count * 2 * PI
		local at = cf * CFrame.new(math.cos(a) * radius, 0, math.sin(a) * radius)
		mk(parent, BLOCK, V(2 * PI * radius / count * 1.1, height, thickness), at * CFrame.Angles(0, -(a + PI / 2), 0), color, mat)
	end
end

-- étoile à 5 branches posée dans le plan XY
local function star(parent, cf, outer, width, thickness, color, mat)
	for i = 0, 4 do
		local a = math.rad(90 + i * 72)
		mk(parent, BLOCK, V(width, outer, thickness), cf * CFrame.new(math.cos(a) * outer / 2, math.sin(a) * outer / 2, 0) * CFrame.Angles(0, 0, a - PI / 2), color, mat)
	end
end

-- gemme taillée : cube posé sur sa pointe
local function gem(parent, cf, size, color, mat)
	return mk(parent, BLOCK, V(size, size * 1.35, size), cf * CFrame.Angles(0, PI / 4, 0) * CFrame.Angles(0, 0, PI / 4), color, mat or Enum.Material.Neon)
end

-- couronne de lauriers (plan XY), ouverte vers le haut
local function laurel(parent, cf, radius, leaves, color, mat)
	for side = -1, 1, 2 do
		for i = 0, leaves - 1 do
			local t = i / (leaves - 1)
			local phi = math.rad(-95 + t * 175)
			local alpha = side == 1 and phi or (PI - phi)
			local at = cf * CFrame.new(math.cos(alpha) * radius, math.sin(alpha) * radius, 0)
			ellipsoid(parent, V(0.62, 0.26, 0.14), at * CFrame.Angles(0, 0, alpha + PI / 2 + side * 0.35), color, mat)
		end
	end
end

-- aile en éventail (plan XY)
local function wing(parent, cf, side, scale, color, mat)
	for i = 1, 5 do
		local len = (3.0 - 0.38 * i) * scale
		local ang = math.rad(14 * i)
		mk(parent, BLOCK, V(len, 0.4 * scale, 0.12), cf * CFrame.Angles(0, 0, side * ang) * CFrame.new(side * len / 2, 0, 0), color, mat)
	end
end

local LEATHER = {C3(30, 30, 34), C3(112, 70, 40), C3(26, 46, 98), C3(18, 18, 22), C3(236, 236, 242), C3(150, 24, 34), C3(72, 26, 112), C3(16, 16, 26)}
local RIBBONS = {
	{C3(185, 60, 60), C3(240, 240, 240)}, {C3(60, 140, 70), C3(240, 240, 240)}, {C3(50, 100, 220), C3(240, 240, 240)},
	{C3(30, 180, 200), C3(250, 215, 80)}, {C3(160, 80, 240), C3(230, 230, 255)}, {C3(255, 150, 30), C3(250, 250, 250)},
	{C3(230, 40, 80), C3(20, 20, 28)}, {C3(245, 245, 255), C3(20, 20, 28)},
}

-- Objets du jeu, refaits en voxels arcade -----------------------------------------------------------------
-- Origine au centre du dessous du socle, l'objet monte vers +Y, la face avant est -Z.
local NEON = Enum.Material.Neon
-- bloc posé : le bas du bloc est à y0
local function bx(m, sx, sy, sz, x, y0, z, col, mat)
	return mk(m, BLOCK, V(sx, sy, sz), CFrame.new(x, y0 + sy / 2, z), col, mat)
end
-- bloc relatif à un repère
local function bc(m, cf, sx, sy, sz, x, y, z, col, mat)
	return mk(m, BLOCK, V(sx, sy, sz), cf * CFrame.new(x, y, z), col, mat)
end
-- forme en pixel-art (lignes de "X") dans le plan XY de cf ; les cases voisines d'une ligne forment un seul bloc
local function pixelArt(m, rows, cf, px, depth, col, mat)
	local h, w = #rows, #rows[1]
	for r = 1, h do
		local line = rows[r]
		local cidx = 1
		while cidx <= w do
			if line:sub(cidx, cidx) == "X" then
				local c2 = cidx
				while c2 + 1 <= w and line:sub(c2 + 1, c2 + 1) == "X" do c2 += 1 end
				local cx = ((cidx + c2) / 2 - (w + 1) / 2) * px
				local cy = ((h + 1) / 2 - r) * px
				mk(m, BLOCK, V((c2 - cidx + 1) * px, px, depth), cf * CFrame.new(cx, cy, 0), col, mat)
				cidx = c2 + 1
			else
				cidx += 1
			end
		end
	end
end
local function mirrorRows(rows)
	local out = {}
	for i, r in ipairs(rows) do out[i] = r:reverse() end
	return out
end
local CIRCLE9 = {"...XXX...", "..XXXXX..", ".XXXXXXX.", "XXXXXXXXX", "XXXXXXXXX", "XXXXXXXXX", ".XXXXXXX.", "..XXXXX..", "...XXX..."}
local CIRCLE7 = {"..XXX..", ".XXXXX.", "XXXXXXX", "XXXXXXX", "XXXXXXX", ".XXXXX.", "..XXX.."}
local OCTA = {"..XXXXX..", ".XXXXXXX.", "XXXXXXXXX", "XXXXXXXXX", "XXXXXXXXX", ".XXXXXXX.", "..XXXXX.."}
local OCTA_IN = {".XXXXX.", "XXXXXXX", "XXXXXXX", "XXXXXXX", ".XXXXX."}
local RING_HOLLOW = {"..XXXXX..", ".XX...XX.", "XX.....XX", "X.......X", "X.......X", "XX.....XX", ".XX...XX.", "..XXXXX.."}
local WING_L = {"XXXX.....", "XXXXXX...", ".XXXXXXX.", "..XXXXXXX", "...XXXXX.", ".....XX.."}
local WING_R = mirrorRows(WING_L)

local function wings(m, cf, gap, px, col, mat)
	local wpx = px * 9 / 2
	pixelArt(m, WING_L, cf * CFrame.new(-(gap + wpx), 0, 0), px, 0.14, col, mat)
	pixelArt(m, WING_R, cf * CFrame.new(gap + wpx, 0, 0), px, 0.14, col, mat)
end
-- anneau de petits cubes néon, immobile
local function halo(m, center, radius, count, size, col)
	for i = 0, count - 1 do
		local a = i / count * 2 * PI
		mk(m, BLOCK, V(size, size, size), center * CFrame.new(math.cos(a) * radius, 0, math.sin(a) * radius) * CFrame.Angles(0, -a, 0), col, NEON)
	end
end

-- socle arcade commun : bloc sombre, liseré néon de la rareté, étages et coins dorés pour les grandes raretés
local function plinth(c)
	local m, R = c.model, c.R
	bx(m, 4.6, 0.45, 4.6, 0, 0, 0, c.dark)
	bx(m, 4.72, 0.14, 4.72, 0, 0.45, 0, c.accent, NEON)
	local y = 0.59
	bx(m, 4.1, 0.4, 4.1, 0, y, 0, c.darkMetal, c.mat)
	bx(m, 1.6, 0.24, 0.06, 0, 0.66, -2.08, c.lightMetal, c.mat)
	y += 0.4
	if R >= 4 then
		bx(m, 3.4, 0.3, 3.4, 0, y, 0, c.metal, c.mat)
		y += 0.3
	end
	if R >= 6 then
		for _, sx in ipairs({-1, 1}) do
			for _, sz in ipairs({-1, 1}) do
				bx(m, 0.55, 0.55, 0.55, sx * 1.95, 0.59, sz * 1.95, c.lightMetal, c.mat)
			end
		end
	end
	return y
end

-- Médaille : disque en cercle pixel, ruban en V, emblème de la rareté
local function buildMedal(c)
	local m, R = c.model, c.R
	local y = plinth(c)
	local px = 0.42
	bx(m, 0.5, 1.7, 0.5, 0, y, 0.25, c.dark)
	local cy = y + 1.7 + 4.5 * px
	local mc = CFrame.new(0, cy, 0)
	pixelArt(m, CIRCLE9, mc, px, 0.4, c.darkMetal, c.mat)
	pixelArt(m, CIRCLE7, mc * CFrame.new(0, 0, -0.12), px, 0.3, c.metal, c.mat)
	emblem(m, mc * CFrame.new(0, 0, -0.27), 2.2, R, R >= 4 and c.accent or c.lightMetal, R >= 4 and NEON or c.mat)
	local rib = RIBBONS[R]
	local top = cy + 4.5 * px
	for i = 0, 3 do
		bx(m, 0.55, 0.5, 0.14, -0.35 - i * 0.3, top + i * 0.45, 0.12, rib[1])
		bx(m, 0.55, 0.5, 0.14, 0.35 + i * 0.3, top + i * 0.45, 0.12, rib[2])
	end
	bx(m, 0.7, 0.32, 0.24, 0, top - 0.1, 0, c.lightMetal, c.mat)
	if R >= 6 then
		wings(m, mc * CFrame.new(0, 0.4, 0.05), 4.5 * px, 0.3, c.lightMetal, c.mat)
	end
	if R >= 8 then
		halo(m, mc * CFrame.Angles(PI / 2, 0, 0), 2.6, 14, 0.3, C3(255, 255, 255))
	end
end

-- Coupe : couches qui s'évasent, anses en C, emblème ; couvercle, étoile, ailes, halo selon la rareté
local function buildTrophy(c)
	local m, R = c.model, c.R
	local y = plinth(c)
	local s = 1 + 0.07 * (R - 1)
	local metal, dm, lm = c.metal, c.darkMetal, c.lightMetal
	bx(m, 1.8 * s, 0.3, 1.8 * s, 0, y, 0, dm, c.mat); y += 0.3
	bx(m, 0.6 * s, 1.1 * s, 0.6 * s, 0, y, 0, metal, c.mat); y += 1.1 * s
	bx(m, 1.2 * s, 0.3, 1.2 * s, 0, y, 0, lm, c.mat); y += 0.3
	local bowl = y
	for _, w in ipairs({1.5, 2.1, 2.5, 2.8, 3.0, 3.0}) do
		bx(m, w * s, 0.45 * s, w * s, 0, y, 0, metal, c.mat)
		y += 0.45 * s
	end
	bx(m, 3.25 * s, 0.22, 3.25 * s, 0, y, 0, dm, c.mat)
	bx(m, 2.7 * s, 0.05, 2.7 * s, 0, y + 0.2, 0, C3(20, 16, 14))
	local rim = y + 0.22
	for _, sd in ipairs({-1, 1}) do
		local x0 = sd * (1.5 * s + 0.2)
		bx(m, 0.45 * s, 0.35 * s, 0.4 * s, x0 + sd * 0.2 * s, bowl + 2.0 * s, 0, metal, c.mat)
		bx(m, 0.35 * s, 1.5 * s, 0.4 * s, x0 + sd * 0.55 * s, bowl + 0.7 * s, 0, metal, c.mat)
		bx(m, 0.45 * s, 0.35 * s, 0.4 * s, x0 + sd * 0.2 * s, bowl + 0.55 * s, 0, metal, c.mat)
	end
	emblem(m, CFrame.new(0, bowl + 2.0 * s, -1.5 * s - 0.02), 1.25 * s, R, R >= 3 and c.accent or lm, R >= 3 and NEON or c.mat)
	if R >= 3 then
		bx(m, 2.4 * s, 0.3, 2.4 * s, 0, rim, 0, metal, c.mat)
		bx(m, 0.6 * s, 0.5 * s, 0.6 * s, 0, rim + 0.3, 0, lm, c.mat)
	end
	if R >= 5 then
		pixelArt(m, EMBLEMS[2], CFrame.new(0, rim + 0.8 + 1.0 * s, 0), 0.28 * s, 0.22, c.accent, NEON)
	end
	if R >= 7 then
		wings(m, CFrame.new(0, bowl + 1.9 * s, 0.1), 2.1 * s, 0.3, lm, c.mat)
	end
	if R >= 8 then
		halo(m, CFrame.new(0, bowl + 1.3 * s, 0), 3.0 * s, 16, 0.32, C3(255, 255, 255))
	end
end

-- Ceinture de champion : sangle sur deux montants, boucle octogonale, plaques latérales
local function buildBelt(c)
	local m, R = c.model, c.R
	local y = plinth(c)
	local leather = LEATHER[R]
	for _, sd in ipairs({-1, 1}) do
		bx(m, 0.35, 2.7, 0.35, sd * 2.1, y, 0.45, c.dark)
	end
	local by = y + 2.2
	bx(m, 6.6, 1.3, 0.3, 0, by, 0, leather)
	bx(m, 6.62, 0.12, 0.34, 0, by, 0, c.metal, c.mat)
	bx(m, 6.62, 0.12, 0.34, 0, by + 1.18, 0, c.metal, c.mat)
	local pc = CFrame.new(0, by + 0.65, -0.2)
	pixelArt(m, OCTA, pc, 0.42, 0.4, c.darkMetal, c.mat)
	pixelArt(m, OCTA_IN, pc * CFrame.new(0, 0, -0.12), 0.42, 0.3, c.metal, c.mat)
	emblem(m, pc * CFrame.new(0, 0, -0.27), 1.5, R, R >= 3 and c.accent or c.lightMetal, R >= 3 and NEON or c.mat)
	local plates = R >= 4 and {2.05, 2.85} or {2.3}
	for _, x in ipairs(plates) do
		for _, sd in ipairs({-1, 1}) do
			bx(m, 0.7, 0.95, 0.2, sd * x, by + 0.18, -0.2, c.metal, c.mat)
			bx(m, 0.5, 0.75, 0.06, sd * x, by + 0.28, -0.32, c.lightMetal, c.mat)
			if R >= 5 then
				bx(m, 0.28, 0.28, 0.08, sd * x, by + 0.52, -0.37, c.accent, NEON)
			end
		end
	end
	if R >= 7 then
		wings(m, pc * CFrame.new(0, 1.2, 0.05), 1.9, 0.27, c.lightMetal, c.mat)
	end
	if R >= 8 then
		pixelArt(m, EMBLEMS[7], pc * CFrame.new(0, 2.0, 0), 0.28, 0.22, c.accent, NEON)
	end
end

-- Statue : un boxeur en voxels ; il lève le poing en victoire dès le Super rare, puis ceinture, cape, couronne
local function buildStatue(c)
	local m, R = c.model, c.R
	local y = plinth(c)
	local body, trim = c.metal, c.lightMetal
	local gear = c.accent
	local gMat = R >= 5 and NEON or c.mat
	bx(m, 0.8, 2.0, 0.9, -0.55, y, -0.25, body, c.mat)
	bx(m, 0.8, 2.0, 0.9, 0.55, y, 0.35, body, c.mat)
	bx(m, 0.9, 0.32, 1.15, -0.55, y, -0.35, c.darkMetal, c.mat)
	bx(m, 0.9, 0.32, 1.15, 0.55, y, 0.25, c.darkMetal, c.mat)
	local hy = y + 2.0
	bx(m, 2.1, 0.8, 1.2, 0, hy, 0.05, gear, gMat)
	bx(m, 2.2, 0.18, 1.3, 0, hy + 0.62, 0.05, trim, c.mat)
	local ty = hy + 0.8
	bx(m, 2.1, 1.9, 1.2, 0, ty, 0, body, c.mat)
	bx(m, 1.2, 1.15, 1.1, 0, ty + 1.9, 0, body, c.mat)
	bx(m, 1.26, 0.26, 1.16, 0, ty + 2.35, 0, gear, gMat)
	for _, sd in ipairs({-1, 1}) do
		bx(m, 0.18, 0.18, 0.05, sd * 0.25, ty + 2.1, -0.57, C3(15, 15, 20))
	end
	if R >= 4 then
		bx(m, 0.6, 1.6, 0.6, 1.4, ty + 1.2, 0, body, c.mat)
		bx(m, 1.0, 1.0, 1.0, 1.4, ty + 2.75, 0, gear, gMat)
		bx(m, 0.6, 1.1, 0.6, -1.4, ty + 0.65, -0.2, body, c.mat)
		bx(m, 1.0, 1.0, 1.0, -1.15, ty + 1.45, -0.8, gear, gMat)
	else
		for _, sd in ipairs({-1, 1}) do
			bx(m, 0.6, 1.1, 0.6, sd * 1.4, ty + 0.65, -0.1, body, c.mat)
			bx(m, 1.0, 1.0, 1.0, sd * 0.85, ty + 1.45, -0.85, gear, gMat)
		end
	end
	if R >= 3 then
		bx(m, 2.3, 0.42, 1.36, 0, hy + 0.85, 0, trim, c.mat)
		bx(m, 0.6, 0.5, 0.1, 0, hy + 0.81, -0.72, gear, NEON)
	end
	if R >= 6 then
		bx(m, 1.9, 2.8, 0.15, 0, hy + 0.1, 0.72, gear:Lerp(C3(0, 0, 0), 0.35))
	end
	if R >= 7 then
		pixelArt(m, EMBLEMS[7], CFrame.new(0, ty + 2.95, 0), 0.2, 0.2, C3(255, 210, 60), NEON)
	end
	if R >= 8 then
		halo(m, CFrame.new(0, ty + 3.4, 0), 1.0, 12, 0.22, C3(255, 255, 255))
	end
end

-- Gant : un gros gant de boxe en voxels sur son support ; une paire croisée dès l'Épique
local function bigGlove(m, c, cf)
	local R = c.R
	local main = (R <= 2) and C3(200, 35, 45) or c.accent
	if R >= 5 then main = c.metal end
	local pad = main:Lerp(C3(255, 255, 255), 0.15)
	local dark = main:Lerp(C3(0, 0, 0), 0.35)
	bc(m, cf, 1.9, 1.0, 1.8, 0, 0.5, 0, c.lightMetal, c.mat)
	bc(m, cf, 0.12, 0.7, 0.05, -0.3, 0.55, -0.92, C3(20, 20, 24))
	bc(m, cf, 0.12, 0.7, 0.05, 0.3, 0.55, -0.92, C3(20, 20, 24))
	bc(m, cf, 2.2, 2.3, 2.0, 0, 2.15, 0, main, c.mat)
	bc(m, cf, 1.8, 0.45, 1.6, 0, 3.5, 0, main, c.mat)
	bc(m, cf, 2.0, 1.25, 0.35, 0, 2.55, -1.15, pad, c.mat)
	bc(m, cf, 0.6, 1.3, 0.9, -1.35, 1.75, -0.4, dark, c.mat)
	bc(m, cf, 2.24, 0.14, 2.04, 0, 1.12, 0, c.accent, NEON)
end
local function buildGloves(c)
	local m, R = c.model, c.R
	local y = plinth(c)
	if R >= 5 then
		bx(m, 0.6, 0.6, 0.6, 0, y, 0, c.dark)
		bigGlove(m, c, CFrame.new(-0.9, y + 0.3, 0) * CFrame.Angles(0, 0, math.rad(14)) * CFrame.new(0, 0, 0))
		bigGlove(m, c, CFrame.new(0.9, y + 0.3, 0) * CFrame.Angles(0, 0, math.rad(-14)) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, math.pi, 0))
	else
		bx(m, 0.7, 0.6, 0.7, 0, y, 0, c.dark)
		bigGlove(m, c, CFrame.new(0, y + 0.6, 0))
	end
	if R >= 7 then
		wings(m, CFrame.new(0, y + 3.2, 0.3), 1.6, 0.3, c.lightMetal, c.mat)
	end
	if R >= 8 then
		halo(m, CFrame.new(0, y + 2.4, 0), 2.8, 14, 0.3, C3(255, 255, 255))
	end
end

-- Bague de champion : anneau pixel sur un coussin, grosse pierre, pierres latérales, halo
local function buildRing(c)
	local m, R = c.model, c.R
	local y = plinth(c)
	local velvet = (R <= 3) and C3(140, 28, 46) or C3(70, 26, 110)
	bx(m, 3.2, 0.9, 3.2, 0, y, 0, velvet)
	bx(m, 3.3, 0.14, 3.3, 0, y + 0.9, 0, c.lightMetal, c.mat)
	local px = 0.4
	local cy = y + 1.04 + 4 * px - 0.25
	local rc = CFrame.new(0, cy, 0)
	pixelArt(m, RING_HOLLOW, rc, px, 0.7, c.metal, c.mat)
	pixelArt(m, RING_HOLLOW, rc * CFrame.new(0, 0, -0.38), px, 0.08, c.lightMetal, c.mat)
	local top = cy + 4 * px
	bx(m, 1.4, 0.5, 1.0, 0, top - 0.1, 0, c.lightMetal, c.mat)
	gem(m, CFrame.new(0, top + 0.95, 0), 0.9 + 0.08 * R, c.accent, R >= 4 and NEON or Enum.Material.Glass)
	if R >= 3 then
		for _, sd in ipairs({-1, 1}) do
			bx(m, 0.35, 0.35, 0.35, sd * 0.85, top + 0.1, -0.35, c.accent, NEON)
		end
	end
	if R >= 6 then
		for _, sd in ipairs({-1, 1}) do
			bx(m, 0.4, 0.4, 0.4, sd * 1.75, cy, -0.4, c.accent, NEON)
		end
	end
	if R >= 8 then
		halo(m, CFrame.new(0, cy, 0), 2.6, 14, 0.3, C3(255, 255, 255))
	end
end

-- Objets Secret : un modèle unique pour chacun (aucun autre objet ne partage leur forme) -------------------------
local SW, SC, SM2, SG, SV = C3(255, 255, 255), C3(80, 230, 255), C3(255, 80, 220), C3(255, 210, 60), C3(150, 90, 255)
local function cosmicPlinth(c)
	local m = c.model
	bx(m, 4.8, 0.5, 4.8, 0, 0, 0, C3(12, 10, 24))
	bx(m, 4.92, 0.14, 4.92, 0, 0.5, 0, SW, NEON)
	bx(m, 4.2, 0.45, 4.2, 0, 0.64, 0, C3(28, 20, 56))
	local rng = Random.new(88)
	for i = 1, 12 do
		bx(m, 0.16, 0.06, 0.16, rng:NextNumber(-1.9, 1.9), 1.09, rng:NextNumber(-1.9, 1.9), ({SW, SC, SM2})[i % 3 + 1], NEON)
	end
	for _, sx in ipairs({-1, 1}) do
		for _, sz in ipairs({-1, 1}) do
			gem(m, CFrame.new(sx * 2.05, 1.0, sz * 2.05), 0.5, SV, NEON)
		end
	end
	return 1.09
end
local INFINITY = {
	"..XXX...XXX..",
	".X...X.X...X.",
	"X.....X.....X",
	"X.....X.....X",
	"X.....X.....X",
	".X...X.X...X.",
	"..XXX...XXX..",
}
local secret = {}
secret.medal = function(c) -- Medal of Infinity : symbole infini flottant, petite médaille dorée au centre
	local m = c.model
	local y = cosmicPlinth(c)
	bx(m, 0.3, 2.2, 0.3, 0, y, 0.2, C3(30, 24, 60))
	local cf = CFrame.new(0, y + 4.0, 0)
	pixelArt(m, INFINITY, cf, 0.36, 0.4, SV, NEON)
	pixelArt(m, INFINITY, cf * CFrame.new(0, 0, -0.12), 0.36, 0.3, SC, NEON)
	pixelArt(m, CIRCLE7, cf * CFrame.new(0, -1.9, -0.05), 0.2, 0.25, SG, c.mat)
	emblem(m, cf * CFrame.new(0, -1.9, -0.2), 0.95, 8, SW, NEON)
	halo(m, cf * CFrame.Angles(PI / 2, 0, 0), 3.1, 16, 0.22, SM2)
end
secret.trophy = function(c) -- Cosmic Trophy : coupe d'espace étoilée, anses néon, planète à anneau au-dessus
	local m = c.model
	local y = cosmicPlinth(c)
	local body = C3(46, 24, 100)
	bx(m, 1.8, 0.3, 1.8, 0, y, 0, C3(30, 20, 60)); y += 0.3
	bx(m, 0.7, 1.2, 0.7, 0, y, 0, SV, NEON); y += 1.2
	local bowl = y
	for k, w in ipairs({1.6, 2.3, 2.8, 3.1, 3.3, 3.3}) do
		bx(m, w, 0.48, w, 0, y, 0, k % 2 == 0 and body or body:Lerp(SV, 0.25))
		y += 0.48
	end
	bx(m, 3.5, 0.2, 3.5, 0, y, 0, SC, NEON)
	local rng = Random.new(7)
	for i = 1, 14 do
		local a = rng:NextNumber(0, 2 * PI)
		local hh = rng:NextNumber(0.3, 2.6)
		local w = 1.6 + hh / 2.9 * 1.7
		bx(m, 0.14, 0.14, 0.14, math.sin(a) * w / 2, bowl + hh, math.cos(a) * w / 2, ({SW, SC, SM2})[i % 3 + 1], NEON)
	end
	for _, sd in ipairs({-1, 1}) do
		bx(m, 0.35, 0.35, 0.35, sd * 1.85, bowl + 2.4, 0, SC, NEON)
		bx(m, 0.35, 1.6, 0.35, sd * 2.15, bowl + 0.85, 0, SC, NEON)
		bx(m, 0.35, 0.35, 0.35, sd * 1.85, bowl + 0.6, 0, SC, NEON)
	end
	local pc = CFrame.new(0, y + 2.2, 0)
	ellipsoid(m, V(1.6, 1.6, 1.6), pc, C3(255, 140, 60))
	halo(m, pc * CFrame.Angles(0.35, 0, 0.2), 1.5, 14, 0.18, SG)
end
secret.belt = function(c) -- God of the Ring Belt : ceinture divine qui flotte au-dessus d'un mini ring de boxe
	local m = c.model
	local y = cosmicPlinth(c)
	bx(m, 3.8, 0.5, 3.8, 0, y, 0, C3(235, 235, 245))
	bx(m, 3.9, 0.3, 3.9, 0, y - 0.3, 0, C3(40, 60, 160))
	local ry = y + 0.5
	for _, sx in ipairs({-1, 1}) do
		for _, sz in ipairs({-1, 1}) do
			bx(m, 0.3, 1.8, 0.3, sx * 1.75, ry, sz * 1.75, SG)
		end
	end
	for k, col in ipairs({C3(230, 40, 50), SW, C3(40, 90, 230)}) do
		local h = ry + 0.45 * k
		for _, sd in ipairs({-1, 1}) do
			bx(m, 3.5, 0.1, 0.1, 0, h, sd * 1.75, col, NEON)
			bx(m, 0.1, 0.1, 3.5, sd * 1.75, h, 0, col, NEON)
		end
	end
	local by = ry + 3.4
	bx(m, 5.2, 1.1, 0.3, 0, by, 0, SG)
	bx(m, 5.22, 0.1, 0.34, 0, by, 0, SW, NEON)
	bx(m, 5.22, 0.1, 0.34, 0, by + 1.0, 0, SW, NEON)
	local pc = CFrame.new(0, by + 0.55, -0.2)
	pixelArt(m, OCTA, pc, 0.36, 0.4, C3(255, 235, 140))
	emblem(m, pc * CFrame.new(0, 0, -0.25), 1.3, 7, SV, NEON)
	wings(m, pc * CFrame.new(0, 0.9, 0.05), 1.6, 0.27, SW, NEON)
	pixelArt(m, EMBLEMS[7], pc * CFrame.new(0, 1.9, 0), 0.24, 0.2, SG, NEON)
end
secret.statue = function(c) -- Cosmic Statue : un poing géant jaillit d'un rocher fissuré de lumière, éclairs autour
	local m = c.model
	local y = cosmicPlinth(c)
	local rock = C3(40, 34, 60)
	local rng = Random.new(31)
	for i = 1, 9 do
		local a = i / 9 * 2 * PI
		local sz = rng:NextNumber(0.8, 1.4)
		bx(m, sz, rng:NextNumber(0.6, 1.3), sz, math.cos(a) * 1.4, y, math.sin(a) * 1.4, rock)
	end
	for i = 1, 6 do
		local a = rng:NextNumber(0, 2 * PI)
		bx(m, 0.12, 0.7, 0.12, math.cos(a) * 1.1, y + 0.1, math.sin(a) * 1.1, SC, NEON)
	end
	local fist = SW
	bx(m, 1.5, 3.0, 1.5, 0, y, 0, C3(230, 230, 245))
	bx(m, 1.7, 0.3, 1.7, 0, y + 2.5, 0, SG, NEON)
	local fy = y + 3.0
	bx(m, 2.4, 2.1, 2.0, 0, fy, 0, fist)
	for k = 0, 3 do
		bx(m, 0.52, 0.5, 0.35, -0.84 + k * 0.56, fy + 1.55, -1.1, C3(225, 225, 240))
	end
	bx(m, 0.7, 1.1, 0.6, -1.4, fy + 0.6, -0.5, C3(220, 220, 235))
	bx(m, 2.5, 0.16, 2.1, 0, fy + 0.4, 0, SV, NEON)
	for _, sd in ipairs({-1, 1}) do
		pixelArt(m, EMBLEMS[4], CFrame.new(sd * 2.4, fy + 1.2, 0) * CFrame.Angles(0, sd * 0.5, 0), 0.3, 0.18, SC, NEON)
	end
	halo(m, CFrame.new(0, fy + 2.8, 0), 1.6, 12, 0.24, SG)
end
secret.gloves = function(c) -- Gloves of Infinity : deux gants en orbite autour d'un vortex de cubes néon
	local m = c.model
	local y = cosmicPlinth(c)
	for i = 0, 26 do
		local a = i * 0.55
		local r = 0.25 + i * 0.045
		bx(m, 0.3, 0.3, 0.3, math.cos(a) * r, y + 0.2 + i * 0.22, math.sin(a) * r, ({SV, SC, SM2})[i % 3 + 1], NEON)
	end
	local saved = {c.R, c.accent, c.metal, c.lightMetal}
	c.R = 6
	c.accent, c.metal, c.lightMetal = SC, SW, SV
	bigGlove(m, c, CFrame.new(-1.9, y + 1.6, 0.2) * CFrame.Angles(0, 0, math.rad(-22)) * CFrame.new(0, 0, 0))
	bigGlove(m, c, CFrame.new(1.9, y + 2.4, -0.2) * CFrame.Angles(0, 0, math.rad(22)))
	c.R, c.accent, c.metal, c.lightMetal = saved[1], saved[2], saved[3], saved[4]
	halo(m, CFrame.new(0, y + 3.2, 0) * CFrame.Angles(0.25, 0, 0), 3.0, 18, 0.24, SM2)
end
secret.ring = function(c) -- Ring of the Boxing God : coussin royal, couronne, bague géante flottante à pierre lumineuse
	local m = c.model
	local y = cosmicPlinth(c)
	local velvet = C3(90, 30, 140)
	bx(m, 3.4, 0.9, 3.4, 0, y, 0, velvet)
	bx(m, 3.5, 0.14, 3.5, 0, y + 0.9, 0, SG)
	for _, sx in ipairs({-1, 1}) do
		for _, sz in ipairs({-1, 1}) do
			bx(m, 0.3, 0.5, 0.3, sx * 1.7, y + 0.2, sz * 1.7, SG)
		end
	end
	local cy = y + 1.04
	for k = 0, 9 do
		local a = k / 10 * 2 * PI
		local h = (k % 2 == 0) and 0.9 or 0.55
		bx(m, 0.4, h, 0.4, math.cos(a) * 0.9, cy, math.sin(a) * 0.9, SG)
		if k % 2 == 0 then
			bx(m, 0.22, 0.22, 0.22, math.cos(a) * 0.9, cy + h, math.sin(a) * 0.9, SM2, NEON)
		end
	end
	local rc = CFrame.new(0, cy + 3.4, 0)
	pixelArt(m, RING_HOLLOW, rc, 0.38, 0.6, SG)
	pixelArt(m, RING_HOLLOW, rc * CFrame.new(0, 0, -0.33), 0.38, 0.08, SW, NEON)
	gem(m, rc * CFrame.new(0, 2.2, 0), 1.4, SW, NEON)
	for _, sd in ipairs({-1, 1}) do
		gem(m, rc * CFrame.new(sd * 0.9, 1.6, -0.2), 0.5, SC, NEON)
	end
	halo(m, rc * CFrame.Angles(PI / 2, 0, 0), 2.4, 16, 0.2, SV)
end
ItemVisuals.SecretBuilders = secret

function ItemVisuals.BuildItem(item)
	local rarity = Config.Rarities[item.Rarity]
	local model = Instance.new("Model")
	model.Name = item.Id
	local pivot = mk(model, BLOCK, V(0.2, 0.2, 0.2), CFrame.new(0, 0, 0), C3(255, 255, 255))
	pivot.Transparency = 1
	local c = {
		model = model,
		R = item.Rarity,
		metal = rarity.Metal,
		mat = rarity.MetalMaterial,
		accent = rarity.Color,
		dark = C3(30, 30, 38),
		darkMetal = rarity.Metal:Lerp(Color3.new(0, 0, 0), 0.4),
		lightMetal = rarity.Metal:Lerp(Color3.new(1, 1, 1), 0.35),
	}
	if item.Rarity == #Config.Rarities and secret[item.Kind] then
		secret[item.Kind](c)
	elseif item.Kind == "trophy" then
		buildTrophy(c)
	elseif item.Kind == "medal" then
		buildMedal(c)
	elseif item.Kind == "statue" then
		buildStatue(c)
	elseif item.Kind == "gloves" then
		buildGloves(c)
	elseif item.Kind == "ring" then
		buildRing(c)
	else
		buildBelt(c)
	end

	-- aura de rareté : lumière dès l'Uncommun, étincelles dès le Très rare
	local R = item.Rarity
	local aura = mk(model, BLOCK, V(0.2, 0.2, 0.2), CFrame.new(0, 3.2, 0), C3(255, 255, 255))
	aura.Transparency = 1
	if R >= 2 then
		local light = Instance.new("PointLight")
		light.Color = rarity.Color
		light.Brightness = 0.5 + 0.2 * R
		light.Range = 8 + 2 * R
		light.Parent = aura
	end
	if R >= 4 then
		local sparks = Instance.new("ParticleEmitter")
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.Color = ColorSequence.new(rarity.Color, C3(255, 255, 255))
		sparks.LightEmission = 1
		sparks.Rate = 2 + 2.5 * R
		sparks.Lifetime = NumberRange.new(1.2, 2.2)
		sparks.Speed = NumberRange.new(0.6, 2)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0)})
		sparks.Acceleration = Vector3.new(0, 1.6, 0)
		sparks.Parent = aura
	end
	model.PrimaryPart = pivot
	return model
end

local function itemLabel(adornee, item)
	local rarity = Config.Rarities[item.Rarity]
	local bb = Instance.new("BillboardGui")
	bb.Adornee = adornee
	bb.Size = UDim2.fromOffset(320, 70)
	bb.StudsOffsetWorldSpace = V(0, 15, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 6000
	bb.Parent = adornee

	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0.6, 0)
	name.Font = Enum.Font.GothamBlack
	name.TextScaled = true
	name.TextColor3 = rarity.Color
	name.TextStrokeTransparency = 0
	name.Text = item.Name
	name.Parent = bb

	local sub = Instance.new("TextLabel")
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromScale(0, 0.6)
	sub.Size = UDim2.new(1, 0, 0.4, 0)
	sub.Font = Enum.Font.GothamBold
	sub.TextScaled = true
	sub.TextColor3 = Color3.new(1, 1, 1)
	sub.TextStrokeTransparency = 0.2
	sub.Text = rarity.Caps
	sub.Parent = bb
end

-- Ambiance cinéma : ralenti pendant la jauge, effets de caméra --------------------------------
local Lighting = game:GetService("Lighting")

local cinema = {focusTarget = 0, focusLevel = 0, fovTarget = nil, fovSpeed = 4, slowActive = false, dofDistance = nil, speed = 0, speedTarget = 0}
local speedLines
local cinemaGui, colorEffect, depthEffect, bars, edges, flashFrame

local function setupCinema()
	if cinemaGui and cinemaGui.Parent then
		if cinema.windPart and not cinema.windPart.Parent and workspace.CurrentCamera then
			cinema.windPart.Parent = workspace.CurrentCamera
		end
		return
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	cinemaGui = Instance.new("ScreenGui")
	cinemaGui.Name = "CinemaGui"
	cinemaGui.IgnoreGuiInset = true
	cinemaGui.ResetOnSpawn = false
	cinemaGui.DisplayOrder = -1 -- sous l'interface du jeu
	cinemaGui.Parent = playerGui

	-- bandes de cinéma
	bars = {}
	for _, anchor in ipairs({0, 1}) do
		local f = Instance.new("Frame")
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, anchor)
		f.Position = UDim2.fromScale(0, anchor)
		f.Size = UDim2.fromScale(1, 0)
		f.Parent = cinemaGui
		table.insert(bars, f)
	end

	-- vignette : 4 dégradés sur les bords de l'écran
	edges = {}
	local defs = {
		{Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(0.28, 1), 0},
		{Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(0.28, 1), 180},
		{Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.3), 90},
		{Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.3), 270},
	}
	for _, d in ipairs(defs) do
		local f = Instance.new("Frame")
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BorderSizePixel = 0
		f.AnchorPoint = d[1]
		f.Position = d[2]
		f.Size = d[3]
		f.BackgroundTransparency = 1
		f.Parent = cinemaGui
		local g = Instance.new("UIGradient")
		g.Rotation = d[4]
		g.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1)})
		g.Parent = f
		table.insert(edges, f)
	end

	flashFrame = Instance.new("Frame")
	flashFrame.Size = UDim2.fromScale(1, 1)
	flashFrame.BackgroundColor3 = Color3.new(1, 1, 1)
	flashFrame.BackgroundTransparency = 1
	flashFrame.BorderSizePixel = 0
	flashFrame.ZIndex = 10
	flashFrame.Parent = cinemaGui

	-- impression de vitesse (remplace les traits dessinés à l'écran) : un léger flou de mouvement
	-- et de fines traînées d'air posées dans le monde, que la caméra dépasse à toute vitesse
	speedLines = Lighting:FindFirstChild("CinemaSpeedBlur")
	if not speedLines then
		speedLines = Instance.new("BlurEffect")
		speedLines.Name = "CinemaSpeedBlur"
		speedLines.Size = 0
		speedLines.Parent = Lighting
	end
	local windPart = Instance.new("Part")
	windPart.Name = "WindStreaks"
	windPart.Anchored = true
	windPart.CanCollide = false
	windPart.CanQuery = false
	windPart.CanTouch = false
	windPart.Transparency = 1
	windPart.Size = Vector3.new(34, 20, 14)
	windPart.Parent = workspace.CurrentCamera
	local wind = Instance.new("ParticleEmitter")
	wind.Name = "Wind"
	wind.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	wind.Shape = Enum.ParticleEmitterShape.Box
	wind.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	wind.EmissionDirection = Enum.NormalId.Back -- vers la caméra
	wind.Orientation = Enum.ParticleOrientation.VelocityParallel
	wind.Speed = NumberRange.new(30, 45)
	wind.Lifetime = NumberRange.new(0.35, 0.6)
	wind.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.25)})
	wind.Squash = NumberSequence.new(2.6) -- très allongées : de fines traînées, pas des points
	wind.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.55), NumberSequenceKeypoint.new(1, 1)})
	wind.Color = ColorSequence.new(Color3.fromRGB(235, 242, 255))
	wind.LightEmission = 0.2
	wind.Rate = 0
	wind.Parent = windPart
	cinema.windPart, cinema.wind = windPart, wind

	colorEffect = Lighting:FindFirstChild("CinemaColor")
	if not colorEffect then
		colorEffect = Instance.new("ColorCorrectionEffect")
		colorEffect.Name = "CinemaColor"
		colorEffect.Parent = Lighting
	end
	depthEffect = Lighting:FindFirstChild("CinemaDepth")
	if not depthEffect then
		depthEffect = Instance.new("DepthOfFieldEffect")
		depthEffect.Name = "CinemaDepth"
		depthEffect.FocusDistance = 14
		depthEffect.InFocusRadius = 26
		depthEffect.NearIntensity = 0
		depthEffect.FarIntensity = 0
		depthEffect.Parent = Lighting
	end
end

local function ensureLoop()
	if cinema.loop then return end
	cinema.loop = RunService.RenderStepped:Connect(function(dt)
		setupCinema()
		local camera = workspace.CurrentCamera

		-- niveau de "focus" (ralenti) vers sa cible
		local target = cinema.focusTarget
		local rate = target > cinema.focusLevel and 2.0 or 3.5
		if cinema.focusLevel < target then
			cinema.focusLevel = math.min(cinema.focusLevel + rate * dt, target)
		elseif cinema.focusLevel > target then
			cinema.focusLevel = math.max(cinema.focusLevel - rate * dt, target)
		end
		local l = cinema.focusLevel
		local pulse = 0.5 + 0.5 * math.sin(os.clock() * 4) -- la vignette bat comme un cœur
		for _, bar in ipairs(bars) do
			bar.Size = UDim2.fromScale(1, 0.085 * l)
		end
		for _, edge in ipairs(edges) do
			edge.BackgroundTransparency = 1 - l * (0.7 + 0.3 * pulse)
		end
		colorEffect.Saturation = -0.4 * l
		colorEffect.Contrast = 0.15 * l
		colorEffect.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(195, 215, 255), l)
		if cinema.impactUntil and os.clock() < cinema.impactUntil then
			-- image d'impact : noir et blanc ultra contrasté, comme une case de manga
			colorEffect.Saturation = -1
			colorEffect.Contrast = 1.6
			colorEffect.Brightness = 0.12
			colorEffect.TintColor = cinema.impactTint or Color3.new(1, 1, 1)
		else
			colorEffect.Brightness = 0
		end
		depthEffect.FarIntensity = 0.65 * l
		-- mise au point imposée (sur le gant, puis sur l'objet) : arrière-plan flou
		if cinema.dofDistance then
			depthEffect.FocusDistance = cinema.dofDistance
			depthEffect.InFocusRadius = 16
			depthEffect.NearIntensity = 0.2
			depthEffect.FarIntensity = math.max(depthEffect.FarIntensity, 0.5)
		else
			depthEffect.FocusDistance = 14
			depthEffect.InFocusRadius = 26
			depthEffect.NearIntensity = 0
		end
		-- lignes de vitesse
		cinema.speed += (cinema.speedTarget - cinema.speed) * math.min(1, dt * 8)
		local sp = cinema.speed
		local now = os.clock()
		speedLines.Size = 0 -- pas de flou (l'utilisateur ne le veut pas) : seules les traînées d'air restent
		if cinema.windPart and cinema.windPart.Parent and camera then
			-- les traînées naissent devant la caméra, hors du centre de l'image (le coussin reste net)
			cinema.windPart.CFrame = camera.CFrame * CFrame.new(0, 0, -30)
			cinema.wind.Rate = (sp > 0.05 and not ItemVisuals.LowGraphics) and 90 * sp or 0
		elseif camera and sp > 0.05 then
			setupCinema()
		end

		-- ralenti : les animations du personnage tombent à 25 % de leur vitesse
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if animator then
			if l > 0.02 then
				cinema.slowActive = true
				for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
					track:AdjustSpeed(1 - 0.75 * l)
				end
			elseif cinema.slowActive then
				cinema.slowActive = false
				for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
					track:AdjustSpeed(1)
				end
			end
		end

		-- champ de vision : se resserre pendant le ralenti, ou valeur imposée par le coup
		if camera then
			cinema.baseFov = cinema.baseFov or camera.FieldOfView
			local want = cinema.fovTarget or (cinema.baseFov - 12 * l)
			camera.FieldOfView += (want - camera.FieldOfView) * math.min(1, dt * cinema.fovSpeed)
		end
	end)
end

function ItemVisuals.EnterFocus()
	ensureLoop()
	cinema.focusTarget = 1
	cinema.fovTarget = nil
	cinema.fovSpeed = 2.5
end

function ItemVisuals.ExitFocus()
	cinema.focusTarget = 0
end

-- maintient une partie de l'ambiance (bandes, vignette, couleurs) pendant le coup
function ItemVisuals.SetFocus(target)
	ensureLoop()
	cinema.focusTarget = target
end

-- distance de mise au point (nil = automatique)
function ItemVisuals.SetDof(distance)
	cinema.dofDistance = distance
end

-- intensité des lignes de vitesse (0 à 1)
function ItemVisuals.SpeedLines(level)
	ensureLoop()
	cinema.speedTarget = level
end

function ItemVisuals.SetFov(fov, speed)
	ensureLoop()
	cinema.fovTarget = fov
	cinema.fovSpeed = speed or 8
end

function ItemVisuals.ClearFov(speed)
	cinema.fovTarget = nil
	cinema.fovSpeed = speed or 4
end

function ItemVisuals.Flash(intensity, duration, color)
	ensureLoop()
	setupCinema()
	flashFrame.BackgroundColor3 = color or Color3.new(1, 1, 1)
	flashFrame.BackgroundTransparency = 1 - math.clamp(intensity, 0, 1)
	TweenService:Create(flashFrame, TweenInfo.new(duration), {BackgroundTransparency = 1}):Play()
end

local shakeAmp, shakeStart, shakeDur = 0, 0, 0
function ItemVisuals.Shake(amplitude, duration)
	shakeAmp, shakeStart, shakeDur = amplitude, os.clock(), duration
end
RunService:BindToRenderStep("CinemaShake", Enum.RenderPriority.Camera.Value + 1, function()
	local elapsed = os.clock() - shakeStart
	if elapsed < shakeDur then
		local k = (1 - elapsed / shakeDur) ^ 2 * shakeAmp -- amplitude en degrés, qui s'éteint
		local camera = workspace.CurrentCamera
		camera.CFrame = camera.CFrame * CFrame.Angles(
			math.rad((math.random() - 0.5) * 2 * k),
			math.rad((math.random() - 0.5) * 2 * k),
			math.rad((math.random() - 0.5) * k)
		)
	end
end)

-- Impact : suspense, puis l'objet se révèle petit à petit ---------------------------------------
-- L'objet apparaît en silhouette noire. Un halo monte les raretés une à une (Commun, Peu commun...)
-- jusqu'à la vraie, puis l'objet se colore de bas en haut. Plus c'est rare, plus le suspense dure.
local STEP = 0.5 -- durée de chaque palier du halo
local ROULETTE = Config.RouletteTime

local function suspenseTime(rarity)
	return ROULETTE + 0.4 + rarity * STEP + 0.35
end

local function revealTime(rarity)
	return 0.6 + 0.08 * rarity
end

-- temps entre l'impact et la fin de la révélation (retarde aussi l'annonce de l'objet)
function ItemVisuals.GetRevealDelay(rarity)
	return Config.GetRevealDelay(rarity)
end

function ItemVisuals.Impact(info)
	local item = Config.ItemsById[info.itemId]
	if not item then return end
	local R = item.Rarity
	local rarity = Config.Rarities[R]
	local pos = info.target
	local folder = getFolder()
	local white = Color3.new(1, 1, 1)

	local function ring(color, startSize, endSize, duration, thickness)
		local p = mk(folder, CYL, V(thickness, startSize, startSize), CFrame.new(pos + V(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2), color, Enum.Material.Neon)
		p.Transparency = 0.1
		TweenService:Create(p, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = V(thickness, endSize, endSize),
			Transparency = 1,
		}):Play()
		Debris:AddItem(p, duration + 0.2)
	end

	local function burst(color, count)
		local emitterPart = mk(folder, BLOCK, V(1, 1, 1), CFrame.new(pos + V(0, 1, 0)), white)
		emitterPart.Transparency = 1
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Color = ColorSequence.new(color)
		pe.LightEmission = 1
		pe.Lifetime = NumberRange.new(0.6, 1.1)
		pe.Speed = NumberRange.new(25, 55)
		pe.SpreadAngle = Vector2.new(70, 70)
		pe.Acceleration = V(0, -70, 0)
		pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 0)})
		pe.Rate = 0
		pe.Parent = emitterPart
		pe:Emit(count)
		Debris:AddItem(emitterPart, 2)
	end

	-- impact au sol : seulement du blanc, rien ne trahit la rareté
	ring(white, 3, 36, 0.5, 0.4)
	burst(white, 18)

	-- orientation fixe : face avant tournée vers le lanceur (le coussin arrive de la planche, en +Z)
	local faceRot = CFrame.new()
	do
		local thrower = info.userId and Players:GetPlayerByUserId(info.userId)
		local root = thrower and thrower.Character and thrower.Character:FindFirstChild("HumanoidRootPart")
		local from = root and root.Position or (pos + V(0, 0, 50))
		local flat = V(from.X - pos.X, 0, from.Z - pos.Z)
		if flat.Magnitude > 0.1 then
			faceRot = CFrame.lookAt(V(), flat.Unit).Rotation
		end
	end

	-- l'objet en silhouette noire
	local model = ItemVisuals.BuildItem(item)
	model.Parent = folder
	model:ScaleTo(1.6)
	local primary = model.PrimaryPart

	local parts, original, origT = {}, {}, {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			original[d] = {d.Color, d.Material}
			origT[d] = d.Transparency
			d.Transparency = 1 -- le vrai objet reste caché pendant la roulette
			d.Color = Color3.fromRGB(8, 8, 10)
			d.Material = Enum.Material.SmoothPlastic
		end
	end
	table.sort(parts, function(a, b)
		return a.Position.Y < b.Position.Y -- révélation de bas en haut
	end)

	local qBoard = Instance.new("BillboardGui")
	qBoard.Adornee = primary
	qBoard.Size = UDim2.fromOffset(120, 120)
	qBoard.StudsOffsetWorldSpace = V(0, 15, 0)
	qBoard.AlwaysOnTop = true
	qBoard.MaxDistance = 6000
	qBoard.Parent = primary
	local question = Instance.new("TextLabel")
	question.BackgroundTransparency = 1
	question.Size = UDim2.fromScale(1, 1)
	question.Font = Enum.Font.GothamBlack
	question.TextScaled = true
	question.TextColor3 = white
	question.TextStrokeTransparency = 0
	question.Text = "?"
	question.Parent = qBoard
	qBoard.Enabled = false -- plus de point d'interrogation au-dessus de l'objet pendant la révélation

	local glow = Instance.new("PointLight")
	glow.Range = 32
	glow.Brightness = 0
	glow.Color = white
	glow.Parent = primary

	-- dalle lumineuse pixel posée au sol, sous l'objet : elle prend la couleur de chaque rareté du suspense
	local pad = mk(folder, BLOCK, V(10, 0.12, 10), CFrame.new(pos + V(0, 0.08, 0)), white, Enum.Material.Neon)
	pad.Transparency = 0.35
	local padInner = mk(folder, BLOCK, V(8.2, 0.14, 8.2), CFrame.new(pos + V(0, 0.09, 0)), Color3.fromRGB(14, 12, 22))
	for _, k in ipairs({{-1, -1}, {1, -1}, {-1, 1}, {1, 1}}) do
		local corner = mk(pad, BLOCK, V(1.2, 0.16, 1.2), CFrame.new(pos + V(k[1] * 4.4, 0.1, k[2] * 4.4)), white, Enum.Material.Neon)
		corner.Parent = pad
	end
	local function padColor(col)
		pad.Color = col
		for _, cp in ipairs(pad:GetChildren()) do
			if cp:IsA("BasePart") then cp.Color = col end
		end
	end
	Debris:AddItem(pad, suspenseTime(R) + revealTime(R) + 3.4)
	Debris:AddItem(padInner, suspenseTime(R) + revealTime(R) + 3.4)

	local tSus, tRev = suspenseTime(R), revealTime(R)

	-- roulette : des silhouettes noires d'autres objets défilent de plus en plus lentement
	local rng = Random.new()
	local decoy, nextSwap, lastDecoyId
	local black = Color3.fromRGB(8, 8, 10)
	local t0 = os.clock()
	local last = t0
	local angle = 0
	local stepsDone = 0
	local revealStarted, labelShown = false, false
	local beam
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local t, dt = now - t0, now - last
		last = now
		if not model.Parent then
			if decoy then decoy:Destroy() end
			conn:Disconnect()
			return
		end
		if t > tSus + tRev + 3.2 then
			if decoy then decoy:Destroy() end
			conn:Disconnect()
			model:Destroy()
			return
		end

		local inRoulette = t < ROULETTE
		if inRoulette then
			if not nextSwap or t >= nextSwap then
				if decoy then decoy:Destroy() end
				local pick
				repeat
					pick = Config.Items[rng:NextInteger(1, #Config.Items)]
				until pick.Id ~= info.itemId and pick.Id ~= lastDecoyId
				lastDecoyId = pick.Id
				decoy = ItemVisuals.BuildItem(pick)
				decoy.Parent = folder
				decoy:ScaleTo(1.6)
				for _, d in ipairs(decoy:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Color = black
						d.Material = Enum.Material.SmoothPlastic
					end
				end
				-- le rythme ralentit : 0,07 s au début, jusqu'à ~0,4 s à la fin
				nextSwap = t + 0.07 + 0.33 * (t / ROULETTE) ^ 2
				question.Rotation = rng:NextNumber(-12, 12)
			end
		elseif decoy then
			-- fin de la roulette : le vrai objet prend la place, en silhouette noire
			decoy:Destroy()
			decoy = nil
			for d, tr in pairs(origT) do
				if d.Parent then
					d.Transparency = tr
				end
			end
			ring(white, 2, 22, 0.45, 0.25)
		end

		-- le halo grimpe les raretés une à une jusqu'à la vraie
		while not revealStarted and stepsDone < R and t >= ROULETTE + 0.4 + (stepsDone) * STEP do
			stepsDone += 1
			local tier = Config.Rarities[stepsDone]
			glow.Color = tier.Color
			glow.Brightness = 5
			TweenService:Create(glow, TweenInfo.new(STEP * 0.9), {Brightness = 0.8}):Play()
			question.TextColor3 = tier.Color
			padColor(tier.Color)
			ring(tier.Color, 2, 14 + stepsDone * 3, 0.55, 0.25)
		end

		local ramp = math.clamp((t - ROULETTE) / math.max(tSus - ROULETTE, 0.1), 0, 1)
		-- l'objet sort du sol à l'endroit où le coussin a atterri, puis reste posé dessus
		local emerge = math.min(t / 0.45, 1)
		local h = 0.15 - 8 * (1 - emerge) ^ 2
		local shake = revealStarted and 0 or (0.04 + 0.22 * ramp)
		-- l'objet ne tourne pas : il fait face au joueur qui l'a gagné (sa face avant est -Z)
		local pivotCF = CFrame.new(pos + V(math.sin(t * 47) * shake, h, math.cos(t * 53) * shake)) * faceRot
		model:PivotTo(pivotCF)
		if decoy then
			decoy:PivotTo(pivotCF)
		end
		if not revealStarted then
			question.Rotation = math.sin(t * 9) * 8
		end

		-- révélation
		if not revealStarted and t >= tSus then
			revealStarted = true
			qBoard:Destroy()
			if info.userId and info.userId == Players.LocalPlayer.UserId then
				ItemVisuals.Flash(0.3 + 0.06 * R, 0.35, rarity.Color)
				ItemVisuals.Shake(0.2 + 0.04 * R, 0.35)
			end

			padColor(rarity.Color)
			pad.Transparency = 0.15
			local flash = mk(folder, BALL, V(4, 4, 4), CFrame.new(pos + V(0, 4, 0)), white, Enum.Material.Neon)
			TweenService:Create(flash, TweenInfo.new(0.5), {Size = V(26, 26, 26), Transparency = 1}):Play()
			Debris:AddItem(flash, 0.6)
			ring(white, 2, 40, 0.6, 0.3)
			ring(rarity.Color, 2, 60, 0.9, 0.3)
			burst(rarity.Color, 20 + R * 12)

			glow.Color = rarity.Color
			glow.Brightness = 6
			TweenService:Create(glow, TweenInfo.new(1.2), {Brightness = 2}):Play()

			if R >= 4 then
				beam = mk(folder, CYL, V(140, 3, 3), CFrame.new(pos + V(0, 70, 0)) * CFrame.Angles(0, 0, math.pi / 2), rarity.Color, Enum.Material.Neon)
				beam.Transparency = 0.55
				TweenService:Create(beam, TweenInfo.new(3.5), {Transparency = 1}):Play()
				Debris:AddItem(beam, 3.8)
			end

			-- les pièces se colorent petit à petit, de bas en haut
			for i, part in ipairs(parts) do
				task.delay((i - 1) / math.max(#parts, 1) * tRev * 0.7, function()
					if part.Parent then
						part.Material = original[part][2]
						TweenService:Create(part, TweenInfo.new(tRev * 0.35), {Color = original[part][1]}):Play()
					end
				end)
			end
		end

		if revealStarted and not labelShown and t >= tSus + tRev then
			labelShown = true
			itemLabel(primary, item)
		end

		if beam and beam.Parent and R == 8 then
			beam.Color = Color3.fromHSV((t * 0.6) % 1, 0.7, 1)
		end
	end)
end

-- Coussin de punching-ball : seulement le coussin, sans barre ni chaîne ---------------------------
local BAG_RED = C3(196, 32, 38)
local BAG_STRAP = C3(24, 24, 28)
local BAG_GOLD = C3(255, 205, 50)

local function easeInOut(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local bagBuilders = {}
local function bagPart(c, size, cf, color, material)
	local p = mk(c.m, BLOCK, size, cf, color, material)
	if c.data.Reflect and material == c.mat then
		p.Reflectance = c.data.Reflect
	end
	return p
end

-- 1 : sac classique carré (gros bloc rembourré, sangles, liseré)
bagBuilders[1] = function(c)
	local d = c.data
	bagPart(c, V(2.6, 4.2, 2.6), CFrame.new(0, 0, 0), d.Main, c.mat)
	for _, z in ipairs({-1.3, 1.3}) do
		bagPart(c, V(2.1, 3.0, 0.2), CFrame.new(0, 0, z), d.Light, c.mat)
	end
	for _, x in ipairs({-1.3, 1.3}) do
		bagPart(c, V(0.2, 3.0, 2.1), CFrame.new(x, 0, 0), d.Light, c.mat)
	end
	for _, sign in ipairs({-1, 1}) do
		bagPart(c, V(2.9, 0.5, 2.9), CFrame.new(0, sign * 2.3, 0), d.Cap)
		bagPart(c, V(2.3, 0.2, 2.3), CFrame.new(0, sign * 2.58, 0), d.Cap)
	end
	for _, y in ipairs({-1.4, 1.4}) do
		bagPart(c, V(2.92, 0.3, 2.92), CFrame.new(0, y, 0), d.Strap)
	end
	bagPart(c, V(3.04, 0.18, 3.04), CFrame.new(0, 0, 0), d.Accent, c.accentMat)
	for _, x in ipairs({-0.85, 0.85}) do
		bagPart(c, V(0.08, 2.2, 0.1), CFrame.new(x, 0, -1.4), C3(245, 245, 245))
	end
	bagPart(c, V(0.8, 0.8, 0.14), CFrame.new(0, 0, -1.58) * CFrame.Angles(0, 0, math.rad(45)), d.Accent, c.accentMat)
end

-- 2 : poire de vitesse (blocs empilés qui s'élargissent vers le bas, suspendue à sa plaque)
bagBuilders[2] = function(c)
	local d = c.data
	bagPart(c, V(2.6, 0.3, 2.6), CFrame.new(0, 2.3, 0), d.Cap)
	bagPart(c, V(0.2, 0.6, 0.2), CFrame.new(0, 1.9, 0), d.Strap)
	local widths = {1.1, 1.7, 2.3, 2.9, 2.5}
	local ys = {1.45, 0.75, 0.05, -0.65, -1.4}
	for i, w in ipairs(widths) do
		bagPart(c, V(w, 0.74, w), CFrame.new(0, ys[i], 0), i % 2 == 1 and d.Main or d.Light, c.mat)
	end
	for i = 1, #ys - 1 do
		local w = math.max(widths[i], widths[i + 1]) + 0.12
		bagPart(c, V(w, 0.1, w), CFrame.new(0, (ys[i] + ys[i + 1]) / 2, 0), d.Accent, c.accentMat)
	end
	bagPart(c, V(1.2, 0.4, 1.2), CFrame.new(0, -1.9, 0), d.Cap)
	bagPart(c, V(0.6, 0.6, 0.1), CFrame.new(0, 0.05, -1.52) * CFrame.Angles(0, 0, math.rad(45)), d.Accent, c.accentMat)
end

-- 3 : mannequin d'entraînement (jambes, torse, bras, tête, plastron)
bagBuilders[3] = function(c)
	local d = c.data
	bagPart(c, V(3.2, 0.4, 3.0), CFrame.new(0, -2.2, 0), d.Cap)
	for _, x in ipairs({-0.55, 0.55}) do
		bagPart(c, V(0.95, 1.4, 1.0), CFrame.new(x, -1.3, 0), d.Main, c.mat)
	end
	bagPart(c, V(2.2, 0.3, 1.4), CFrame.new(0, -0.5, 0), d.Accent, c.accentMat)
	bagPart(c, V(2.1, 1.7, 1.3), CFrame.new(0, 0.45, 0), d.Main, c.mat)
	bagPart(c, V(1.3, 0.9, 0.12), CFrame.new(0, 0.5, -0.74), d.Light, c.mat)
	for _, x in ipairs({-1.4, 1.4}) do
		bagPart(c, V(0.65, 1.6, 0.65), CFrame.new(x, 0.35, 0), d.Main, c.mat)
		bagPart(c, V(0.8, 0.8, 0.8), CFrame.new(x, -0.65, 0), d.Light, c.mat)
	end
	bagPart(c, V(1.3, 1.2, 1.3), CFrame.new(0, 1.9, 0), d.Light, c.mat)
	bagPart(c, V(0.9, 0.22, 0.1), CFrame.new(0, 1.95, -0.68), d.Cap)
end

-- 4 : sac sur pied (socle lesté, mât, gros cylindre carré)
bagBuilders[4] = function(c)
	local d = c.data
	bagPart(c, V(3.4, 0.5, 3.4), CFrame.new(0, -2.15, 0), d.Cap)
	bagPart(c, V(2.9, 0.8, 2.9), CFrame.new(0, -1.5, 0), d.Light, c.mat)
	bagPart(c, V(3.0, 0.14, 3.0), CFrame.new(0, -1.1, 0), d.Accent, c.accentMat)
	bagPart(c, V(0.6, 1.0, 0.6), CFrame.new(0, -0.55, 0), d.Strap)
	bagPart(c, V(2.2, 2.8, 2.2), CFrame.new(0, 1.2, 0), d.Main, c.mat)
	bagPart(c, V(2.4, 0.3, 2.4), CFrame.new(0, 2.6, 0), d.Cap)
	for _, y in ipairs({0.4, 1.9}) do
		bagPart(c, V(2.34, 0.25, 2.34), CFrame.new(0, y, 0), d.Strap)
	end
	bagPart(c, V(1.6, 2.0, 0.1), CFrame.new(0, 1.2, -1.16), d.Light, c.mat)
	bagPart(c, V(0.6, 0.6, 0.1), CFrame.new(0, 1.2, -1.24) * CFrame.Angles(0, 0, math.rad(45)), d.Accent, c.accentMat)
end

-- 5 : tour de pneus (cinq pneus empilés, bande centrale, axe qui dépasse)
bagBuilders[5] = function(c)
	local d = c.data
	for i = 0, 4 do
		local y = -1.85 + i * 0.92
		disc(c.m, "Y", 3.0 - (i % 2) * 0.12, 0.88, CFrame.new(0, y, 0), (i % 2 == 0) and d.Cap or d.Main, c.mat)
	end
	disc(c.m, "Y", 3.18, 0.16, CFrame.new(0, 0.0, 0), d.Accent, c.accentMat)
	bagPart(c, V(0.6, 0.9, 0.6), CFrame.new(0, 2.5, 0), d.Strap)
	bagPart(c, V(1.4, 0.2, 1.4), CFrame.new(0, 2.05, 0), d.Accent, c.accentMat)
end

-- 6 : cube doré massif (piliers d'angle, couronne à pointes, blason)
bagBuilders[6] = function(c)
	local d = c.data
	bagPart(c, V(3.6, 0.5, 3.6), CFrame.new(0, -2.15, 0), d.Cap)
	bagPart(c, V(3.0, 3.0, 3.0), CFrame.new(0, -0.4, 0), d.Main, c.mat)
	bagPart(c, V(2.3, 2.3, 0.14), CFrame.new(0, -0.4, -1.55), d.Light, c.mat)
	for _, x in ipairs({-1.5, 1.5}) do
		for _, z in ipairs({-1.5, 1.5}) do
			bagPart(c, V(0.5, 3.4, 0.5), CFrame.new(x, -0.4, z), d.Strap, c.accentMat)
		end
	end
	bagPart(c, V(3.1, 0.3, 3.1), CFrame.new(0, 1.3, 0), d.Cap)
	for _, x in ipairs({-1.3, 1.3}) do
		for _, z in ipairs({-1.3, 1.3}) do
			bagPart(c, V(0.45, 0.9, 0.45), CFrame.new(x, 1.9, z), d.Accent, c.accentMat)
		end
	end
	bagPart(c, V(0.6, 1.3, 0.6), CFrame.new(0, 2.05, 0), d.Accent, c.accentMat)
	bagPart(c, V(0.9, 0.9, 0.12), CFrame.new(0, -0.4, -1.66) * CFrame.Angles(0, 0, math.rad(45)), d.Accent, c.accentMat)
end

-- 7 : grand cristal flottant (losange central, pointes en croix, éclats autour)
bagBuilders[7] = function(c)
	local d = c.data
	local rot = CFrame.Angles(math.rad(45), 0, math.rad(45))
	bagPart(c, V(2.4, 0.4, 2.4), CFrame.new(0, -2.2, 0), d.Cap)
	bagPart(c, V(1.4, 0.3, 1.4), CFrame.new(0, -1.85, 0), d.Light, c.mat)
	bagPart(c, V(2.1, 2.1, 2.1), CFrame.new(0, 0.4, 0) * rot, d.Main, c.mat)
	bagPart(c, V(0.6, 4.0, 0.6), CFrame.new(0, 0.4, 0), d.Light, c.mat)
	bagPart(c, V(0.5, 0.5, 3.4), CFrame.new(0, 0.4, 0), d.Light, c.mat)
	bagPart(c, V(3.4, 0.4, 0.4), CFrame.new(0, 0.4, 0), d.Light, c.mat)
	for _, o in ipairs({{-2.0, 1.3}, {2.0, 1.3}, {-1.8, -0.6}, {1.8, -0.6}}) do
		bagPart(c, V(0.6, 0.6, 0.6), CFrame.new(o[1], o[2], 0) * rot, d.Accent, c.mat)
	end
end

-- 8 : noyau cosmique flottant (cube néon, anneaux inclinés, satellites)
bagBuilders[8] = function(c)
	local d = c.data
	local neon = Enum.Material.Neon
	bagPart(c, V(2.0, 0.3, 2.0), CFrame.new(0, -2.25, 0), d.Cap)
	ringY(c.m, CFrame.new(0, -1.95, 0), 1.2, 0.14, 12, d.Accent, neon, true)
	local rot = CFrame.Angles(0, math.rad(45), 0)
	bagPart(c, V(2.0, 2.0, 2.0), CFrame.new(0, 0.3, 0) * rot, d.Main, neon)
	bagPart(c, V(2.2, 0.14, 2.2), CFrame.new(0, 0.3, 0) * rot, d.Accent, neon)
	ringY(c.m, CFrame.new(0, 0.3, 0), 2.5, 0.2, 16, d.Accent, neon, true)
	ringY(c.m, CFrame.new(0, 0.3, 0) * CFrame.Angles(math.rad(60), 0, 0), 2.1, 0.16, 14, d.Strap, neon, true)
	for _, o in ipairs({{2.4, 1.4, 0}, {-2.4, -0.8, 0}, {0, 1.9, 1.8}, {0, -1.1, -1.9}}) do
		bagPart(c, V(0.4, 0.4, 0.4), CFrame.new(o[1], o[2], o[3]) * rot, C3(255, 255, 255), neon)
	end
end

function ItemVisuals.BuildBag(parent, tier)
	-- 8 sacs de formes différentes (pas de simples changements de couleur) ; couleurs et effets viennent de Config.Bags
	tier = Config.Bags[tier or 1] and (tier or 1) or 1
	local data = Config.Bags[tier]
	local model = Instance.new("Model")
	model.Name = "Coussin"
	local pivot = mk(model, BLOCK, V(0.2, 0.2, 0.2), CFrame.new(), C3(255, 255, 255))
	pivot.Transparency = 1
	local c = {
		m = model, data = data, mat = data.Material,
		accentMat = data.Neon and Enum.Material.Neon or Enum.Material.Metal,
	}
	-- sac riggé (Blender : os Base / Bottom / Mid / Top) : il se déforme par ses os (voir deformBag) ;
	-- SequenceConfig.SkinnedBag = false rend les 8 sacs en pièces d'origine
	local rigTemplate = Config.Sequence.SkinnedBag and game:GetService("ReplicatedStorage"):FindFirstChild("BagRig")
	if rigTemplate then
		local mp = rigTemplate:Clone()
		mp.Name = "Body"
		mp.Color = data.Main
		mp.Material = c.mat or Enum.Material.SmoothPlastic
		mp.Reflectance = data.Reflect or 0
		mp.CFrame = CFrame.new()
		mp.Parent = model
		model:SetAttribute("Skinned", true)
	else
		bagBuilders[tier](c)
	end

	local fx = data.Fx
	if fx then
		local aura = mk(model, BLOCK, V(0.2, 0.2, 0.2), CFrame.new(0, 0.5, 0), C3(255, 255, 255))
		aura.Transparency = 1
		if fx.Light then
			local light = Instance.new("PointLight")
			light.Color = fx.Light
			light.Brightness = fx.Aura and 2.2 or 1.4
			light.Range = fx.Aura and 14 or 10
			light.Parent = aura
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
			pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0)})
			pe.Parent = aura
		end
	end
	model.PrimaryPart = pivot
	model.Parent = parent
	return model
end

-- Position du coussin : devant le POINT DE FRAPPE (fixé par le serveur pendant la séquence : le joueur y arrive
-- en courant), sinon devant le joueur ; à hauteur de poitrine
local BAG_DIST = 3.3
local function bagBase(root)
	local ch = root.Parent
	local strike = ch and ch:GetAttribute("ArmPhase") and ch:GetAttribute("StrikeCF")
	if typeof(strike) == "CFrame" then
		return CFrame.new(strike.Position.X, root.Position.Y, strike.Position.Z) * (strike - strike.Position)
	end
	return root.CFrame
end
local function bagCFrame(root)
	return bagBase(root) * CFrame.new(0, 0.9, -BAG_DIST)
end
ItemVisuals.BagCFrame = bagCFrame
-- repère FIXE du point de frappe (face au couloir) pour les caméras de la séquence : elles ne suivent jamais
-- une rotation du perso (sinon perso et caméra se relancent l'un l'autre en boucle)
-- position du poing (R15 : la main ; R6 : le bout du bras) : la caméra de combat le suit
local function fistPosition(character, side)
	local hand = character:FindFirstChild(side .. "Hand")
	if hand then return hand.Position end
	local arm = character:FindFirstChild(side .. " Arm")
	return arm and (arm.CFrame * CFrame.new(0, -0.9, 0)).Position
end
-- plans de combat, un par coup du combo (décalages dans le repère du point de frappe : Right / Look / Up),
-- Follow = part de la visée donnée au poing ; le plan démarre HIT_LEAD s avant l'impact
local HIT_LEAD = 0.3
local HIT_SHOTS = {
	{Side = "Left", Right = -4.2, Look = 3.4, Up = 0.1, Follow = 0.7, Fov = 60, Roll = -6}, -- jab : avant gauche, à hauteur de poing
	{Side = "Right", Right = 4.4, Look = 3.0, Up = -0.2, Follow = 0.7, Fov = 60, Roll = 7}, -- cross : avant droite, contre-champ
	{Side = "Right", Right = -1.6, Look = 4.2, Up = -1.6, Follow = 0.8, Fov = 66, Roll = -4}, -- uppercut : au ras du sol, on lève les yeux
}

local function strikeBasis(root)
	local s = root.Parent and root.Parent:GetAttribute("StrikeCF")
	return typeof(s) == "CFrame" and s or root.CFrame
end

-- étincelles + anneau de choc au point de contact
local function hitSpark(pos, color, count, ringSize)
	local folder = getFolder()
	local emitterPart = mk(folder, BLOCK, V(0.5, 0.5, 0.5), CFrame.new(pos), color)
	emitterPart.Transparency = 1
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.Lifetime = NumberRange.new(0.25, 0.5)
	pe.Speed = NumberRange.new(14, 32)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0)})
	pe.Rate = 0
	pe.Parent = emitterPart
	pe:Emit(count)
	Debris:AddItem(emitterPart, 1)
	if ringSize and ringSize > 0 then
		local ring = fxDisc(folder, "Z", 1.5, 0.12, CFrame.new(pos), color, Enum.Material.Neon)
		ring.Transparency = 0.1
		TweenService:Create(ring, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = V(0.12, ringSize, ringSize),
			Transparency = 1,
		}):Play()
		Debris:AddItem(ring, 0.5)
	end
end

-- Service du coussin : tant que le serveur marque le joueur "BagActive", le coussin flotte devant lui
-- et encaisse les coups du combo (ressort amorti).
local bags = {} -- [joueur] = {model, offset, vel, born, lastT} ou {released = true}

function ItemVisuals.ReleaseBag(player)
	local st = bags[player]
	if st and st.model then
		st.model:Destroy()
	end
	bags[player] = {released = true}
end

local white = Color3.new(1, 1, 1)
local lastFrame = os.clock()
RunService.RenderStepped:Connect(function()
	local nowClock = os.clock()
	local dt = math.min(nowClock - lastFrame, 0.05)
	lastFrame = nowClock
	local now = workspace:GetServerTimeNow()
	for _, other in ipairs(Players:GetPlayers()) do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local active = root ~= nil and character:GetAttribute("BagActive") == true
		local st = bags[other]
		if st and st.released then
			if not active then
				bags[other] = nil
			end
		elseif active then
			if not st then
				st = {model = ItemVisuals.BuildBag(getFolder(), other:GetAttribute("BagTier") or 1), offset = 0, vel = 0, born = nowClock, lastT = -1}
				bags[other] = st
				-- amplitude de la déformation selon la force du joueur (valeur répliquée par le serveur)
				local ls = other:FindFirstChild("leaderstats")
				local strengthValue = ls and ls:FindFirstChild("Strength")
				local P = Config.GetPunchPower(strengthValue and strengthValue.Value or 0)
				local d = Config.Sequence.BagDeform
				st.model:SetAttribute("DeformGain", (d.Min + (d.Max - d.Min) * P) / d.Max)
				hitSpark(bagCFrame(root).Position, white, 10, 6)
			end
			-- combo : une impulsion à chaque instant de contact
			local phase = character:GetAttribute("ArmPhase")
			local t = phase == "combo" and (now - (character:GetAttribute("ArmPhaseTime") or now)) or -1
			local isLocal = other == Players.LocalPlayer
			local function applyHit(i)
				local last = i == #Config.ComboHits
				st.vel += last and 5 or ((i == 2) and 11 or 8) -- l'uppercut l'envoie surtout vers le haut
				-- le sac s'écrase sous le gant puis reprend sa forme en tremblant (squash & stretch)
				st.sqv = (st.sqv or 0) + (last and 13 or 10)
				hitSpark(bagCFrame(root).Position - root.CFrame.LookVector * 1.5, Color3.fromRGB(255, 235, 150), 9, 4.5)
				GameSounds.Play("Hit", 0.4, 0.96 + 0.04 * i, root)
				if isLocal then
					ItemVisuals.Shake(0.4, 0.12)
				end
			end
			if isLocal and st.hitsDone == nil then
				st.hitsDone, st.due = 0, {}
				table.clear(localHitQueue)
			end
			for i, h in ipairs(Config.ComboHits) do
				if st.lastT < h and t >= h then
					if isLocal then
						st.due[i] = nowClock + 0.15 -- on attend le marqueur de l'animation (secours après 0,15 s)
					else
						applyHit(i)
					end
				end
			end
			if isLocal then
				while #localHitQueue > 0 and st.hitsDone < #Config.ComboHits do
					table.remove(localHitQueue, 1)
					st.hitsDone += 1
					applyHit(st.hitsDone) -- impact exactement quand le poing de l'animation touche
				end
				for i, due in pairs(st.due) do
					if st.hitsDone >= i then
						st.due[i] = nil
					elseif nowClock >= due then
						st.due[i] = nil
						st.hitsDone = i
						applyHit(i)
					end
				end
			end
			st.lastT = t

			local acc = -90 * st.offset - 9 * st.vel
			st.vel += acc * dt
			st.offset += st.vel * dt

			local clock = nowClock
			local hover = 0.12 * math.sin(clock * 1.8)
			local yaw = 0.08 * math.sin(clock * 0.9)
			local tilt = -st.offset * 0.22
			-- jonglage : l'uppercut fait décoller le sac, il flotte au ralenti pendant la jauge,
			-- puis retombe après le clic jusqu'au poing (contact au moment où il part)
			local jy = 0
			if phase == "combo" then
				jy = Config.BagJuggleY(t)
			elseif phase == "throw" then
				jy = Config.BagFallY(now - (character:GetAttribute("ArmPhaseTime") or now), character:GetAttribute("Windup") or Config.PunchWindup)
			end
			local flip = 0.45 * jy / Config.JuggleHeight -- il bascule un peu en l'air
			if jy > 0.05 then hover = hover * 0.3 end
			st.model:PivotTo(bagBase(root) * CFrame.new(0, 0.9 + hover + jy, -BAG_DIST - st.offset) * CFrame.Angles(tilt - flip, yaw, 0))
			-- ressort de déformation (rapide, peu amorti : effet gelée)
			st.sq = st.sq or 0
			st.sqv = st.sqv or 0
			st.sqv += (-420 * st.sq - 11 * st.sqv) * dt
			st.sq += st.sqv * dt
			if st.fullSize and (math.abs(st.sq) > 0.002 or math.abs(st.sqv) > 0.02) then
				ItemVisuals.DeformBag(st.model, ItemVisuals.SquashScale(st.sq)) -- (définies plus bas dans le module)
			end

			-- apparition : le coussin grandit en 0,35 s
			local grow = (nowClock - st.born) / 0.35
			if grow < 1 then
				st.model:ScaleTo(math.max(0.05, 1 - (1 - math.max(grow, 0)) ^ 3))
			elseif not st.fullSize then
				st.fullSize = true
				st.model:ScaleTo(1)
			end
		elseif st then
			if st.model then
				st.model:Destroy()
			end
			bags[other] = nil
		end
	end
end)

-- Cratère léger : cuvette sombre au sol, quelques cailloux sur le bord, un nuage de poussière -------------
function ItemVisuals.Crater(pos)
	local folder = getFolder()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {folder}
	local hit = workspace:Raycast(pos + V(0, 8, 0), V(0, -20, 0), params)
	local groundColor = (hit and hit.Instance:IsA("BasePart")) and hit.Instance.Color or C3(120, 100, 80)
	local y = (hit and hit.Position.Y or pos.Y) + 0.05
	local center = CFrame.new(pos.X, y, pos.Z)
	local dark = groundColor:Lerp(Color3.new(0, 0, 0), 0.55)

	local crater = Instance.new("Folder")
	crater.Name = "Crater"
	crater.Parent = folder
	local parts = {}

	local outer = fxDisc(crater, "Y", 12.5, 0.06, center, Color3.new(0, 0, 0))
	outer.Transparency = 0.85
	local mid = fxDisc(crater, "Y", 8.8, 0.08, center + V(0, 0.02, 0), dark)
	mid.Transparency = 0.4
	local inner = fxDisc(crater, "Y", 5.4, 0.1, center + V(0, 0.04, 0), dark:Lerp(Color3.new(0, 0, 0), 0.5))
	inner.Transparency = 0.15
	parts = {outer, mid, inner}

	local rng = Random.new()
	for i = 1, 14 do
		local ang = (i / 14) * 2 * PI + rng:NextNumber(-0.2, 0.2)
		local r = 4.2 + rng:NextNumber() * 2.2
		local size = 0.4 + rng:NextNumber() * 0.9
		local final = V(pos.X + math.cos(ang) * r, y + size * 0.4, pos.Z + math.sin(ang) * r)
		local rock = mk(crater, BLOCK, V(size, size * 0.8, size * 1.1), CFrame.new(pos.X, y + 3, pos.Z), groundColor:Lerp(dark, rng:NextNumber() * 0.6))
		table.insert(parts, rock)
		TweenService:Create(rock, TweenInfo.new(0.55 + rng:NextNumber() * 0.3, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(final) * CFrame.Angles(rng:NextNumber() * 3, rng:NextNumber() * 3, rng:NextNumber() * 3),
		}):Play()
	end

	local dustPart = mk(crater, BLOCK, V(1, 1, 1), CFrame.new(pos.X, y + 0.8, pos.Z), white)
	dustPart.Transparency = 1
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(groundColor:Lerp(white, 0.55))
	pe.Lifetime = NumberRange.new(0.9, 1.6)
	pe.Speed = NumberRange.new(10, 22)
	pe.SpreadAngle = Vector2.new(85, 85)
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-40, 40)
	pe.Drag = 3
	pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 9)})
	pe.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1)})
	pe.Rate = 0
	pe.Parent = dustPart
	pe:Emit(24)

	-- le cratère s'efface au bout de quelques secondes
	task.delay(7, function()
		for _, p in ipairs(parts) do
			if p.Parent then
				TweenService:Create(p, TweenInfo.new(1.5), {Transparency = 1}):Play()
			end
		end
	end)
	Debris:AddItem(crater, 9)
end

-- Mise en scène avant le clic : le combo se joue en plans qui se coupent, puis, au coup final, le ralenti,
-- les bandes de cinéma et la vue de profil s'installent pendant que la jauge apparaît. -----------------------
local comboConn
function ItemVisuals.CancelCombo(restore)
	if comboConn then
		comboConn:Disconnect()
		comboConn = nil
	end
	if restore then
		if ItemVisuals.ComboHudClear then
			ItemVisuals.ComboHudClear()
		end
		local camera = workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Custom
			local character = Players.LocalPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				camera.CameraSubject = humanoid
			end
		end
		ItemVisuals.ClearFov(4)
		ItemVisuals.SetDof(nil)
		ItemVisuals.SpeedLines(0)
	end
end

-- bandeau « LUCKY PUNCH! » façon manga : le texte jaillit, penché, puis s'efface
local function luckyBanner(text, color, strokeColor)
	text = text or "LUCKY PUNCH!"
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then return end
	local sg = Instance.new("ScreenGui")
	sg.Name = "LuckyBanner"
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = 50
	sg.ResetOnSpawn = false
	local function label(text, color, offset, z)
		local l = Instance.new("TextLabel")
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.new(0.5, offset, 0.3, offset)
		l.Size = UDim2.fromOffset(900, 140)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.Arcade
		l.Text = text
		l.TextScaled = true
		l.TextColor3 = color
		l.Rotation = -8
		l.ZIndex = z
		l.Parent = sg
		local sc = Instance.new("UIScale")
		sc.Scale = 2.6
		sc.Parent = l
		return l, sc
	end
	if text == "LUCKY PUNCH!" then GameSounds.UI("Sting", 0.6) else GameSounds.UI("Chime", 0.6, 1.15) end
	local back, bs = label(text, Color3.fromRGB(20, 10, 0), 6, 1)
	local front, fs = label(text, color or Color3.fromRGB(255, 220, 70), 0, 2)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = strokeColor or Color3.fromRGB(200, 40, 20)
	stroke.Parent = front
	sg.Parent = pg
	local pop = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(fs, pop, {Scale = 1}):Play()
	TweenService:Create(bs, pop, {Scale = 1}):Play()
	task.delay(1.0, function()
		local out = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		for _, l in ipairs({front, back}) do
			TweenService:Create(l, out, {TextTransparency = 1, Position = l.Position + UDim2.fromOffset(0, -40)}):Play()
		end
		TweenService:Create(stroke, out, {Transparency = 1}):Play()
	end)
	Debris:AddItem(sg, 1.6)
end

ItemVisuals.Banner = luckyBanner -- gros texte façon manga (ex. « PERFECT! »)

-- SUPER MOVE façon jeu de combat arcade ---------------------------------------------------------------
-- (2026-11-30, demande du joueur : textes retirés pour l'instant, idée gardée) mettre à true pour réactiver
-- le compteur HITS, la barre SUPER et le cut-in « SUPER PUNCH! »
ItemVisuals.SuperHud = false
-- compteur « N HITS » + barre SUPER (joueur local), cut-in « SUPER PUNCH! » au clic, explosion de pixels
local function uiScale()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1100, 620)
	return math.clamp(math.min(vp.X / 1100, vp.Y / 620), 0.5, 1)
end
local function arcadeLabel(parent, text, size, pos, color, strokeColor, z)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.Arcade
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color
	l.Size = size
	l.Position = pos
	l.ZIndex = z or 2
	l.Parent = parent
	local s = Instance.new("UIStroke")
	s.Thickness = 3
	s.Color = strokeColor or Color3.fromRGB(20, 8, 30)
	s.Parent = l
	return l, s
end

local comboHud -- {sg, holder, count, countShadow, countScale, hits, sub, segs, total, ready}
function ItemVisuals.ComboHudClear()
	if comboHud then
		comboHud.sg:Destroy()
		comboHud = nil
	end
end
local SEG_COLORS = {Color3.fromRGB(255, 230, 60), Color3.fromRGB(255, 150, 30), Color3.fromRGB(255, 60, 90)}
function ItemVisuals.ComboHudStart(total)
	ItemVisuals.ComboHudClear()
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then return end
	local sg = Instance.new("ScreenGui")
	sg.Name = "ComboHUD"
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = 45
	sg.ResetOnSpawn = false
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0, 0.5)
	holder.Position = UDim2.new(0, 36, 0.42, 0)
	holder.Size = UDim2.fromOffset(330, 180)
	holder.Visible = false
	holder.Parent = sg
	local hs = Instance.new("UIScale")
	hs.Scale = uiScale()
	hs.Parent = holder
	-- gros chiffre (ombre pixel décalée) + « HITS »
	local countShadow = arcadeLabel(holder, "0", UDim2.fromOffset(150, 100), UDim2.fromOffset(6, 6), Color3.fromRGB(30, 8, 20), Color3.fromRGB(30, 8, 20), 1)
	countShadow.TextXAlignment = Enum.TextXAlignment.Right
	local count = arcadeLabel(holder, "0", UDim2.fromOffset(150, 100), UDim2.fromOffset(0, 0), SEG_COLORS[1], Color3.fromRGB(70, 10, 0), 2)
	count.TextXAlignment = Enum.TextXAlignment.Right
	local cs = Instance.new("UIScale")
	cs.Parent = count
	local hits = arcadeLabel(holder, "HITS", UDim2.fromOffset(150, 46), UDim2.fromOffset(166, 46), Color3.new(1, 1, 1), Color3.fromRGB(20, 8, 30), 2)
	hits.TextXAlignment = Enum.TextXAlignment.Left
	-- barre SUPER : étiquette + segments
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = Color3.fromRGB(14, 8, 30)
	bar.BorderSizePixel = 0
	bar.Position = UDim2.fromOffset(0, 108)
	bar.Size = UDim2.fromOffset(320, 30)
	bar.Parent = holder
	local bs = Instance.new("UIStroke")
	bs.Thickness = 3
	bs.Color = Color3.fromRGB(255, 230, 60)
	bs.Parent = bar
	local tag = Instance.new("TextLabel")
	tag.BackgroundColor3 = Color3.fromRGB(255, 230, 60)
	tag.BorderSizePixel = 0
	tag.Size = UDim2.fromOffset(78, 30)
	tag.Font = Enum.Font.Arcade
	tag.Text = "SUPER"
	tag.TextScaled = true
	tag.TextColor3 = Color3.fromRGB(30, 8, 20)
	tag.Parent = bar
	local segs = {}
	total = total or #Config.ComboHits
	local w = math.floor((320 - 82 - 4) / total)
	for i = 1, total do
		local s = Instance.new("Frame")
		s.BorderSizePixel = 0
		s.BackgroundColor3 = Color3.fromRGB(50, 40, 70)
		s.Position = UDim2.fromOffset(82 + (i - 1) * w + 2, 5)
		s.Size = UDim2.fromOffset(w - 3, 20)
		s.Parent = bar
		segs[i] = s
	end
	local sub = arcadeLabel(holder, "", UDim2.fromOffset(330, 34), UDim2.fromOffset(0, 144), Color3.fromRGB(255, 230, 60), Color3.fromRGB(70, 10, 0), 2)
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sg.Parent = pg
	comboHud = {sg = sg, holder = holder, count = count, countShadow = countShadow, countScale = cs, hits = hits, sub = sub, segs = segs, total = total, bar = bs}
end

function ItemVisuals.ComboHudHit(n, isRush)
	local h = comboHud
	if not h then return end
	h.holder.Visible = true
	h.count.Text = tostring(n)
	h.countShadow.Text = tostring(n)
	local c = n >= h.total * 0.85 and SEG_COLORS[3] or (n >= h.total * 0.45 and SEG_COLORS[2] or SEG_COLORS[1])
	h.count.TextColor3 = c
	h.countScale.Scale = 1.7
	TweenService:Create(h.countScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	h.holder.Rotation = (n % 2 == 0) and 4 or -4
	TweenService:Create(h.holder, TweenInfo.new(0.12), {Rotation = 0}):Play()
	for i, s in ipairs(h.segs) do
		if i <= n then
			local k = (i - 1) / math.max(h.total - 1, 1)
			s.BackgroundColor3 = k < 0.5 and SEG_COLORS[1]:Lerp(SEG_COLORS[2], k * 2) or SEG_COLORS[2]:Lerp(SEG_COLORS[3], (k - 0.5) * 2)
		end
	end
	if n >= h.total then
		ItemVisuals.ComboHudReady()
	elseif isRush then
		h.sub.Text = "RUSH!"
	elseif n >= 2 then
		h.sub.Text = n == 2 and "NICE!" or "GREAT!"
	end
end

function ItemVisuals.ComboHudReady()
	local h = comboHud
	if not h or h.ready then return end
	h.ready = true
	h.holder.Visible = true
	h.sub.Text = "SUPER READY!"
	GameSounds.UI("Chime", 0.45, 1.3)
	task.spawn(function()
		local on = false
		while comboHud == h and h.ready do
			on = not on
			h.sub.TextColor3 = on and Color3.new(1, 1, 1) or Color3.fromRGB(255, 230, 60)
			h.bar.Color = on and Color3.new(1, 1, 1) or Color3.fromRGB(255, 60, 90)
			for _, s in ipairs(h.segs) do
				s.BackgroundTransparency = on and 0 or 0.25
			end
			task.wait(0.12)
		end
	end)
end

function ItemVisuals.ComboHudFinish(n, text)
	local h = comboHud
	if not h then return end
	h.ready = false
	h.holder.Visible = true
	h.count.Text = tostring(n)
	h.countShadow.Text = tostring(n)
	h.count.TextColor3 = Color3.new(1, 1, 1)
	h.countScale.Scale = 2.2
	TweenService:Create(h.countScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	h.sub.Text = text or "SUPER FINISH!"
	h.sub.TextColor3 = Color3.fromRGB(255, 230, 60)
	for _, s in ipairs(h.segs) do
		s.BackgroundTransparency = 0
		s.BackgroundColor3 = Color3.new(1, 1, 1)
		TweenService:Create(s, TweenInfo.new(0.6), {BackgroundColor3 = Color3.fromRGB(50, 40, 70)}):Play()
	end
	task.delay(1.5, function()
		if comboHud ~= h then return end
		TweenService:Create(h.holder, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Position = h.holder.Position - UDim2.fromOffset(420, 0)}):Play()
		task.delay(0.35, function()
			if comboHud == h then
				ItemVisuals.ComboHudClear()
			end
		end)
	end)
end

-- portrait pixel du joueur (miniature 48x48 agrandie sans lissage), gardé en cache
local portraitCache = {}
function ItemVisuals.PreloadPortrait(userId)
	if portraitCache[userId] then return end
	portraitCache[userId] = ""
	task.spawn(function()
		local ok, img = pcall(function()
			return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
		end)
		portraitCache[userId] = ok and img or ""
	end)
end

-- cut-in « SUPER PUNCH! » : écran assombri, bandeau penché avec lignes de vitesse, portrait pixel du joueur
function ItemVisuals.SuperCutIn(player, duration, style)
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then return end
	duration = duration or 0.55
	local bandColor, title, accent = Color3.fromRGB(215, 45, 40), "SUPER PUNCH!", Color3.fromRGB(255, 230, 60)
	if style == "perfect" then
		bandColor, title, accent = Color3.fromRGB(120, 40, 210), "ULTRA PUNCH!", Color3.fromRGB(120, 255, 240)
	elseif style == "lucky" then
		bandColor, title, accent = Color3.fromRGB(225, 150, 20), "LUCKY SUPER!", Color3.new(1, 1, 1)
	end
	local sg = Instance.new("ScreenGui")
	sg.Name = "SuperCutIn"
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = 60
	sg.ResetOnSpawn = false
	local dark = Instance.new("Frame")
	dark.BackgroundColor3 = Color3.new(0, 0, 0)
	dark.BackgroundTransparency = 1
	dark.BorderSizePixel = 0
	dark.Size = UDim2.fromScale(1, 1)
	dark.Parent = sg
	local flash = dark:Clone()
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 0.1
	flash.ZIndex = 20
	flash.Parent = sg

	local band = Instance.new("Frame")
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(1.7, 0.5)
	band.Size = UDim2.new(1.6, 0, 0, 220)
	band.Rotation = -6
	band.BackgroundColor3 = bandColor
	band.BorderSizePixel = 0
	band.ZIndex = 2
	band.Parent = sg
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(bandColor:Lerp(Color3.new(1, 1, 1), 0.25), bandColor:Lerp(Color3.new(0, 0, 0), 0.35))
	grad.Parent = band
	for _, edge in ipairs({0, 1}) do
		local e = Instance.new("Frame")
		e.AnchorPoint = Vector2.new(0, edge)
		e.Position = UDim2.fromScale(0, edge)
		e.Size = UDim2.new(1, 0, 0, 12)
		e.BackgroundColor3 = Color3.fromRGB(14, 8, 30)
		e.BorderSizePixel = 0
		e.ZIndex = 5
		e.Parent = band
		local l = e:Clone()
		l.Position = UDim2.new(0, 0, edge, edge == 0 and 12 or -12)
		l.Size = UDim2.new(1, 0, 0, 4)
		l.BackgroundColor3 = accent
		l.Parent = band
	end
	-- lignes de vitesse qui défilent dans le bandeau
	local lines = {}
	for i = 1, 16 do
		local ln = Instance.new("Frame")
		ln.BorderSizePixel = 0
		ln.BackgroundColor3 = Color3.new(1, 1, 1)
		ln.BackgroundTransparency = 0.35 + 0.4 * math.random()
		ln.AnchorPoint = Vector2.new(0, 0.5)
		ln.Size = UDim2.new(0.08 + 0.18 * math.random(), 0, 0, math.random(2, 6))
		ln.Position = UDim2.new(math.random(), 0, 0, 22 + math.random() * 176)
		ln.ZIndex = 3
		ln.Parent = band
		lines[i] = {f = ln, speed = 2.2 + 2.5 * math.random()}
	end

	-- contenu du bandeau (centré) : portrait + titre + nom
	local content = Instance.new("Frame")
	content.BackgroundTransparency = 1
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.Position = UDim2.fromScale(0.5, 0.5)
	content.Size = UDim2.fromOffset(900, 220)
	content.ZIndex = 6
	content.Parent = band
	local us = Instance.new("UIScale")
	us.Scale = uiScale()
	us.Parent = content
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.new(0, -700, 0.5, 0)
	frame.Size = UDim2.fromOffset(186, 186)
	frame.BackgroundColor3 = Color3.fromRGB(30, 20, 60)
	frame.BorderSizePixel = 0
	frame.Rotation = 6
	frame.ZIndex = 7
	frame.Parent = content
	local fs = Instance.new("UIStroke")
	fs.Thickness = 6
	fs.Color = Color3.fromRGB(14, 8, 30)
	fs.Parent = frame
	local liner = Instance.new("Frame")
	liner.BackgroundTransparency = 1
	liner.Size = UDim2.new(1, -8, 1, -8)
	liner.Position = UDim2.fromOffset(4, 4)
	liner.ZIndex = 9
	liner.Parent = frame
	local ls = Instance.new("UIStroke")
	ls.Thickness = 3
	ls.Color = accent
	ls.Parent = liner
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.new(1, -8, 1, -8)
	img.Position = UDim2.fromOffset(4, 4)
	img.ResampleMode = Enum.ResamplerMode.Pixelated -- portrait façon pixel art
	img.ZIndex = 8
	img.Image = player and portraitCache[player.UserId] or ""
	img.Parent = frame
	if player and (portraitCache[player.UserId] or "") == "" then
		ItemVisuals.PreloadPortrait(player.UserId)
		task.delay(0.15, function()
			if img.Parent then img.Image = portraitCache[player.UserId] or "" end
		end)
	end
	local titleShadow = arcadeLabel(content, title, UDim2.fromOffset(640, 120), UDim2.new(0, 1240, 0, 32), Color3.fromRGB(14, 8, 30), Color3.fromRGB(14, 8, 30), 7)
	local titleL = arcadeLabel(content, title, UDim2.fromOffset(640, 120), UDim2.new(0, 1230, 0, 22), accent, Color3.fromRGB(14, 8, 30), 8)
	local nameL = arcadeLabel(content, string.upper(player and player.DisplayName or ""), UDim2.fromOffset(500, 40), UDim2.new(0, 1240, 0, 150), Color3.new(1, 1, 1), Color3.fromRGB(14, 8, 30), 8)
	nameL.TextXAlignment = Enum.TextXAlignment.Left
	sg.Parent = pg

	GameSounds.UI("Sting", 0.55, 1.15)
	local fast = TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	TweenService:Create(flash, TweenInfo.new(0.18), {BackgroundTransparency = 1}):Play()
	TweenService:Create(dark, TweenInfo.new(0.1), {BackgroundTransparency = 0.4}):Play()
	TweenService:Create(band, fast, {Position = UDim2.fromScale(0.5, 0.5)}):Play()
	TweenService:Create(frame, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(0, 40, 0.5, 0)}):Play()
	TweenService:Create(titleShadow, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(0, 256, 0, 32)}):Play()
	TweenService:Create(titleL, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(0, 246, 0, 22)}):Play()
	TweenService:Create(nameL, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(0, 256, 0, 146)}):Play()

	local born = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		if not sg.Parent then
			conn:Disconnect()
			return
		end
		for _, l in ipairs(lines) do
			local p = l.f.Position
			local x = p.X.Scale - l.speed * dt
			if x < -0.3 then x = 1 + 0.2 * math.random() end
			l.f.Position = UDim2.new(x, 0, p.Y.Scale, p.Y.Offset)
		end
		-- le titre vibre légèrement
		local age = os.clock() - born
		if age > 0.2 then
			titleL.Rotation = math.sin(age * 60) * 1.2
		end
	end)
	task.delay(duration, function()
		local out = TweenInfo.new(0.13, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
		TweenService:Create(band, out, {Position = UDim2.fromScale(-0.7, 0.5)}):Play()
		TweenService:Create(dark, TweenInfo.new(0.2), {BackgroundTransparency = 1}):Play()
	end)
	Debris:AddItem(sg, duration + 0.4)
end

-- explosion de pixels : des cubes néon qui jaillissent du point d'impact et rétrécissent
local function pixelBurst(pos, forward, P, colors)
	local n = ItemVisuals.LowGraphics and 10 or math.floor(22 + 16 * P)
	local folder = getFolder()
	for i = 1, n do
		local c = colors[(i % #colors) + 1]
		local s = (0.45 + 0.75 * math.random()) * (1 + 0.6 * P)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = c
		p.Size = Vector3.new(s, s, s)
		p.CFrame = CFrame.new(pos)
		p.Parent = folder
		local d = Vector3.new(math.random() * 2 - 1, math.random() * 1.6 - 0.3, math.random() * 2 - 1)
		if d.Magnitude < 0.05 then d = Vector3.new(0, 1, 0) end
		d = (d.Unit + forward * 0.9).Unit
		local dist = (6 + 9 * math.random()) * (1 + 0.8 * P)
		local life = 0.45 + 0.3 * math.random()
		TweenService:Create(p, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {CFrame = CFrame.new(pos + d * dist)}):Play()
		TweenService:Create(p, TweenInfo.new(life * 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, life * 0.5), {Size = Vector3.new(0.05, 0.05, 0.05)}):Play()
		Debris:AddItem(p, life + 0.05)
	end
	-- gros carré de lumière qui grandit puis disparaît (flash pixel)
	local b = Instance.new("Part")
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.CastShadow = false
	b.Material = Enum.Material.Neon
	b.Color = Color3.new(1, 1, 1)
	b.Transparency = 0.1
	b.Size = Vector3.new(1.5, 1.5, 1.5)
	b.CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(45), math.rad(45))
	b.Parent = folder
	local big = 6 + 6 * P
	TweenService:Create(b, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = Vector3.new(big, big, big), Transparency = 1}):Play()
	Debris:AddItem(b, 0.3)
end
ItemVisuals.PixelBurst = pixelBurst

-- PHYSIQUE (2026-11-30) -------------------------------------------------------------------------------
-- déformation du sac (squash & stretch) : s = échelle sur les axes locaux du pivot du modèle.
-- Chaque pièce est replacée et redimensionnée à partir de sa forme d'origine (mémorisée au 1er appel).
local deformCache = setmetatable({}, {__mode = "k"})
local function deformBag(model, s)
	if not model or not model.Parent then return end
	if model:GetAttribute("Skinned") then
		-- sac riggé : le coup enfonce le milieu (Mid), le haut et le bas suivent en retard ; amplitude selon la force
		local c = deformCache[model]
		if not c then
			local body = model:FindFirstChild("Body")
			c = body and {Mid = body:FindFirstChild("Mid", true), Top = body:FindFirstChild("Top", true), Bottom = body:FindFirstChild("Bottom", true)} or {}
			deformCache[model] = c
		end
		local a = (1 - s.Z) / 0.55 * (model:GetAttribute("DeformGain") or 1) -- > 0 écrasé, < 0 étiré
		if c.Mid then c.Mid.Transform = CFrame.new(0, 0, -1.1 * a) end
		if c.Top then c.Top.Transform = CFrame.new(0, -0.15 * a, -0.45 * a) * CFrame.Angles(0.25 * a, 0, 0) end
		if c.Bottom then c.Bottom.Transform = CFrame.new(0, 0.15 * a, -0.5 * a) * CFrame.Angles(-0.25 * a, 0, 0) end
		return
	end
	local piv = model:GetPivot()
	local c = deformCache[model]
	if not c then
		c = {}
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") then
				c[p] = {off = piv:ToObjectSpace(p.CFrame), size = p.Size}
			end
		end
		deformCache[model] = c
	end
	for p, o in pairs(c) do
		local rel = o.off
		local rot = rel - rel.Position
		local sx = (rot.XVector * s).Magnitude
		local sy = (rot.YVector * s).Magnitude
		local sz = (rot.ZVector * s).Magnitude
		p.Size = Vector3.new(o.size.X * sx, o.size.Y * sy, o.size.Z * sz)
		p.CFrame = piv * CFrame.new(rel.Position * s) * rot
	end
end
ItemVisuals.DeformBag = deformBag
-- échelle « écrasé dans l'axe Z » (a > 0) / « étiré » (a < 0), volume à peu près conservé
local function squashScale(a)
	a = math.clamp(a, -0.6, 0.7)
	local z = 1 - 0.55 * a
	local side = 1 / math.sqrt(math.max(z, 0.2))
	return Vector3.new(side, side, z)
end
ItemVisuals.SquashScale = squashScale

-- souffle : les petits objets du décor (pièces isolées posées au sol) sont éjectés en vraie physique.
-- Chaque client fait voler une COPIE locale (l'original est caché puis réapparaît quelques secondes après).
local blown = {}
-- les pièces du décor ont CanQuery = false (invisibles pour GetPartBoundsInRadius) : on les indexe une fois
-- par tranches de Z. Candidats : petites pièces posées au sol du couloir (pas les briques des murs).
local propIndex
local PROP_BUCKET = 16
local WALL_NAMES = {Px = true, Cap = true, Trim = true, Base = true, Sign = true, Wall = true}
local function buildPropIndex()
	propIndex = {}
	local map = workspace:FindFirstChild("Throw food for animals V1-- by kiwirblxx ")
	if not map then return end
	for _, part in ipairs(map:GetDescendants()) do
		if part:IsA("BasePart") and not WALL_NAMES[part.Name] and part.Transparency < 0.95 then
			local sz, pos = part.Size, part.Position
			if math.max(sz.X, sz.Y, sz.Z) <= 5 and sz.X * sz.Y * sz.Z <= 45 and sz.Y >= 0.5 and pos.X > -83 and pos.X < -7 then
				local fy = Config.GetZone(pos.Z).FloorY
				local bottom = pos.Y - sz.Y / 2
				if bottom >= fy - 0.3 and bottom <= fy + 7 then
					local b = math.floor(pos.Z / PROP_BUCKET)
					propIndex[b] = propIndex[b] or {}
					table.insert(propIndex[b], part)
				end
			end
		end
	end
end
ItemVisuals.BuildPropIndex = buildPropIndex
if RunService:IsClient() and RunService:IsRunning() then
	task.delay(3, function() -- index prêt avant le premier coup (pas d'à-coup à l'atterrissage)
		if not propIndex then buildPropIndex() end
	end)
end
-- sweep = true : onde de choc qui balaie toute la largeur du couloir sur +/- radius en Z (les objets
-- partent avec un léger retard selon la distance) ; sinon souffle circulaire autour de center
local function blastProps(center, radius, power, floorY, sweep)
	if not propIndex then buildPropIndex() end
	local cap = ItemVisuals.LowGraphics and 8 or 30
	local list = {}
	for b = math.floor((center.Z - radius) / PROP_BUCKET), math.floor((center.Z + radius) / PROP_BUCKET) do
		for _, part in ipairs(propIndex[b] or {}) do
			if not blown[part] and part.Parent then
				local p = part.Position
				local d = sweep and math.abs(p.Z - center.Z) or Vector3.new(p.X - center.X, 0, p.Z - center.Z).Magnitude
				if d <= radius then
					table.insert(list, {part, d})
				end
			end
		end
	end
	table.sort(list, function(a, b) return a[2] < b[2] end)
	local n = 0
	for _, e in ipairs(list) do
		if n >= cap then break end
		local part = e[1]
		n += 1
		blown[part] = true
		task.delay(sweep and (Vector3.new(part.Position.X - center.X, 0, part.Position.Z - center.Z).Magnitude / 140) or 0, function()
		if not part.Parent then blown[part] = nil return end
		local copy = part:Clone()
		for _, ch in ipairs(copy:GetChildren()) do
			if not (ch:IsA("Decal") or ch:IsA("Texture") or ch:IsA("SpecialMesh") or ch:IsA("SurfaceAppearance")) then
				ch:Destroy()
			end
		end
		copy.Anchored = false
		copy.CanCollide = true
		copy.CanQuery = false
		copy.CanTouch = false
		copy.Parent = getFolder()
		local wasCollide = part.CanCollide
		part.CanCollide = false
		part.LocalTransparencyModifier = 1
		local away = part.Position - center
		away = Vector3.new(away.X, 0, away.Z)
		local d = away.Magnitude
		away = d > 0.1 and away.Unit or Vector3.new(math.random() - 0.5, 0, math.random() - 0.5).Unit
		local k = 1 - 0.6 * math.clamp(d / (sweep and 45 or radius), 0, 1)
		local speed = (22 + 34 * power) * k * (0.8 + 0.4 * math.random())
		-- surtout vers le haut (les objets contre les murs rebondissent dessus)
		copy.AssemblyLinearVelocity = (away * 0.8 + Vector3.new(0, 1.1 + 0.6 * math.random(), 0)).Unit * speed
		copy.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (14 + 10 * power)
		task.delay(3.5, function()
			if copy.Parent then
				TweenService:Create(copy, TweenInfo.new(0.5), {Transparency = 1}):Play()
			end
			task.wait(0.55)
			copy:Destroy()
			if part.Parent then
				part.LocalTransparencyModifier = 0
				part.CanCollide = wasCollide
			end
			blown[part] = nil
		end)
		end)
	end
	return n
end
ItemVisuals.BlastProps = blastProps

-- petit nuage de poussière au sol (rebonds, glissade)
local function dustPuff(pos, amount, size)
	if ItemVisuals.LowGraphics and amount > 4 then amount = 4 end
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(1, 1, 1)
	holder.CFrame = CFrame.new(pos)
	holder.Parent = getFolder()
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(215, 205, 190))
	pe.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1)})
	pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, size or 1.5), NumberSequenceKeypoint.new(1, (size or 1.5) * 2.6)})
	pe.Lifetime = NumberRange.new(0.5, 0.9)
	pe.Speed = NumberRange.new(3, 8)
	pe.SpreadAngle = Vector2.new(80, 15)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Drag = 4
	pe.Acceleration = Vector3.new(0, 2, 0)
	pe.Rate = 0
	pe.Parent = holder
	pe:Emit(amount)
	Debris:AddItem(holder, 1.2)
end

function ItemVisuals.StartCombo(sessionStart, gaugeAt, lucky)
	ItemVisuals.CancelCombo(false)
	local player = Players.LocalPlayer
	local camera = workspace.CurrentCamera
	if not camera or not Config.FollowCamera then return end
	camera.CameraType = Enum.CameraType.Scriptable
	local camBase = camera.CFrame
	local shotId = nil
	local lastTc = -1
	local fovKick = 0
	local focused = false
	local lastClock = os.clock()
	local up = Vector3.new(0, 1, 0)
	local gaugeDelay = gaugeAt - sessionStart
	local introStart = Config.RunTime - (Config.LuckyIntro or 1.4) -- frappe chanceuse : le 360° commence avant le combo
	local luckyFx = 0
	if ItemVisuals.SuperHud then
		ItemVisuals.ComboHudStart(#Config.ComboHits) -- compteur « N HITS » + barre SUPER
		ItemVisuals.PreloadPortrait(player.UserId) -- portrait du cut-in SUPER
	end
	local H = Config.ComboHits

	comboConn = RunService.RenderStepped:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then return end
		local clockNow = os.clock()
		local dt = math.min(clockNow - lastClock, 0.1)
		lastClock = clockNow
		local tc = workspace:GetServerTimeNow() - sessionStart
		local rp = root.Position
		local basisCF = strikeBasis(root)
		local look = basisCF.LookVector
		local right = basisCF.RightVector
		fovKick = fovKick * math.exp(-dt * 9)

		local id, camPos, aim, fov, roll
		if lucky and tc < Config.RunTime then
			-- 360° façon manga : caméra basse de trois quarts face, qui pivote autour du joueur pendant qu'il tournoie
			local u = math.clamp((tc - introStart) / (Config.RunTime - introStart), 0, 1)
			if luckyFx == 0 then
				luckyFx = 1
				ItemVisuals.Flash(0.7, 0.45, Color3.fromRGB(255, 215, 90))
				ItemVisuals.SpeedLines(1)
				ItemVisuals.Shake(0.5, 0.2)
				luckyBanner()
			elseif luckyFx == 1 and u > 0.78 then
				luckyFx = 2 -- réception
				ItemVisuals.Shake(0.9, 0.3)
				ItemVisuals.Flash(0.35, 0.25, Color3.new(1, 1, 1))
				fovKick = -8
			end
			local s = u * u * (3 - 2 * u)
			local ang = math.rad(55 - 110 * s)
			local dist = 13 - 1.5 * s
			local off = look * math.cos(ang) * dist + right * math.sin(ang) * dist
			id, camPos, aim, fov, roll = 5, rp + off + up * (1.6 + 0.8 * s), rp + up * 1.5 + look * 0.8, 66 - 10 * s, 10 * (1 - s) - 6 * s
		elseif tc < Config.RunTime then
			-- 0 : course d'élan, la caméra suit le coureur en retrait et ralentit avec lui
			local k = math.max(tc, 0) / Config.RunTime
			local run = look * (Config.RunLunge(tc) * 0.75)
			id, camPos, aim, fov, roll = 0, rp + run - look * (11.5 - 3.0 * k) + right * 3.0 + up * (2.4 - 0.6 * k), rp + run + look * 1.5 + up * 1.6, 64 - 8 * k, 0
		elseif tc < gaugeDelay then
			if luckyFx > 0 and luckyFx < 3 then
				luckyFx = 3
				ItemVisuals.SpeedLines(0)
			end
			-- PLANS DE COMBAT : un plan par coup, en contre-plongée de trois quarts avant, qui SUIT LE POING et se
			-- resserre à l'impact ; coupe franche d'un coup à l'autre (montage façon anime)
			local hit = 0
			for i, h in ipairs(H) do
				if tc >= h - HIT_LEAD then hit = i end
			end
			local body = rp + up * 1.2
			if hit == 0 then
				-- préparation + garde : trois quarts avant, on voit le visage et les gants, lente approche
				local k = math.clamp((tc - Config.RunTime) / math.max(H[1] - HIT_LEAD - Config.RunTime, 0.1), 0, 1)
				id, camPos, aim, fov, roll = 1, rp + right * (4.2 - 0.8 * k) + look * (6.5 - 1.5 * k) + up * 1.6, body, 58 - 4 * k, 0
			else
				local s = HIT_SHOTS[math.min(hit, #HIT_SHOTS)]
				local fist = fistPosition(character, s.Side) or (rp + look * 2)
				local impact = math.exp(-((tc - H[hit]) / 0.09) ^ 2) -- 1 pile à l'impact
				local off = right * s.Right + look * s.Look + up * s.Up
				id = 1 + hit
				camPos = rp + off * (1 - 0.22 * impact) -- la caméra se rapproche au moment du coup
				aim = body:Lerp(fist, s.Follow)
				if hit == #H then
					aim = aim:Lerp(bagCFrame(root).Position + up * Config.BagJuggleY(tc), math.clamp((tc - H[hit]) / 0.6, 0, 0.7))
				end
				fov, roll = s.Fov - 8 * impact, s.Roll
			end
		else
			-- 4 : le coup final approche : vue de profil, ralenti, la jauge apparaît
			local k = tc - gaugeDelay
			id = 4
			-- le sac flotte en l'air au-dessus du boxeur armé : on les garde tous les deux dans le cadre
			camPos = rp + right * (12.5 - 0.3 * math.sin(k * 1.2)) + up * 2.2 + look * (0.6 + 0.15 * math.min(k, 3))
			aim = rp + look * 3.4 + up * 3.0
			fov = 52 - 0.8 * math.min(k, 2)
			roll = 0
			if not focused then
				focused = true
				ItemVisuals.EnterFocus() -- ralenti, bandes de cinéma, vignette
				if ItemVisuals.SuperHud then ItemVisuals.ComboHudReady() end
				fovKick = -6
				ItemVisuals.Shake(0.5, 0.25)
			end
		end

		for i, h in ipairs(Config.ComboHits) do
			if lastTc < h and tc >= h then
				if ItemVisuals.SuperHud then ItemVisuals.ComboHudHit(i, false) end
				fovKick = -7 -- chaque coup « tape » dans l'objectif (le tremblement suit le marqueur Hit, voir le sac)
			end
		end
		lastTc = tc

		camPos = aim + (camPos - aim) * Config.CameraZoom -- caméra un peu plus reculée
		local want = CFrame.lookAt(camPos, aim) * CFrame.Angles(0, 0, math.rad(roll))
		if id ~= shotId then
			shotId = id
			camBase = want -- coupe franche
		else
			camBase = camBase:Lerp(want, 1 - math.exp(-dt * (id == 4 and 12 or 30)))
		end
		camera.CFrame = camBase
		ItemVisuals.SetFov(fov + fovKick, 40)
		ItemVisuals.SetDof((camPos - aim).Magnitude)
	end)
end

-- Coup de poing : combo dans le coussin, coup final, le coussin file au loin et atterrit.
-- La caméra est mise en scène comme un film : plusieurs plans qui s'enchaînent en coupes franches. ------------
-- image d'impact façon anime (noir et blanc contrasté), uniquement pour le joueur local
function ItemVisuals.ImpactFrame(duration, tint)
	ensureLoop()
	cinema.impactUntil = os.clock() + (duration or 0.08)
	cinema.impactTint = tint
end

-- onde de choc : un disque néon très fin qui s'agrandit et s'efface
-- explosion d'étoiles colorées (rose, cyan, jaune, vert) au moment du coup
ItemVisuals.LowGraphics = false
local function starBurst(pos, P)
	if ItemVisuals.LowGraphics then return end
	P = P or 0
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(1, 1, 1)
	holder.CFrame = CFrame.new(pos)
	holder.Parent = getFolder()
	local cols = {Color3.fromRGB(255, 80, 220), Color3.fromRGB(70, 230, 255), Color3.fromRGB(255, 230, 70), Color3.fromRGB(120, 255, 110)}
	for _, c in ipairs(cols) do
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Color = ColorSequence.new(c)
		pe.LightEmission = 0.6
		pe.Rate = 0
		pe.Lifetime = NumberRange.new(0.5, 0.9)
		pe.Speed = NumberRange.new(14, 26 + 14 * P)
		pe.Drag = 5
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Rotation = NumberRange.new(0, 360)
		pe.RotSpeed = NumberRange.new(-180, 180)
		pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 2.2 + 2.5 * P), NumberSequenceKeypoint.new(0.6, 1.6 + 2 * P), NumberSequenceKeypoint.new(1, 0)})
		pe.Parent = holder
		pe:Emit(math.floor(6 + 8 * P))
	end
	Debris:AddItem(holder, 1.5)
end

local function sonicRing(pos, size, duration)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = CFrame.new(pos)
	holder.Parent = getFolder()
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(2, 2)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Parent = holder
	local circle = Instance.new("Frame")
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Position = UDim2.fromScale(0.5, 0.5)
	circle.Size = UDim2.fromScale(1, 1)
	circle.BackgroundTransparency = 1
	circle.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = circle
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 6
	stroke.Parent = circle
	local info = TweenInfo.new(duration or 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(bb, info, {Size = UDim2.fromScale(size, size)}):Play()
	TweenService:Create(stroke, info, {Transparency = 1, Thickness = 1}):Play()
	Debris:AddItem(holder, (duration or 0.45) + 0.1)
end
ItemVisuals.SonicRing = sonicRing

local function shockRing(cf, color, size, duration, thickness)
	local folder = getFolder()
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 0.15
	p.Size = Vector3.new(thickness or 0.12, 1, 1)
	p.CFrame = cf
	p.Parent = folder
	TweenService:Create(p, TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(thickness or 0.12, size, size),
		Transparency = 1,
	}):Play()
	Debris:AddItem(p, duration + 0.1)
end
ItemVisuals.ShockRing = shockRing

function ItemVisuals.PlayPunch(info)
	local player = Players:GetPlayerByUserId(info.userId)
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return end

	local isLocal = player == Players.LocalPlayer
	-- puissance visuelle (0 à 1) : charge, ondes, secousses et traînée grossissent avec la force du joueur ;
	-- la couleur passe de l'or (faible) au rouge (moyen) puis au violet électrique (très fort)
	local P = Config.GetPunchPower(info.strength or 0)
	local chargeColor = P < 0.5 and Color3.fromRGB(255, 215, 110):Lerp(Color3.fromRGB(255, 90, 50), P / 0.5)
		or Color3.fromRGB(255, 90, 50):Lerp(Color3.fromRGB(170, 110, 255), (P - 0.5) / 0.5)
	local flight = info.flightTime
	local windup = info.windup or Config.PunchWindup -- 0,5 s normalement, plus long pour la frappe chanceuse
	local launch = info.startTime
	local target = info.target
	local camera = workspace.CurrentCamera
	local followCamera = isLocal and Config.FollowCamera and camera ~= nil

	local item = Config.ItemsById[info.itemId]
	local revealDelay = item and ItemVisuals.GetRevealDelay(item.Rarity) or 0
	local camHold = flight + revealDelay + 0.7
	local lifetime = followCamera and (camHold + 0.9) or (flight + 2.4)

	local fx, bag, pivot
	local launched, impacted, fading = false, false, false
	local camBase
	local shotId = nil
	local returning = false
	local lastTc = -1
	local fovKick = 0
	local startPos = bagCFrame(root).Position
	local pos, prevPos = startPos, startPos
	local dir = V(0, 0, -1)
	local flatDir = V(0, 0, -1)
	local landPos = V(target.X, target.Y + 1.35, target.Z)
	local up = V(0, 1, 0)

	local function cleanup()
		if fx then
			fx:Destroy()
			fx = nil
		end
		if isLocal then
			if ItemVisuals.OnCameraReturn then
				ItemVisuals.OnCameraReturn()
			end
			ItemVisuals.SetFocus(0)
			ItemVisuals.SetDof(nil)
			ItemVisuals.SpeedLines(0)
		end
		if followCamera then
			ItemVisuals.ClearFov(4)
			camera.CameraType = Enum.CameraType.Custom
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				camera.CameraSubject = humanoid
			end
		end
	end

	-- limites du couloir pour que la caméra ne traverse jamais un mur
	local function clampCam(p)
		return V(math.clamp(p.X, -83, -7), p.Y, math.max(p.Z, Config.EndZ + 6))
	end

	-- plan du coup final (k de 0 au clic à 1 au contact) : vue de profil qui se resserre lentement
	local function finalShot(k)
		local rp = root.Position
		local basisCF = strikeBasis(root)
		local look = basisCF.LookVector
		local right = basisCF.RightVector
		local radius = 12.5 - 2.0 * k -- la caméra s'approche à peine (zoom doux)
		local camPos = rp + right * radius + up * (1.5 - 0.3 * k) + look * (0.45 + 0.8 * k)
		local aim = rp + look * (3.6 + 0.9 * k) + up * (1.6 - 0.1 * k)
		return 4, camPos, aim, 50 - 6 * k, 0
	end

	if isLocal then
		ItemVisuals.CancelCombo(false) -- le plan de profil continue sans coupure
	end
	if isLocal then
		ItemVisuals.SetFocus(0.25) -- image claire pendant le coup (plus de gros assombrissement)
	end
	if followCamera then
		camera.CameraType = Enum.CameraType.Scriptable
		camBase = camera.CFrame
	end

	local cutInDone = false
	-- physique du sac : ressort de déformation (part écrasé par l'uppercut), rebonds / roulade / glissade
	local fsq, fsqv = 0.65, 0
	local bpos, bvh, bvy, bang, bhead = nil, nil, 0, 0, nil
	local lastDust, lastBlast = 0, 0
	local function bagSpring(dt)
		fsqv += (-260 * fsq - 5 * fsqv) * dt
		fsq += fsqv * dt
		if bag and (math.abs(fsq) > 0.002 or math.abs(fsqv) > 0.02) then
			deformBag(bag, squashScale(fsq))
		end
	end
	local followOffset
	local watchCam, watchFov -- dernier plan « derrière le joueur » : la caméra part de là pour rejoindre le coussin
	local chaseStart, chaseBlend
	local flyCam0, flyFov0, flyOffset0, flyAim0, flyRamp, flyBlend, flyWhoosh -- caméra continue du vol
	local conn
	local lastClock = os.clock()
	conn = RunService.RenderStepped:Connect(function()
		local ok, err = pcall(function()
			local clockNow = os.clock()
			local dt = math.min(clockNow - lastClock, 0.1)
			lastClock = clockNow
			local now = workspace:GetServerTimeNow()
			local t = now - launch                 -- < 0 : combo ; >= 0 : le coussin vole
			local tc = t + windup                  -- temps depuis le clic
			if t >= lifetime or not root.Parent then
				conn:Disconnect()
				cleanup()
				return
			end
			fovKick = fovKick * math.exp(-dt * 9)

			------------------------------------------------------------------ coup final (au ralenti), vue de profil
			if t < 0 then
				if isLocal and not cutInDone and ItemVisuals.SuperHud then
					cutInDone = true
					ItemVisuals.SuperCutIn(player, math.min(Config.SuperCutIn or 0.55, windup - 0.25),
						info.lucky and "lucky" or (info.perfect and "perfect" or nil))
				end
				-- coup rapide : caméra derrière le joueur, légèrement de côté, qui se rapproche un peu
				if followCamera then
					local k = math.clamp(tc / windup, 0, 1)
					local rp = root.Position
					local basisCF = strikeBasis(root)
					local look = basisCF.LookVector
					local right = basisCF.RightVector
					-- plan serré de trois quarts arrière, à hauteur d'épaule, qui suit le POING qui part vers le sac
					-- et se resserre jusqu'au contact
					local camPos = rp - look * (6.5 - 2.5 * k) + right * (3.4 - 0.6 * k) + up * (1.6 - 0.4 * k)
					local fist = fistPosition(character, "Right") or (rp + look * 2)
					local bagAim = rp + look * 8 + up * (2.5 + 0.35 * Config.BagFallY(tc, windup)) -- le sac qui retombe
					local aim = bagAim:Lerp(fist, 0.55 * k)
					camPos = aim + (camPos - aim) * Config.CameraZoom
					local want = CFrame.lookAt(camPos, aim)
					if shotId ~= 3 then
						shotId = 3
						camBase = want
					else
						camBase = camBase:Lerp(want, 1 - math.exp(-dt * 12))
					end
					camera.CFrame = camBase
					ItemVisuals.SetFov(62 + fovKick, 40)
					ItemVisuals.SetDof(nil)
				end
				return
			end

			------------------------------------------------------------------ envoi du coussin
			if not launched then
				launched = true
				fx = Instance.new("Folder")
				fx.Name = "PunchFX"
				fx.Parent = getFolder()
				startPos = bagCFrame(root).Position
				pos, prevPos = startPos, startPos
				flatDir = V(target.X - startPos.X, 0, target.Z - startPos.Z)
				flatDir = flatDir.Magnitude > 0.1 and flatDir.Unit or V(0, 0, -1)
				dir = flatDir
				ItemVisuals.ReleaseBag(player)
				local bagTier = math.clamp(player:GetAttribute("BagTier") or 1, 1, #Config.Bags)
				bag = ItemVisuals.BuildBag(fx, bagTier)
				pivot = bag.PrimaryPart

				-- traînée aux couleurs du sac équipé : plus le sac est rare, plus elle est large, longue et brillante
				local pal = BAG_TRAILS[bagTier] or BAG_TRAILS[1]
				local halfW = 0.6 + 0.12 * (bagTier - 1)
				local a0 = Instance.new("Attachment")
				a0.Position = V(0, halfW, 0)
				a0.Parent = pivot
				local a1 = Instance.new("Attachment")
				a1.Position = V(0, -halfW, 0)
				a1.Parent = pivot
				local trail = Instance.new("Trail")
				trail.Attachment0 = a0
				trail.Attachment1 = a1
				local keys = {ColorSequenceKeypoint.new(0, white)}
				for k, c in ipairs(pal) do
					table.insert(keys, ColorSequenceKeypoint.new(k / #pal, c))
				end
				trail.Color = ColorSequence.new(keys)
				trail.Lifetime = 0.5 + 0.7 * P + 0.06 * (bagTier - 1) -- plus longue quand le coup est puissant et le sac rare
				trail.LightEmission = 1
				trail.WidthScale = NumberSequence.new(1, 0.2)
				trail.Transparency = NumberSequence.new(0.15, 1)
				trail.Parent = pivot
				-- à partir du sac argenté : des étincelles aux couleurs du sac tombent derrière lui
				if bagTier >= 5 and not ItemVisuals.LowGraphics then
					local sp = Instance.new("ParticleEmitter")
					sp.Color = ColorSequence.new(pal[1], pal[#pal])
					sp.LightEmission = 1
					sp.Size = NumberSequence.new(0.35 + 0.05 * bagTier, 0)
					sp.Lifetime = NumberRange.new(0.4, 0.8)
					sp.Rate = 25 + 10 * (bagTier - 5)
					sp.Speed = NumberRange.new(1, 3)
					sp.SpreadAngle = Vector2.new(180, 180)
					sp.Drag = 2
					sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
					sp.Parent = pivot
				end

				-- le coup final : double onde de choc, étincelles, flash
				-- (2026-11-30, joueur : fluide, peu d'effets lumineux) : quelques éclats + UNE onde discrète,
				-- plus d'étoiles, d'explosion de pixels, d'anneaux multiples ni de flash
				hitSpark(startPos + root.CFrame.LookVector * -1.2, Color3.fromRGB(255, 240, 200), 12 + 14 * P, 12 + 14 * P)
				local axis = CFrame.lookAt(startPos, startPos + flatDir) * CFrame.Angles(0, math.pi / 2, 0)
				shockRing(axis, Color3.fromRGB(255, 250, 235), 10 * (0.6 + 0.8 * P), 0.35, 0.08)
				dustPuff(V(startPos.X, root.Position.Y - 2.8, startPos.Z), 10, 1.8) -- le souffle soulève la poussière
				if isLocal and ItemVisuals.SuperHud then
					ItemVisuals.ComboHudFinish(#Config.ComboHits + 1, info.lucky and "LUCKY FINISH!" or (info.perfect and "ULTRA FINISH!" or "SUPER FINISH!"))
				end
				-- contact : le son du sac + un gros impact, exactement au moment où le coussin part
				-- coup final : le même son de gant sur le sac, plus grave et un peu plus fort (plus de gros « boum »)
				GameSounds.Play("Kick", 0.55 + 0.15 * P, 1 - 0.1 * P, root)
				GameSounds.Play("Hit", 0.3, 0.85, root)
				if isLocal then
					ItemVisuals.SetFocus(0) -- le temps repart : image claire pendant le vol
					ItemVisuals.Shake(1.0 + 1.6 * P, 0.35 + 0.25 * P)
					ItemVisuals.SpeedLines(1)
				end
			end

			local HIT_STOP = 0 -- (plus d'arrêt sur image)
			local WATCH = 1.0 -- durée pendant laquelle on regarde le coussin s'envoler depuis le joueur à l'impact avant que la caméra ne parte avec le coussin
			if not impacted then
				-- le coussin reste collé au poing pendant l'arrêt sur image, puis part
				local u = math.clamp((t - HIT_STOP * 0.6) / math.max(flight - HIT_STOP * 0.6, 0.1), 0, 1)
				-- trajectoire normale : un seul arc en cloche du poing jusqu'au point d'arrivée,
				-- sans arrêt en l'air ni chute verticale (la hauteur suit l'avancée horizontale)
				local distance = (V(target.X, 0, target.Z) - V(startPos.X, 0, startPos.Z)).Magnitude
				local landY = target.Y + 1.35
				local peak = math.clamp(distance * 0.1, 8, 90) -- hauteur de l'arc au milieu du vol
				local endXZ = V(target.X, 0, target.Z)
				local startXZ = V(startPos.X, 0, startPos.Z)
				prevPos = pos
				local h = Config.FlightProgress(t - HIT_STOP * 0.6, flight, distance)
				local xz = startXZ:Lerp(endXZ, h)
				pos = V(xz.X, startPos.Y + (landY - startPos.Y) * h + peak * 4 * h * (1 - h), xz.Z)
				local d = pos - prevPos
				if d.Magnitude > 0.01 then
					dir = d.Unit
				end
				-- le coussin reste droit (il ne pique pas du nez, même pendant la chute)
				local look = flatDir
				bag:PivotTo(CFrame.lookAt(pos, pos + look) * CFrame.Angles(0.12 * math.sin(t * 3), 0, 0.08 * math.sin(t * 2.3))) -- vol stable, légère oscillation
				bagSpring(dt) -- écrasé par le coup, il s'étire puis tremble comme une gélatée
				-- au ras du sol, le souffle du sac renverse les petits objets du décor
				if pos.Y - target.Y < 6 and clockNow - lastBlast > 0.1 then
					lastBlast = clockNow
					blastProps(pos, 5 + 2 * P, 0.35 + 0.3 * P, target.Y)
				end

				if t >= flight then
					impacted = true
					landPos = V(target.X, target.Y + 1.35, target.Z)
					ItemVisuals.Impact(info)
					ItemVisuals.Crater(target)
					-- le sac ne s'arrête pas net : il rebondit, roule et glisse ; le souffle balaie le décor autour
					bpos = landPos
					bvh = flatDir * math.clamp(22 + 26 * P, 20, 48)
					bvy = 12 + 8 * P
					bhead = flatDir
					fsqv += 14
					blastProps(target, 9 + 14 * P, 0.55 + 0.45 * P, target.Y, true) -- l'onde de choc balaie le couloir
					dustPuff(V(target.X, target.Y + 0.3, target.Z), 14, 2.2)
					if isLocal then GameSounds.UI("Land", 0.8) end
					local rcol = (item and Config.Rarities[item.Rarity].Color) or white
					shockRing(CFrame.new(target.X, target.Y + 0.15, target.Z) * CFrame.Angles(0, 0, math.pi / 2), white, 30 * (0.7 + 0.8 * P), 0.55, 0.1)
					if isLocal then
						ItemVisuals.Shake(0.8, 0.35)
						ItemVisuals.SpeedLines(0)
						fovKick = -4
					end
				end
			elseif bag and bag.Parent then
				local lt = t - flight
				if lt < 2.4 and bpos then
					-- rebonds (restitution 0,42), roulade vers l'avant, glissade avec poussière, puis il se couche
					local groundY = target.Y + 1.15
					bvy -= 70 * dt
					bpos += (bvh + up * bvy) * dt
					local grounded = false
					if bpos.Y <= groundY then
						bpos = V(bpos.X, groundY, bpos.Z)
						if bvy < -5 then
							local hitSpeed = -bvy
							bvy = hitSpeed * 0.42
							bvh *= 0.7
							fsqv += 4 + 0.45 * hitSpeed
							dustPuff(bpos - up * 0.9, 8, 1.6)
							blastProps(bpos, 4 + 3 * P, 0.35 + 0.2 * P, target.Y)
							if bag.PrimaryPart then
								GameSounds.Play("Land", math.min(0.15 + hitSpeed / 60, 0.5), 1.25, bag.PrimaryPart)
							end
						else
							bvy = 0
							grounded = true
							local sp = bvh.Magnitude
							local nsp = math.max(sp - 38 * dt, 0)
							bvh = sp > 0.001 and bvh * (nsp / sp) or V(0, 0, 0)
							if sp > 4 and clockNow - lastDust > 0.07 then
								lastDust = clockNow
								dustPuff(bpos - up * 0.9, 3, 1.0)
							end
						end
					end
					-- murs du couloir et mur du fond : il ricoche
					if (bpos.X < -81 and bvh.X < 0) or (bpos.X > -9 and bvh.X > 0) then
						bvh = V(-bvh.X * 0.5, 0, bvh.Z)
					end
					if bpos.Z < Config.EndZ + 4 and bvh.Z < 0 then
						bvh = V(bvh.X, 0, -bvh.Z * 0.4)
					end
					local sp = bvh.Magnitude
					if sp > 0.5 then
						bhead = bvh.Unit
					end
					if sp > 2 or not grounded then
						bang += (sp / 1.4) * dt -- roule vers l'avant
					else
						-- presque arrêté : il finit couché sur le flanc
						local kk = math.floor((bang - PI / 2) / PI + 0.5)
						local goal = PI / 2 + kk * PI
						bang += (goal - bang) * math.min(1, dt * 8)
					end
					bag:PivotTo(CFrame.lookAt(bpos, bpos + bhead) * CFrame.Angles(-bang, 0, 0))
					bagSpring(dt)
				elseif not fading then
					fading = true
					for _, d in ipairs(bag:GetDescendants()) do
						if d:IsA("BasePart") and d.Transparency < 1 then
							TweenService:Create(d, TweenInfo.new(0.4), {Transparency = 1}):Play()
						end
					end
					hitSpark(bpos or landPos, white, 12, 0)
				end
			end

			------------------------------------------------------------------ caméra du vol et de l'atterrissage
			if followCamera then
				local want, fov, roll, id, rate = nil, 70, 0, 0, 30
				if t < HIT_STOP then
					-- arrêt sur image : le plan télé reste figé sur le point d'impact, l'objectif se resserre
					local _, camPos, aim = finalShot(1.0)
					camPos = aim + (camPos - aim) * Config.CameraZoom
					want = CFrame.lookAt(camPos, aim)
					fov = 44 - 2 * (t / HIT_STOP) -- arrêt sur image sans gros zoom
					id = 5
					ItemVisuals.SetDof((camPos - aim).Magnitude)
				elseif t < Config.FlightWatchTime(flight) then
					-- 1) on regarde le coussin partir au loin. La caméra reste EXACTEMENT à la place qu'elle avait
					-- pendant le coup de poing (plus de petit déplacement) et tourne juste pour suivre le coussin des yeux.
					id = 12
					if not flyCam0 then
						flyCam0 = camBase or camera.CFrame
					end
					local cp = flyCam0.Position
					local toBag = pos - cp
					local k = math.clamp(t / 0.3, 0, 1)
					k = k * k * (3 - 2 * k)
					-- regard : direction du coup de poing -> vers le coussin (sans regarder trop haut ni trop loin)
					local aimP = cp + flyCam0.LookVector:Lerp(toBag.Unit, 0.7 * k).Unit * 30
					want = CFrame.lookAt(cp, aimP)
					fov = 62
					rate = 1000
					ItemVisuals.SetDof(nil)
					watchCam, watchFov = camera.CFrame, camera.FieldOfView
				elseif t < flight then
					-- 2) caméra de poursuite derrière le coussin. Pas de coupe : la caméra quitte le plan
					-- « derrière le joueur » et vole jusqu'au coussin en le gardant dans le cadre (CHASE_BLEND s)
					id = 6
					local u = math.clamp(t / flight, 0, 1)
					local side = flatDir:Cross(up).Unit
					local desired = (-flatDir * 14 + side * 2.5 + up * 4.5) * Config.CameraZoom -- derrière le coussin, avec du recul
					if not followOffset then
						followOffset = desired
						chaseStart = t
						GameSounds.UI("Whoosh", 0.7, 0.9)
					end
					followOffset = followOffset:Lerp(desired, 1 - math.exp(-dt * 5))
					local cp = clampCam(pos + followOffset)
					cp = Vector3.new(cp.X, math.max(cp.Y, landPos.Y + 3), cp.Z)
					local chaseCF = CFrame.lookAt(cp, pos + flatDir * 12 + up * 0.5)
					if not chaseBlend then
						-- durée du ralliement : plus longue quand le coussin est déjà loin (coup très fort)
						local gap = watchCam and (watchCam.Position - cp).Magnitude or 0
						chaseBlend = math.clamp(0.8 + gap / 600, 0.8, 1.5)
					end
					local b = math.clamp((t - (chaseStart or t)) / chaseBlend, 0, 1)
					if watchCam and b < 1 then
						-- démarrage doux puis accélération (on « rattrape » le coussin), arrivée en douceur
						local e = b * b * (3 - 2 * b)
						local camPos = watchCam.Position:Lerp(cp, e)
						-- pendant le trajet, la caméra regarde le coussin ; à l'arrivée, l'axe de poursuite
						local lookAt = pos:Lerp(pos + flatDir * 12 + up * 0.5, e)
						camPos = Vector3.new(camPos.X, math.max(camPos.Y, landPos.Y + 3), camPos.Z)
						want = CFrame.lookAt(camPos, lookAt)
						fov = (watchFov or 62) + (76 - (watchFov or 62)) * e
					else
						fov = 76
						want = chaseCF
					end
					rate = 1000
					ItemVisuals.SetDof(nil) -- image nette pendant le vol
					ItemVisuals.Shake(0.15 + 0.25 * u * u, 0.12)
					ItemVisuals.SpeedLines(u < 0.85 and 1.7 or math.max(1.7 * (1 - (u - 0.85) / 0.15), 0))
				elseif t < camHold then
					-- atterrissage + révélation : la caméra garde le même angle que pendant le vol
					-- et se contente de reculer doucement (aucune rotation, aucun changement de plan)
					id = 9
					local k = math.clamp((t - flight) / math.max(camHold - flight, 0.1), 0, 1)
					local e = 1 - (1 - k) ^ 3
					local side = flatDir:Cross(up).Unit
					local cp = clampCam(landPos + (-flatDir * 13 + side * 8 + up * 5) * Config.CameraZoom * (1 + 0.9 * e))
					local aim = landPos:Lerp(target + V(0, 4, 0), e) + up * (3 * (1 - e))
					fov = 70 - 6 * e
					want = CFrame.lookAt(cp, aim)
					rate = 6
					ItemVisuals.SetDof((cp - aim).Magnitude)
					ItemVisuals.SpeedLines(0)
				else
					id = 11
					local rootPos = root.Position
					want = CFrame.lookAt(rootPos - root.CFrame.LookVector * 14 * Config.CameraZoom + up * 7, rootPos + V(0, 2.5, 0))
					fov = 70
					rate = 6
					if not returning then
						returning = true
						ItemVisuals.ClearFov(3)
						ItemVisuals.SetDof(nil)
						ItemVisuals.SetFocus(0)
						if isLocal and ItemVisuals.OnCameraReturn then
							ItemVisuals.OnCameraReturn()
						end
					end
				end
				-- coupe franche à chaque changement de plan
				if id ~= shotId then
					shotId = id
					if id ~= 9 and id ~= 11 then
						camBase = want
					end
				end
				camBase = camBase:Lerp(want, 1 - math.exp(-dt * rate))
				camera.CFrame = camBase
				if id ~= 11 then
					ItemVisuals.SetFov(fov + fovKick, 35)
				end
			end
		end)
		if not ok then
			warn("PlayPunch :", err)
			conn:Disconnect()
			cleanup()
		end
	end)
end

return ItemVisuals

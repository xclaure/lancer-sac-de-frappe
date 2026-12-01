--[[
	PunchAnimAuthoring : OUTIL DE CRÉATION des animations du coup de poing (édition seulement, pas utilisé en jeu).
	Fait ce que fait l'Animation Editor : on décrit des POSES (rotations par articulation, position du bassin,
	position des pieds au sol) à des instants donnés ; l'outil résout les jambes (IK : les pieds restent plantés
	quand le corps descend / tourne), construit un vrai KeyframeSequence (Keyframes + Poses + easing + marqueurs),
	permet d'afficher une pose sur le mannequin d'aperçu et exporte le clip en .rbxmx pour publication.

	Axes R15 (mesurés) : avant du perso = -Z.
	  Root  : Y+ = côté droit vers l'avant ; position (x, y, z) = décalage du bassin (y- = descend, z- = avance)
	  Waist : X- = penche en avant, Y+ = buste tourne côté droit vers l'avant, Z = inclinaison latérale
	  Neck  : X- = menton baissé, Y = tourne la tête
	  Shoulder : X+ = bras levé vers l'avant, Z+ (droit) / Z- (gauche) = bras écarté sur le côté,
	             Y+ (droit) / Y- (gauche) = rotation interne (main vers le centre)
	  Elbow : X+ = plie l'avant-bras ; Wrist : rotations du poing
	  Hip / Knee / Ankle : calculés par l'IK à partir de la position voulue des pieds.
]]

local A = {}
local rad = math.rad

local ORDER = {"Root", "Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow",
	"LeftWrist", "RightHip", "RightKnee", "RightAnkle", "LeftHip", "LeftKnee", "LeftAnkle"}
-- nom de la Pose (= Part1) et de son parent pour chaque articulation
local PART = {Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head", RightShoulder = "RightUpperArm",
	RightElbow = "RightLowerArm", RightWrist = "RightHand", LeftShoulder = "LeftUpperArm", LeftElbow = "LeftLowerArm",
	LeftWrist = "LeftHand", RightHip = "RightUpperLeg", RightKnee = "RightLowerLeg", RightAnkle = "RightFoot",
	LeftHip = "LeftUpperLeg", LeftKnee = "LeftLowerLeg", LeftAnkle = "LeftFoot"}
local PARENT = {LowerTorso = "HumanoidRootPart", UpperTorso = "LowerTorso", Head = "UpperTorso",
	RightUpperArm = "UpperTorso", RightLowerArm = "RightUpperArm", RightHand = "RightLowerArm",
	LeftUpperArm = "UpperTorso", LeftLowerArm = "LeftUpperArm", LeftHand = "LeftLowerArm",
	RightUpperLeg = "LowerTorso", RightLowerLeg = "RightUpperLeg", RightFoot = "RightLowerLeg",
	LeftUpperLeg = "LowerTorso", LeftLowerLeg = "LeftUpperLeg", LeftFoot = "LeftLowerLeg"}
A.ORDER, A.PART, A.PARENT = ORDER, PART, PARENT

-- données du rig (C0 / C1 de chaque articulation), lues sur le mannequin d'aperçu (Motor6D)
local RIG
function A.SetRig(rig)
	RIG = {model = rig, joints = {}}
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("Motor6D") then
			RIG.joints[d.Name] = {m = d, C0 = d.C0, C1 = d.C1}
		end
	end
end

local function E(v) -- degrés (Vector3) -> rotation
	if not v then return CFrame.identity end
	return CFrame.fromOrientation(rad(v.X), rad(v.Y), rad(v.Z))
end
A.E = E

-- positions (repère de HumanoidRootPart) obtenues par cinématique directe
local function fk(t)
	local cf = {HumanoidRootPart = CFrame.identity}
	for _, n in ipairs(ORDER) do
		local j = RIG.joints[n]
		local p1 = PART[n]
		cf[p1] = cf[PARENT[p1]] * j.C0 * (t[n] or CFrame.identity) * j.C1:Inverse()
	end
	return cf
end
A.FK = fk

-- IK d'une jambe : trouve hanche (X, Z) et genou (X) pour poser le pied à `target` (repère HRP),
-- hanche Y pour orienter le pied (yaw, degrés, 0 = vers l'avant), cheville pour garder le pied à plat
local function solveLeg(t, side, target, yaw)
	local hipN, kneeN, ankN = side .. "Hip", side .. "Knee", side .. "Ankle"
	local foot = side .. "Foot"
	local rootYaw = select(2, (t.Root or CFrame.identity):ToOrientation())
	local hy = rad(yaw or 0) - rootYaw
	local p = {0, 0, -0.3} -- hanche X, hanche Z, genou X (radians)
	local function err(q)
		t[hipN] = CFrame.fromOrientation(q[1], hy, q[2])
		t[kneeN] = CFrame.fromOrientation(math.min(q[3], 0), 0, 0)
		t[ankN] = CFrame.identity
		local c = fk(t)
		return (c[foot].Position - target).Magnitude
	end
	local step = 0.2
	local best = err(p)
	for _ = 1, 400 do
		local improved = false
		for i = 1, 3 do
			for _, s in ipairs({step, -step}) do
				local q = {p[1], p[2], p[3]}
				q[i] += s
				if i == 3 and q[3] > 0 then q[3] = 0 end
				local e = err(q)
				if e < best - 1e-6 then
					best, p, improved = e, q, true
				end
			end
		end
		if not improved then
			step *= 0.5
			if step < 1e-4 then break end
		end
	end
	err(p)
	-- cheville : le pied reste à plat sur le sol (annule l'inclinaison accumulée du bassin, hanche et genou)
	local c = fk(t)
	local lowerLeg = c[side .. "LowerLeg"]
	local j = RIG.joints[ankN]
	local wantFoot = CFrame.new(c[foot].Position) * CFrame.fromOrientation(0, rad(yaw or 0), 0)
	-- foot = lowerLeg * C0 * T * C1^-1  =>  T = (lowerLeg*C0)^-1 * foot * C1
	local T = (lowerLeg * j.C0):Inverse() * wantFoot * j.C1
	t[ankN] = T - T.Position
	return best
end

-- IK d'un bras : épaule (balayage Y, levée X, écart Z, torsion) + coude X pour amener le poing (centre de la
-- main) sur `target`, en gardant le coude près de `pole` (coude serré, bas...). Poignet dans l'axe de
-- l'avant-bras (poing aligné : la surface de frappe suit le bras) sauf rotation `wrist` donnée.
local function armRot(q)
	return CFrame.fromOrientation(0, q[2], 0) * CFrame.fromOrientation(q[1], 0, 0) * CFrame.fromOrientation(0, 0, q[3]) * CFrame.fromOrientation(0, q[4], 0)
end
-- continuité : chaque résolution part de la solution précédente (même configuration d'épaule d'une image
-- clé à l'autre, pas de bras qui se tord). A.ResetWarm() au début de chaque clip.
local warmArm = {}
function A.ResetWarm()
	warmArm = {}
end
local function solveArm(t, side, target, pole, poleWeight, wrist)
	local sN, eN, wN = side .. "Shoulder", side .. "Elbow", side .. "Wrist"
	local hand = side .. "Hand"
	t[wN] = wrist and E(wrist) or CFrame.identity
	local q0 = warmArm[side]
	local p = q0 and table.clone(q0) or {0.6, 0, 0, 0, 1.2} -- levée, balayage, écart, torsion, coude
	local w = poleWeight or 0.35
	local function err(q)
		t[sN] = armRot(q)
		t[eN] = CFrame.fromOrientation(math.clamp(q[5], 0, 2.6), 0, 0)
		local c = fk(t)
		local e = (c[hand].Position - target).Magnitude
		if q0 then
			-- reste proche de la configuration précédente (le bras ne change pas de « solution »)
			local d = 0
			for i = 1, 4 do d += (q[i] - q0[i]) ^ 2 end
			e += 0.025 * d
		end
		if pole then
			local elbowPos = (c[side .. "UpperArm"] * RIG.joints[eN].C0).Position
			e += w * (elbowPos - pole).Magnitude
		end
		return e
	end
	local step = 0.25
	local best = err(p)
	for _ = 1, 600 do
		local improved = false
		for i = 1, 5 do
			for _, s in ipairs({step, -step}) do
				local q = table.clone(p)
				q[i] += s
				if i == 5 then q[5] = math.clamp(q[5], 0, 2.6) end
				local e = err(q)
				if e < best - 1e-6 then
					best, p, improved = e, q, true
				end
			end
		end
		if not improved then
			step *= 0.5
			if step < 1e-4 then break end
		end
	end
	err(p)
	warmArm[side] = p
	local c = fk(t)
	return (c[hand].Position - target).Magnitude
end

-- spec -> table {articulation = CFrame}
-- spec : Root = {pos = V3, rot = V3deg}, Waist/Neck/... = V3deg,
--        Feet = {Right = {pos = V3 (repère HRP, centre du pied), yaw = deg}, Left = {...}}
function A.Solve(spec)
	local t = {}
	local r = spec.Root or {}
	t.Root = CFrame.new(r.pos or Vector3.zero) * E(r.rot)
	for _, n in ipairs({"Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist"}) do
		t[n] = E(spec[n])
	end
	local errs = {}
	-- bras par IK si un poing est placé (Hands = {Right = {pos, elbow, poleWeight, wrist}})
	for _, side in ipairs({"Right", "Left"}) do
		local h = spec.Hands and spec.Hands[side]
		if h then
			errs[side .. "Hand"] = solveArm(t, side, h.pos, h.elbow, h.poleWeight, h.wrist)
		end
	end
	for _, side in ipairs({"Right", "Left"}) do
		local f = spec.Feet and spec.Feet[side]
		if f then
			errs[side] = solveLeg(t, side, f.pos, f.yaw)
		else
			t[side .. "Hip"], t[side .. "Knee"], t[side .. "Ankle"] = CFrame.identity, CFrame.identity, CFrame.identity
		end
	end
	return t, errs
end

-- affiche une pose (table d'articulations) sur le mannequin d'aperçu (pièces ancrées, placées par FK)
function A.Preview(t)
	local hrp = RIG.model.HumanoidRootPart
	local c = fk(t)
	for part, cf in pairs(c) do
		if part ~= "HumanoidRootPart" then
			RIG.model[part].CFrame = hrp.CFrame * cf
		end
	end
	return c
end

-- interpolation entre deux poses (pour prévisualiser un instant entre deux images clés)
function A.Lerp(a, b, k)
	local o = {}
	for _, n in ipairs(ORDER) do
		o[n] = (a[n] or CFrame.identity):Lerp(b[n] or CFrame.identity, k)
	end
	return o
end

-- construit un vrai KeyframeSequence.
-- keys = {{t = secondes, pose = table résolue, style = Enum.PoseEasingStyle, dir = Enum.PoseEasingDirection}}
-- markers = {{t = secondes, name = "Hit"}}
function A.Build(name, keys, opts)
	opts = opts or {}
	local ks = Instance.new("KeyframeSequence")
	ks.Name = name
	ks.Loop = opts.loop == true
	ks.Priority = opts.priority or Enum.AnimationPriority.Action
	for _, key in ipairs(keys) do
		local kf = Instance.new("Keyframe")
		kf.Time = key.t
		kf.Name = key.name or "Keyframe"
		local poses = {}
		local rootPose = Instance.new("Pose")
		rootPose.Name = "HumanoidRootPart"
		rootPose.CFrame = CFrame.identity
		rootPose.Weight = 1
		rootPose.Parent = kf
		poses.HumanoidRootPart = rootPose
		for _, n in ipairs(ORDER) do
			local p1 = PART[n]
			local pose = Instance.new("Pose")
			pose.Name = p1
			pose.CFrame = key.pose[n] or CFrame.identity
			pose.Weight = 1
			pose.EasingStyle = key.style or Enum.PoseEasingStyle.Cubic
			pose.EasingDirection = key.dir or Enum.PoseEasingDirection.InOut
			pose.Parent = poses[PARENT[p1]]
			poses[p1] = pose
		end
		kf.Parent = ks
	end
	for _, m in ipairs(opts.markers or {}) do
		-- le marqueur va dans l'image clé au même instant (crée une image clé vide sinon)
		local host
		for _, kf in ipairs(ks:GetKeyframes()) do
			if math.abs(kf.Time - m.t) < 1e-3 then host = kf end
		end
		if host then
			local km = Instance.new("KeyframeMarker")
			km.Name = m.name
			km.Value = m.value or ""
			km.Parent = host
		end
	end
	return ks
end

-- export .rbxmx (XML Roblox) d'un KeyframeSequence
local function cfXml(name, cf)
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	return string.format('<CoordinateFrame name="%s"><X>%.6f</X><Y>%.6f</Y><Z>%.6f</Z><R00>%.6f</R00><R01>%.6f</R01><R02>%.6f</R02><R10>%.6f</R10><R11>%.6f</R11><R12>%.6f</R12><R20>%.6f</R20><R21>%.6f</R21><R22>%.6f</R22></CoordinateFrame>',
		name, x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22)
end
function A.ToRbxmx(ks)
	local ref = 0
	local out = {}
	local function item(inst)
		ref += 1
		table.insert(out, string.format('<Item class="%s" referent="RBX%d"><Properties>', inst.ClassName, ref))
		table.insert(out, string.format('<string name="Name">%s</string>', inst.Name))
		if inst:IsA("KeyframeSequence") then
			table.insert(out, string.format('<bool name="Loop">%s</bool>', tostring(inst.Loop)))
			table.insert(out, string.format('<token name="Priority">%d</token>', inst.Priority.Value))
		elseif inst:IsA("Keyframe") then
			table.insert(out, string.format('<float name="Time">%.6f</float>', inst.Time))
		elseif inst:IsA("Pose") then
			table.insert(out, cfXml("CFrame", inst.CFrame))
			table.insert(out, string.format('<token name="EasingDirection">%d</token>', inst.EasingDirection.Value))
			table.insert(out, string.format('<token name="EasingStyle">%d</token>', inst.EasingStyle.Value))
			table.insert(out, string.format('<float name="Weight">%.6f</float>', inst.Weight))
		elseif inst:IsA("KeyframeMarker") then
			table.insert(out, string.format('<string name="Value">%s</string>', inst.Value))
		end
		table.insert(out, "</Properties>")
		for _, ch in ipairs(inst:GetChildren()) do
			item(ch)
		end
		table.insert(out, "</Item>")
	end
	table.insert(out, '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">')
	item(ks)
	table.insert(out, "</roblox>")
	return table.concat(out)
end

return A

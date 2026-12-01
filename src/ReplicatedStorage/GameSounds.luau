-- Sons du jeu (côté client). Sons gratuits de la bibliothèque Roblox (Creator Store).
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local GameSounds = {}

local IDS = {
	Hit = "7468131335",             -- « cartoon punch » : coups du combo
	Kick = "140119737822165",       -- « kick hit » : coup final
	PunchHeavy = "101232234433592", -- gros impact du coup final
	Whoosh = "127183292018512",     -- le coussin s'envole
	Land = "103626556433205",       -- atterrissage
	Coin = "135483737426662",       -- argent gagné
	Chime = "85343009717356",       -- révélation / PERFECT
	Sting = "1840076509",           -- objet très rare / Lucky Punch
	Click = "117649901456711",       -- boutons de l'interface
	Music = "135444413435483",      -- musique d'ambiance (boucle)
}
GameSounds.Ids = IDS
-- début de lecture (secondes) : on saute l'élan du son pour que son pic tombe pile au contact (mesuré)
local START = {
	Hit = 0.04,  -- pic mesuré à 0,067 s
	Kick = 0.045, -- pic mesuré à 0,067 s
}

local cache = {}
local cacheFolder = Instance.new("Folder")
cacheFolder.Name = "GameSoundsCache"
cacheFolder.Parent = SoundService
local function template(name)
	if cache[name] then return cache[name] end
	local id = IDS[name]
	if not id then return nil end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxassetid://" .. id
	s.Volume = 0
	s.Parent = cacheFolder -- parenté : le son est chargé tout de suite (le premier coup n'est plus muet)
	cache[name] = s
	return s
end

-- joue un son ; parent = une pièce pour un son dans le monde (3D), sinon son d'interface (2D)
GameSounds.SfxEnabled = true
GameSounds.MusicEnabled = true
function GameSounds.Play(name, volume, pitch, parent)
	if not GameSounds.SfxEnabled then return end
	local t = template(name)
	if not t then return end
	local s = t:Clone()
	s.Name = name
	s.Volume = volume or 0.6
	s.PlaybackSpeed = pitch or 1
	s.TimePosition = START[name] or 0
	if parent and parent:IsA("BasePart") then
		s.RollOffMinDistance = 20
		s.RollOffMaxDistance = 400
		s.Parent = parent
	else
		s.Parent = SoundService
	end
	s:Play()
	Debris:AddItem(s, 8)
	return s
end

-- son 2D sans instance persistante (raccourci)
function GameSounds.UI(name, volume, pitch)
	return GameSounds.Play(name, volume, pitch, nil)
end

local music
function GameSounds.StartMusic(volume)
	if music then
		if GameSounds.MusicEnabled and not music.IsPlaying then music:Play() end
		return music
	end
	music = template("Music"):Clone()
	music.Name = "BackgroundMusic"
	music.Looped = true
	music.Volume = volume or 0.18
	music.Parent = SoundService
	if GameSounds.MusicEnabled then music:Play() end
	return music
end
function GameSounds.SetMusicEnabled(on)
	GameSounds.MusicEnabled = on
	if music then
		if on then music:Play() else music:Stop() end
	end
end
function GameSounds.SetSfxEnabled(on)
	GameSounds.SfxEnabled = on
end
function GameSounds.SetMusicVolume(v)
	if music then music.Volume = v end
end

-- précharge pour éviter un petit retard la première fois
task.spawn(function()
	local list = {}
	for name in pairs(IDS) do table.insert(list, template(name)) end
	pcall(function() game:GetService("ContentProvider"):PreloadAsync(list) end)
end)

return GameSounds

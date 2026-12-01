--!strict
-- SequenceConfig : TOUS les réglages de la plaque, de la jauge et de la séquence du coup (durées en secondes,
-- temps comptés depuis le clic sur la jauge). Lu par le serveur (ThrowServer), PunchAnimations et GameConfig.

local SequenceConfig = {}

-- Plaque ---------------------------------------------------------------------------------------
SequenceConfig.GaugeTimeout = 10 -- sans clic dans ce délai : séquence annulée, joueur renvoyé derrière la plaque
SequenceConfig.Cooldown = 1 -- recharge après une annulation ou une fin de séquence
SequenceConfig.ClickWindow = 0.25 -- le client peut dater son clic au plus ça dans le passé (latence)
SequenceConfig.RespawnTag = "PlateRespawn" -- Part invisible (attribut PlateRespawn = true) derrière la plaque

-- Séquence (temps depuis le clic) ----------------------------------------------------------------
SequenceConfig.Approach = {Duration = 0.75, Distance = 10} -- course d'élan vers le sac (~13 studs/s)
SequenceConfig.PrepEnd = 2.25 -- préparation (clip de 1,5 s) : remonte les gants, secoue la tête, roule le cou
SequenceConfig.GuardEnd = 3.8 -- garde, rebond sur les pieds
-- impacts du combo (instant où le poing touche le sac)
SequenceConfig.Hits = {
	{Clip = "Jab", HitT = 4.0},
	{Clip = "Cross", HitT = 4.6},
	{Clip = "Uppercut", HitT = 5.3}, -- envoie le sac vers le haut
}
SequenceConfig.FinalStart = 7.0 -- le sac redescend : début du coup final (au ralenti)
SequenceConfig.SequenceEnd = 10.0 -- retour en garde / repos

-- Sac et caméra ---------------------------------------------------------------------------------
SequenceConfig.JuggleHeight = 6.5 -- hauteur prise par le sac après l'uppercut (studs)
SequenceConfig.ShakeHit = {Amplitude = 0.35, Duration = 0.12} -- secousse caméra sur un coup du combo
SequenceConfig.BagDeform = {Min = 0.12, Max = 0.35} -- écrasement du sac (fraction) selon la force reçue
SequenceConfig.SkinnedBag = true -- sac riggé (ReplicatedStorage.BagRig) ; false = les 8 sacs en pièces d'origine

return SequenceConfig

--[[
	AnimationConfig : réglages du framework (aucune logique). Modifier ici sans toucher au code.
]]
return {
	-- LOCOMOTION
	SpeedSmoothing = 10,     -- lissage de la vitesse (accélération / décélération progressives), 1/s
	IdleBelow = 0.6,         -- en dessous : idle
	MoveFullAt = 2.5,        -- au-dessus : locomotion à plein poids (fondu idle <-> marche entre les deux)
	RunBlendFrom = 8,        -- début du mélange marche -> course
	RunBlendTo = 12,         -- course à plein poids (l'approche du combo court à ~13 studs/s)
	WalkAnimSpeed = 8,       -- vitesse (studs/s) pour laquelle l'animation de marche est jouée à x1
	RunAnimSpeed = 16,       -- idem course (les pieds ne glissent pas)
	MinPlaybackSpeed = 0.35,
	FadeLocomotion = 0.2,
	FadeIdle = 0.3,
	JumpFade = 0.1,
	FallFade = 0.25,
	JumpToFall = 0.31,       -- durée de l'animation de saut avant la chute
	IdleVariantInterval = {6, 12}, -- secondes entre deux tirages de variante d'idle

	-- INCLINAISONS (virages)
	LeanMaxWeight = 0.9,
	LeanTurnRateFull = 4,    -- rad/s de rotation pour une inclinaison complète
	LeanSmoothing = 6,
	LeanMinSpeed = 4,        -- pas d'inclinaison à l'arrêt

	-- RÉACTIONS
	HeavyLandSpeed = 45,     -- vitesse de chute (studs/s) déclenchant la réception lourde
	ReactionCooldown = 0.6,

	-- ACTIONS
	EmoteStopSpeed = 1.5,    -- un émote s'arrête dès que le personnage bouge
	ActionResyncTolerance = 0.06, -- recalage d'une piste d'action sur le calendrier serveur (s)

	-- CAMÉRA (retours subtils, aucun mouvement permanent)
	CameraLandDip = 0.35,    -- studs
	CameraLandRecovery = 9,  -- 1/s
	CameraRunFovBonus = 4,   -- degrés de champ en plus à pleine course
	CameraFovSmoothing = 4,
	CameraHitKick = 0.12,    -- studs (petit à-coup sur marqueur Hit, hors cinématiques)
}

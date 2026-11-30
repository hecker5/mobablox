-- KAFU global configuration. All gameplay numbers that are not hero-specific live here.

local Config = {
	GameName = "KAFU",

	-- Teams
	Teams = {
		{
			name = "Gold",
			display = "الذهب",
			brickColor = BrickColor.new("Neon orange"),
			color = Color3.fromRGB(245, 170, 60),
		},
		{
			name = "Teal",
			display = "الفيروز",
			brickColor = BrickColor.new("Teal"),
			color = Color3.fromRGB(40, 200, 190),
		},
	},
	MaxPlayersPerTeam = 5,

	-- Match flow (seconds)
	SetupTime = 20, -- hero select, spawn doors closed
	PointUnlockTime = 30, -- after doors open
	CaptureTime = 10, -- time for one team to capture the point
	ScoreRate = 1, -- percent per second for the team that owns the point
	MaxMatchTime = 480, -- safety limit; highest score wins
	EndScreenTime = 12,
	RespawnTime = 6,

	-- Control point
	PointRadius = 14,
	PointHeight = 10,

	-- Ultimate charge: passive points per second (damage and healing add 1 point each)
	PassiveUltPerSecond = 5,

	-- Spawn rooms
	SpawnHealPerSecond = 150,
	SpawnEnemyDamagePerSecond = 400,

	-- Health packs
	SmallPackHeal = 75,
	SmallPackRespawn = 10,
	BigPackHeal = 225,
	BigPackRespawn = 15,

	-- Training dummies on the map for solo testing
	TrainingDummies = true,
	DummyHealth = 300,
	DummyRespawn = 5,
	AllyDummyStartHealth = 0.35, -- allied dummies spawn hurt so healers can practice
	AllyDummyMinHealth = 0.1, -- they bleed down to this fraction
	AllyDummyBleed = 15, -- health lost per second
	DummyPatrolSpeed = 8,

	-- Test mode: press U for a full ultimate. Only works inside Roblox Studio
	-- unless TestModeOnlyInStudio is false. Turn TestMode off before publishing.
	TestMode = true,
	TestModeOnlyInStudio = true,

	-- Print every visual effect the client receives to Output (for finding bugs)
	DebugEffects = false,

	-- Kills within this many seconds count as a multi-kill ("دبل كفو")
	MultiKillWindow = 4,
	BaseJump = 8.5,

	-- Anti-cheat tolerances
	AimOriginTolerance = 25, -- max distance between client camera and head
	FireTolerance = 0.08, -- allowed early fire (network jitter)
}

function Config.getTeam(name)
	for _, team in Config.Teams do
		if team.name == name then
			return team
		end
	end
	return nil
end

return Config

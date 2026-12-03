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

	-- Ultimate charge: passive points per second; damage and healing add UltPerHealth points
	-- per health point (Phase 4b: health is on a x10 scale, so 0.1 keeps the old charge rate)
	PassiveUltPerSecond = 5,
	UltPerHealth = 0.1,

	-- Spawn rooms
	SpawnHealPerSecond = 1500,
	SpawnEnemyDamagePerSecond = 4000,

	-- Health packs
	SmallPackHeal = 750,
	SmallPackRespawn = 10,
	BigPackHeal = 2250,
	BigPackRespawn = 15,

	-- Training dummies on the map for solo testing
	TrainingDummies = true,
	DummyHealth = 3000,
	DummyRespawn = 5,
	AllyDummyStartHealth = 0.35, -- allied dummies spawn hurt so healers can practice
	AllyDummyMinHealth = 0.1, -- they bleed down to this fraction
	AllyDummyBleed = 150, -- health lost per second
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

	-- Melee feel (hero files can set their own hitRadius / shove)
	MeleeHitRadius = 1.1, -- studs around the blade that count as a hit (blade size + latency)
	MeleeMaxRewind = 0.25, -- the server starts a swing up to this many seconds "in the past" to match the client
	MeleeHitStop = 0.06, -- the attacker's swing freezes this long on impact
	MeleeShove = 9, -- small push on the victim of every melee hit (studs/s)
	MeleeBuffer = 0.5, -- a click this long before the swing is ready still swings when it is ready
	MeleeComboGrace = 0.25, -- extra combo window on the server (network delay)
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

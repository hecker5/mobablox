-- All game sounds in one place. These use sounds that ship with the Roblox
-- client (rbxasset://). To use better sounds, upload or pick sounds from the
-- Creator Store and replace the ids here with "rbxassetid://<number>".

local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Sounds = {}

Sounds.List = {
	Slash = { id = "rbxasset://sounds/swordslash.wav", volume = 0.6, pitch = 1 },
	Heavy = { id = "rbxasset://sounds/swordlunge.wav", volume = 0.8, pitch = 0.75 },
	Thrust = { id = "rbxasset://sounds/swordlunge.wav", volume = 0.6, pitch = 1.15 },
	Draw = { id = "rbxasset://sounds/unsheath.wav", volume = 0.5, pitch = 1 },
	Shot = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.18, pitch = 0.55 },
	Sniper = { id = "rbxasset://sounds/Rocket shot.wav", volume = 0.7, pitch = 1.6 },
	Rocket = { id = "rbxasset://sounds/Rocket shot.wav", volume = 0.6, pitch = 1 },
	Throw = { id = "rbxasset://sounds/swoosh.wav", volume = 0.6, pitch = 1 },
	Explosion = { id = "rbxasset://sounds/collide.wav", volume = 0.8, pitch = 0.8 },
	Whoosh = { id = "rbxasset://sounds/swoosh.wav", volume = 0.5, pitch = 1.3 },
	Magic = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.35, pitch = 1.4 },
	Hit = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.25, pitch = 2 },
	Impact = { id = "rbxasset://sounds/collide.wav", volume = 0.55, pitch = 1.25 },
	UltReady = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.6, pitch = 0.9 },
	Ultimate = { id = "rbxasset://sounds/Rocket whoosh 01.wav", volume = 0.8, pitch = 0.8 },
	Victory = { id = "rbxasset://sounds/victory.wav", volume = 0.7, pitch = 1 },
	Crit = { id = "rbxasset://sounds/swordlunge.wav", volume = 0.9, pitch = 1.6 },
	Parry = { id = "rbxasset://sounds/unsheath.wav", volume = 0.9, pitch = 1.4 },
	Kill = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.7, pitch = 0.7 },
	Kafu = { id = "rbxasset://sounds/victory.wav", volume = 0.5, pitch = 1.5 },
	Land = { id = "rbxasset://sounds/swoosh.wav", volume = 0.35, pitch = 0.6 },
	Bow = { id = "rbxasset://sounds/swoosh.wav", volume = 0.55, pitch = 1.8 },
	Water = { id = "rbxasset://sounds/swoosh.wav", volume = 0.45, pitch = 0.9 },
	Roar = { id = "rbxasset://sounds/Rocket whoosh 01.wav", volume = 1, pitch = 0.45 },
	Rock = { id = "rbxasset://sounds/collide.wav", volume = 0.9, pitch = 0.55 },
	Thunder = { id = "rbxasset://sounds/collide.wav", volume = 0.8, pitch = 1.6 },
	Revive = { id = "rbxasset://sounds/victory.wav", volume = 0.6, pitch = 0.8 },
}

-- Plays a sound. With a position it is 3D (heard from that spot), otherwise 2D.
function Sounds.play(name: string, position: Vector3?, pitchMult: number?)
	local info = Sounds.List[name]
	if not info then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = info.id
	sound.Volume = info.volume
	sound.PlaybackSpeed = info.pitch * (pitchMult or 1) * (0.94 + math.random() * 0.12)
	sound.RollOffMaxDistance = 180
	sound.RollOffMinDistance = 12
	if position then
		local holder = Instance.new("Attachment")
		holder.Position = position
		holder.Parent = Workspace.Terrain
		sound.Parent = holder
		Debris:AddItem(holder, 6)
	else
		sound.Parent = SoundService
		Debris:AddItem(sound, 6)
	end
	sound:Play()
	return sound
end

return Sounds

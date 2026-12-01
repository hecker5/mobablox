-- Finds the real 3D models made in Blender for each hero.
--
-- They live in ReplicatedStorage/KafuAssets/<HeroId> (the place file carries them;
-- tools/build_place.py copies them in from assets/KafuAssets.rbxmx):
--   Body   (Model)  R15 body parts named like the Humanoid's (Head, UpperTorso, LeftHand ...),
--                   each with its rig attachments, plus any Accessories (cape, mane, helmet).
--                   An optional Humanoid inside gives the HipHeight.
--   Weapon (Model or BasePart) with an Attachment named "Grip": its position sits in the fist,
--                   -Z points forward and +Y points up out of the fist (same as WeaponModels).
--                   Optional "TrailA" / "TrailB" attachments mark the blade edge for swing trails.
-- When a hero has no model here, the game keeps the look built from parts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KafuAssets = {}

KafuAssets.FolderName = "KafuAssets"

-- Returns ReplicatedStorage/KafuAssets/<heroId>/<kind>, or nil.
function KafuAssets.get(heroId: string?, kind: string): Instance?
	if not heroId then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(KafuAssets.FolderName)
	local hero = folder and folder:FindFirstChild(heroId)
	return hero and hero:FindFirstChild(kind)
end

function KafuAssets.hasBody(heroId: string?): boolean
	local body = KafuAssets.get(heroId, "Body")
	return body ~= nil and body:FindFirstChild("UpperTorso") ~= nil
end

return KafuAssets

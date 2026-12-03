-- Client-side view of the local player's hero and ability cooldowns.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Combat)
local Heroes = require(Shared.Heroes)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer

local ClientState = {}

-- The ally under the crosshair while the hero has a touch heal (Siraj), for the HUD prompt
ClientState.touchTarget = nil :: Model?

local serverReadyAt = {} -- from the server
local localReadyAt = {} -- local prediction (rapid-fire abilities the server doesn't report every time)
local charges = {}
local spin = { start = 0, last = 0 } -- spin-up guns (Raad)

function ClientState.now(): number
	return Workspace:GetServerTimeNow()
end

function ClientState.hero()
	return Heroes.get(player:GetAttribute("Hero"))
end

function ClientState.mode(): string?
	local mode = player:GetAttribute("Mode")
	if mode == nil or mode == "" then
		return nil
	end
	return mode
end

function ClientState.ability(slot: string)
	return Heroes.getAbility(ClientState.hero(), slot, ClientState.mode())
end

function ClientState.readyAt(slot: string): number
	return math.max(serverReadyAt[slot] or 0, localReadyAt[slot] or 0)
end

function ClientState.charges(slot: string, def): number?
	if not def or not def.charges then
		return nil
	end
	return charges[slot] or def.charges
end

-- True while a second press of the slot does something (Sakhr's wall, Raad's brace)
function ClientState.canRecast(slot: string): boolean
	return player:GetAttribute("Recast" .. slot) == true
end

function ClientState.isReady(slot: string, def): boolean
	if not def then
		return false
	end
	if ClientState.canRecast(slot) then
		return true
	end
	local t = ClientState.now()
	if def.charges then
		return (ClientState.charges(slot, def) or 0) > 0 and t >= (localReadyAt[slot] or 0)
	end
	return t >= ClientState.readyAt(slot)
end

function ClientState.fireRateMult(): number
	if ClientState.now() < (player:GetAttribute("FireRateUntil") or 0) then
		return player:GetAttribute("FireRateMult") or 1
	end
	return 1
end

-- Mark an ability as used right away, before the server answers.
function ClientState.predictUse(slot: string, def)
	local t = ClientState.now()
	if def.charges then
		charges[slot] = math.max(0, (charges[slot] or def.charges) - 1)
		localReadyAt[slot] = t + 0.15
		if (serverReadyAt[slot] or 0) <= t then
			serverReadyAt[slot] = t + def.cooldown
		end
		return
	end
	if ClientState.canRecast(slot) then
		return
	end
	local cooldown = def.cooldown or 0
	if def.spinUp then
		-- Same spin-up rule as the server
		if t - spin.last > def.spinUp.reset then
			spin.start = t
		end
		spin.last = t
		local braced = t < (player:GetAttribute("BraceUntil") or 0)
		cooldown = if braced then def.spinUp.to else Combat.spinCooldown(def.spinUp, t - spin.start)
	end
	if def.rageCooldown then
		local character = player.Character
		if character and t < (character:GetAttribute("RageUntil") or 0) then
			cooldown = def.rageCooldown
		end
	end
	if slot == "Primary" or slot == "Secondary" then
		cooldown /= ClientState.fireRateMult()
	end
	localReadyAt[slot] = t + cooldown
end

function ClientState.reset()
	table.clear(serverReadyAt)
	table.clear(localReadyAt)
	table.clear(charges)
end

function ClientState.start()
	Remotes.get("AbilityState").OnClientEvent:Connect(function(data)
		serverReadyAt[data.slot] = data.readyAt
		localReadyAt[data.slot] = nil
		charges[data.slot] = data.charges
	end)
	player:GetAttributeChangedSignal("Hero"):Connect(ClientState.reset)
end

return ClientState

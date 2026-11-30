-- KAFU client entry point.

local AbilityInfoUI = require(script.AbilityInfoUI)
local ClientState = require(script.ClientState)
local Effects = require(script.Effects)
local HeroSelectUI = require(script.HeroSelectUI)
local HUD = require(script.HUD)
local InputController = require(script.InputController)
local KillFeed = require(script.KillFeed)

ClientState.start()
Effects.start()
HUD.start()
KillFeed.start()
HeroSelectUI.start()
AbilityInfoUI.start()

InputController.start({
	isMenuOpen = HeroSelectUI.isOpen,
	onToggleInfo = AbilityInfoUI.toggle,
	onChangeHero = function()
		if HeroSelectUI.isOpen() then
			HeroSelectUI.close()
		else
			HeroSelectUI.open()
		end
	end,
})

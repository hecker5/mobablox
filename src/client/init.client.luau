-- KAFU client entry point.

local AbilityInfoUI = require(script.AbilityInfoUI)
local BarrierView = require(script.BarrierView)
local ClientState = require(script.ClientState)
local Effects = require(script.Effects)
local HeroSelectUI = require(script.HeroSelectUI)
local HUD = require(script.HUD)
local InputController = require(script.InputController)
local KillFeed = require(script.KillFeed)
local MainMenu = require(script.MainMenu)
local MapFX = require(script.MapFX)
local MeleeFeel = require(script.MeleeFeel)
local Nameplates = require(script.Nameplates)
local ScopeUI = require(script.ScopeUI)

ClientState.start()
Effects.start()
MeleeFeel.start()
HUD.start()
KillFeed.start()
MapFX.start()
Nameplates.start()
HeroSelectUI.start()
AbilityInfoUI.start()
ScopeUI.start()
BarrierView.start()

-- The game opens on the main menu: العب -> تدريب -> hero select -> training map
HeroSelectUI.onCancel = MainMenu.cancelSelect
MainMenu.start({
	openHeroSelect = HeroSelectUI.open,
	closeHeroSelect = function()
		HeroSelectUI.close(true)
	end,
})

InputController.start({
	isMenuOpen = function()
		return MainMenu.isOpen() or HeroSelectUI.isOpen()
	end,
	onToggleInfo = AbilityInfoUI.toggle,
	onChangeHero = function()
		if MainMenu.isOpen() then
			return
		end
		if HeroSelectUI.isOpen() then
			HeroSelectUI.close()
		else
			HeroSelectUI.open()
		end
	end,
})

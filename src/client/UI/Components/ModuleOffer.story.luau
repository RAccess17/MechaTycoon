--!strict
-- UI Labs story: a choice of three Modules with each input. Controls: the input and which three.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModuleOffer = require(script.Parent.ModuleOffer)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local useClock = require(script.Parent.Parent.Hooks.useClock)

local SETS: { { string } } =
	{ { "armor", "dash", "weakspot" }, { "salvo", "recovery", "relay" }, { "magazine", "reload", "response" } }

local function Story(props: { input: string, set: number })
	local clock = useClock()
	return React.createElement(ModuleOffer, {
		clock = clock,
		options = SETS[math.clamp(props.set, 1, #SETS)],
		endsAt = os.clock() + 18,
		input = (Enum.PreferredInput :: any)[props.input],
		onChoose = function() end,
	})
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { input = "KeyboardAndMouse", set = 1 },
	story = function(props: { controls: { input: string, set: number } })
		return React.createElement(Story, props.controls)
	end,
}

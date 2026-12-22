--!strict
-- UI Labs story: the zone's tag with each input. Control: the forced input.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local ZoneTag = require(script.Parent.ZoneTag)

local e = React.createElement

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { input = "KeyboardAndMouse" },
	story = function(props: { controls: { input: string } })
		return e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHex("1B1F23"),
			BorderSizePixel = 0,
		}, {
			Tag = e(ZoneTag, {
				title = "SALA DE PRUEBAS",
				input = (Enum.PreferredInput :: any)[props.controls.input],
				onOpen = function() end,
			}),
		})
	end,
}

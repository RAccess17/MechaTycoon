--!strict
-- UI Labs story: the ability boxes ready, recharging, blocked by the stabilization and charging.
-- Control: the forced input.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AbilityBoxes = require(script.Parent.AbilityBoxes)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local e = React.createElement

local function state(partId: string, over: { ready: number?, charging: boolean?, blocked: boolean? }): AbilityBoxes.Box
	return {
		partId = partId,
		ready = over.ready or 1,
		charging = over.charging == true,
		blocked = over.blocked == true,
	}
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { input = "KeyboardAndMouse" },
	story = function(props: { controls: { input: string } })
		local input = (Enum.PreferredInput :: any)[props.controls.input]
		local function at(x: number, tactical: AbilityBoxes.Box, shoulder: AbilityBoxes.Box)
			return e("Frame", { Position = UDim2.fromOffset(x, 24), BackgroundTransparency = 1 }, {
				Boxes = e(AbilityBoxes, { tactical = tactical, shoulder = shoulder, input = input }),
			})
		end
		return e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHex("1B1F23"),
			BorderSizePixel = 0,
		}, {
			Ready = at(24, state("tac_repulsor", {}), state("sh_microrockets", {})),
			Recharging = at(174, state("tac_repulsor", { ready = 0.4 }), state("sh_microrockets", { ready = 0.6 })),
			Blocked = at(324, state("tac_repulsor", { blocked = true }), state("sh_pulse_cannon", {})),
			Charging = at(474, state("tac_repulsor", { ready = 0.1 }), state("sh_pulse_cannon", { charging = true })),
		})
	end,
}

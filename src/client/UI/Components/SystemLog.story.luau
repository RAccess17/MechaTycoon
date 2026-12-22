--!strict
-- UI Labs story: the system lines with a kill (SYS) and a death (ALERTA) arriving every 4 s, and
-- the respawn countdown while destroyed; every other time, with no respawns left.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local SystemLog = require(script.Parent.SystemLog)
local useClock = require(script.Parent.Parent.Hooks.useClock)

local e = React.createElement

local function Loop()
	local clock = useClock()
	local lines, setLines = React.useState({} :: { SystemLog.SystemLine })
	local out, setOut = React.useState(false)
	local down, setDown = React.useState(nil :: SystemLog.Down?)
	React.useEffect(function()
		local running = true
		task.spawn(function()
			local id = 0
			while running do
				local now = os.clock()
				id += 2
				setLines({
					{ id = id - 1, prefix = "SYS", text = "OBJETIVO DESTRUIDO: KRAKEN_88", alarm = false, at = now },
					{ id = id, prefix = "ALERTA", text = "ARMAZÓN DESTRUIDO POR KRAKEN_88", alarm = true, at = now },
				})
				setDown({ by = "KRAKEN_88", at = now, respawnAt = now + 6 })
				setOut(id % 4 == 0)
				task.wait(4)
			end
		end)
		return function()
			running = false
		end
	end, {})
	return e(SystemLog, { clock = clock, scale = 1, lines = lines, down = down, out = out })
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHex("1B1F23"),
			BorderSizePixel = 0,
		}, { Log = e(Loop) })
	end,
}

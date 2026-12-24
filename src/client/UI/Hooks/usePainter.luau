--!strict
-- For what moves on every frame in many pieces at once (the map's dots, the sensors' boxes): `paint` runs
-- before each frame is drawn and writes on the instances itself, through `set`, which touches one only when
-- the value changes. A binding of the clock for each property wrote every one of them on every frame, three
-- hundred of them, and made Roblox lay out and draw the interface again (2026-12-24).
-- `ref(name)` is what a component gives React as the `ref` of an instance to paint.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FrameBudget = require(script.Parent.Parent.Parent.FrameBudget)
local React = require(ReplicatedStorage.Packages.React)

export type Set = (name: string, property: string, value: any) -> ()

type Brush = {
	refs: { [string]: (instance: Instance?) -> () },
	instances: { [string]: Instance },
	last: { [string]: { [string]: any } },
	paint: (set: Set, now: number) -> (),
}

-- Every painter on screen. They run last of all, once the camera and the sensors are done for the frame:
-- painted before them, a box trailed its enemy by one.
local STEP = "HudPaint"
local running: { [Brush]: () -> () } = {}

local paintAll = FrameBudget.wrap(STEP, function()
	for _, paint in running do
		paint()
	end
end)

local function start(brush: Brush, run: () -> ()): () -> ()
	if not RunService:IsRunning() then
		-- A UI Labs story, in the editor.
		local connection = RunService.RenderStepped:Connect(function()
			run()
		end)
		return function()
			connection:Disconnect()
		end
	end
	if next(running) == nil then
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value + 1, paintAll)
	end
	running[brush] = run
	return function()
		running[brush] = nil
		if next(running) == nil then
			RunService:UnbindFromRenderStep(STEP)
		end
	end
end

local function usePainter(paint: (set: Set, now: number) -> ()): (name: string) -> any
	local brush: Brush = React.useRef({ refs = {}, instances = {}, last = {}, paint = paint } :: Brush).current :: any
	brush.paint = paint
	React.useEffect(function()
		local function set(name: string, property: string, value: any)
			local instance, last = brush.instances[name], brush.last[name]
			if instance and last[property] ~= value then
				last[property] = value;
				(instance :: any)[property] = value
			end
		end
		return start(brush, function()
			brush.paint(set, os.clock())
		end)
	end, {})
	return function(name: string): any
		local ref = brush.refs[name]
		if ref == nil then
			ref = function(instance: Instance?)
				brush.instances[name] = instance :: any
				brush.last[name] = {}
			end
			brush.refs[name] = ref
		end
		return ref
	end
end

return usePainter

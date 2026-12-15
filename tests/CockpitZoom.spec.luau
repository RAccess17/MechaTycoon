--!strict
local CockpitCamera = require("../src/shared/Data/CockpitCamera")
local CockpitZoom = require("../src/shared/Logic/CockpitZoom")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local T = CockpitCamera.ZOOM_TIME

local function near(actual: number, expected: number, label: string)
	if math.abs(actual - expected) > 1e-6 then
		error(`{label}: expected {expected}, got {actual}`, 2)
	end
end

test("held: zooms in over ZOOM_TIME with a Quad Out ease and out on release", function()
	local state = CockpitZoom.new()
	equal(CockpitZoom.step(state, false, false, T), 0)
	near(CockpitZoom.step(state, true, false, T / 2), 0.75, "halfway")
	equal(CockpitZoom.step(state, true, false, T), 1)
	equal(CockpitZoom.step(state, true, false, 1), 1)
	equal(CockpitZoom.step(state, false, false, T), 0)
end)

test("toggled: each press flips the zoom, holding does nothing more", function()
	local state = CockpitZoom.new()
	CockpitZoom.step(state, true, true, T)
	equal(state.zoomed, true)
	CockpitZoom.step(state, true, true, T)
	CockpitZoom.step(state, false, true, T)
	equal(state.zoomed, true)
	equal(CockpitZoom.step(state, true, true, T), 0)
	equal(state.zoomed, false)
end)

test("field of view and sensitivity go from normal to the zoom values", function()
	equal(CockpitZoom.fieldOfView(0), 80)
	equal(CockpitZoom.fieldOfView(1), 50)
	equal(CockpitZoom.sensitivity(0), 1)
	near(CockpitZoom.sensitivity(1), 0.6, "zoomed sensitivity")
end)

test("only the arms, the weapon and the Tactical stay visible from the cockpit", function()
	for _, name in { "ArmR", "ArmL", "Weapon", "Tactical" } do
		equal(CockpitZoom.visibleFromCockpit(name), true)
	end
	for _, name in { "Chassis", "Legs", "Shoulder", "Root" } do
		equal(CockpitZoom.visibleFromCockpit(name), false)
	end
end)

TestKit.finish()

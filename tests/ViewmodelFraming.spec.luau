--!strict
local ArmIK = require("../src/shared/Logic/ArmIK")
local TestKit = require("./TestKit")
local ViewmodelFraming = require("../src/shared/Logic/ViewmodelFraming")
local WeaponPoses = require("../src/shared/Data/WeaponPoses")

local test, equal = TestKit.test, TestKit.equal
local vec = ArmIK.vec
local FOV = 80

local function near(actual: number, expected: number, label: string)
	if math.abs(actual - expected) > 1e-6 then
		error(`{label}: expected {expected}, got {actual}`)
	end
end

-- How far the screen line through the projections of `a` and `b` passes from the crosshair.
local function missOnScreen(a: ArmIK.Vec, b: ArmIK.Vec): number
	local ax, ay = ViewmodelFraming.project(a, FOV)
	local bx, by = ViewmodelFraming.project(b, FOV)
	local dx, dy = bx - ax, by - ay
	return math.abs(ax * dy - ay * dx) / math.sqrt(dx * dx + dy * dy)
end

local function along(p: ArmIK.Vec, d: ArmIK.Vec, s: number): ArmIK.Vec
	return vec(p.x + d.x * s, p.y + d.y * s, p.z + d.z * s)
end

local BASE: ViewmodelFraming.Framing = { right = 12, down = 10, depth = 20, converge = 100, cant = 0 }

test("the muzzle shows at the framing's angles", function()
	local muzzle = ViewmodelFraming.muzzle(BASE)
	near(math.deg(math.atan(muzzle.x / -muzzle.z)), 12, "right")
	near(math.deg(math.atan(-muzzle.y / -muzzle.z)), 10, "down")
	near(muzzle.z, -20, "depth")
end)

test("the bore leads to the crosshair", function()
	local muzzle, bore = ViewmodelFraming.muzzle(BASE)
	near(missOnScreen(muzzle, along(muzzle, bore, 30)), 0, "converging")
	-- and meets the view axis where asked
	local t = (-100 - muzzle.z) / bore.z
	local hit = along(muzzle, bore, t)
	near(hit.x, 0, "axis x")
	near(hit.y, 0, "axis y")
end)

test("without a convergence the bore runs parallel to the view and still leads there", function()
	local framing: ViewmodelFraming.Framing = table.clone(BASE) :: any
	framing.converge = nil
	local muzzle, bore = ViewmodelFraming.muzzle(framing)
	equal(bore.z, -1, "straight ahead")
	near(missOnScreen(muzzle, along(muzzle, bore, 30)), 0, "parallel")
end)

test("a convergence inside the muzzle falls back to parallel", function()
	local framing: ViewmodelFraming.Framing = table.clone(BASE) :: any
	framing.converge = 5
	local _, bore = ViewmodelFraming.muzzle(framing)
	equal(bore.z, -1, "parallel")
end)

test("projection is in half-heights of the screen", function()
	local x, y = ViewmodelFraming.project(vec(0, -math.tan(math.rad(40)) * 10, -10), FOV)
	near(x, 0, "x")
	near(y, 1, "bottom edge")
end)

test("every cockpit framing leads to the crosshair and keeps the aiming zone clear", function()
	local framings = { WeaponPoses.VIEWMODEL }
	for _, framing in WeaponPoses.COCKPIT do
		table.insert(framings, framing)
	end
	for _, framing in framings do
		local muzzle, bore = ViewmodelFraming.muzzle(framing)
		near(missOnScreen(muzzle, along(muzzle, bore, 30)), 0, "leads to the crosshair")
		assert(ViewmodelFraming.offAxis(framing) >= WeaponPoses.AIMING_ZONE, "muzzle inside the aiming zone")
		assert(framing.right > 0 and framing.down > 0, "muzzle in the lower-right safe zone")
	end
end)

TestKit.finish()

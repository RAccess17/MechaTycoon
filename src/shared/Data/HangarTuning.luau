--!strict
-- The Hangar's view (docs/ui-ux.md, "Hangar"): a fixed camera in front of the bay and the Frame
-- turning on its pad, so no wall of the bay ever covers it.

export type Lamp = { at: Vector3, brightness: number, color: Color3 }

-- Work lamps that only this player's view has while it is open: the bay's own light leaves the
-- Frame's front dark. Studs from the Frame's feet: X to its right, -Z out of the bay.
local LAMPS: { Lamp } = {
	{ at = Vector3.new(16, 26, -26), brightness = 1.4, color = Color3.fromHex("FFE3CF") },
	{ at = Vector3.new(-20, 10, -22), brightness = 0.7, color = Color3.fromHex("C9CED2") },
}

return table.freeze({
	LAMPS = LAMPS,
	LAMP_ANGLE = 75,
	LAMP_RANGE = 60,
	FIELD_OF_VIEW = 40, -- narrow: the Frame reads as a machine, not as a wide-angle close-up
	FRAME_CENTER = 13.8, -- studs above the Frame's feet
	FRAME_WIDTH = 27, -- studs the camera leaves for it, turned any way
	FRAME_HEIGHT = 33,
	PITCH = math.rad(6), -- the camera looks down on it a little
	START_YAW = math.rad(18), -- a little to its left, so the weapon shows its side
	DRAG_TURN = 0.008, -- radians per pixel dragged
	CLICK_SLOP = 6, -- pixels a press may drift and still be a click on a part, not a turn
	HOVER_FILL = 0.6, -- transparency of the fill on the part under the pointer
	POINTER_REACH = 200, -- studs
	FACE_TURN = math.rad(300), -- radians per second it turns on its own, to show the part on its back
	STICK_TURN = math.rad(140), -- radians per second with the stick all the way
	ENTER_TIME = 0.24, -- seconds, from the avatar's camera (docs/ui-ux.md, "mLento")
})

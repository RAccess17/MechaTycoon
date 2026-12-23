--!strict
-- The tutorial's hint on screen now, as a Charm atom TutorialController fills; nil with none.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)
local Tutorial = require(ReplicatedStorage.Shared.Logic.Tutorial)

local TutorialState = {}

TutorialState.hint = Charm.atom(nil :: Tutorial.Id?)

return TutorialState

--!strict
-- The mission Modules this pilot may choose from now (ModuleService), as a Charm atom
-- ModuleController fills. nil with nothing to choose.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)

local ModuleState = {}

export type Offer = {
	options: { string }, -- ids in Data/Modules
	endsAt: number, -- os.clock() when one is taken at random
}

ModuleState.offer = Charm.atom(nil :: Offer?)

return ModuleState

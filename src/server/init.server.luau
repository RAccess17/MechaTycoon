--!strict
-- Server loader: the only Script on the server. Lists every Service explicitly,
-- in dependency order, then runs Init() on all and Start() on all.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)

-- Add each Service here as it is created (e.g. require(script.Services.DataService)).
local services: { Bootstrap.Entry } = {}

Bootstrap.run(services)

--!strict
-- Client loader: the only LocalScript. Lists every Controller explicitly,
-- in dependency order, then runs Init() on all and Start() on all.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)

-- Add each Controller here as it is created (e.g. require(script.Controllers.InputController)).
local controllers: { Bootstrap.Entry } = {}

Bootstrap.run(controllers)

--!strict
-- Server loader: the only Script on the server. Lists every Service explicitly,
-- in dependency order, then runs Init() on all and Start() on all.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)

local services: { Bootstrap.Entry } = {
	{ name = "DataService", module = require(script.Services.DataService) },
	{ name = "CombatService", module = require(script.Services.CombatService) },
	{ name = "BayService", module = require(script.Services.BayService) },
	{ name = "TelemetryService", module = require(script.Services.TelemetryService) },
	{ name = "DeployService", module = require(script.Services.DeployService) },
	{ name = "LootService", module = require(script.Services.LootService) },
	{ name = "LoadoutService", module = require(script.Services.LoadoutService) },
	{ name = "HangarService", module = require(script.Services.HangarService) },
	{ name = "PlasmaService", module = require(script.Services.PlasmaService) },
	{ name = "EnemyService", module = require(script.Services.EnemyService) },
	{ name = "ModuleService", module = require(script.Services.ModuleService) },
	{ name = "RepairService", module = require(script.Services.RepairService) },
	{ name = "MissionService", module = require(script.Services.MissionService) },
	{ name = "ThermiteService", module = require(script.Services.ThermiteService) },
	{ name = "RocketService", module = require(script.Services.RocketService) },
	{ name = "WarningService", module = require(script.Services.WarningService) },
	{ name = "AbilityService", module = require(script.Services.AbilityService) },
	{ name = "MeleeService", module = require(script.Services.MeleeService) },
	{ name = "BotService", module = require(script.Services.BotService) },
	{ name = "PadService", module = require(script.Services.PadService) },
	{ name = "MatchService", module = require(script.Services.MatchService) },
	{ name = "ZoneService", module = require(script.Services.ZoneService) },
	{ name = "DebugService", module = require(script.Services.DebugService) },
	{ name = "DevService", module = require(script.Services.DevService) },
	{ name = "StressService", module = require(script.Services.StressService) },
}

Bootstrap.run(services)

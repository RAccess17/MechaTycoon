--!strict
-- Client loader: the only LocalScript. Lists every Controller explicitly,
-- in dependency order, then runs Init() on all and Start() on all.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)

local controllers: { Bootstrap.Entry } = {
	{ name = "InputController", module = require(script.Controllers.InputController) },
	{ name = "FrameController", module = require(script.Controllers.FrameController) },
	{ name = "SoundController", module = require(script.Controllers.SoundController) },
	{ name = "CameraController", module = require(script.Controllers.CameraController) },
	{ name = "RocketController", module = require(script.Controllers.RocketController) },
	{ name = "ShieldFxController", module = require(script.Controllers.ShieldFxController) },
	{ name = "WeaponController", module = require(script.Controllers.WeaponController) },
	{ name = "ViewmodelController", module = require(script.Controllers.ViewmodelController) },
	{ name = "MortarSightController", module = require(script.Controllers.MortarSightController) },
	{ name = "CockpitController", module = require(script.Controllers.CockpitController) },
	{ name = "DamageArrowController", module = require(script.Controllers.DamageArrowController) },
	{ name = "MechaFxController", module = require(script.Controllers.MechaFxController) },
	{ name = "LegsController", module = require(script.Controllers.LegsController) },
	{ name = "DestructionFxController", module = require(script.Controllers.DestructionFxController) },
	{ name = "ArrivalFxController", module = require(script.Controllers.ArrivalFxController) },
	{ name = "AbilityFxController", module = require(script.Controllers.AbilityFxController) },
	{ name = "ThermiteFxController", module = require(script.Controllers.ThermiteFxController) },
	{ name = "MeleeController", module = require(script.Controllers.MeleeController) },
	{ name = "CombatSoundController", module = require(script.Controllers.CombatSoundController) },
	{ name = "SensorController", module = require(script.Controllers.SensorController) },
	{ name = "CloakFxController", module = require(script.Controllers.CloakFxController) },
	{ name = "GuardFxController", module = require(script.Controllers.GuardFxController) },
	{ name = "EnemyFxController", module = require(script.Controllers.EnemyFxController) },
	{ name = "LightingController", module = require(script.Controllers.LightingController) },
	{ name = "TutorialController", module = require(script.Controllers.TutorialController) },
	{ name = "MissionController", module = require(script.Controllers.MissionController) },
	{ name = "MatchController", module = require(script.Controllers.MatchController) },
	{ name = "ModuleController", module = require(script.Controllers.ModuleController) },
	{ name = "StationPromptController", module = require(script.Controllers.StationPromptController) },
	{ name = "ZoneController", module = require(script.Controllers.ZoneController) },
	{ name = "MenuController", module = require(script.Controllers.MenuController) },
	{ name = "HudController", module = require(script.Controllers.HudController) },
	{ name = "StressController", module = require(script.Controllers.StressController) },
}

Bootstrap.run(controllers)

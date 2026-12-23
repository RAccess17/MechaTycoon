--!strict
-- The light of each zone (docs/direccion-arte.md, "Iluminación y post-proceso"), applied by each client
-- as its player moves between them (LightingController). Starting values.

export type Name = "Base" | "Mission" | "Arena"

export type Preset = {
	read lighting: { [string]: any }, -- properties of Lighting
	read atmosphere: { [string]: any },
	read color: { [string]: any }, -- ColorCorrectionEffect
	read bloom: { [string]: any },
}

local LightingPresets = {}

LightingPresets.TIME = 1.2 -- seconds from one to another

LightingPresets.LIST = table.freeze({
	-- A warm industrial sunset, safe: low orange sun, long shadows, some haze.
	Base = table.freeze({
		lighting = table.freeze({
			ClockTime = 17.35,
			Brightness = 2.6,
			ExposureCompensation = 0.6,
			Ambient = Color3.fromRGB(188, 170, 156),
			OutdoorAmbient = Color3.fromRGB(196, 178, 164),
			EnvironmentDiffuseScale = 1,
			EnvironmentSpecularScale = 0.6,
		}),
		atmosphere = table.freeze({
			Density = 0.3,
			Offset = 0.2,
			Haze = 1.4,
			Glare = 0.3,
			Color = Color3.fromRGB(214, 180, 148),
			Decay = Color3.fromRGB(120, 86, 66),
		}),
		color = table.freeze({
			Brightness = 0,
			Contrast = 0.06,
			Saturation = 0.05,
			TintColor = Color3.fromRGB(255, 243, 230),
		}),
		bloom = table.freeze({ Intensity = 0.35, Size = 20, Threshold = 1.6 }),
	}),
	-- Dust under a covered sky, hostile: flat grey light, and the distance lost in the haze.
	Mission = table.freeze({
		lighting = table.freeze({
			ClockTime = 12.6,
			Brightness = 1.9,
			ExposureCompensation = 0.5,
			Ambient = Color3.fromRGB(116, 113, 108),
			OutdoorAmbient = Color3.fromRGB(144, 140, 132),
			EnvironmentDiffuseScale = 0.8,
			EnvironmentSpecularScale = 0.4,
		}),
		atmosphere = table.freeze({
			Density = 0.38,
			Offset = 0,
			Haze = 2.6,
			Glare = 0,
			Color = Color3.fromRGB(176, 166, 150),
			Decay = Color3.fromRGB(118, 108, 94),
		}),
		color = table.freeze({
			Brightness = 0,
			Contrast = 0.14,
			Saturation = -0.18,
			TintColor = Color3.fromRGB(255, 248, 238),
		}),
		bloom = table.freeze({ Intensity = 0.3, Size = 18, Threshold = 1.8 }),
	}),
	-- Cold and plain, to read rivals: high clear light, short shadows, hardly any haze.
	Arena = table.freeze({
		lighting = table.freeze({
			ClockTime = 12.2,
			Brightness = 2.6,
			ExposureCompensation = 0,
			Ambient = Color3.fromRGB(84, 88, 94),
			OutdoorAmbient = Color3.fromRGB(112, 118, 126),
			EnvironmentDiffuseScale = 0.7,
			EnvironmentSpecularScale = 0.5,
		}),
		atmosphere = table.freeze({
			Density = 0.2,
			Offset = 0,
			Haze = 0.6,
			Glare = 0,
			Color = Color3.fromRGB(196, 204, 212),
			Decay = Color3.fromRGB(110, 118, 128),
		}),
		color = table.freeze({
			Brightness = 0,
			Contrast = 0.04,
			Saturation = 0,
			TintColor = Color3.fromRGB(255, 255, 255),
		}),
		bloom = table.freeze({ Intensity = 0.2, Size = 16, Threshold = 2 }),
	}),
}) :: { [Name]: Preset }

return table.freeze(LightingPresets)

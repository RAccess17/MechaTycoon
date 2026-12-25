--!strict
-- What the finished mission paid (docs/ui-ux.md, "Informe de misión"). The time left to choose is the mission
-- panel's countdown. Every number is the server's (LootService).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Logic.Format)
local MenuState = require(script.Parent.Parent.State.MenuState)
local React = require(ReplicatedStorage.Packages.React)
local ReportPanel = require(script.Parent.Parent.Components.ReportPanel)

export type Props = {
	report: MenuState.Report,
	redeploying: boolean, -- already chosen: waiting for the rest of the squad
	onChoose: (redeploy: boolean) -> (),
	input: Enum.PreferredInput?, -- stories force one
}

local function MissionReport(props: Props)
	local report = props.report
	local extra: { ReportPanel.Line } = {}
	if report.missed > 0 then
		table.insert(extra, {
			tags = "Tag",
			text = `ENTRASTE EN LA OLEADA {report.missed + 1} · SE PAGAN LAS QUE PELEASTE`,
		})
	end
	if report.elite > 0 then
		table.insert(extra, { tags = "Tag", text = `+{report.elite} ISÓTOPOS · ARMAZÓN HOSTIL` })
	end
	if report.unlocked then
		table.insert(extra, { tags = "Body Good", text = `AMENAZA {Format.roman(report.unlocked)} DESBLOQUEADA` })
	end
	return React.createElement(ReportPanel, {
		header = `INFORME · AMENAZA {Format.roman(report.threat)} · OLEADAS {report.cleared}/{report.waves}`,
		title = if report.held then "RELÉ ASEGURADO" else "MISIÓN FALLIDA",
		pay = report.pay,
		body = {},
		extra = extra,
		why = "SOLO COBRA QUIEN DAÑA A LOS ENEMIGOS",
		again = "REDESPLEGAR",
		waiting = "ESPERANDO AL ESCUADRÓN",
		chosen = props.redeploying,
		onChoose = props.onChoose,
		input = props.input,
	})
end

return MissionReport

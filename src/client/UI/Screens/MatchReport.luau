--!strict
-- What the finished arena match paid and how everyone did in it (docs/ui-ux.md, "Informe de partida"). The time
-- left to choose is the match panel's countdown. Every number is the server's (LootService).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Matches = require(ReplicatedStorage.Shared.Data.Matches)
local MenuState = require(script.Parent.Parent.State.MenuState)
local React = require(ReplicatedStorage.Packages.React)
local ReportPanel = require(script.Parent.Parent.Components.ReportPanel)

export type Props = {
	report: MenuState.MatchReport,
	chosen: boolean, -- already chosen: waiting for the rest
	onChoose: (again: boolean) -> (),
	input: Enum.PreferredInput?, -- stories force one
}

local function MatchReport(props: Props)
	local report = props.report
	local body: { ReportPanel.Line } = {}
	for index, standing in report.standings do
		table.insert(body, {
			tags = if standing.own then "Body Good" else "Body",
			text = `{index}  {Format.upper(standing.name)}`,
			value = `{standing.kills} / {standing.deaths}`,
		})
	end
	local alone = #report.standings < 2
	if not alone then
		table.insert(body, 1, { tags = "Tag", text = "OPERADOR", value = "DERRIBOS / BAJAS" })
	end
	if report.bots > 0 then
		table.insert(body, { tags = "Tag", text = `BOTS DERRIBADOS: {report.bots}` })
	end
	local extra: { ReportPanel.Line } = {}
	if alone then
		table.insert(extra, { tags = "Tag", text = "SIN OTROS OPERADORES · SIN BONO DE PUESTO" })
	end
	if report.pay.isotopes > report.pay.leveled then
		table.insert(extra, { tags = "Tag", text = `+{report.pay.isotopes - report.pay.leveled} ISÓTOPOS` })
	end
	return React.createElement(ReportPanel, {
		header = `INFORME · {Matches.TITLE} · TODOS CONTRA TODOS`,
		title = if alone or not report.pay.participated then "PARTIDA TERMINADA" else `{report.place}.º PUESTO`,
		pay = report.pay,
		body = body,
		extra = extra,
		why = "SOLO COBRA QUIEN DAÑA A SUS RIVALES",
		again = "OTRA PARTIDA",
		waiting = "ESPERANDO A LOS DEMÁS",
		chosen = props.chosen,
		onChoose = props.onChoose,
		input = props.input,
	})
end

return MatchReport

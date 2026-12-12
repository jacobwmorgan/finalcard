--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Effect = { kind: string, amount: number }
export type Card = {
	id: string,
	name: string,
	class: string,
	kind: string,
	cost: number,
	attack: number?,
	health: number?,
	manaBonus: number?,
	haste: boolean?,
	effects: { Effect },
}

local cardsFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cards")

local function req(id: string, raw: any, field: string, expected: string): any
	if typeof(raw) ~= "table" then
		error(string.format("%s: expected a table while reading '%s', got %s", id, field, typeof(raw)), 2)
	end
	local value = raw[field]
	if typeof(value) ~= expected then
		error(string.format("%s: '%s' must be a %s, got %s", id, field, expected, typeof(value)), 2)
	end
	return value
end

local function parse(id: string, raw: any): Card
	local effects: { Effect } = {}
	local rawEffects = raw.Effects or {}
	for i, e in rawEffects do
		table.insert(effects, {
			kind = req(`{id} effect {i}`, e, "Kind", "string"),
			amount = req(`{id} effect {i}`, e, "Amount", "number"),
		})
	end

	local card: Card = {
		id = id,
		name = req(id, raw, "DisplayName", "string"),
		class = req(id, raw, "Class", "string"),
		kind = req(id, raw, "Kind", "string"),
		cost = req(id, raw, "Cost", "number"),
		effects = effects,
	}

	-- optional fields go AFTER the table exists
	if card.kind == "Creature" then
		card.attack = req(id, raw, "Attack", "number")
		card.health = req(id, raw, "Health", "number")
	end
	if raw.ManaBonus ~= nil then
		card.manaBonus = req(id, raw, "ManaBonus", "number")
	end
	if raw.Haste ~= nil then
		card.haste = req(id, raw, "Haste", "boolean")
	end

	return card
end
local CardDB = {}
local cards: { [string]: Card } = {}

for _, module in cardsFolder:GetChildren() do
	if module:IsA("ModuleScript") then
		cards[module.Name] = parse(module.Name, require(module))
	end
end

function CardDB.get(id: string): Card
	local card = cards[id]
	assert(card, "Unknown card id: " .. id)
	return card
end

function CardDB.getAll(): { [string]: Card }
	return cards
end

function CardDB.find(id: string): Card?
	return cards[id]
end

return CardDB
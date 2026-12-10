local Match = require(script.Parent.Match)
local CardDB = require(game:GetService("ReplicatedStorage").Shared.CardDB)

-- build a quick test deck from whatever cards you have
local ids = {}
for id in CardDB.getAll() do
	table.insert(ids, id)
end
local deck = {}
for i = 1, 20 do
	deck[i] = ids[(i - 1) % #ids + 1]
end

local function dump(state)
	for side, p in state.players do
		local parts = {}
		for _, c in p.board do
			table.insert(parts, `{c.name}#{c.uid} {c.attack}/{c.health}`)
		end
		print(`P{side}: life {p.life}, slots {p.slots}/{p.maxSlots}, hand {#p.hand}, board [{table.concat(parts, ", ")}]`)
	end
end

local state = Match.new(deck, deck, 1)




state.players[1].hand = { "knight" }
state.players[2].hand = { "knight" }
state.players[1].slots = 10

print(Match.playCard(state, 1, "knight"))      -- true
local a = state.players[1].board[1].uid
print(Match.attack(state, 1, a, nil))          -- false: Attacker cannot attack (sick)

Match.endTurn(state, 1)
state.players[2].slots = 10                    -- set AFTER endTurn
print(Match.playCard(state, 2, "knight"))      -- true
Match.endTurn(state, 2)

local b = state.players[2].board[1].uid
print(Match.attack(state, 1, a, nil))          -- false: Must clear enemy creatures first
print(Match.attack(state, 1, a, b))            -- true: trade
print(table.concat(state.log, "\n"))

-- make a creature weak enough to die
state.players[2].board[1].health = 1
Match.endTurn(state, 1)
Match.endTurn(state, 2) -- back to P1, creatures can attack again
print(Match.attack(state, 1, a, b))
dump(state) -- P2's knight should be gone
print(table.concat(state.log, "\n")) -- should include "was destroyed"
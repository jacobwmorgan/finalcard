--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Match = require(script.Parent.Match)
local CardDB = require(ReplicatedStorage.Shared.CardDB)

local remotesFolder = Instance.new("Folder")
remotesFolder.Name = "Remotes"

local events: { [string]: RemoteEvent } = {}

for _, name in { "PlayCard", "Attack", "EndTurn", "Discard", "TapMana", "RequestState", "StateUpdated", "ActionError" } do    local e = Instance.new("RemoteEvent")
    e.Name = name
    e.Parent = remotesFolder
    events[name] = e
end
remotesFolder.Parent = ReplicatedStorage

-- test deck: creatures only, since playCard doesn't handle spells yet
local deck: { string } = {}
local creatureIds: { string } = {}
for id, card in CardDB.getAll() do
	if card.kind == "Creature" then
		table.insert(creatureIds, id)
	end
end
for i = 1, 20 do
	deck[i] = creatureIds[(i - 1) % #creatureIds + 1]
end

local matches: { [Player]: Match.GameState } = {}


-- hotseat: the view is always from the active side's point of view
local function viewFor(state: Match.GameState)
	local me = state.players[state.active]
	local them = state.players[3 - state.active]
	local log = {}
	for i = math.max(1, #state.log - 9), #state.log do
		table.insert(log, state.log[i])
	end
	return {
		active = state.active,
		turn = state.turn,
		winner = state.winner,
        maxHand = Match.MAX_HAND,
		me = { life = me.life, mana = me.mana, maxMana = me.maxMana, hand = me.hand, board = me.board },
		them = { life = them.life, handSize = #them.hand, board = them.board }, -- size only
		log = log,
	}
end


local function push(player: Player)
	local state = matches[player]
	if state then
		events.StateUpdated:FireClient(player, viewFor(state))
	end
end

local function startMatch(player: Player)
	local state = Match.new(deck, deck)
	matches[player] = state
	push(player)
end

events.RequestState.OnServerEvent:Connect(function(player: Player)
	if not matches[player] then
		startMatch(player)
	else
		push(player)
	end
end)


events.PlayCard.OnServerEvent:Connect(function(player: Player, cardId: unknown)
	local state = matches[player]
	if not state or typeof(cardId) ~= "string" then
		return
	end
	local ok, err = Match.playCard(state, state.active, cardId)
	if not ok then
		events.ActionError:FireClient(player, err)
	end
	push(player)
end)

events.Discard.OnServerEvent:Connect(function(player: Player, cardId: unknown)
	local state = matches[player]
	if not state or typeof(cardId) ~= "string" then
		return
	end
	local ok, err = Match.discard(state, state.active, cardId)
	if not ok then
		events.ActionError:FireClient(player, err)
	end
	push(player)
end)

events.Attack.OnServerEvent:Connect(function(player: Player, attackerUid: unknown, targetUid: unknown)
	local state = matches[player]
	if not state or typeof(attackerUid) ~= "number" then
		return
	end
	if targetUid ~= nil and typeof(targetUid) ~= "number" then
		return
	end
	local ok, err = Match.attack(state, state.active, attackerUid, targetUid :: number?)
	if not ok then
		events.ActionError:FireClient(player, err)
	end
	push(player)
end)

events.TapMana.OnServerEvent:Connect(function(player: Player, uid: unknown)
    local state = matches[player]
    if not state or typeof(uid) ~= "number" then
        return
    end
    local ok, err = Match.tapForMana(state, state.active, uid)
    if not ok then
    	events.ActionError:FireClient(player, err)
    end
    push(player)

end)



events.EndTurn.OnServerEvent:Connect(function(player: Player)
	local state = matches[player]
	if not state then
		return
	end
	local ok, err = Match.endTurn(state, state.active)
	if not ok then
		events.ActionError:FireClient(player, err)	
	end
	push(player)
end)

Players.PlayerRemoving:Connect(function(player)
	matches[player] = nil
end)
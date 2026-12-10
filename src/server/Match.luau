--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CardDB = require(ReplicatedStorage.Shared.CardDB)

local STARTING_LIFE = 20
local STARTING_HAND = 5
local MAX_SLOTS = 10
local MAX_BOARD = 5

export type Creature = {
	uid: number,
	cardId: string,
	name: string,
	attack: number,
	health: number,
	canAttack: boolean,
}

export type Player = {
    life: number,
    deck: {string},
    hand: {string},
    board: {Creature},
    slots: number,
    maxSlots: number,
}

export type GameState = {
    players : { Player },
    active: number,
    turn: number,
    nextUid: number,
    winner: number?,
    log: { string },
}

local Match = {}

local function shuffle(list: { string }, rng: Random)

    for i = #list, 2, -1 do
        local j = rng:NextInteger(1, i)
        list[i], list[j] = list[j], list[i]
    end
end

local function label(side: number): string
    return "P" .. side
end

local function checkWinner(state: GameState)
    for side, player in state.players do
        if player.life <= 0 then
            state.winner = 3 - side
            table.insert(state.log, "P" .. (3 - side) .. " wins!")
            return
        end
    end
end

local function removeDead(state: GameState)
	for side, p in state.players do
		for i = #p.board, 1, -1 do -- iterate backwards when removing
			if p.board[i].health <= 0 then
				table.insert(state.log, `{label(side)}'s {p.board[i].name} was destroyed`)
				table.remove(p.board, i)
			end
		end
	end
end

function Match.new(deck1: { string }, deck2: { string }, seed: number?): GameState
    local rng = Random.new(seed)
    local function newPlayer(list: { string }): Player
        local deck = table.clone(list)
        shuffle(deck, rng)
        return {
            life = STARTING_LIFE,
            deck = deck,
            hand = {},
            board = {},
            slots = 0,
            maxSlots = 0,
        }
    end

    local state: GameState = {
        players = { newPlayer(deck1), newPlayer(deck2) },
        active = 1,
        turn = 1,
        nextUid = 1,
        winner = nil,
        log = {},
    }
    for side = 1, 2 do
        Match.draw(state, side, STARTING_HAND)
    end
    Match.startTurn(state)

    return state
end

function Match.draw(state: GameState, side: number, count: number)
    local player = state.players[side]
    for _ = 1, count do
        if #player.deck > 0 then
            local cardId = table.remove(player.deck)
            table.insert(player.hand, cardId)
        end
    end
end

function Match.startTurn(state: GameState)
    local player = state.players[state.active]
    player.maxSlots = math.min(player.maxSlots + 1, MAX_SLOTS)
    player.slots = player.maxSlots
    Match.draw(state, state.active, 1)
    for _, creature in player.board do
        creature.canAttack = true
    end
end

function Match.endTurn(state: GameState, side: number): (boolean, string?)
	if state.winner then
		return false, "Game is over"
	end
	if side ~= state.active then
		return false, "It is not this player's turn"
	end
	state.active = 3 - state.active
	state.turn += 1
	Match.startTurn(state)
	return true, nil
end

function Match.playCard(state: GameState, side: number, cardId: string): (boolean, string?)
    if state.winner then
        return false, "Game is over"
    end

    if side ~= state.active then
        return false, "It is not this player's turn"
    end

    local player = state.players[side]
    local handIndex: number? = nil
    for i, id in player.hand do
        if id == cardId then
            handIndex = i
            break
        end
    end

    if handIndex == nil then
        return false, "Card is not in hand"
    end

    local card = CardDB.find(cardId)
    if card == nil then
        return false, "Unknown card"
    end
    if card.kind ~= "Creature" then
        return false, "Only creatures can be played"
    end

    local cost = card.cost or 0
    if player.slots < cost then
        return false, "Not enough slots"
    end

    if #player.board >= MAX_BOARD then
        return false, "Board is full"
    end

    table.remove(player.hand, handIndex)
    player.slots -= cost

    local creature: Creature = {
        uid = state.nextUid,
        cardId = cardId,
        name = card.name,
        attack = card.attack :: number,
        health = card.health :: number,
        canAttack = false,
    }

    state.nextUid += 1
    table.insert(player.board, creature)
    table.insert(state.log, (label(side)) .. " played " .. creature.name)

    return true, nil
end

function Match.attack(state: GameState, side: number, attackerUid: number, targetUid: number?): (boolean, string?)
    if state.winner then
        return false, "Game is over"
    end
    if side ~= state.active then
        return false, "It is not this player's turn"
    end

    local player = state.players[side]
    local opponent = state.players[3 - side]

    local attacker: Creature? = nil
    for _, creature in player.board do
        if creature.uid == attackerUid then
            attacker = creature
            break
        end
    end

    if attacker == nil then
        return false, "Attacker not found"
    end

    if not attacker.canAttack then
        return false, "Attacker cannot attack"
    end

    if targetUid == nil then
        -- attacking the player
        if #opponent.board > 0 then
            return false, "Must clear enemy creatures first"
        end

        opponent.life -= attacker.attack
        attacker.canAttack = false
        table.insert(state.log, `{label(side)}'s {attacker.name} hits {label(3 - side)} for {attacker.attack}`)
        checkWinner(state)
        return true, nil
    end

    local target: Creature? = nil
    for _, creature in opponent.board do
        if creature.uid == targetUid then
            target = creature
            break
        end
    end

    if target == nil then
        return false, "Target not found"
    end
    -- both creatures deal damage simultaneously
	target.health -= attacker.attack
	attacker.health -= target.attack
	attacker.canAttack = false

	table.insert(state.log, `{label(side)}'s {attacker.name} attacked {label(3 - side)}'s {target.name}`)
	removeDead(state) -- the only place creatures are removed and "destroyed" is logged

	return true, nil
end


return Match
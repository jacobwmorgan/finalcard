--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CardDB = require(ReplicatedStorage.Shared.CardDB)

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local Components = require(script.Parent.UI.Components)

-- SetCore can fail if called before Roblox has registered it, so retry
local function hideTopbar()
	for _ = 1, 10 do
		local ok = pcall(function()
			StarterGui:SetCore("TopbarEnabled", false)
		end)
		if ok then
			return
		end
		task.wait(0.5)
	end
end

hideTopbar()

local remotes = ReplicatedStorage:WaitForChild("Remotes") :: Folder
local playCard = remotes:WaitForChild("PlayCard") :: RemoteEvent
local attack = remotes:WaitForChild("Attack") :: RemoteEvent
local endTurn = remotes:WaitForChild("EndTurn") :: RemoteEvent
local discard = remotes:WaitForChild("Discard") :: RemoteEvent
local requestState = remotes:WaitForChild("RequestState") :: RemoteEvent
local stateUpdated = remotes:WaitForChild("StateUpdated") :: RemoteEvent
local tapMana = remotes:WaitForChild("TapMana") :: RemoteEvent

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "GameGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui


local background = Instance.new("Frame")
background.Size = UDim2.fromScale(1, 1)
background.BackgroundColor3 = Color3.fromRGB(25, 22, 30)
background.Parent = gui

local board = Instance.new("Frame")
board.AnchorPoint = Vector2.new(0.5, 0.5)
board.Position = UDim2.fromScale(0.5, 0.5)
board.Size = UDim2.fromScale(1, 1)
board.BackgroundTransparency = 1
board.Parent = background

local ratio = Instance.new("UIAspectRatioConstraint")
ratio.AspectRatio = 16 / 9
ratio.Parent = board

-- rows: name, top edge, bottom edge (as fractions of board height)
local enemyBoard = Components.makeRow(board, "EnemyBoard", 0.28, 0.45)
local myBoard = Components.makeRow(board, "MyBoard", 0.50, 0.67)
local myHand = Components.makeRow(board, "MyHand", 0.72, 1.0)


-- plain buttons/labels, to be replaced later
local function makeButton(text: string, pos: UDim2, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Text = text
	b.TextScaled = true
	b.Position = pos
	b.Size = size
	b.BackgroundColor3 = Color3.fromRGB(70, 70, 90)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Parent = board
	return b
end

local enemyHero = makeButton("Enemy", UDim2.fromScale(0.4, 0.02), UDim2.fromScale(0.2, 0.1))
local endTurnButton = makeButton("End Turn", UDim2.fromScale(0.85, 0.45), UDim2.fromScale(0.13, 0.08))


local info = Instance.new("TextLabel")
info.BackgroundTransparency = 1
info.TextColor3 = Color3.new(1, 1, 1)
info.TextScaled = true
info.Position = UDim2.fromScale(0.02, 0.02)
info.Size = UDim2.fromScale(0.3, 0.1)
info.TextXAlignment = Enum.TextXAlignment.Left
info.Parent = board



local selectedUid: number? = nil
local wasTapped: { [number]: boolean } = {}

local function clear(row: Frame)
	for _, child in row:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- error toast
local actionError = remotes:WaitForChild("ActionError") :: RemoteEvent
local toast = Instance.new("TextLabel")
toast.BackgroundColor3 = Color3.fromRGB(120, 40, 40)
toast.TextColor3 = Color3.new(1, 1, 1)
toast.TextScaled = true
toast.Position = UDim2.fromScale(0.3, 0.88)
toast.Size = UDim2.fromScale(0.4, 0.06)
toast.Visible = false
toast.ZIndex = 10
toast.Parent = board

actionError.OnClientEvent:Connect(function(message: string)
	toast.Text = message
	toast.Visible = true
	task.delay(2, function()
		if toast.Text == message then
			toast.Visible = false
		end
	end)
end)

-- tap-for-mana button (must exist before render uses it)
local tapManaButton = makeButton("Tap for Mana", UDim2.fromScale(0.85, 0.35), UDim2.fromScale(0.13, 0.08))
tapManaButton.Visible = false

tapManaButton.MouseButton1Click:Connect(function()
	if selectedUid then
		tapMana:FireServer(selectedUid)
		selectedUid = nil
	end
end)

local function render(view: any)
	clear(myHand)
	clear(myBoard)
	clear(enemyBoard)

	-- drop a stale selection, and show the mana button if it applies
	local selectedCreature = nil
	for _, c in view.me.board do
		if c.uid == selectedUid then
			selectedCreature = c
		end
	end
	if selectedCreature == nil then
		selectedUid = nil
	end
	tapManaButton.Visible = selectedCreature ~= nil
		and selectedCreature.manaBonus ~= nil
		and not selectedCreature.tapped
		and not selectedCreature.sick

	-- enemy face is open only when they have no untapped creatures
	local blockers = false
	for _, creature in view.them.board do
		if not creature.tapped then
			blockers = true
			break
		end
	end
	enemyHero.BackgroundColor3 = if selectedUid and not blockers
		then Color3.fromRGB(150, 50, 50)
		else Color3.fromRGB(70, 70, 90)

	-- HUD
	local overLimit = #view.me.hand > view.maxHand
	if view.winner then
		info.Text = `P{view.winner} wins!`
	elseif overLimit then
		info.Text = `Discard {#view.me.hand - view.maxHand} card(s) to continue`
	else
		info.Text = `P{view.active}'s turn | Life {view.me.life} | Mana {view.me.mana}`
	end
	enemyHero.Text = `Enemy: {view.them.life} life ({view.them.handSize} cards)`

	-- my hand
	for _, id in view.me.hand do
		local card = CardDB.get(id)
		local button = Components.makeCard(myHand, card.name, card.cost, card.attack, card.health)
		if overLimit then
			local stroke = Instance.new("UIStroke")
			stroke.Color = Color3.fromRGB(255, 80, 80)
			stroke.Thickness = 3
			stroke.Parent = button
		end
		button.MouseButton1Click:Connect(function()
			if overLimit then
				discard:FireServer(id)
			else
				playCard:FireServer(id)
			end
		end)
	end

	-- my board
	for _, creature in view.me.board do
		local data = CardDB.get(creature.cardId)
		local button = Components.makeCard(myBoard, creature.name, data.cost, creature.attack, creature.health)

		Components.setTapped(button, creature.tapped, wasTapped[creature.uid] == false and creature.tapped)
		wasTapped[creature.uid] = creature.tapped

		if creature.sick then
			button.BackgroundTransparency = 0.5
		end
		if creature.uid == selectedUid then
			local stroke = Instance.new("UIStroke")
			stroke.Color = Color3.fromRGB(255, 220, 80)
			stroke.Thickness = 3
			stroke.Parent = button
		end

		button.MouseButton1Click:Connect(function()
			if creature.tapped or creature.sick then
				return
			end
			selectedUid = if selectedUid == creature.uid then nil else creature.uid
			render(view)
		end)
	end

	-- enemy board
	for _, creature in view.them.board do
		local data = CardDB.get(creature.cardId)
		local button = Components.makeCard(enemyBoard, creature.name, data.cost, creature.attack, creature.health)
		Components.setTapped(button, creature.tapped, false)

		if selectedUid then -- red outline = valid attack target
			local stroke = Instance.new("UIStroke")
			stroke.Color = Color3.fromRGB(255, 80, 80)
			stroke.Thickness = 3
			stroke.Parent = button
		end

		button.MouseButton1Click:Connect(function()
			if selectedUid then
				attack:FireServer(selectedUid, creature.uid)
				selectedUid = nil
			end
		end)
	end
end

enemyHero.MouseButton1Click:Connect(function()
	if selectedUid then
		attack:FireServer(selectedUid) -- no target = attack the player
		selectedUid = nil
	end
end)

endTurnButton.MouseButton1Click:Connect(function()
	selectedUid = nil
	endTurn:FireServer()
end)

stateUpdated.OnClientEvent:Connect(render)
requestState:FireServer() -- keep this last
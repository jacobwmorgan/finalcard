--!strict
local TweenService = game:GetService("TweenService")
local Components = {}
function Components.makeRow(parent: Frame, name: string, y0: number, y1: number): Frame
    local row = Instance.new("Frame")
    row.Name = name
    row.BackgroundTransparency = 1
    row.Position = UDim2.fromScale(0.1, y0)
    row.Size = UDim2.fromScale(0.8, y1 - y0)
    row.Parent = parent

    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.VerticalAlignment = Enum.VerticalAlignment.Center
    layout.Padding = UDim.new(0.01, 0)
    layout.Parent = row

    return row
end

function Components.makeCard(
        parent: Instance,
        title: string,
        cost: number,
        attack: number?,
        health: number?
    ): TextButton
	local holder = Instance.new("Frame")
	holder.Name = "CardHolder"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(0.12, 1)
	holder.Parent = parent

	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 0.7
	aspect.Parent = holder

	local card = Instance.new("TextButton")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromScale(1, 1)
	card.Text = ""
	card.BackgroundColor3 = Color3.fromRGB(60, 50, 40)
	card.Parent = holder
	Instance.new("UICorner").Parent = card

	local function label(text: string, x: number, y: number, w: number, h: number, color: Color3)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Text = text
		l.TextScaled = true
		l.TextColor3 = color
		l.Position = UDim2.fromScale(x, y)
		l.Size = UDim2.fromScale(w, h)
		l.Parent = card
	end

	label(title, 0.05, 0.25, 0.9, 0.3, Color3.new(1, 1, 1))
	label(tostring(cost), 0.03, 0.02, 0.25, 0.18, Color3.fromRGB(120, 180, 255))
	if attack and health then
		label(tostring(attack), 0.03, 0.78, 0.3, 0.2, Color3.fromRGB(255, 200, 80))
		label(tostring(health), 0.67, 0.78, 0.3, 0.2, Color3.fromRGB(255, 100, 100))
	end

	return card
end

function Components.setTapped(card: GuiObject, tapped: boolean, animate: boolean)
    local size = if tapped then UDim2.fromScale(0.7, 0.7) else UDim2.fromScale(1,1)
    local rotation = if tapped then 90 else 0
    if animate then 
        TweenService:Create(card, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { Rotation = rotation, Size = size }):Play()
    else
        card.Rotation = rotation
        card.Size = size
    end
end


return Components
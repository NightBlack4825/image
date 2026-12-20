-- BATMAN HUB - Notification-style UI (window with sidebar tabs, simple rows)
-- Same library API as BatmanHub.lua: returns { CreateTab, SetUIScale, Destroy }
--   lib.CreateTab(name) -> tab { CreateSection(title, side), Select() }
--   sec.AddToggle / AddButton / AddSlider / AddDropdown / AddInput / AddLabel / AddStatus / AddDiscord
-- Look: dark gradient card, red accent bar, purple (#6900B0) details, white uppercase titles, dim grey text.
-- Light animations (short tweens only, no per-frame loops). Drag the header to move. X / RightControl hides it;
-- the square bat button (same as the old UI) brings it back.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer

local Theme = {
	BgMain = Color3.fromRGB(10, 10, 12),
	BgRow = Color3.fromRGB(20, 20, 25),
	BgHover = Color3.fromRGB(32, 30, 40),
	BgSel = Color3.fromRGB(44, 12, 18),
	Border = Color3.fromRGB(48, 48, 56),
	White = Color3.fromRGB(252, 252, 255),
	TextDim = Color3.fromRGB(165, 165, 178),
	Red = Color3.fromRGB(215, 24, 34),
	RedHover = Color3.fromRGB(240, 50, 60),
	Purple = Color3.fromRGB(105, 0, 176), -- #6900B0
	PurpleHover = Color3.fromRGB(135, 20, 210),
	PurpleSoft = Color3.fromRGB(170, 110, 225),
	Off = Color3.fromRGB(52, 52, 60),
}
local FONT, FONT_BOLD, FONT_BLACK = Enum.Font.GothamMedium, Enum.Font.GothamBold, Enum.Font.GothamBlack
local W, H = 600, 340
local SIDE_W = 138
local ROW_H = 26
local LOGO_URL = "https://raw.githubusercontent.com/NightBlack4825/image/main/Batman%20Logo.jpg"

-- remove old copies
for _, root in ipairs({ gethui and gethui() or nil, game:GetService("CoreGui"), player:FindFirstChild("PlayerGui") }) do
	pcall(function()
		local old = root and root:FindFirstChild("BatmanHubGUI")
		if old then old:Destroy() end
	end)
end

local gui = Instance.new("ScreenGui")
gui.Name = "BatmanHubGUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999998
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.AutoLocalize = false
do
	local ok = false
	if gethui then ok = pcall(function() gui.Parent = gethui() end) and gui.Parent ~= nil end
	if not ok then ok = pcall(function() gui.Parent = game:GetService("CoreGui") end) and gui.Parent ~= nil end
	if not ok then gui.Parent = player:WaitForChild("PlayerGui") end
end

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(parent, px) return new("UICorner", { CornerRadius = UDim.new(0, px or 6) }, parent) end
local function list(parent, pad)
	return new("UIListLayout", { Padding = UDim.new(0, pad or 0), SortOrder = Enum.SortOrder.LayoutOrder }, parent)
end
local function label(parent, text, size, color, font)
	return new("TextLabel", {
		BackgroundTransparency = 1,
		Text = text,
		TextSize = size or 12,
		TextColor3 = color or Theme.White,
		Font = font or FONT,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, parent)
end
local function bgGradient(parent)
	return new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(14, 14, 18)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(44, 6, 24)),
		}),
		Rotation = 135,
	}, parent)
end
-- red -> purple gradient (accent bars, slider fill, dividers)
local function accentGradient(parent, rotation)
	return new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Theme.Red),
			ColorSequenceKeypoint.new(0.5, Theme.Red),
			ColorSequenceKeypoint.new(1, Theme.Purple),
		}),
		Rotation = rotation or 0,
	}, parent)
end
local function isPointer(i)
	return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end
local function isMove(i)
	return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch
end
local function up(s) return string.upper(tostring(s or "")) end

-- ===== animation helpers (short tweens only) =====
local function tw(obj, t, props, style, dir)
	local tween = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tween:Play()
	return tween
end
-- hover: tween the background to hoverColor while the cursor is over it, back to getBase() when it leaves
local function hover(obj, getBase, hoverColor)
	obj.MouseEnter:Connect(function() tw(obj, 0.12, { BackgroundColor3 = hoverColor }) end)
	obj.MouseLeave:Connect(function() tw(obj, 0.15, { BackgroundColor3 = getBase() }) end)
end
-- press: a small "click" squeeze on buttons
local function pressFx(btn)
	local sc = new("UIScale", { Scale = 1 }, btn)
	btn.MouseButton1Down:Connect(function() tw(sc, 0.08, { Scale = 0.94 }) end)
	local function release() tw(sc, 0.14, { Scale = 1 }, Enum.EasingStyle.Back) end
	btn.MouseButton1Up:Connect(release)
	btn.MouseLeave:Connect(release)
end

-- ===== logo (downloaded once, same method as the old UI) =====
local logoAsset
local logoWaiters = {}
local function bindLogo(img, onSet)
	if logoAsset then
		img.Image = logoAsset
		if onSet then onSet() end
	else
		logoWaiters[#logoWaiters + 1] = { img = img, fn = onSet }
	end
end
task.spawn(function()
	local ok, data = pcall(function()
		if typeof(request) == "function" then
			local res = request({ Url = LOGO_URL, Method = "GET" })
			if res and res.Success and res.Body then return res.Body end
		end
		return game:HttpGet(LOGO_URL)
	end)
	if ok and data and #data > 0 and typeof(writefile) == "function" and typeof(getcustomasset) == "function" then
		pcall(function() if makefolder and isfolder and not isfolder("Batman Hub") then makefolder("Batman Hub") end end)
		local file = "Batman Hub/BatmanLogo.jpg"
		if pcall(writefile, file, data) then
			local aOk, id = pcall(getcustomasset, file)
			if aOk and id then
				logoAsset = id
				for _, w in ipairs(logoWaiters) do
					if w.img.Parent then
						w.img.Image = id
						if w.fn then w.fn() end
					end
				end
				logoWaiters = {}
			end
		end
	end
end)

-- ============================ window ============================
local win = new("Frame", {
	Name = "Window",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(W, H),
	BackgroundColor3 = Theme.BgMain,
	BackgroundTransparency = 0.04,
	BorderSizePixel = 0,
	ClipsDescendants = true,
}, gui)
corner(win, 14)
local winStroke = new("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0, Thickness = 1.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, win)
new("UIGradient", {
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.Red),
		ColorSequenceKeypoint.new(0.65, Theme.Red),
		ColorSequenceKeypoint.new(1, Theme.Purple),
	}),
	Rotation = 135,
}, winStroke)
bgGradient(win)
local uiScale = new("UIScale", { Scale = 1 }, win)
local baseScale = 1
-- batman photo from GitHub as a faint background (like the old UI); loaded together with the logo
local bgImg = new("ImageLabel", {
	Name = "BatmanBackground",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Image = "",
	ImageTransparency = 0.8,
	ScaleType = Enum.ScaleType.Crop,
	ZIndex = 0,
}, win)
corner(bgImg, 14)

-- ===== bat button (same square button as the old UI, restyled) =====
local batBtn = new("ImageButton", {
	Name = "BatmanMiniSquare",
	Size = UDim2.fromOffset(54, 54),
	Position = UDim2.new(0, 14, 0.5, -27),
	BackgroundColor3 = Theme.BgMain,
	Image = "",
	ScaleType = Enum.ScaleType.Crop,
	AutoButtonColor = false,
	Visible = false,
}, gui)
corner(batBtn, 12)
local batStroke = new("UIStroke", { Color = Theme.Purple, Thickness = 1.8, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, batBtn)
local batScale = new("UIScale", { Scale = 1 }, batBtn)
local batShade = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 2 }, batBtn)
corner(batShade, 12)
local batGrad = new("UIGradient", {
	Color = ColorSequence.new(Color3.fromRGB(14, 14, 18), Color3.fromRGB(40, 0, 64)),
	Rotation = 135,
}, batBtn)
local batAccent = new("Frame", { Size = UDim2.new(0, 3, 1, -16), Position = UDim2.fromOffset(6, 8), BackgroundColor3 = Theme.Red, BorderSizePixel = 0, ZIndex = 4 }, batBtn)
corner(batAccent, 2)
-- bat "eyes" (kept from the old button; hidden once the logo image loads)
local eyes = {}
for _, e in ipairs({ { 13, 25, 16 }, { 30, 25, -16 } }) do
	local f = new("Frame", { Size = UDim2.fromOffset(11, 3), Position = UDim2.fromOffset(e[1], e[2]), Rotation = e[3], BackgroundColor3 = Theme.White, BorderSizePixel = 0, ZIndex = 4 }, batBtn)
	corner(f, 2)
	eyes[#eyes + 1] = f
end
bindLogo(batBtn, function()
	for _, f in ipairs(eyes) do f.Visible = false end
	batAccent.Visible = false
	batShade.BackgroundTransparency = 0.82
	batGrad.Enabled = false
end)
batBtn.MouseEnter:Connect(function()
	tw(batScale, 0.12, { Scale = 1.08 }, Enum.EasingStyle.Back)
	tw(batStroke, 0.12, { Color = Theme.PurpleHover })
end)
batBtn.MouseLeave:Connect(function()
	tw(batScale, 0.15, { Scale = 1 })
	tw(batStroke, 0.15, { Color = Theme.Purple })
end)

-- open / close with a short scale animation
local animToken = 0
local function setOpen(v)
	animToken += 1
	local my = animToken
	if v then
		batBtn.Visible = false
		win.Visible = true
		uiScale.Scale = baseScale * 0.9
		tw(uiScale, 0.2, { Scale = baseScale }, Enum.EasingStyle.Back)
	else
		local t = tw(uiScale, 0.12, { Scale = baseScale * 0.9 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		t.Completed:Connect(function()
			if animToken ~= my then return end
			win.Visible = false
			uiScale.Scale = baseScale
			batScale.Scale = 0.65
			batBtn.Visible = true
			tw(batScale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
		end)
	end
end
UserInputService.InputBegan:Connect(function(i, processed)
	if not processed and i.KeyCode == Enum.KeyCode.RightControl then setOpen(not win.Visible) end
end)
-- the bat button: drag to move, click (without dragging) to open
do
	local dragging, moved, startIn, startPos
	batBtn.InputBegan:Connect(function(i)
		if isPointer(i) then
			dragging, moved, startIn, startPos = true, false, i.Position, batBtn.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(i)
		if dragging and isMove(i) then
			local d = i.Position - startIn
			if d.Magnitude > 6 then moved = true end
			if moved then
				batBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if dragging and isPointer(i) then
			dragging = false
			if not moved then setOpen(true) end
		end
	end)
end

-- header
local header = new("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, Active = true }, win)
local logoBox = new("Frame", { Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(10, 6), BackgroundColor3 = Theme.BgMain, BorderSizePixel = 0 }, header)
corner(logoBox, 8)
new("UIStroke", { Color = Theme.Purple, Thickness = 1.3 }, logoBox)
local logoImg = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = "", ScaleType = Enum.ScaleType.Crop }, logoBox)
corner(logoImg, 8)
bindLogo(logoImg)
bindLogo(bgImg)
local hTitle = label(header, "BATMAN HUB", 14, Theme.White, FONT_BLACK)
hTitle.Position = UDim2.fromOffset(44, 0)
hTitle.Size = UDim2.fromOffset(110, 38)
local hStatus = label(header, "", 11, Theme.TextDim, FONT_BOLD)
hStatus.Position = UDim2.fromOffset(158, 0)
hStatus.Size = UDim2.new(1, -350, 1, 0)
-- FPS / PING pill
local pill = new("Frame", { Position = UDim2.new(1, -184, 0, 8), Size = UDim2.fromOffset(136, 22), BackgroundColor3 = Theme.BgRow, BorderSizePixel = 0 }, header)
corner(pill, 11)
new("UIStroke", { Color = Theme.Purple, Transparency = 0.2, Thickness = 1.1 }, pill)
local pulse = new("Frame", { Size = UDim2.fromOffset(6, 6), Position = UDim2.fromOffset(9, 8), BackgroundColor3 = Theme.Purple, BorderSizePixel = 0 }, pill)
corner(pulse, 3)
TweenService:Create(pulse, TweenInfo.new(1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { BackgroundTransparency = 0.75 }):Play()
local perf = label(pill, "", 10, Theme.TextDim, FONT_BOLD)
perf.Position = UDim2.fromOffset(22, 0)
perf.Size = UDim2.new(1, -26, 1, 0)
local closeBtn = new("TextButton", {
	Position = UDim2.new(1, -40, 0, 7),
	Size = UDim2.fromOffset(28, 24),
	BackgroundColor3 = Theme.Red,
	BorderSizePixel = 0,
	Text = "X",
	TextSize = 12,
	Font = FONT_BLACK,
	TextColor3 = Theme.White,
	AutoButtonColor = false,
}, header)
corner(closeBtn, 8)
hover(closeBtn, function() return Theme.Red end, Theme.RedHover)
pressFx(closeBtn)
closeBtn.MouseButton1Click:Connect(function() setOpen(false) end)
local divider = new("Frame", { Position = UDim2.fromOffset(12, 38), Size = UDim2.new(1, -24, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, win)
accentGradient(divider, 0)

task.spawn(function()
	local frames, t0 = 0, os.clock()
	local conn = RunService.RenderStepped:Connect(function() frames += 1 end)
	while gui.Parent do
		task.wait(0.5)
		if win.Visible then
			local now = os.clock()
			local fps = math.floor(frames / math.max(now - t0, 0.001) + 0.5)
			frames, t0 = 0, now
			local ping = 0
			pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5) end)
			perf.Text = ("FPS %d | PING %dms"):format(fps, ping)
		else
			frames, t0 = 0, os.clock()
		end
	end
	conn:Disconnect()
end)

-- drag by header
do
	local dragging, startIn, startPos
	header.InputBegan:Connect(function(i)
		if isPointer(i) then dragging, startIn, startPos = true, i.Position, win.Position end
	end)
	UserInputService.InputChanged:Connect(function(i)
		if dragging and isMove(i) then
			local d = i.Position - startIn
			win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if dragging and isPointer(i) then dragging = false end
	end)
end

-- sidebar: search + tab list
local side = new("Frame", { Position = UDim2.fromOffset(10, 46), Size = UDim2.new(0, SIDE_W, 1, -56), BackgroundTransparency = 1 }, win)
local searchBox = new("TextBox", {
	Size = UDim2.new(1, 0, 0, 26),
	BackgroundColor3 = Theme.BgRow,
	BorderSizePixel = 0,
	Text = "",
	PlaceholderText = "Search...",
	PlaceholderColor3 = Theme.TextDim,
	TextColor3 = Theme.White,
	TextSize = 12,
	Font = FONT_BOLD,
	ClearTextOnFocus = false,
	TextXAlignment = Enum.TextXAlignment.Left,
}, side)
corner(searchBox, 8)
new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, searchBox)
local searchStroke = new("UIStroke", { Color = Theme.Border, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, searchBox)
searchBox.Focused:Connect(function() tw(searchStroke, 0.15, { Color = Theme.Purple }) end)
searchBox.FocusLost:Connect(function() tw(searchStroke, 0.2, { Color = Theme.Border }) end)
local tabList = new("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 32),
	Size = UDim2.new(1, 0, 1, -32),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 2,
	ScrollBarImageColor3 = Theme.Purple,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, side)
list(tabList, 4)
new("UIPadding", { PaddingRight = UDim.new(0, 4) }, tabList)

-- content area
local contentArea = new("Frame", { Position = UDim2.fromOffset(SIDE_W + 18, 46), Size = UDim2.new(1, -(SIDE_W + 28), 1, -56), BackgroundTransparency = 1 }, win)
local pageTitle = label(contentArea, "", 13, Theme.White, FONT_BLACK)
pageTitle.Size = UDim2.new(1, 0, 0, 22)
local pagesHolder = new("Frame", { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 1, -26), BackgroundTransparency = 1, ClipsDescendants = true }, contentArea)

-- ===== resize grip (bottom-right corner): drag to make the whole UI bigger / smaller =====
local grip = new("TextButton", {
	Name = "ResizeGrip",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -3, 1, -3),
	Size = UDim2.fromOffset(20, 20),
	BackgroundTransparency = 1,
	Text = "",
	AutoButtonColor = false,
	ZIndex = 10,
}, win)
local gripDots = {}
for _, d in ipairs({ { 14, 14 }, { 8, 14 }, { 14, 8 }, { 2, 14 }, { 8, 8 }, { 14, 2 } }) do
	local f = new("Frame", { Size = UDim2.fromOffset(3, 3), Position = UDim2.fromOffset(d[1], d[2]), BackgroundColor3 = Theme.TextDim, BorderSizePixel = 0, ZIndex = 11 }, grip)
	corner(f, 2)
	gripDots[#gripDots + 1] = f
end
grip.MouseEnter:Connect(function() for _, f in ipairs(gripDots) do tw(f, 0.12, { BackgroundColor3 = Theme.Red }) end end)
grip.MouseLeave:Connect(function() for _, f in ipairs(gripDots) do tw(f, 0.15, { BackgroundColor3 = Theme.TextDim }) end end)
do
	local dragging, startIn, startScale, startPos, active
	-- biggest size allowed: 1920x1080 on screen (and never bigger than the screen itself)
	local function maxScale()
		local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		return math.max(0.5, math.min(1920 / W, 1080 / H, (vp.X - 8) / W, (vp.Y - 8) / H))
	end
	grip.InputBegan:Connect(function(i)
		if isPointer(i) then
			dragging, active, startIn, startScale, startPos = true, i, i.Position, baseScale, win.Position
			for _, f in ipairs(gripDots) do tw(f, 0.1, { BackgroundColor3 = Theme.Red }) end
		end
	end)
	local function stop()
		if not dragging then return end
		dragging = false
		for _, f in ipairs(gripDots) do tw(f, 0.15, { BackgroundColor3 = Theme.TextDim }) end
	end
	UserInputService.InputChanged:Connect(function(i)
		if not dragging or not isMove(i) then return end
		-- touch: only the finger that started the drag; mouse: stop if the button is no longer pressed (release missed)
		if i.UserInputType == Enum.UserInputType.Touch then
			if i ~= active then return end
		elseif not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			stop()
			return
		end
		local d = i.Position - startIn
		-- projects the movement onto the window diagonal: the corner follows the cursor 1:1 (no jumps when dragging more in Y than in X)
		local delta = (d.X * W + d.Y * H) / (W * W + H * H)
		local new_ = math.clamp(startScale + delta, 0.5, maxScale())
		-- the window is centered on its position: move it by half of the growth so the top-left corner stays put
		local grow = Vector2.new(W, H) * (new_ - startScale) / 2
		win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + grow.X, startPos.Y.Scale, startPos.Y.Offset + grow.Y)
		baseScale = new_
		uiScale.Scale = new_
	end)
	UserInputService.InputEnded:Connect(function(i)
		if dragging and isPointer(i) then stop() end
	end)
end

-- ============================ tabs / pages ============================
local tabs = {}
local selectedTab

local function applyVisibility(selected, animate)
	local q = searchBox.Text:lower()
	local searching = q ~= ""
	for _, t in ipairs(tabs) do
		local on = (t == selected)
		local any = false
		for _, sec in ipairs(t.secs) do
			local secAny = false
			for _, r in ipairs(sec.rows) do
				local show = (not searching) or (r.title:lower():find(q, 1, true) ~= nil)
				r.frame.Visible = show and not sec.collapsed
				if show then secAny = true end
			end
			sec.frame.Visible = (not searching) or secAny
			if sec.frame.Visible then any = true end
		end
		local showPage = searching and any or (not searching and on)
		if showPage and not t.page.Visible and animate then
			t.page.Position = UDim2.fromOffset(0, 10)
			tw(t.page, 0.18, { Position = UDim2.fromOffset(0, 0) })
		end
		t.page.Visible = showPage
		local active = on and not searching
		t.btnAcc.Visible = active
		t.active = active
		tw(t.btn, 0.15, { BackgroundColor3 = active and Theme.BgSel or Theme.BgRow, TextColor3 = active and Theme.White or Theme.TextDim })
	end
	pageTitle.Text = searching and "SEARCH" or (selected and up(selected.name) or "")
end
local function selectTab(t, animate)
	selectedTab = t
	for _, x in ipairs(tabs) do x.page.CanvasPosition = Vector2.new(0, 0) end
	applyVisibility(t, animate)
end
searchBox:GetPropertyChangedSignal("Text"):Connect(function() applyVisibility(selectedTab, false) end)

local function updateColumns(tab)
	-- a tab with sections only on the left uses the full width (e.g. Credits)
	local hasRight = tab.rightCount > 0
	tab.left.Size = hasRight and UDim2.new(0.5, -4, 0, 0) or UDim2.new(1, 0, 0, 0)
	tab.right.Visible = hasRight
end

local function createSection(tab, titleText, sideName)
	local isRight = sideName == "right"
	local col = isRight and tab.right or tab.left
	if isRight then tab.rightCount += 1 end
	updateColumns(tab)
	local secFrame = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.fromRGB(24, 14, 17),
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
	}, col)
	corner(secFrame, 10)
	new("UIStroke", { Color = Color3.fromRGB(150, 22, 32), Transparency = 0.45, Thickness = 1.1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, secFrame)
	list(secFrame, 6)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8) }, secFrame)

	local head = new("TextButton", { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, AutoButtonColor = false, Text = "" }, secFrame)
	local hbar = new("Frame", { Size = UDim2.new(0, 3, 0, 12), Position = UDim2.fromOffset(0, 4), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, head)
	corner(hbar, 2)
	accentGradient(hbar, 90)
	local ht = label(head, up(titleText), 12, Theme.White, FONT_BLACK)
	ht.Position = UDim2.fromOffset(10, 0)
	ht.Size = UDim2.new(1, -24, 1, 0)
	local sign = label(head, "-", 12, Theme.RedHover, FONT_BOLD)
	sign.Position = UDim2.new(1, -14, 0, 0)
	sign.Size = UDim2.fromOffset(14, 20)
	sign.TextXAlignment = Enum.TextXAlignment.Center

	local secInfo = { frame = secFrame, rows = {}, collapsed = false }
	tab.secs[#tab.secs + 1] = secInfo
	local order = 0
	head.MouseButton1Click:Connect(function()
		secInfo.collapsed = not secInfo.collapsed
		sign.Text = secInfo.collapsed and "+" or "-"
		tw(sign, 0.15, { TextColor3 = secInfo.collapsed and Theme.TextDim or Theme.RedHover })
		applyVisibility(selectedTab, false)
	end)

	local sec = {}
	local function addRow(titleStr, height, auto)
		order += 1
		local row = new("Frame", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, height or ROW_H),
			AutomaticSize = auto and Enum.AutomaticSize.Y or Enum.AutomaticSize.None,
			BackgroundTransparency = 1,
		}, secFrame)
		secInfo.rows[#secInfo.rows + 1] = { frame = row, title = tostring(titleStr or "") }
		return row
	end

	-- ---------- toggle ----------
	function sec.AddToggle(titleStr, desc, default, callback)
		local state = default == true
		local row = addRow(titleStr)
		local btn = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, row)
		local lbl = label(btn, tostring(titleStr), 12, state and Theme.White or Theme.TextDim, FONT_BOLD)
		lbl.Size = UDim2.new(1, -44, 1, 0)
		local track = new("Frame", { Size = UDim2.fromOffset(32, 16), Position = UDim2.new(1, -32, 0.5, -8), BackgroundColor3 = state and Theme.Red or Theme.Off, BorderSizePixel = 0 }, btn)
		corner(track, 8)
		local trackStroke = new("UIStroke", { Color = state and Theme.Purple or Theme.Border, Thickness = 1 }, track)
		local knob = new("Frame", { Size = UDim2.fromOffset(12, 12), Position = state and UDim2.fromOffset(18, 2) or UDim2.fromOffset(2, 2), BackgroundColor3 = Theme.White, BorderSizePixel = 0 }, track)
		corner(knob, 6)
		local function apply(animate)
			local d = animate and 0.16 or 0
			tw(track, d, { BackgroundColor3 = state and Theme.Red or Theme.Off })
			tw(trackStroke, d, { Color = state and Theme.Purple or Theme.Border })
			tw(knob, d, { Position = state and UDim2.fromOffset(18, 2) or UDim2.fromOffset(2, 2) }, Enum.EasingStyle.Back)
			tw(lbl, d, { TextColor3 = state and Theme.White or Theme.TextDim })
		end
		local function set(v)
			v = v == true
			if v == state then return end
			state = v
			apply(true)
			if callback then callback(state) end
		end
		btn.MouseButton1Click:Connect(function() set(not state) end)
		return { Set = set, Get = function() return state end }
	end

	-- ---------- button ----------
	function sec.AddButton(titleStr, btnLabel, callback)
		local row = addRow(titleStr)
		local lbl = label(row, tostring(titleStr), 12, Theme.White, FONT_BOLD)
		lbl.Size = UDim2.new(1, -76, 1, 0)
		local b = new("TextButton", {
			Size = UDim2.fromOffset(70, 20),
			Position = UDim2.new(1, -70, 0.5, -10),
			BackgroundColor3 = Theme.Red,
			BorderSizePixel = 0,
			Text = tostring(btnLabel or "Click"),
			TextSize = 11,
			TextColor3 = Theme.White,
			Font = FONT_BOLD,
			TextTruncate = Enum.TextTruncate.AtEnd,
			AutoButtonColor = false,
		}, row)
		corner(b, 6)
		hover(b, function() return Theme.Red end, Theme.RedHover)
		pressFx(b)
		b.MouseButton1Click:Connect(function()
			if callback then task.spawn(pcall, callback) end
		end)
		return { SetText = function(x) b.Text = tostring(x) end }
	end

	-- ---------- slider ----------
	function sec.AddSlider(titleStr, minV, maxV, defV, callback, decimals)
		minV, maxV = tonumber(minV) or 0, tonumber(maxV) or 100
		decimals = tonumber(decimals) or 0
		local mult = 10 ^ decimals
		local value = math.clamp(tonumber(defV) or minV, minV, maxV)
		local row = addRow(titleStr, 36)
		local lbl = label(row, tostring(titleStr), 12, Theme.White, FONT_BOLD)
		lbl.Size = UDim2.new(1, -50, 0, 18)
		local valLbl = label(row, "", 11, Theme.RedHover, FONT_BOLD)
		valLbl.Position = UDim2.new(1, -48, 0, 0)
		valLbl.Size = UDim2.fromOffset(48, 18)
		valLbl.TextXAlignment = Enum.TextXAlignment.Right
		local track = new("TextButton", { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Theme.Off, BorderSizePixel = 0, AutoButtonColor = false, Text = "" }, row)
		corner(track, 3)
		local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, track)
		corner(fill, 3)
		accentGradient(fill, 0)
		local function show()
			local rel = (maxV > minV) and (value - minV) / (maxV - minV) or 0
			fill.Size = UDim2.fromScale(math.clamp(rel, 0, 1), 1)
			valLbl.Text = tostring(value)
		end
		local function set(v)
			v = math.clamp(math.floor(v * mult + 0.5) / mult, minV, maxV)
			if v == value then return end
			value = v
			show()
			if callback then callback(value) end
		end
		show()
		local dragging = false
		local function fromX(x)
			local w = track.AbsoluteSize.X
			if w <= 0 then return end
			set(minV + math.clamp((x - track.AbsolutePosition.X) / w, 0, 1) * (maxV - minV))
		end
		track.InputBegan:Connect(function(i)
			if isPointer(i) then
				dragging = true
				tab.page.ScrollingEnabled = false
				fromX(i.Position.X)
			end
		end)
		UserInputService.InputChanged:Connect(function(i)
			if dragging and isMove(i) then fromX(i.Position.X) end
		end)
		UserInputService.InputEnded:Connect(function(i)
			if dragging and isPointer(i) then
				dragging = false
				tab.page.ScrollingEnabled = true
			end
		end)
		return { Set = function(v) set(tonumber(v) or value) end, Get = function() return value end }
	end

	-- ---------- dropdown ----------
	function sec.AddDropdown(titleStr, desc, options, defaultVal, callback, multi)
		options = options or {}
		local current = defaultVal
		if current == nil then current = options[1] end
		local selected = {}
		if multi then
			for _, v in ipairs(type(defaultVal) == "table" and defaultVal or {}) do selected[v] = true end
		end
		local row = addRow(titleStr, ROW_H, true)
		list(row, 3)
		local head = new("TextButton", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, ROW_H), BackgroundTransparency = 1, AutoButtonColor = false, Text = "" }, row)
		local lbl = label(head, tostring(titleStr), 12, Theme.White, FONT_BOLD)
		lbl.Size = UDim2.new(0.5, -4, 1, 0)
		local pillF = new("Frame", { Position = UDim2.new(0.5, 0, 0.5, -10), Size = UDim2.new(0.5, 0, 0, 20), BackgroundColor3 = Theme.BgHover, BorderSizePixel = 0 }, head)
		corner(pillF, 6)
		new("UIStroke", { Color = Theme.Purple, Transparency = 0.45, Thickness = 1 }, pillF)
		local valLbl = label(pillF, "", 11, Theme.White, FONT_BOLD)
		valLbl.Position = UDim2.fromOffset(6, 0)
		valLbl.Size = UDim2.new(1, -20, 1, 0)
		local caret = label(pillF, "v", 10, Theme.RedHover, FONT_BOLD)
		caret.Position = UDim2.new(1, -14, 0, 0)
		caret.Size = UDim2.fromOffset(12, 20)
		caret.TextXAlignment = Enum.TextXAlignment.Center
		local optFrame = new("ScrollingFrame", {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 2,
			ScrollBarImageColor3 = Theme.Purple,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			Visible = false,
			ClipsDescendants = true,
		}, row)
		list(optFrame, 2)
		local buttons = {}
		local function getVal()
			if not multi then return current end
			local r = {}
			for _, o in ipairs(options) do if selected[o] then r[#r + 1] = o end end
			return r
		end
		local function display()
			if not multi then return tostring(current == nil and "None" or current) end
			local r = getVal()
			return #r == 0 and "None" or table.concat(r, ", ")
		end
		local function isSel(name)
			return multi and selected[name] == true or (not multi and current == name)
		end
		local function refreshVisual()
			valLbl.Text = display()
			for name, b in pairs(buttons) do
				local sel = isSel(name)
				tw(b, 0.12, { BackgroundColor3 = sel and Theme.BgSel or Theme.BgHover, TextColor3 = sel and Theme.White or Theme.TextDim })
				b.Text = (sel and "> " or "   ") .. tostring(name)
			end
		end
		local open = false
		local function setOpenList(v)
			open = v
			caret.Text = v and "^" or "v"
			local target = v and math.min(#options * 24 + 2, 130) or 0
			if v then
				optFrame.Visible = true
				optFrame.Size = UDim2.new(1, 0, 0, 0)
				tw(optFrame, 0.16, { Size = UDim2.new(1, 0, 0, target) })
			else
				local t = tw(optFrame, 0.12, { Size = UDim2.new(1, 0, 0, 0) })
				t.Completed:Connect(function() if not open then optFrame.Visible = false end end)
			end
		end
		local function setVal(v)
			if multi then
				selected[v] = (not selected[v]) or nil
			else
				current = v
			end
			refreshVisual()
			if callback then callback(getVal()) end
		end
		local function build()
			for _, b in pairs(buttons) do b:Destroy() end
			buttons = {}
			for idx, opt in ipairs(options) do
				local b = new("TextButton", {
					LayoutOrder = idx,
					Size = UDim2.new(1, -4, 0, 22),
					BackgroundColor3 = Theme.BgHover,
					BorderSizePixel = 0,
					AutoButtonColor = false,
					Text = tostring(opt),
					TextSize = 11,
					Font = FONT_BOLD,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					TextColor3 = Theme.TextDim,
				}, optFrame)
				corner(b, 6)
				buttons[opt] = b
				hover(b, function() return isSel(opt) and Theme.BgSel or Theme.BgHover end, Color3.fromRGB(120, 18, 28))
				b.MouseButton1Click:Connect(function()
					setVal(opt)
					if not multi then setOpenList(false) end
				end)
			end
			refreshVisual()
			if open then optFrame.Size = UDim2.new(1, 0, 0, math.min(#options * 24 + 2, 130)) end
		end
		head.MouseButton1Click:Connect(function() setOpenList(not open) end)
		build()
		local function refresh(newOptions, newDefault)
			options = newOptions or {}
			if multi then
				for k in pairs(selected) do
					if not table.find(options, k) then selected[k] = nil end
				end
			elseif not table.find(options, current) then
				current = newDefault or options[1]
			end
			build()
		end
		return { Set = setVal, Get = getVal, Refresh = refresh }
	end

	-- ---------- input ----------
	function sec.AddInput(titleStr, desc, default, placeholder, callback)
		local row = addRow(titleStr)
		local lbl = label(row, tostring(titleStr), 12, Theme.White, FONT_BOLD)
		lbl.Size = UDim2.new(0.45, -4, 1, 0)
		local box = new("TextBox", {
			Position = UDim2.new(0.45, 0, 0.5, -10),
			Size = UDim2.new(0.55, 0, 0, 20),
			BackgroundColor3 = Theme.BgHover,
			BorderSizePixel = 0,
			Text = tostring(default or ""),
			PlaceholderText = tostring(placeholder or ""),
			PlaceholderColor3 = Theme.TextDim,
			TextColor3 = Theme.White,
			TextSize = 11,
			Font = FONT_BOLD,
			ClearTextOnFocus = false,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
		corner(box, 6)
		new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, box)
		local bs = new("UIStroke", { Color = Theme.Purple, Transparency = 0.6, Thickness = 1 }, box)
		box.Focused:Connect(function() tw(bs, 0.15, { Transparency = 0 }) end)
		box.FocusLost:Connect(function()
			tw(bs, 0.2, { Transparency = 0.6 })
			if callback then callback(box.Text) end
		end)
		return {
			Set = function(v)
				box.Text = tostring(v or "")
				if callback then callback(box.Text) end
			end,
			Get = function() return box.Text end,
		}
	end

	-- ---------- label / status ----------
	local function textRow(titleStr, value, isStatus)
		local row = addRow(titleStr, 0, true)
		local xOff = 0
		if isStatus then
			-- status: small card with a red dot, like the old UI ("State: Idle")
			row.BackgroundTransparency = 0.35
			row.BackgroundColor3 = Color3.fromRGB(40, 12, 18)
			corner(row, 7)
			new("UIStroke", { Color = Theme.Red, Transparency = 0.7, Thickness = 1 }, row)
			local dot = new("Frame", { Size = UDim2.fromOffset(6, 6), Position = UDim2.fromOffset(8, 11), BackgroundColor3 = Theme.Red, BorderSizePixel = 0 }, row)
			corner(dot, 3)
			xOff = 20
		end
		local txt = new("TextLabel", {
			Position = UDim2.fromOffset(xOff, 0),
			Size = UDim2.new(1, -(xOff + 6), 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			RichText = true,
			TextSize = isStatus and 12 or 11,
			Font = FONT_BOLD,
			TextColor3 = isStatus and Theme.White or Theme.TextDim,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextWrapped = true,
		}, row)
		new("UIPadding", { PaddingTop = UDim.new(0, isStatus and 6 or 3), PaddingBottom = UDim.new(0, isStatus and 6 or 3) }, txt)
		local name = (tostring(titleStr or ""):gsub("%s*:%s*$", ""))
		local mirrored = isStatus and (not tab.statusTxt) and name:lower():find("status", 1, true) ~= nil
		if mirrored then tab.statusTxt = true end
		local function set(v)
			v = tostring(v == nil and "" or v)
			if isStatus then
				txt.Text = '<font color="rgb(200,200,212)">' .. name .. ":</font> " .. v
				if mirrored then hStatus.Text = (v:gsub("<[^>]+>", "")) end
			else
				txt.Text = (name ~= "" and (name .. " ") or "") .. v
			end
		end
		set(value)
		return { Set = set }
	end
	function sec.AddLabel(titleStr, subtitle) return textRow(titleStr, subtitle, false) end
	function sec.AddStatus(labelText, value) return textRow(labelText, value, true) end

	-- ---------- discord card: logo + title + description + link + Join ----------
	function sec.AddDiscord(titleStr, desc, link)
		link = tostring(link or "")
		if link ~= "" and not link:find("^https?://") then
			link = "https://" .. (link:find("discord") and link or ("discord.gg/" .. link))
		end
		local row = addRow(titleStr, 0, true)
		local card = new("Frame", {
			Size = UDim2.new(0.62, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Theme.BgMain,
			BorderSizePixel = 0,
		}, row)
		corner(card, 10)
		new("UIStroke", { Color = Theme.Purple, Transparency = 0.3, Thickness = 1.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
		bgGradient(card)
		new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9) }, card)
		list(card, 7)

		-- link (tap to copy)
		local linkBtn = new("TextButton", {
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Text = link,
			TextSize = 10,
			Font = FONT_BOLD,
			TextColor3 = Color3.fromRGB(96, 150, 255),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			AutoButtonColor = false,
		}, card)

		-- logo + title + description
		local top = new("Frame", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1 }, card)
		local icon = new("Frame", { Size = UDim2.fromOffset(34, 34), BackgroundColor3 = Theme.BgRow, BorderSizePixel = 0 }, top)
		corner(icon, 8)
		new("UIStroke", { Color = Theme.Purple, Thickness = 1.4 }, icon)
		local iconImg = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = "", ScaleType = Enum.ScaleType.Crop }, icon)
		corner(iconImg, 8)
		bindLogo(iconImg)
		local t1 = label(top, tostring(titleStr or "Discord"), 12, Theme.White, FONT_BLACK)
		t1.Position = UDim2.fromOffset(42, 2)
		t1.Size = UDim2.new(1, -42, 0, 15)
		local t2 = label(top, tostring(desc or ""), 10, Theme.TextDim, FONT_BOLD)
		t2.Position = UDim2.fromOffset(42, 19)
		t2.Size = UDim2.new(1, -42, 0, 14)
		t2.TextTruncate = Enum.TextTruncate.AtEnd

		-- Join button: copies the link and asks the Discord app to open the invite (same as the old UI)
		local join = new("TextButton", {
			LayoutOrder = 3,
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundColor3 = Theme.Purple,
			BorderSizePixel = 0,
			Text = "Join",
			TextSize = 12,
			TextColor3 = Theme.White,
			Font = FONT_BLACK,
			AutoButtonColor = false,
		}, card)
		corner(join, 6)
		hover(join, function() return Theme.Purple end, Theme.PurpleHover)
		pressFx(join)
		local function joinDiscord()
			local copied = typeof(setclipboard) == "function" and pcall(setclipboard, link)
			local code = string.match(link, "discord%.gg/([%w%-_]+)") or string.match(link, "discord%.com/invite/([%w%-_]+)")
			local req = typeof(request) == "function" and request or (typeof(syn) == "table" and syn.request)
			if code and req then
				pcall(req, {
					Url = "http://127.0.0.1:6463/rpc?v=1",
					Method = "POST",
					Headers = { ["Content-Type"] = "application/json", Origin = "https://discord.com" },
					Body = HttpService:JSONEncode({ cmd = "INVITE_BROWSER", args = { code = code }, nonce = HttpService:GenerateGUID(false) }),
				})
			end
			join.Text = copied and "Copied!" or "Sent!"
			linkBtn.TextColor3 = Theme.PurpleSoft
			task.delay(1.5, function()
				if join.Parent then join.Text = "Join" end
				if linkBtn.Parent then linkBtn.TextColor3 = Color3.fromRGB(96, 150, 255) end
			end)
		end
		join.MouseButton1Click:Connect(joinDiscord)
		linkBtn.MouseButton1Click:Connect(joinDiscord)
	end

	return sec
end

local function createTab(tabName)
	local btn = new("TextButton", {
		LayoutOrder = #tabs + 1,
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = Theme.BgRow,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = up(tabName),
		TextSize = 11,
		Font = FONT_BLACK,
		TextColor3 = Theme.TextDim,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, tabList)
	corner(btn, 8)
	new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 6) }, btn)
	local btnAcc = new("Frame", { Size = UDim2.new(0, 3, 1, -12), Position = UDim2.fromOffset(-8, 6), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Visible = false }, btn)
	corner(btnAcc, 2)
	accentGradient(btnAcc, 90)

	local page = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = Theme.Red,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
	}, pagesHolder)
	local cols = new("Frame", { Position = UDim2.fromOffset(3, 4), Size = UDim2.new(1, -12, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, page)
	new("UIPadding", { PaddingBottom = UDim.new(0, 8) }, page)
	local colsLay = list(cols, 8)
	colsLay.FillDirection = Enum.FillDirection.Horizontal
	local function column(order)
		local c = new("Frame", { LayoutOrder = order, Size = UDim2.new(0.5, -4, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, cols)
		list(c, 8)
		return c
	end
	local tab = { name = tostring(tabName), btn = btn, btnAcc = btnAcc, page = page, secs = {}, left = column(1), right = column(2), rightCount = 0, active = false }
	tabs[#tabs + 1] = tab
	hover(btn, function() return tab.active and Theme.BgSel or Theme.BgRow end, Theme.BgHover)
	btn.MouseButton1Click:Connect(function()
		searchBox.Text = ""
		selectTab(tab, true)
	end)
	if #tabs == 1 then selectTab(tab, false) end

	return {
		Select = function() searchBox.Text = "" selectTab(tab, true) end,
		CreateSection = function(titleText, sideName)
			return createSection(tab, titleText, sideName)
		end,
	}
end

local function fitScale()
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	return math.max(0.5, math.min((vp.X - 16) / W, (vp.Y - 16) / H, 1.6))
end
local function setUIScale(mult)
	-- Small 1 / Normal 1.2 / Big 1.4 (limited so the window always fits the screen)
	local base = math.min(fitScale(), 1)
	baseScale = math.clamp(math.min(base * (tonumber(mult) or 1), fitScale()), 0.5, 1.6)
	uiScale.Scale = baseScale
end
setUIScale(1)

-- opening animation on load
do
	uiScale.Scale = baseScale * 0.92
	tw(uiScale, 0.25, { Scale = baseScale }, Enum.EasingStyle.Back)
end

return {
	CreateTab = createTab,
	SetUIScale = setUIScale,
	Destroy = function()
		gui:Destroy()
	end,
}

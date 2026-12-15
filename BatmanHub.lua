-- BATMAN HUB — Dark Noir (Preto, Branco e Detalhes em Vermelho)
-- Biblioteca de UI: retorna { CreateTab, Destroy }

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

if playerGui:FindFirstChild("BatmanHubGUI") then
	playerGui.BatmanHubGUI:Destroy()
end

local LOGO_RAW_URL = "https://raw.githubusercontent.com/NightBlack4825/image/main/Batman%20Logo.jpg"

local Theme = {
	BgPitch     = Color3.fromRGB(5, 5, 6),
	BgMain      = Color3.fromRGB(10, 10, 12),
	BgSidebar   = Color3.fromRGB(13, 13, 16),
	BgTopBar    = Color3.fromRGB(12, 12, 15),
	BgCard      = Color3.fromRGB(18, 18, 22),
	BgCardHover = Color3.fromRGB(26, 26, 32),
	BgCardSel   = Color3.fromRGB(32, 14, 17),
	Border      = Color3.fromRGB(48, 48, 56),
	BorderLight = Color3.fromRGB(102, 102, 118),
	White       = Color3.fromRGB(252, 252, 255),
	TextDim     = Color3.fromRGB(165, 165, 178),
	RedAccent   = Color3.fromRGB(144, 0, 0),
	RedBright   = Color3.fromRGB(215, 24, 34),
	Link        = Color3.fromRGB(96, 150, 255),
}

local function tw(obj, t, props, style, dir)
	local tween = TweenService:Create(
		obj,
		TweenInfo.new(t or 0.18, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		props
	)
	tween:Play()
	return tween
end

local function corner(parent, px)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px or 6)
	c.Parent = parent
	return c
end

local function stroke(parent, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color = color or Theme.Border
	s.Thickness = thickness or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local TAP_MOVE = 10 -- pixels: mexeu mais que isso = foi arrasto, nao clique
local function isPointer(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

-- clique de verdade: comecou no botao + soltou quase sem mexer = clique.
-- (no celular a posicao do toque ao soltar vem com offset do GuiInset/UIScale, entao NAO checamos "soltou dentro";
--  so o quanto o dedo andou. Rolar a lista / arrastar a janela anda mais que TAP_MOVE e nao clica.)
local function tap(obj, fn)
	local UIS = game:GetService("UserInputService")
	local endConn, token = nil, 0
	obj.InputBegan:Connect(function(input)
		if not isPointer(input) then return end
		if endConn then endConn:Disconnect(); endConn = nil end
		token = token + 1
		local my = token
		local startPos = input.Position
		local isTouch = input.UserInputType == Enum.UserInputType.Touch
		local maxMove = 0
		local moveConn
		moveConn = UIS.InputChanged:Connect(function(i)
			if my ~= token then moveConn:Disconnect(); return end
			if (isTouch and i == input) or (not isTouch and i.UserInputType == Enum.UserInputType.MouseMovement) then
				local d = (i.Position - startPos).Magnitude
				if d > maxMove then maxMove = d end
			end
		end)
		endConn = UIS.InputEnded:Connect(function(i)
			local same = isTouch and (i == input) or (not isTouch and i.UserInputType == Enum.UserInputType.MouseButton1)
			if not same then return end
			if endConn then endConn:Disconnect(); endConn = nil end
			moveConn:Disconnect()
			if my ~= token then return end
			local d = (i.Position - startPos).Magnitude
			if d > maxMove then maxMove = d end
			if maxMove > TAP_MOVE or not obj.Parent then return end
			if fn then fn() end
		end)
		-- seguranca: se o "soltar" nunca chegar, nao deixa o handler preso
		task.delay(8, function()
			if my == token and endConn then endConn:Disconnect(); endConn = nil; moveConn:Disconnect() end
		end)
	end)
end

local function pressFx(btn)
	local sc = Instance.new("UIScale")
	sc.Parent = btn
	-- se o dedo arrastou e o evento de soltar nao chegou, o botao nao fica preso encolhido
	btn.InputBegan:Connect(function(input)
		if not isPointer(input) then return end
		local conn
		conn = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				conn:Disconnect()
				tw(sc, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		end)
	end)
	btn.MouseButton1Down:Connect(function()
		tw(sc, 0.08, { Scale = 0.94 })
	end)
	btn.MouseButton1Up:Connect(function()
		tw(sc, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
	btn.MouseLeave:Connect(function()
		tw(sc, 0.12, { Scale = 1 })
	end)
end

local function joinDiscord(link, btn, label)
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
	btn.Text = copied and "Copiado!" or "Enviado!"
	task.delay(1.5, function()
		if btn.Parent then btn.Text = label end
	end)
end

local function loadRemoteAsset(url, fileName, callback)
	task.spawn(function()
		local ok, data = pcall(function()
			if typeof(request) == "function" then
				local res = request({ Url = url, Method = "GET" })
				if res and res.Success and res.Body then
					return res.Body
				end
			elseif typeof(syn) == "table" and type(syn.request) == "function" then
				local res = syn.request({ Url = url, Method = "GET" })
				if res and res.Success and res.Body then
					return res.Body
				end
			end
			return game:HttpGet(url)
		end)

		if ok and data and #data > 0 and typeof(writefile) == "function" and typeof(getcustomasset) == "function" then
			if pcall(writefile, fileName, data) then
				local assetOk, assetId = pcall(getcustomasset, fileName)
				if assetOk and assetId and callback then
					callback(assetId)
				end
			end
		end
	end)
end

-- ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BatmanHubGUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

-- Desliga a tradução automática do Roblox em todos os textos da UI
screenGui.AutoLocalize = false
screenGui.DescendantAdded:Connect(function(d)
	if d:IsA("GuiObject") then
		d.AutoLocalize = false
	end
end)

-- Botão quadrado minimizado
local batMiniBtn = Instance.new("ImageButton")
batMiniBtn.Name = "BatmanMiniSquare"
batMiniBtn.Size = UDim2.fromOffset(54, 54)
batMiniBtn.Position = UDim2.new(0, 14, 0.5, -27)
batMiniBtn.BackgroundColor3 = Theme.BgPitch
batMiniBtn.Image = ""
batMiniBtn.ScaleType = Enum.ScaleType.Crop
batMiniBtn.Visible = false
batMiniBtn.AutoButtonColor = false
batMiniBtn.ZIndex = 30
batMiniBtn.Parent = screenGui
corner(batMiniBtn, 12)
stroke(batMiniBtn, Theme.White, 1.5)

local miniScale = Instance.new("UIScale")
miniScale.Scale = 1
miniScale.Parent = batMiniBtn

local miniEyeL = Instance.new("Frame")
miniEyeL.Size = UDim2.fromOffset(11, 3)
miniEyeL.Position = UDim2.fromOffset(13, 25)
miniEyeL.Rotation = 16
miniEyeL.BackgroundColor3 = Theme.White
miniEyeL.BorderSizePixel = 0
miniEyeL.ZIndex = 31
miniEyeL.Parent = batMiniBtn
corner(miniEyeL, 2)

local miniEyeR = Instance.new("Frame")
miniEyeR.Size = UDim2.fromOffset(11, 3)
miniEyeR.Position = UDim2.fromOffset(30, 25)
miniEyeR.Rotation = -16
miniEyeR.BackgroundColor3 = Theme.White
miniEyeR.BorderSizePixel = 0
miniEyeR.ZIndex = 31
miniEyeR.Parent = batMiniBtn
corner(miniEyeR, 2)

-- Janela principal
local BASE_W, BASE_H = 616, 370
local main = Instance.new("Frame")
main.Name = "MainWindow"
main.Size = UDim2.fromOffset(BASE_W, BASE_H)
main.AnchorPoint = Vector2.new(0.5, 0.5)
main.Position = UDim2.new(0.5, 0, 0.5, 0)
main.BackgroundColor3 = Theme.BgPitch
main.BorderSizePixel = 0
main.ClipsDescendants = true
main.Parent = screenGui
corner(main, 16)
stroke(main, Theme.Border, 1.4)

local uiScale = Instance.new("UIScale")
local currentResponsiveScale = 1
uiScale.Scale = 1
uiScale.Parent = main

local function calcResponsiveScale()
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	-- no celular deixa folga para a barra superior do Roblox, notch e botoes de tela
	local padX = isMobile and 64 or 28
	local padY = isMobile and 72 or 28
	local sx = (vp.X - padX) / BASE_W
	local sy = (vp.Y - padY) / BASE_H
	local cap = isMobile and 0.82 or 1.04
	return math.clamp(math.min(sx, sy, cap), 0.5, cap)
end

local userScale = nil -- escala definida ao arrastar a alca de redimensionar (texto, botoes e linhas crescem juntos)

local uiMult = 1 -- "UI Scale" (Small / Normal / Big)

local function applyResponsiveScale()
	currentResponsiveScale = userScale or calcResponsiveScale()
	if main.Visible then
		uiScale.Scale = currentResponsiveScale
	end
end
applyResponsiveScale()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyResponsiveScale)
end

-- Plano de fundo
local bgLayer = Instance.new("Frame")
bgLayer.Name = "DarkWallpaperLayer"
bgLayer.Size = UDim2.new(1, 0, 1, 0)
bgLayer.BackgroundColor3 = Theme.BgPitch
bgLayer.BorderSizePixel = 0
bgLayer.ZIndex = 1
bgLayer.Parent = main
corner(bgLayer, 16)

local darkPhotoBg = Instance.new("ImageLabel")
darkPhotoBg.Name = "DarkPhotoBg"
darkPhotoBg.Size = UDim2.new(1, 0, 1, 0)
darkPhotoBg.BackgroundColor3 = Theme.BgPitch
darkPhotoBg.Image = ""
darkPhotoBg.ImageTransparency = 0.56
darkPhotoBg.ImageColor3 = Color3.fromRGB(225, 225, 235)
darkPhotoBg.ScaleType = Enum.ScaleType.Crop
darkPhotoBg.ZIndex = 1
darkPhotoBg.Parent = bgLayer
corner(darkPhotoBg, 16)

local darkOverlay = Instance.new("Frame")
darkOverlay.Name = "DarkOverlay"
darkOverlay.Size = UDim2.new(1, 0, 1, 0)
darkOverlay.BackgroundColor3 = Theme.White
darkOverlay.BackgroundTransparency = 0.58
darkOverlay.BorderSizePixel = 0
darkOverlay.ZIndex = 2
darkOverlay.Parent = bgLayer
corner(darkOverlay, 16)

local darkGrad = Instance.new("UIGradient")
darkGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(5, 5, 7)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(14, 14, 18)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(26, 7, 10)),
})
darkGrad.Rotation = 135
darkGrad.Parent = darkOverlay

for _, yFrac in ipairs({ 0.3, 0.65 }) do
	local hLine = Instance.new("Frame")
	hLine.Size = UDim2.new(1, -24, 0, 1)
	hLine.Position = UDim2.new(0, 12, yFrac, 0)
	hLine.BackgroundColor3 = Theme.White
	hLine.BackgroundTransparency = 0.92
	hLine.BorderSizePixel = 0
	hLine.ZIndex = 2
	hLine.Parent = bgLayer
end

-- Linha superior
local topAccent = Instance.new("Frame")
topAccent.Size = UDim2.new(1, -32, 0, 2)
topAccent.Position = UDim2.fromOffset(16, 0)
topAccent.BorderSizePixel = 0
topAccent.ZIndex = 12
topAccent.Parent = main

local topGrad = Instance.new("UIGradient")
topGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.BorderLight),
	ColorSequenceKeypoint.new(0.5, Theme.RedBright),
	ColorSequenceKeypoint.new(1, Theme.White),
})
topGrad.Parent = topAccent

-- TopBar
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, 0, 0, 40)
topBar.Position = UDim2.fromOffset(0, 2)
topBar.BackgroundColor3 = Theme.BgTopBar
topBar.BackgroundTransparency = 1
topBar.BorderSizePixel = 0
topBar.ZIndex = 10
topBar.Parent = main

local topBorder = Instance.new("Frame")
topBorder.Size = UDim2.new(1, 0, 0, 1)
topBorder.Position = UDim2.new(0, 0, 1, -1)
topBorder.BackgroundColor3 = Theme.Border
topBorder.BorderSizePixel = 0
topBorder.Parent = topBar

local logoBox = Instance.new("Frame")
logoBox.Size = UDim2.fromOffset(26, 26)
logoBox.Position = UDim2.fromOffset(10, 7)
logoBox.BackgroundColor3 = Theme.BgPitch
logoBox.BorderSizePixel = 0
logoBox.Parent = topBar
corner(logoBox, 8)
stroke(logoBox, Theme.BorderLight, 1.2)

local logoImg = Instance.new("ImageLabel")
logoImg.Size = UDim2.new(1, 0, 1, 0)
logoImg.BackgroundTransparency = 1
logoImg.ScaleType = Enum.ScaleType.Crop
logoImg.ZIndex = 2
logoImg.Parent = logoBox
corner(logoImg, 8)

local eyeL = Instance.new("Frame")
eyeL.Size = UDim2.fromOffset(6, 2)
eyeL.Position = UDim2.fromOffset(6, 12)
eyeL.Rotation = 16
eyeL.BackgroundColor3 = Theme.White
eyeL.BorderSizePixel = 0
eyeL.Parent = logoBox

local eyeR = Instance.new("Frame")
eyeR.Size = UDim2.fromOffset(6, 2)
eyeR.Position = UDim2.fromOffset(14, 12)
eyeR.Rotation = -16
eyeR.BackgroundColor3 = Theme.White
eyeR.BorderSizePixel = 0
eyeR.Parent = logoBox

loadRemoteAsset(LOGO_RAW_URL, "BatmanHub_Logo.jpg", function(assetId)
	if logoImg and logoImg.Parent then logoImg.Image = assetId end
	if darkPhotoBg and darkPhotoBg.Parent then darkPhotoBg.Image = assetId end
	if batMiniBtn and batMiniBtn.Parent then batMiniBtn.Image = assetId end
end)

local hubTitle = Instance.new("TextLabel")
hubTitle.Size = UDim2.fromOffset(122, 26)
hubTitle.Position = UDim2.fromOffset(42, 7)
hubTitle.BackgroundTransparency = 1
hubTitle.Text = "BATMAN HUB"
hubTitle.TextColor3 = Theme.White
hubTitle.TextSize = 14
hubTitle.Font = Enum.Font.GothamBlack
hubTitle.TextXAlignment = Enum.TextXAlignment.Left
hubTitle.Parent = topBar

local statsPill = Instance.new("Frame")
statsPill.Name = "StatsPill"
statsPill.Size = UDim2.fromOffset(142, 22)
statsPill.Position = UDim2.fromOffset(166, 9)
statsPill.BackgroundColor3 = Theme.BgCard
statsPill.BackgroundTransparency = 0.25
statsPill.BorderSizePixel = 0
statsPill.Parent = topBar
corner(statsPill, 8)
stroke(statsPill, Theme.Border, 1)

local statsLabel = Instance.new("TextLabel")
statsLabel.Size = UDim2.new(1, -10, 1, 0)
statsLabel.Position = UDim2.fromOffset(5, 0)
statsLabel.BackgroundTransparency = 1
statsLabel.Text = "FPS: 60  |  PING: --ms"
statsLabel.TextColor3 = Theme.White
statsLabel.TextSize = 10
statsLabel.Font = Enum.Font.GothamBold
statsLabel.TextXAlignment = Enum.TextXAlignment.Center
statsLabel.Parent = statsPill

local function getPingMs()
	local ok, val = pcall(function()
		local perf = Stats:FindFirstChild("PerformanceStats")
		local pingItem = perf and perf:FindFirstChild("Ping")
		if pingItem and typeof(pingItem.GetValue) == "function" then
			return pingItem:GetValue()
		end
		return nil
	end)
	if ok and type(val) == "number" and val > 0 then
		return math.floor(val + 0.5)
	end
	local ok2, netPing = pcall(function()
		return player:GetNetworkPing() * 1000
	end)
	if ok2 and type(netPing) == "number" and netPing > 0 then
		return math.floor(netPing + 0.5)
	end
	return nil
end

do
	local frames, acc = 0, 0
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		if not screenGui.Parent then
			conn:Disconnect()
			return
		end
		frames += 1
		acc += dt
		if acc >= 0.6 then
			local fps = math.floor(frames / acc + 0.5)
			local ping = getPingMs()
			statsLabel.Text = string.format("FPS: %d  |  PING: %s", fps, ping and (ping .. "ms") or "--ms")
			frames, acc = 0, 0
		end
	end)
end

-- Botão X (minimiza para o botão quadrado do Batman)
local closeBtn = Instance.new("TextButton")
closeBtn.Name = "CloseMinimizeBtn"
closeBtn.Size = UDim2.fromOffset(26, 24)
closeBtn.Position = UDim2.new(1, -30, 0.5, -12)
closeBtn.BackgroundColor3 = Theme.RedAccent
closeBtn.Text = "X"
closeBtn.TextColor3 = Theme.White
closeBtn.TextSize = 11
closeBtn.Font = Enum.Font.GothamBlack
closeBtn.AutoButtonColor = false
closeBtn.Parent = topBar
corner(closeBtn, 8)
stroke(closeBtn, Theme.RedBright, 1)
pressFx(closeBtn)

closeBtn.MouseEnter:Connect(function()
	tw(closeBtn, 0.12, { BackgroundColor3 = Theme.RedBright })
end)
closeBtn.MouseLeave:Connect(function()
	tw(closeBtn, 0.12, { BackgroundColor3 = Theme.RedAccent })
end)

-- Arrastar janela
do
	local dragging, dragInput, dragStart, startPos
	topBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = main.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)
	topBar.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input == dragInput and dragging then
			local delta = input.Position - dragStart
			main.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)
end

-- Redimensionar a janela (alça no canto inferior direito)
local MIN_SCALE, MAX_SCALE = 0.5, 3 -- limites do tamanho das letras/elementos ao redimensionar

local grip = Instance.new("TextButton")
grip.Name = "ResizeGrip"
grip.Size = UDim2.fromOffset(30, 30)
grip.Position = UDim2.new(1, -30, 1, -30)
grip.BackgroundTransparency = 1
grip.Text = ""
grip.ZIndex = 20
grip.Parent = main

for _, p in ipairs({ { 19, 19 }, { 12, 19 }, { 19, 12 } }) do
	local d = Instance.new("Frame")
	d.Size = UDim2.fromOffset(4, 4)
	d.Position = UDim2.fromOffset(p[1], p[2])
	d.BackgroundColor3 = Theme.BorderLight
	d.BorderSizePixel = 0
	d.ZIndex = 21
	d.Parent = grip
	corner(d, 2)
end

do
	local resizing, dragInput, startPos, startVW, startVH, startTL = false, nil, nil, 0, 0, Vector2.zero

	grip.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			resizing = true
			dragInput = input
			startPos = input.Position
			-- tamanho VISUAL da janela na tela (ja inclui a escala atual)
			startVW, startVH = main.AbsoluteSize.X, main.AbsoluteSize.Y
			startTL = main.AbsolutePosition -- canto superior esquerdo visual (fica parado enquanto redimensiona)
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					resizing = false
				end
			end)
		end
	end)
	grip.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input ~= dragInput or not resizing then return end
		local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local d = input.Position - startPos

		-- tamanho visual desejado, dentro da tela
		local vw = math.clamp(startVW + d.X, BASE_W * MIN_SCALE, math.max(BASE_W * MIN_SCALE, vp.X - 12))
		local vh = math.clamp(startVH + d.Y, BASE_H * MIN_SCALE, math.max(BASE_H * MIN_SCALE, vp.Y - 12))

		-- a escala acompanha o tamanho: letras, botoes, linhas e icones crescem junto com a janela
		local sc = math.clamp(math.min(vw / BASE_W, vh / BASE_H), MIN_SCALE, MAX_SCALE)
		userScale = sc
		currentResponsiveScale = sc
		uiScale.Scale = sc
		-- o espaco que sobra (janela mais larga/alta que a proporcao base) vira area util extra
		main.Size = UDim2.fromOffset(vw / sc, vh / sc)

		-- ancora no centro: reposiciona para o canto superior esquerdo nao andar, sempre dentro da tela
		local tlx = math.clamp(startTL.X, 6, math.max(6, vp.X - vw - 6))
		local tly = math.clamp(startTL.Y, 6, math.max(6, vp.Y - vh - 6))
		main.Position = UDim2.fromOffset(tlx + vw / 2, tly + vh / 2)
	end)
end

-- Corpo
local body = Instance.new("Frame")
body.Name = "Body"
body.Size = UDim2.new(1, 0, 1, -42)
body.Position = UDim2.fromOffset(0, 42)
body.BackgroundTransparency = 1
body.ZIndex = 4
body.Parent = main

local SIDE_W = 156

-- Sidebar
local sidebar = Instance.new("Frame")
sidebar.Name = "Sidebar"
sidebar.Position = UDim2.fromOffset(6, 4)
sidebar.Size = UDim2.new(0, SIDE_W - 10, 1, -10)
sidebar.BackgroundColor3 = Theme.BgSidebar
sidebar.BackgroundTransparency = 0.35
sidebar.BorderSizePixel = 0
sidebar.Parent = body

corner(sidebar, 14)
stroke(sidebar, Theme.Border, 1)

local searchBoxHolder = Instance.new("Frame")
searchBoxHolder.Name = "SearchBoxHolder"
searchBoxHolder.Size = UDim2.new(1, -16, 0, 28)
searchBoxHolder.Position = UDim2.fromOffset(8, 8)
searchBoxHolder.BackgroundColor3 = Theme.BgCard
searchBoxHolder.BackgroundTransparency = 0.2
searchBoxHolder.BorderSizePixel = 0
searchBoxHolder.Parent = sidebar
corner(searchBoxHolder, 10)
local searchStroke = stroke(searchBoxHolder, Theme.Border, 1)

local searchBox = Instance.new("TextBox")
searchBox.Name = "GlobalSearch"
searchBox.Size = UDim2.new(1, -14, 1, -4)
searchBox.Position = UDim2.fromOffset(7, 2)
searchBox.BackgroundTransparency = 1
searchBox.PlaceholderText = "Pesquisar..."
searchBox.PlaceholderColor3 = Theme.TextDim
searchBox.Text = ""
searchBox.TextColor3 = Theme.White
searchBox.TextSize = 11
searchBox.Font = Enum.Font.GothamSemibold
searchBox.TextXAlignment = Enum.TextXAlignment.Left
searchBox.ClearTextOnFocus = false
searchBox.Parent = searchBoxHolder

searchBox.Focused:Connect(function()
	tw(searchStroke, 0.14, { Color = Theme.White })
end)
searchBox.FocusLost:Connect(function()
	tw(searchStroke, 0.14, { Color = Theme.Border })
end)

local tabSeparator = Instance.new("Frame")
tabSeparator.Name = "TabSeparator"
tabSeparator.Size = UDim2.new(1, -16, 0, 2)
tabSeparator.Position = UDim2.fromOffset(8, 45)
tabSeparator.BackgroundColor3 = Theme.RedBright
tabSeparator.BorderSizePixel = 0
tabSeparator.Parent = sidebar
corner(tabSeparator, 1)

local tabScroll = Instance.new("ScrollingFrame")
tabScroll.Name = "TabList"
tabScroll.Size = UDim2.new(1, 0, 1, -56)
tabScroll.Position = UDim2.fromOffset(0, 54)
tabScroll.BackgroundTransparency = 1
tabScroll.ScrollBarThickness = 5
tabScroll.ScrollBarImageColor3 = Theme.White
tabScroll.CanvasSize = UDim2.fromOffset(0, 0)
tabScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
tabScroll.Parent = sidebar

local tabLayout = Instance.new("UIListLayout")
tabLayout.Padding = UDim.new(0, 8)
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabLayout.Parent = tabScroll

local tabPad = Instance.new("UIPadding")
tabPad.PaddingLeft = UDim.new(0, 8)
tabPad.PaddingRight = UDim.new(0, 10)
tabPad.PaddingTop = UDim.new(0, 2)
tabPad.PaddingBottom = UDim.new(0, 6)
tabPad.Parent = tabScroll

-- Painel direito
local rightPanel = Instance.new("Frame")
rightPanel.Name = "RightPanel"
rightPanel.Size = UDim2.new(1, -SIDE_W, 1, 0)
rightPanel.Position = UDim2.fromOffset(SIDE_W, 0)
rightPanel.BackgroundTransparency = 1
rightPanel.Parent = body

local activeBanner = Instance.new("Frame")
activeBanner.Size = UDim2.new(1, -16, 0, 30)
activeBanner.Position = UDim2.fromOffset(8, 8)
activeBanner.BackgroundColor3 = Theme.BgCard
activeBanner.BackgroundTransparency = 0.25
activeBanner.BorderSizePixel = 0
activeBanner.Parent = rightPanel
corner(activeBanner, 10)
stroke(activeBanner, Theme.Border, 1)

local bannerBar = Instance.new("Frame")
bannerBar.Size = UDim2.fromOffset(4, 16)
bannerBar.Position = UDim2.fromOffset(7, 7)
bannerBar.BackgroundColor3 = Theme.RedBright
bannerBar.BorderSizePixel = 0
bannerBar.Parent = activeBanner
corner(bannerBar, 2)

local activeTabTitle = Instance.new("TextLabel")
activeTabTitle.Size = UDim2.new(0.6, 0, 1, 0)
activeTabTitle.Position = UDim2.fromOffset(17, 0)
activeTabTitle.BackgroundTransparency = 1
activeTabTitle.Text = "FARM"
activeTabTitle.TextColor3 = Theme.White
activeTabTitle.TextSize = 12
activeTabTitle.Font = Enum.Font.GothamBlack
activeTabTitle.TextXAlignment = Enum.TextXAlignment.Left
activeTabTitle.TextTruncate = Enum.TextTruncate.AtEnd
activeTabTitle.Parent = activeBanner

-- Indicador ONLINE pulsante no banner
local liveDot = Instance.new("Frame")
liveDot.Size = UDim2.fromOffset(7, 7)
liveDot.Position = UDim2.new(1, -62, 0.5, -3.5)
liveDot.BackgroundColor3 = Theme.RedBright
liveDot.BorderSizePixel = 0
liveDot.Parent = activeBanner
corner(liveDot, 4)
TweenService:Create(liveDot, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { BackgroundTransparency = 0.75 }):Play()

local liveLbl = Instance.new("TextLabel")
liveLbl.Size = UDim2.fromOffset(46, 30)
liveLbl.Position = UDim2.new(1, -52, 0, 0)
liveLbl.BackgroundTransparency = 1
liveLbl.Text = "ONLINE"
liveLbl.TextColor3 = Theme.TextDim
liveLbl.TextSize = 9
liveLbl.Font = Enum.Font.GothamBold
liveLbl.TextXAlignment = Enum.TextXAlignment.Left
liveLbl.Parent = activeBanner

local pagesContainer = Instance.new("Frame")
pagesContainer.Size = UDim2.new(1, 0, 1, -44)
pagesContainer.Position = UDim2.fromOffset(0, 44)
pagesContainer.BackgroundTransparency = 1
pagesContainer.ClipsDescendants = true
pagesContainer.Parent = rightPanel

local searchResultsPage = Instance.new("ScrollingFrame")
searchResultsPage.Name = "SearchResultsPage"
searchResultsPage.Size = UDim2.new(1, 0, 1, 0)
searchResultsPage.BackgroundTransparency = 1
searchResultsPage.ScrollBarThickness = 6
searchResultsPage.ScrollBarImageColor3 = Theme.RedBright
searchResultsPage.CanvasSize = UDim2.fromOffset(0, 0)
searchResultsPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
searchResultsPage.Visible = false
searchResultsPage.ZIndex = 8
searchResultsPage.Parent = pagesContainer

local srPad = Instance.new("UIPadding")
srPad.PaddingLeft = UDim.new(0, 8)
srPad.PaddingRight = UDim.new(0, 12)
srPad.PaddingTop = UDim.new(0, 2)
srPad.PaddingBottom = UDim.new(0, 10)
srPad.Parent = searchResultsPage

local srList = Instance.new("UIListLayout")
srList.Padding = UDim.new(0, 6)
srList.SortOrder = Enum.SortOrder.LayoutOrder
srList.Parent = searchResultsPage

-- Abas e busca global
local tabs = {}
local activeTab = nil
local allFeatures = {}

local function rebuildSearchResults(query)
	for _, child in ipairs(searchResultsPage:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	local q = string.lower(query)
	if q == "" then
		searchResultsPage.Visible = false
		for _, t in ipairs(tabs) do
			t.Btn.Visible = true
		end
		if activeTab then
			activeTab.Page.Visible = true
			activeTabTitle.Text = string.upper(activeTab.Name)
		end
		return
	end

	searchResultsPage.Visible = true
	for _, t in ipairs(tabs) do
		t.Page.Visible = false
		t.Btn.Visible = false
	end
	activeTabTitle.Text = "BUSCA: " .. string.upper(query)

	local found = 0
	for _, feat in ipairs(allFeatures) do
		local hay = string.lower(feat.Title .. " " .. (feat.Desc or ""))
		if string.find(hay, q, 1, true) then
			found += 1
			local clone = feat.BuildClone(searchResultsPage, feat.TabName)
			clone.LayoutOrder = found
			clone.Parent = searchResultsPage
			for _, t in ipairs(tabs) do
				if t.Name == feat.TabName then
					t.Btn.Visible = true
				end
			end
		end
	end

	if found == 0 then
		local emptyCard = Instance.new("Frame")
		emptyCard.Size = UDim2.new(1, 0, 0, 38)
		emptyCard.BackgroundColor3 = Theme.BgCard
		emptyCard.BackgroundTransparency = 0.22
		emptyCard.BorderSizePixel = 0
		emptyCard.Parent = searchResultsPage
		corner(emptyCard, 10)
		stroke(emptyCard, Theme.Border, 1)

		local emptyLbl = Instance.new("TextLabel")
		emptyLbl.Size = UDim2.new(1, -16, 1, 0)
		emptyLbl.Position = UDim2.fromOffset(8, 0)
		emptyLbl.BackgroundTransparency = 1
		emptyLbl.Text = "Nenhuma função encontrada."
		emptyLbl.TextColor3 = Theme.TextDim
		emptyLbl.TextSize = 11
		emptyLbl.Font = Enum.Font.GothamBold
		emptyLbl.Parent = emptyCard
	end
end

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	rebuildSearchResults(searchBox.Text)
end)

local function createTab(tabName)
	local index = #tabs + 1

	local btn = Instance.new("TextButton")
	btn.Name = "Tab_" .. tabName
	btn.LayoutOrder = index
	btn.Size = UDim2.new(1, 0, 0, 30)
	btn.BackgroundColor3 = Theme.BgCard
	btn.BackgroundTransparency = 0.25
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.Parent = tabScroll
	corner(btn, 10)
	local btnStroke = stroke(btn, Theme.Border, 1)
	pressFx(btn)

	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromOffset(3, 16)
	bar.Position = UDim2.fromOffset(5, 7)
	bar.BackgroundColor3 = Theme.RedBright
	bar.BorderSizePixel = 0
	bar.Visible = false
	bar.Parent = btn
	corner(bar, 2)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -40, 1, 0)
	lbl.Position = UDim2.fromOffset(13, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = tabName
	lbl.TextColor3 = Theme.TextDim
	lbl.TextSize = 11
	lbl.Font = Enum.Font.GothamBold
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.Parent = btn

	local numLbl = Instance.new("TextLabel")
	numLbl.Size = UDim2.fromOffset(20, 30)
	numLbl.Position = UDim2.new(1, -24, 0, 0)
	numLbl.BackgroundTransparency = 1
	numLbl.Text = string.format("%02d", index)
	numLbl.TextColor3 = Theme.RedAccent
	numLbl.TextSize = 9
	numLbl.Font = Enum.Font.GothamBlack
	numLbl.Parent = btn

	btn.MouseEnter:Connect(function()
		if activeTab and activeTab.Name ~= tabName then
			tw(btn, 0.14, { BackgroundColor3 = Theme.BgCardHover })
			tw(btnStroke, 0.14, { Color = Theme.BorderLight })
		end
	end)
	btn.MouseLeave:Connect(function()
		if activeTab and activeTab.Name ~= tabName then
			tw(btn, 0.14, { BackgroundColor3 = Theme.BgCard })
			tw(btnStroke, 0.14, { Color = Theme.Border })
		end
	end)

	local page = Instance.new("ScrollingFrame")
	page.Name = "Page_" .. tabName
	page.Size = UDim2.new(1, 0, 1, 0)
	page.BackgroundTransparency = 1
	page.ScrollBarThickness = 6
	page.ScrollBarImageColor3 = Theme.White
	page.CanvasSize = UDim2.fromOffset(0, 0)
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y
	page.Visible = false
	page.Parent = pagesContainer

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 12)
	pad.PaddingTop = UDim.new(0, 2)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.Parent = page

	local leftCol = Instance.new("Frame")
	leftCol.Size = UDim2.new(0.5, -9, 0, 0)
	leftCol.AutomaticSize = Enum.AutomaticSize.Y
	leftCol.BackgroundTransparency = 1
	leftCol.Parent = page

	local leftList = Instance.new("UIListLayout")
	leftList.Padding = UDim.new(0, 10)
	leftList.Parent = leftCol

	local rightCol = Instance.new("Frame")
	rightCol.Size = UDim2.new(0.5, -9, 0, 0)
	rightCol.Position = UDim2.new(0.5, 9, 0, 0)
	rightCol.AutomaticSize = Enum.AutomaticSize.Y
	rightCol.BackgroundTransparency = 1
	rightCol.Parent = page

	local rightList = Instance.new("UIListLayout")
	rightList.Padding = UDim.new(0, 10)
	rightList.Parent = rightCol

	local tabObj = { Name = tabName, Btn = btn, Bar = bar, Label = lbl, Page = page, Stroke = btnStroke }
	table.insert(tabs, tabObj)

	local function selectTab()
	activeTab = tabObj
	if searchBox.Text ~= "" then
		searchBox.Text = ""
	end
	searchResultsPage.Visible = false

	for _, t in ipairs(tabs) do
		t.Page.Visible = false
		if t ~= tabObj then
			t.Bar.Visible = false
			tw(t.Btn, 0.2, { BackgroundColor3 = Theme.BgCard })
			tw(t.Stroke, 0.2, { Color = Theme.Border })
			tw(t.Label, 0.2, { TextColor3 = Theme.TextDim, Position = UDim2.fromOffset(13, 0) })
		end
	end

	bar.Position = UDim2.fromOffset(5, 13)
	bar.Size = UDim2.fromOffset(3, 4)
	bar.Visible = true
	tw(bar, 0.28, { Position = UDim2.fromOffset(5, 7), Size = UDim2.fromOffset(3, 16) }, Enum.EasingStyle.Back)
	tw(lbl, 0.22, { TextColor3 = Theme.White, Position = UDim2.fromOffset(17, 0) }, Enum.EasingStyle.Quint)
	tw(btn, 0.2, { BackgroundColor3 = Theme.BgCardSel })
	tw(btnStroke, 0.2, { Color = Theme.White })
	activeTabTitle.Text = string.upper(tabName)

	bannerBar.Size = UDim2.fromOffset(4, 5)
	bannerBar.Position = UDim2.fromOffset(7, 13)
	tw(bannerBar, 0.28, { Size = UDim2.fromOffset(4, 16), Position = UDim2.fromOffset(7, 7) }, Enum.EasingStyle.Back)
	activeTabTitle.Position = UDim2.fromOffset(30, 0)
	tw(activeTabTitle, 0.25, { Position = UDim2.fromOffset(17, 0) }, Enum.EasingStyle.Quint)

	page.Position = UDim2.fromOffset(26, 0)
	page.Visible = true
	tw(page, 0.3, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint)
end

	tap(btn, selectTab)
	tabObj.Select = selectTab

	if #tabs == 1 then
		selectTab()
	end

	local function createSection(secTitle, side)
		local parentCol = (string.lower(side or "left") == "right") and rightCol or leftCol

		local secTag = Instance.new("Frame")
		secTag.Size = UDim2.new(1, 0, 0, 18)
		secTag.BackgroundColor3 = Theme.BgPitch
		secTag.BackgroundTransparency = 0.25
		secTag.BorderSizePixel = 0
		secTag.Parent = parentCol
		corner(secTag, 8)
		stroke(secTag, Theme.Border, 1)

		local secDot = Instance.new("Frame")
		secDot.Size = UDim2.fromOffset(5, 5)
		secDot.Position = UDim2.fromOffset(7, 6.5)
		secDot.BackgroundColor3 = Theme.RedBright
		secDot.BorderSizePixel = 0
		secDot.Parent = secTag
		corner(secDot, 2)

		local secLbl = Instance.new("TextLabel")
		secLbl.Size = UDim2.new(1, -18, 1, 0)
		secLbl.Position = UDim2.fromOffset(16, 0)
		secLbl.BackgroundTransparency = 1
		secLbl.Text = string.upper(secTitle)
		secLbl.TextColor3 = Theme.White
		secLbl.TextSize = 11
		secLbl.Font = Enum.Font.GothamBlack
		secLbl.TextXAlignment = Enum.TextXAlignment.Left
		secLbl.Parent = secTag

		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, 0, 0, 0)
		card.AutomaticSize = Enum.AutomaticSize.Y
		card.BackgroundColor3 = Theme.BgCard
		card.BackgroundTransparency = 0.24
		card.BorderSizePixel = 0
		card.Parent = parentCol
		corner(card, 12)
		local cardStroke = stroke(card, Theme.Border, 1)

		card.MouseEnter:Connect(function()
			tw(cardStroke, 0.14, { Color = Theme.BorderLight })
		end)
		card.MouseLeave:Connect(function()
			tw(cardStroke, 0.14, { Color = Theme.Border })
		end)

		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 0)
		list.Parent = card

		local count = 0
		local function addDiv()
			if count > 0 then
				local div = Instance.new("Frame")
				div.Size = UDim2.new(1, -14, 0, 1)
				div.Position = UDim2.fromOffset(7, 0)
				div.BackgroundColor3 = Theme.Border
				div.BackgroundTransparency = 0.35
				div.BorderSizePixel = 0
				div.Parent = card
			end
			count += 1
		end

		local sec = {}

		function sec.AddToggle(title, desc, defaultVal, callback)
			addDiv()
			local state = defaultVal or false
			local listeners = {}

			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, desc and 42 or 34)
			row.BackgroundColor3 = Theme.BgCardHover
			row.BackgroundTransparency = 1
			row.Parent = card

			row.MouseEnter:Connect(function()
				tw(row, 0.12, { BackgroundTransparency = 0.55 })
			end)
			row.MouseLeave:Connect(function()
				tw(row, 0.12, { BackgroundTransparency = 1 })
			end)

			local tLbl = Instance.new("TextLabel")
			tLbl.Size = UDim2.new(1, -56, 0, 16)
			tLbl.Position = UDim2.fromOffset(9, desc and 4 or 9)
			tLbl.BackgroundTransparency = 1
			tLbl.Text = title
			tLbl.TextColor3 = Theme.White
			tLbl.TextSize = 12
			tLbl.Font = Enum.Font.GothamBold
			tLbl.TextXAlignment = Enum.TextXAlignment.Left
			tLbl.TextTruncate = Enum.TextTruncate.AtEnd
			tLbl.Parent = row

			if desc then
				local dLbl = Instance.new("TextLabel")
				dLbl.Size = UDim2.new(1, -56, 0, 13)
				dLbl.Position = UDim2.fromOffset(9, 21)
				dLbl.BackgroundTransparency = 1
				dLbl.Text = desc
				dLbl.TextColor3 = Theme.TextDim
				dLbl.TextSize = 10
				dLbl.Font = Enum.Font.Gotham
				dLbl.TextXAlignment = Enum.TextXAlignment.Left
				dLbl.TextTruncate = Enum.TextTruncate.AtEnd
				dLbl.Parent = row
			end

			local sw = Instance.new("TextButton")
			sw.Size = UDim2.fromOffset(36, 18)
			sw.Position = UDim2.new(1, -44, 0.5, -9)
			sw.Text = ""
			sw.BackgroundColor3 = state and Theme.RedBright or Color3.fromRGB(36, 36, 42)
			sw.Parent = row
			corner(sw, 9)
			pressFx(sw)
			local swStroke = stroke(sw, state and Theme.White or Theme.Border, 1)

			local dot = Instance.new("Frame")
			dot.Size = UDim2.fromOffset(12, 12)
			dot.Position = state and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3)
			dot.BackgroundColor3 = Theme.White
			dot.BorderSizePixel = 0
			dot.Parent = sw
			corner(dot, 6)

			local function setVal(v)
				state = v
				tw(sw, 0.15, { BackgroundColor3 = state and Theme.RedBright or Color3.fromRGB(36, 36, 42) })
				tw(swStroke, 0.15, { Color = state and Theme.White or Theme.Border })
				tw(dot, 0.25, { Position = state and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3) }, Enum.EasingStyle.Back)
				for _, fn in ipairs(listeners) do
					fn(state)
				end
				if callback then callback(state) end
			end

			tap(sw, function()
				setVal(not state)
			end)

			table.insert(allFeatures, {
				TabName = tabName,
				SectionName = secTitle,
				Title = title,
				Desc = desc,
				BuildClone = function(_, originTab)
					local cRow = Instance.new("Frame")
					cRow.Size = UDim2.new(1, 0, 0, 38)
					cRow.BackgroundColor3 = Theme.BgCard
					cRow.BackgroundTransparency = 0.22
					cRow.BorderSizePixel = 0
					corner(cRow, 10)
					stroke(cRow, Theme.Border, 1)

					local cLbl = Instance.new("TextLabel")
					cLbl.Size = UDim2.new(1, -125, 1, 0)
					cLbl.Position = UDim2.fromOffset(9, 0)
					cLbl.BackgroundTransparency = 1
					cLbl.Text = title
					cLbl.TextColor3 = Theme.White
					cLbl.TextSize = 12
					cLbl.Font = Enum.Font.GothamBold
					cLbl.TextXAlignment = Enum.TextXAlignment.Left
					cLbl.TextTruncate = Enum.TextTruncate.AtEnd
					cLbl.Parent = cRow

					local cSw = Instance.new("TextButton")
					cSw.Size = UDim2.fromOffset(36, 18)
					cSw.Position = UDim2.new(1, -44, 0.5, -9)
					cSw.Text = ""
					cSw.BackgroundColor3 = state and Theme.RedBright or Color3.fromRGB(36, 36, 42)
					cSw.Parent = cRow
					corner(cSw, 9)

					local cDot = Instance.new("Frame")
					cDot.Size = UDim2.fromOffset(12, 12)
					cDot.Position = state and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3)
					cDot.BackgroundColor3 = Theme.White
					cDot.BorderSizePixel = 0
					cDot.Parent = cSw
					corner(cDot, 6)

					table.insert(listeners, function(v)
						tw(cSw, 0.14, { BackgroundColor3 = v and Theme.RedBright or Color3.fromRGB(36, 36, 42) })
						tw(cDot, 0.14, { Position = v and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3) })
					end)

					tap(cSw, function()
						setVal(not state)
					end)

					return cRow
				end,
			})

			return { Set = setVal, Get = function() return state end }
		end

		function sec.AddButton(title, btnLabel, callback)
			addDiv()
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 34)
			row.BackgroundColor3 = Theme.BgCardHover
			row.BackgroundTransparency = 1
			row.Parent = card

			row.MouseEnter:Connect(function()
				tw(row, 0.12, { BackgroundTransparency = 0.55 })
			end)
			row.MouseLeave:Connect(function()
				tw(row, 0.12, { BackgroundTransparency = 1 })
			end)

			local tLbl = Instance.new("TextLabel")
			tLbl.Size = UDim2.new(1, -88, 1, 0)
			tLbl.Position = UDim2.fromOffset(9, 0)
			tLbl.BackgroundTransparency = 1
			tLbl.Text = title
			tLbl.TextColor3 = Theme.White
			tLbl.TextSize = 12
			tLbl.Font = Enum.Font.GothamBold
			tLbl.TextXAlignment = Enum.TextXAlignment.Left
			tLbl.TextTruncate = Enum.TextTruncate.AtEnd
			tLbl.Parent = row

			local b = Instance.new("TextButton")
			b.Size = UDim2.fromOffset(72, 22)
			b.Position = UDim2.new(1, -80, 0.5, -11)
			b.BackgroundColor3 = Theme.BgPitch
			b.Text = btnLabel or "RUN"
			b.TextColor3 = Theme.White
			b.TextSize = 11
			b.Font = Enum.Font.GothamBlack
			b.Parent = row
			corner(b, 8)
			local bStroke = stroke(b, Theme.BorderLight, 1)
			pressFx(b)

			b.MouseEnter:Connect(function()
				tw(b, 0.12, { BackgroundColor3 = Theme.RedAccent })
				tw(bStroke, 0.12, { Color = Theme.RedBright })
			end)
			b.MouseLeave:Connect(function()
				tw(b, 0.12, { BackgroundColor3 = Theme.BgPitch })
				tw(bStroke, 0.12, { Color = Theme.BorderLight })
			end)
			tap(b, function()
				if callback then callback() end
			end)

			table.insert(allFeatures, {
				TabName = tabName,
				SectionName = secTitle,
				Title = title,
				Desc = "",
				BuildClone = function(_, originTab)
					local cRow = Instance.new("Frame")
					cRow.Size = UDim2.new(1, 0, 0, 36)
					cRow.BackgroundColor3 = Theme.BgCard
					cRow.BackgroundTransparency = 0.22
					cRow.BorderSizePixel = 0
					corner(cRow, 10)
					stroke(cRow, Theme.Border, 1)

					local cLbl = Instance.new("TextLabel")
					cLbl.Size = UDim2.new(1, -100, 1, 0)
					cLbl.Position = UDim2.fromOffset(9, 0)
					cLbl.BackgroundTransparency = 1
					cLbl.Text = title
					cLbl.TextColor3 = Theme.White
					cLbl.TextSize = 12
					cLbl.Font = Enum.Font.GothamBold
					cLbl.TextXAlignment = Enum.TextXAlignment.Left
					cLbl.TextTruncate = Enum.TextTruncate.AtEnd
					cLbl.Parent = cRow

					local cBtn = Instance.new("TextButton")
					cBtn.Size = UDim2.fromOffset(72, 22)
					cBtn.Position = UDim2.new(1, -80, 0.5, -11)
					cBtn.BackgroundColor3 = Theme.BgPitch
					cBtn.Text = btnLabel or "RUN"
					cBtn.TextColor3 = Theme.White
					cBtn.TextSize = 11
					cBtn.Font = Enum.Font.GothamBlack
					cBtn.Parent = cRow
					corner(cBtn, 8)
					stroke(cBtn, Theme.BorderLight, 1)

					tap(cBtn, function()
						if callback then callback() end
					end)

					return cRow
				end,
			})

			return b
		end

		function sec.AddSlider(title, minV, maxV, defV, callback, decimals)
			addDiv()
			local cur = math.clamp(defV or minV, minV, maxV)
			local dec = decimals or 0
			local mult = 10 ^ dec
			local function fmt(n)
				return dec > 0 and string.format("%." .. dec .. "f", n) or tostring(n)
			end

			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 48)
			row.BackgroundTransparency = 1
			row.Parent = card

			local topTxt = Instance.new("TextLabel")
			topTxt.Size = UDim2.new(1, -18, 0, 16)
			topTxt.Position = UDim2.fromOffset(9, 4)
			topTxt.BackgroundTransparency = 1
			topTxt.Text = title .. ": " .. fmt(cur)
			topTxt.TextColor3 = Theme.White
			topTxt.TextSize = 12
			topTxt.Font = Enum.Font.GothamBold
			topTxt.TextXAlignment = Enum.TextXAlignment.Left
			topTxt.Parent = row

			local track = Instance.new("Frame")
			track.Size = UDim2.new(1, -18, 0, 11)
			track.Position = UDim2.fromOffset(9, 28)
			track.BackgroundColor3 = Color3.fromRGB(34, 34, 42)
			track.BorderSizePixel = 0
			track.Parent = row
			corner(track, 6)

			local range = math.max(maxV - minV, 1e-9)
			local pct = (cur - minV) / range
			local fill = Instance.new("Frame")
			fill.Size = UDim2.new(pct, 0, 1, 0)
			fill.BackgroundColor3 = Theme.RedBright
			fill.BorderSizePixel = 0
			fill.Parent = track
			corner(fill, 6)

			local dragging = false
			local function applyPos(input)
				local rel = math.clamp((input.Position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
				cur = math.floor((minV + (maxV - minV) * rel) * mult + 0.5) / mult
				local p = (cur - minV) / range
				tw(fill, 0.06, { Size = UDim2.new(p, 0, 1, 0) })
				topTxt.Text = title .. ": " .. fmt(cur)
				if callback then callback(cur) end
			end

			track.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					dragging = true
					applyPos(input)
				end
			end)
			UserInputService.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					dragging = false
				end
			end)
			UserInputService.InputChanged:Connect(function(input)
				if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
					applyPos(input)
				end
			end)

			return { Set = function(v)
				cur = math.floor(math.clamp(v, minV, maxV) * mult + 0.5) / mult
				fill.Size = UDim2.new((cur - minV) / range, 0, 1, 0)
				topTxt.Text = title .. ": " .. fmt(cur)
				if callback then callback(cur) end
			end }
		end

		-- Menu de seleção (dropdown). multi = true permite marcar várias opções
		function sec.AddDropdown(title, desc, options, defaultVal, callback, multi)
			addDiv()
			local current = defaultVal or options[1]
			local selected = {}
			if multi then
				for _, v in ipairs(type(defaultVal) == "table" and defaultVal or {}) do
					selected[v] = true
				end
			end
			local views = {}

			local function isSel(o)
				if multi then return selected[o] == true end
				return current == o
			end

			local function getVal()
				if not multi then return current end
				local r = {}
				for _, o in ipairs(options) do
					if selected[o] then table.insert(r, o) end
				end
				return r
			end

			local function display()
				if not multi then return tostring(current or "Nenhum") end
				local r = getVal()
				if #r == 0 then return "Nenhum" end
				return table.concat(r, ", ")
			end

			-- tira da lista as cópias da busca que já foram destruídas
			local function prune()
				for i = #views, 1, -1 do
					if not views[i].Row.Parent then
						table.remove(views, i)
					end
				end
			end

			local function refreshOptions()
				prune()
				for _, view in ipairs(views) do
					view.ValLbl.Text = display()
					for name, o in pairs(view.Buttons) do
						local sel = isSel(name)
						tw(o.Btn, 0.15, { BackgroundColor3 = sel and Theme.BgCardSel or Theme.BgPitch, TextColor3 = sel and Theme.White or Theme.TextDim })
						tw(o.Ind, 0.18, { BackgroundColor3 = sel and Theme.RedBright or Theme.BgPitch }, Enum.EasingStyle.Back)
						tw(o.Stroke, 0.15, { Color = sel and Theme.White or Theme.BorderLight })
					end
				end
			end

			local function setVal(v)
				if multi then
					selected[v] = not selected[v] or nil
				else
					current = v
				end
				refreshOptions()
				if callback then callback(getVal()) end
			end

			-- Cria uma cópia visual do menu: a da aba e as da busca compartilham o mesmo valor
			local function makeView(parent, asCard)
				local view = { Buttons = {}, Open = false }
				local showDesc = desc and not asCard
				local headH = asCard and 38 or (desc and 42 or 34)

				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, 0, 0, 0)
				row.AutomaticSize = Enum.AutomaticSize.Y
				row.BackgroundColor3 = Theme.BgCard
				row.BackgroundTransparency = asCard and 0.22 or 1
				row.BorderSizePixel = 0
				row.Parent = parent
				if asCard then
					corner(row, 10)
					stroke(row, Theme.Border, 1)
				end
				view.Row = row

				local rowList = Instance.new("UIListLayout")
				rowList.SortOrder = Enum.SortOrder.LayoutOrder
				rowList.Parent = row

				local head = Instance.new("TextButton")
				head.Size = UDim2.new(1, 0, 0, headH)
				head.BackgroundColor3 = Theme.BgCardHover
				head.BackgroundTransparency = 1
				head.Text = ""
				head.AutoButtonColor = false
				head.LayoutOrder = 1
				head.Parent = row

				if not asCard then
					head.MouseEnter:Connect(function()
						tw(head, 0.12, { BackgroundTransparency = 0.55 })
					end)
					head.MouseLeave:Connect(function()
						tw(head, 0.12, { BackgroundTransparency = 1 })
					end)
				end

				local tLbl = Instance.new("TextLabel")
				tLbl.Size = UDim2.new(1, -124, 0, 16)
				tLbl.Position = UDim2.fromOffset(9, showDesc and 4 or (headH - 16) / 2)
				tLbl.BackgroundTransparency = 1
				tLbl.Text = title
				tLbl.TextColor3 = Theme.White
				tLbl.TextSize = 12
				tLbl.Font = Enum.Font.GothamBold
				tLbl.TextXAlignment = Enum.TextXAlignment.Left
				tLbl.TextTruncate = Enum.TextTruncate.AtEnd
				tLbl.Parent = head

				if showDesc then
					local dLbl = Instance.new("TextLabel")
					dLbl.Size = UDim2.new(1, -124, 0, 13)
					dLbl.Position = UDim2.fromOffset(9, 21)
					dLbl.BackgroundTransparency = 1
					dLbl.Text = desc
					dLbl.TextColor3 = Theme.TextDim
					dLbl.TextSize = 10
					dLbl.Font = Enum.Font.Gotham
					dLbl.TextXAlignment = Enum.TextXAlignment.Left
					dLbl.TextTruncate = Enum.TextTruncate.AtEnd
					dLbl.Parent = head
				end

				local pill = Instance.new("Frame")
				pill.Size = UDim2.fromOffset(108, 22)
				pill.Position = UDim2.new(1, -116, 0.5, -11)
				pill.BackgroundColor3 = Theme.BgPitch
				pill.BorderSizePixel = 0
				pill.Parent = head
				corner(pill, 8)
				local pillStroke = stroke(pill, Theme.BorderLight, 1)

				local valLbl = Instance.new("TextLabel")
				valLbl.Size = UDim2.new(1, -24, 1, 0)
				valLbl.Position = UDim2.fromOffset(7, 0)
				valLbl.BackgroundTransparency = 1
				valLbl.Text = display()
				valLbl.TextColor3 = Theme.White
				valLbl.TextSize = 11
				valLbl.Font = Enum.Font.GothamBold
				valLbl.TextXAlignment = Enum.TextXAlignment.Left
				valLbl.TextTruncate = Enum.TextTruncate.AtEnd
				valLbl.Parent = pill
				view.ValLbl = valLbl

				local arrow = Instance.new("TextLabel")
				arrow.Size = UDim2.fromOffset(16, 22)
				arrow.Position = UDim2.new(1, -18, 0, 0)
				arrow.BackgroundTransparency = 1
				arrow.Text = "v"
				arrow.TextColor3 = Theme.RedBright
				arrow.TextSize = 11
				arrow.Font = Enum.Font.GothamBlack
				arrow.Parent = pill

				local optList = Instance.new("Frame")
				optList.Size = UDim2.new(1, 0, 0, 0)
				optList.BackgroundTransparency = 1
				optList.ClipsDescendants = true
				optList.LayoutOrder = 2
				optList.Parent = row
				view.OptList = optList

				local optLayout = Instance.new("UIListLayout")
				optLayout.Padding = UDim.new(0, 3)
				optLayout.SortOrder = Enum.SortOrder.LayoutOrder
				optLayout.Parent = optList

				local optPad = Instance.new("UIPadding")
				optPad.PaddingLeft = UDim.new(0, 8)
				optPad.PaddingRight = UDim.new(0, 8)
				optPad.Parent = optList

				local function setOpen(v)
					view.Open = v
					tw(optList, 0.24, { Size = UDim2.new(1, 0, 0, v and (#options * 27 + 4) or 0) }, Enum.EasingStyle.Quint)
					tw(arrow, 0.24, { Rotation = v and 180 or 0 }, Enum.EasingStyle.Quint)
					tw(pillStroke, 0.15, { Color = v and Theme.RedBright or Theme.BorderLight })
				end

				function view.Build()
					for i, opt in ipairs(options) do
						local ob = Instance.new("TextButton")
						ob.Size = UDim2.new(1, 0, 0, 24)
						ob.BackgroundColor3 = Theme.BgPitch
						ob.Text = tostring(opt)
						ob.TextColor3 = Theme.TextDim
						ob.TextSize = 11
						ob.Font = Enum.Font.GothamBold
						ob.TextXAlignment = Enum.TextXAlignment.Left
						ob.AutoButtonColor = false
						ob.Parent = optList
						ob.LayoutOrder = i
						corner(ob, 8)
						stroke(ob, Theme.Border, 1)
						pressFx(ob)

						local obPad = Instance.new("UIPadding")
						obPad.PaddingLeft = UDim.new(0, 9)
						obPad.Parent = ob

						local ind = Instance.new("Frame")
						ind.Size = UDim2.fromOffset(10, 10)
						ind.Position = UDim2.new(1, -20, 0.5, -5)
						ind.BackgroundColor3 = Theme.BgPitch
						ind.BorderSizePixel = 0
						ind.Parent = ob
						corner(ind, multi and 2 or 5)
						local indStroke = stroke(ind, Theme.BorderLight, 1)

						view.Buttons[opt] = { Btn = ob, Ind = ind, Stroke = indStroke }

						tap(ob, function()
							setVal(opt)
							if not multi then
								setOpen(false)
							end
						end)
					end
				end

				tap(head, function()
					setOpen(not view.Open)
				end)

				table.insert(views, view)
				view.Build()
				refreshOptions()
				return view
			end

			makeView(card, false)

			local function refresh(newOptions, newDefault)
				options = newOptions
				if multi then
					for k in pairs(selected) do
						if not table.find(options, k) then
							selected[k] = nil
						end
					end
				elseif not table.find(options, current) then
					current = newDefault or options[1]
				end
				prune()
				for _, view in ipairs(views) do
					for _, o in pairs(view.Buttons) do
						o.Btn:Destroy()
					end
					view.Buttons = {}
					view.Build()
					if view.Open then
						view.OptList.Size = UDim2.new(1, 0, 0, #options * 27 + 4)
					end
				end
				refreshOptions()
			end

			table.insert(allFeatures, {
				TabName = tabName,
				SectionName = secTitle,
				Title = title,
				Desc = desc,
				BuildClone = function(page)
					return makeView(page, true).Row
				end,
			})

			return { Set = setVal, Get = getVal, Refresh = refresh }
		end

		-- Campo de texto (ex.: Job Id)
		function sec.AddInput(title, desc, default, placeholder, callback)
			addDiv()
			local value = default or ""
			local listeners = {}

			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, desc and 42 or 34)
			row.BackgroundColor3 = Theme.BgCardHover
			row.BackgroundTransparency = 1
			row.Parent = card

			row.MouseEnter:Connect(function()
				tw(row, 0.12, { BackgroundTransparency = 0.55 })
			end)
			row.MouseLeave:Connect(function()
				tw(row, 0.12, { BackgroundTransparency = 1 })
			end)

			local tLbl = Instance.new("TextLabel")
			tLbl.Size = UDim2.new(1, -144, 0, 16)
			tLbl.Position = UDim2.fromOffset(9, desc and 4 or 9)
			tLbl.BackgroundTransparency = 1
			tLbl.Text = title
			tLbl.TextColor3 = Theme.White
			tLbl.TextSize = 12
			tLbl.Font = Enum.Font.GothamBold
			tLbl.TextXAlignment = Enum.TextXAlignment.Left
			tLbl.TextTruncate = Enum.TextTruncate.AtEnd
			tLbl.Parent = row

			if desc then
				local dLbl = Instance.new("TextLabel")
				dLbl.Size = UDim2.new(1, -144, 0, 13)
				dLbl.Position = UDim2.fromOffset(9, 21)
				dLbl.BackgroundTransparency = 1
				dLbl.Text = desc
				dLbl.TextColor3 = Theme.TextDim
				dLbl.TextSize = 10
				dLbl.Font = Enum.Font.Gotham
				dLbl.TextXAlignment = Enum.TextXAlignment.Left
				dLbl.TextTruncate = Enum.TextTruncate.AtEnd
				dLbl.Parent = row
			end

			local box = Instance.new("TextBox")
			box.Size = UDim2.fromOffset(128, 22)
			box.Position = UDim2.new(1, -136, 0.5, -11)
			box.BackgroundColor3 = Theme.BgPitch
			box.Text = value
			box.PlaceholderText = placeholder or "Digite..."
			box.PlaceholderColor3 = Theme.TextDim
			box.TextColor3 = Theme.White
			box.TextSize = 11
			box.Font = Enum.Font.GothamBold
			box.ClearTextOnFocus = false
			box.Parent = row
			corner(box, 8)
			local boxStroke = stroke(box, Theme.BorderLight, 1)

			local function setVal(v)
				value = tostring(v)
				box.Text = value
				for _, fn in ipairs(listeners) do
					fn(value)
				end
				if callback then callback(value) end
			end

			box.Focused:Connect(function()
				tw(boxStroke, 0.14, { Color = Theme.RedBright })
			end)
			box.FocusLost:Connect(function()
				tw(boxStroke, 0.14, { Color = Theme.BorderLight })
				setVal(box.Text)
			end)

			table.insert(allFeatures, {
				TabName = tabName,
				SectionName = secTitle,
				Title = title,
				Desc = desc,
				BuildClone = function()
					local cRow = Instance.new("Frame")
					cRow.Size = UDim2.new(1, 0, 0, 38)
					cRow.BackgroundColor3 = Theme.BgCard
					cRow.BackgroundTransparency = 0.22
					cRow.BorderSizePixel = 0
					corner(cRow, 10)
					stroke(cRow, Theme.Border, 1)

					local cLbl = Instance.new("TextLabel")
					cLbl.Size = UDim2.new(1, -145, 1, 0)
					cLbl.Position = UDim2.fromOffset(9, 0)
					cLbl.BackgroundTransparency = 1
					cLbl.Text = title
					cLbl.TextColor3 = Theme.White
					cLbl.TextSize = 12
					cLbl.Font = Enum.Font.GothamBold
					cLbl.TextXAlignment = Enum.TextXAlignment.Left
					cLbl.TextTruncate = Enum.TextTruncate.AtEnd
					cLbl.Parent = cRow

					local cBox = Instance.new("TextBox")
					cBox.Size = UDim2.fromOffset(128, 22)
					cBox.Position = UDim2.new(1, -136, 0.5, -11)
					cBox.BackgroundColor3 = Theme.BgPitch
					cBox.Text = value
					cBox.PlaceholderText = placeholder or "Digite..."
					cBox.PlaceholderColor3 = Theme.TextDim
					cBox.TextColor3 = Theme.White
					cBox.TextSize = 11
					cBox.Font = Enum.Font.GothamBold
					cBox.ClearTextOnFocus = false
					cBox.Parent = cRow
					corner(cBox, 8)
					stroke(cBox, Theme.BorderLight, 1)

					table.insert(listeners, function(v)
						cBox.Text = v
					end)
					cBox.FocusLost:Connect(function()
						setVal(cBox.Text)
					end)

					return cRow
				end,
			})

			return { Set = setVal, Get = function() return value end }
		end

		-- Texto simples (ex.: Owner/Dev)
		function sec.AddLabel(title, subtitle)
			addDiv()
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, subtitle and 40 or 30)
			row.BackgroundTransparency = 1
			row.Parent = card

			local tLbl = Instance.new("TextLabel")
			tLbl.Size = UDim2.new(1, -18, 0, 16)
			tLbl.Position = UDim2.fromOffset(9, subtitle and 4 or 7)
			tLbl.BackgroundTransparency = 1
			tLbl.Text = title
			tLbl.TextColor3 = Theme.White
			tLbl.TextSize = 12
			tLbl.Font = Enum.Font.GothamBold
			tLbl.TextXAlignment = Enum.TextXAlignment.Left
			tLbl.TextTruncate = Enum.TextTruncate.AtEnd
			tLbl.Parent = row

			if subtitle then
				local sLbl = Instance.new("TextLabel")
				sLbl.Size = UDim2.new(1, -18, 0, 13)
				sLbl.Position = UDim2.fromOffset(9, 21)
				sLbl.BackgroundTransparency = 1
				sLbl.Text = subtitle
				sLbl.TextColor3 = Theme.TextDim
				sLbl.TextSize = 10
				sLbl.Font = Enum.Font.Gotham
				sLbl.TextXAlignment = Enum.TextXAlignment.Left
				sLbl.TextTruncate = Enum.TextTruncate.AtEnd
				sLbl.Parent = row
			end
		end

		-- Card de convite do Discord: link + ícone + título + descrição + botão Join
		function sec.AddDiscord(title, desc, link)
			link = tostring(link or "")
			if not string.find(link, "^https?://") then
				link = "https://" .. (string.find(link, "discord") and link or ("discord.gg/" .. link))
			end
			addDiv()
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 116)
			row.BackgroundTransparency = 1
			row.Parent = card

			local linkLbl = Instance.new("TextLabel")
			linkLbl.Size = UDim2.new(1, -18, 0, 14)
			linkLbl.Position = UDim2.fromOffset(9, 6)
			linkLbl.BackgroundTransparency = 1
			linkLbl.Text = link
			linkLbl.TextColor3 = Theme.Link
			linkLbl.TextSize = 11
			linkLbl.Font = Enum.Font.GothamBold
			linkLbl.TextXAlignment = Enum.TextXAlignment.Left
			linkLbl.TextTruncate = Enum.TextTruncate.AtEnd
			linkLbl.Parent = row

			local inner = Instance.new("Frame")
			inner.Size = UDim2.new(1, -18, 0, 82)
			inner.Position = UDim2.fromOffset(9, 26)
			inner.BackgroundColor3 = Theme.BgPitch
			inner.BackgroundTransparency = 0.2
			inner.BorderSizePixel = 0
			inner.Parent = row
			corner(inner, 10)
			stroke(inner, Theme.Border, 1)

			local icon = Instance.new("ImageLabel")
			icon.Size = UDim2.fromOffset(36, 36)
			icon.Position = UDim2.fromOffset(8, 8)
			icon.BackgroundColor3 = Theme.BgCard
			icon.Image = logoImg.Image
			icon.ScaleType = Enum.ScaleType.Crop
			icon.Parent = inner
			corner(icon, 10)
			stroke(icon, Theme.BorderLight, 1)
			logoImg:GetPropertyChangedSignal("Image"):Connect(function()
				icon.Image = logoImg.Image
			end)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(1, -58, 0, 16)
			nameLbl.Position = UDim2.fromOffset(50, 8)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Text = title
			nameLbl.TextColor3 = Theme.White
			nameLbl.TextSize = 12
			nameLbl.Font = Enum.Font.GothamBlack
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nameLbl.Parent = inner

			local descLbl = Instance.new("TextLabel")
			descLbl.Size = UDim2.new(1, -58, 0, 24)
			descLbl.Position = UDim2.fromOffset(50, 24)
			descLbl.BackgroundTransparency = 1
			descLbl.Text = desc or ""
			descLbl.TextColor3 = Theme.TextDim
			descLbl.TextSize = 10
			descLbl.Font = Enum.Font.Gotham
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.TextYAlignment = Enum.TextYAlignment.Top
			descLbl.TextWrapped = true
			descLbl.TextTruncate = Enum.TextTruncate.AtEnd
			descLbl.Parent = inner

			local join = Instance.new("TextButton")
			join.Size = UDim2.new(1, -16, 0, 20)
			join.Position = UDim2.fromOffset(8, 56)
			join.BackgroundColor3 = Theme.RedAccent
			join.Text = "Join"
			join.TextColor3 = Theme.White
			join.TextSize = 11
			join.Font = Enum.Font.GothamBlack
			join.AutoButtonColor = false
			join.Parent = inner
			corner(join, 8)
			local joinStroke = stroke(join, Theme.RedBright, 1)
			pressFx(join)

			join.MouseEnter:Connect(function()
				tw(join, 0.12, { BackgroundColor3 = Theme.RedBright })
				tw(joinStroke, 0.12, { Color = Theme.White })
			end)
			join.MouseLeave:Connect(function()
				tw(join, 0.12, { BackgroundColor3 = Theme.RedAccent })
				tw(joinStroke, 0.12, { Color = Theme.RedBright })
			end)
			tap(join, function()
				joinDiscord(link, join, "Join")
			end)

			table.insert(allFeatures, {
				TabName = tabName,
				SectionName = secTitle,
				Title = title,
				Desc = desc,
				BuildClone = function()
					local cRow = Instance.new("Frame")
					cRow.Size = UDim2.new(1, 0, 0, 38)
					cRow.BackgroundColor3 = Theme.BgCard
					cRow.BackgroundTransparency = 0.22
					cRow.BorderSizePixel = 0
					corner(cRow, 10)
					stroke(cRow, Theme.Border, 1)

					local cLbl = Instance.new("TextLabel")
					cLbl.Size = UDim2.new(1, -90, 1, 0)
					cLbl.Position = UDim2.fromOffset(9, 0)
					cLbl.BackgroundTransparency = 1
					cLbl.Text = title
					cLbl.TextColor3 = Theme.White
					cLbl.TextSize = 12
					cLbl.Font = Enum.Font.GothamBold
					cLbl.TextXAlignment = Enum.TextXAlignment.Left
					cLbl.TextTruncate = Enum.TextTruncate.AtEnd
					cLbl.Parent = cRow

					local cBtn = Instance.new("TextButton")
					cBtn.Size = UDim2.fromOffset(72, 22)
					cBtn.Position = UDim2.new(1, -80, 0.5, -11)
					cBtn.BackgroundColor3 = Theme.RedAccent
					cBtn.Text = "Join"
					cBtn.TextColor3 = Theme.White
					cBtn.TextSize = 11
					cBtn.Font = Enum.Font.GothamBlack
					cBtn.AutoButtonColor = false
					cBtn.Parent = cRow
					corner(cBtn, 8)
					stroke(cBtn, Theme.RedBright, 1)
					pressFx(cBtn)

					tap(cBtn, function()
						joinDiscord(link, cBtn, "Join")
					end)

					return cRow
				end,
			})
		end
		-- Linha de status somente leitura: "Status: Find Fruit". Aceita varias linhas (\n) e quebra o texto, altura automatica
		function sec.AddStatus(label, value)
			addDiv()
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 34)
			row.AutomaticSize = Enum.AutomaticSize.Y
			row.BackgroundColor3 = Theme.BgCardSel
			row.BackgroundTransparency = 0.45
			row.BorderSizePixel = 0
			row.Parent = card

			local dot = Instance.new("Frame")
			dot.Size = UDim2.fromOffset(6, 6)
			dot.Position = UDim2.fromOffset(10, 14)
			dot.BackgroundColor3 = Theme.RedBright
			dot.BorderSizePixel = 0
			dot.Parent = row
			corner(dot, 3)
			TweenService:Create(dot, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { BackgroundTransparency = 0.7 }):Play()

			local txt = Instance.new("TextLabel")
			txt.Size = UDim2.new(1, -30, 0, 0)
			txt.AutomaticSize = Enum.AutomaticSize.Y
			txt.Position = UDim2.fromOffset(24, 0)
			txt.BackgroundTransparency = 1
			txt.RichText = true
			txt.TextSize = 13
			txt.LineHeight = 1.18
			txt.Font = Enum.Font.GothamMedium
			txt.TextXAlignment = Enum.TextXAlignment.Left
			txt.TextYAlignment = Enum.TextYAlignment.Top
			txt.TextWrapped = true
			txt.TextColor3 = Theme.White
			txt.Parent = row

			local pad = Instance.new("UIPadding")
			pad.PaddingTop = UDim.new(0, 9)
			pad.PaddingBottom = UDim.new(0, 9)
			pad.Parent = txt

			local function esc(x)
				return (tostring(x):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
			end

			local function setText(v)
				v = tostring(v)
				if v:find("\n", 1, true) then
					-- varias linhas: titulo em cima; linhas "- item" viram lista; linhas sem "- " viram subtitulo
					local out = { string.format('<font color="#A5A5B2"><b>%s</b></font>', esc(label)) }
					for line in (v .. "\n"):gmatch("(.-)\n") do
						if line == "" then
							out[#out + 1] = " "
						elseif line:sub(1, 2) == "- " then
							out[#out + 1] = string.format('<font color="#FF3B3B">\u{2022}</font>  <font color="#FCFCFF">%s</font>', esc(line:sub(3)))
						elseif line:match("^[^:]+:%s.+$") then
							local k, val = line:match("^([^:]+):%s(.+)$")
							out[#out + 1] = string.format('<font color="#A5A5B2">%s:</font> <font color="#FCFCFF">%s</font>', esc(k), esc(val))
						else
							out[#out + 1] = string.format('<font color="#FCFCFF"><b>%s</b></font>', esc(line))
						end
					end
					txt.Text = table.concat(out, "\n")
				else
					txt.Text = string.format('<font color="#A5A5B2">%s:</font> <font color="#FCFCFF">%s</font>', esc(label), esc(v))
				end
			end
			setText(value)

			return { Set = setText }
		end

		return sec
	end

	return {
		Page = page,
		Select = selectTab,
		CreateSection = createSection,
	}
end

-- Minimizar / restaurar
-- isAnimating nunca fica preso: cada animacao tem um "token" e um timer de seguranca; a etapa final so vale se ainda for a animacao atual
local isAnimating = false
local animToken = 0

local function beginAnim()
	animToken += 1
	local my = animToken
	isAnimating = true
	task.delay(0.9, function()
		if animToken == my then isAnimating = false end
	end)
	return my
end

local function endAnim(my)
	if animToken == my then isAnimating = false end
end

local function minimizeToBatButton()
	if isAnimating or not main.Visible then return end
	local my = beginAnim()

	local shrink = tw(uiScale, 0.16, { Scale = math.max(currentResponsiveScale * 0.85, 0.25) })
	shrink.Completed:Connect(function()
		if animToken ~= my then return end
		main.Visible = false
		uiScale.Scale = currentResponsiveScale

		miniScale.Scale = 0.65
		batMiniBtn.Visible = true
		local pop = tw(miniScale, 0.18, { Scale = 1 })
		pop.Completed:Connect(function()
			endAnim(my)
		end)
	end)
end

local function restoreFromBatButton()
	if isAnimating or main.Visible then return end
	local my = beginAnim()

	local hideMini = tw(miniScale, 0.12, { Scale = 0.7 })
	hideMini.Completed:Connect(function()
		if animToken ~= my then return end
		batMiniBtn.Visible = false
		miniScale.Scale = 1

		applyResponsiveScale()
		uiScale.Scale = math.max(currentResponsiveScale * 0.86, 0.25)
		main.Visible = true
		local openWin = tw(uiScale, 0.18, { Scale = currentResponsiveScale })
		openWin.Completed:Connect(function()
			endAnim(my)
		end)
	end)
end

-- Botao quadrado minimizado: arrastar x clicar
-- (o log do diagnostico mostrou que o estado de arrasto ficava preso em handlers antigos do mesmo InputObject;
--  agora o arrasto usa UM unico par de eventos globais e so abre se soltar sem ter arrastado)
do
	local dragging, active, dragStart, startPos, moved = false, nil, nil, nil, false

	batMiniBtn.InputBegan:Connect(function(input)
		if isAnimating or not isPointer(input) then return end
		dragging = true
		active = input
		moved = false
		dragStart = input.Position
		startPos = batMiniBtn.Position
	end)

	UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		local isMove = input.UserInputType == Enum.UserInputType.MouseMovement
			or (input.UserInputType == Enum.UserInputType.Touch and input == active)
		if not isMove then return end
		local delta = input.Position - dragStart
		if not moved and delta.Magnitude > TAP_MOVE then
			moved = true
		end
		if moved then
			batMiniBtn.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if not dragging or not isPointer(input) then return end
		if input.UserInputType == Enum.UserInputType.Touch and input ~= active then return end
		dragging = false
		active = nil
		if moved or not batMiniBtn.Visible then return end
		-- clique: so abre se soltou em cima do proprio quadrado e quase sem mexer
		if (input.Position - dragStart).Magnitude > TAP_MOVE then return end
		restoreFromBatButton()
	end)
end

tap(closeBtn, minimizeToBatButton)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp or not screenGui.Parent then return end
	if input.KeyCode == Enum.KeyCode.RightControl then
		if main.Visible then
			minimizeToBatButton()
		else
			restoreFromBatButton()
		end
	end
end)

-- EXEMPLOS de uso (coloque SHOW_EXAMPLES = false para remover tudo isto)
local SHOW_EXAMPLES = true

if SHOW_EXAMPLES then
	local Lighting = game:GetService("Lighting")
	local TeleportService = game:GetService("TeleportService")

	local function humanoid()
		return player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	end

	local function fmtTime(sec)
		sec = math.floor(sec)
		return string.format("%02dh %02dm %02ds", sec // 3600, (sec % 3600) // 60, sec % 60)
	end

	-- Farm
	local tabFarm = createTab("Farm")

	local secFarm = tabFarm.CreateSection("Main Farm", "left")
	local farmStatus = secFarm.AddStatus("Status", "Idle")
	secFarm.AddDropdown("Select Farm Mode", "Escolha o que farmar", { "Level", "Bones", "Cake Prince", "Materials" }, "Level", function(v)
		print("Modo:", v)
	end)
	secFarm.AddDropdown("Select Weapon", "Marque várias armas", { "Melee", "Sword", "Gun", "Fruit" }, { "Melee" }, function(v)
		print("Armas:", table.concat(v, ", "))
	end, true)
	secFarm.AddToggle("Start Auto Farm", "Farm automático principal", false, function(v)
		farmStatus.Set(v and "Farming" or "Idle")
	end)
	secFarm.AddToggle("Auto Quest", "Aceita e entrega missões", false, function(v) print("Auto Quest:", v) end)
	secFarm.AddSlider("Attack Delay", 0, 1, 0.2, function(v) print("Delay:", v) end, 1)

	local secBoss = tabFarm.CreateSection("Boss & Events", "right")
	secBoss.AddDropdown("Select Boss", nil, { "Saber Expert", "Greybeard", "Darkbeard", "Order" }, "Saber Expert", function(v)
		print("Boss:", v)
	end)
	secBoss.AddToggle("Auto Kill Boss", "Foca bosses no mapa", false, function(v) print("Boss:", v) end)
	secBoss.AddToggle("Auto Event", "Entra em eventos ativos", false, function(v) print("Event:", v) end)
	secBoss.AddButton("Salto de Servidor", "Hop", function()
		pcall(TeleportService.Teleport, TeleportService, game.PlaceId, player)
	end)

	-- Fruit
	local tabFruit = createTab("Fruit")

	local secFind = tabFruit.CreateSection("Fruit Finder", "left")
	local fruitStatus = secFind.AddStatus("Status", "Idle")
	secFind.AddDropdown("Select Fruits", "Marque várias frutas", { "Leopard", "Dragon", "Kitsune", "Dough", "Venom" }, { "Leopard" }, function(v)
		print("Frutas:", table.concat(v, ", "))
	end, true)
	secFind.AddToggle("Auto Find Fruit", "Procura frutas no mapa", false, function(v)
		fruitStatus.Set(v and "Find Fruit" or "Idle")
	end)
	secFind.AddToggle("Auto Store Fruit", "Guarda a fruta encontrada", false, function(v) print("Store:", v) end)

	local secFruitUtil = tabFruit.CreateSection("Utilities", "right")
	secFruitUtil.AddToggle("Fruit ESP", "Mostra frutas no mapa", false, function(v) print("ESP:", v) end)
	secFruitUtil.AddButton("Teleport to Fruit", "Go", function() print("Teleport fruit") end)

	-- Items & Craft
	local tabItems = createTab("Items & Craft")

	local secW1 = tabItems.CreateSection("World 1", "left")
	secW1.AddToggle("Auto Get Saber", nil, false, function(v) print("Saber:", v) end)
	secW1.AddToggle("Auto Pole V1", nil, false, function(v) print("Pole:", v) end)

	local secCraft = tabItems.CreateSection("Craft", "right")
	secCraft.AddToggle("Auto Craft Shark Anchor", nil, false, function(v) print("Anchor:", v) end)
	secCraft.AddToggle("Auto Craft Volcanic Magnet", nil, false, function(v) print("Magnet:", v) end)

	-- Player
	local tabPlayer = createTab("Player")

	local secMove = tabPlayer.CreateSection("Movement", "left")
	secMove.AddSlider("WalkSpeed", 16, 150, 16, function(v)
		local h = humanoid()
		if h then h.WalkSpeed = v end
	end)
	secMove.AddSlider("JumpPower", 50, 200, 50, function(v)
		local h = humanoid()
		if h then
			h.UseJumpPower = true
			h.JumpPower = v
		end
	end)
	local infJump = false
	secMove.AddToggle("Infinite Jump", "Pula no ar", false, function(v) infJump = v end)
	UserInputService.JumpRequest:Connect(function()
		local h = humanoid()
		if infJump and h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
	end)

	local secTp = tabPlayer.CreateSection("Teleport", "right")
	local function playerNames()
		local t = {}
		for _, p in ipairs(Players:GetPlayers()) do
			table.insert(t, p.Name)
		end
		return t
	end
	local targetDd = secTp.AddDropdown("Jogador", "Escolha um jogador", playerNames(), player.Name, function(v) print("Alvo:", v) end)
	secTp.AddButton("Atualizar Lista", "Atualizar", function() targetDd.Refresh(playerNames()) end)
	secTp.AddButton("Ir até o jogador", "Ir", function()
		local t = Players:FindFirstChild(targetDd.Get())
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local thrp = t and t.Character and t.Character:FindFirstChild("HumanoidRootPart")
		if hrp and thrp then hrp.CFrame = thrp.CFrame * CFrame.new(0, 0, 3) end
	end)

	-- Servidor (campo de texto + botões)
	local tabServer = createTab("Server")

	local secJob = tabServer.CreateSection("Job Id", "left")
	local jobId = ""
	secJob.AddInput("Job Id", "Cole o Job Id do servidor", "", "Job Id...", function(v) jobId = v end)
	secJob.AddButton("Entrar no Job Id", "Join", function()
		if jobId ~= "" then
			pcall(TeleportService.TeleportToPlaceInstance, TeleportService, game.PlaceId, jobId, player)
		end
	end)
	secJob.AddButton("Copiar Job Id atual", "Copiar", function()
		if typeof(setclipboard) == "function" then setclipboard(game.JobId) end
	end)

	local secRejoin = tabServer.CreateSection("Servidor", "right")
	secRejoin.AddButton("Rejoin Server", "Reentrar", function()
		pcall(TeleportService.TeleportToPlaceInstance, TeleportService, game.PlaceId, game.JobId, player)
	end)

	-- Visual
	local tabVisual = createTab("Visual")

	local secAtm = tabVisual.CreateSection("Atmosphere", "left")
	secAtm.AddToggle("Remove Fog", "Remove neblina", false, function(v)
		Lighting.FogEnd = v and 1e6 or 1000
	end)
	secAtm.AddSlider("Brightness", 0, 5, Lighting.Brightness, function(v) Lighting.Brightness = v end, 1)
	secAtm.AddSlider("Hora do dia", 0, 24, 14, function(v) Lighting.ClockTime = v end)

	local secCam = tabVisual.CreateSection("Camera", "right")
	secCam.AddSlider("Field of View", 40, 120, 70, function(v)
		if workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView = v end
	end)

	-- Status (atualiza ao vivo)
	local tabStatus = createTab("Status")

	local secServer = tabStatus.CreateSection("Server Stats", "left")
	secServer.AddStatus("Place Id", game.PlaceId)
	local stPlayers = secServer.AddStatus("Players", "--")
	local stSession = secServer.AddStatus("Session", "--")
	local stAge = secServer.AddStatus("Server Age", "--")

	local secLocal = tabStatus.CreateSection("Local Stats", "right")
	secLocal.AddStatus("User", player.Name)
	secLocal.AddStatus("Account Age", player.AccountAge .. " dias")
	local stHealth = secLocal.AddStatus("Health", "--")

	task.spawn(function()
		local startT = os.clock()
		while screenGui.Parent do
			stPlayers.Set(#Players:GetPlayers() .. "/" .. Players.MaxPlayers)
			stSession.Set(fmtTime(os.clock() - startT))
			stAge.Set(fmtTime(workspace.DistributedGameTime))
			local h = humanoid()
			stHealth.Set(h and (math.floor(h.Health) .. "/" .. math.floor(h.MaxHealth)) or "--")
			task.wait(1)
		end
	end)

	-- Credits (Discord + botões)
	local tabCredits = createTab("Credits")

	local secInfo = tabCredits.CreateSection("Sobre", "left")
	secInfo.AddLabel("Owner/Dev:", "@blacknight_nshw")
	secInfo.AddDiscord("Batman Hub | Community", "Join our discord community to receive information about the next update", "https://discord.gg/SsBqcQTfaa")

	local secMisc = tabCredits.CreateSection("Misc", "right")
	secMisc.AddButton("Destroy GUI", "Fechar", function() screenGui:Destroy() end)
end

-- UI Scale (Small 0.8 / Normal 1 / Big 1.2): multiplica a escala automatica, sem passar da tela
local function setUIScale(mult)
	uiMult = tonumber(mult) or 1
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	if uiMult == 1 then
		userScale = nil
	else
		local fit = math.min((vp.X - 12) / BASE_W, (vp.Y - 12) / BASE_H)
		userScale = math.clamp(math.min(calcResponsiveScale() * uiMult, fit), MIN_SCALE, MAX_SCALE)
	end
	main.Size = UDim2.fromOffset(BASE_W, BASE_H)
	main.Position = UDim2.new(0.5, 0, 0.5, 0)
	applyResponsiveScale()
end

return {
	CreateTab = createTab,
	SetUIScale = setUIScale,
	Destroy = function()
		screenGui:Destroy()
	end,
}

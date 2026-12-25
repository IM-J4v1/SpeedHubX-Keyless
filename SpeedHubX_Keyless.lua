-- language: Lua, file: SpeedHubX_Keyless.lua, target: Roblox Fisch (mobile + PC executors)
-- fixes: compact mobile viewport size, auto-stacking accordion layout via UIListLayout,
-- touch drag header, minimize to floating SHX bubble.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LP = Players.LocalPlayer

-- ===== config surface =====
local cfg = {
    autoFish     = false,
    autoReel     = false,
    autoSell     = false,
    autoCast     = false,
    autoShake    = false,
    autoWebhook  = false,
    webhookUrl   = "",
    speed        = 16,
    speedOn      = false,
    sellInterval = 2,
    castDelay    = 0.6,
    shakeDelay   = 0.18,
    reelDelay    = 0.25,
    teleportPos  = Vector3.new(0, 50, 0),
}

local state = {
    fishing = false,
    lastSell = 0,
    activeTab = "Main",
}

-- ===== probes / actions =====
local function findRod()
    local char = LP.Character
    local bp = LP:FindFirstChild("Backpack")
    for _, c in ipairs({ char, bp }) do
        if c then
            for _, t in ipairs(c:GetChildren()) do
                if t:IsA("Tool") and (t.Name:lower():find("rod") or t:FindFirstChild("Rod") or t:FindFirstChild("FishingRod")) then
                    return t
                end
            end
        end
    end
    return nil
end

local function findRemotes()
    local out = {}
    for _, d in ipairs(game:GetDescendants()) do
        if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
            local n = d.Name:lower()
            if n:find("cast") or n:find("fish") or n:find("reel") or n:find("sell") or n:find("shake") then
                out[#out+1] = { obj = d, kind = d:IsA("RemoteEvent") and "event" or "func", name = n }
            end
        end
    end
    return out
end

local remotes = findRemotes()

local function fire(pattern)
    for _, r in ipairs(remotes) do
        if r.name:find(pattern) then
            if r.kind == "event" then pcall(function() r.obj:FireServer() end)
            else pcall(function() r.obj:InvokeServer() end) end
            return true
        end
    end
    return false
end

local function equipRod()
    local rod = findRod()
    if rod and rod.Parent ~= LP.Character then
        pcall(function() rod.Parent = LP.Character end)
    end
    return rod
end

local function cast()
    local rod = equipRod()
    if rod then
        for _, m in ipairs({"Cast", "cast", "StartFishing", "castRod"}) do
            local fn = rod[m]
            if type(fn) == "function" then pcall(fn, rod); return true end
        end
    end
    if fire("cast") or fire("fish") then return true end
    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
    task.wait(0.05)
    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
    return true
end

local function shake()
    if fire("shake") then return true end
    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
    task.wait(0.05)
    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
    return true
end

local function reel()
    if fire("reel") then return true end
    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
    task.wait(cfg.reelDelay)
    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
    return true
end

local function sellAll()
    if fire("sell") then return true end
    for _, r in ipairs(remotes) do
        if r.name:find("sell") and r.kind == "func" then
            pcall(function() r.obj:InvokeServer("All") end)
            return true
        end
    end
    return false
end

local function teleportTo(pos)
    local char = LP.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then hrp.CFrame = CFrame.new(pos or cfg.teleportPos) end
end

local function fireWebhook(text)
    if not cfg.webhookUrl or cfg.webhookUrl == "" then return end
    pcall(function()
        local req = (syn and syn.request) or (http and http.request) or http_request or request
        if req then
            req({
                Url = cfg.webhookUrl,
                Method = "POST",
                Headers = { ["Content-Type"] = "application/json" },
                Body = game:GetService("HttpService"):JSONEncode({ content = text }),
            })
        end
    end)
end

-- ===== loops =====
local function fishTick()
    while cfg.autoFish do
        if not state.fishing then
            state.fishing = true
            cast()
            task.wait(cfg.castDelay)
            if cfg.autoShake then
                for _ = 1, 6 do
                    if not cfg.autoFish then break end
                    shake()
                    task.wait(cfg.shakeDelay)
                end
            end
            if cfg.autoReel then
                task.wait(cfg.reelDelay)
                reel()
            end
            task.wait(0.4)
            state.fishing = false
        else
            task.wait(0.1)
        end
    end
end

local function sellTick()
    while cfg.autoSell do
        local now = os.clock()
        if now - state.lastSell >= cfg.sellInterval then
            state.lastSell = now
            sellAll()
        end
        task.wait(0.25)
    end
end

local function speedTick()
    while cfg.speedOn do
        local char = LP.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = cfg.speed end
        task.wait(0.25)
    end
end

-- ===== UI palette =====
local C = {
    bg          = Color3.fromRGB(22, 16, 18),
    panel       = Color3.fromRGB(32, 23, 26),
    item        = Color3.fromRGB(44, 32, 36),
    itemHover   = Color3.fromRGB(62, 44, 50),
    header      = Color3.fromRGB(28, 18, 21),
    accent      = Color3.fromRGB(140, 24, 32),
    accentBright= Color3.fromRGB(185, 36, 46),
    text        = Color3.fromRGB(235, 228, 230),
    textDim     = Color3.fromRGB(165, 152, 156),
    border      = Color3.fromRGB(58, 42, 48),
}

local TABS = {
    { id = "Main",          icon = "🏠" },
    { id = "Automatically", icon = "▶" },
    { id = "Inventory",     icon = "🎒" },
    { id = "Shop",          icon = "🛒" },
    { id = "Teleport",      icon = "📍" },
    { id = "Webhook",       icon = "🔗" },
    { id = "Miscellaneous", icon = "⚙" },
}

local MENU = {
    Main = {
        { name = "Config",         items = { "Save Config", "Load Config", "Reset Defaults" } },
        { name = "Farming Fish",   items = { "Auto Fish", "Auto Cast", "Auto Shake", "Auto Reel" } },
        { name = "Farming Spear",  items = { "Auto Spear", "Auto Aim" } },
        { name = "Farming Zones",  items = { "Auto Zones", "Safe Zone Only" } },
        { name = "Farming Event",  items = { "Auto Event Fish", "Skip Cutscenes" } },
        { name = "Farming Nuke",   items = { "Auto Nuke", "Auto Sell Fish" } },
        { name = "Treasure Hunt",  items = { "Auto Hunt", "Auto Dig" } },
        { name = "Sunken Treasure",items = { "Auto Sunken", "Teleport Chest" } },
    },
    Automatically = {
        { name = "Automation",     items = { "Auto Sell", "Auto Equip Best Rod" } },
    },
    Inventory = {
        { name = "Inventory",      items = { "Auto Sell All", "Sort Inventory" } },
    },
    Shop = {
        { name = "Shop",           items = { "Auto Buy Bait", "Auto Buy Rod" } },
    },
    Teleport = {
        { name = "Locations",      items = { "Teleport to Water", "Teleport to Shop", "Custom Position" } },
    },
    Webhook = {
        { name = "Webhook",        items = { "Toggle Webhook", "Set URL" } },
    },
    Miscellaneous = {
        { name = "Movement",       items = { "Speed Hack", "Set WalkSpeed" } },
    },
}

-- ===== build UI =====
local function buildUI()
    local gui = Instance.new("ScreenGui")
    gui.Name = "SHX_Keyless_UI"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = LP:WaitForChild("PlayerGui")

    -- floating minimize bubble
    local bubble = Instance.new("TextButton")
    bubble.Name = "SHX_Minimized"
    bubble.Size = UDim2.new(0, 42, 0, 42)
    bubble.Position = UDim2.new(0, 14, 0, 120)
    bubble.BackgroundColor3 = C.accent
    bubble.BorderSizePixel = 0
    bubble.Text = "SHX"
    bubble.TextColor3 = C.text
    bubble.Font = Enum.Font.GothamBold
    bubble.TextSize = 11
    bubble.Visible = false
    bubble.Parent = gui
    Instance.new("UICorner", bubble).CornerRadius = UDim.new(0, 10)

    -- main window — scaled down for mobile (380x290 instead of 520x360)
    local win = Instance.new("Frame")
    win.Name = "Window"
    win.Size = UDim2.new(0, 380, 0, 290)
    win.Position = UDim2.new(0.5, -190, 0.5, -145)
    win.BackgroundColor3 = C.bg
    win.BorderColor3 = C.border
    win.BorderSizePixel = 1
    win.Parent = gui
    Instance.new("UICorner", win).CornerRadius = UDim.new(0, 7)

    -- top bar (draggable)
    local top = Instance.new("Frame")
    top.Name = "TopBar"
    top.Size = UDim2.new(1, 0, 0, 26)
    top.BackgroundColor3 = C.header
    top.BorderSizePixel = 0
    top.Parent = win

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -52, 1, 0)
    title.Position = UDim2.new(0, 8, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "Speed Hub X | v5.3.5 | Keyless"
    title.TextColor3 = Color3.fromRGB(200, 55, 65)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 11
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = top

    local minBtn = Instance.new("TextButton")
    minBtn.Size = UDim2.new(0, 24, 1, 0)
    minBtn.Position = UDim2.new(1, -48, 0, 0)
    minBtn.BackgroundTransparency = 1
    minBtn.Text = "−"
    minBtn.TextColor3 = C.text
    minBtn.Font = Enum.Font.GothamBold
    minBtn.TextSize = 16
    minBtn.Parent = top

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 24, 1, 0)
    closeBtn.Position = UDim2.new(1, -24, 0, 0)
    closeBtn.BackgroundTransparency = 1
    closeBtn.Text = "X"
    closeBtn.TextColor3 = C.text
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 12
    closeBtn.Parent = top

    -- body split
    local sidebar = Instance.new("Frame")
    sidebar.Size = UDim2.new(0, 100, 1, -26)
    sidebar.Position = UDim2.new(0, 0, 0, 26)
    sidebar.BackgroundColor3 = C.panel
    sidebar.BorderSizePixel = 0
    sidebar.Parent = win

    local pageTitle = Instance.new("TextLabel")
    pageTitle.Size = UDim2.new(1, -108, 0, 24)
    pageTitle.Position = UDim2.new(0, 108, 0, 28)
    pageTitle.BackgroundTransparency = 1
    pageTitle.Text = "| Main"
    pageTitle.TextColor3 = C.text
    pageTitle.Font = Enum.Font.GothamBold
    pageTitle.TextSize = 15
    pageTitle.TextXAlignment = Enum.TextXAlignment.Left
    pageTitle.Parent = win

    -- search bar top of sidebar
    local search = Instance.new("TextBox")
    search.Size = UDim2.new(1, -10, 0, 22)
    search.Position = UDim2.new(0, 5, 0, 5)
    search.BackgroundColor3 = C.accent
    search.BorderSizePixel = 0
    search.PlaceholderText = "🔍 Search"
    search.PlaceholderColor3 = C.textDim
    search.Text = ""
    search.TextColor3 = C.text
    search.Font = Enum.Font.Gotham
    search.TextSize = 10
    search.Parent = sidebar
    Instance.new("UICorner", search).CornerRadius = UDim.new(0, 5)

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, 0, 1, -32)
    scroll.Position = UDim2.new(0, 0, 0, 32)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 3
    scroll.ScrollBarImageColor3 = C.accent
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Parent = sidebar

    local sideLayout = Instance.new("UIListLayout")
    sideLayout.Padding = UDim.new(0, 4)
    sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
    sideLayout.Parent = scroll

    -- right content scrolling pane
    local contentPane = Instance.new("ScrollingFrame")
    contentPane.Name = "ContentPane"
    contentPane.Size = UDim2.new(1, -108, 1, -60)
    contentPane.Position = UDim2.new(0, 104, 0, 56)
    contentPane.BackgroundTransparency = 1
    contentPane.BorderSizePixel = 0
    contentPane.ScrollBarThickness = 3
    contentPane.ScrollBarImageColor3 = C.accent
    contentPane.CanvasSize = UDim2.new(0, 0, 0, 0)
    contentPane.AutomaticCanvasSize = Enum.AutomaticSize.Y
    contentPane.Parent = win

    -- THE FIX: UIListLayout stacks accordion frames automatically.
    -- Opening a body grows its frame; UIListLayout pushes every sibling below it down.
    local contentLayout = Instance.new("UIListLayout")
    contentLayout.Padding = UDim.new(0, 4)
    contentLayout.SortOrder = Enum.SortOrder.LayoutOrder
    contentLayout.Parent = contentPane

    local tabButtons = {}

    local function wireSubAction(sub, btn)
        if sub == "Auto Fish" then
            cfg.autoFish = not cfg.autoFish
            if cfg.autoFish then task.spawn(fishTick) end
        elseif sub == "Auto Cast" then
            cfg.autoCast = not cfg.autoCast
        elseif sub == "Auto Shake" then
            cfg.autoShake = not cfg.autoShake
        elseif sub == "Auto Reel" then
            cfg.autoReel = not cfg.autoReel
        elseif sub == "Auto Sell" or sub == "Auto Sell Fish" or sub == "Auto Sell All" then
            cfg.autoSell = not cfg.autoSell
            if cfg.autoSell then task.spawn(sellTick) end
        elseif sub == "Teleport to Water" then
            teleportTo(cfg.teleportPos)
        elseif sub == "Toggle Webhook" then
            cfg.autoWebhook = not cfg.autoWebhook
            fireWebhook(cfg.autoWebhook and "Webhook enabled" or "Webhook disabled")
        elseif sub == "Speed Hack" then
            cfg.speedOn = not cfg.speedOn
            if cfg.speedOn then task.spawn(speedTick) end
        end
        btn.Text = sub .. (btn.Text:find(" ✓") and "" or " ✓")
    end

    local function renderContent(tabId)
        pageTitle.Text = "| " .. tabId
        for _, child in ipairs(contentPane:GetChildren()) do
            if not child:IsA("UIListLayout") then child:Destroy() end
        end

        local entries = MENU[tabId] or {}

        for i, entry in ipairs(entries) do
            -- wrapper frame holds header + collapsible body, sized automatically by layout
            local wrapper = Instance.new("Frame")
            wrapper.Name = "Acc_" .. i
            wrapper.Size = UDim2.new(1, -8, 0, 30) -- grows when body opens (AutomaticSize Y)
            wrapper.AutomaticSize = Enum.AutomaticSize.Y
            wrapper.BackgroundTransparency = 1
            wrapper.LayoutOrder = i
            wrapper.Parent = contentPane

            local wrapLayout = Instance.new("UIListLayout")
            wrapLayout.Padding = UDim.new(0, 2)
            wrapLayout.SortOrder = Enum.SortOrder.LayoutOrder
            wrapLayout.Parent = wrapper

            local headerBtn = Instance.new("TextButton")
            headerBtn.Size = UDim2.new(1, 0, 0, 28)
            headerBtn.BackgroundColor3 = C.item
            headerBtn.BorderSizePixel = 0
            headerBtn.Text = entry.name
            headerBtn.TextColor3 = C.text
            headerBtn.Font = Enum.Font.GothamBold
            headerBtn.TextSize = 11
            headerBtn.TextXAlignment = Enum.TextXAlignment.Left
            headerBtn.LayoutOrder = 1
            headerBtn.Parent = wrapper
            Instance.new("UICorner", headerBtn).CornerRadius = UDim.new(0, 5)
            local pad = Instance.new("UIPadding", headerBtn)
            pad.PaddingLeft = UDim.new(0, 8)

            local arrow = Instance.new("TextLabel")
            arrow.Size = UDim2.new(0, 20, 1, 0)
            arrow.Position = UDim2.new(1, -22, 0, 0)
            arrow.BackgroundTransparency = 1
            arrow.Text = ">"
            arrow.TextColor3 = C.text
            arrow.Font = Enum.Font.GothamBold
            arrow.TextSize = 12
            arrow.Parent = headerBtn

            local body = Instance.new("Frame")
            body.Name = "Body"
            body.Size = UDim2.new(1, 0, 0, 0)
            body.AutomaticSize = Enum.AutomaticSize.Y
            body.BackgroundColor3 = C.panel
            body.BorderSizePixel = 0
            body.Visible = false
            body.LayoutOrder = 2
            body.Parent = wrapper
            Instance.new("UICorner", body).CornerRadius = UDim.new(0, 5)

            local bodyLayout = Instance.new("UIListLayout")
            bodyLayout.Padding = UDim.new(0, 3)
            bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
            bodyLayout.Parent = body

            local bodyPad = Instance.new("UIPadding", body)
            bodyPad.PaddingTop = UDim.new(0, 4)
            bodyPad.PaddingBottom = UDim.new(0, 4)
            bodyPad.PaddingLeft = UDim.new(0, 4)
            bodyPad.PaddingRight = UDim.new(0, 4)

            for j, sub in ipairs(entry.items) do
                local subBtn = Instance.new("TextButton")
                subBtn.Size = UDim2.new(1, 0, 0, 24)
                subBtn.BackgroundColor3 = C.itemHover
                subBtn.BorderSizePixel = 0
                subBtn.Text = sub
                subBtn.TextColor3 = C.text
                subBtn.Font = Enum.Font.Gotham
                subBtn.TextSize = 10
                subBtn.LayoutOrder = j
                subBtn.Parent = body
                Instance.new("UICorner", subBtn).CornerRadius = UDim.new(0, 4)

                subBtn.MouseButton1Click:Connect(function()
                    wireSubAction(sub, subBtn)
                end)
            end

            -- THE FIX: toggling only sets Visible. AutomaticSize + UIListLayout handle
            -- all y-positioning — no manual offset math, siblings push down automatically.
            headerBtn.MouseButton1Click:Connect(function()
                body.Visible = not body.Visible
                arrow.Text = body.Visible and "v" or ">"
            end)
        end
    end

    -- build sidebar tabs
    for i, tab in ipairs(TABS) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -10, 0, 28)
        b.BackgroundColor3 = C.item
        b.BorderSizePixel = 0
        b.Text = " " .. tab.icon .. " | " .. tab.id
        b.TextColor3 = C.text
        b.Font = Enum.Font.GothamBold
        b.TextSize = 11
        b.TextXAlignment = Enum.TextXAlignment.Left
        b.LayoutOrder = i
        b.Parent = scroll
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)

        tabButtons[tab.id] = b
        b.MouseButton1Click:Connect(function()
            for id, btn in pairs(tabButtons) do
                btn.BackgroundColor3 = (id == tab.id) and C.accent or C.item
            end
            state.activeTab = tab.id
            renderContent(tab.id)
        end)
    end

    tabButtons["Main"].BackgroundColor3 = C.accent
    renderContent("Main")

    -- drag window via top bar
    local dragging, dragStart, startPos = false, nil, nil
    top.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = win.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)

    -- drag bubble
    local bDrag, bStart, bPos = false, nil, nil
    bubble.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            bDrag = true
            bStart = input.Position
            bPos = bubble.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then bDrag = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if bDrag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - bStart
            bubble.Position = UDim2.new(bPos.X.Scale, bPos.X.Offset + delta.X, bPos.Y.Scale, bPos.Y.Offset + delta.Y)
        end
    end)

    -- minimize / restore
    minBtn.MouseButton1Click:Connect(function()
        win.Visible = false
        bubble.Visible = true
    end)
    bubble.MouseButton1Click:Connect(function()
        win.Visible = true
        bubble.Visible = false
    end)
    closeBtn.MouseButton1Click:Connect(function()
        gui:Destroy()
    end)

    return gui
end

buildUI()

task.spawn(function()
    while true do
        task.wait(5)
        remotes = findRemotes()
    end
end)

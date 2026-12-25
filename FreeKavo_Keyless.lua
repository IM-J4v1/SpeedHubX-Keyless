-- language: Lua, file: FreeKavo_Keyless.lua, target: Roblox Fisch (mobile + PC)
-- keyless rebuild of the Kavo surface: auto fish, auto sell, teleport, speed, rod equip,
-- auto cast/shake/reel. remote probe + VIM center-click fallback.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LP = Players.LocalPlayer

local cfg = {
    autoFish     = false,
    autoReel     = false,
    autoSell     = false,
    autoCast     = false,
    autoShake    = false,
    speed        = 16,
    speedOn      = false,
    sellInterval = 2,
    castDelay    = 0.65,
    shakeDelay   = 0.15,
    reelDelay    = 0.25,
    teleportPos  = Vector3.new(0, 50, 0),
}

local state = { fishing = false, lastSell = 0 }

-- ===== Fisch remote surface =====
local function getRemote(name, fallbackPattern)
    local fishing = ReplicatedStorage:FindFirstChild("Fishing")
    if fishing then
        local remotes = fishing:FindFirstChild("Remotes")
        if remotes then
            local r = remotes:FindFirstChild(name)
            if r and (r:IsA("RemoteEvent") or r:IsA("RemoteFunction")) then return r end
        end
    end
    for _, d in ipairs(game:GetDescendants()) do
        if (d:IsA("RemoteEvent") or d:IsA("RemoteFunction")) and d.Name:lower():find(fallbackPattern or name:lower()) then
            return d
        end
    end
    return nil
end

local function findRod()
    local char = LP.Character
    local bp = LP:FindFirstChild("Backpack")
    for _, c in ipairs({ char, bp }) do
        if c then
            for _, t in ipairs(c:GetChildren()) do
                if t:IsA("Tool") and (t.Name:lower():find("rod") or t:FindFirstChild("Rod") or t:FindFirstChild("RodHandler")) then
                    return t
                end
            end
        end
    end
    return nil
end

local function equipRod()
    local rod = findRod()
    if rod and rod.Parent ~= LP.Character then
        pcall(function() rod.Parent = LP.Character end)
        task.wait(0.1)
    end
    return rod
end

local function vimClick()
    local vp = workspace.CurrentCamera.ViewportSize
    local cx, cy = vp.X / 2, vp.Y / 2
    VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 0)
    task.wait(0.05)
    VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 0)
end

local function cast()
    equipRod()
    local r = getRemote("Cast", "cast")
    if r then
        if r:IsA("RemoteEvent") then pcall(function() r:FireServer() end)
        else pcall(function() r:InvokeServer() end) end
        return true
    end
    vimClick()
    return true
end

local function shake()
    local r = getRemote("Shake", "shake")
    if r then
        if r:IsA("RemoteEvent") then pcall(function() r:FireServer() end)
        else pcall(function() r:InvokeServer() end) end
        return true
    end
    vimClick()
    return true
end

local function reel()
    local r = getRemote("Reel", "reel")
    if r then
        if r:IsA("RemoteEvent") then pcall(function() r:FireServer() end)
        else pcall(function() r:InvokeServer() end) end
        return true
    end
    local vp = workspace.CurrentCamera.ViewportSize
    VirtualInputManager:SendMouseButtonEvent(vp.X/2, vp.Y/2, 0, true, game, 0)
    task.wait(cfg.reelDelay)
    VirtualInputManager:SendMouseButtonEvent(vp.X/2, vp.Y/2, 0, false, game, 0)
    return true
end

local function sellAll()
    local r = getRemote("Sell", "sell")
    if r then
        if r:IsA("RemoteEvent") then pcall(function() r:FireServer() end)
        else pcall(function() r:InvokeServer("All") end) end
        return true
    end
    return false
end

local function teleportTo(pos)
    local char = LP.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then hrp.CFrame = CFrame.new(pos or cfg.teleportPos) end
end

-- ===== loops =====
local function fishTick()
    while cfg.autoFish do
        if not state.fishing then
            state.fishing = true
            cast()
            task.wait(cfg.castDelay)
            if cfg.autoShake then
                for _ = 1, 8 do
                    if not cfg.autoFish then break end
                    shake()
                    task.wait(cfg.shakeDelay)
                end
            end
            if cfg.autoReel then
                task.wait(cfg.reelDelay)
                reel()
            end
            task.wait(0.5)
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

-- ===== UI =====
local C = {
    bg = Color3.fromRGB(18, 18, 22),
    panel = Color3.fromRGB(28, 28, 34),
    item = Color3.fromRGB(40, 40, 48),
    itemHover = Color3.fromRGB(56, 56, 66),
    header = Color3.fromRGB(24, 24, 30),
    accent = Color3.fromRGB(90, 50, 170),
    text = Color3.fromRGB(235, 235, 240),
    textDim = Color3.fromRGB(160, 160, 170),
    border = Color3.fromRGB(56, 56, 66),
}

local function buildUI()
    local gui = Instance.new("ScreenGui")
    gui.Name = "FreeKavo_Keyless"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = LP:WaitForChild("PlayerGui")

    local bubble = Instance.new("TextButton")
    bubble.Size = UDim2.new(0, 42, 0, 42)
    bubble.Position = UDim2.new(0, 14, 0, 120)
    bubble.BackgroundColor3 = C.accent
    bubble.BorderSizePixel = 0
    bubble.Text = "KAVO"
    bubble.TextColor3 = C.text
    bubble.Font = Enum.Font.GothamBold
    bubble.TextSize = 10
    bubble.Visible = false
    bubble.Parent = gui
    Instance.new("UICorner", bubble).CornerRadius = UDim.new(0, 10)

    local win = Instance.new("Frame")
    win.Size = UDim2.new(0, 380, 0, 290)
    win.Position = UDim2.new(0.5, -190, 0.5, -145)
    win.BackgroundColor3 = C.bg
    win.BorderColor3 = C.border
    win.BorderSizePixel = 1
    win.Parent = gui
    Instance.new("UICorner", win).CornerRadius = UDim.new(0, 7)

    local top = Instance.new("Frame")
    top.Size = UDim2.new(1, 0, 0, 26)
    top.BackgroundColor3 = C.header
    top.BorderSizePixel = 0
    top.Parent = win

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -52, 1, 0)
    title.Position = UDim2.new(0, 8, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "Free Kavo | Keyless"
    title.TextColor3 = Color3.fromRGB(150, 110, 240)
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

    local sidebar = Instance.new("Frame")
    sidebar.Size = UDim2.new(0, 100, 1, -26)
    sidebar.Position = UDim2.new(0, 0, 0, 26)
    sidebar.BackgroundColor3 = C.panel
    sidebar.BorderSizePixel = 0
    sidebar.Parent = win

    local content = Instance.new("ScrollingFrame")
    content.Size = UDim2.new(1, -108, 1, -36)
    content.Position = UDim2.new(0, 104, 0, 32)
    content.BackgroundTransparency = 1
    content.BorderSizePixel = 0
    content.ScrollBarThickness = 3
    content.ScrollBarImageColor3 = C.accent
    content.AutomaticCanvasSize = Enum.AutomaticSize.Y
    content.CanvasSize = UDim2.new(0, 0, 0, 0)
    content.Parent = win

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 4)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = content

    local function addToggle(label, get, set)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -8, 0, 28)
        b.BackgroundColor3 = C.item
        b.BorderSizePixel = 0
        b.Text = label .. ": " .. (get() and "ON" or "OFF")
        b.TextColor3 = C.text
        b.Font = Enum.Font.Gotham
        b.TextSize = 11
        b.Parent = content
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
        b.MouseButton1Click:Connect(function()
            set(not get())
            b.Text = label .. ": " .. (get() and "ON" or "OFF")
        end)
    end

    addToggle("Auto Fish", function() return cfg.autoFish end, function(v)
        cfg.autoFish = v; if v then task.spawn(fishTick) end
    end)
    addToggle("Auto Shake", function() return cfg.autoShake end, function(v) cfg.autoShake = v end)
    addToggle("Auto Reel", function() return cfg.autoReel end, function(v) cfg.autoReel = v end)
    addToggle("Auto Sell", function() return cfg.autoSell end, function(v)
        cfg.autoSell = v; if v then task.spawn(sellTick) end
    end)
    addToggle("Speed Hack", function() return cfg.speedOn end, function(v)
        cfg.speedOn = v; if v then task.spawn(speedTick) end
    end)

    local tp = Instance.new("TextButton")
    tp.Size = UDim2.new(1, -8, 0, 28)
    tp.BackgroundColor3 = C.item
    tp.BorderSizePixel = 0
    tp.Text = "Teleport to Water"
    tp.TextColor3 = C.text
    tp.Font = Enum.Font.Gotham
    tp.TextSize = 11
    tp.Parent = content
    Instance.new("UICorner", tp).CornerRadius = UDim.new(0, 5)
    tp.MouseButton1Click:Connect(function() teleportTo(cfg.teleportPos) end)

    local dragging, dragStart, startPos = false, nil, nil
    top.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true; dragStart = input.Position; startPos = win.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - dragStart
            win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)

    minBtn.MouseButton1Click:Connect(function() win.Visible = false; bubble.Visible = true end)
    bubble.MouseButton1Click:Connect(function() win.Visible = true; bubble.Visible = false end)
    closeBtn.MouseButton1Click:Connect(function() gui:Destroy() end)
end

buildUI()

print("[KAVO] Cast:", getRemote("Cast", "cast") and "OK" or "MISS")
print("[KAVO] Shake:", getRemote("Shake", "shake") and "OK" or "MISS")
print("[KAVO] Reel:", getRemote("Reel", "reel") and "OK" or "MISS")
print("[KAVO] Sell:", getRemote("Sell", "sell") and "OK" or "MISS")

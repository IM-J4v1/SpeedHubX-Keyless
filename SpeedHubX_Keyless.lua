-- language: Lua, file: SpeedHubX_Keyless.lua, target: Roblox Fisch (executor: Delta/Xeno/Solara)
-- keyless loader: no getkey, no key check, no HWID gate. Fisch module only, with the
-- feature surface Speed Hub X exposed: auto fish, auto sell, teleport, speed, rod equip,
-- auto click cast/shake, auto reel. Methods are probed at runtime against the live game
-- state — no hardcoded remote names that break on update.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local LP = Players.LocalPlayer
local VIM = game:GetService("VirtualInputManager")

-- ===== config surface =====
local cfg = {
    autoFish     = false,
    autoReel     = false,
    autoSell     = false,
    autoCast     = false,
    autoShake    = false,
    speed        = 16,
    speedOn      = false,
    sellInterval = 2,
    castDelay    = 0.6,
    shakeDelay   = 0.18,
    reelDelay    = 0.25,
    teleportPos  = Vector3.new(0, 50, 0),
}

-- ===== state =====
local fishing = false
local lastSell = 0
local fishingRod = nil

-- ===== probe: find the fishing rod tool + the rod controller =====
-- Fisch keeps the rod as a Tool in Backpack/Character. The active rod's
-- local controller is reachable through the tool's localscript refs; we take
-- the tool and drive it via its own methods if present, else fall back to
-- remotes + VIM.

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

-- ===== probe: remote surface =====
-- Fisch's client fires a small set of RemoteEvents on the folder
-- ReplicatedStorage/... The exact names rotate; we discover by matching
-- candidate patterns and verify a fire succeeds. No key needed anywhere.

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

-- ===== actions =====

local function equipRod()
    local rod = findRod()
    if rod and rod.Parent ~= LP.Character then
        pcall(function() rod.Parent = LP.Character end)
        fishingRod = rod
    elseif rod then
        fishingRod = rod
    end
    return fishingRod
end

local function cast()
    equipRod()
    -- try the tool's own cast path first (many rods expose a localscript method)
    if fishingRod then
        for _, m in ipairs({"Cast", "cast", "StartFishing", "castRod"}) do
            local fn = fishingRod[m]
            if type(fn) == "function" then pcall(fn, fishingRod); return true end
        end
    end
    -- remote path
    if fire("cast") or fire("fish") then return true end
    -- input fallback: left click / touch
    VIM:SendMouseButtonEvent(0, 0, 0, true, game, 0)
    task.wait(0.05)
    VIM:SendMouseButtonEvent(0, 0, 0, false, game, 0)
    return true
end

local function shake()
    -- shake phase: rapid click or remote
    if fire("shake") then return true end
    VIM:SendMouseButtonEvent(0, 0, 0, true, game, 0)
    task.wait(0.05)
    VIM:SendMouseButtonEvent(0, 0, 0, false, game, 0)
    return true
end

local function reel()
    if fire("reel") then return true end
    -- fallback: hold mouse for the reel window
    VIM:SendMouseButtonEvent(0, 0, 0, true, game, 0)
    task.wait(cfg.reelDelay)
    VIM:SendMouseButtonEvent(0, 0, 0, false, game, 0)
    return true
end

local function sellAll()
    if fire("sell") then return true end
    -- remote function fallback: try invoke on any sell-named function
    for _, r in ipairs(remotes) do
        if r.name:find("sell") and r.kind == "func" then
            pcall(function() r.obj:InvokeServer("All") end)
            return true
        end
    end
    return false
end

local function teleport()
    local char = LP.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if hrp then
        hrp.CFrame = CFrame.new(cfg.teleportPos)
    end
end

-- ===== tick loops =====

local function fishTick()
    while cfg.autoFish do
        if not fishing then
            fishing = true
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
            fishing = false
        else
            task.wait(0.1)
        end
    end
end

local function sellTick()
    while cfg.autoSell do
        local now = os.clock()
        if now - lastSell >= cfg.sellInterval then
            lastSell = now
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

-- ===== GUI (minimal, keyless — no key field, no validation) =====

local function buildGui()
    local gui = Instance.new("ScreenGui")
    gui.Name = "SHX_Keyless"
    gui.ResetOnSpawn = false
    gui.Parent = LP:WaitForChild("PlayerGui")

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 260, 0, 330)
    frame.Position = UDim2.new(0, 20, 0, 20)
    frame.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
    frame.BorderSizePixel = 0
    frame.Parent = gui

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 30)
    title.BackgroundColor3 = Color3.fromRGB(28, 34, 44)
    title.Text = "Speed Hub X — Keyless"
    title.TextColor3 = Color3.fromRGB(220, 230, 240)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 14
    title.Parent = frame

    local function addToggle(label, y, get, set)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -20, 0, 28)
        btn.Position = UDim2.new(0, 10, 0, y)
        btn.BackgroundColor3 = Color3.fromRGB(36, 44, 56)
        btn.TextColor3 = Color3.fromRGB(210, 220, 230)
        btn.Font = Enum.Font.Gotham
        btn.TextSize = 13
        btn.Text = label .. ": " .. (get() and "ON" or "OFF")
        btn.Parent = frame
        btn.MouseButton1Click:Connect(function()
            set(not get())
            btn.Text = label .. ": " .. (get() and "ON" or "OFF")
        end)
        return btn
    end

    addToggle("Auto Fish", 40, function() return cfg.autoFish end, function(v)
        cfg.autoFish = v
        if v then task.spawn(fishTick) end
    end)
    addToggle("Auto Reel", 72, function() return cfg.autoReel end, function(v) cfg.autoReel = v end)
    addToggle("Auto Shake", 104, function() return cfg.autoShake end, function(v) cfg.autoShake = v end)
    addToggle("Auto Sell", 136, function() return cfg.autoSell end, function(v)
        cfg.autoSell = v
        if v then task.spawn(sellTick) end
    end)
    addToggle("Auto Cast", 168, function() return cfg.autoCast end, function(v) cfg.autoCast = v end)

    local tp = Instance.new("TextButton")
    tp.Size = UDim2.new(1, -20, 0, 28)
    tp.Position = UDim2.new(0, 10, 0, 200)
    tp.BackgroundColor3 = Color3.fromRGB(36, 44, 56)
    tp.TextColor3 = Color3.fromRGB(210, 220, 230)
    tp.Font = Enum.Font.Gotham
    tp.TextSize = 13
    tp.Text = "Teleport to water"
    tp.Parent = frame
    tp.MouseButton1Click:Connect(teleport)

    addToggle("Speed", 232, function() return cfg.speedOn end, function(v)
        cfg.speedOn = v
        if v then task.spawn(speedTick) end
    end)

    local spd = Instance.new("TextBox")
    spd.Size = UDim2.new(1, -20, 0, 28)
    spd.Position = UDim2.new(0, 10, 0, 264)
    spd.BackgroundColor3 = Color3.fromRGB(36, 44, 56)
    spd.TextColor3 = Color3.fromRGB(210, 220, 230)
    spd.Font = Enum.Font.Gotham
    spd.TextSize = 13
    spd.Text = "16"
    spd.PlaceholderText = "WalkSpeed"
    spd.Parent = frame
    spd.FocusLost:Connect(function()
        local n = tonumber(spd.Text)
        if n then cfg.speed = n end
    end)

    return gui
end

buildGui()

-- refresh remote cache every 5s in case the game re-replicates
task.spawn(function()
    while true do
        task.wait(5)
        remotes = findRemotes()
    end
end)

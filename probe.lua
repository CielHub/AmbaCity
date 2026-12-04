-- GrowCity Probe v2 -- memetakan struktur modul game untuk porting AmbaHub -> GrowCity.
-- Aman: tidak ada WaitForChild tanpa batas, semua require dibungkus pcall.
-- Hasil OTOMATIS DISALIN ke clipboard (tempel ke chat) + tampil sebagai panel di layar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local lines = {}
local function add(s) lines[#lines + 1] = s end
local function yn(b) return b and "ADA" or "TIDAK ADA" end

local function childNames(inst, limit)
    if not inst then return "-" end
    local names = {}
    for _, c in ipairs(inst:GetChildren()) do
        names[#names + 1] = c.Name .. "(" .. c.ClassName .. ")"
        if limit and #names >= limit then break end
    end
    return #names > 0 and table.concat(names, ", ") or "(kosong)"
end

add("== GROWCITY PROBE v2 ==")
local okExec, execName = pcall(function()
    return (identifyexecutor and identifyexecutor()) or "?"
end)
add("Executor: " .. (okExec and tostring(execName) or "?"))
add("PlaceId: " .. tostring(game.PlaceId) .. " | UserId: " .. tostring(LocalPlayer and LocalPlayer.UserId))

-- ReplicatedStorage
add("")
add("[ReplicatedStorage] " .. childNames(ReplicatedStorage, 40))
local Shared = ReplicatedStorage:FindFirstChild("Shared")
add("Shared: " .. yn(Shared))
if Shared then add("  isi Shared: " .. childNames(Shared, 40)) end

local function tryRequire(label, inst)
    if not inst then
        add(label .. ": modul tidak ada")
        return
    end
    local ok, res = pcall(require, inst)
    if ok then
        local extra = ""
        if type(res) == "table" then
            local n = 0
            for _ in pairs(res) do n += 1 end
            extra = " (" .. n .. " key)"
        end
        add(label .. ": OK, type=" .. type(res) .. extra)
    else
        add(label .. ": ERROR require: " .. tostring(res):sub(1, 80))
    end
end

if Shared then
    tryRequire("Shared.ItemDB", Shared:FindFirstChild("ItemDB"))
    tryRequire("Shared.Inventory", Shared:FindFirstChild("Inventory"))
    tryRequire("Shared.Net", Shared:FindFirstChild("Net"))
    tryRequire("Shared.Roles", Shared:FindFirstChild("Roles"))
    tryRequire("Shared.Sfx", Shared:FindFirstChild("Sfx"))
end

local WorldRemotes = ReplicatedStorage:FindFirstChild("WorldRemotes")
add("WorldRemotes: " .. yn(WorldRemotes))
if WorldRemotes then add("  isi: " .. childNames(WorldRemotes, 40)) end

-- PlayerGui
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
add("")
add("[PlayerGui] " .. childNames(PlayerGui, 40))
local GameGui = PlayerGui and PlayerGui:FindFirstChild("GameGui")
add("GameGui: " .. yn(GameGui))
if GameGui then add("  isi GameGui: " .. childNames(GameGui, 40)) end

-- WorldMenu module di mana pun
local wmFound = {}
local function hunt(root, tag)
    if not root then return end
    for _, d in ipairs(root:GetDescendants()) do
        if d.Name == "WorldMenu" and d:IsA("ModuleScript") then
            wmFound[#wmFound + 1] = tag .. ": " .. d:GetFullName()
        end
    end
end
hunt(PlayerGui, "PG")
hunt(ReplicatedStorage, "RS")
local ps = LocalPlayer and LocalPlayer:FindFirstChild("PlayerScripts")
hunt(ps, "PS")
add("WorldMenu module: " .. (#wmFound > 0 and table.concat(wmFound, " | ") or "TIDAK KETEMU"))

-- Loaded modules
add("")
if getloadedmodules then
    local okL, list = pcall(getloadedmodules)
    if okL and type(list) == "table" then
        local names = {}
        for _, m in ipairs(list) do names[#names + 1] = m.Name end
        table.sort(names)
        add("Loaded modules (" .. #names .. "):")
        local buf = {}
        for i, n in ipairs(names) do
            buf[#buf + 1] = n
            if i % 60 == 0 or i == #names then
                add("  " .. table.concat(buf, ", "))
                buf = {}
            end
        end
    else
        add("getloadedmodules: gagal")
    end
else
    add("getloadedmodules: tidak tersedia di executor ini")
end

-- Karakter
add("")
local char = LocalPlayer and LocalPlayer.Character
add("Character: " .. yn(char))
if char then
    add("  Humanoid: " .. yn(char:FindFirstChildOfClass("Humanoid"))
        .. " | HRP: " .. yn(char:FindFirstChild("HumanoidRootPart"))
        .. " | isi: " .. childNames(char, 20))
end

-- workspace
add("[workspace] " .. childNames(workspace, 30))

for _, s in ipairs(lines) do print(s) end

-- Salin output ke clipboard supaya user tinggal tempel ke chat.
local function copyText(t)
    local f = setclipboard or toclipboard
    if type(f) == "function" then return pcall(f, t) end
    return false
end
local copied = copyText(table.concat(lines, "\n"))
table.insert(lines, 2, copied
    and ">> OUTPUT SUDAH DISALIN: tempel (paste) ke chat Muse <<"
    or ">> SALIN OTOMATIS GAGAL: screenshot panel ini <<")
copyText(table.concat(lines, "\n"))

-- Panel GUI sederhana (tanpa library luar)
local gui = Instance.new("ScreenGui")
gui.Name = "GrowCityProbe"
gui.ResetOnSpawn = false
if PlayerGui then
    local old = PlayerGui:FindFirstChild("GrowCityProbe")
    if old then old:Destroy() end
end
local frame = Instance.new("ScrollingFrame")
frame.Size = UDim2.fromScale(0.92, 0.85)
frame.Position = UDim2.fromScale(0.04, 0.07)
frame.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
frame.BackgroundTransparency = 0.1
frame.BorderSizePixel = 0
frame.ScrollBarThickness = 6
frame.Parent = gui
local layout = Instance.new("UIListLayout")
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, 1)
layout.Parent = frame
for i, s in ipairs(lines) do
    local lb = Instance.new("TextLabel")
    lb.LayoutOrder = i
    lb.Size = UDim2.new(1, -8, 0, 15)
    lb.BackgroundTransparency = 1
    lb.TextColor3 = Color3.fromRGB(235, 235, 235)
    lb.TextXAlignment = Enum.TextXAlignment.Left
    lb.Font = Enum.Font.Code
    lb.TextSize = 13
    lb.Text = s
    lb.Parent = frame
end
layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    frame.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 10)
end)
frame.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 10)
local okGui = pcall(function() gui.Parent = PlayerGui end)
if not okGui then
    pcall(function() gui.Parent = game:GetService("CoreGui") end)
end

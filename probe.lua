-- GrowCity Probe v3 -- tes unduh + compile + jalankan growcity.lua sambil
-- menangkap errornya. Buat diagnosis: loadstring utama tidak bereaksi sama
-- sekali di Delta (bahkan label boot tidak muncul).
-- Panel tampil SEBELUM script utama dijalankan: kalau panel membeku di
-- "menjalankan...", berarti script utama menggantung (yield) di tengah.

local URL = "https://raw.githubusercontent.com/CielHub/AmbaCity/main/growcity.lua"

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")

local lines = {}
local function add(s) table.insert(lines, tostring(s)) end
add("== PROBE v3: TES LOAD GROWCITY ==")

-- Panel dibangun lebih dulu & diperbarui langsung, supaya tetap kelihatan
-- walaupun script utama error / menggantung.
local gui, listFrame
local function buildPanel()
    if not PlayerGui then return end
    local old = PlayerGui:FindFirstChild("GrowCityProbe")
    if old then old:Destroy() end
    gui = Instance.new("ScreenGui")
    gui.Name = "GrowCityProbe"
    gui.ResetOnSpawn = false
    local frame = Instance.new("ScrollingFrame")
    frame.Size = UDim2.new(0, 560, 0, 380)
    frame.Position = UDim2.new(0, 10, 0, 40)
    frame.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
    frame.BackgroundTransparency = 0.12
    frame.BorderSizePixel = 0
    frame.CanvasSize = UDim2.new(0, 0, 0, 0)
    frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    frame.ScrollBarThickness = 6
    frame.Parent = gui
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = frame
    listFrame = frame
    gui.Parent = PlayerGui
end

local function renderLines()
    if not listFrame then return end
    for _, c in ipairs(listFrame:GetChildren()) do
        if c:IsA("TextLabel") then c:Destroy() end
    end
    for i, s in ipairs(lines) do
        local lb = Instance.new("TextLabel")
        lb.Size = UDim2.new(1, -8, 0, 15)
        lb.BackgroundTransparency = 1
        lb.TextColor3 = Color3.fromRGB(220, 255, 220)
        lb.Font = Enum.Font.Code
        lb.TextSize = 13
        lb.TextXAlignment = Enum.TextXAlignment.Left
        lb.Text = s
        lb.LayoutOrder = i
        lb.Parent = listFrame
    end
end

local function copyText(t)
    local f = setclipboard or toclipboard
    if type(f) == "function" then return pcall(f, t) end
    return false
end

local function finish()
    for _, s in ipairs(lines) do print(s) end
    renderLines()
    copyText(table.concat(lines, "\n"))
end

buildPanel()
renderLines()

local okHttp, src = pcall(function() return game:HttpGet(URL) end)
if not okHttp then
    add("HttpGet: GAGAL: " .. tostring(src):sub(1, 140))
    finish()
    return
end
add("HttpGet: OK, " .. #src .. " byte (harusnya 522873)")
add("awal isi: " .. src:sub(1, 60):gsub("\n", " "))

local fn, lerr = loadstring(src)
if not fn then
    add("compile/loadstring: GAGAL: " .. tostring(lerr):sub(1, 200))
    finish()
    return
end
add("compile/loadstring: OK")

add("menjalankan growcity.lua... (panel membeku di sini = script menggantung)")
renderLines()
task.wait(0.5)

local okRun, rerr = pcall(fn)
if okRun then
    add("jalanin: SELESAI tanpa error")
else
    add("jalanin: ERROR: " .. tostring(rerr):sub(1, 220))
end
local G = (getgenv and getgenv()) or _G
add("boot stage terakhir: " .. tostring(G.__GrowCityBoot))
finish()

-- PROBE RESTART-1 : STRUKTUR (GrowCity, mulai dari nol)
-- READ-ONLY: probe ini TIDAK memanggil remote, TIDAK menggerakkan karakter,
-- TIDAK mengubah state game apa pun. Cuma membaca struktur & melapor.
-- Hasil: panel di layar (tombol SALIN) + print console + clipboard otomatis.
-- Jalankan SEKALI, di dalam world (jangan di lobby/menu luar world).

local P = { lines = {} }

local function add(s)
    s = tostring(s)
    P.lines[#P.lines + 1] = s
    print("[GCPROBE] " .. s)
end

local function full(inst)
    local ok, r = pcall(function() return inst:GetFullName() end)
    if ok then return r end
    return inst.Name
end

local function listKids(inst, limit)
    if not inst then add("  (tidak ada)"); return end
    local kids = inst:GetChildren()
    if #kids == 0 then add("  (kosong)"); return end
    limit = limit or 80
    for i, c in ipairs(kids) do
        if i > limit then add("  ... +" .. tostring(#kids - limit) .. " lagi (dipotong)"); break end
        add("  - " .. c.Name .. " [" .. c.ClassName .. "]")
    end
end

local function keysOf(t, limit)
    if type(t) ~= "table" then return "(" .. type(t) .. ")" end
    local ks = {}
    for k in pairs(t) do ks[#ks + 1] = tostring(k) end
    table.sort(ks)
    local n = #ks
    limit = limit or 40
    local out = {}
    for i = 1, math.min(n, limit) do out[#out + 1] = ks[i] end
    local s = "keys=" .. tostring(n) .. ": " .. table.concat(out, ", ")
    if n > limit then s = s .. ", ... (dipotong)" end
    return s
end

--------------------------------------------------------------------
add("=== PROBE RESTART-1 : STRUKTUR GROWCITY ===")
add("Waktu lokal executor: " .. os.date("%Y-%m-%d %H:%M:%S"))

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
add("PlaceId: " .. tostring(game.PlaceId) .. " | PlaceVersion: " .. tostring(game.PlaceVersion))
add("User: " .. tostring(LP and LP.Name) .. " (" .. tostring(LP and LP.UserId) .. ")")
add("JobId: " .. tostring(game.JobId))

--------------------------------------------------------------------
add("")
add("--- A. ISI ReplicatedStorage (level atas) ---")
listKids(RS, 100)

add("")
add("--- B. YANG DICARI BASELINE v5.9.0 ---")
local shared = RS:FindFirstChild("Shared")
add("Shared: " .. (shared and ("ADA [" .. shared.ClassName .. "]") or "TIDAK ADA"))
if shared then listKids(shared, 100) end

local wr = RS:FindFirstChild("WorldRemotes")
add("WorldRemotes: " .. (wr and ("ADA [" .. wr.ClassName .. "]") or "TIDAK ADA"))
if wr then listKids(wr, 100) end

local rem = RS:FindFirstChild("Remotes")
add("Remotes: " .. (rem and ("ADA [" .. rem.ClassName .. "]") or "TIDAK ADA"))
if rem then listKids(rem, 100) end

add("")
add("--- C. SEMUA RemoteEvent / RemoteFunction di ReplicatedStorage ---")
do
    local n = 0
    for _, d in ipairs(RS:GetDescendants()) do
        if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
            n = n + 1
            if n <= 80 then add("  * " .. full(d) .. " [" .. d.ClassName .. "]") end
        end
    end
    add("  total remote: " .. tostring(n))
end

add("")
add("--- D. SEMUA ModuleScript di ReplicatedStorage ---")
do
    local n = 0
    for _, d in ipairs(RS:GetDescendants()) do
        if d:IsA("ModuleScript") then
            n = n + 1
            if n <= 120 then add("  * " .. full(d)) end
        end
    end
    add("  total ModuleScript: " .. tostring(n))
end

--------------------------------------------------------------------
add("")
add("--- E. COBA REQUIRE MODUL YANG DIHARAPKAN BASELINE ---")
do
    local names = { "ItemDB", "Inventory", "Net", "Roles", "Sfx" }
    for _, nm in ipairs(names) do
        if shared and shared:FindFirstChild(nm) then
            local ok, res = pcall(require, shared:FindFirstChild(nm))
            if ok then
                add(nm .. ": require OK -> " .. keysOf(res, 40))
            else
                add(nm .. ": require GAGAL -> " .. tostring(res):sub(1, 160))
            end
        else
            add(nm .. ": TIDAK ADA di Shared")
        end
    end
end

--------------------------------------------------------------------
add("")
add("--- F. PlayerGui & PlayerScripts ---")
local pg = LP and LP:FindFirstChild("PlayerGui")
add("PlayerGui:")
listKids(pg, 100)
local gg = pg and pg:FindFirstChild("GameGui")
add("GameGui: " .. (gg and "ADA" or "TIDAK ADA"))
if gg then listKids(gg, 100) end

local ps = LP and LP:FindFirstChild("PlayerScripts")
add("PlayerScripts:")
listKids(ps, 100)

add("")
add("--- G. SEMUA Script di PlayerScripts (turunan) ---")
if ps then
    local n = 0
    for _, d in ipairs(ps:GetDescendants()) do
        if d:IsA("LocalScript") or d:IsA("ModuleScript") then
            n = n + 1
            if n <= 80 then add("  * " .. full(d) .. " [" .. d.ClassName .. "]") end
        end
    end
    add("  total: " .. tostring(n))
end

--------------------------------------------------------------------
add("")
add("--- H. MODUL YANG SUDAH TER-LOAD (getloadedmodules) ---")
do
    local glm = getloadedmodules or (getloadedmodules == nil and nil)
    if type(glm) == "function" then
        local ok, mods = pcall(glm)
        if ok and type(mods) == "table" then
            add("  jumlah: " .. tostring(#mods))
            for i, m in ipairs(mods) do
                if i > 120 then add("  ... (dipotong)"); break end
                local nm = "?"
                pcall(function() nm = full(m) end)
                add("  * " .. nm)
            end
        else
            add("  getloadedmodules error: " .. tostring(mods):sub(1, 160))
        end
    else
        add("  getloadedmodules: TIDAK TERSEDIA di executor ini")
    end
end

--------------------------------------------------------------------
add("")
add("--- I. KEMAMPUAN EXECUTOR (buat probe berikutnya) ---")
do
    local caps = {
        "getgc", "getloadedmodules", "getscripts", "gethui",
        "setclipboard", "toclipboard", "identifyexecutor",
        "getthreadidentity", "firetouchinterest", "fireproximityprompt",
    }
    for _, nm in ipairs(caps) do
        local v = rawget(getfenv and getfenv() or _G, nm)
        if v == nil and type(getgenv) == "function" then
            local ok, g = pcall(getgenv)
            if ok and type(g) == "table" then v = g[nm] end
        end
        add("  " .. nm .. ": " .. (type(v) == "function" and "ADA" or "tidak"))
    end
    local dbg = (type(debug) == "table") and debug or {}
    add("  debug.getupvalues: " .. (type(dbg.getupvalues) == "function" and "ADA" or "tidak"))
    add("  debug.getconstants: " .. (type(dbg.getconstants) == "function" and "ADA" or "tidak"))
    add("  debug.info: " .. (type(dbg.info) == "function" and "ADA" or "tidak"))
    local okV, vim_ = pcall(function() return game:GetService("VirtualInputManager") end)
    add("  VirtualInputManager: " .. ((okV and vim_) and "ADA" or "tidak"))
    if type(identifyexecutor) == "function" then
        local okI, a, b = pcall(identifyexecutor)
        if okI then add("  executor: " .. tostring(a) .. " " .. tostring(b or "")) end
    end
end

--------------------------------------------------------------------
add("")
add("--- J. KARAKTER & WORKSPACE ---")
do
    local ch = LP and LP.Character
    add("Character: " .. (ch and full(ch) or "belum ada"))
    if ch then
        local hum = ch:FindFirstChildOfClass("Humanoid")
        add("  Humanoid: " .. (hum and ("WalkSpeed=" .. tostring(hum.WalkSpeed) .. " JumpPower=" .. tostring(hum.JumpPower) .. " Health=" .. tostring(hum.Health)) or "tidak ada"))
        local hrp = ch:FindFirstChild("HumanoidRootPart")
        if hrp then
            local p = hrp.Position
            add("  HRP pos: " .. string.format("%.2f, %.2f, %.2f", p.X, p.Y, p.Z))
        else
            add("  HRP: tidak ada")
        end
    end
    add("Workspace anak (level atas):")
    listKids(workspace, 40)
end

--------------------------------------------------------------------
add("")
add("=== SELESAI PROBE RESTART-1 ===")
add("Tempel SELURUH hasil ini ke chat (tombol SALIN di panel).")

--------------------------------------------------------------------
-- PANEL
--------------------------------------------------------------------
local text = table.concat(P.lines, "\n")
pcall(function()
    if type(setclipboard) == "function" then setclipboard(text)
    elseif type(toclipboard) == "function" then toclipboard(text) end
end)

pcall(function()
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbeRestart1"
    gui.ResetOnSpawn = false
    local parent = nil
    if type(gethui) == "function" then pcall(function() parent = gethui() end) end
    if not parent then parent = LP:WaitForChild("PlayerGui") end
    gui.Parent = parent

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0.92, 0, 0.86, 0)
    frame.Position = UDim2.new(0.04, 0, 0.07, 0)
    frame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
    frame.BorderSizePixel = 1
    frame.Parent = gui

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -170, 0, 34)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 220, 120)
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Font = Enum.Font.Code
    title.TextSize = 16
    title.Text = "  PROBE RESTART-1 : STRUKTUR"
    title.Parent = frame

    local copyBtn = Instance.new("TextButton")
    copyBtn.Size = UDim2.new(0, 80, 0, 30)
    copyBtn.Position = UDim2.new(1, -166, 0, 2)
    copyBtn.BackgroundColor3 = Color3.fromRGB(40, 90, 40)
    copyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    copyBtn.Font = Enum.Font.Code
    copyBtn.TextSize = 14
    copyBtn.Text = "SALIN"
    copyBtn.Parent = frame
    copyBtn.MouseButton1Click:Connect(function()
        pcall(function()
            if type(setclipboard) == "function" then setclipboard(text)
            elseif type(toclipboard) == "function" then toclipboard(text) end
        end)
        copyBtn.Text = "TERSALIN"
    end)

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 80, 0, 30)
    closeBtn.Position = UDim2.new(1, -82, 0, 2)
    closeBtn.BackgroundColor3 = Color3.fromRGB(120, 40, 40)
    closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    closeBtn.Font = Enum.Font.Code
    closeBtn.TextSize = 14
    closeBtn.Text = "TUTUP"
    closeBtn.Parent = frame
    closeBtn.MouseButton1Click:Connect(function() gui:Destroy() end)

    local box = Instance.new("TextBox")
    box.Size = UDim2.new(1, -12, 1, -46)
    box.Position = UDim2.new(0, 6, 0, 40)
    box.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
    box.TextColor3 = Color3.fromRGB(220, 220, 220)
    box.Font = Enum.Font.Code
    box.TextSize = 13
    box.TextXAlignment = Enum.TextXAlignment.Left
    box.TextYAlignment = Enum.TextYAlignment.Top
    box.MultiLine = true
    box.ClearTextOnFocus = false
    box.TextEditable = false
    box.Text = text
    box.Parent = frame
end)

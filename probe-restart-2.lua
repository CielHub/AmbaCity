-- PROBE RESTART-2 : STATE & FUNGSI (GrowCity)
-- READ-ONLY: tidak memanggil remote, tidak menggerakkan karakter, tidak
-- mengubah state. Cuma require modul (sudah ter-load), membaca bentuk
-- return-nya, dan memindai getgc untuk instans hidup + fungsi GameClient.
-- Jalankan SEKALI, di dalam world.

local P = { lines = {} }

local function add(s)
    s = tostring(s)
    P.lines[#P.lines + 1] = s
    print("[GCPROBE2] " .. s)
end

local function keysOf(t, limit)
    if type(t) ~= "table" then return "(" .. type(t) .. ")" end
    local ks = {}
    for k in pairs(t) do ks[#ks + 1] = tostring(k) end
    table.sort(ks)
    local n = #ks
    limit = limit or 50
    local out = {}
    for i = 1, math.min(n, limit) do out[#out + 1] = ks[i] end
    local s = "keys=" .. tostring(n) .. ": " .. table.concat(out, ", ")
    if n > limit then s = s .. ", ... (dipotong)" end
    return s
end

local function countPairs(t)
    if type(t) ~= "table" then return -1 end
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

local function valStr(v)
    local tv = type(v)
    if tv == "table" then return "tbl(" .. tostring(countPairs(v)) .. ")"
    elseif tv == "function" then return "func"
    elseif tv == "userdata" then return "userdata:" .. tostring(v)
    else return tostring(v) end
end

--------------------------------------------------------------------
add("=== PROBE RESTART-2 : STATE & FUNGSI GROWCITY ===")
add("Waktu lokal executor: " .. os.date("%Y-%m-%d %H:%M:%S"))
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
local Shared = RS:FindFirstChild("Shared")
local Remotes = RS:FindFirstChild("Remotes")
add("PlaceId: " .. tostring(game.PlaceId) .. " | User: " .. tostring(LP and LP.Name))

--------------------------------------------------------------------
add("")
add("--- A. BENTUK RETURN MODUL KUNCI ---")
do
    local mods = {
        "WorldGen", "WorldCodec", "TileRenderer", "TreeRenderer",
        "DropRenderer", "DropBox", "PlayerPhysics", "PlayerMotion",
        "BackpackState", "Quickbar", "HarvestYields", "Collision",
        "BuildRules", "WorldMenu", "SoundFX", "Splice",
    }
    P.modret = {}
    for _, nm in ipairs(mods) do
        local m = Shared and Shared:FindFirstChild(nm)
        if not m then
            add(nm .. ": TIDAK ADA")
        else
            local ok, res = pcall(require, m)
            if not ok then
                add(nm .. ": require GAGAL -> " .. tostring(res):sub(1, 140))
            elseif type(res) == "table" then
                P.modret[nm] = res
                add(nm .. ": table, " .. keysOf(res, 50))
                -- sub-state yang menarik: daftar hidup di dalam return modul
                for _, sub in ipairs({ "trees", "drops", "byUid", "GAME", "items" }) do
                    if type(res[sub]) == "table" then
                        add("    ." .. sub .. " = tbl(" .. tostring(countPairs(res[sub])) .. ")")
                    elseif res[sub] ~= nil then
                        add("    ." .. sub .. " = " .. valStr(res[sub]))
                    end
                end
                for _, sub in ipairs({ "Width", "Height", "SurfaceY", "TILE", "TileSize" }) do
                    if type(res[sub]) == "number" then
                        add("    ." .. sub .. " = " .. tostring(res[sub]))
                    end
                end
            else
                add(nm .. ": return " .. type(res) .. " = " .. tostring(res):sub(1, 80))
            end
        end
    end
end

--------------------------------------------------------------------
add("")
add("--- B. CONTOH ENTRI ItemDB ---")
do
    local m = Shared and Shared:FindFirstChild("ItemDB")
    local ok, db = false, nil
    if m then ok, db = pcall(require, m) end
    if ok and type(db) == "table" then
        for _, id in ipairs({ 2, 14, 15, 18, 3, 8 }) do
            local e = db[id] or db[tostring(id)]
            if type(e) == "table" then
                local parts = {}
                local ks = {}
                for k in pairs(e) do ks[#ks + 1] = k end
                table.sort(ks, function(a, b) return tostring(a) < tostring(b) end)
                for _, k in ipairs(ks) do
                    parts[#parts + 1] = tostring(k) .. "=" .. valStr(e[k])
                end
                add("  id " .. tostring(id) .. ": " .. table.concat(parts, ", "))
            elseif e ~= nil then
                add("  id " .. tostring(id) .. ": " .. valStr(e))
            else
                add("  id " .. tostring(id) .. ": (tidak ada)")
            end
        end
    else
        add("  ItemDB tidak bisa dibaca")
    end
end

--------------------------------------------------------------------
add("")
add("--- C. BERBURU INSTANS HIDUP VIA getgc ---")
do
    local gc = nil
    if type(getgc) == "function" then
        local ok, res = pcall(getgc, true)
        if ok and type(res) == "table" then gc = res
        else
            local ok2, res2 = pcall(getgc)
            if ok2 and type(res2) == "table" then gc = res2 end
        end
    end
    if not gc then
        add("  getgc gagal / tidak tersedia")
    else
        add("  total objek getgc: " .. tostring(#gc))
        P.gc = gc

        -- C1: kandidat world = tabel dengan fg & bg tabel
        add("  [C1] kandidat WORLD (punya fg+bg):")
        local foundW = 0
        for _, o in ipairs(gc) do
            if type(o) == "table" and type(o.fg) == "table" and type(o.bg) == "table" then
                foundW = foundW + 1
                if foundW <= 5 then
                    local row = o.fg[1]
                    local cell = nil
                    if type(row) == "table" then cell = row[1] end
                    add("    * w=" .. tostring(o.w) .. " h=" .. tostring(o.h)
                        .. " name=" .. tostring(o.name)
                        .. " fgRows=" .. tostring(countPairs(o.fg))
                        .. " bgRows=" .. tostring(countPairs(o.bg))
                        .. " fg[1]=" .. type(row) .. " fg[1][1]=" .. valStr(cell)
                        .. " | " .. keysOf(o, 30))
                end
            end
        end
        add("    total kandidat world: " .. tostring(foundW))

        -- C2: kandidat inventory = tabel dengan counts & order tabel
        add("  [C2] kandidat INVENTORY (punya counts+order):")
        local foundI = 0
        for _, o in ipairs(gc) do
            if type(o) == "table" and type(o.counts) == "table" and type(o.order) == "table" then
                foundI = foundI + 1
                if foundI <= 5 then
                    local parts = {}
                    local n = 0
                    for id, c in pairs(o.counts) do
                        n = n + 1
                        if n <= 15 then parts[#parts + 1] = tostring(id) .. "=" .. tostring(c) end
                    end
                    add("    * isi " .. tostring(n) .. " item: " .. table.concat(parts, ", ")
                        .. " | " .. keysOf(o, 30))
                end
            end
        end
        add("    total kandidat inventory: " .. tostring(foundI))
    end
end

--------------------------------------------------------------------
add("")
add("--- D. FUNGSI GameClient PEMEGANG REMOTE ---")
do
    local gc = P.gc
    if not gc then
        add("  dilewati (getgc tidak ada)")
    elseif type(debug) ~= "table" or type(debug.getupvalues) ~= "function" or type(debug.info) ~= "function" then
        add("  dilewati (debug.getupvalues/info tidak ada)")
    else
        local remoteSet = {}
        if Remotes then
            for _, r in ipairs(Remotes:GetChildren()) do remoteSet[r] = r.Name end
        end
        local scanned, printed = 0, 0
        for _, o in ipairs(gc) do
            if type(o) == "function" then
                local okS, src = pcall(debug.info, o, "s")
                if okS and type(src) == "string" and src:find("GameClient", 1, true) then
                    scanned = scanned + 1
                    local okU, ups = pcall(debug.getupvalues, o)
                    if okU and type(ups) == "table" then
                        local held = {}
                        local upNames = {}
                        for un, uv in pairs(ups) do
                            upNames[#upNames + 1] = tostring(un)
                            if remoteSet[uv] then held[#held + 1] = remoteSet[uv] end
                        end
                        if #held > 0 and printed < 25 then
                            printed = printed + 1
                            local okN, fnName = pcall(debug.info, o, "n")
                            table.sort(upNames)
                            add("  * func " .. tostring(okN and fnName or "?")
                                .. " pegang remote: " .. table.concat(held, ", ")
                                .. " | upvalues(" .. tostring(#upNames) .. "): "
                                .. table.concat(upNames, ", "):sub(1, 300))
                        end
                    end
                end
            end
        end
        add("  fungsi GameClient terpindai: " .. tostring(scanned)
            .. " | yang pegang remote & tercetak: " .. tostring(printed))
    end
end

--------------------------------------------------------------------
add("")
add("=== SELESAI PROBE RESTART-2 ===")
add("Tempel SELURUH hasil ini ke chat (tombol SALIN di panel).")

--------------------------------------------------------------------
-- PANEL (sama seperti RESTART-1)
--------------------------------------------------------------------
local text = table.concat(P.lines, "\n")
pcall(function()
    if type(setclipboard) == "function" then setclipboard(text)
    elseif type(toclipboard) == "function" then toclipboard(text) end
end)

pcall(function()
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbeRestart2"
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
    title.Text = "  PROBE RESTART-2 : STATE & FUNGSI"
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

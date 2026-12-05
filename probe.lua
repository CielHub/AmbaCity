-- GROWCITY PROBE v21: selectedId tinggal di mana? Probe ngasih jendela 8 detik
-- buat user TAP ITEM LAIN di quickbar beneran; semua upvalue angka tryPlant/
-- tryPlace + field primitif tabel pantauan + aktor di-diff sebelum/sesudah.
-- TIDAK menanam apa pun. Panel + print + setclipboard.
local out = {}
local function add(s) out[#out + 1] = tostring(s) end
add("== GROWCITY PROBE v21 ==")

local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local pg = LP and LP:FindFirstChild("PlayerGui")
local label
if pg then
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbe"
    gui.ResetOnSpawn = false
    label = Instance.new("TextLabel")
    label.Size = UDim2.new(0, 580, 0, 340)
    label.Position = UDim2.new(0, 8, 0, 40)
    label.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    label.BackgroundTransparency = 0.3
    label.TextColor3 = Color3.fromRGB(140, 255, 160)
    label.Font = Enum.Font.Code
    label.TextSize = 13
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextYAlignment = Enum.TextYAlignment.Top
    label.Parent = gui
    gui.Parent = pg
end
local function show()
    local txt = table.concat(out, "\n")
    if label then label.Text = txt end
    print(txt)
    if setclipboard then pcall(setclipboard, txt) end
end

local all = {}
if getgc then
    local ok, res = pcall(getgc, true)
    if ok and type(res) == "table" then all = res end
end

local tryPlant, tryPlace, backpack, actor, actorNow = nil, nil, nil, nil, -1
for _, v in ipairs(all) do
    if type(v) == "function" and not tryPlant then
        local skip = false
        if isexecutorclosure then
            local okE, isE = pcall(isexecutorclosure, v)
            if okE and isE then skip = true end
        end
        if not skip then
            local okN, nm = pcall(debug.info, v, "n")
            if okN and nm == "tryUse" then
                local okU, ups = pcall(getupvalues, v)
                if okU and type(ups) == "table" then
                    for _, u in pairs(ups) do
                        if type(u) == "function" then
                            local okN2, nm2 = pcall(debug.info, u, "n")
                            if okN2 then
                                if nm2 == "tryPlant" then tryPlant = u
                                elseif nm2 == "tryPlace" then tryPlace = u end
                            end
                        elseif type(u) == "table" and type(rawget(u, "onItemSelected")) == "function" then
                            backpack = u
                        end
                    end
                end
            end
        end
    elseif type(v) == "table" then
        if rawget(v, "userId") == LP.UserId and type(rawget(v, "api")) == "table"
            and type(rawget(v, "x")) == "number" and type(rawget(v, "y")) == "number" then
            local nw = rawget(v, "now")
            if type(nw) ~= "number" or nw >= actorNow then
                actor, actorNow = v, (type(nw) == "number" and nw or 0)
            end
        end
    end
end
add("tryPlant=" .. tostring(tryPlant ~= nil) .. " tryPlace=" .. tostring(tryPlace ~= nil) .. " aktor=" .. tostring(actor ~= nil))

-- snapshot gabungan: upvalue angka tryPlant/tryPlace + field primitif tabel pantauan + aktor
local watched = {}
if backpack then watched[backpack] = "backpack" end
local function collect(fn, tag)
    if not fn then return end
    local okU, ups = pcall(getupvalues, fn)
    if okU and type(ups) == "table" then
        for i, u in pairs(ups) do
            if type(u) == "table" and not watched[u] then
                watched[u] = tag .. ".up" .. tostring(i)
            end
        end
    end
end
collect(tryPlant, "tryPlant")
collect(tryPlace, "tryPlace")
if actor then watched[actor] = "aktor" end

local function snap()
    local s = {}
    local function numUps(fn, tag)
        if not fn then return end
        local okU, ups = pcall(getupvalues, fn)
        if okU and type(ups) == "table" then
            for i, u in pairs(ups) do
                if type(u) == "number" then s[tag .. ".numUp" .. tostring(i)] = u end
            end
        end
    end
    numUps(tryPlant, "tryPlant")
    numUps(tryPlace, "tryPlace")
    for t, name in pairs(watched) do
        for k, v in pairs(t) do
            local tv = type(v)
            if tv == "number" or tv == "string" or tv == "boolean" then
                s[name .. "." .. tostring(k)] = v
            end
        end
    end
    return s
end

local before = snap()
-- cetak upvalue angka awal yang nilainya masuk akal sebagai id item (1..30000)
local cands = {}
for k, v in pairs(before) do
    if k:find("numUp", 1, true) and v >= 1 and v <= 30000 and v == math.floor(v) then
        cands[#cands + 1] = k .. "=" .. tostring(v)
    end
end
table.sort(cands)
add("kandidat id di upvalue angka: " .. (#cands > 0 and table.concat(cands, ", ") or "tidak ada"))

if label then
    label.Text = "== PROBE v21 ==\n\n*** SEKARANG TAP ITEM LAIN DI QUICKBAR ***\n(pilih item yang BEDA dari yang lagi kepilih,\nmis. Dirt / block lain — jangan seed yang sama)\n\nlagi nunggu 8 detik..."
end
task.wait(8)

local after = snap()
local any = false
for k, v in pairs(after) do
    if before[k] ~= v then
        -- abaikan field jam yang selalu jalan
        if not (k:find("jumpGrounded", 1, true) or k:find("nextCook", 1, true) or k:find("lastUpdateAt", 1, true) or k:find("%.now", 1, true) or k:find("%.x$", 1, true) or k:find("%.y$", 1, true) or k:find("%.vx", 1, true) or k:find("%.vy", 1, true)) then
            add("BERUBAH: " .. k .. " = " .. tostring(before[k]) .. " -> " .. tostring(v))
            any = true
        end
    end
end
for k, v in pairs(before) do
    if after[k] == nil then
        add("HILANG: " .. k .. " = " .. tostring(v) .. " -> nil")
        any = true
    end
end
if not any then add("tidak ada perubahan terdeteksi (selain jam/posisi)") end

add("== PROBE v21 SELESAI ==")
show()

-- GROWCITY BOOTCHECK: unduh + compile + jalankan growcity.lua, lapor apa adanya.
-- Panel dibangun DULUAN; semua hasil tampil di panel + print + setclipboard.
local URL = "https://raw.githubusercontent.com/CielHub/AmbaCity/main/growcity.lua"
local EXPECT = 553036 -- ukuran sehat GC v1.0.19-D
local lines = {}
local function add(s) table.insert(lines, tostring(s)) end
add("== GROWCITY BOOTCHECK ==")
add("target growcity.lua, ukuran sehat = " .. EXPECT .. " byte")

local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local pg = LP and LP:FindFirstChild("PlayerGui")
local label
if pg then
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCBootCheck"
    gui.ResetOnSpawn = false
    label = Instance.new("TextLabel")
    label.Size = UDim2.new(0, 580, 0, 320)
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
    local txt = table.concat(lines, "\n")
    if label then label.Text = txt end
    print(txt)
    if setclipboard then pcall(setclipboard, txt) end
end
show()

local function fetch(url)
    local ok, res = pcall(function() return game:HttpGet(url) end)
    return ok, res
end

-- 1) unduh dua varian URL (polos = yang biasa dipakai loadstring harian)
local ok1, body1 = fetch(URL)
add("unduh polos : " .. (ok1 and ("OK, " .. #body1 .. " byte") or ("GAGAL: " .. tostring(body1):sub(1, 120))))
if ok1 then add("  awal isi: " .. tostring(body1):sub(1, 60):gsub("\n", " ")) end
local ok2, body2 = fetch(URL .. "?v=119")
add("unduh ?v=119: " .. (ok2 and ("OK, " .. #body2 .. " byte") or ("GAGAL: " .. tostring(body2):sub(1, 120))))
if ok2 then add("  awal isi: " .. tostring(body2):sub(1, 60):gsub("\n", " ")) end

local body = (ok2 and body2) or (ok1 and body1)
if not body then
    add("KESIMPULAN: unduhan gagal dua-duanya (jaringan/HttpGet).")
    show()
    return
end
if #body ~= EXPECT then
    add("!! UKURAN BEDA: " .. #body .. " vs sehat " .. EXPECT .. " -> file yang sampai HP bukan v1.0.9 utuh")
end

-- 2) compile
local fn, cerr = loadstring(body)
add("compile: " .. (fn and "OK" or ("GAGAL: " .. tostring(cerr):sub(1, 160))))
if not fn then
    add("KESIMPULAN: compile DITOLAK executor — baca pesan compile di atas (bukan soal unduhan).")
    show()
    return
end
show()

-- 3) jalankan di thread terpisah; tunggu 12 detik, lalu lapor status + boot stage
add("menjalankan growcity.lua...")
show()
local G = (getgenv and getgenv()) or _G
local runRes = { done = false, ok = nil, err = nil }
task.spawn(function()
    local ok, err = pcall(fn)
    runRes.done, runRes.ok, runRes.err = true, ok, err
end)
local t0 = os.clock()
while not runRes.done and os.clock() - t0 < 12 do task.wait(0.5) end
if runRes.done then
    add("run: " .. (runRes.ok and "chunk SELESAI tanpa error (window harusnya muncul)"
        or ("ERROR: " .. tostring(runRes.err):sub(1, 200))))
else
    add("run: masih jalan/menggantung setelah 12 dtk")
end
add("boot stage terakhir: " .. tostring(G.__GrowCityBoot))
add("== BOOTCHECK SELESAI ==")
show()

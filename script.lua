--========================================================
--  Account Monitor Script  (ทำงานบน Executor)
--  - ส่ง heartbeat ไปเว็บ (สถานะ ออนไลน์ / หลุดจากแมพ)
--  - ส่งไอเทมที่ได้ผูกกับ PlaceId + ชื่อสคริป
--  - มีฟังก์ชัน Webhook ในตัว (ยิง Discord เอง ไม่ผ่านเว็บ)
--========================================================
local CONFIG = {
    WEB_URL     = "https://YOUR-APP.vercel.app/api/report", -- ลิงก์เว็บ
    API_KEY     = "YOUR_API_KEY",                            -- ตรงกับ env API_KEY
    WEBHOOK_URL = "",                                        -- Discord webhook (เว้นว่าง = ปิด)
    SCRIPT_NAME = "AutoFarm v1",                             -- ชื่อสคริปที่แสดงบนเว็บ
    HEARTBEAT   = 15,                                        -- ส่งทุกกี่วินาที
    WATCH_LEADERSTATS = true,  -- ตรวจค่าใน leaderstats ที่เพิ่มขึ้นอัตโนมัติ
    WATCH_BACKPACK    = true,  -- ตรวจ Tool ที่เพิ่มเข้า Backpack อัตโนมัติ
}

local Players        = game:GetService("Players")
local HttpService    = game:GetService("HttpService")
local GuiService     = game:GetService("GuiService")
local MarketplaceSvc = game:GetService("MarketplaceService")
local LP = Players.LocalPlayer

local request = (syn and syn.request) or (http and http.request) or http_request
    or request or (fluxus and fluxus.request)
if not request then return warn("[Monitor] Executor ไม่รองรับ HTTP request") end

local gameName = "Unknown"
pcall(function() gameName = MarketplaceSvc:GetProductInfo(game.PlaceId).Name end)

--------------------------------------------------------
-- ฟังก์ชัน Webhook (Discord) — ทำงานอิสระจากเว็บ
--------------------------------------------------------
local function Webhook(title, desc, color, fields)
    if CONFIG.WEBHOOK_URL == "" then return end
    pcall(request, {
        Url = CONFIG.WEBHOOK_URL, Method = "POST",
        Headers = { ["Content-Type"] = "application/json" },
        Body = HttpService:JSONEncode({
            username = "Account Monitor",
            embeds = {{
                title = title, description = desc, color = color or 5814783,
                fields = fields or {},
                footer = { text = LP.Name .. " • " .. gameName },
                timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
            }},
        }),
    })
end

--------------------------------------------------------
-- ส่งข้อมูลไปเว็บ
--------------------------------------------------------
local pending = {}  -- { [ชื่อไอเทม] = จำนวน } รอส่งรอบถัดไป

local function send(event, msg)
    local items = pending
    pending = {}
    local ok, res = pcall(request, {
        Url = CONFIG.WEB_URL, Method = "POST",
        Headers = { ["Content-Type"] = "application/json", ["x-api-key"] = CONFIG.API_KEY },
        Body = HttpService:JSONEncode({
            event = event, msg = msg,
            user = LP.Name, userId = LP.UserId,
            placeId = game.PlaceId, jobId = game.JobId,
            game = gameName, script = CONFIG.SCRIPT_NAME,
            items = items,
        }),
    })
    if not (ok and res and res.StatusCode == 200) then
        for k, v in pairs(items) do pending[k] = (pending[k] or 0) + v end -- ส่งไม่ผ่าน เก็บไว้ส่งใหม่
    end
end

-- เรียกใช้ในสคริปฟาร์มของคุณ: Track("Diamond", 5)  หรือ Track("Mythic Egg", 1, true) เพื่อแจ้ง Webhook ด้วย
local function Track(name, amount, notify)
    amount = amount or 1
    pending[name] = (pending[name] or 0) + amount
    if notify then
        Webhook("ได้ไอเทม: " .. name, "จำนวน +" .. amount, 3066993)
    end
end

--------------------------------------------------------
-- ตรวจจับหลุดจากแมพ / ถูกเตะ
--------------------------------------------------------
local dropped = false
local function onDisconnect(message)
    if dropped then return end
    dropped = true
    message = (message and message ~= "") and message or "Disconnected"
    send("disconnect", message)
    Webhook("หลุดจากแมพ", message, 15158332)
end

GuiService.ErrorMessageChanged:Connect(function()
    local m = GuiService:GetErrorMessage()
    if m and m ~= "" then onDisconnect(m) end
end)

pcall(function()
    game:GetService("CoreGui").RobloxPromptGui.promptOverlay.ChildAdded:Connect(function(c)
        if c.Name == "ErrorPrompt" then
            task.wait(0.3)
            onDisconnect(GuiService:GetErrorMessage())
        end
    end)
end)

--------------------------------------------------------
-- ตรวจไอเทมอัตโนมัติ
--------------------------------------------------------
if CONFIG.WATCH_LEADERSTATS then
    task.spawn(function()
        local ls = LP:WaitForChild("leaderstats", 15)
        if not ls then return end
        local function hook(v)
            if not (v:IsA("IntValue") or v:IsA("NumberValue")) then return end
            local last = v.Value
            v.Changed:Connect(function(new)
                if new > last then Track(v.Name, new - last) end
                last = new
            end)
        end
        for _, v in ipairs(ls:GetChildren()) do hook(v) end
        ls.ChildAdded:Connect(hook)
    end)
end

if CONFIG.WATCH_BACKPACK then
    task.spawn(function()
        local bp = LP:WaitForChild("Backpack", 15)
        if bp then bp.ChildAdded:Connect(function(t) if t:IsA("Tool") then Track(t.Name, 1) end end) end
    end)
end

--------------------------------------------------------
-- เริ่มทำงาน
--------------------------------------------------------
getgenv().Track = Track      -- ใช้จากสคริปอื่นได้
getgenv().Webhook = Webhook

send("join")
Webhook("เข้าแมพแล้ว", "สคริป: " .. CONFIG.SCRIPT_NAME .. "\nPlaceId: " .. game.PlaceId, 3447003)

task.spawn(function()
    while not dropped do
        task.wait(CONFIG.HEARTBEAT)
        if not dropped then send("heartbeat") end
    end
end)

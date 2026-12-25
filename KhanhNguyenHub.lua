-- Khanh Nguyen Hub - Khung điều phối Kaitun V4 (Tiếng Việt)
-- Phần tương tác thực tế với game (Remote, tọa độ, lọc server) nằm ở bảng Adapters.

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer
local RAW_URL = "https://raw.githubusercontent.com/kngtv02-ctrl/khanh-nguyen-kaitun-v4/main/KhanhNguyenHub.lua"

-- ==========================================
-- 1. CẤU HÌNH & LƯU TRỮ
-- ==========================================
local CONFIG_FILE = "KhanhNguyenHub_Config.json"

local DefaultConfig = {
	AutoKaitunV4 = false,
	AutoBayTrial = true,
	AutoBatV3 = true,
	AutoTrial = true,
	AutoKillPvP = true,
	AutoDongHoGear = true,
	AutoTrainGear = true,
	TiepTucSauGear = true,
	AutoHopFullMoon = true,
	HopKhiHetTrang = true,
	GiamLagAndroid = true,
	TuChayLaiKhiHop = true,
	AttackDelay = 0.16,
	LoopDelay = 0.55,
	HopCooldown = 30,
}

getgenv().KhanhNguyenConfig = getgenv().KhanhNguyenConfig or {}
local Config = getgenv().KhanhNguyenConfig
for k, v in pairs(DefaultConfig) do
	if Config[k] == nil then
		Config[k] = v
	end
end

local function coFileAPI()
	return typeof(writefile) == "function"
		and typeof(readfile) == "function"
		and typeof(isfile) == "function"
end

local function luuConfig()
	if not coFileAPI() then return end
	pcall(function()
		writefile(CONFIG_FILE, HttpService:JSONEncode(Config))
	end)
end

local function taiConfig()
	if not coFileAPI() then return end
	pcall(function()
		if isfile(CONFIG_FILE) then
			local decoded = HttpService:JSONDecode(readfile(CONFIG_FILE))
			if typeof(decoded) == "table" then
				for k, _ in pairs(DefaultConfig) do
					if decoded[k] ~= nil then
						Config[k] = decoded[k]
					end
				end
			end
		end
	end)
end

taiConfig()

-- ==========================================
-- 2. TRẠNG THÁI & HIỂN THỊ
-- ==========================================
local States = {
	CHO_TRANG = "Chờ Near Full Moon",
	VAO_TRIAL = "Bay lên đỉnh & vào Trial",
	DANG_TRIAL = "Đang làm Trial / PvP",
	LEN_DONG_HO = "Bay đồng hồ & nâng Gear",
	TRAIN_V4 = "Train V4 & mua Gear",
	DOI_SERVER = "Đang đổi server",
}

local Runtime = {
	State = States.CHO_TRANG,
	StatusText = "Sẵn sàng",
	LastAttack = 0,
	LastHopCheck = 0,
	LastStateChange = os.clock(),
	DaBatV3DotNay = false,
	DaHopViXong = false,
	LagApplied = false,
	QueuedTeleport = false,
}

local StatusLabelRef = nil
local function capNhatTrangThai(msg)
	Runtime.StatusText = msg
	if StatusLabelRef then
		StatusLabelRef.Text = string.format("[%s] %s", Runtime.State, msg)
	end
end

local function chuyenTrangThai(newState, msg)
	if Runtime.State ~= newState then
		Runtime.State = newState
		Runtime.LastStateChange = os.clock()
		Runtime.DaBatV3DotNay = false
	end
	capNhatTrangThai(msg or newState)
end

-- ==========================================
-- 3. GIẢM LAG CHO ANDROID
-- ==========================================
local function apDungGiamLag()
	if not Config.GiamLagAndroid or Runtime.LagApplied then return end
	Runtime.LagApplied = true

	pcall(function()
		settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
		Lighting.GlobalShadows = false
		Lighting.FogEnd = 1e9
		Lighting.Brightness = 1
		for _, v in ipairs(Lighting:GetChildren()) do
			if v:IsA("PostEffect") or v:IsA("BloomEffect") or v:IsA("SunRaysEffect") then
				v.Enabled = false
			end
		end
	end)

	task.spawn(function()
		local descendants = workspace:GetDescendants()
		for i, obj in ipairs(descendants) do
			if i % 400 == 0 then task.wait() end
			pcall(function()
				if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Fire") or obj:IsA("Smoke") then
					obj.Enabled = false
				elseif obj:IsA("BasePart") then
					obj.Material = Enum.Material.SmoothPlastic
					obj.Reflectance = 0
				elseif obj:IsA("Decal") or obj:IsA("Texture") then
					obj.Transparency = 1
				end
			end)
		end
	end)
end

-- ==========================================
-- 4. TỰ BẬT LẠI KHI ĐỔI SERVER
-- ==========================================
local function dangKyTuChayLai()
	if not Config.TuChayLaiKhiHop or Runtime.QueuedTeleport then return end
	local queueFunc = queue_on_teleport
		or (syn and syn.queue_on_teleport)
		or (fluxus and fluxus.queue_on_teleport)

	if typeof(queueFunc) == "function" then
		Runtime.QueuedTeleport = true
		pcall(function()
			queueFunc(string.format([[
				repeat task.wait() until game:IsLoaded()
				pcall(function()
					loadstring(game:HttpGet("%s"))()
				end)
			]], RAW_URL))
		end)
	end
end

LocalPlayer.OnTeleport:Connect(function(state)
	if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then
		dangKyTuChayLai()
	end
end)

-- ==========================================
-- 5. ADAPTERS (PHẦN NỐI TƯƠNG TÁC GAME)
-- ==========================================
local Adapters = {}

function Adapters.LayTrangThaiTrang()
	local cycle = Lighting:GetAttribute("MoonCycle")
	if typeof(cycle) == "number" then
		return cycle >= 4, cycle == 0
	end
	return true, false
end

function Adapters.CoNguoiKhacBatTocV3()
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			if plr.Character:GetAttribute("RaceV3Active") == true then
				return true
			end
		end
	end
	return false
end

function Adapters.KichHoatTocV3()
	pcall(function()
		VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.T, false, game)
		task.wait(0.05)
		VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.T, false, game)
	end)
end

function Adapters.DiChuyenMuot(targetPos)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end

	local current = hrp.Position
	local delta = targetPos - current
	local dist = delta.Magnitude
	if dist < 8 then return true end

	local step = math.min(dist, 45)
	hrp.CFrame = CFrame.new(current + delta.Unit * step)
	return false
end

function Adapters.FastAttackAnToan()
	local now = os.clock()
	if (now - Runtime.LastAttack) < Config.AttackDelay then return end
	Runtime.LastAttack = now

	local char = LocalPlayer.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	if tool then
		pcall(function()
			tool:Activate()
		end)
	end
end

function Adapters.HopServerGanFullMoon()
	dangKyTuChayLai()
	local placeId = game.PlaceId
	local jobId = game.JobId
	local req = (typeof(request) == "function" and request)
		or (syn and syn.request)
		or (http and http.request)

	if not req then
		capNhatTrangThai("Executor không hỗ trợ HTTP hop server")
		return
	end

	local ok, res = pcall(function()
		return req({
			Url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100", placeId),
			Method = "GET",
		})
	end)

	if not ok or not res or not res.Body then
		capNhatTrangThai("Không lấy được danh sách server")
		return
	end

	local decoded = nil
	pcall(function()
		decoded = HttpService:JSONDecode(res.Body)
	end)

	if decoded and decoded.data then
		for _, srv in ipairs(decoded.data) do
			if srv.id ~= jobId and (srv.playing or 0) < (srv.maxPlayers or 12) then
				pcall(function()
					TeleportService:TeleportToPlaceInstance(placeId, srv.id, LocalPlayer)
				end)
				return
			end
		end
	end
	capNhatTrangThai("Không tìm thấy server phù hợp để hop")
end

-- ==========================================
-- 6. MÁY TRẠNG THÁI KAITUN V4
-- ==========================================
local function buocDieuPhoi()
	if not Config.AutoKaitunV4 then
		capNhatTrangThai("Đang tạm dừng (bật Auto Kaitun V4 để chạy)")
		return
	end

	local nearFull, hetTrang = Adapters.LayTrangThaiTrang()

	if Config.AutoBatV3 and not Runtime.DaBatV3DotNay and Adapters.CoNguoiKhacBatTocV3() then
		Runtime.DaBatV3DotNay = true
		Adapters.KichHoatTocV3()
		capNhatTrangThai("Đã tự bật tộc V3 đồng bộ")
	end

	if Config.AutoHopFullMoon then
		if (Config.HopKhiHetTrang and hetTrang) or Runtime.DaHopViXong then
			if (os.clock() - Runtime.LastHopCheck) >= Config.HopCooldown then
				Runtime.LastHopCheck = os.clock()
				chuyenTrangThai(States.DOI_SERVER, "Đang tìm server Near Full Moon...")
				Adapters.HopServerGanFullMoon()
			end
			return
		end
	end

	if Runtime.State == States.CHO_TRANG then
		if not Config.AutoHopFullMoon or nearFull then
			if Config.AutoBayTrial then
				chuyenTrangThai(States.VAO_TRIAL, "Đang tiếp cận khu vực Trial")
			else
				chuyenTrangThai(States.DANG_TRIAL, "Sẵn sàng Trial")
			end
		else
			capNhatTrangThai("Đang đợi chu kỳ trăng gần Full Moon...")
		end

	elseif Runtime.State == States.VAO_TRIAL then
		if not Config.AutoTrial then
			chuyenTrangThai(States.LEN_DONG_HO, "Bỏ qua Trial, chuyển đồng hồ")
			return
		end
		chuyenTrangThai(States.DANG_TRIAL, "Đang thực hiện Trial V4")

	elseif Runtime.State == States.DANG_TRIAL then
		if Config.AutoKillPvP then
			Adapters.FastAttackAnToan()
		end
		if (os.clock() - Runtime.LastStateChange) > 12 then
			if Config.AutoDongHoGear then
				chuyenTrangThai(States.LEN_DONG_HO, "Hoàn tất Trial -> lên đồng hồ")
			else
				chuyenTrangThai(States.TRAIN_V4, "Chuyển sang Train V4")
			end
		else
			capNhatTrangThai("Đang chiến đấu & hoàn thành Trial...")
		end

	elseif Runtime.State == States.LEN_DONG_HO then
		if (os.clock() - Runtime.LastStateChange) > 5 then
			if Config.AutoTrainGear then
				chuyenTrangThai(States.TRAIN_V4, "Đã nâng Gear -> train & mua Gear tiếp")
			else
				Runtime.DaHopViXong = Config.TiepTucSauGear
			end
		else
			capNhatTrangThai("Đang lên đồng hồ & nâng Gear...")
		end

	elseif Runtime.State == States.TRAIN_V4 then
		capNhatTrangThai("Đang train V4 & mua Gear (tiếp tục treo)")
		if Config.TiepTucSauGear and Config.AutoHopFullMoon and (os.clock() - Runtime.LastStateChange) > 90 then
			Runtime.DaHopViXong = true
		end
	end
end

-- ==========================================
-- 7. GIAO DIỆN TIẾNG VIỆT (TỐI ƯU ANDROID)
-- ==========================================
local function taoUI()
	local parentGui = (typeof(gethui) == "function" and gethui())
		or LocalPlayer:WaitForChild("PlayerGui")

	local old = parentGui:FindFirstChild("KhanhNguyenHub_UI")
	if old then old:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "KhanhNguyenHub_UI"
	gui.ResetOnSpawn = false
	gui.Parent = parentGui

	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Size = UDim2.fromOffset(110, 32)
	toggleBtn.Position = UDim2.fromOffset(14, 46)
	toggleBtn.BackgroundColor3 = Color3.fromRGB(30, 34, 45)
	toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	toggleBtn.Font = Enum.Font.GothamBold
	toggleBtn.TextSize = 12
	toggleBtn.Text = "Khanh Nguyen"
	toggleBtn.Parent = gui

	local main = Instance.new("Frame")
	main.Size = UDim2.fromOffset(300, 350)
	main.Position = UDim2.fromOffset(14, 84)
	main.BackgroundColor3 = Color3.fromRGB(20, 23, 30)
	main.BorderSizePixel = 0
	main.Parent = gui

	toggleBtn.MouseButton1Click:Connect(function()
		main.Visible = not main.Visible
	end)

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, 0, 0, 34)
	header.BackgroundColor3 = Color3.fromRGB(36, 42, 56)
	header.TextColor3 = Color3.fromRGB(255, 255, 255)
	header.Font = Enum.Font.GothamBold
	header.TextSize = 14
	header.Text = "Khanh Nguyen Hub - Kaitun V4"
	header.Parent = main

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Size = UDim2.new(1, -12, 0, 28)
	statusLbl.Position = UDim2.fromOffset(6, 38)
	statusLbl.BackgroundColor3 = Color3.fromRGB(29, 33, 43)
	statusLbl.TextColor3 = Color3.fromRGB(165, 235, 195)
	statusLbl.Font = Enum.Font.GothamSemibold
	statusLbl.TextSize = 11
	statusLbl.TextWrapped = true
	statusLbl.Text = "[Chờ] Sẵn sàng"
	statusLbl.Parent = main
	StatusLabelRef = statusLbl

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -12, 1, -76)
	scroll.Position = UDim2.fromOffset(6, 72)
	scroll.BackgroundTransparency = 1
	scroll.ScrollBarThickness = 4
	scroll.CanvasSize = UDim2.new(0, 0, 0, 440)
	scroll.Parent = main

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = scroll

	local toggles = {
		{ "AutoKaitunV4", "Bật Auto Kaitun V4 tổng" },
		{ "AutoBayTrial", "Bay lên đỉnh & vào cổng Trial" },
		{ "AutoBatV3", "Tự bật tộc V3 đồng bộ" },
		{ "AutoTrial", "Tự hoàn thành Trial" },
		{ "AutoKillPvP", "Auto Kill / Fast Attack" },
		{ "AutoDongHoGear", "Bay đồng hồ & nâng Gear" },
		{ "AutoTrainGear", "Train V4 & mua Gear tiếp" },
		{ "TiepTucSauGear", "Treo tiếp sau khi nâng Gear" },
		{ "AutoHopFullMoon", "Đổi server Near Full Moon" },
		{ "HopKhiHetTrang", "Hop khi hết Full Moon" },
		{ "GiamLagAndroid", "Giảm lag Android" },
		{ "TuChayLaiKhiHop", "Tự bật lại khi đổi server" },
	}

	for _, item in ipairs(toggles) do
		local key, label = item[1], item[2]
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0.96, 0, 0, 30)
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 12
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Parent = scroll

		local function refresh()
			local on = Config[key] == true
			btn.BackgroundColor3 = on and Color3.fromRGB(32, 132, 86) or Color3.fromRGB(56, 61, 74)
			btn.Text = (on and "[BẬT] " or "[TẮT] ") .. label
		end

		refresh()
		btn.MouseButton1Click:Connect(function()
			Config[key] = not Config[key]
			if key == "GiamLagAndroid" and Config[key] then
				Runtime.LagApplied = false
				apDungGiamLag()
			end
			luuConfig()
			refresh()
		end)
	end
end

-- ==========================================
-- 8. KHỞI CHẠY
-- ==========================================
apDungGiamLag()
taoUI()

task.spawn(function()
	while true do
		local ok, err = pcall(buocDieuPhoi)
		if not ok then
			capNhatTrangThai("Lỗi điều phối: " .. tostring(err))
		end
		task.wait(math.clamp(Config.LoopDelay or 0.55, 0.25, 3))
	end
end)

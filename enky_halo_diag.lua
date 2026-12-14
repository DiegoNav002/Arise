--[[
	ENKY · diagnóstico de halos (independiente)
	Muestra los remotos HALO con su nombre exacto y las respuestas.
]]

local plr = game:GetService("Players").LocalPlayer
local pg = plr:FindFirstChildOfClass("PlayerGui") or plr:WaitForChild("PlayerGui")
local sg = Instance.new("ScreenGui", pg)
sg.Name = "ENKY_HaloDiag"
sg.ResetOnSpawn = false

local W, H = 420, 360
local main = Instance.new("Frame", sg)
main.Size = UDim2.new(0, W, 0, H)
main.Position = UDim2.new(0.5, -W / 2, 0.5, -H / 2)
main.BackgroundColor3 = Color3.fromRGB(11, 17, 30)
main.BorderSizePixel = 0
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 8)
local st0 = Instance.new("UIStroke", main)
st0.Color = Color3.fromRGB(30, 70, 110)
st0.Thickness = 1
st0.Transparency = 0.6

local title = Instance.new("TextLabel", main)
title.Size = UDim2.new(1, -20, 0, 24)
title.Position = UDim2.new(0, 10, 0, 6)
title.BackgroundTransparency = 1
title.Text = "[H] DIAGNOSTICO DE HALOS"
title.TextColor3 = Color3.fromRGB(0, 229, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 11
title.TextXAlignment = Enum.TextXAlignment.Left

local askBtn = Instance.new("TextButton", main)
askBtn.Size = UDim2.new(0.48, -10, 0, 28)
askBtn.Position = UDim2.new(0, 10, 0, 34)
askBtn.BackgroundColor3 = Color3.fromRGB(30, 80, 100)
askBtn.Text = "[?] Consultar"
askBtn.TextColor3 = Color3.new(1, 1, 1)
askBtn.Font = Enum.Font.GothamBold
askBtn.TextSize = 9
Instance.new("UICorner", askBtn).CornerRadius = UDim.new(0, 5)

local copyBtn = Instance.new("TextButton", main)
copyBtn.Size = UDim2.new(0.48, -10, 0, 28)
copyBtn.Position = UDim2.new(0.52, 0, 0, 34)
copyBtn.BackgroundColor3 = Color3.fromRGB(60, 40, 90)
copyBtn.Text = "[=] Copiar"
copyBtn.TextColor3 = Color3.new(1, 1, 1)
copyBtn.Font = Enum.Font.GothamBold
copyBtn.TextSize = 9
Instance.new("UICorner", copyBtn).CornerRadius = UDim.new(0, 5)

local out = Instance.new("TextBox", main)
out.Size = UDim2.new(1, -20, 0, 270)
out.Position = UDim2.new(0, 10, 0, 70)
out.BackgroundColor3 = Color3.fromRGB(16, 26, 46)
out.Text = "Pulsa [?] Consultar"
out.TextColor3 = Color3.fromRGB(200, 215, 235)
out.Font = Enum.Font.Gotham
out.TextSize = 8
out.TextWrapped = true
out.TextXAlignment = Enum.TextXAlignment.Left
out.TextYAlignment = Enum.TextYAlignment.Top
Instance.new("UICorner", out).CornerRadius = UDim.new(0, 5)

local last = ""
local up = unpack or table.unpack

local function dump(v, d)
	d = d or 0
	if d > 3 then return "..." end
	if type(v) == "table" then
		local parts = {}
		for k, val in pairs(v) do
			if #parts < 20 then parts[#parts + 1] = tostring(k) .. "=" .. dump(val, d + 1) end
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return tostring(v)
end

askBtn.MouseButton1Click:Connect(function()
	out.Text = "Consultando..."
	task.spawn(function()
		local lines = {}
		local rs = game:GetService("ReplicatedStorage")
		local remotes = rs:FindFirstChild("Remotes")

		-- Capturar lo que el servidor mande sobre halos
		local captured = {}
		local upEv = remotes and remotes:FindFirstChild("UpdateHaloData")
		local conn = upEv and upEv.OnClientEvent:Connect(function(...)
			captured[#captured + 1] = dump({ ... })
		end)

		local haloRs = {}
		if remotes then
			for _, c in ipairs(remotes:GetChildren()) do
				local n = c.Name:lower()
				if n:find("halo") or n:find("headdress") then haloRs[#haloRs + 1] = c end
			end
		end
		lines[#lines + 1] = "Remotos HALO exactos: " .. #haloRs
		for i, r in ipairs(haloRs) do
			lines[#lines + 1] = "  " .. i .. ") '" .. r.Name .. "' (" .. r.ClassName .. ")"
		end

		for _, r in ipairs(haloRs) do
			for j, args in ipairs({ {}, { 1 }, { 2 }, { 3 }, { plr.UserId }, { plr.Name } }) do
				local ok, res = pcall(function()
					if r:IsA("RemoteFunction") then return r:InvokeServer(up(args)) end
					r:FireServer(up(args))
					return "fired"
				end)
				local s = ok and dump(res) or ("ERR " .. dump(res))
				if #s > 220 then s = s:sub(1, 220) .. "..." end
				lines[#lines + 1] = r.Name .. " [" .. j .. "]: " .. s
			end
		end

		local reroll = remotes and remotes:FindFirstChild("RerollHalo")
		if reroll and reroll:IsA("RemoteFunction") then
			for i = 1, 8 do
				local ok, res = pcall(function() return reroll:InvokeServer(i) end)
				lines[#lines + 1] = "RerollHalo(" .. i .. "): " .. (ok and dump(res) or ("ERR " .. dump(res)))
			end
		end

		for _, nm in ipairs({ "GetRandomBuffState", "GetSetting" }) do
			local r = remotes and remotes:FindFirstChild(nm)
			if r and r:IsA("RemoteFunction") then
				local ok, res = pcall(function() return r:InvokeServer() end)
				lines[#lines + 1] = nm .. ": " .. (ok and dump(res) or ("ERR " .. dump(res)))
			end
		end

		task.wait(0.5)
		lines[#lines + 1] = "UpdateHaloData capturado: " .. #captured
		for i = 1, math.min(#captured, 12) do lines[#lines + 1] = "  " .. captured[i] end
		if conn then conn:Disconnect() end

		local found = {}
		if pg then
			for _, o in ipairs(pg:GetDescendants()) do
				local inner, p = false, o
				while p do
					if p == sg then inner = true break end
					p = p.Parent
				end
				if not inner and (o:IsA("TextLabel") or o:IsA("TextButton")) then
					local t = tostring(o.Text)
					if t:lower():find("halo") then found[#found + 1] = t end
				end
				if #found > 30 then break end
			end
		end
		lines[#lines + 1] = "UI del juego con Halo: " .. #found
		for i = 1, math.min(#found, 20) do lines[#lines + 1] = "  " .. found[i] end

		last = table.concat(lines, "\n")
		out.Text = last
		print(last)
	end)
end)

copyBtn.MouseButton1Click:Connect(function()
	if last == "" then out.Text = "Primero pulsa [?] Consultar" return end
	if setclipboard then
		pcall(setclipboard, last)
		out.Text = "COPIADO:\n\n" .. last
	else
		out.Text = "setclipboard no disponible.\n\n" .. last
	end
end)

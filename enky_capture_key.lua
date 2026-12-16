--[[
	ENKY · capturador de llamada real
	Hookéa ExchangeHaloDrawItem y muestra los argumentos exactos
	cuando usás la máquina de halos en el juego.
]]

local plr = game:GetService("Players").LocalPlayer
local pg = plr:FindFirstChildOfClass("PlayerGui") or plr:WaitForChild("PlayerGui")
local sg = Instance.new("ScreenGui", pg)
sg.Name = "ENKY_CaptureKey"
sg.ResetOnSpawn = false
sg.DisplayOrder = 999

local W, H = 420, 330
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
title.Size = UDim2.new(1, -60, 0, 24)
title.Position = UDim2.new(0, 10, 0, 6)
title.BackgroundTransparency = 1
title.Text = "[!] CAPTURADOR DE TODOS LOS REMOTOS"
title.TextColor3 = Color3.fromRGB(0, 229, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 11
title.TextXAlignment = Enum.TextXAlignment.Left

-- Minimizar: deja solo la barra del título
local minBtn = Instance.new("TextButton", main)
minBtn.Size = UDim2.new(0, 24, 0, 20)
minBtn.Position = UDim2.new(1, -52, 0, 8)
minBtn.BackgroundColor3 = Color3.fromRGB(36, 38, 48)
minBtn.Text = "−"
minBtn.TextColor3 = Color3.fromRGB(235, 215, 150)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 13
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 5)

local closeTop = Instance.new("TextButton", main)
closeTop.Size = UDim2.new(0, 24, 0, 20)
closeTop.Position = UDim2.new(1, -26, 0, 8)
closeTop.BackgroundColor3 = Color3.fromRGB(36, 38, 48)
closeTop.Text = "X"
closeTop.TextColor3 = Color3.fromRGB(255, 150, 150)
closeTop.Font = Enum.Font.GothamBold
closeTop.TextSize = 10
Instance.new("UICorner", closeTop).CornerRadius = UDim.new(0, 5)

local minimized = false
local fullSize = UDim2.new(0, W, 0, H)
minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	if minimized then
		for _, c in ipairs(main:GetChildren()) do
			if c ~= title and c ~= minBtn and c ~= closeTop then c.Visible = false end
		end
		main.Size = UDim2.new(0, W, 0, 32)
		minBtn.Text = "+"
	else
		for _, c in ipairs(main:GetChildren()) do
			if not c:IsA("UIStroke") and not c:IsA("UICorner") then c.Visible = true end
		end
		main.Size = fullSize
		minBtn.Text = "−"
	end
end)

-- Arrastrar desde el título
local dragging, dragStart, startPos = false, nil, nil
local UIS = game:GetService("UserInputService")
local function beginDrag(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = main.Position
	end
end
local function moveDrag(input)
	if not dragging then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch then
		local delta = input.Position - dragStart
		main.Position = UDim2.new(
			startPos.X.Scale, startPos.X.Offset + delta.X,
			startPos.Y.Scale, startPos.Y.Offset + delta.Y
		)
	end
end
local function endDrag(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end
title.InputBegan:Connect(beginDrag)
title.InputChanged:Connect(moveDrag)
title.InputEnded:Connect(endDrag)
UIS.InputChanged:Connect(moveDrag)
UIS.TouchEnded:Connect(function() dragging = false end)

local status = Instance.new("TextLabel", main)
status.Size = UDim2.new(1, -20, 0, 30)
status.Position = UDim2.new(0, 10, 0, 32)
status.BackgroundColor3 = Color3.fromRGB(16, 26, 46)
status.Text = "Armando hook..."
status.TextColor3 = Color3.fromRGB(150, 170, 195)
status.Font = Enum.Font.Gotham
status.TextSize = 8
status.TextWrapped = true
Instance.new("UICorner", status).CornerRadius = UDim.new(0, 5)

local out = Instance.new("TextBox", main)
out.Size = UDim2.new(1, -20, 0, 180)
out.Position = UDim2.new(0, 10, 0, 68)
out.BackgroundColor3 = Color3.fromRGB(16, 26, 46)
out.Text = "Esperando llamada..."
out.TextColor3 = Color3.fromRGB(210, 225, 245)
out.Font = Enum.Font.Gotham
out.TextSize = 8
out.TextWrapped = true
out.TextXAlignment = Enum.TextXAlignment.Left
out.TextYAlignment = Enum.TextYAlignment.Top
out.TextEditable = false
Instance.new("UICorner", out).CornerRadius = UDim.new(0, 5)

local function mkbtn(x, y, w, text, color)
	local b = Instance.new("TextButton", main)
	b.Size = UDim2.new(0, w, 0, 28)
	b.Position = UDim2.new(0, x, 0, y)
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 9
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
	return b
end

local askBtn = mkbtn(10, 254, 130, "[!] Re-armar", Color3.fromRGB(120, 50, 50))
local copyBtn = mkbtn(145, 254, 130, "[=] Copiar", Color3.fromRGB(60, 40, 90))
local closeBtn = mkbtn(280, 254, 130, "[X] Cerrar", Color3.fromRGB(40, 50, 70))

local function ser(v, d)
	d = d or 0
	if d > 4 then return "..." end
	if type(v) == "table" then
		local p = {}
		for k, val in pairs(v) do
			if #p < 25 then p[#p + 1] = tostring(k) .. "=" .. ser(val, d + 1) end
		end
		return "{" .. table.concat(p, ", ") .. "}"
	end
	return tostring(v)
end

local captured = ""
local order, seen, total = {}, {}, 0
local function refreshOut()
	local parts = {}
	for i = 1, #order do
		local line = order[i]
		parts[i] = line .. (seen[line] > 1 and ("  x" .. seen[line]) or "")
	end
	captured = table.concat(parts, "\n")
	out.Text = captured
end
local function add(txt)
	total = total + 1
	if not seen[txt] then
		seen[txt] = 1
		order[#order + 1] = txt
		if #order > 60 then
			local old = table.remove(order, 1)
			seen[old] = nil
		end
	else
		seen[txt] = seen[txt] + 1
	end
	refreshOut()
	print(txt)
end

local rs = game:GetService("ReplicatedStorage")
local remotes = rs:FindFirstChild("Remotes")
local remote = remotes and remotes:FindFirstChild("ExchangeHaloDrawItem")
local oldRef = nil

local armed = false
local function arm()
	if armed then
		status.Text = "Ya está armado (no se duplica el hook)."
		return
	end
	local ok, err = pcall(function()
		-- El juego suele llamar por __namecall, no por InvokeServer directo.
		if hookmetamethod then
			local old
			local inHook = false
			old = hookmetamethod(game, "__namecall", function(self, ...)
				if inHook then return old(self, ...) end
				inHook = true
				local args = { ... }
				local method = ""
				if getnamecallmethod then pcall(function() method = getnamecallmethod() end) end
				-- Usar propiedades, NUNCA self:IsA() dentro de __namecall (recursión)
				if typeof(self) == "Instance" then
					local cls = self.ClassName
					if cls == "RemoteFunction" or cls == "RemoteEvent" or cls == "UnreliableRemoteEvent" then
						-- Capturar TODOS los remotos (sin filtro de nombre)
						add("NAMECALL " .. self.Name .. " | " .. method .. " | " .. ser(args))
					end
				end
				inHook = false
				return old(self, ...)
			end)
			status.Text = "Capturando __namecall. Usá la máquina UNA vez."
		elseif remote and hookfunction then
			oldRef = hookfunction(remote.InvokeServer, function(self, ...)
				local args = { ... }
				add("CAPTURADO: " .. ser(args))
				if oldRef then return oldRef(self, ...) end
			end)
			status.Text = "Capturando InvokeServer. Usá la máquina UNA vez."
		else
			status.Text = "Este executor no soporta hooks."
		end
	end)
	if ok then
		armed = true
	else
		status.Text = "Error: " .. tostring(err)
	end
end

arm()
askBtn.MouseButton1Click:Connect(arm)
copyBtn.MouseButton1Click:Connect(function()
	if captured == "" then
		out.Text = "Todavía no capturé nada."
		return
	end
	if setclipboard then
		pcall(setclipboard, captured)
		out.Text = "COPIADO:\n\n" .. captured
	else
		out.Text = "setclipboard no disponible.\n\n" .. captured
	end
end)
closeBtn.MouseButton1Click:Connect(function() sg:Destroy() end)
closeTop.MouseButton1Click:Connect(function() sg:Destroy() end)

-- ============================================================
-- Dark Dex · loader liviano para Delta
-- Descarga el original desde GitHub y le antepone la compatibilidad.
-- ============================================================
local URL = "https://raw.githubusercontent.com/perfectusmim1/darkdex/refs/heads/main/darkdexp"

local shim = [==[
-- ============================================================
-- Dark Dex · capa de compatibilidad para Delta
-- Solo define lo que falta; si Delta ya tiene la función, se conserva.
-- ============================================================
getgenv = getgenv or function() return _G end
local G = getgenv()

-- Entorno básico
G.cloneref = G.cloneref or function(ref) return ref end
G.gethui = G.gethui or function() return workspace.Parent:GetService("CoreGui") end
G.getreg = G.getreg or function() return {} end
G.getgc = G.getgc or function() return {} end
G.getrenv = G.getrenv or function() return getfenv(0) end
G.hookfunction = G.hookfunction or function(f) return f end
G.hookmetamethod = G.hookmetamethod or function(_, _, f) return f end
G.checkcaller = G.checkcaller or function() return false end
G.clonefunction = G.clonefunction or function(f) return f end
G.newcclosure = G.newcclosure or function(f) return f end
G.setreadonly = G.setreadonly or function() end
G.getreadonly = G.getreadonly or function() return false end
G.setthreadidentity = G.setthreadidentity or function() end
G.identifyexecutor = G.identifyexecutor or function() return "Delta", "1.0" end
G.getscriptbytecode = G.getscriptbytecode or function() return nil end
G.setfflag = G.setfflag or function() end
G.setclipboard = G.setclipboard or function() end
G.getnilinstances = G.getnilinstances or function() return {} end
G.getloadedmodules = G.getloadedmodules or function() return {} end
G.getcustomasset = G.getcustomasset or function() return "" end
G.protect_gui = G.protect_gui or G.protectgui or function() end
G.protectgui = G.protectgui or G.protect_gui

-- Archivos (si el executor no tiene filesystem, se guarda en memoria)
local _dd_files = {}
G.writefile = G.writefile or function(path, data) _dd_files[path] = tostring(data) end
G.readfile = G.readfile or function(path)
	local data = _dd_files[path]
	if data == nil then error("readfile: " .. tostring(path)) end
	return data
end
G.isfile = G.isfile or function(path) return _dd_files[path] ~= nil end
G.isfolder = G.isfolder or function() return true end
G.makefolder = G.makefolder or function() end
G.appendfile = G.appendfile or function(path, data)
	_dd_files[path] = (_dd_files[path] or "") .. tostring(data)
end
G.listfiles = G.listfiles or function()
	local out = {}
	for path in pairs(_dd_files) do out[#out + 1] = path end
	return out
end
G.loadfile = G.loadfile or function(path)
	local data = _dd_files[path]
	if data then return loadstring(data) end
end
G.delfile = G.delfile or function(path) _dd_files[path] = nil end

-- HTTP (para el descompilador Konstant y descargas de la API)
G.request = G.request or (G.syn and G.syn.request) or (G.http and G.http.request)
	or G.http_request or function(opts)
		opts = opts or {}
		local g = workspace.Parent
		local url = opts.Url or opts.url
		local method = string.upper(opts.Method or opts.method or "GET")
		local headers = opts.Headers or {}
		if method == "GET" then
			local ok, body = pcall(g.HttpGet, g, url)
			if ok then return { Success = true, StatusCode = 200, Body = body } end
			return { Success = false, StatusCode = 0, Body = tostring(body) }
		end
		if g.HttpPost then
			local ctype = headers["Content-Type"] or "application/x-www-form-urlencoded"
			local ok, body = pcall(g.HttpPost, g, url, tostring(opts.Body or opts.body or ""), ctype)
			if ok then return { Success = true, StatusCode = 200, Body = body } end
			return { Success = false, StatusCode = 0, Body = tostring(body) }
		end
		return { Success = false, StatusCode = 0, Body = "" }
	end

-- ============================================================
-- Fin de la capa de compatibilidad · código original de Dark Dex abajo
-- ============================================================

]==]

local ok, err = pcall(function()
	local src = game:HttpGet(URL)
	if type(src) ~= "string" or #src < 1000 then
		error("No se pudo descargar Dark Dex (respuesta invalida)")
	end
	local fn, compileErr = loadstring(shim .. "\n" .. src, "DarkDexDelta")
	if not fn then error("Error de compilacion: " .. tostring(compileErr)) end
	fn()
end)

if not ok then
	print("[Dark Dex Delta] ERROR: " .. tostring(err))
	error(err)
end

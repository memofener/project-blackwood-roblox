--[[
	Localization
	Every player-visible text lives in per-language string tables (de.luau, en.luau) under
	dotted keys. Code and data reference keys; each client renders them in its own
	language, so players with different languages can share one session.

	German is the primary language and must contain every key. English mirrors it; a key
	missing in English falls back to German, and an unknown key is shown as-is.

	  L.T("hud.health")                               -> "LEBEN"
	  L.T("notify.battery_added", { amount = 35 })    -> "Batterien: Taschenlampe +35 %"
	  L.Resolve(text)    translation if `text` is a key, otherwise `text` unchanged
	                     (proper names such as "Millie's Diner" need no key)
	  L.Bind(label, key, params?)   keeps a TextLabel / TextButton translated when the
	                                language changes

	Placeholders are written {name}. A string parameter is itself resolved, so a key can
	be passed as a parameter (e.g. a document title key inside a notification).

	The server never formats player-visible text: it sends keys and parameters.
	Only the client calls SetLanguage (SettingsController, from the Language setting).
]]

local Signal = require(script.Parent.Modules.Signal)

local Localization = {}

Localization.Primary = "de"
Localization.Languages = { "de", "en" }
Localization.LanguageChanged = Signal.new() -- (language)

local tables: { [string]: { [string]: string } } = {
	de = require(script.de),
	en = require(script.en),
}

local current = Localization.Primary
local bound: { [Instance]: { Key: string, Params: { [string]: any }? } } = setmetatable({}, { __mode = "k" }) :: any
local warned: { [string]: boolean } = {}

-- Keys are lower-case dotted identifiers ("hud.health", "doc.ethan_note.body").
function Localization.LooksLikeKey(text: string): boolean
	return string.match(text, "^[%l_][%w_]*%.[%w_%.]+$") ~= nil
end

local function lookup(key: string): string?
	local text = tables[current][key]
	if text == nil and current ~= Localization.Primary then
		text = tables[Localization.Primary][key]
	end
	return text
end

function Localization.Has(key: string, language: string?): boolean
	local strings = tables[language or Localization.Primary]
	return strings ~= nil and strings[key] ~= nil
end

-- Translation if `text` is a known key, otherwise `text` itself.
function Localization.Resolve(text: string): string
	return lookup(text) or text
end

local function formatParam(value: any): string
	if type(value) == "number" then
		if value == math.floor(value) then
			return tostring(value)
		end
		local formatted = string.format("%.1f", value)
		return if current == "de" then (string.gsub(formatted, "%.", ",")) else formatted
	end
	return Localization.Resolve(tostring(value))
end

function Localization.Format(template: string, params: { [string]: any }?): string
	if not params then
		return template
	end
	return (string.gsub(template, "{([%w_]+)}", function(name)
		local value = params[name]
		if value == nil then
			return "{" .. name .. "}"
		end
		return formatParam(value)
	end))
end

function Localization.T(key: string, params: { [string]: any }?): string
	local text = lookup(key)
	if text == nil then
		if Localization.LooksLikeKey(key) and not warned[key] then
			warned[key] = true
			warn(("[Localization] missing key '%s'"):format(key))
		end
		text = key
	end
	return Localization.Format(text, params)
end

function Localization.GetLanguage(): string
	return current
end

function Localization.SetLanguage(language: string)
	if not tables[language] then
		warn(("[Localization] unsupported language '%s'"):format(tostring(language)))
		return
	end
	if language == current then
		return
	end
	current = language
	for instance, entry in bound do
		if instance.Parent ~= nil then
			local target: any = instance
			target.Text = Localization.T(entry.Key, entry.Params)
		end
	end
	Localization.LanguageChanged:Fire(language)
end

-- Maps a Roblox locale id ("de-de", "en-us") to a supported language.
function Localization.FromLocale(localeId: string?): string
	local prefix = string.lower(string.sub(localeId or "", 1, 2))
	return if tables[prefix] then prefix else "en"
end

-- Sets instance.Text now and again whenever the language changes.
function Localization.Bind(instance: Instance, key: string, params: { [string]: any }?)
	bound[instance] = { Key = key, Params = params }
	local target: any = instance
	target.Text = Localization.T(key, params)
end

function Localization.Unbind(instance: Instance)
	bound[instance] = nil
end

-- For tests and tools: the raw table of one language.
function Localization.GetTable(language: string): { [string]: string }?
	return tables[language]
end

return Localization

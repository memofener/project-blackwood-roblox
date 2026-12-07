--[[
	Localization: the German and English tables match, placeholders agree, and the
	lookup / fallback / formatting rules behave as documented in Shared/Localization.
	(tools/luau_check.py runs the table comparison statically as well.)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local function placeholders(text: string): { [string]: boolean }
	local found = {}
	for name in string.gmatch(text, "{([%w_]+)}") do
		found[name] = true
	end
	return found
end

-- Runs `body` with `language` active and restores the previous language afterwards.
local function withLanguage(language: string, body: () -> ())
	local previous = Localization.GetLanguage()
	Localization.SetLanguage(language)
	local ok, err = pcall(body)
	Localization.SetLanguage(previous)
	if not ok then
		error(err, 0)
	end
end

return function(t)
	local expect = t.expect
	local de = Localization.GetTable("de") :: { [string]: string }
	local en = Localization.GetTable("en") :: { [string]: string }

	t.describe("Sprachtabellen", function()
		t.it("Deutsch ist die Hauptsprache und beide Tabellen existieren", function()
			expect(Localization.Primary).toBe("de")
			expect(type(de)).toBe("table")
			expect(type(en)).toBe("table")
		end)
		t.it("haben genau dieselben Schlüssel", function()
			for key in de do
				expect(en[key] ~= nil and key or "fehlt in en: " .. key).toBe(key)
			end
			for key in en do
				expect(de[key] ~= nil and key or "fehlt in de: " .. key).toBe(key)
			end
		end)
		t.it("Schlüssel sind korrekt aufgebaut und Texte sind nicht leer", function()
			for key, text in de do
				expect(Localization.LooksLikeKey(key)).toBe(true)
				expect(#text).toBeGreaterThan(0)
				expect(#en[key]).toBeGreaterThan(0)
			end
		end)
		t.it("nutzen in beiden Sprachen dieselben Platzhalter", function()
			for key, text in de do
				expect(placeholders(en[key])).toEqual(placeholders(text))
			end
		end)
	end)

	t.describe("Nachschlagen", function()
		t.it("übersetzt in die aktuelle Sprache", function()
			withLanguage("de", function()
				expect(Localization.T("hud.health")).toBe(de["hud.health"])
			end)
			withLanguage("en", function()
				expect(Localization.T("hud.health")).toBe(en["hud.health"])
			end)
		end)
		t.it("zeigt einen unbekannten Schlüssel unverändert an", function()
			local missing = "test." .. "no_such_key" -- built at runtime so the static checker accepts it
			expect(Localization.T(missing)).toBe(missing)
		end)
		t.it("Resolve lässt Eigennamen unverändert", function()
			expect(Localization.Resolve("Millie's Diner")).toBe("Millie's Diner")
			expect(Localization.Resolve("npc.millie.name")).toBe(Localization.T("npc.millie.name"))
		end)
		t.it("erkennt Schlüssel", function()
			expect(Localization.LooksLikeKey("doc.ethan_note.title")).toBe(true)
			expect(Localization.LooksLikeKey("Pine Hardware")).toBe(false)
			expect(Localization.LooksLikeKey("Hello.")).toBe(false)
		end)
		t.it("ordnet Roblox-Spracheinstellungen einer unterstützten Sprache zu", function()
			expect(Localization.FromLocale("de-de")).toBe("de")
			expect(Localization.FromLocale("en-us")).toBe("en")
			expect(Localization.FromLocale("fr-fr")).toBe("en")
			expect(Localization.FromLocale(nil)).toBe("en")
		end)
		t.it("ignoriert nicht unterstützte Sprachen", function()
			local before = Localization.GetLanguage()
			Localization.SetLanguage("xx")
			expect(Localization.GetLanguage()).toBe(before)
		end)
	end)

	t.describe("Formatierung", function()
		t.it("füllt Platzhalter und lässt unbekannte sichtbar", function()
			expect(Localization.Format("{a} + {b}", { a = 1, b = 2 })).toBe("1 + 2")
			expect(Localization.Format("{a} {missing}", { a = "x" })).toBe("x {missing}")
		end)
		t.it("übersetzt einen Schlüssel, der als Parameter übergeben wird", function()
			withLanguage("en", function()
				local text = Localization.T("notify.party_found", { player = "Sam", item = "item.ethan_phone" })
				expect(text).toBe("Sam found something: Ethan's phone")
			end)
		end)
		t.it("nutzt im Deutschen ein Dezimalkomma", function()
			withLanguage("de", function()
				expect(Localization.Format("{v}", { v = 2.5 })).toBe("2,5")
			end)
			withLanguage("en", function()
				expect(Localization.Format("{v}", { v = 2.5 })).toBe("2.5")
			end)
		end)
		t.it("meldet Sprachwechsel", function()
			local previous = Localization.GetLanguage()
			local other = if previous == "de" then "en" else "de"
			local received = nil
			local connection = Localization.LanguageChanged:Connect(function(language)
				received = language
			end)
			Localization.SetLanguage(other)
			Localization.SetLanguage(previous)
			connection:Disconnect()
			expect(received).toBe(previous)
		end)
	end)
end

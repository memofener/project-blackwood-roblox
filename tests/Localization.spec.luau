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

	t.describe("Language tables", function()
		t.it("German is the primary language and both tables exist", function()
			expect(Localization.Primary).toBe("de")
			expect(type(de)).toBe("table")
			expect(type(en)).toBe("table")
		end)
		t.it("have exactly the same keys", function()
			for key in de do
				expect(en[key] ~= nil and key or "missing in en: " .. key).toBe(key)
			end
			for key in en do
				expect(de[key] ~= nil and key or "missing in de: " .. key).toBe(key)
			end
		end)
		t.it("keys are well formed and texts are not empty", function()
			for key, text in de do
				expect(Localization.LooksLikeKey(key)).toBe(true)
				expect(#text).toBeGreaterThan(0)
				expect(#en[key]).toBeGreaterThan(0)
			end
		end)
		t.it("use the same placeholders in both languages", function()
			for key, text in de do
				expect(placeholders(en[key])).toEqual(placeholders(text))
			end
		end)
	end)

	t.describe("Lookup", function()
		t.it("translates into the current language", function()
			withLanguage("de", function()
				expect(Localization.T("hud.health")).toBe(de["hud.health"])
			end)
			withLanguage("en", function()
				expect(Localization.T("hud.health")).toBe(en["hud.health"])
			end)
		end)
		t.it("shows an unknown key as written", function()
			local missing = "test." .. "no_such_key" -- built at runtime so the static checker accepts it
			expect(Localization.T(missing)).toBe(missing)
		end)
		t.it("Resolve leaves proper names alone", function()
			expect(Localization.Resolve("Millie's Diner")).toBe("Millie's Diner")
			expect(Localization.Resolve("npc.millie.name")).toBe(Localization.T("npc.millie.name"))
		end)
		t.it("recognises keys", function()
			expect(Localization.LooksLikeKey("doc.ethan_note.title")).toBe(true)
			expect(Localization.LooksLikeKey("Pine Hardware")).toBe(false)
			expect(Localization.LooksLikeKey("Hello.")).toBe(false)
		end)
		t.it("maps Roblox locales to a supported language", function()
			expect(Localization.FromLocale("de-de")).toBe("de")
			expect(Localization.FromLocale("en-us")).toBe("en")
			expect(Localization.FromLocale("fr-fr")).toBe("en")
			expect(Localization.FromLocale(nil)).toBe("en")
		end)
		t.it("ignores unsupported languages", function()
			local before = Localization.GetLanguage()
			Localization.SetLanguage("xx")
			expect(Localization.GetLanguage()).toBe(before)
		end)
	end)

	t.describe("Formatting", function()
		t.it("fills placeholders and leaves unknown ones visible", function()
			expect(Localization.Format("{a} + {b}", { a = 1, b = 2 })).toBe("1 + 2")
			expect(Localization.Format("{a} {missing}", { a = "x" })).toBe("x {missing}")
		end)
		t.it("resolves a key passed as a parameter", function()
			withLanguage("en", function()
				local text = Localization.T("notify.party_found", { player = "Sam", item = "item.ethan_phone" })
				expect(text).toBe("Sam found something: Ethan's phone")
			end)
		end)
		t.it("uses a decimal comma in German", function()
			withLanguage("de", function()
				expect(Localization.Format("{v}", { v = 2.5 })).toBe("2,5")
			end)
			withLanguage("en", function()
				expect(Localization.Format("{v}", { v = 2.5 })).toBe("2.5")
			end)
		end)
		t.it("announces language changes", function()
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

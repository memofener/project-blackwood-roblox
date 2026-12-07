--[[
	Unit test runner (Roblox Studio only).

	Runs every ModuleScript named *.spec in ServerStorage.Tests when you press Play in
	Studio and Config.Game.RunTestsInStudio is true. Results go to the Output window.
	Never runs in live servers.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

if not RunService:IsStudio() then
	return
end

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.Game)
if not GameConfig.RunTestsInStudio then
	return
end

local testsFolder = ServerStorage:FindFirstChild("Tests")
if not testsFolder then
	warn("[Tests] ServerStorage.Tests nicht gefunden")
	return
end

local TestKit = require(testsFolder:WaitForChild("TestKit"))

local specs = {}
for _, child in testsFolder:GetDescendants() do
	if child:IsA("ModuleScript") and child.Name:match("%.spec$") then
		table.insert(specs, child)
	end
end
table.sort(specs, function(a, b)
	return a.Name < b.Name
end)

local results = TestKit.RunSpecs(specs)
local summary = ("[Tests] %d bestanden, %d fehlgeschlagen (%d Testdateien)"):format(results.Passed, results.Failed, #specs)
if results.Failed > 0 then
	warn(summary)
	for _, failure in results.Failures do
		warn("  FEHLER " .. failure)
	end
else
	print(summary)
end

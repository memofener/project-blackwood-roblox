--[[
	Trove
	Collects things that need cleaning up (connections, instances, threads, callbacks,
	objects with Destroy/Disconnect) and releases them together. Every per-character or
	per-player resource should live in a Trove so nothing leaks on respawn or leave.
]]

local Trove = {}
Trove.__index = Trove

local function cleanup(item)
	local kind = typeof(item)
	if kind == "RBXScriptConnection" then
		item:Disconnect()
	elseif kind == "Instance" then
		item:Destroy()
	elseif kind == "function" then
		item()
	elseif kind == "thread" then
		if coroutine.status(item) ~= "dead" then
			pcall(task.cancel, item)
		end
	elseif kind == "table" then
		if type(item.Destroy) == "function" then
			item:Destroy()
		elseif type(item.Disconnect) == "function" then
			item:Disconnect()
		elseif type(item.Clean) == "function" then
			item:Clean()
		end
	end
end

function Trove.new()
	return setmetatable({ _items = {} }, Trove)
end

function Trove:Add<T>(item: T): T
	table.insert(self._items, item)
	return item
end

function Trove:Connect(signal, handler)
	return self:Add(signal:Connect(handler))
end

-- Clean in reverse order of addition (dependents first).
function Trove:Clean()
	local items = self._items
	self._items = {}
	for index = #items, 1, -1 do
		local ok, err = pcall(cleanup, items[index])
		if not ok then
			warn("[Trove] cleanup failed:", err)
		end
	end
end

Trove.Destroy = Trove.Clean

return Trove

--[[
	SecurityCameraMath
	Pure rules for the Blackwood Research security cameras (Phase 8a), shared by the
	server (what a camera sees), the client (where the head points) and the unit tests.

	Yaw: degrees around the vertical axis. 0 looks north (-Z), 90 west (-X), 180 south
	(+Z), 270 east (+X): the angle of CFrame.Angles(0, math.rad(yaw), 0).
	Pitch: degrees, negative looks down.
]]

local SecurityCameraMath = {}

-- The camera's yaw at server time `now`: a smooth sweep of `sweep` degrees around
-- `baseYaw`, once back and forth every `period` seconds. phase (0..1) staggers cameras.
function SecurityCameraMath.Yaw(baseYaw: number, sweep: number, period: number, phase: number, now: number): number
	if period <= 0 or sweep <= 0 then
		return baseYaw
	end
	return baseYaw + (sweep / 2) * math.sin(2 * math.pi * (now / period + phase))
end

-- Viewing direction for a yaw and pitch (degrees).
function SecurityCameraMath.Look(yaw: number, pitch: number): Vector3
	return (CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)).LookVector
end

-- Angle in degrees between the viewing direction and the direction to a point.
function SecurityCameraMath.AngleTo(look: Vector3, from: Vector3, to: Vector3): number
	local offset = to - from
	if offset.Magnitude < 1e-4 or look.Magnitude < 1e-4 then
		return 0
	end
	local cosine = math.clamp(look.Unit:Dot(offset.Unit), -1, 1)
	return math.deg(math.acos(cosine))
end

-- Lamp state for an awareness value. alarmUntil = server time the alarm lasts to.
function SecurityCameraMath.State(awareness: number, suspiciousAt: number, alarmActive: boolean): string
	if alarmActive or awareness >= 1 then
		return "Alarm"
	elseif awareness >= suspiciousAt then
		return "Suspicious"
	end
	return "Scan"
end

return SecurityCameraMath

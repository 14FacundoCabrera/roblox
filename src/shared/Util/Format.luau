--!strict
-- Number formatting for UI: 950, 1.2K, 34.5M ...

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi" }

local Format = {}

function Format.short(value: number): string
	local tier = 1
	local scaled = value
	while math.abs(scaled) >= 1000 and tier < #SUFFIXES do
		scaled /= 1000
		tier += 1
	end
	if tier == 1 then
		return tostring(math.floor(scaled))
	end
	return string.format("%.1f%s", scaled, SUFFIXES[tier])
end

return Format

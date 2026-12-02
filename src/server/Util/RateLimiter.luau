--!strict
-- Per-player token bucket for remote handlers. Drop requests over the limit
-- silently: legitimate clients never hit it.

local Players = game:GetService("Players")

export type RateLimiter = {
	allow: (player: Player) -> boolean,
}

local RateLimiter = {}

function RateLimiter.new(perSecond: number, burst: number?): RateLimiter
	local capacity = burst or perSecond
	local buckets: { [Player]: { tokens: number, at: number } } = {}

	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)

	local function allow(player: Player): boolean
		local now = os.clock()
		local bucket = buckets[player]
		if not bucket then
			bucket = { tokens = capacity, at = now }
			buckets[player] = bucket
		end
		bucket.tokens = math.min(capacity, bucket.tokens + (now - bucket.at) * perSecond)
		bucket.at = now
		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end

	return { allow = allow }
end

return RateLimiter

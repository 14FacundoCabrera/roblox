--!strict
-- Plays the sounds in Config.SOUNDS on this client only. One-shots are
-- cloned so they can overlap; loops (the purr) are one shared Sound.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

-- Seconds a one-shot is kept before it's cleaned up.
local ONE_SHOT_LIFETIME = 4

local SoundController = {}

local templates: { [string]: Sound } = {}
local loops: { [string]: Sound } = {}

local function template(name: string): Sound?
	local existing = templates[name]
	if existing then
		return existing
	end
	local def = Config.SOUNDS[name]
	if def and def.id ~= "" then
		local sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = def.id
		sound.Volume = def.volume
		sound.PlaybackSpeed = def.speed
		templates[name] = sound
		return sound
	end
	return nil
end

-- Plays a sound once. `pitch` multiplies its speed (1 = as configured).
function SoundController.play(name: string, pitch: number?)
	local source = template(name)
	if source then
		local sound = source:Clone()
		sound.PlaybackSpeed *= pitch or 1
		sound.Parent = SoundService
		sound:Play()
		Debris:AddItem(sound, ONE_SHOT_LIFETIME)
	end
end

-- Starts or stops a looping sound. Does nothing if its id is empty.
function SoundController.setLooping(name: string, playing: boolean)
	local sound = loops[name]
	if not sound and playing then
		local source = template(name)
		if source then
			local created = source:Clone()
			created.Looped = true
			created.Parent = SoundService
			loops[name] = created
			sound = created
		end
	end
	if sound and sound.IsPlaying ~= playing then
		if playing then
			sound:Resume()
		else
			sound:Pause()
		end
	end
end

-- A short rising chime for a rare find, from the pick-up sound.
function SoundController.chime(pitch: number)
	for i, step in { 1, 1.26, 1.5 } do
		task.delay((i - 1) * 0.08, SoundController.play, "pickUp", pitch * step)
	end
end

return SoundController

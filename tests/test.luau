-- Run with: python tests/run.py
local N = Feel.Numbers
local function near(a, b, by, what) assert(math.abs(a - b) <= by, what .. ": " .. a .. " is not " .. b) end
-- the spring gives the same answer on a fast and on a slow computer
for _, n in { { 38, 0.55 }, { 24, 0.42 }, { 34, 0.6 } } do
	local a, b = N.spring(0.7, n[1], n[2]), N.spring(0.7, n[1], n[2])
	a.goal, b.goal = 1, 1
	for _ = 1, 24 do N.step(a, 1 / 240) end
	for _ = 1, 3 do N.step(b, 1 / 30) end
	near(a.value, b.value, 1e-6, "spring at 240 and 30 pictures a second")
	near(a.velocity, b.velocity, 1e-4, "spring speed")
	N.step(b, 10) near(b.value, 1, 1e-3, "spring after a long freeze")
end
-- it goes a little too far, but not wildly
local w, top, still = N.spring(N.window.from, N.window.speed, N.window.bounce), 0, 0
w.goal = 1
for i = 1, 120 do top = math.max(top, N.step(w, 1 / 60)) if not N.resting(w) then still = i / 60 end end
assert(top > 1.01 and top < 1.08, "window goes to " .. top)
assert(still < 0.55, "window takes " .. still .. " s to stop")
-- coins start at the source, end at the counter, and never jump
for i = 1, 12 do
	local lx, ly = 100, 300
	for f = 0, 240 do
		local t = f / 120
		local x, y, s, done = N.coinAt(i, 12, t, 100, 300, 500, 40)
		assert(math.sqrt((x - lx) ^ 2 + (y - ly) ^ 2) < 30, "coin " .. i .. " jumps at " .. t)
		lx, ly = x, y
		assert(done == (t >= N.coinArrives(i) - 1e-9) or math.abs(t - N.coinArrives(i)) < 0.01, "coin lands at the wrong time")
	end
	near(lx, 500, 1e-6, "coin x") near(ly, 40, 1e-6, "coin y")
end
near(N.flashAt(5, 0.06, 0.16), 1, 1e-9, "flash is gone")
local a, b, c = N.kickAt(N.kickLength, 1)
assert(math.abs(a) < 0.01 and math.abs(b) < 0.01 and math.abs(c) < 0.01, "kick does not stop softly")
print("all good")

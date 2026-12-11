-- Adapted subset of Parallelism by Imsvale, MIT, copyright (c) 2026 Imsvale.
-- Upstream 7099a0122e26e87651ea72679b27c7a4936c39d7. See content/licenses/parallelism.txt.
-- Pure geometry on plain tables {x, y, z}, no game api.
-- Edges are cubic hermite curves: end points p0 / p1 and tangents t0 / t1, where the
-- tangents are scaled to the edge (a straight edge has t0 = t1 = p1 - p0).

local geometry = {}

local function length2d(x, y)
	return math.sqrt(x * x + y * y)
end

function geometry.copy(v)
	return { x = v.x, y = v.y, z = v.z }
end

-- unit vector pointing to the right of the horizontal direction of t
function geometry.right(t)
	local len = length2d(t.x, t.y)
	if len < 1e-6 then
		return nil
	end
	return { x = t.y / len, y = -t.x / len, z = 0 }
end

-- The edge from p0 to p1 leaving p0 in direction d0 and arriving at p1 in direction d1,
-- shaped like a circular arc: both tangents 4 R tan(theta / 4) long, theta the turn
-- from d0 to d1 and R = chord / (2 sin(theta / 2)), which is chord for a straight. The
-- native builder refits existing track this way when it removes a node next to a
-- crossing (measured 2026-10-02, within 0.1 %). Directions keep their slope.
function geometry.arcCubic(p0, d0, p1, d1)
	local chord = length2d(p1.x - p0.x, p1.y - p0.y)
	local l0, l1 = length2d(d0.x, d0.y), length2d(d1.x, d1.y)
	local cos = (d0.x * d1.x + d0.y * d1.y) / (l0 * l1)
	local theta = math.acos(math.max(-1, math.min(1, cos)))
	local factor = 1
	if theta > 1e-6 then
		factor = 2 * math.tan(theta / 4) / math.sin(theta / 2)
	end
	local len = chord * factor
	return {
		p0 = geometry.copy(p0),
		p1 = geometry.copy(p1),
		t0 = { x = d0.x / l0 * len, y = d0.y / l0 * len, z = d0.z / l0 * len },
		t1 = { x = d1.x / l1 * len, y = d1.y / l1 * len, z = d1.z / l1 * len },
	}
end

function geometry.offsetPoint(p, t, offset)
	local r = geometry.right(t)
	if r == nil then
		return nil
	end
	return { x = p.x + r.x * offset, y = p.y + r.y * offset, z = p.z }
end

-- Where the horizontal lines p + t * a and q + s * b meet: t, s; nil if parallel.
function geometry.lineIntersection(p, a, q, b)
	local cross = a.x * b.y - a.y * b.x
	local la, lb = length2d(a.x, a.y), length2d(b.x, b.y)
	if la < 1e-9 or lb < 1e-9 or math.abs(cross) < 1e-9 * la * lb then
		return nil
	end
	local dx, dy = q.x - p.x, q.y - p.y
	return (dx * b.y - dy * b.x) / cross, (dx * a.y - dy * a.x) / cross
end

-- Angle in degrees between the horizontal directions a and b (0 = same way).
function geometry.angleBetween(a, b)
	local la, lb = length2d(a.x, a.y), length2d(b.x, b.y)
	if la < 1e-9 or lb < 1e-9 then
		return 0
	end
	local c = (a.x * b.x + a.y * b.y) / (la * lb)
	return math.deg(math.acos(math.max(-1, math.min(1, c))))
end

-- The corner of the offset of a path that kinks at p: the old direction a arrives,
-- the new direction b leaves. Returns the corner, and how far it lies along a from the
-- old offset point and along b from the new one (negative: behind it, the inside of
-- the bend). nil for no kink or a reversal.
function geometry.miter(p, a, b, offset)
	local pa = geometry.offsetPoint(p, a, offset)
	local pb = geometry.offsetPoint(p, b, offset)
	if pa == nil or pb == nil then
		return nil
	end
	local t, s = geometry.lineIntersection(pa, a, pb, b)
	if t == nil then
		return nil
	end
	local la, lb = length2d(a.x, a.y), length2d(b.x, b.y)
	local corner = { x = pa.x + a.x * t, y = pa.y + a.y * t, z = p.z }
	return corner, t * la, s * lb
end

-- Tangents of the edge between the offset end points q0 / q1. Scaling the horizontal
-- part by the chord ratio is exact for straights and circular arcs. The vertical part
-- is kept, so the offset edge has the same height profile.
function geometry.offsetTangents(p0, p1, t0, t1, q0, q1)
	local chord = length2d(p1.x - p0.x, p1.y - p0.y)
	local newChord = length2d(q1.x - q0.x, q1.y - q0.y)
	local scale = chord > 1e-6 and newChord / chord or 1
	return { x = t0.x * scale, y = t0.y * scale, z = t0.z },
		{ x = t1.x * scale, y = t1.y * scale, z = t1.z }
end

-- Radius of the edge taken as a circular arc, from its chord and the angle between
-- its end tangents. math.huge for a straight edge.
function geometry.radius(p0, p1, t0, t1)
	local len0 = length2d(t0.x, t0.y)
	local len1 = length2d(t1.x, t1.y)
	if len0 < 1e-6 or len1 < 1e-6 then
		return math.huge
	end
	local cos = (t0.x * t1.x + t0.y * t1.y) / (len0 * len1)
	local angle = math.acos(math.max(-1, math.min(1, cos)))
	local sin = math.sin(angle / 2)
	if sin < 1e-6 then
		return math.huge
	end
	return length2d(p1.x - p0.x, p1.y - p0.y) / (2 * sin)
end

function geometry.hermite(p0, p1, t0, t1, u)
	local u2 = u * u
	local u3 = u2 * u
	local h00 = 2 * u3 - 3 * u2 + 1
	local h10 = u3 - 2 * u2 + u
	local h01 = -2 * u3 + 3 * u2
	local h11 = u3 - u2
	return {
		x = h00 * p0.x + h10 * t0.x + h01 * p1.x + h11 * t1.x,
		y = h00 * p0.y + h10 * t0.y + h01 * p1.y + h11 * t1.y,
		z = h00 * p0.z + h10 * t0.z + h01 * p1.z + h11 * t1.z,
	}
end

-- derivative of the hermite curve with respect to u
function geometry.hermiteDerivative(p0, p1, t0, t1, u)
	local u2 = u * u
	local d00 = 6 * u2 - 6 * u
	local d10 = 3 * u2 - 4 * u + 1
	local d01 = -6 * u2 + 6 * u
	local d11 = 3 * u2 - 2 * u
	return {
		x = d00 * p0.x + d10 * t0.x + d01 * p1.x + d11 * t1.x,
		y = d00 * p0.y + d10 * t0.y + d01 * p1.y + d11 * t1.y,
		z = d00 * p0.z + d10 * t0.z + d01 * p1.z + d11 * t1.z,
	}
end

local function hermiteSecondDerivative(p0, p1, t0, t1, u)
	local d00 = 12 * u - 6
	local d10 = 6 * u - 4
	local d01 = -12 * u + 6
	local d11 = 6 * u - 2
	return {
		x = d00 * p0.x + d10 * t0.x + d01 * p1.x + d11 * t1.x,
		y = d00 * p0.y + d10 * t0.y + d01 * p1.y + d11 * t1.y,
	}
end

-- The tightest horizontal radius anywhere along the edge, sampled. geometry.radius
-- takes the edge for a circular arc from its ends; a merged curve can bend much
-- tighter in between (seen in game: "Too Much Curvature" with 124 m by the ends).
function geometry.minRadiusAlong(edge, samples)
	-- about one per meter, a short sharp bend in a long edge falls between 16 samples
	samples = samples or math.max(16, math.min(200, math.floor(length2d(edge.p1.x - edge.p0.x, edge.p1.y - edge.p0.y))))
	-- (both derivatives inline, as hermiteDerivative and hermiteSecondDerivative compute
	-- them: no tables per sample)
	local p0, p1, t0, t1 = edge.p0, edge.p1, edge.t0, edge.t1
	local p0x, p0y, p1x, p1y, t0x, t0y, t1x, t1y = p0.x, p0.y, p1.x, p1.y, t0.x, t0.y, t1.x, t1.y
	local best = math.huge
	for i = 0, samples do
		local u = i / samples
		local u2 = u * u
		local d00 = 6 * u2 - 6 * u
		local d10 = 3 * u2 - 4 * u + 1
		local d01 = -6 * u2 + 6 * u
		local d11 = 3 * u2 - 2 * u
		local d1x = d00 * p0x + d10 * t0x + d01 * p1x + d11 * t1x
		local d1y = d00 * p0y + d10 * t0y + d01 * p1y + d11 * t1y
		local e00 = 12 * u - 6
		local e10 = 6 * u - 4
		local e01 = -12 * u + 6
		local e11 = 6 * u - 2
		local d2x = e00 * p0x + e10 * t0x + e01 * p1x + e11 * t1x
		local d2y = e00 * p0y + e10 * t0y + e01 * p1y + e11 * t1y
		local speed = length2d(d1x, d1y)
		local cross = math.abs(d1x * d2y - d1y * d2x)
		if speed > 1e-9 and cross > 1e-12 then
			best = math.min(best, speed * speed * speed / cross)
		end
	end
	return best
end

function geometry.split(edge, u)
	local m = geometry.hermite(edge.p0, edge.p1, edge.t0, edge.t1, u)
	local tm = geometry.hermiteDerivative(edge.p0, edge.p1, edge.t0, edge.t1, u)
	local function scaled(v, s)
		return { x = v.x * s, y = v.y * s, z = v.z * s }
	end
	local a = { p0 = geometry.copy(edge.p0), p1 = m, t0 = scaled(edge.t0, u), t1 = scaled(tm, u) }
	local b = { p0 = geometry.copy(m), p1 = geometry.copy(edge.p1), t0 = scaled(tm, 1 - u), t1 = scaled(edge.t1, 1 - u) }
	return a, b, m
end


return geometry

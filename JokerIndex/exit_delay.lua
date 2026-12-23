-- Coordinates are room tiles. Keep a brief bridge only between facing
-- edges; a pointer moving away from the UI should not wait for that timer.
local function near(t,x,y)
    return t and x>=t.x-0.16 and x<=t.x+t.w+0.16 and y>=t.y-0.16 and y<=t.y+t.h+0.16
end

local function between(p,lo,hi)
    return hi>=lo-0.05 and p>=lo-0.045 and p<=hi+0.045
end

return function(a,b,x,y)
    if a and b then
        local ar,ab=a.x+a.w,a.y+a.h
        local br,bb=b.x+b.w,b.y+b.h
        if (between(x,ar,b.x) or between(x,br,a.x))
            and y>=math.min(a.y,b.y)-0.06 and y<=math.max(ab,bb)+0.06 then return 0.25 end
        if (between(y,ab,b.y) or between(y,bb,a.y))
            and x>=math.min(a.x,b.x)-0.06 and x<=math.max(ar,br)+0.06 then return 0.25 end
    end
    if near(a,x,y) or near(b,x,y) then return 0.05 end
    return 0
end

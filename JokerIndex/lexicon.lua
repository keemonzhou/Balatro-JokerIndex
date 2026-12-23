-- Only read localized strings. Never run loc_vars, use a card, or consume RNG.
return function(source,library,mods)
    local function enabled(id)
        local m=mods[id]
        return m and m.can_load and not m.disabled
    end
    local book = {groups={}, names={}, terms={}}
    local paths, group = {}
    local function add(row)
        local names,brief,detail,links,required=row:match("^([^|]+)|([^|]+)|([^|]+)|([^|]*)|?(.*)$")
        if required~="" and not enabled(required) then return end
        if #group.entries==0 then book.groups[#book.groups+1]=group end
        if not enabled("Cryptid") then names=names:gsub(",同步催化剂","") end
        if not enabled("CardSleeves") then names=names:gsub(",CCD牌套","") end
        local entry={title=names:match("^[^,]+"),brief=brief,detail=detail,links={},category=group.title}
        group.entries[#group.entries+1]=entry
        book.terms[#book.terms+1]=entry
        for word in names:gmatch("[^,]+") do
            book.names[word]=entry
            local t=paths
            for i=1,#word do
                local b=word:byte(i)
                t[b]=t[b] or {}
                t=t[b]
            end
            t.entry=entry
        end
        for other in links:gmatch("[^,]+") do entry.links[#entry.links+1]=other end
    end
    for row in source:gmatch("[^\r\n]+") do
        if row:sub(1,1)=="@" then group={title=row:sub(2),entries={}}
        else add(row) end
    end
    local lookup,match,ready=library(book,mods,enabled)
    local function number_entry(text,fg,bg)
        local a=text:gsub("%s","")
        if not a:find("%d") then return end
        local c=G.C
        local function uses(col) return col and (fg==col or bg==col) end
        local blue=uses(c.CHIPS) or uses(c.BLUE)
        local red=uses(c.MULT) or uses(c.RED)
        if a:find("^[-+]?%$%d") or a:find("^%$[-+]?%d") then return book.names["资金"] end
        if a:find("^%(%+%d+%)$") then return book.names["晋升牌型"] end
        if a:find("^%d+/%d+$") then
            if fg==c.GREEN then return book.names["几率"] end
        elseif a:find("^%^[%d%.]") then return book.names[blue and "指数筹码" or "指数倍率"]
        elseif a:find("^[Xx]%d") or a:find("^×%d") then
            if blue then return book.names["乘筹码"] end
            if red then return book.names["乘倍率"] end
            return book.names["乘数"]
        elseif a:find("^%+%d+%.?%d*$") then
            if blue then return book.names["筹码"] end
            if red then return book.names["加倍率"] end
        end
    end
    -- Both the pointer reader and the glossary's inline typesetter use the
    -- same longest match. A short alias must not eat the start of a longer term.
    function book.at(text,i,id)
        local t,j,best,last=paths,i
        while t and j<=#text do
            t=t[text:byte(j)]
            if t and t.entry then best,last=t.entry,j end
            j=j+1
        end
        local other,finish=match(text,i,id)
        if other and (not last or finish>last) then return other,finish end
        return best,last
    end
    function book.each(text,fg,bg,emit,id)
        if type(text)~="string" or text=="" or #text>1600 then return end
        local clean=text:match("^%s*(.-)%s*$")
        local entry=book.names[clean]
        if not entry and #clean>=2 and #clean<=84 and clean:find("[%a\128-\255]") then entry=lookup(clean,id) end
        if not entry then entry=number_entry(clean,fg,bg) end
        if entry then emit(entry,1,#text);return end
        ready()
        local i=1
        while i<=#text do
            local best,last=book.at(text,i,id)
            if best then emit(best,i,last);i=last+1 else i=i+1 end
        end
    end
    function book.hit(text,frac,font,fg,bg,id)
        local result
        book.each(text,fg,bg,function(entry,a,b)
            if a==1 and b==#text then result=entry;return end
            local w=font:getWidth(text)*frac
            if w>=font:getWidth(text:sub(1,a-1)) and w<=font:getWidth(text:sub(1,b)) then result=entry end
        end,id)
        return result
    end
    return book
end

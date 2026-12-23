-- Build a read-only index from already loaded descriptions, never run a
-- foreign loc_vars callback or evaluate a mod's localization files ourselves.
return function(book,mods,enabled)
    local sets={Edition="版本",Enhanced="增强",Seal="蜡封",Sticker="贴纸",Tag="标签",
        Voucher="优惠券",Spectral="幻灵牌",Tarot="塔罗牌",Planet="星球牌",Code="代码牌",
        Booster="补充包",Blind="盲注",Back="牌组",Sleeve="牌套",Joker="小丑牌",Other="词条"}
    local keywords={Edition=true,Enhanced=true,Seal=true,Sticker=true,Other=true}
    local function strip(s)
        return (s:gsub("{[^}]*}",""):gsub("^%s+",""):gsub("%s+$",""))
    end
    local function visible(x)
        local c=x.center
        return not c or (c.discovered~=false and c.unlocked~=false and not c.no_collection)
    end
    local function registered(key)
        return (G.P_CENTERS or {})[key] or (G.P_TAGS or {})[key] or (G.P_BLINDS or {})[key]
            or (G.P_SEALS or {})[key] or (G.P_STICKERS or {})[key]
    end
    local function owner(c)
        if type(c)~="table" then return end
        local m=c.original_mod or (not c.taken_ownership and c.mod)
        return type(m)=="table" and m.id or m or nil
    end
    local source,exact,terms,trie
    local function build(loc)
        local prefixes={}
        for id,m in pairs(mods) do
            if enabled(id) and type(m.prefix)=="string" and m.prefix~="" then
                prefixes[m.prefix:lower()]=id
            end
        end
        exact,terms,trie={},{},{}
        local function add(set,key,v)
            if type(key)~="string" or type(v)~="table" or type(v.name)~="string"
                or type(v.text)~="table" or type(v.text[1])~="string" or key:find("undiscovered",1,true)
                or key:find("locked_",1,true) or v.name:find("#",1,true) then return end
            local name=strip(v.name)
            if #name<2 or #name>84 or book.names[name] or name:find("[%c{}]") or name:find("^%?+$") then return end
            local lines={}
            for _,line in ipairs(v.text) do
                if type(line)~="string" or line:find("#",1,true) then return end
                local clean=strip(line)
                if clean~="" then lines[#lines+1]=clean end
            end
            local plain=table.concat(lines," ")
            if #plain<2 or #plain>270 or plain==name or plain:find("[%c{}]")
                or not plain:find("[%w\128-\255]") or plain:gsub("？","")=="" then return end
            local center=registered(key)
            local id=owner(center)
            if not id and not center then
                local lower=key:lower()
                local pref=lower:match("^([^_]+)_")
                id=prefixes[pref] or prefixes[lower:match("^[a-z]_([^_]+)_")]
                if lower:sub(-5)=="_seal" then center=registered(key:sub(1,-6)) end
            end
            if id and not enabled(id) then return end
            local cat=sets[set] or "词条"
            local x={center=center,id=id,title=name,brief=plain,links=book.names[cat] and {cat} or {},
                category="图鉴 · "..cat,key=key}
            local list=exact[name] or {}
            exact[name]=list
            list[#list+1]=x
            -- Avoid a directory full of ordinary cards, long headings, UI hints
            -- and single-character terms that would match almost every sentence.
            if not id or not keywords[set] or #name>36 or #name:gsub("[\128-\191]","")<2
                or key:find("_badge",1,true) or name:find("设置") then return end
            local m=mods[id]
            local label=type(m.display_name)=="string" and m.display_name or m.name
            if type(label)~="string" or label=="" or #label>30 then label=id end
            x.category="扩展 · "..strip(label)
            terms[#terms+1]=x
            local t=trie
            for i=1,#name do
                local b=name:byte(i)
                t[b]=t[b] or {}
                t=t[b]
            end
            t.list=list
        end
        for set,data in pairs(loc) do
            if type(data)=="table" then
                for key,v in pairs(data) do add(set,key,v) end
            end
        end
        table.sort(terms,function(a,b)
            if a.id~=b.id then return a.id<b.id end
            if a.title~=b.title then return a.title<b.title end
            return a.key<b.key
        end)
        -- A label may have different effects on different types of objects.
        local kind={booster="补充包",voucher="优惠券",consumeable="消耗牌",consumable="消耗牌",
            seal="蜡封",sticker="贴纸",joker="小丑牌"}
        for i,x in ipairs(terms) do
            local prev=terms[i-1]
            local nextTerm=terms[i+1]
            local function same(y) return y and x.id==y.id and x.title==y.title end
            if same(prev) or same(nextTerm) then
                x.seq=same(prev) and prev.seq+1 or 1
                x.label=x.title.." · "..(kind[x.key:match("([^_]+)$")] or tostring(x.seq))
            end
        end
        source=loc
    end
    local function ready()
        local loc=G.localization and G.localization.descriptions
        if not loc then return false end
        if source~=loc then build(loc) end
        return true
    end
    -- An ambiguous word with no matching card owner must not pick a random mod.
    local function choose(list,id)
        local best,score
        for _,x in ipairs(list or {}) do
            if visible(x) then
                local n=(id and x.id==id) and 2 or 1
                if not score or n>score then best,score=x,n
                elseif n==score and best and (x.id~=best.id or x.brief~=best.brief) then best=nil end
            end
        end
        return best
    end
    local function lookup(s,id)
        if ready() then return choose(exact[s],id) end
    end
    local function match(text,i,id)
        if not trie or not trie[text:byte(i)] then return end
        local t,j,best,last=trie,i
        while t and j<=#text do
            t=t[text:byte(j)]
            if t and t.list then
                local entry=choose(t.list,id)
                if entry then best,last=entry,j end
            end
            j=j+1
        end
        return best,last
    end
    function book.extensions()
        local groups,g={},nil
        if not ready() then return groups end
        for _,x in ipairs(terms) do
            if visible(x) then
                if not g or g.id~=x.id then
                    g={id=x.id,title=x.category,entries={}}
                    groups[#groups+1]=g
                end
                local prev=g.entries[#g.entries]
                if not prev or prev.title~=x.title or prev.brief~=x.brief then g.entries[#g.entries+1]=x end
            end
        end
        return groups
    end
    book.owner=owner
    book.prepare=ready
    return lookup,match,ready
end

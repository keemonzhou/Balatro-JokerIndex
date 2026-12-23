local mod=SMODS.current_mod
-- JokerIndex: changes the main Joker collection only. No hooks on gameplay
-- cards, no changes to center.order, unlock flags, or the shared Joker pool.
local layout=assert(SMODS.load_file('layout.lua'))()
local rules=assert(SMODS.load_file('links.lua'))()
local order,family,neighbors={},{},{}
local function key(token)
    return 'j_'..token:gsub('^@','cry_'):gsub('~',' ')
end
local n=0
for row in layout:gmatch('[^\r\n]+') do
    if row:sub(1,1)~='#' then
        local label,keys=row:match('^(%S+)%s+(.+)$')
        if keys then
            for token in keys:gmatch('%S+') do
                n=n+1
                local id=key(token)
                order[id],family[id]=n,label
            end
        end
    end
end
local function connect(a,b,why)
    if a==b then return end
    local list=neighbors[a] or {}
    neighbors[a]=list
    for _,v in ipairs(list) do if v.id==b then return end end
    list[#list+1]={id=b,why=why}
end
for row in rules:gmatch('[^\r\n]+') do
    local a,b,why=row:match('^([^|]+)|([^|]+)|(.+)$')
    if a then
        for x in a:gmatch('%S+') do for y in b:gmatch('%S+') do
            connect(key(x),key(y),why); connect(key(y),key(x),why)
        end end
    end
end

local rank={[1]=1,Common=1,[2]=2,Uncommon=2,[3]=3,Rare=3,cry_epic=4,
    [4]=5,Legendary=5,cry_exotic=6,cry_candy=7,cry_cursed=8}
local function catalog()
    local view,byKey,position={},{},{}
    for i,c in ipairs(SMODS.collection_pool(G.P_CENTER_POOLS.Joker)) do
        view[i]=c; byKey[c.key]=c; position[c]=i
    end
    table.sort(view,function(a,b)
        local ra,rb=rank[a.rarity] or 9,rank[b.rarity] or 9
        if ra~=rb then return ra<rb end
        if ra==9 and tostring(a.rarity)~=tostring(b.rarity) then return tostring(a.rarity)<tostring(b.rarity) end
        local ia,ib=order[a.key] or math.huge,order[b.key] or math.huge
        if ia~=ib then return ia<ib end
        return position[a]<position[b]
    end)
    return {view=view,byKey=byKey}
end
local function known(c) return c and c.discovered and c.unlocked~=false end
local function hand(c)
    local cfg=c.config or {}
    local extra=type(cfg.extra)=='table' and cfg.extra or {}
    local kind=cfg.type or extra.type
    if kind and (cfg.t_chips or cfg.t_mult or extra.t_chips or extra.t_mult or
        cfg.Xmult or extra.Xmult or cfg.x_mult or extra.x_mult) then return kind end
end
local function suggestions(cat,source)
    local links,same,seen={},{},{[source.key]=true}
    local function add(list,c,reason)
        if not c or seen[c.key] then return end
        seen[c.key]=true
        list[#list+1]={center=c,why=reason,seq=#list+1}
    end
    local kind=hand(source)
    if kind then
        for _,c in ipairs(cat.view) do
            if hand(c)==kind and family[c.key]==family[source.key] and family[c.key] then
                add(links,c,'同一手'..family[c.key]..'就能同时触发两张牌的计分效果。')
            end
        end
    end
    for _,v in ipairs(neighbors[source.key] or {}) do add(links,cat.byKey[v.id],v.why) end
    local group=family[source.key]
    if group then
        for _,c in ipairs(cat.view) do
            if family[c.key]==group then add(same,c,'同类效果：'..group..'。') end
        end
    end
    local function prioritize(items)
        table.sort(items,function(a,b)
            local ac,bc=not not known(a.center),not not known(b.center)
            if ac~=bc then return ac end
            return a.seq<b.seq
        end)
        while #items>5 do table.remove(items) end
    end
    prioritize(links); prioritize(same)
    return links,same
end

local function textRow(text,scale,colour)
    return {n=G.UIT.R,config={align='cm',padding=0.04},nodes={
        {n=G.UIT.T,config={text=text,scale=scale,colour=colour,shadow=true}}}}
end
local function section(contents,title,items,colour)
    if #items==0 then return end
    contents[#contents+1]=textRow(title,0.39,colour)
    local area=CardArea(G.ROOM.T.x+G.ROOM.T.w/2,G.ROOM.T.h,
        (#items+0.18)*G.CARD_W,G.CARD_H,{card_limit=#items,type='title',highlight_limit=0,collection=true})
    G.your_collection[#G.your_collection+1]=area
    local hint={value='悬停查看搭配理由'}
    if not known(items[1].center) then hint.value='发现推荐的小丑牌后可查看搭配理由' end
    local function addCard(entry)
        local center=entry.center
        local card=Card(area.T.x+area.T.w/2,area.T.y,G.CARD_W,G.CARD_H,G.P_CARDS.empty,center)
        card.sticker=get_joker_win_sticker(center)
        if known(center) then
            local hover=card.hover
            card.hover=function(self,...)
                hint.value=entry.why
                return hover(self,...)
            end
        else
            local hover=card.hover
            card.hover=function(self,...)
                hint.value='发现这张小丑牌后可查看详情'
                return hover(self,...)
            end
        end
        area:emplace(card)
    end
    for _,entry in ipairs(items) do addCard(entry) end
    contents[#contents+1]={n=G.UIT.R,config={align='cm',r=0.1,colour=G.C.BLACK,emboss=0.05,padding=0.11},
        nodes={{n=G.UIT.O,config={object=area}}}}
    if title=='推荐搭配' then
        contents[#contents+1]={n=G.UIT.R,config={align='cm',minh=0.45},nodes={
            {n=G.UIT.T,config={ref_table=hint,ref_value='value',scale=0.31,colour=G.C.UI.TEXT_LIGHT,shadow=true}}}}
    end
end

local returnPage,returnGroup,returnSource,returnStatus=1,0,0,0
local function inspect(cat,source)
    local links,same=suggestions(cat,source)
    if #links+#same==0 then return end
    local name=localize{type='name_text',set='Joker',key=source.key}
    if type(name)~='string' then name='小丑牌' end
    name=name:gsub('{.-}','')
    local contents={textRow(name,0.56,G.C.WHITE)}
    G.your_collection={}
    section(contents,'推荐搭配',links,G.C.GOLD)
    section(contents,'同类效果 · '..(family[source.key] or '小丑牌'),same,G.C.BLUE)
    INIT_COLLECTION_CARD_ALERTS()
    G.FUNCS.overlay_menu{definition=create_UIBox_generic_options{
        contents=contents,back_func='jix_return',back_label='返回图鉴',padding=0.10,minw=8.4}}
end

local native=create_UIBox_your_collection_jokers
local function pagerIn(node)
    if type(node)~='table' then return end
    local ref=node.config and node.config.ref_table
    if type(ref)=='table' and ref.opt_callback=='SMODS_card_collection_page' then return ref end
    for _,child in ipairs(node.nodes or {}) do
        local found=pagerIn(child)
        if found then return found end
    end
end
-- Main collection tabs use the original SMODS pagination over a private list.
-- Related cards are still looked up in the full catalogue, across rarities.
local tabs={
    [0]={'全部','E48A2D'}, {'普通','2589D3'}, {'罕见','2C9959'}, {'稀有','CE4542'},
    {'史诗','C02989'}, {'传奇','8350CB'}, {'域外','137E8D'},
    {'糖果','C35CBB'}, {'诅咒','70753C'}, {'其他','626E78'}
}
-- Steamodded keeps original_mod when another mod takes ownership. A vanilla
-- center taken over by a mod can have a .mod badge but no .original_mod.
-- Registry IDs, not display names or card key prefixes, define the sources.
local function origin(center)
    local owner=center.original_mod
    if not owner and not center.taken_ownership then owner=center.mod end
    if not owner then return 1,'原版' end
    local info=type(owner)=='table' and owner or (SMODS.Mods or {})[owner] or {}
    local id=info.id or info.prefix or info.name or (type(owner)=='string' and owner)
    if not id then return 1,'原版' end
    local name=info.display_name or info.name or tostring(id)
    if type(name)~='string' or name=='' then name=tostring(id) end
    return 'mod:'..tostring(id),name:gsub('{.-}','')
end
local function sources(view)
    local byId,mods,labels={},{},{}
    for _,c in ipairs(view) do
        local id,name=origin(c)
        local src=byId[id]
        if not src then
            src={id=id,name=name,cards={}}
            byId[id]=src
            if id~=1 then
                mods[#mods+1]=src
                labels[name]=(labels[name] or 0)+1
            end
        end
        src.cards[#src.cards+1]=c
    end
    for _,src in ipairs(mods) do
        if labels[src.name]>1 or src.name=='原版' or src.name=='全部来源' then src.name=src.id:sub(5) end
    end
    table.sort(mods,function(a,b)
        if a.name:lower()==b.name:lower() then return a.id<b.id end
        return a.name:lower()<b.name:lower()
    end)
    byId[0]={id=0,name='全部来源',cards=view}
    return byId,mods
end
local statusNames={[0]='全部状态','已发现','未发现','未解锁'}
local function classify(center)
    if center.unlocked==false then return 3 end
    return center.discovered and 1 or 2
end
local function split(cat,selected,source,status)
    local byId,mods=sources(cat.view)
    if not byId[source] then source=0 end
    local buckets={[0]=byId[source].cards}
    for _,center in ipairs(buckets[0]) do
        local r=rank[center.rarity] or 9
        local list=buckets[r] or {}
        buckets[r]=list
        list[#list+1]=center
    end
    -- Keep the user's choices even for an empty intersection. Show counts
    -- before applying status, so the other chips always offer a route out.
    buckets[selected]=buckets[selected] or {}
    local visible={}
    local counts={[0]=#buckets[selected],0,0,0}
    for _,center in ipairs(buckets[selected]) do
        local kind=classify(center)
        counts[kind]=counts[kind]+1
        if status==0 or status==kind then visible[#visible+1]=center end
    end
    local pos={}
    for i,c in ipairs(visible) do pos[c]=i end
    return selected,buckets,visible,pos,source,byId,mods,counts
end

local function chip(id,label,base,w,h,scale,ref)
    local btn=UIBox_button{
        id=id,label={label},button='jix_group',ref_table=ref,col=true,shadow=true,
        minw=w,maxw=w-0.07,minh=h,scale=scale,
        colour=ref.active and base or mix_colours(base,G.C.BLACK,0.55),
        text_colour=G.C.WHITE,focus_args={nav='wide'}
    }
    return {n=G.UIT.C,config={align='cm',padding=0.032,r=0.11,
        colour=ref.active and G.C.WHITE or G.C.CLEAR},nodes={btn}}
end
local function tabRow(selected,buckets,source,status)
    local nodes={}
    for i=0,#tabs do
        if buckets[i] then
            nodes[#nodes+1]=chip('jix_group_'..i,tabs[i][1],HEX(tabs[i][2]),0.89,0.53,0.35,
                {index=i,source=source,status=status,active=i==selected})
        end
    end
    return {n=G.UIT.R,config={id='jix_tabs',align='cm',padding=0.045},nodes=nodes}
end
local function sourceRow(selected,source,byId,mods,count,status)
    local nodes={}
    local function add(src,w)
        if not src then return end
        nodes[#nodes+1]=chip('jix_source_'..src.id,src.name,HEX('238375'),w,0.53,0.34,
            {index=selected,source=src.id,status=status,active=src.id==source})
    end
    add(byId[0],1.60)
    add(byId[1],1.08)
    -- Keep two direct mod buttons visible. With more mods, arrows cycle
    -- through all of them while keeping the selected source in view.
    local current=0
    for i,m in ipairs(mods) do if m.id==source then current=i end end
    local function arrow(delta)
        local i=current==0 and (delta<0 and #mods or 1) or ((current-1+delta)%#mods+1)
        nodes[#nodes+1]=chip(delta<0 and 'jix_prev' or 'jix_next',delta<0 and '<' or '>',
            HEX('268B80'),0.49,0.53,0.36,{index=selected,source=mods[i].id,status=status})
    end
    if #mods>2 then arrow(-1) end
    local start=math.max(1,math.min(#mods-1,math.floor((math.max(current,1)-1)/2)*2+1))
    for i=start,math.min(start+1,#mods) do add(mods[i],#mods>2 and 1.82 or 2.38) end
    if #mods>2 then arrow(1) end
    nodes[#nodes+1]={n=G.UIT.C,config={align='cm',minw=1.35},nodes={
        {n=G.UIT.T,config={text=tostring(count)..' 张',scale=0.31,colour=G.C.GOLD,shadow=true}}}}
    return {n=G.UIT.R,config={id='jix_sources',align='cm',padding=0.05},nodes=nodes}
end
local function statusRow(group,source,status,counts)
    local nodes={}
    local colors={[0]='596D8C','278953','3472AF','A34E49'}
    for i=0,3 do
        nodes[#nodes+1]=chip('jix_status_'..i,statusNames[i]..'  '..counts[i],HEX(colors[i]),
            2.08,0.49,0.316,{index=group,source=source,status=i,active=i==status})
    end
    return {n=G.UIT.R,config={id='jix_status',align='cm',padding=0.052},nodes=nodes}
end
local function emptyView()
    G.your_collection={}
    G.FUNCS.SMODS_card_collection_page=function() end
    return create_UIBox_generic_options{back_func='your_collection',contents={
        {n=G.UIT.R,config={align='cm',minw=5.25*G.CARD_W,minh=2.45*G.CARD_H+0.42,
            r=0.12,colour=G.C.BLACK,emboss=0.05},nodes={
            textRow('没有符合条件的小丑牌',0.42,G.C.WHITE),
            textRow('换一个来源、稀有度或发现状态试试',0.31,G.C.UI.TEXT_INACTIVE)}},
        {n=G.UIT.R,config={align='cm',minh=1.15},nodes={
            chip('jix_reset','重置全部筛选',G.C.RED,3.35,0.70,0.39,{index=0,source=0,status=0})}}
    }}
end
local function collection(page,group,sourceId,status)
    status=status or 0
    local cat=catalog()
    local selected,buckets,visible,position,source,byId,mods,counts=split(cat,group or 0,sourceId or 0,status)
    local function prepare(card,center)
        card.sticker=get_joker_win_sticker(center)
        if not known(center) or not (family[center.key] or neighbors[center.key]) then return end
        card.click=function(self)
            if not G.OVERLAY_MENU or G.ACTIVE_MOD_UI or not known(center) then return end
            local menu,area=G.OVERLAY_MENU,self.area
            if not area or not area.config.collection then return end
            local p=math.ceil(position[center]/15)
            G.E_MANAGER:add_event(Event({timer='REAL',blocking=false,blockable=false,func=function()
                if G.OVERLAY_MENU==menu and self.area==area and not self.REMOVED then
                    returnPage,returnGroup,returnSource,returnStatus=p,selected,source,status
                    inspect(cat,center)
                end
                return true
            end}))
        end
    end
    local ui=#visible==0 and emptyView() or SMODS.card_collection_UIBox(visible,{5,5,5},{no_materialize=true,h_mod=0.803,card_scale=0.854,modify_card=prepare})
    local body=ui
    for _=1,3 do body=body and body.nodes and body.nodes[1] end
    if body and body.nodes and body.config then
        body.config.padding=0.045
        table.insert(body.nodes,1,statusRow(selected,source,status,counts))
        table.insert(body.nodes,1,tabRow(selected,buckets,source,status))
        -- Check the full catalogue, not the filtered page: keep a way to switch back.
        if #mods>0 then
            table.insert(body.nodes,1,sourceRow(selected,source,byId,mods,#visible,status))
        end
    end
    if page and page>1 then
        local pager=pagerIn(ui)
        if pager and pager.options[page] then
            pager.current_option=page; pager.current_option_val=pager.options[page]
            G.FUNCS.SMODS_card_collection_page{cycle_config=pager}
        end
    end
    return ui
end
function create_UIBox_your_collection_jokers(...)
    if G.ACTIVE_MOD_UI or mod.config.collection_enabled==false then return native(...) end
    return collection(1)
end
G.FUNCS.jix_group=function(e)
    local tab=e and e.config and e.config.ref_table
    if not tab or tab.active or G.ACTIVE_MOD_UI or e.UIBox~=G.OVERLAY_MENU then return end
    local ui=collection(1,tab.index,tab.source,tab.status)
    -- Replace the current page rather than pushing an extra Back layer.
    local prev=G.NO_MOD_CURSOR_STACK
    G.NO_MOD_CURSOR_STACK=true
    local ok,err=pcall(G.FUNCS.overlay_menu,{definition=ui,config={offset={x=0,y=0}}})
    G.NO_MOD_CURSOR_STACK=prev
    if not ok then error(err,0) end
end
G.FUNCS.jix_return=function()
    G.FUNCS.overlay_menu{definition=collection(returnPage,returnGroup,returnSource,returnStatus)}
end


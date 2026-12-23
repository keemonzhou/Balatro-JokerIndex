-- Observe actual rendered text instead of replacing card definitions or click handlers.
-- Only the new encyclopedia panels are owned and removed by this module.
return function(mod,book,ui,exit_delay,hold)
    local layers,menu={},nil
    local px,py,hit,frameHit
    local waiting,since,action
    local stage,overlay,state,room,mode,paused,failed,keyDown
    local function close(box)
        if box and not box.REMOVED then box:remove() end
    end
    local function trim(n)
        for i=#layers,n+1,-1 do
            local b=layers[i]; layers[i]=nil; close(b)
        end
    end
    local function reset()
        waiting,hit,frameHit,action=nil,nil,nil,nil
        hold.suspended=hold.failed or false
        trim(0)
        local old=menu;menu=nil
        if old then close(old.box) end
    end
    local function failure(err)
        failed=true;hold.suspended=true
        print("[JokerIndex] Guide paused: "..tostring(err))
        pcall(reset)
    end
    local function inside(t,x,y,p)
        p=p or 0
        return t and t.x and t.y and t.w and t.h and x>=t.x-p and y>=t.y-p and x<=t.x+t.w+p and y<=t.y+t.h+p
    end
    local function pointer()
        return G.CURSOR.T.x-G.ROOM.T.x,G.CURSOR.T.y-G.ROOM.T.y
    end
    local function build(def,depth,entry)
        local b=UIBox{definition=def,config={align="tli",parent=G.ROOM_ATTACH,offset={x=0,y=0},
            instance_type="POPUP",can_collide=true}}
        b.stfx_depth=depth
        b.stfx_entry=entry
        b.states.drag.can=false
        return b
    end
    local function put(b,x,y)
        local v=b.alignment.offset
        v.x=math.max(0.07,math.min(x,G.ROOM.T.w-b.T.w-0.07))
        v.y=math.max(0.07,math.min(y,G.ROOM.T.h-b.T.h-0.07))
        b:align_to_major()
        b:hard_set_VT()
        -- The constructor cached the initial (0,0) offset. Recompute our
        -- own offset before placing the text, not on the next move frame.
        b.FRAME.MAJOR=nil
        b.UIRoot:initialize_VT()
    end
    local function show(e,depth,x,y,source)
        trim(depth-1)
        local b=build(ui.entry(e,depth),depth,e)
        layers[depth]=b
        local parent=layers[depth-1] or (menu and menu.box)
        b.stfx_source=parent or source
        b.stfx_anchor={x=x,y=y,w=0,h=0}
        b.stfx_seen=love.timer.getTime()
        local left,right=x-0.22,x+0.22
        if parent then left,right=parent.T.x-0.055,parent.T.x+parent.T.w+0.055
        elseif source and source.T then
            -- Keep the original text unobscured whenever a side is available.
            local t=source.VT or source.T
            left,right=t.x-0.055,t.x+t.w+0.055
        end
        local rightFits=right+b.T.w+0.08<G.ROOM.T.w
        local leftFits=left-b.T.w>0.08
        local ox=(rightFits and (not leftFits or x<G.ROOM.T.w/2)) and right or left-b.T.w
        local oy=y-b.T.h*0.45
        if not rightFits and not leftFits then
            ox=x-b.T.w/2
            oy=y<G.ROOM.T.h/2 and y+0.28 or y-b.T.h-0.28
        end
        put(b,ox,oy)
    end
    local function content(v)
        local cfg=v.config
        if not cfg then return end
        if v.UIT==G.UIT.T then return cfg.text end
        if v.UIT==G.UIT.O then
            local o=cfg.object
            if type(cfg.text)=="string" then return cfg.text end
            if type(o)=="table" and type(o.string)=="string" then return o.string end
        end
    end
    local function sourceId(box)
        local c=box and box.parent
        return book.owner(c and c.config and c.config.center)
    end
    local function popup_terms()
        local list,seen,walked={},{},{}
        local function add(e)
            if not seen[e.title] then seen[e.title]=true;list[#list+1]=e end
        end
        local function walk(v,level,id)
            if type(v)~="table" or level>32 or walked[v] or v.REMOVED or v.stfx_depth
                or (v.states and not v.states.visible) then return end
            walked[v]=true
            if v.UIRoot then walk(v.UIRoot,level+1,sourceId(v) or id);return end
            if not v.UIT then return end
            local s=content(v)
            if s then book.each(s,v.config.colour,v.parent and v.parent.config and v.parent.config.colour,add,id) end
            if v.children then
                for _,child in ipairs(v.children) do walk(child,level+1,id) end
                walk(v.children.info,level+1,id)
            end
        end
        if frameHit and frameHit.depth==1 then add(frameHit.entry) end
        for _,box in ipairs(G.I.POPUP) do walk(box,0) end
        return list
    end
    local function page(direction)
        trim(0)
        local m=menu
        close(m.box)
        local function count() return math.ceil(#m.groups[m.group].entries/10) end
        m.page=m.page+direction
        if m.page>count() then m.group=m.group%#m.groups+1;m.page=1
        elseif m.page<1 then m.group=(m.group-2)%#m.groups+1;m.page=count() end
        m.box=build(ui.index(m.groups[m.group],m.page,m.snapshot),0)
        put(m.box,m.x or (G.ROOM.T.w-m.box.T.w)*0.5,m.y or (G.ROOM.T.h-m.box.T.h)*0.5)
        m.x,m.y=m.box.T.x,m.box.T.y
        waiting=nil
    end
    local function open()
        local list=popup_terms()
        hold.release()
        reset()
        hold.suspended=true
        menu={groups={},group=1,page=1,snapshot=#list>0}
        if #list>0 then menu.groups[1]={title="当前说明",entries=list} end
        for _,g in ipairs(book.groups) do menu.groups[#menu.groups+1]=g end
        for _,g in ipairs(book.extensions()) do menu.groups[#menu.groups+1]=g end
        page(0)
    end
    G.FUNCS.stfx_browse=function(e)
        if menu and e.UIBox==menu.box then action={key=e.config.stfx_action,entry=e.config.stfx_term} end
    end

    -- Keep the original UI tree and its native hitboxes intact. Lookup work is
    -- done only for the text directly under the pointer, not every visible line.
    local function inspect(v,s,box)
        local cfg=v.config
        if not cfg or not v.states.visible or v.REMOVED or cfg.vert or not s then return end
        local depth=box and box.stfx_depth
        if depth==nil and menu then return end
        
        if cfg.detailed_tooltip or cfg.on_demand_tooltip or cfg.tooltip then hit=nil;return end
        if v.inside_overflow_boundaries and not v:inside_overflow_boundaries(G.CURSOR.T) then return end
        local t=v.VT
        local entry=cfg.stfx_term
        if not depth and not entry then
            local bg=v.parent and v.parent.config and v.parent.config.colour
            local font=cfg.font or (cfg.lang and cfg.lang.font) or G.LANG.font
            entry=book.hit(s,(px-t.x)/math.max(0.001,t.w),font.FONT or G.LANG.font.FONT,cfg.colour,bg,sourceId(hold.pinned()))
        end
        if entry and (depth or 0)<3 then
            hit={entry=entry,depth=(depth or 0)+1,box=box,x=px,y=py}
        else hit=nil end
    end
    -- No per-element draw hooks. Walk just the hovered pinned box or the
    -- explicit F6 reader. A static cursor reuses the previous result.
    local lastBox,lastX,lastY,lastAt
    local function scan(box,x,y,now)
        if not box or box.REMOVED or not box.UIRoot then lastBox=nil;return end
        if box==lastBox and x==lastX and y==lastY and now-lastAt<0.10 then return hit end
        lastBox,lastX,lastY,lastAt=box,x,y,now
        px,py,hit=x,y,nil
        local function visit(node,level)
            if not node or level>32 or node.REMOVED or not node.states or not node.states.visible then return end
            if node.UIT==G.UIT.T or node.UIT==G.UIT.O then
                if inside(node.VT,x,y) then inspect(node,content(node),box) end
            elseif node.children then
                for _,child in ipairs(node.children) do visit(child,level+1) end
            end
        end
        visit(box.UIRoot,0)
        return hit
    end
    hold.onRelease=function()
        if not menu then
            waiting,hit,frameHit,lastBox=nil,nil,nil,nil
            trim(0)
        end
    end
    local prepared=false
    local function update()
        local down=love.keyboard.isDown("f6")
        local toggle=down and not keyDown
        keyDown=down
        if stage~=G.STAGE or overlay~=G.OVERLAY_MENU or room~=G.ROOM or state~=G.STATE
            or paused~=G.SETTINGS.paused or mode~=mod.config.mode then
            reset()
            stage,overlay,room,state,paused,mode=G.STAGE,G.OVERLAY_MENU,G.ROOM,G.STATE,G.SETTINGS.paused,mod.config.mode
        end
        local c=G.CONTROLLER
        if mode==3 or G.SETTINGS.language~="zh_CN" or not (c and G.CURSOR and G.ROOM_ATTACH and room and G.LANG and G.I and G.I.POPUP)
            or G.screenwipe or G.STATE==G.STATES.SPLASH or c.text_input_hook or G.debug_tooltip_toggle then
            if menu or waiting or layers[1] then reset() end
            return
        end
        if not prepared and G.STAGE==G.STAGES.MAIN_MENU then prepared=book.prepare() end
        if menu and menu.box.REMOVED then reset() end
        if toggle then if menu then reset() else open() end;return end
        local x,y=pointer()
        local now=love.timer.getTime()
        if action then
            local a=action;action=nil
            if a.key=="close" then reset()
            elseif a.key=="term" and a.entry then show(a.entry,1,x,y)
            elseif menu then page(a.key=="prev" and -1 or 1) end
            return
        end
        if not c.HID.pointer or (c.dragging and c.dragging.target) then waiting=nil;trim(0);return end
        if not menu and not hold.pinned() then
            if waiting or layers[1] or frameHit then hold.onRelease() end
            return
        end
        local over=0
        for i,b in ipairs(layers) do
            if b.REMOVED then trim(i-1);break end
            b.stfx_crossing=nil
            if inside(b.T,x,y) then over=i end
        end
        local target=layers[over] or (menu and inside(menu.box.T,x,y) and menu.box)
            or (not menu and hold.at(x,y))
        frameHit=scan(target,x,y,now)
        local h=frameHit
        if h and ((over>0 and h.box~=layers[over]) or (menu and not h.box)
            or (h.depth>1 and layers[h.depth-1]~=h.box)) then h=nil end
        if h then
            if waiting~=h.entry or since==nil then waiting=h.entry;since=now end
            local b=layers[h.depth]
            if b and b.stfx_entry==h.entry then
                if h.depth==1 and not menu then b.stfx_source=h.box end
                over=math.max(over,h.depth)
            elseif now-since>=(h.depth>1 and 0.18 or 0.32) then
                show(h.entry,h.depth,x,y,h.box)
                over=h.depth
            end
        else waiting=nil end
        -- Keep the path to the hovered word, not every old descendant.
        -- Test the deepest leaf first so the whole path closes in one update.
        for i=1,over do layers[i].stfx_seen=now end
        for i=#layers,over+1,-1 do
            local b=layers[i]
            if now-b.stfx_seen<exit_delay(b.stfx_anchor,b.T,x,y) then
                b.stfx_crossing=true
                break
            end
            trim(i-1)
        end
    end
    local oldUpdate=Game.update
    function Game:update(...)
        local result=oldUpdate(self,...)
        if not failed then
            local ok,err=pcall(update)
            if not ok then failure(err) end
        end
        return result
    end
end

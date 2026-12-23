-- A single in-memory dwell latch. Before it fires the game's tooltip remains
-- transient: no delayed dismissal and no mouse/key event handlers.
return function(mod,exitDelay)
    local api={}
    local current
    local durations={0.45,0.75,1.10}
    local function enabled()
        local c=G.CONTROLLER
        return not api.suspended and mod.config.hover_read~=false and mod.config.mode~=3
            and c and c.HID and c.HID.pointer and not c.HID.touch and not c.HID.controller
            and G.ROOM and G.CURSOR and not G.screenwipe and not c.text_input_hook
            and not G.debug_tooltip_toggle and not c.is_cursor_down
            and not (c.dragging and c.dragging.target)
    end
    local function live(s)
        local o,b=s.owner,s.box
        return not o.REMOVED and not b.REMOVED and o.children and o.children.h_popup==b
    end
    local function context(s)
        local c=s.owner
        return live(s) and s.overlay==G.OVERLAY_MENU and s.stage==G.STAGE and s.room==G.ROOM
            and s.state==G.STATE and s.paused==G.SETTINGS.paused and s.area==c.area
            and c.config and c.config.center==s.center and c.facing=='front'
            and c.states.visible and s.box.states.visible and not c.no_ui
    end
    local function cancel(close)
        local s=current
        current=nil
        if not s then return end
        if live(s) then
            if close then
                s.owner.children.h_popup=nil
                s.box:remove()
            else
                s.box.states.collide.can=s.collide
                s.box.states.drag.can=s.drag
            end
        end
        if s.pinned and api.onRelease then api.onRelease() end
    end
    function api.release() cancel(current and current.pinned) end
    function api.pinned() return current and current.pinned and current.box or nil end
    local function covers(obj,x,y)
        local t=obj and (obj.VT or obj.T)
        return t and not obj.REMOVED and obj.states.visible and
            x>=t.x and y>=t.y and x<=t.x+t.w and y<=t.y+t.h
    end
    local function related(b,root)
        for _=1,12 do
            if not b or b.REMOVED then break end
            if b==root then return true end
            b=b.stfx_source or (b.parent and b.parent.UIBox)
        end
        return false
    end
    local function at(b,x,y)
        local rows=b.UIRoot and b.UIRoot.children
        if rows then
            for _,r in ipairs(rows) do
                local side=r.children and r.children.info
                if covers(side,x,y) then return side end
            end
        end
        if covers(b,x,y) then return b end
    end
    function api.at(x,y)
        local root=api.pinned()
        if not root then return end
        local boxes=G.I.POPUP
        for i=#boxes,1,-1 do
            local b=boxes[i]
            if related(b,root) then
                local target=at(b,x,y)
                if target then return target end
            end
        end
        return at(root,x,y)
    end
    local function gap(s,x,y)
        local t=s.box.VT or s.box.T
        local wait=exitDelay(s.owner.VT or s.owner.T,t,x,y)
        for _,row in ipairs(s.box.UIRoot.children or {}) do
            local side=row.children and row.children.info
            if side and not side.REMOVED then wait=math.max(wait,exitDelay(t,side.VT or side.T,x,y)) end
        end
        for _,b in ipairs(G.I.POPUP) do
            if b~=s.box and related(b,s.box) and b.parent then
                if b.stfx_crossing then return 0.25 end
                wait=math.max(wait,exitDelay(b.stfx_anchor or b.parent.VT or b.parent.T,b.VT or b.T,x,y))
            end
        end
        return wait
    end
    local function isCard(c)
        return c and c.area and c.config and c.config.center and c.ability and c.facing=='front'
            and not c.no_ui and not c.REMOVED and c.states.visible and c.children
            and c.children.h_popup and not c.children.h_popup.REMOVED
            and c.children.h_popup.UIRoot and c.children.h_popup.parent==c
    end
    -- Keep action buttons on the card's free side, including shop lock buttons.
    local align=Card.align_h_popup
    function Card:align_h_popup(...)
        local a=align(self,...)
        if not a or not enabled() or a.major~=self or not self.highlighted then return a end
        local kids=self.children
        if kids.buy_button or kids.ltd_button or kids.use_button or kids.sell_button or kids.select_button then
            if self.T.y>G.CARD_H*1.55 then
                a.type='tm'; a.offset={x=0,y=-0.16}
            elseif kids.use_button and a.type=='bm' then
                a.offset.y=math.max(a.offset.y or 0,0.74)
            elseif kids.ltd_button and a.type=='cr' and kids.ltd_button.T then
                a.offset.x=math.max(a.offset.x or 0,kids.ltd_button.T.w+0.10)
            end
        end
        return a
    end

    -- Only this exact card/box can survive a stop_hover. Cryptid also asks
    -- force_popup from Card:move; never use selection as a substitute for dwell.
    local stop=Node.stop_hover
    function Node:stop_hover(...)
        local s=current
        if s and self==s.owner then
            if s.pinned and enabled() and context(s) then return end
            cancel(false)
        end
        return stop(self,...)
    end
    local force=Card.force_popup
    if force then
        function Card:force_popup(...)
            if current and current.pinned and self==current.owner and context(current) then return true end
            if enabled() and self.children and self.children.h_popup then return false end
            return force(self,...)
        end
    end
    -- UIBox collision is off for ordinary hover, even if another mod turns it
    -- on every Card:move. Only filter the live popup, never replay clicks.
    local collision=Controller.get_cursor_collision
    function Controller:get_cursor_collision(point,...)
        local s=current
        if s and live(s) then
            s.box.states.collide.can=s.pinned==true
            if s.pinned then s.box.states.drag.can=false end
        end
        local result=collision(self,point,...)
        if not s or not live(s) or not G.ROOM then return result end
        local x,y=point.x-G.ROOM.T.x,point.y-G.ROOM.T.y
        local inside=s.pinned and api.at(x,y) or at(s.box,x,y)
        if not inside then return result end
        local list=self.collision_list
        local hasButton=false
        for _,v in ipairs(list) do
            local cfg=v.config
            if cfg and (cfg.button or cfg.button_UIE) and not v.under_overlay
                and (not G.OVERLAY_MENU or v.created_on_pause or v.UIBox==G.OVERLAY_MENU)
                and not related(v.UIBox or v,s.box) then
                hasButton=true; break
            end
        end
        for i=#list,1,-1 do
            local v=list[i]
            local popup=related(v.UIBox or v,s.box)
            if (popup and (hasButton or not s.pinned)) or
               (not popup and s.pinned and not hasButton and v~=s.owner) then
                table.remove(list,i)
            end
        end
        if hasButton then cancel(true) end
        return result
    end

    local function update()
        local s=current
        if not enabled() or (s and not context(s)) then
            if s then cancel(s.pinned or not context(s)) end
            return
        end
        local c=G.CONTROLLER
        local target=c.hovering and c.hovering.target
        local x,y=G.CURSOR.T.x-G.ROOM.T.x,G.CURSOR.T.y-G.ROOM.T.y
        local now=love.timer.getTime()
        if s and s.pinned then
            if target==s.owner or api.at(x,y) then s.last=now; return end
            if isCard(target) or now-s.last>=gap(s,x,y) then cancel(true) end
            return
        end
        if not isCard(target) or (G.SETTINGS.paused and not target.created_on_pause
            and not target.area.config.collection) then
            if s then cancel(false) end
            return
        end
        if not s or s.owner~=target or s.box~=target.children.h_popup then
            if s then cancel(false) end
            local box=target.children.h_popup
            s={owner=target,box=box,stage=G.STAGE,room=G.ROOM,overlay=G.OVERLAY_MENU,
                state=G.STATE,paused=G.SETTINGS.paused,area=target.area,center=target.config.center,
                x=x,y=y,since=now,collide=box.states.collide.can,drag=box.states.drag.can}
            current=s
        end
        if (x-s.x)^2+(y-s.y)^2>0.12^2 then s.x,s.y,s.since=x,y,now end
        local total=durations[mod.config.hold_speed] or 0.75
        local quiet=math.min(0.25,total*0.36)
        s.progress=(now-s.since-quiet)/(total-quiet)
        if s.progress>=1 then
            s.pinned=true;s.last=now;s.done=now
            s.box.states.collide.can=true;s.box.states.drag.can=false
        end
    end
    local old=Game.update
    function Game:update(...)
        local result=old(self,...)
        if not api.failed then
            local ok,err=pcall(update)
            if not ok then
                api.failed=true;api.suspended=true
                pcall(cancel,true)
                print('[JokerIndex] Dwell disabled: '..tostring(err))
            end
        end
        return result
    end
    -- Draw directly after the game canvas. No UIBox, hover node or input hitbox.
    local draw=Game.draw
    function Game:draw(...)
        local result=draw(self,...)
        local s=current
        if not s or not s.progress or s.progress<=0 or (s.pinned and love.timer.getTime()-s.done>0.22)
            or not live(s) then return result end
        local lg=love.graphics
        local scale=G.TILESCALE*G.TILESIZE
        local r=math.max(7,math.min(17,scale*0.135))
        local x,y=G.CURSOR.T.x*scale+1.9*r,G.CURSOR.T.y*scale+2.0*r
        if x+r*1.4>lg.getWidth() then x=x-3.8*r end
        if y+r*1.4>lg.getHeight() then y=y-4*r end
        lg.push('all');lg.origin()
        lg.setColor(0.05,0.09,0.12,0.86); lg.circle('fill',x,y,1.22*r)
        lg.setLineWidth(math.max(2,r*0.25))
        lg.setColor(1,1,1,0.23);lg.circle('line',x,y,r*0.85)
        if s.pinned then
            lg.setColor(0.35,1,0.66,1); lg.circle('line',x,y,r*0.85)
            lg.line(x-r*0.43,y,x-r*0.1,y+r*0.31,x+r*0.41,y-r*0.35)
        else
            lg.setColor(1,0.78,0.32,1)
            lg.arc('line','open',x,y,r*0.85,-math.pi/2,-math.pi/2+2*math.pi*s.progress,40)
        end
        lg.pop()
        return result
    end
    return api
end

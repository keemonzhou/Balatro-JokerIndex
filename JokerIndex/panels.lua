-- Balatro UIBox primitives only. No font/texture replacement or global recolouring.
return function(mod,book)
    local ui={}
    local function text(s,scale,colour,term,shadow)
        return {n=G.UIT.T,config={text=s,scale=scale,colour=colour,stfx_term=term,shadow=shadow}}
    end
    local function row(nodes,props)
        props=props or {}
        props.align=props.align or "cm"
        return {n=G.UIT.R,config=props,nodes=nodes}
    end
    local function line(s,scale,colour)
        return row({text(s,scale,colour)},{padding=0.018,maxw=6.3})
    end
    local categories={
        ["计分入门"]="CHIPS",["牌与回合"]="GREEN",["版本与贴纸"]="PURPLE",["增强与蜡封"]="RED",
        ["消耗牌与商店"]="MONEY",["标签与稀有度"]="PURPLE",["扑克牌型"]="BLUE",
        ["模组与操作"]="GREEN",["读懂卡面"]="GOLD",["原版赌注"]="ORANGE"
    }
    local inks={
        ["筹码"]="CHIPS",["乘筹码"]="CHIPS",["指数筹码"]="CHIPS",["出牌"]="CHIPS",
        ["倍率"]="MULT",["乘倍率"]="MULT",["加倍率"]="MULT",["指数倍率"]="MULT",["弃牌"]="MULT",
        ["代码牌"]="GREEN",["几率"]="GREEN",["概率"]="GREEN",["利息"]="MONEY",["美元"]="MONEY",
        ["金钱"]="MONEY",["资金"]="MONEY",["塔罗牌"]="PURPLE",["幻灵牌"]="BLUE",["版本"]="PURPLE",
        ["故障"]="PURPLE",["随机化"]="PURPLE",["负片"]="PURPLE",["蜡封"]="GOLD",["优惠券"]="ORANGE",
        ["Python"]="GREEN",["隐者"]="PURPLE",["成长值"]="GREEN",["原数值"]="CHIPS",
        ["小丑牌"]="ORANGE",["小丑槽位"]="ORANGE",["手牌上限"]="BLUE",["选牌上限"]="BLUE",
        ["消耗牌"]="PURPLE",["消耗牌槽位"]="PURPLE",["星球牌"]="BLUE",["补充包"]="ORANGE",
        ["标签"]="ORANGE",["赌徒标签"]="GREEN",["灵魂"]="PURPLE",["真理之门"]="ETERNAL",
        ["红色蜡封"]="RED",["蓝色蜡封"]="BLUE",["绿色蜡封"]="GREEN",["紫色蜡封"]="PURPLE",
        ["金色蜡封"]="GOLD",["金币牌"]="MONEY",["钢铁牌"]="JOKER_GREY",["玻璃牌"]="CHIPS",
        ["永恒"]="ETERNAL",["易腐"]="PURPLE",["租赁"]="MONEY",["摧毁"]="RED",["削弱"]="RED",
        ["普通"]="BLUE",["罕见"]="GREEN",["稀有"]="RED",["传说"]="PURPLE",["史诗"]="ETERNAL",
        ["首领盲注"]="RED",["底注"]="ORANGE",["晋升牌型"]="ORANGE",["重新触发"]="GREEN",
        ["触发"]="GREEN",["复制"]="GREEN",["随机"]="GREEN",["免费"]="GREEN",["放逐"]="RED"
    }
    local suits={["红桃"]="RED",["红心"]="RED",["黑桃"]="JOKER_GREY",
        ["方片"]="ORANGE",["方块"]="ORANGE",["梅花"]="BLUE",["草花"]="BLUE"}
    local function inkFor(title,group)
        return inks[title] or categories[group] or "GOLD"
    end
    local function theme(group,title)
        local c=G.C
        local tint=c[inkFor(title,group)]
        -- Match the native shop and HUD, but cap the brightness of the blind
        -- colour so text remains readable even on pale modded blinds.
        local blind=(c.DYN_UI and c.DYN_UI.BOSS_MAIN) or c.L_BLACK
        local frame=mix_colours(blind,c.BLACK,0.32)
        return {
            frame=darken(frame,0.22),well=darken(c.BLACK,0.48),
            head=darken(mix_colours(tint,frame,0.45),0.26),
            edge=lighten(mix_colours(tint,frame,0.62),0.25),
            rule=mix_colours(tint,c.BLACK,0.46),
            muted=lighten(c.JOKER_GREY,0.22),
            accent=lighten(tint,0.46)
        }
    end
    local function panel(nodes,p)
        return {n=G.UIT.ROOT,config={align="cm",r=0.15,padding=0.085,colour=p.frame,
            shadow=true,emboss=0.075,outline=0.8,outline_colour=p.edge,line_emboss=0.55},nodes=nodes}
    end
    local function heading(label,p)
        return row({text(label,0.395,G.C.WHITE,nil,true)},
            {minw=3.35,maxw=6.15,padding=0.066,r=0.10,colour=p.head,emboss=0.045})
    end
    local function well(nodes,p)
        return row({{n=G.UIT.C,config={align="cm",padding=0.046},nodes=nodes}},
            {padding=0.105,r=0.11,colour=p.well})
    end
    local function button(label,action,colour,entry)
        return {n=G.UIT.C,config={align="cm",padding=0.082,r=0.10,colour=colour,button="stfx_browse",
            hover=true,shadow=true,stfx_action=action,stfx_term=entry,minw=1.12,emboss=0.04},nodes={
            text(label,0.30,G.C.WHITE,entry,true)
        }}
    end

    local noStart="，。！？；：、）”」》％"
    local noEnd="「（《“"
    local protected={}
    for word in ("一张 一次 每次 每张 当前 系数 数值 获得 例如 通常 成长 效果 触发 之间"):gmatch("%S+") do
        protected[word]=true
    end
    -- Minimize raggedness across the whole paragraph. Prefer sentence breaks,
    -- without leaving closing punctuation or a short orphan on a line of its own.
    local function breaks(tokens)
        local n,limit=#tokens,5.82
        local cost,nextLine={[n+1]=0},{}
        for i=n,1,-1 do
            local used,best=0,math.huge
            for j=i,n do
                local t=tokens[j]
                used=used+t.w
                if j>i and used>limit and not (t.punct and used<=6.1) then break end
                local penalty=0
                if j<n then
                    if tokens[j+1].punct or noEnd:find(t.s,1,true) then penalty=50
                    elseif t.s=="。" or t.s=="！" or t.s=="？" then penalty=0
                    elseif t.punct then penalty=0.8
                    else penalty=3.5 end
                end
                local score=cost[j+1]+7+(limit-used)^2+penalty
                if score<best then best=score;nextLine[i]=j+1 end
            end
            cost[i]=best
        end
        return nextLine
    end
    -- Leave the displayed alias intact but use the canonical term's colour and
    -- link target. Some short aliases also occur inside unrelated Chinese prose.
    local function inline(s,pos,rest,e)
        local entry,last=book.at(s,pos,e.id)
        if not entry then return end
        local word=s:sub(pos,last)
        if (word=="同花" and rest:find("^同花色")) or (word=="牌组" and rest:find("^牌组成"))
            or (word=="打出的牌" and rest:find("^打出的牌型")) or rest:find("^三张同点数")
            or (word=="普通" and not rest:find("^普通小丑") and e.title~="罕见")
            or (word=="当前" and not rest:find("^当前×") and not rest:find("^当前倍率") and not rest:find("^当前筹码"))
            or (word=="重掷" and e.title=="随机化")
            or (word:find("%a$") and s:sub(last+1,last+1):find("%a")) then return end
        if e.title=="随机化" and (word=="增强" or word=="削弱") then
            return word,word=="增强" and "GREEN" or "RED"
        end
        return word,suits[word] or inkFor(entry.title,entry.category),entry
    end
    -- Keep decimal values, Latin names and common game terms together. Widths
    -- use the current Chinese font, not a fixed character count.
    local function paragraph(body,s,scale,base,e,allowLinks)
        local f=G.LANG.font
        local unit=f.squish*scale*f.FONTSCALE/G.TILESIZE
        local function width(str) return f.FONT:getWidth(str)*unit end
        local tokens={}
        local function token(str,ink,link)
            tokens[#tokens+1]={s=str,w=width(str),ink=ink,link=link,punct=noStart:find(str,1,true)}
        end
        local pos=1
        while pos<=#s do
            local rest=s:sub(pos)
            local v,ink,target=inline(s,pos,rest,e)
            if not v then
                v=rest:match("^%d+/%d+") or rest:match("^%(%+%d+%)") or rest:match("^[%+%-Xx%$%^]?%d+%.?%d*%%?")
                    or rest:match("^×%d+%.?%d*%%?")
                if v then
                    ink="GOLD"
                    if v:find("/",1,true) or v:find("%%$") and rest:sub(#v+1):find("^几率") then
                        ink="GREEN";target=book.names["几率"]
                    elseif v:find("^%(%+") then
                        ink="ORANGE";target=book.names["晋升牌型"]
                    end
                else
                    local pair=rest:sub(1,6)
                    v=protected[pair] and pair or rest:match("^[A-Za-z]+") or rest:match("^[\1-\127\194-\244][\128-\191]*")
                end
                if not v then return end
            end
            token(v,ink,allowLinks and target and target.title~=e.title and target or nil)
            pos=pos+#v
        end
        local nextLine=breaks(tokens)
        local i=1
        while i<=#tokens do
            local j=nextLine[i]
            local runs={}
            for k=i,j-1 do
                local t=tokens[k]
                local prev=runs[#runs]
                if prev and prev.ink==t.ink and prev.link==t.link then
                    prev.s=prev.s..t.s
                else runs[#runs+1]=t end
            end
            local parts={}
            for _,r in ipairs(runs) do
                local col=r.ink and lighten(G.C[r.ink],r.ink=="PURPLE" and 0.55 or 0.32) or base
                parts[#parts+1]=text(r.s,scale,col,r.link)
            end
            body[#body+1]=row(parts,{padding=0,maxw=6.1})
            i=j
        end
    end
    function ui.entry(e,depth)
        local p=theme(e.category,e.title)
        local body={}
        local detailed=mod.config.mode==1
        local linksEnabled=detailed and depth<3
        paragraph(body,e.brief,0.35,G.C.WHITE,e,depth<3)
        if detailed and e.detail then
            body[#body+1]=row({{n=G.UIT.B,config={w=2.55,h=0.035,colour=p.rule}}},{padding=0.065})
            paragraph(body,e.detail,0.314,p.muted,e,linksEnabled)
        end
        local rows={heading(e.label or e.title,p),well(body,p)}
        if linksEnabled then
            local links={text("相关",0.265,p.muted)}
            for _,label in ipairs(e.links) do
                local entry=book.names[label]
                if entry then
                    links[#links+1]={n=G.UIT.C,config={align="cm",padding=0.077,r=0.07,colour=p.well},
                        nodes={text(label,0.29,G.C.GOLD,entry,true)}}
                end
            end
            if #links>1 then rows[#rows+1]=row(links,{padding=0.072,maxw=6.1}) end
        end
        return panel(rows,p)
    end
    function ui.index(group,page,hasSnapshot)
        local p=theme(group.title)
        local items=group.entries
        local count=math.ceil(#items/10)
        local rows={
            heading("新手百科",p),
            row({text(group.title,0.32,p.accent,nil,true),text(page.." / "..count,0.285,G.C.GOLD)},
                {padding=0.09,r=0.1,colour=p.well})
        }
        local tiles={}
        for i=(page-1)*10+1,math.min(page*10,#items),2 do
            local cells={}
            for j=i,math.min(i+1,#items) do
                local e=items[j]
                local b=button(e.label or e.title,"term",mix_colours(p.head,G.C.L_BLACK,0.43),e)
                b.config.minw=2.66;b.config.maxw=3.1
                cells[#cells+1]=b
            end
            tiles[#tiles+1]=row(cells,{padding=0.068})
        end
        rows[#rows+1]=well(tiles,p)
        rows[#rows+1]=row({button("上一页","prev",G.C.BLUE),button("下一页","next",G.C.BLUE),
            button("关闭","close",G.C.RED)},{padding=0.065})
        rows[#rows+1]=line(hasSnapshot and "已摘录当前提示，翻页可看全部分类" or "悬停查词，翻页切换分类",0.255,p.muted)
        return panel(rows,p)
    end
    G.FUNCS.stfx_set_mode=function(e)
        if e and e.to_key and e.to_key>=1 and e.to_key<=3 then
            mod.config.mode=e.to_key
            SMODS.save_mod_config(mod)
        end
    end
    G.FUNCS.jix_speed=function(e)
        if e and e.to_key and e.to_key>=1 and e.to_key<=3 then
            mod.config.hold_speed=e.to_key
            SMODS.save_mod_config(mod)
        end
    end
    mod.config_tab=function()
        local p=theme("模组与操作")
        local function toggle(label,key)
            return create_toggle({label=label,label_scale=0.34,scale=0.80,w=4.3,
                ref_table=mod.config,ref_value=key,callback=function() SMODS.save_mod_config(mod) end})
        end
        return {n=G.UIT.ROOT,config={align="cm",padding=0.09,colour=G.C.CLEAR},nodes={
            row({text(mod.display_name,0.44,G.C.WHITE,nil,true),text("内置 "..#book.terms.." 条",0.30,G.C.GOLD)},
                {padding=0.10,r=0.1,colour=p.head,emboss=0.05}),
            toggle("图鉴分类与联动","collection_enabled"),
            toggle("停留后固定说明","hover_read"),
            create_option_cycle({options={"停留 0.45 秒","停留 0.75 秒","停留 1.10 秒"},current_option=mod.config.hold_speed,
                colour=G.C.GREEN,opt_callback="jix_speed",w=4.9,scale=0.81}),
            create_option_cycle({options={"百科：详细","百科：简洁","百科：关闭"},current_option=mod.config.mode,
                colour=G.C.BLUE,opt_callback="stfx_set_mode",w=4.9,scale=0.81}),
            well({
                line("圆环完成后，移入说明框查词。移开自动收起。",0.28,G.C.WHITE),
                line("F6 摘录当前说明或打开目录，再按一次关闭。",0.28,p.muted)
            },p)
        }}
    end
    return ui
end

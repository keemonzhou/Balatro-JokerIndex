local mod=SMODS.current_mod
local function load(path)
    return assert(SMODS.load_file(path,mod.id))()
end
load('collection.lua')
-- Only one owner of the popup lifecycle may run at a time.
if SMODS.Mods.SelectedTooltipFix and SMODS.Mods.SelectedTooltipFix.can_load then
    sendWarnMessage('Disable SelectedTooltipFix to enable the integrated guide.',mod.id)
    return
end
local book=load('lexicon.lua')(load('terms.lua'),load('library.lua'),SMODS.Mods)
local ui=load('panels.lua')(mod,book)
local delay=load('exit_delay.lua')
local hold=load('hover.lua')(mod,delay)
load('reader.lua')(mod,book,ui,delay,hold)

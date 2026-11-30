local playback = 'Playback'
local mympv = 'mympv'
local actions = {
    {playback, 'Play / pause', 'cycle pause'},
    {playback, 'Seek backward 5s', 'seek %-5'},
    {playback, 'Seek forward 5s', 'seek 5'},
    {playback, 'Fullscreen', 'cycle fullscreen'},
    {playback, 'Mute', 'cycle mute'},
    {mympv, 'Smart next', 'script%-binding SmartSkip/smart%-next%d*'},
    {mympv, 'Smart previous', 'script%-binding SmartSkip/smart%-prev%d*'},
    {mympv, 'Skip to silence', 'script%-binding SmartSkip/silence%-skip%d*'},
    {mympv, 'History', 'script%-binding SimpleHistory/open%-list%d*'},
    {mympv, 'Clipboard history', 'script%-binding SmartCopyPaste_II/open%-list%d*'},
    {mympv, 'Copy with timestamp', 'script%-binding SmartCopyPaste_II/copy%d*'},
    {mympv, 'Paste', 'script%-binding SmartCopyPaste_II/paste%d*'},
    {mympv, 'Undo seek', 'script%-binding UndoRedo/undo', 'script%-binding UndoRedo/undoCaps'},
    {mympv, 'Redo seek', 'script%-binding UndoRedo/redo', 'script%-binding UndoRedo/redoCaps'},
    {mympv, 'Video quality', 'script%-binding quality_menu/video_formats_toggle'},
    {mympv, 'Audio quality', 'script%-binding quality_menu/audio_formats_toggle'},
}

local prefixes = {
    ['osd-auto'] = true, ['no-osd'] = true, ['osd-bar'] = true,
    ['osd-msg'] = true, ['osd-msg-bar'] = true, repeatable = true,
    nonrepeatable = true, nonscalable = true, ['raw'] = true,
    ['expand-properties'] = true, async = true, sync = true,
}
local media_keys = {PAUSE = true, PLAY = true, PLAYPAUSE = true, MUTE = true}

local function normalize(cmd)
    cmd = (cmd or ''):gsub('%s+', ' '):match('^ *(.-) *$')
    while prefixes[cmd:match('^%S+')] do
        cmd = cmd:match('^%S+ *(.*)$')
    end
    local amount, flags = cmd:match('^seek ([+-]?5) (.+)$')
    if amount then
        for flag in flags:gmatch('[^+ ]+') do
            if flag ~= 'relative' and flag ~= 'exact' and flag ~= 'keyframes' then
                return cmd
            end
        end
        cmd = 'seek ' .. amount
    end
    return cmd == 'seek +5' and 'seek 5' or cmd
end

local function collect_rows(bindings)
    local winners = {}
    for _, binding in ipairs(bindings or {}) do
        local previous = winners[binding.key]
        if binding.priority >= 0 and (not previous
            or (previous.is_weak and not binding.is_weak)
            or (binding.is_weak == previous.is_weak and binding.priority > previous.priority)) then
            winners[binding.key] = binding
        end
    end

    local commands = {}
    for key, binding in pairs(winners) do
        commands[key] = normalize(binding.cmd)
    end
    local rows = {}
    for _, action in ipairs(actions) do
        local group, label = action[1], action[2]
        local aliases = {}
        for key, cmd in pairs(commands) do
            local button = key:match('[^+]+$')
            if group ~= playback or not (media_keys[button] or (button and button:match('^MBTN_'))) then
                for i = 3, #action do
                    if cmd:match('^' .. action[i] .. '$') then
                        local folded = key:lower()
                        if not aliases[folded] or key > aliases[folded] then
                            aliases[folded] = key
                        end
                        break
                    end
                end
            end
        end
        local keys = {}
        for _, key in pairs(aliases) do keys[#keys + 1] = key end
        table.sort(keys, function(a, b) return a:lower() < b:lower() end)
        if #keys > 0 then rows[#rows + 1] = {group = group, label = label, keys = keys} end
    end
    return rows
end

local overlay = mp.create_osd_overlay('ass-events')
overlay.res_x, overlay.res_y = 1280, 720
local visible = false
local switching, queued

local function stats_visible()
    -- shortcut: stats has no visibility property; revisit if mpv changes its temporary bindings.
    for _, binding in ipairs(mp.get_property_native('input-bindings') or {}) do
        if binding.priority >= 0 and binding.owner == 'stats'
            and binding.cmd:find('script-binding stats/__forced_', 1, true) then
            return true
        end
    end
    return false
end

local function switch_stats(target, showing, on_ready)
    switching = true
    mp.commandv('script-binding', 'stats/' .. target)
    -- Stats runs in another Lua script. Wait for its bindings to settle before switching again.
    local function check(attempts)
        local ready = stats_visible() == showing
        if not ready and attempts > 0 then
            mp.add_timeout(0.02, function() check(attempts - 1) end)
            return
        end
        local next_action = queued
        switching, queued = false, nil
        if next_action then next_action()
        elseif ready and on_ready then on_ready() end
    end
    mp.add_timeout(0.02, function() check(49) end)
end

local function close()
    overlay:remove()
    mp.remove_key_binding('close')
    visible = false
end

local function open()
    local rows = collect_rows(mp.get_property_native('input-bindings'))
    local lines = {'{\\an7\\pos(36,30)\\fs23\\bord3\\shad1}{\\fs32\\b1}Cheatsheet{\\b0\\fs23}'}
    local group
    for _, row in ipairs(rows) do
        if row.group ~= group then
            group = row.group
            lines[#lines + 1] = '{\\b1}' .. group .. '{\\b0}'
        end
        lines[#lines + 1] = row.label .. ': ' .. mp.command_native({'escape-ass', table.concat(row.keys, ' / ')})
    end
    if #rows == 0 then lines[#lines + 1] = 'No supported shortcuts are currently bound.' end
    lines[#lines + 1] = '{\\fs19}Press the help shortcut again or Esc to close.'
    overlay.data = table.concat(lines, '\\N')
    overlay:update()
    mp.add_forced_key_binding('ESC', 'close', close)
    visible = true
end

local function toggle()
    if switching then queued = toggle
    elseif visible then close()
    elseif stats_visible() then switch_stats('display-stats-toggle', false, open)
    else open() end
end

local function toggle_full()
    if switching then
        queued = toggle_full
        return
    end
    if visible then close() end
    switch_stats('display-page-4-toggle', not stats_visible())
end

mp.add_key_binding('?', 'toggle', toggle)
mp.add_key_binding(nil, 'full', toggle_full)

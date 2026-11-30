local bindings, visible, stats_visible, stats_request, timer
local handlers = {}
local overlay = {
    update = function()
        assert(not stats_visible, 'Cheatsheet opened over the full viewer')
        visible = true
    end,
    remove = function() visible = false end,
}
local function register(key, name, callback, forced)
    handlers[name] = {key = key, callback = callback, forced = forced}
end
mp = {
    create_osd_overlay = function(format)
        assert(format == 'ass-events')
        return overlay
    end,
    get_property_native = function(name, fallback)
        assert(name == 'input-bindings')
        if stats_visible then
            return {{key = 'ESC', cmd = 'nonscalable script-binding stats/__forced_ESC',
                     owner = 'stats', is_weak = false, priority = 20}}
        end
        return bindings or fallback
    end,
    commandv = function(command, target)
        assert(command == 'script-binding')
        assert(not stats_request, 'sent another stats command before the first took effect')
        stats_request = target
    end,
    add_timeout = function(_, callback) timer = callback end,
    command_native = function(args)
        assert(args[1] == 'escape-ass')
        return args[2]
    end,
    add_key_binding = register,
    add_forced_key_binding = function(key, name, callback)
        register(key, name, callback, true)
    end,
    remove_key_binding = function(name) handlers[name] = nil end,
}

local function bind(key, cmd, priority, is_weak)
    return {key = key, cmd = cmd, priority = priority, is_weak = is_weak == true, section = 'default'}
end
local function expect(label, keys)
    local actual = overlay.data:match(label:gsub('([^%w])', '%%%1') .. ': ([^\\]+)')
    assert(actual == keys, label .. ': expected ' .. tostring(keys) .. ', got ' .. tostring(actual))
end

dofile('scripts/shortcut-help.lua')
local toggle = assert(handlers.toggle)
assert(toggle.key == '?' and not toggle.forced, 'help should be a weak ? binding')
assert(not handlers.close, 'Esc should not be registered when closed')

bindings = {
    bind('SPACE', 'cycle pause', 0, true), bind('SPACE', 'ignore', 15),
    bind('p', 'cycle pause', 0, true), bind('p', '', 15),
    bind('Q', 'cycle pause', 0, true), bind('Q', 'show-progress', 15),
    bind('P', ' no-osd  repeatable cycle   pause ', 15), bind('X', 'cycle pause', -1),
    bind('PAUSE', 'cycle pause', 0, true), bind('PLAY', 'cycle pause', 0, true),
    bind('PLAYPAUSE', 'cycle pause', 0, true), bind('MUTE', 'cycle mute', 0, true),
    bind('MBTN_LEFT_DBL', 'cycle fullscreen', 0, true),
    bind('f', 'cycle mute', 30, true), bind('f', 'cycle fullscreen', 20), bind('f', 'cycle pause', 20),
    bind('F', 'script-binding quality_menu/video_formats_toggle', 15), bind('F', 'cycle fullscreen', 10),
    bind('LEFT', 'seek -5', 0, true), bind('Shift+DOWN', 'osd-msg seek -5 exact', 0, true),
    bind('RIGHT', 'seek  5', 0, true), bind('u', 'seek 5 absolute', 15),
    bind('H', 'nonscalable  script-binding SimpleHistory/open-list2', 20),
    bind('Ctrl+c', 'nonscalable script-binding SmartCopyPaste_II/copy', 20),
    bind('Ctrl+C', 'nonscalable script-binding SmartCopyPaste_II/copy2', 20),
    bind('Meta+c', 'nonscalable script-binding SmartCopyPaste_II/copy3', 20),
    bind('Ctrl+z', 'nonscalable script-binding UndoRedo/undo', 20, true),
    bind('Ctrl+Z', 'nonscalable script-binding UndoRedo/undoCaps', 20, true),
}
toggle.callback()
assert(visible and handlers.close.key == 'ESC')
assert(overlay.data:find('Cheatsheet', 1, true), 'expected the Cheatsheet title')
expect('Play / pause', 'P')
expect('Fullscreen', 'f')
expect('Video quality', 'F')
expect('Mute', nil)
expect('Seek backward 5s', 'LEFT / Shift+DOWN')
expect('Seek forward 5s', 'RIGHT')
expect('History', 'H')
expect('Copy with timestamp', 'Ctrl+c / Meta+c')
expect('Undo seek', 'Ctrl+z')
handlers.close.callback()
assert(not visible and not handlers.close, 'Esc should close and release itself')

bindings = {bind('Alt+/', 'nonscalable script-binding SmartSkip/silence-skip', 20)}
toggle.callback()
expect('Skip to silence', 'Alt+/')
expect('Play / pause', nil)
toggle.callback()
assert(not visible and not handlers.close, '? should close and release Esc')

for _, property in ipairs({false, {}}) do
    bindings = property or nil
    toggle.callback()
    assert(visible and overlay.data:find('No supported shortcuts are currently bound.', 1, true))
    handlers.close.callback()
    assert(not visible and not handlers.close)
end
local function settle_stats()
    local target = assert(stats_request)
    stats_request = nil
    if target == 'stats/display-page-4-toggle' then
        assert(not visible, 'full viewer opened over the Cheatsheet')
        stats_visible = not stats_visible
    elseif target == 'stats/display-stats-toggle' then
        assert(stats_visible, 'tried to dismiss a closed full viewer')
        stats_visible = false
    else
        error('unexpected stats binding ' .. target)
    end
    local callback = assert(timer)
    timer = nil
    callback()
end

local full = assert(handlers.full, 'expected a shared handler for the full viewer')
toggle.callback()
full.callback()
assert(not visible and not handlers.close)
settle_stats()
assert(stats_visible)
toggle.callback()
assert(not visible, 'Cheatsheet must wait for the viewer to close')
settle_stats()
assert(visible and not stats_visible)
full.callback()
toggle.callback() -- Switch back before mpv has finished opening the full viewer.
assert(not visible)
settle_stats()
settle_stats()
assert(visible and not stats_visible)
handlers.close.callback()
full.callback()
settle_stats()
full.callback()
settle_stats()
assert(not visible and not stats_visible, 'full shortcut should still toggle off')
full.callback()
settle_stats()
stats_visible = false -- mpv's own Esc binding closes the viewer.
toggle.callback()
assert(visible and not stats_request, 'Esc must not leave stale full viewer state')
handlers.close.callback()
print('shortcut-help tests passed')

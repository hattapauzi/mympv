--[[
    discord_rpc.lua — Cross-platform Discord Rich Presence for mpv
    Part of mympv (https://github.com/HattaPauzi/mympv)

    Supports Windows, Linux (including Flatpak & Snap Discord), and macOS:
      - Primary backend: LuaJIT FFI directly to Discord local IPC
        (Win32 Named Pipes on Windows, POSIX Unix Domain Sockets on Linux/macOS).
        Zero external dependencies, zero background processes.
      - Fallback backend: On non-LuaJIT POSIX mpv builds (e.g. Debian/Ubuntu
        stock packages linked against liblua5.2), automatically uses Python 3's
        standard library (no pip packages required).

    Configuration: script-opts/discord_rpc.conf
--]]

local mp = require("mp")
local msg = require("mp.msg")
local options = require("mp.options")
local utils = require("mp.utils")

local opts = {
    enabled = true,
    toggle_keybind = "Ctrl+Shift+d",
    client_id = "737663962677510245",
    activity_type = "auto",          -- auto | watching | listening | playing
    status_display_type = "name",    -- name | details | state
    hide_when_idle = false,
    hide_when_paused = false,
    hide_title = false,
    incognito_mode_behavior = "hide", -- hide | mask | ignore
    clean_filename = true,
    show_time = true,
    show_chapter = true,
    show_playlist = true,
    show_pause_state = true,
    large_image = "mpv",
    large_text = "mpv Media Player",
    small_image_playing = "play",
    small_image_paused = "pause",
    small_image_buffering = "buffer",
    small_image_loop = "loop",
    small_image_idle = "stop",
    reconnect_interval = 5,
    update_interval = 2,
    exclude_paths = "",
}

options.read_options(opts, "discord_rpc")

-- ============================================================================
-- Helpers
-- ============================================================================

local IS_WINDOWS = package.config:sub(1, 1) == "\\"
local nonce_counter = 0

local function next_nonce()
    nonce_counter = nonce_counter + 1
    return string.format("mpv-%d-%d", os.time(), nonce_counter)
end

local function pack_u32_le(n)
    local b1 = n % 256
    local b2 = math.floor(n / 256) % 256
    local b3 = math.floor(n / 65536) % 256
    local b4 = math.floor(n / 16777216) % 256
    return string.char(b1, b2, b3, b4)
end

local function unpack_u32_le(s, offset)
    offset = offset or 1
    local b1, b2, b3, b4 = string.byte(s, offset, offset + 3)
    if not b4 then
        return nil
    end
    return b1 + b2 * 256 + b3 * 65536 + b4 * 16777216
end

local function trim(s)
    if type(s) ~= "string" then
        return ""
    end
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function is_finite_number(n)
    return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function is_error_frame(payload)
    if type(payload) ~= "string" or #payload == 0 then
        return false
    end
    local parsed = utils.parse_json(payload)
    return type(parsed) == "table" and parsed.evt == "ERROR"
end

local function utf8_codepoint_count(s)
    local count = 0
    for i = 1, #s do
        local b = string.byte(s, i)
        if b < 128 or b >= 192 then
            count = count + 1
        end
    end
    return count
end

-- Discord Rich Presence requires strings to be 2..128 characters/bytes of valid UTF-8.
local function clamp_discord_string(s, max_bytes)
    if type(s) ~= "string" then
        return nil
    end
    s = trim(s)
    if #s == 0 then
        return nil
    end
    if utf8_codepoint_count(s) < 2 then
        return s .. " "
    end
    max_bytes = max_bytes or 128
    if #s <= max_bytes then
        return s
    end
    local limit = max_bytes - 3
    if limit < 1 then
        return s:sub(1, max_bytes)
    end
    -- Avoid splitting a multi-byte UTF-8 sequence
    local cut = limit
    while cut > 0 do
        local b = string.byte(s, cut + 1)
        if not b or b < 128 or b >= 192 then
            break
        end
        cut = cut - 1
    end
    if cut < 1 then
        cut = limit
    end
    return s:sub(1, cut) .. "..."
end

local function format_timestamp(seconds)
    if not is_finite_number(seconds) or seconds < 0 then
        return nil
    end
    local total = math.floor(seconds)
    local h = math.floor(total / 3600)
    local m = math.floor((total % 3600) / 60)
    local s = total % 60
    if h > 0 then
        return string.format("%d:%02d:%02d", h, m, s)
    end
    return string.format("%02d:%02d", m, s)
end

local MEDIA_EXTENSIONS = {
    mkv = true, mp4 = true, m4v = true, avi = true, webm = true, mov = true,
    flv = true, wmv = true, ts = true, m2ts = true, mpg = true, mpeg = true,
    ogv = true, ["3gp"] = true, mp3 = true, flac = true, ogg = true,
    opus = true, m4a = true, wav = true, aac = true, wma = true, alac = true,
    ape = true, wv = true,
}

local function strip_media_extension(name)
    local stem, ext = name:match("^(.*)%.([%w]+)$")
    if stem and ext and MEDIA_EXTENSIONS[ext:lower()] and #stem > 0 then
        return stem, true
    end
    return name, false
end

local function clean_media_title(raw_title, raw_filename)
    if not raw_title or #raw_title == 0 then
        return raw_title
    end
    if not opts.clean_filename then
        local stem = strip_media_extension(raw_title)
        return stem
    end

    local stem, had_ext = strip_media_extension(raw_title)
    local is_filename_fallback = had_ext or (raw_filename and raw_title == raw_filename)
    if not is_filename_fallback then
        return trim(raw_title)
    end

    local s = stem

    -- Strip leading release group tags like [SubsPlease] or [Judas]
    while true do
        local stripped = s:gsub("^%s*%[[^%]]+%]%s*", "")
        if stripped == s then
            break
        end
        s = stripped
    end

    -- Strip trailing bracketed/parenthesized technical tags (resolution, codec, CRC32, etc.)
    local function is_tech_tag(inner)
        local low = trim(inner):lower()
        if low:match("^%x%x%x%x%x%x%x%x$") or low == "web" then
            return true
        end
        for _, kw in ipairs({
            "2160p", "1080p", "720p", "576p", "480p", "4k", "uhd",
            "x264", "x265", "h264", "h%.264", "h265", "h%.265", "hevc", "av1", "vp9",
            "10bit", "10%-bit", "8bit", "hdr", "hdr10", "dv",
            "bluray", "bdrip", "bd", "web%-dl", "webrip", "hdrip", "dvdrip", "remux",
            "aac", "flac", "opus", "ac3", "eac3", "ddp", "dts", "atmos", "dual audio",
            "multi%-subs?", "subs?", "raw",
        }) do
            if low:find("%f[%w]" .. kw .. "%f[%W]") then
                return true
            end
        end
        return false
    end

    while true do
        local changed = false
        local before, inner = s:match("^(.-)%s*%[([^%]]+)%]%s*$")
        if before and inner and #trim(before) > 0 and is_tech_tag(inner) then
            s = before
            changed = true
        else
            before, inner = s:match("^(.-)%s*%(([^%)]+)%)%s*$")
            if before and inner and #trim(before) > 0 and is_tech_tag(inner) then
                s = before
                changed = true
            end
        end
        if not changed then
            break
        end
    end

    -- Replace dot/underscore separators when filename doesn't use spaces
    if not s:find(" ") then
        s = s:gsub("[._]+", " ")
    else
        s = s:gsub("_+", " ")
    end

    -- Trim trailing scene release tags (e.g. "1080p BluRay x265-GROUP")
    local cut_patterns = {
        "%s+2160[pP]%f[%A].*$",
        "%s+1080[pP]%f[%A].*$",
        "%s+720[pP]%f[%A].*$",
        "%s+480[pP]%f[%A].*$",
        "%s+[Bb][Ll][Uu][Rr][Aa][Yy]%f[%A].*$",
        "%s+[Bb][Dd][Rr][Ii][Pp]%f[%A].*$",
        "%s+[Ww][Ee][Bb]%-?[Dd][Ll]%f[%A].*$",
        "%s+[Ww][Ee][Bb][Rr][Ii][Pp]%f[%A].*$",
        "%s+[Hh][Dd][Rr][Ii][Pp]%f[%A].*$",
        "%s+[Rr][Ee][Mm][Uu][Xx]%f[%A].*$",
        "%s+[Hh][Ee][Vv][Cc]%f[%A].*$",
        "%s+[Xx]26[45]%f[%A].*$",
        "%s+[Hh]%.?26[45]%f[%A].*$",
    }
    for _, pat in ipairs(cut_patterns) do
        local candidate = s:gsub(pat, "")
        if #trim(candidate) >= 2 then
            s = candidate
        end
    end

    s = trim(s:gsub("%s+", " "):gsub("[%-%s]+$", ""))
    if #s == 0 then
        return trim(stem)
    end
    return s
end

local function resolve_media_path(path)
    if type(path) ~= "string" or #path == 0 then
        return path
    end
    -- Leave URLs / protocols (http://, file://, av://, etc.) untouched
    if path:match("^[%a][%w+.-]*://") then
        return path
    end
    -- Leave absolute POSIX, Windows drive, and UNC paths untouched
    if path:sub(1, 1) == "/" or path:match("^%a:[/\\]") or path:match("^[/\\][/\\]") then
        return path
    end
    local cwd = mp.get_property("working-directory")
    if cwd and #cwd > 0 then
        return utils.join_path(cwd, path)
    end
    return path
end

local function is_path_excluded(path)
    if not path or #path == 0 or not opts.exclude_paths or #opts.exclude_paths == 0 then
        return false
    end
    local resolved = resolve_media_path(path)
    local lower_path = resolved:lower():gsub("\\", "/")
    for pattern in opts.exclude_paths:gmatch("[^;]+") do
        local cleaned = trim(pattern):lower():gsub("\\", "/")
        if #cleaned > 0 and lower_path:find(cleaned, 1, true) then
            return true
        end
    end
    return false
end

local function extract_url_host(path)
    if not path then
        return nil
    end
    local host = path:match("^https?://([^/:]+)")
    if not host then
        return nil
    end
    host = host:lower():gsub("^www%.", "")
    if host == "music.youtube.com" then
        return "YouTube Music"
    elseif host == "youtu.be" or host == "youtube.com" or host == "m.youtube.com" or host == "youtube-nocookie.com" then
        return "YouTube"
    end
    return host
end

local function resolve_activity_type(is_audio_only)
    local setting = trim(opts.activity_type or "auto"):lower()
    if setting == "playing" then
        return 0
    elseif setting == "listening" then
        return 2
    elseif setting == "watching" then
        return 3
    end
    -- auto
    return is_audio_only and 2 or 3
end

local function resolve_status_display_type()
    local setting = trim(opts.status_display_type or "name"):lower()
    if setting == "state" then
        return 1
    elseif setting == "details" then
        return 2
    end
    return 0
end

local function resolve_incognito_behavior()
    local setting = trim(opts.incognito_mode_behavior or "hide"):lower()
    if setting == "mask" or setting == "ignore" then
        return setting
    end
    return "hide"
end

-- ============================================================================
-- IPC Backends
-- ============================================================================

local function create_ffi_windows_backend(ffi)
    pcall(ffi.cdef, [[
        void* CreateFileA(
            const char* lpFileName,
            uint32_t dwDesiredAccess,
            uint32_t dwShareMode,
            void* lpSecurityAttributes,
            uint32_t dwCreationDisposition,
            uint32_t dwFlagsAndAttributes,
            void* hTemplateFile
        );
        int WriteFile(
            void* hFile,
            const void* lpBuffer,
            uint32_t nNumberOfBytesToWrite,
            uint32_t* lpNumberOfBytesWritten,
            void* lpOverlapped
        );
        int ReadFile(
            void* hFile,
            void* lpBuffer,
            uint32_t nNumberOfBytesToRead,
            uint32_t* lpNumberOfBytesRead,
            void* lpOverlapped
        );
        int PeekNamedPipe(
            void* hNamedPipe,
            void* lpBuffer,
            uint32_t nBufferSize,
            uint32_t* lpBytesRead,
            uint32_t* lpTotalBytesAvail,
            uint32_t* lpBytesLeftThisMessage
        );
        int CloseHandle(void* hObject);
        uint32_t GetCurrentProcessId(void);
    ]])

    local kernel32 = ffi.load("kernel32")
    local INVALID_HANDLE_VALUE = ffi.cast("void*", -1)
    local GENERIC_RW = 0xC0000000 -- GENERIC_READ | GENERIC_WRITE
    local OPEN_EXISTING = 3

    local backend = {
        name = "ffi-windows",
        handle = nil,
        connected = false,
        handshaking = false,
        handshake_started = 0,
        endpoint = nil,
        rx_buf = "",
        next_slot = 0,
        active_slot = 0,
        pid = tonumber(kernel32.GetCurrentProcessId()) or 1,
    }

    local function write_all(handle, data)
        local len = #data
        local offset = 0
        local ptr = ffi.cast("const uint8_t*", data)
        local written = ffi.new("uint32_t[1]")
        while offset < len do
            local ok = kernel32.WriteFile(handle, ptr + offset, len - offset, written, nil)
            if ok == 0 or written[0] == 0 then
                return false
            end
            offset = offset + written[0]
        end
        return true
    end

    function backend:send_frame(opcode, payload_str)
        if not self.handle or type(payload_str) ~= "string" then
            return false
        end
        local frame = pack_u32_le(opcode) .. pack_u32_le(#payload_str) .. payload_str
        if not write_all(self.handle, frame) then
            self:disconnect()
            return false
        end
        return true
    end

    function backend:pump_read()
        if not self.handle then
            return false
        end
        local avail = ffi.new("uint32_t[1]")
        local bytes_read = ffi.new("uint32_t[1]")
        local buf = ffi.new("uint8_t[4096]")
        while true do
            avail[0] = 0
            local ok = kernel32.PeekNamedPipe(self.handle, nil, 0, nil, avail, nil)
            if ok == 0 then
                self:disconnect()
                return false
            end
            if avail[0] == 0 then
                return true
            end
            local to_read = math.min(tonumber(avail[0]), 4096)
            bytes_read[0] = 0
            local rok = kernel32.ReadFile(self.handle, buf, to_read, bytes_read, nil)
            if rok == 0 or bytes_read[0] == 0 then
                self:disconnect()
                return false
            end
            self.rx_buf = self.rx_buf .. ffi.string(buf, bytes_read[0])
            if #self.rx_buf > 2097152 then
                self:disconnect()
                return false
            end
        end
    end

    function backend:pop_frame()
        if #self.rx_buf < 8 then
            return nil, nil
        end
        local opcode = unpack_u32_le(self.rx_buf, 1)
        local length = unpack_u32_le(self.rx_buf, 5)
        if not opcode or not length or length > 1048576 then
            self:disconnect()
            return nil, nil
        end
        if #self.rx_buf < 8 + length then
            return nil, nil
        end
        local payload = self.rx_buf:sub(9, 8 + length)
        self.rx_buf = self.rx_buf:sub(9 + length)
        return opcode, payload
    end

    function backend:drain()
        if not self.connected then
            return
        end
        if not self:pump_read() then
            return
        end
        while self.connected do
            local opcode, payload = self:pop_frame()
            if not opcode then
                break
            end
            if opcode == 2 then
                -- CLOSE frame from Discord
                self:disconnect()
                break
            elseif opcode == 3 then
                -- PING -> PONG
                self:send_frame(4, payload or "")
            elseif opcode == 1 and payload then
                if is_error_frame(payload) then
                    msg.warn("Discord IPC error: " .. payload)
                else
                    msg.debug("Discord IPC frame: " .. payload)
                end
            end
        end
    end

    function backend:connect(client_id)
        if self.connected or self.handshaking then
            return true
        end
        local clean_id = trim(tostring(client_id or ""))
        if #clean_id == 0 then
            return false
        end
        local handshake = utils.format_json({ v = 1, client_id = clean_id })
        if not handshake then
            return false
        end
        for offset = 0, 9 do
            local slot = (self.next_slot + offset) % 10
            local pipe_name = "\\\\.\\pipe\\discord-ipc-" .. tostring(slot)
            local h = kernel32.CreateFileA(pipe_name, GENERIC_RW, 0, nil, OPEN_EXISTING, 0, nil)
            if h ~= nil and h ~= INVALID_HANDLE_VALUE then
                self.handle = h
                self.endpoint = pipe_name
                self.active_slot = slot
                self.rx_buf = ""
                if self:send_frame(0, handshake) then
                    self.handshaking = true
                    self.handshake_started = mp.get_time()
                    return true
                end
                self.next_slot = (slot + 1) % 10
                self:disconnect()
            end
        end
        return false
    end

    function backend:poll_handshake()
        if self.connected then
            return "ready"
        end
        if not self.handshaking or not self.handle then
            return "failed"
        end
        if not self:pump_read() then
            self.next_slot = (self.active_slot + 1) % 10
            return "failed"
        end
        local opcode, payload = self:pop_frame()
        if opcode == 1 and payload then
            if is_error_frame(payload) then
                msg.warn("Discord IPC handshake error: " .. payload)
                self.next_slot = (self.active_slot + 1) % 10
                self:disconnect()
                return "failed"
            end
            self.handshaking = false
            self.connected = true
            self.next_slot = self.active_slot
            msg.info("Connected to Discord IPC (" .. tostring(self.endpoint) .. ")")
            return "ready"
        elseif opcode == 2 then
            self.next_slot = (self.active_slot + 1) % 10
            self:disconnect()
            return "failed"
        end
        if (mp.get_time() - self.handshake_started) > 3.0 then
            msg.debug("Discord IPC handshake timed out (" .. tostring(self.endpoint) .. ")")
            self.next_slot = (self.active_slot + 1) % 10
            self:disconnect()
            return "failed"
        end
        return "pending"
    end

    function backend:send_activity(activity)
        if not self.connected then
            return false
        end
        self:drain()
        if not self.connected then
            return false
        end
        local args = { pid = self.pid }
        if activity ~= nil then
            args.activity = activity
        end
        local payload = utils.format_json({
            cmd = "SET_ACTIVITY",
            args = args,
            nonce = next_nonce(),
        })
        if not payload then
            msg.warn("Failed to encode Discord activity payload as JSON")
            return false
        end
        local ok = self:send_frame(1, payload)
        if ok then
            self:drain()
        end
        return ok
    end

    function backend:disconnect()
        if self.handle then
            pcall(kernel32.CloseHandle, self.handle)
            self.handle = nil
        end
        self.rx_buf = ""
        self.connected = false
        self.handshaking = false
        self.endpoint = nil
    end

    return backend
end

local function create_ffi_posix_backend(ffi)
    local is_osx = (ffi.os == "OSX")

    if is_osx then
        pcall(ffi.cdef, [[
            struct mpv_discord_sockaddr_un {
                uint8_t sun_len;
                uint8_t sun_family;
                char sun_path[104];
            };
        ]])
    else
        pcall(ffi.cdef, [[
            struct mpv_discord_sockaddr_un {
                uint16_t sun_family;
                char sun_path[108];
            };
        ]])
    end

    pcall(ffi.cdef, [[
        int socket(int domain, int type, int protocol);
        int connect(int sockfd, const void* addr, uint32_t addrlen);
        int setsockopt(int sockfd, int level, int optname, const void* optval, uint32_t optlen);
        ssize_t send(int sockfd, const void* buf, size_t len, int flags);
        ssize_t recv(int sockfd, void* buf, size_t len, int flags);
        int close(int fd);
        int getpid(void);
    ]])

    local C = ffi.C
    local AF_UNIX = 1
    local SOCK_STREAM = 1
    local MSG_DONTWAIT = is_osx and 0x80 or 0x40
    local MSG_NOSIGNAL = is_osx and 0 or 0x4000
    local EAGAIN = is_osx and 35 or 11
    local EINTR = 4
    local MAX_SUN_PATH = is_osx and 103 or 107

    local backend = {
        name = is_osx and "ffi-macos" or "ffi-linux",
        fd = -1,
        connected = false,
        handshaking = false,
        handshake_started = 0,
        endpoint = nil,
        next_endpoint_idx = 1,
        active_endpoint_idx = 1,
        endpoint_count = 1,
        pid = tonumber(C.getpid()) or 1,
        rx_buf = "",
    }

    local function get_socket_dirs()
        local dirs = {}
        local seen = {}
        local function add(d)
            if d and #d > 0 then
                d = d:gsub("/+$", "")
                if #d > 0 and not seen[d] then
                    seen[d] = true
                    dirs[#dirs + 1] = d
                end
            end
        end

        local xdg = os.getenv("XDG_RUNTIME_DIR")
        if xdg and #xdg > 0 then
            add(xdg)
            add(xdg .. "/app/com.discordapp.Discord")
            add(xdg .. "/app/com.discordapp.DiscordCanary")
            add(xdg .. "/app/com.discordapp.DiscordPTB")
            add(xdg .. "/snap.discord")
        end
        add(os.getenv("TMPDIR"))
        add(os.getenv("TMP"))
        add(os.getenv("TEMP"))
        add("/tmp")
        return dirs
    end

    local function write_all(fd, data)
        local len = #data
        local offset = 0
        local ptr = ffi.cast("const uint8_t*", data)
        local send_flags = MSG_NOSIGNAL + MSG_DONTWAIT
        while offset < len do
            local n = tonumber(C.send(fd, ptr + offset, len - offset, send_flags))
            if n < 0 then
                local err = ffi.errno()
                if err == EINTR then
                    -- retry
                else
                    return false
                end
            elseif n == 0 then
                return false
            else
                offset = offset + n
            end
        end
        return true
    end

    function backend:send_frame(opcode, payload_str)
        if self.fd < 0 or type(payload_str) ~= "string" then
            return false
        end
        local frame = pack_u32_le(opcode) .. pack_u32_le(#payload_str) .. payload_str
        if not write_all(self.fd, frame) then
            self:disconnect()
            return false
        end
        return true
    end

    function backend:pump_read()
        if self.fd < 0 then
            return false
        end
        local buf = ffi.new("uint8_t[4096]")
        while true do
            local n = tonumber(C.recv(self.fd, buf, 4096, MSG_DONTWAIT))
            if n > 0 then
                self.rx_buf = self.rx_buf .. ffi.string(buf, n)
                if #self.rx_buf > 2097152 then
                    -- Guard against unbounded buffer growth
                    self:disconnect()
                    return false
                end
            elseif n == 0 then
                -- Peer closed connection
                self:disconnect()
                return false
            else
                local err = ffi.errno()
                if err == EAGAIN then
                    return true
                elseif err ~= EINTR then
                    self:disconnect()
                    return false
                end
            end
        end
    end

    function backend:pop_frame()
        if #self.rx_buf < 8 then
            return nil, nil
        end
        local opcode = unpack_u32_le(self.rx_buf, 1)
        local length = unpack_u32_le(self.rx_buf, 5)
        if not opcode or not length or length > 1048576 then
            self:disconnect()
            return nil, nil
        end
        if #self.rx_buf < 8 + length then
            return nil, nil
        end
        local payload = self.rx_buf:sub(9, 8 + length)
        self.rx_buf = self.rx_buf:sub(9 + length)
        return opcode, payload
    end

    function backend:drain()
        if not self.connected then
            return
        end
        if not self:pump_read() then
            return
        end
        while self.connected do
            local opcode, payload = self:pop_frame()
            if not opcode then
                break
            end
            if opcode == 2 then
                self:disconnect()
                break
            elseif opcode == 3 then
                self:send_frame(4, payload or "")
            elseif opcode == 1 and payload then
                if is_error_frame(payload) then
                    msg.warn("Discord IPC error: " .. payload)
                else
                    msg.debug("Discord IPC frame: " .. payload)
                end
            end
        end
    end

    function backend:connect(client_id)
        if self.connected or self.handshaking then
            return true
        end
        local clean_id = trim(tostring(client_id or ""))
        if #clean_id == 0 then
            return false
        end
        local handshake = utils.format_json({ v = 1, client_id = clean_id })
        if not handshake then
            return false
        end
        local endpoints = {}
        for _, dir in ipairs(get_socket_dirs()) do
            for i = 0, 9 do
                local sock_path = dir .. "/discord-ipc-" .. tostring(i)
                if #sock_path <= MAX_SUN_PATH then
                    endpoints[#endpoints + 1] = sock_path
                end
            end
        end
        local count = #endpoints
        if count == 0 then
            return false
        end
        self.endpoint_count = count
        local start_idx = ((self.next_endpoint_idx - 1) % count) + 1
        for offset = 0, count - 1 do
            local idx = ((start_idx - 1 + offset) % count) + 1
            local sock_path = endpoints[idx]
            local fd = C.socket(AF_UNIX, SOCK_STREAM, 0)
            if fd >= 0 then
                if is_osx then
                    local one = ffi.new("int[1]", 1)
                    C.setsockopt(fd, 0xffff, 0x1022, one, 4) -- SOL_SOCKET, SO_NOSIGPIPE
                end
                local addr = ffi.new("struct mpv_discord_sockaddr_un")
                addr.sun_family = AF_UNIX
                if is_osx then
                    addr.sun_len = ffi.sizeof(addr)
                end
                ffi.copy(addr.sun_path, sock_path, #sock_path)
                local addrlen = is_osx and ffi.sizeof(addr) or (2 + #sock_path + 1)
                if C.connect(fd, addr, addrlen) == 0 then
                    self.fd = fd
                    self.endpoint = sock_path
                    self.active_endpoint_idx = idx
                    self.rx_buf = ""
                    if self:send_frame(0, handshake) then
                        self.handshaking = true
                        self.handshake_started = mp.get_time()
                        return true
                    end
                    self.next_endpoint_idx = (idx % count) + 1
                    self:disconnect()
                else
                    C.close(fd)
                end
            end
        end
        return false
    end

    function backend:poll_handshake()
        if self.connected then
            return "ready"
        end
        if not self.handshaking or self.fd < 0 then
            return "failed"
        end
        local function advance_endpoint()
            self.next_endpoint_idx = (self.active_endpoint_idx % math.max(1, self.endpoint_count)) + 1
        end
        if not self:pump_read() then
            advance_endpoint()
            return "failed"
        end
        local opcode, payload = self:pop_frame()
        if opcode == 1 and payload then
            if is_error_frame(payload) then
                msg.warn("Discord IPC handshake error: " .. payload)
                advance_endpoint()
                self:disconnect()
                return "failed"
            end
            self.handshaking = false
            self.connected = true
            self.next_endpoint_idx = self.active_endpoint_idx
            msg.info("Connected to Discord IPC (" .. tostring(self.endpoint) .. ")")
            return "ready"
        elseif opcode == 2 then
            advance_endpoint()
            self:disconnect()
            return "failed"
        end
        if (mp.get_time() - self.handshake_started) > 3.0 then
            msg.debug("Discord IPC handshake timed out (" .. tostring(self.endpoint) .. ")")
            advance_endpoint()
            self:disconnect()
            return "failed"
        end
        return "pending"
    end

    function backend:send_activity(activity)
        if not self.connected then
            return false
        end
        self:drain()
        if not self.connected then
            return false
        end
        local args = { pid = self.pid }
        if activity ~= nil then
            args.activity = activity
        end
        local payload = utils.format_json({
            cmd = "SET_ACTIVITY",
            args = args,
            nonce = next_nonce(),
        })
        if not payload then
            msg.warn("Failed to encode Discord activity payload as JSON")
            return false
        end
        local ok = self:send_frame(1, payload)
        if ok then
            self:drain()
        end
        return ok
    end

    function backend:disconnect()
        if self.fd >= 0 then
            pcall(C.close, self.fd)
            self.fd = -1
        end
        self.rx_buf = ""
        self.connected = false
        self.handshaking = false
        self.endpoint = nil
    end

    return backend
end

-- Fallback for POSIX mpv builds without LuaJIT FFI (e.g. Debian/Ubuntu liblua5.2).
-- Uses only Python 3 standard library modules — zero pip packages required.
local function create_python_posix_backend()
    -- IMPORTANT: This Python snippet intentionally avoids single quotes so it
    -- can be wrapped safely in single quotes for POSIX sh without escaping.
    local py_code = [[
import json, os, select, socket, struct, sys, time

client_id = sys.argv[1]
pid = int(sys.argv[2]) if len(sys.argv) > 2 else os.getpid()
try:
    reconnect_interval = max(1.0, float(sys.argv[3])) if len(sys.argv) > 3 else 5.0
except Exception:
    reconnect_interval = 5.0

def candidate_paths():
    dirs = []
    seen = set()
    def add(d):
        if d:
            d = d.rstrip("/")
            if d and d not in seen:
                seen.add(d)
                dirs.append(d)
    xdg = os.environ.get("XDG_RUNTIME_DIR")
    if xdg:
        add(xdg)
        add(xdg + "/app/com.discordapp.Discord")
        add(xdg + "/app/com.discordapp.DiscordCanary")
        add(xdg + "/app/com.discordapp.DiscordPTB")
        add(xdg + "/snap.discord")
    add(os.environ.get("TMPDIR"))
    add(os.environ.get("TMP"))
    add(os.environ.get("TEMP"))
    add("/tmp")
    for d in dirs:
        for i in range(10):
            yield d + "/discord-ipc-" + str(i)

def send_frame(sock, opcode, obj):
    raw = json.dumps(obj, separators=(",", ":")).encode("utf-8")
    sock.sendall(struct.pack("<II", opcode, len(raw)) + raw)

def recv_exact(sock, n):
    buf = bytearray()
    while len(buf) < n:
        chunk = sock.recv(n - len(buf))
        if not chunk:
            return None
        buf.extend(chunk)
    return bytes(buf)

def recv_frame(sock):
    hdr = recv_exact(sock, 8)
    if not hdr:
        return None, None
    op, length = struct.unpack("<II", hdr)
    if length > 1048576:
        return None, None
    body = recv_exact(sock, length) if length else b""
    if body is None:
        return None, None
    return op, body

def is_error_payload(body):
    try:
        parsed = json.loads(body.decode("utf-8", "replace"))
        return isinstance(parsed, dict) and parsed.get("evt") == "ERROR"
    except Exception:
        return True

def connect_discord():
    for path in candidate_paths():
        if not os.path.exists(path):
            continue
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        try:
            s.settimeout(2.5)
            s.connect(path)
            send_frame(s, 0, {"v": 1, "client_id": client_id})
            op, body = recv_frame(s)
            if op == 1 and body and not is_error_payload(body):
                s.settimeout(1.0)
                return s
        except Exception:
            pass
        try:
            s.close()
        except Exception:
            pass
    return None

stdin_fd = sys.stdin.fileno()
stdin_buf = bytearray()
sock = None
last_msg = None
last_try = 0.0
nonce = 0
running = True

def push_activity():
    global sock, nonce
    if sock is None or last_msg is None:
        return
    try:
        nonce += 1
        args = {"pid": pid}
        if last_msg is not False:
            args["activity"] = last_msg
        send_frame(sock, 1, {"cmd": "SET_ACTIVITY", "args": args, "nonce": "py-" + str(nonce)})
    except Exception:
        try:
            sock.close()
        except Exception:
            pass
        sock = None

while running:
    now = time.time()
    if sock is None and (now - last_try) >= reconnect_interval:
        last_try = now
        sock = connect_discord()
        if sock is not None:
            push_activity()

    watch = [stdin_fd]
    if sock is not None:
        watch.append(sock)
    try:
        r, _, _ = select.select(watch, [], [], 1.0)
    except Exception:
        break

    if sock is not None and sock in r:
        try:
            op, body = recv_frame(sock)
            if op is None or op == 2:
                sock.close()
                sock = None
            elif op == 3:
                sock.sendall(struct.pack("<II", 4, len(body)) + body)
        except Exception:
            try:
                sock.close()
            except Exception:
                pass
            sock = None

    if stdin_fd in r:
        try:
            chunk = os.read(stdin_fd, 4096)
        except Exception:
            break
        if not chunk:
            break
        stdin_buf.extend(chunk)
        while b"\n" in stdin_buf:
            nl = stdin_buf.index(b"\n")
            raw_line = bytes(stdin_buf[:nl]).decode("utf-8", "replace").strip()
            del stdin_buf[:nl + 1]
            if not raw_line:
                continue
            if raw_line == "QUIT":
                running = False
                break
            try:
                parsed = json.loads(raw_line)
            except Exception:
                continue
            if parsed.get("clear"):
                last_msg = False
            else:
                last_msg = parsed.get("activity")
            push_activity()

if sock is not None:
    try:
        sock.close()
    except Exception:
        pass
]]

    local backend = {
        name = "python3-posix",
        proc = nil,
        connected = false,
        handshaking = false,
        pid = mp.get_property_number("pid") or 1,
        unavailable = false,
        python_checked = false,
    }

    local function has_python3()
        local res = mp.command_native({
            name = "subprocess",
            args = { "python3", "--version" },
            capture_stdout = true,
            capture_stderr = true,
            playback_only = false,
        })
        return type(res) == "table" and not res.error_string and res.status == 0
    end

    function backend:connect(client_id)
        if self.connected and self.proc then
            return true
        end
        if self.unavailable then
            return false
        end
        if not self.python_checked then
            self.python_checked = true
            if not has_python3() then
                msg.warn("LuaJIT FFI is unavailable and 'python3' was not found in PATH; Discord RPC disabled.")
                self.unavailable = true
                return false
            end
        end
        local safe_id = tostring(client_id):gsub("[^%d]", "")
        if #safe_id == 0 then
            return false
        end
        local safe_pid = tostring(math.floor(is_finite_number(self.pid) and self.pid or 1))
        local raw_interval = tonumber(opts.reconnect_interval)
        local safe_interval = tostring(math.max(1, is_finite_number(raw_interval) and raw_interval or 5))
        local cmd = string.format("python3 -u -c '%s' %s %s %s 2>/dev/null", py_code, safe_id, safe_pid, safe_interval)
        local proc = io.popen(cmd, "w")
        if not proc then
            msg.warn("LuaJIT FFI is unavailable and failed to start python3 fallback for Discord RPC.")
            self.unavailable = true
            return false
        end
        self.proc = proc
        self.connected = true
        msg.info("Started python3 stdlib bridge for Discord IPC (non-LuaJIT mpv)")
        return true
    end

    function backend:poll_handshake()
        return self.connected and "ready" or "failed"
    end

    function backend:drain()
        -- Handled asynchronously by the python3 bridge process
    end

    function backend:send_activity(activity)
        if not self.connected or not self.proc then
            return false
        end
        local line
        if activity == nil then
            line = '{"clear":true}'
        else
            line = utils.format_json({ activity = activity })
        end
        if not line then
            msg.warn("Failed to encode Discord activity payload as JSON")
            return false
        end
        local ok = pcall(function()
            assert(self.proc:write(line .. "\n"))
            assert(self.proc:flush())
        end)
        if not ok then
            msg.warn("Discord RPC python3 bridge pipe closed; will retry.")
            self:disconnect()
            return false
        end
        return true
    end

    function backend:disconnect()
        if self.proc then
            local proc = self.proc
            self.proc = nil
            pcall(function()
                proc:write("QUIT\n")
                proc:flush()
            end)
            pcall(function()
                proc:close()
            end)
        end
        self.connected = false
    end

    return backend
end

local function create_backend()
    local ok, ffi = pcall(require, "ffi")
    if ok and ffi then
        if IS_WINDOWS or ffi.os == "Windows" then
            return create_ffi_windows_backend(ffi)
        else
            return create_ffi_posix_backend(ffi)
        end
    end
    if not IS_WINDOWS then
        return create_python_posix_backend()
    end
    msg.warn("Discord RPC requires an mpv build with LuaJIT FFI support on Windows.")
    return nil
end

-- ============================================================================
-- Presence Builder & Lifecycle
-- ============================================================================

local backend = create_backend()
if not backend then
    return
end

local rpc_enabled = opts.enabled
local incognito_active = mp.get_property_bool("user-data/simplehistory/incognito", false)
local last_reconnect_attempt = -math.huge
local last_sent_signature = nil
local last_sent_start = nil
local last_sent_end = nil
local last_was_cleared = false
local debounce_timer = nil
local handshake_timer = nil

local function detect_audio_only()
    local tracks = mp.get_property_native("track-list")
    if type(tracks) ~= "table" or #tracks == 0 then
        return false
    end
    local has_real_video = false
    local has_audio = false
    for _, t in ipairs(tracks) do
        if t.type == "video" and not t.albumart and not t.image then
            has_real_video = true
        elseif t.type == "audio" then
            has_audio = true
        end
    end
    return has_audio and not has_real_video
end

local function build_assets(small_image, small_text)
    local assets = {}
    local large_img = trim(opts.large_image)
    if #large_img > 0 then
        assets.large_image = large_img
        local large_txt = clamp_discord_string(opts.large_text)
        if large_txt then
            assets.large_text = large_txt
        end
    end
    local small_img = trim(small_image)
    if #small_img > 0 then
        assets.small_image = small_img
        local small_txt = clamp_discord_string(small_text)
        if small_txt then
            assets.small_text = small_txt
        end
    end
    if next(assets) == nil then
        return nil
    end
    return assets
end

local function get_metadata_value(...)
    for i = 1, select("#", ...) do
        local val = mp.get_property("metadata/by-key/" .. select(i, ...))
        if val then
            val = trim(val)
            if #val > 0 then
                return val
            end
        end
    end
    return nil
end

local function build_activity()
    local incognito_behavior = resolve_incognito_behavior()
    if incognito_active and incognito_behavior == "hide" then
        return nil
    end

    local idle = mp.get_property_bool("idle-active", true)
    local path = mp.get_property("path")

    if idle or not path or #path == 0 then
        if opts.hide_when_idle then
            return nil
        end
        local activity = {
            type = resolve_activity_type(false),
            status_display_type = resolve_status_display_type(),
            details = clamp_discord_string("Idle"),
            state = clamp_discord_string("No media loaded"),
            assets = build_assets(opts.small_image_idle, "Idle"),
        }
        return activity
    end

    if is_path_excluded(path) then
        return nil
    end

    local paused = mp.get_property_bool("pause", false)
    local buffering = mp.get_property_bool("paused-for-cache", false)
    if paused and not buffering and opts.hide_when_paused then
        return nil
    end

    local is_audio = detect_audio_only()
    local activity_type = resolve_activity_type(is_audio)

    local media_title = mp.get_property("media-title")
    local filename = mp.get_property("filename")
    local meta_artist = get_metadata_value("artist", "ARTIST")
    local meta_title = get_metadata_value("title", "TITLE")
    local meta_album = get_metadata_value("album", "ALBUM")
    local meta_uploader = get_metadata_value("uploader", "UPLOADER", "channel", "CHANNEL")

    -- Build details (main line)
    local effective_hide_title = opts.hide_title or (incognito_active and incognito_behavior == "mask")
    local details
    if effective_hide_title then
        details = is_audio and "Listening to audio" or "Watching a video"
    elseif is_audio and meta_title and #trim(meta_title) > 0 then
        details = trim(meta_title)
    else
        local raw = (media_title and #media_title > 0) and media_title or filename or "Unknown media"
        details = clean_media_title(raw, filename)
    end
    details = clamp_discord_string(details) or "Watching media"

    -- Build state (secondary line)
    local state_parts = {}
    local time_pos = mp.get_property_number("time-pos")
    local duration = mp.get_property_number("duration")
    local speed = mp.get_property_number("speed", 1.0)
    if not is_finite_number(speed) or speed <= 0.01 then
        speed = 1.0
    end

    if buffering then
        state_parts[#state_parts + 1] = "Buffering"
    elseif paused and opts.show_pause_state then
        local pos_str = format_timestamp(time_pos)
        local dur_str = format_timestamp(duration)
        if pos_str and dur_str then
            state_parts[#state_parts + 1] = string.format("Paused (%s / %s)", pos_str, dur_str)
        elseif pos_str then
            state_parts[#state_parts + 1] = string.format("Paused (%s)", pos_str)
        else
            state_parts[#state_parts + 1] = "Paused"
        end
    elseif not effective_hide_title then
        if is_audio and meta_artist and #trim(meta_artist) > 0 then
            local artist_str = "by " .. trim(meta_artist)
            if meta_album and #trim(meta_album) > 0 then
                artist_str = artist_str .. " (" .. trim(meta_album) .. ")"
            end
            state_parts[#state_parts + 1] = artist_str
        else
            local uploader = meta_uploader and trim(meta_uploader) or nil
            local chapter = opts.show_chapter and mp.get_property("chapter-metadata/title") or nil
            chapter = chapter and trim(chapter) or nil
            local host = extract_url_host(path)

            if uploader and #uploader > 0 and uploader ~= details then
                state_parts[#state_parts + 1] = uploader
            end

            if chapter and #chapter > 0 and chapter ~= details and chapter ~= uploader then
                state_parts[#state_parts + 1] = chapter
            elseif host then
                state_parts[#state_parts + 1] = host
            end
        end
    end

    if opts.show_playlist then
        local pl_count = mp.get_property_number("playlist-count", 0)
        local pl_pos = mp.get_property_number("playlist-pos-1", 0)
        if pl_count > 1 and pl_pos > 0 then
            state_parts[#state_parts + 1] = string.format("[%d/%d]", pl_pos, pl_count)
        end
    end

    if math.abs(speed - 1.0) >= 0.05 then
        state_parts[#state_parts + 1] = string.format("%.2gx", speed)
    end

    if #state_parts == 0 then
        state_parts[1] = is_audio and "Listening" or "Playing"
    end

    local state = clamp_discord_string(table.concat(state_parts, " • "))

    -- Small status badge
    local loop_file = mp.get_property("loop-file", "no")
    local is_looping = (loop_file == "inf" or loop_file == "yes")
    local small_image, small_text
    if buffering then
        small_image = opts.small_image_buffering
        small_text = "Buffering"
    elseif paused then
        small_image = opts.small_image_paused
        small_text = "Paused"
    elseif is_looping and #trim(opts.small_image_loop) > 0 then
        small_image = opts.small_image_loop
        small_text = "Looping"
    else
        small_image = opts.small_image_playing
        small_text = "Playing"
    end

    local activity = {
        type = activity_type,
        status_display_type = resolve_status_display_type(),
        details = details,
        state = state,
        assets = build_assets(small_image, small_text),
    }

    -- Live progress bar / elapsed timer (omitted while paused or buffering)
    if opts.show_time and not paused and not buffering and is_finite_number(time_pos) and time_pos >= 0 then
        local now = os.time()
        local timestamps
        if is_finite_number(duration) and duration > 0 then
            local clamped_pos = math.min(time_pos, duration)
            timestamps = {
                start = math.floor(now - (clamped_pos / speed)),
                ["end"] = math.floor(now + (math.max(0, duration - clamped_pos) / speed)),
            }
        else
            timestamps = {
                start = math.floor(now - (time_pos / speed)),
            }
        end
        activity.timestamps = timestamps
    end

    return activity
end

local function reset_sent_cache()
    last_sent_signature = nil
    last_sent_start = nil
    last_sent_end = nil
    last_was_cleared = false
end

local function activity_signature(activity)
    if not activity then
        return "CLEAR"
    end
    local assets = activity.assets or {}
    return table.concat({
        tostring(activity.type or ""),
        tostring(activity.status_display_type or ""),
        tostring(activity.details or ""),
        tostring(activity.state or ""),
        tostring(assets.large_image or ""),
        tostring(assets.large_text or ""),
        tostring(assets.small_image or ""),
        tostring(assets.small_text or ""),
        activity.timestamps and "T" or "NT",
    }, "\31")
end

local sync_presence

local function stop_handshake_timer()
    if handshake_timer then
        handshake_timer:kill()
        handshake_timer = nil
    end
end

local function start_handshake_timer()
    stop_handshake_timer()
    handshake_timer = mp.add_periodic_timer(0.1, function()
        local status = backend:poll_handshake()
        if status == "ready" then
            stop_handshake_timer()
            reset_sent_cache()
            sync_presence(true)
        elseif status == "failed" then
            stop_handshake_timer()
        end
    end)
end

sync_presence = function(force)
    local suppress_for_incognito = incognito_active and (resolve_incognito_behavior() == "hide")
    if not rpc_enabled or suppress_for_incognito then
        stop_handshake_timer()
        if backend.connected then
            if not last_was_cleared then
                pcall(function()
                    backend:send_activity(nil)
                end)
            end
            backend:disconnect()
            reset_sent_cache()
        elseif backend.handshaking then
            backend:disconnect()
            reset_sent_cache()
        end
        return
    end

    if backend.handshaking then
        local status = backend:poll_handshake()
        if status == "ready" then
            stop_handshake_timer()
            reset_sent_cache()
        else
            if status == "failed" then
                stop_handshake_timer()
            end
            return
        end
    end

    if backend.connected then
        backend:drain()
        if not backend.connected then
            reset_sent_cache()
        end
    end

    if not backend.connected then
        local now = mp.get_time()
        if not force and (now - last_reconnect_attempt) < opts.reconnect_interval then
            return
        end
        last_reconnect_attempt = now
        if not backend:connect(opts.client_id) then
            return
        end
        if backend.handshaking then
            start_handshake_timer()
            return
        end
        reset_sent_cache()
    end

    local activity = build_activity()
    if activity == nil then
        if force or not last_was_cleared then
            if backend:send_activity(nil) then
                reset_sent_cache()
                last_was_cleared = true
            end
        end
        return
    end

    local sig = activity_signature(activity)
    local ts_start = activity.timestamps and activity.timestamps.start or nil
    local ts_end = activity.timestamps and activity.timestamps["end"] or nil

    if not force and not last_was_cleared and sig == last_sent_signature then
        local start_same = (ts_start == last_sent_start)
            or (ts_start and last_sent_start and math.abs(ts_start - last_sent_start) <= 2)
        local end_same = (ts_end == last_sent_end)
            or (ts_end and last_sent_end and math.abs(ts_end - last_sent_end) <= 2)
        if start_same and end_same then
            return
        end
    end

    if backend:send_activity(activity) then
        last_sent_signature = sig
        last_sent_start = ts_start
        last_sent_end = ts_end
        last_was_cleared = false
    else
        reset_sent_cache()
    end
end

local function schedule_update(delay)
    if debounce_timer then
        debounce_timer:kill()
        debounce_timer = nil
    end
    debounce_timer = mp.add_timeout(delay or 0.35, function()
        debounce_timer = nil
        sync_presence(false)
    end)
end

local function toggle_rpc()
    rpc_enabled = not rpc_enabled
    if rpc_enabled then
        if incognito_active and resolve_incognito_behavior() == "hide" then
            mp.osd_message("Discord RPC: Enabled (paused while Incognito Mode is active)")
        else
            mp.osd_message("Discord RPC: Enabled")
        end
        sync_presence(true)
    else
        mp.osd_message("Discord RPC: Disabled")
        sync_presence(true)
    end
end

local function set_incognito_state(active)
    local next_state = (active == true)
    if next_state == incognito_active then
        return
    end
    incognito_active = next_state
    if resolve_incognito_behavior() ~= "ignore" then
        if debounce_timer then
            debounce_timer:kill()
            debounce_timer = nil
        end
        sync_presence(true)
    end
end

-- ============================================================================
-- Events, Properties, Timer & Keybinds
-- ============================================================================

local watched_properties = {
    "idle-active",
    "pause",
    "paused-for-cache",
    "media-title",
    "metadata/by-key/uploader",
    "metadata/by-key/channel",
    "chapter-metadata/title",
    "speed",
    "loop-file",
    "playlist-pos-1",
    "playlist-count",
    "duration",
}

for _, prop in ipairs(watched_properties) do
    mp.observe_property(prop, "native", function()
        schedule_update(0.35)
    end)
end

mp.register_event("file-loaded", function()
    schedule_update(0.5)
end)

mp.register_event("seek", function()
    schedule_update(0.25)
end)

mp.register_event("end-file", function()
    schedule_update(0.5)
end)

mp.register_event("shutdown", function()
    if debounce_timer then
        debounce_timer:kill()
        debounce_timer = nil
    end
    stop_handshake_timer()
    if backend.connected then
        pcall(function()
            backend:send_activity(nil)
            backend:disconnect()
        end)
    elseif backend.handshaking then
        pcall(function()
            backend:disconnect()
        end)
    end
end)

-- Periodic timer handles reconnects, Discord PING/PONG draining, and drift checks
local interval = math.max(1, tonumber(opts.update_interval) or 2)
mp.add_periodic_timer(interval, function()
    sync_presence(false)
end)

mp.observe_property("user-data/simplehistory/incognito", "bool", function(_, value)
    if value ~= nil then
        set_incognito_state(value)
    end
end)

mp.register_script_message("simplehistory-incognito", function(state)
    if state == "on" or state == "true" or state == "yes" or state == "1" then
        set_incognito_state(true)
    elseif state == "off" or state == "false" or state == "no" or state == "0" then
        set_incognito_state(false)
    end
end)

mp.register_script_message("discord-rpc-toggle", toggle_rpc)
if opts.toggle_keybind and #trim(opts.toggle_keybind) > 0 then
    mp.add_key_binding(trim(opts.toggle_keybind), "discord-rpc-toggle", toggle_rpc)
end

-- Initial connect attempt shortly after startup
schedule_update(0.5)

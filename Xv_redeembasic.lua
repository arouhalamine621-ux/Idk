-- XV Redeemer
local Config = {
    SammyUserId = 2678001507, -- Verified group owner: SpyderSammy.
    RequireSenderId = true,
    AcceptBareParts = true, -- Unlabelled Sammy messages; false = explicit "code:" / "part 1:" only.
    AcceptSentenceParts = true, -- Collect whole announcements using the native textbox cleanup.
    MinPartLength = 1,
    MaxCodeLength = 50, -- Native textbox limit after removing spaces/punctuation; longer parts stay visible.
    AutoSubmitBlacklist = {"FIRE", "Sammy", "FireDragon101", "taco"}, -- Skip complete guesses; keep every collected part.
    WebhookEnabled = true,
    WebhookDetail = "reward_and_code", -- Lowercase reward and code; no emojis.
    DefaultParts = 3,
    MaxParts = 12,
    BlacklistedMessages = {}, -- synonyms handled by trigger detection
    CacheSweepInterval = 2,
    ResponseTimeout = 18,
    SessionTimeout = 180,
    DuplicateWindow = 0, -- Optional text-only deduplication in seconds; 0 permits identical parts without IDs.
    MessageIdTTL = 600,
    AttemptTTL = 600,
    RedeemedTTL = 3600,
    CacheLimit = 256,
    -- Optional function(cleanText) -> part, partIndex. Source checks still apply.
    ExtractPart = nil,
    -- Optional function(errorText) -> "invalid", "rate", "used", "terminal", "unknown".
    ClassifyError = nil,
}

-- ════════════════════════════════════════════════════════
--  XV REDEEMER — CUSTOMISE EVERYTHING HERE
--  All changes take effect on next execute.
-- ════════════════════════════════════════════════════════
local XV = {}
XV.AutoRedeemKey = Enum.KeyCode.R -- press to turn Auto Redeem on

-- ── IDENTITY ─────────────────────────────────────────────
XV.SammyUserId     = 2678001507   -- Roblox user ID of the code sender (SpyderSammy by default)
XV.RequireSenderId = true         -- true = only accept messages from SammyUserId

-- ── CODE COLLECTION ──────────────────────────────────────
XV.AcceptBareParts      = true    -- true = grab unlabelled Sammy messages as parts
XV.AcceptSentenceParts  = true    -- true = collect full announcements and clean them up
XV.MinPartLength        = 1       -- ignore parts shorter than this
XV.MaxCodeLength        = 50      -- discard codes longer than this after cleanup
XV.DefaultParts         = 3       -- default number of parts to wait for
XV.MaxParts             = 12      -- absolute ceiling on parts

-- Words/phrases that should NEVER be treated as a code part:
XV.AutoSubmitBlacklist  = {"FIRE", "Sammy", "FireDragon101", "taco"}

-- Words/phrases in a message that mark it as a control announcement, not a code:
XV.BlacklistedMessages  = {} -- synonyms now handled by trigger detection above

-- ── WEBHOOK ───────────────────────────────────────────────
XV.WebhookEnabled = true
XV.WebhookUrl     = "https://discord.com/api/webhooks/1577684505609633853/tRrobyMQz-ioK2aJiFdz1FJ61QjWLge_ORLCZGkiXyA28S4pcHIaRG4y9gShGCGoQX3U"            -- paste your Discord webhook URL here
XV.WebhookDetail  = "reward_and_code"  -- "reward_and_code" | "code_only" | "reward_only"

-- ── TIMINGS & CACHE ───────────────────────────────────────
XV.ResponseTimeout    = 18    -- seconds to wait for a code redemption response
XV.SessionTimeout     = 180   -- seconds before an idle session is abandoned
XV.DuplicateWindow    = 0     -- seconds: 0 = allow identical parts; >0 = deduplicate by text
XV.CacheSweepInterval = 2     -- seconds between cache cleanup runs
XV.MessageIdTTL       = 600   -- seconds to remember a message ID (deduplication)
XV.AttemptTTL         = 600   -- seconds to remember a code attempt
XV.RedeemedTTL        = 3600  -- seconds to remember a successfully redeemed code
XV.CacheLimit         = 256   -- max entries per cache before pruning

-- ════════════════════════════════════════════════════════

-- Apply XV config into the existing Config table and palette
Config.SammyUserId             = XV.SammyUserId
Config.RequireSenderId         = XV.RequireSenderId
Config.AcceptBareParts         = XV.AcceptBareParts
Config.AcceptSentenceParts     = XV.AcceptSentenceParts
Config.MinPartLength           = XV.MinPartLength
Config.MaxCodeLength           = XV.MaxCodeLength
Config.DefaultParts            = XV.DefaultParts
Config.MaxParts                = XV.MaxParts
Config.AutoSubmitBlacklist     = XV.AutoSubmitBlacklist
Config.BlacklistedMessages     = XV.BlacklistedMessages
Config.WebhookEnabled          = XV.WebhookEnabled
Config.WebhookUrl              = XV.WebhookUrl ~= "" and XV.WebhookUrl or nil
Config.WebhookDetail           = XV.WebhookDetail
Config.ResponseTimeout         = XV.ResponseTimeout
Config.SessionTimeout          = XV.SessionTimeout
Config.DuplicateWindow         = XV.DuplicateWindow
Config.CacheSweepInterval      = XV.CacheSweepInterval
Config.MessageIdTTL            = XV.MessageIdTTL
Config.AttemptTTL              = XV.AttemptTTL
Config.RedeemedTTL             = XV.RedeemedTTL
Config.CacheLimit              = XV.CacheLimit

-- Quiet preference storage; dependencies are optional executor/JSON adapters.
function createSettingsStore(config, deps)
    config, deps = config or {}, deps or {}
    local path = "XVRedeemer.settings.json"
    local maxBytes = 16 * 1024
    local lastCanonical
    local function finite(value)
        return type(value) == "number" and value == value and value > -math.huge and value < math.huge
    end
    local maxParts = finite(config.MaxParts) and math.max(1, math.floor(config.MaxParts)) or 12
    local defaultParts = finite(config.DefaultParts) and math.clamp(math.floor(config.DefaultParts), 1, maxParts) or math.min(3, maxParts)
    local function options(value)
        return type(value) == "table" and value or {}
    end
    local function bounded(value, minimum, maximum, fallback, integral)
        if not finite(value) then return fallback end
        if integral then value = math.floor(value) end
        return math.clamp(value, minimum, maximum)
    end
    local function sanitize(value)
        value = options(value)
        local admin = type(value.adminAbuse) == "table" and value.adminAbuse or {}
        local clean = {
            enabled      = value.enabled      == true,
            guess        = value.guess         == true,
            partsMode    = value.partsMode     == true,
            amount       = bounded(tonumber(value.amount), 1, maxParts, defaultParts, true),
            redeemed     = options(value.redeemed),
            attempts     = options(value.attempts),
            adminAbuse   = {
                autoBuy  = admin.autoBuy        == true,
            },
        }
        return clean
    end
    -- All data values are booleans/numbers; keys come only from the allowlist.
    -- This remains stable even if the supplied JSON encoder varies key order.
    local function canonical(value)
        if type(value) ~= "table" then return tostring(value) end
        local keys, result = {}, {}
        for key in pairs(value) do table.insert(keys, key) end
        table.sort(keys)
        for _, key in ipairs(keys) do
            table.insert(result, '"' .. key .. '":' .. canonical(value[key]))
        end
        return "{" .. table.concat(result, ",") .. "}"
    end
    local store = {path = path}
    function store:sanitize(value)
        return sanitize(value)
    end
    function store:load()
        lastCanonical = nil
        if type(deps.read) ~= "function" or type(deps.decode) ~= "function" then
            return nil, "unavailable"
        end
        local ok, raw = pcall(deps.read, path)
        if not ok then return nil, "read_failed" end
        if raw == nil or raw == "" then return nil, "missing" end
        if type(raw) ~= "string" or #raw > maxBytes then return nil, "invalid_file" end
        local decoded, value = pcall(deps.decode, raw)
        if not decoded or type(value) ~= "table" then return nil, "decode_failed" end
        if value.version ~= 1 then return nil, "unsupported_version" end
        local clean = sanitize(value)
        lastCanonical = canonical(clean)
        return clean
    end
    function store:save(value)
        if type(deps.write) ~= "function" or type(deps.encode) ~= "function" then
            return false, "unavailable"
        end
        local clean = sanitize(value)
        local normalized = canonical(clean)
        if normalized == lastCanonical then return true, "unchanged" end
        local ok, raw = pcall(deps.encode, clean)
        if not ok or type(raw) ~= "string" or #raw == 0 or #raw > maxBytes then
            return false, "encode_failed"
        end
        local written, result = pcall(deps.write, path, raw)
        if not written or result == false then return false, "write_failed" end
        lastCanonical = normalized
        return true, "saved"
    end
    return store
end

-- Bounded local history of trusted announcements; explicit replay uses the shared router.


local function createEngine(config, deps, saved)
    saved = saved or {}
    local e = {
        alive = true, enabled = saved.enabled == true, guess = saved.guess == true,
        partsMode = saved.partsMode == true, amount = tonumber(saved.amount) or config.DefaultParts,
        parts = {}, partLength = 0, partsRevision = 0,
        seenIds = {}, seenText = {}, attempts = saved.attempts or {},
        redeemed = saved.redeemed or {}, epoch = 0,
        pending = nil, scheduled = false, halted = false, status = "Auto Redeem Off",
        partsModeBeforeGuess = saved.partsModeBeforeGuess,
    }
    e.amount = math.clamp(math.floor(e.amount), 1, config.MaxParts)
    if e.guess then e.partsMode = false end
    local pump, sessionJob, responseJob
    local timers, cacheSizes = {}, setmetatable({}, {__mode = "k"})
    local nextMaintenance = 0
    local function controlText(value)
        return value:lower():gsub("[%.!,:;%s]+$", ""):gsub("%s+", " ")
    end
    local blacklist = {}
    for _, value in ipairs(config.BlacklistedMessages or {}) do blacklist[controlText(value)] = true end
    local function guessKey(value)
        return value:gsub("[^A-Za-z0-9]", ""):lower()
    end
    local guessBlacklist = {}
    for _, value in ipairs(config.AutoSubmitBlacklist or {}) do
        if type(value) == "string" then
            local key = guessKey(value)
            if key ~= "" then guessBlacklist[key] = true end
        end
    end
    local function emit(message)
        if message then e.status = message end
        deps.changed(e)
    end
    local function trim(s) return s:match("^%s*(.-)%s*$") end
    local function clean(s)
        if not s:find("[<&]") then return trim(s) end
        return trim((s:gsub("<[^>]*>", ""):gsub("&lt;", "<"):gsub("&gt;", ">")
            :gsub("&quot;", '"'):gsub("&apos;", "'"):gsub("&amp;", "&")))
    end
    local function prune(cache, ttl, now)
        local count = 0
        for key, timestamp in pairs(cache) do
            if type(timestamp) ~= "number" or now - timestamp > ttl then cache[key] = nil
            else count += 1 end
        end
        while count > config.CacheLimit do
            local oldest, when = nil, math.huge
            for key, timestamp in pairs(cache) do
                if timestamp < when then oldest, when = key, timestamp end
            end
            if not oldest then break end
            cache[oldest], count = nil, count - 1
        end
        cacheSizes[cache] = count
    end
    local function maintain(now)
        if now < nextMaintenance then return end
        nextMaintenance = now + config.CacheSweepInterval
        prune(e.seenIds, config.MessageIdTTL, now)
        prune(e.seenText, config.DuplicateWindow, now)
        prune(e.attempts, config.AttemptTTL, now)
        prune(e.redeemed, config.RedeemedTTL, now)
    end
    local function cached(cache, key, ttl, now)
        local timestamp = cache[key]
        return type(timestamp) == "number" and now - timestamp <= ttl
    end
    local function remember(cache, key, ttl, now)
        if cacheSizes[cache] == nil then prune(cache, ttl, now) end
        if cache[key] == nil then cacheSizes[cache] += 1 end
        cache[key] = now
        if cacheSizes[cache] > config.CacheLimit then prune(cache, ttl, now) end
    end
    local function cancel(job)
        if not job then return end
        timers[job] = nil
        if deps.cancel then deps.cancel(job) end
    end
    local function later(seconds, fn)
        local version, job = e.epoch, nil
        local function run()
            if job then timers[job] = nil end
            if e.alive and e.epoch == version then fn() end
        end
        job = seconds <= 0 and deps.defer(run) or deps.after(seconds, run)
        if job then timers[job] = true end
        return job
    end
    local function cancelTimers()
        for job in pairs(timers) do cancel(job) end
        sessionJob, responseJob = nil, nil
    end
    local function reset(message, clearTextbox)
        e.epoch += 1
        cancelTimers()
        e.parts, e.partLength, e.pending, e.scheduled, e.halted = {}, 0, nil, false, false
        e.partsRevision += 1
        e.lastPartAt, e.lastResponse = nil, nil
        if clearTextbox then deps.clearTextbox() end
        emit(message)
    end
    local function classify(message)
        if config.ClassifyError then return config.ClassifyError(message) end
        local s = clean(message):lower()
        if s:find("please wait", 1, true) or s:find("cooldown", 1, true)
            or s:find("too fast", 1, true) or s:find("try again later", 1, true) then return "rate" end
        if s:find("invalid code", 1, true) or s:find("code is invalid", 1, true) then return "invalid" end
        if s:find("already", 1, true) and s:find("redeem", 1, true) then return "used" end
        if s:find("expired", 1, true) or s:find("sold out", 1, true) then return "terminal" end
        return "unknown"
    end
    local function candidate()
        local count = e.guess and #e.parts or (e.partsMode and e.amount or 1)
        if count == 0 or #e.parts < count then return nil end
        return table.concat(e.parts, "", 1, count), count
    end
    local function lengthStatus(length)
        return "Code Too Long · " .. length .. " / " .. config.MaxCodeLength .. " Characters"
    end
    local function queue(seconds)
        if e.scheduled then return end
        e.scheduled = true
        later(seconds, function() e.scheduled = false pump() end)
    end
    local function discard(count)
        local remaining, length = {}, 0
        for i = count + 1, #e.parts do
            remaining[#remaining + 1] = e.parts[i]
            length += #e.parts[i]
        end
        e.parts, e.partLength = remaining, length
        e.partsRevision += 1
        if #remaining == 0 then
            cancel(sessionJob) sessionJob = nil
        end
    end
    local function completedStatus(message)
        emit(message)
        later(1.4, function()
            if not e.pending and #e.parts == 0 and e.status == message then
                emit(e.enabled and "Waiting For Announcement..." or "Auto Redeem Off")
            end
        end)
    end
    local function finish(request, kind, message)
        if not e.alive then return end
        local now = deps.now()
        -- A late result may be remembered, but must never consume a newer collection.
        if kind == "success" or kind == "used" then
            remember(e.redeemed, request.code, config.RedeemedTTL, now)
        end
        if e.pending ~= request or request.epoch ~= e.epoch then return end
        cancel(responseJob) responseJob = nil
        e.lastResponse = message
        if kind == "timeout" then
            -- Keep the request tracked: timeout cannot cancel an InvokeServer call.
            request.timedOut = true
            e.halted = true
            emit("Game Response Delayed · Request Still Pending")
            return
        end
        e.pending, e.halted = nil, false
        if kind == "rate" then
            -- The game's wait message is not a useful collection signal.
            -- Keep the parts, skip this exact attempt, and accept the next part.
            emit("Waiting For Next Part...")
            if #e.parts > request.count then pump() end
            return
        end
        if kind == "unknown" then
            -- An unclear reply may have reached the server. Keep this attempt
            -- visible until the player explicitly clears it.
            e.halted = true
            emit("Game reply unclear. Tap Clear")
            return
        end
        if e.guess and kind == "used" then
            emit("Already Redeemed · Waiting For Next Part")
            if #e.parts > request.count then pump() end
            return
        end
        if kind == "success" or kind == "used" then
            discard(request.count)
            deps.clearTextbox()
            completedStatus(kind == "success" and "Code Redeemed" or "Already Redeemed")
            pump()
        elseif e.guess and kind ~= "terminal" then
            emit("Waiting For Next Part...")
            if #e.parts > request.count then pump() end
        elseif kind == "invalid" or kind == "terminal" then
            discard(request.count)
            deps.clearTextbox()
            completedStatus(kind == "invalid" and "Invalid Code"
                or (message:lower():find("sold out", 1, true) and "Code Sold Out" or "Code Expired"))
            pump()
        end
    end
    pump = function()
        if not e.alive or not e.enabled or e.pending or e.halted then return end
        local code, count = candidate()
        if not code then return end
        -- A skipped guess stays collected so the next part can extend it.
        -- Check before history: an old redeemed prefix must not consume it.
        if e.guess and guessBlacklist[guessKey(code)] then
            emit("Guess Skipped · Waiting For Next Part")
            return
        end
        -- The native textbox strips formatting and truncates at 50 characters.
        -- Keep the complete collection visible, but never submit a clipped code.
        if #code > config.MaxCodeLength then emit(lengthStatus(#code)) return end
        local now = deps.now()
        maintain(now)
        if cached(e.redeemed, code, config.RedeemedTTL, now) then
            if e.guess then
                emit("Already Redeemed · Waiting For Next Part")
                return
            end
            discard(count)
            completedStatus("Already Redeemed")
            if #e.parts > 0 then queue(0) end
            return
        end
        if type(deps.skipReplayCode) == "function" and deps.skipReplayCode(code) then
            emit(e.guess and "Guess Skipped · Waiting For Next Part" or "Already Checked")
            return
        end
        if cached(e.attempts, code, config.AttemptTTL, now) then
            if e.guess then emit("Waiting For Next Part...")
            else
                discard(count)
                deps.clearTextbox()
                completedStatus("Already Checked")
                if #e.parts > 0 then queue(0) end
            end
            return
        end
        local ready, reason = deps.ready()
        if not ready then emit(reason or "Waiting For The Code Box") return end
        local request = {code = code, count = count, epoch = e.epoch,
            shown = table.concat(e.parts, "+", 1, count)}
        e.pending = request
        e.lastSubmitted, e.submissions = code, (e.submissions or 0) + 1
        e.lastShown = request.shown
        e.lastLatency = math.max(0, now - (e.lastPartAt or now))
        remember(e.attempts, code, config.AttemptTTL, now)
        emit("Redeeming Code...")
        responseJob = later(config.ResponseTimeout, function()
            if e.pending == request then finish(request, "timeout", "") end
        end)
        local ok = pcall(deps.submit, code, function(success, message)
            finish(request, success and "success" or classify(message or ""), message or "")
        end)
        if not ok then finish(request, "unknown", "Submit Adapter Failed") end
    end
    function e:receive(message, duration, sound, location, senderId, messageId, remove)
        if not self.alive or self.halted then return false end
        if not self.enabled then return false end
        if location ~= "Top" or remove or type(message) ~= "string" then return false end
        local sender = tonumber(senderId)
        if config.RequireSenderId and sender ~= config.SammyUserId then return false end
        if senderId ~= nil and sender ~= config.SammyUserId then return false end
        local plain = clean(message)
        local now = deps.now()
        maintain(now)
        local idKey = messageId ~= nil and (tostring(senderId) .. ":" .. tostring(messageId) .. ":" .. plain) or nil
        if idKey and cached(self.seenIds, idKey, config.MessageIdTTL, now) then return false end
        local part, index
        local lower = plain:lower()
        if not part and blacklist[controlText(plain)] then return false end
        if not part and config.ExtractPart then
            local ok, a, b = pcall(config.ExtractPart, plain)
            if not ok then emit("Part Filter Error · Check Configuration") return false end
            part, index = a, b
        elseif not part then
            -- Bare parts are the fast path; preserve their original case.
            if config.AcceptBareParts and plain:match("^[A-Za-z0-9]+$") then part = plain
            else
                local n, value = plain:match("^[Pp][Aa][Rr][Tt]%s*(%d+)%s*:%s*(.+)$")
                if n then part, index = value, tonumber(n) end
                part = part or plain:match("^[Cc][Oo][Dd][Ee]%s*:%s*(.+)$")
                if not part and config.AcceptBareParts and config.AcceptSentenceParts ~= false then part = plain end
            end
        end
        if type(part) ~= "string" then return false end
        -- Match CodesController's textbox cleanup without its destructive truncation.
        -- Case is significant; spaces, newlines and punctuation are formatting.
        if not part:match("^[A-Za-z0-9]+$") then part = part:gsub("[^A-Za-z0-9]", "") end
        if #part < config.MinPartLength then return false end
        if index ~= nil and (type(index) ~= "number" or index % 1 ~= 0 or index < 1) then return false end
        local textKey = tostring(senderId) .. ":" .. plain
        -- Text can legitimately repeat in different code parts. Only a matching
        -- message identity proves redelivery; text-only filtering is optional.
        if not idKey and config.DuplicateWindow > 0
            and cached(self.seenText, textKey, config.DuplicateWindow, now) then return false end
        local expectedIndex = self.partsMode and not self.guess and (#self.parts % self.amount) + 1 or #self.parts + 1
        if index and index ~= expectedIndex then emit("Part Order Changed · Press Clear") return false end
        if #self.parts >= config.MaxParts then
            self.halted = true emit("Too Many Parts · Press Clear") return false
        end
        if idKey then remember(self.seenIds, idKey, config.MessageIdTTL, now) end
        remember(self.seenText, textKey, config.DuplicateWindow, now)
        self.parts[#self.parts + 1] = part
        self.partLength += #part
        self.partsRevision += 1
        self.lastPartAt = now
        if not self.pending and self.partLength > config.MaxCodeLength
            and (self.guess or not self.partsMode or #self.parts <= self.amount) then
            emit(lengthStatus(self.partLength))
        else emit("Part " .. #self.parts .. " Detected") end
        cancel(sessionJob) sessionJob = nil
        if not self.guess and (not self.partsMode or #self.parts >= self.amount) then
            pump()
        else
            queue(0)
        end
        -- Start the idle timer after the immediate submit attempt. Allocating a
        -- delayed task should not hold up the game's Confirm button.
        if #self.parts > 0 then
            sessionJob = later(config.SessionTimeout, function()
                if self.pending then return end
                if #self.parts > 0 then
                    reset("Waiting For Announcement...", true)
                end
            end)
        end
        return true
    end
    function e:clear(retryFailed)
        if retryFailed then
            self.attempts, self.seenIds, self.seenText = {}, {}, {}
            nextMaintenance = 0
        end
        reset(self.enabled and "Waiting For Announcement..." or "Auto Redeem Off", true)
    end
    function e:setEnabled(value)
        self.enabled = value == true
        self:clear()
    end
    function e:setGuess(value)
        local nextGuess = value == true
        if nextGuess and not self.guess then
            self.partsModeBeforeGuess = self.partsMode
            self.partsMode = false
        elseif not nextGuess and self.guess then
            self.partsMode = self.partsModeBeforeGuess == true
        end
        self.guess = nextGuess
        self:clear()
    end
    function e:setPartsMode(value)
        self.partsMode = value == true
        if self.partsMode then self.guess = false end
        self.partsModeBeforeGuess = nil
        self:clear()
    end
    function e:setAmount(value)
        self.amount = math.clamp(math.floor(value), 1, config.MaxParts)
        self:clear()
    end
    function e:wake() pump() end
    function e:stop()
        self.alive = false self.epoch += 1 self.enabled = false
        cancelTimers()
    end
    function e:snapshot()
        return {enabled = self.enabled, guess = self.guess, partsMode = self.partsMode, amount = self.amount,
            partsModeBeforeGuess = self.partsModeBeforeGuess,
            redeemed = self.redeemed, attempts = self.attempts}
    end
    if e.enabled then
        e.status = "Waiting For Announcement..."
    end
    return e
end


-- Send confirmed redemptions to the configured webhook once.
local function createWebhookRewardRecognizer(animals)
    local names = {}
    if type(animals) == "table" then
        for name in pairs(animals) do
            if type(name) == "string" and name ~= "" and #name <= 512 then
                names[#names + 1] = {name = name, text = name:lower():gsub("%s+", " ")}
            end
        end
    end
    table.sort(names, function(a, b) return #a.text == #b.text and a.text < b.text or #a.text > #b.text end)
    local function wordByte(value) return value ~= "" and value:match("[%w_\128-\255]") ~= nil end
    local function listGap(value)
        if value:find("[%.!?;:]") then return false end
        value = value:gsub("%f[%a]and%f[%A]", ""):gsub("[%s,'\"&]", "")
        return value == ""
    end
    return function(message)
        if type(message) ~= "string" then return nil end
        local text = message:gsub("&amp;", "&"):gsub("&apos;", "'"):gsub("&quot;", '"')
            :gsub("<[^>]*>", ""):lower():gsub("%s+", " ")
        if not text:match("%f[%a]spawned%f[%A]") and not text:match("%f[%a]received%f[%A]") then return nil end
        -- Negative/uncertain wording is deliberately left as the native message.
        for _, negative in ipairs({"not", "failed", "cannot", "invalid", "unable", "error"}) do
            if text:match("%f[%a]" .. negative .. "%f[%A]") then return nil end
        end
        if text:find("can't", 1, true) or text:find("couldn't", 1, true) or text:find("wasn't", 1, true) then return nil end
        local matches = {}
        -- Longest names claim their span first, so a shorter catalog name inside
        -- another animal cannot create a second, invented reward.
        for _, entry in ipairs(names) do
            local from = 1
            while true do
                local first, last = text:find(entry.text, from, true)
                if not first then break end
                from = last + 1
                if not wordByte(text:sub(first - 1, first - 1)) and not wordByte(text:sub(last + 1, last + 1)) then
                    local overlap = false
                    for _, existing in ipairs(matches) do
                        if first <= existing.last and last >= existing.first then overlap = true break end
                    end
                    if not overlap then matches[#matches + 1] = {first = first, last = last, name = entry.name} end
                end
            end
        end
        table.sort(matches, function(a, b) return a.first < b.first end)
        for _, entry in ipairs(matches) do
            local before = text:sub(1, entry.first - 1):gsub("['\"]", "")
            local after = text:sub(entry.last + 1):gsub("^['\"]", "")
            for _, verb in ipairs({"spawned", "received"}) do
                for _, article in ipairs({"", "a", "an", "the"}) do
                    local ending = article == "" and (verb .. "%s+$") or (verb .. "%s+" .. article .. "%s+$")
                    if before:match("%f[%a]" .. ending) then entry.reliable = true end
                end
            end
            for _, prefix in ipairs({"has%s+been", "have%s+been", "was", "were"}) do
                if after:match("^%s+" .. prefix .. "%s+spawned%f[%A]")
                    or after:match("^%s+" .. prefix .. "%s+successfully%s+spawned%f[%A]") then entry.reliable = true end
            end
            if after:match("^%s+spawned%f[%A]") then entry.reliable = true end
        end
        for index = 2, #matches do
            local previous, current = matches[index - 1], matches[index]
            if previous.reliable and listGap(text:sub(previous.last + 1, current.first - 1)) then current.reliable = true end
        end
        for index = #matches - 1, 1, -1 do
            local current, following = matches[index], matches[index + 1]
            if following.reliable and listGap(text:sub(current.last + 1, following.first - 1)) then current.reliable = true end
        end
        local result, seen = {}, {}
        for _, entry in ipairs(matches) do
            if entry.reliable and not seen[entry.name] then result[#result + 1], seen[entry.name] = entry.name, true end
        end
        return #result > 0 and table.concat(result, ", ") or nil
    end
end

local function createRedemptionWebhook(config, deps, saved)
    config, deps, saved = config or {}, deps or {}, saved or {}
    local w = {alive = true, status = "Webhook Off", postedCount = 0, failedCount = 0, pendingCount = 0}
    local history, jobs, active = {}, {}, {}
    local count, sequence = 0, 0
    local configuredLimit = tonumber(config.WebhookCacheLimit) or 256
    if configuredLimit ~= configuredLimit then configuredLimit = 256 end
    local limit = math.clamp(math.floor(configuredLimit), 1, 2048)
    local function emit(status)
        if status then w.status = status end
        if type(deps.changed) == "function" then pcall(deps.changed, w) end
    end
    local function now()
        if type(deps.now) == "function" then
            local ok, value = pcall(deps.now)
            if ok and type(value) == "number" and value == value and math.abs(value) < math.huge then return value end
        end
        return os.time()
    end
    local function codeValue(value)
        if type(value) ~= "string" then return nil end
        local code = value:match("^%s*(.-)%s*$")
        if #code == 0 or #code > 50 or not code:match("^[A-Za-z0-9]+$") then return nil end
        return code, code:lower()
    end
    local function endpoint()
        if config.WebhookEnabled ~= true then return nil, "disabled" end
        local value = config.WebhookUrl
        if type(value) ~= "string" or #value > 4096 then return nil, "invalid_url" end
        value = value:match("^%s*(.-)%s*$")
        if not value:match("^https://discord%.com/api/webhooks/%d+/[A-Za-z0-9_%.%-]+$") then
            return nil, "invalid_url"
        end
        return value
    end
    local function truncate(value, maxCharacters)
        local length = utf8.len(value)
        if not length then value = value:gsub("[\128-\255]", "") length = #value end
        if length <= maxCharacters then return value end
        local nextByte = utf8.offset(value, maxCharacters - 2)
        return value:sub(1, nextByte - 1) .. "..."
    end
    local function lowercasePlain(value)
        value = tostring(value or ""):gsub("&amp;", "&"):gsub("&apos;", "'")
            :gsub("&quot;", '"'):gsub("&lt;", "<"):gsub("&gt;", ">")
            :gsub("<[^>]*>", ""):gsub("[%z\1-\31\127]", " ")
            :gsub("[`*_~|\\]", ""):gsub("@", "(at)")
        local ok, result = pcall(function()
            local characters = {}
            for _, point in utf8.codes(value) do
                local emoji = (point >= 0x1F000 and point <= 0x1FAFF)
                    or (point >= 0x2600 and point <= 0x27BF)
                    or (point >= 0x2300 and point <= 0x23FF)
                    or (point >= 0x2190 and point <= 0x21FF)
                    or (point >= 0x2B00 and point <= 0x2BFF)
                    or point == 0xA9 or point == 0xAE or point == 0x203C or point == 0x2049
                    or point == 0x2122 or point == 0x2139 or point == 0x2934 or point == 0x2935
                    or point == 0x3030 or point == 0x303D or point == 0x3297 or point == 0x3299
                    or point == 0xFE0F or point == 0xFE0E or point == 0x200D or point == 0x20E3
                if not emoji then
                    if (point >= 0x41 and point <= 0x5A) or (point >= 0xC0 and point <= 0xD6)
                        or (point >= 0xD8 and point <= 0xDE) or (point >= 0x410 and point <= 0x42F)
                        or (point >= 0x391 and point <= 0x3A1) or (point >= 0x3A3 and point <= 0x3AB) then
                        point += 0x20
                    elseif point >= 0x400 and point <= 0x40F then point += 0x50
                    elseif point == 0x130 then point = 0x69
                    elseif point == 0x178 then point = 0xFF
                    elseif point == 0x1E9E then point = 0xDF
                    elseif ((point >= 0x100 and point <= 0x12F)
                        or (point >= 0x132 and point <= 0x137)
                        or (point >= 0x14A and point <= 0x177)) and point % 2 == 0 then point += 1
                    elseif ((point >= 0x139 and point <= 0x148)
                        or (point >= 0x179 and point <= 0x17E)) and point % 2 == 1 then point += 1 end
                    characters[#characters + 1] = utf8.char(point)
                end
            end
            return table.concat(characters)
        end)
        if not ok then result = value:gsub("[\128-\255]", ""):lower() end
        return result:lower():gsub("%s+", " "):match("^%s*(.-)%s*$")
    end
    local function safeDisplayText(value)
        value = tostring(value or ""):gsub("&amp;", "&"):gsub("&apos;", "'")
            :gsub("&quot;", '"'):gsub("&lt;", "<"):gsub("&gt;", ">")
            :gsub("<[^>]*>", ""):gsub("[%z\1-\31\127]", " ")
            :gsub("[`*_~|\\]", ""):gsub("@", "(at)")
        return value:gsub("%s+", " "):match("^%s*(.-)%s*$")
    end
    local function rewardName(message)
        if type(deps.recognizeReward) == "function" then
            local ok, reward = pcall(deps.recognizeReward, message)
            if ok and type(reward) == "string" then
                reward = safeDisplayText(reward)
                if reward ~= "" then return truncate(reward, 256) end
            end
        end
        -- Only an explicit brainrot label is sufficient without a known-name
        -- catalog adapter. Generic "you received ..." can describe currency.
        local reward = message:match("%f[%a]brainrot%f[%A]%s*[:%-]%s*(.+)")
            or message:match("^you%s+received%s+a?%s*brainrot%s+(.+)$")
            or message:match("^spawned%s+brainrot%s*[:%-]?%s*(.+)$")
            or message:match("^brainrot%s+spawned%s*[:%-]?%s*(.+)$")
            or message:match("^successfully%s+redeemed%s+brainrot%s*[:%-]?%s*(.+)$")
            or message:match("^you%s+spawned%s+(.+)%s+brainrot[.!]?$" )
        if not reward then return nil end
        reward = reward:match("^([^!;]+)") or ""
        reward = reward:gsub("%s+has%s+been%s+spawned.*$", ""):gsub("[%.%s]+$", "")
        if reward == "" then return nil end
        return truncate(reward, 256)
    end
    local function payloadFor(code, message)
        local messageText = truncate(lowercasePlain(message), 4000)
        local reward = rewardName(messageText)
        local playerName = type(deps.playerName) == "function" and deps.playerName() or "Unknown"
        local serverName = type(deps.serverName) == "function" and deps.serverName() or "Steal a Brainrot"
        playerName = truncate(safeDisplayText(playerName), 80)
        serverName = truncate(safeDisplayText(serverName), 80)
        local fields = {
            {name = "🧠 Brainrot", value = reward or "Not detected in game response", inline = false},
            {name = "🌍 Server", value = serverName ~= "" and serverName or "Steal a Brainrot", inline = true},
            {name = "👤 Player", value = playerName ~= "" and playerName or "Unknown", inline = true},
            {name = "🔑 Last Code", value = code, inline = false},
        }
        local embed = {
            title = "✨ Brainrot Spawned!",
            description = reward and (reward .. " has spawned!") or "A code was redeemed, but the spawned Brainrot could not be confirmed from the game response.",
            color = 14217739,
            fields = fields,
            footer = {text = "XV Redeemer • Christmas"},
        }
        if type(deps.avatarUrl) == "function" then
            local avatar = deps.avatarUrl()
            if type(avatar) == "string" and avatar:match("^https://") then embed.thumbnail = {url = avatar} end
        end
        return {embeds = {embed}, allowed_mentions = {parse = {}}}
    end
    local function oldestRemovable()
        local oldestKey, oldest
        for key, record in pairs(history) do
            if not active[record] and (not oldest or record.order < oldest.order
                or (record.order == oldest.order and key < oldestKey)) then
                oldestKey, oldest = key, record
            end
        end
        return oldestKey
    end
    local function makeRoom()
        while count >= limit do
            local oldest = oldestRemovable()
            if not oldest then return false end
            history[oldest], count = nil, count - 1
        end
        return true
    end
    local function import(records, state)
        if type(records) ~= "table" then return end
        for key, source in pairs(records) do
            local _, normalized = codeValue(key)
            if normalized and not history[normalized] then
                local actual = type(source) == "table" and source.code or key
                local code, actualKey = codeValue(actual)
                if actualKey ~= normalized then code = key end
                local order = type(source) == "table" and tonumber(source.order) or nil
                if not order or order ~= order or math.abs(order) == math.huge then order = sequence + 1 end
                sequence = math.max(sequence, order)
                local timestamp = type(source) == "table" and tonumber(source.at) or tonumber(source)
                if timestamp and (timestamp ~= timestamp or math.abs(timestamp) == math.huge) then timestamp = nil end
                history[normalized] = {code = code, at = timestamp or now(), order = order, state = state}
                count += 1
                if state == "posted" then w.postedCount += 1 end
            end
        end
    end
    import(saved.posted, "posted")
    import(saved.reserved, "reserved")
    while count > limit do
        local oldest = oldestRemovable()
        if not oldest then break end
        history[oldest], count = nil, count - 1
    end
    local function finish(record, successful, status)
        jobs[record], active[record] = nil, nil
        record.state = successful and "posted" or "failed"
        w.pendingCount = math.max(0, w.pendingCount - 1)
        if successful then w.postedCount += 1 else w.failedCount += 1 end
        if w.alive then emit(status) end
    end
    function w:successful(value, message)
        if not self.alive then return false, "stopped" end
        local url, reason = endpoint()
        if not url then
            emit(reason == "disabled" and "Webhook Off" or "Webhook URL Not Configured")
            return false, reason
        end
        local code, key = codeValue(value)
        if not code then return false, "invalid_code" end
        if history[key] then return false, "duplicate" end
        if type(deps.request) ~= "function" or type(deps.encode) ~= "function" or type(deps.defer) ~= "function" then
            emit("Webhook Transport Unavailable")
            return false, "unavailable"
        end
        if not makeRoom() then emit("Webhook Queue Full") return false, "queue_full" end
        sequence += 1
        local record = {code = code, at = now(), order = sequence, state = "reserved"}
        history[key], count, active[record] = record, count + 1, true
        self.pendingCount += 1
        local started = false
        local ok, job = pcall(deps.defer, function()
            started = true
            if not self.alive or record.state ~= "reserved" then return end
            -- Configuration may have been switched off while this job was queued.
            local currentUrl = endpoint()
            if currentUrl ~= url then finish(record, false, "Webhook Cancelled") return end
            local encoded, body = pcall(function() return deps.encode(payloadFor(code, message)) end)
            if not encoded or type(body) ~= "string" then
                finish(record, false, "Webhook Encoding Failed") return
            end
            record.state = "sending"
            local sent, response = pcall(deps.request, {
                Url = url .. "?wait=true", Method = "POST",
                Headers = {["Content-Type"] = "application/json"}, Body = body,
            })
            if not sent then finish(record, false, "Webhook Request Failed") return end
            local status = type(response) == "table" and tonumber(response.StatusCode or response.status_code or response.status) or nil
            if status and (status ~= status or status < 100 or status > 599 or status % 1 ~= 0) then status = nil end
            if status and status >= 200 and status < 300 then
                finish(record, true, "Webhook Posted")
            elseif status == 429 then
                finish(record, false, "Webhook Rate Limited")
            elseif status then
                finish(record, false, "Webhook HTTP " .. tostring(math.floor(status)))
            else finish(record, false, "Webhook Response Unclear") end
        end)
        if not ok or (job == nil and not started) then
            if active[record] then finish(record, false, "Webhook Scheduling Failed") end
            return false, "schedule_failed"
        end
        if active[record] then jobs[record] = job end
        if not started then emit("Webhook Queued") end
        return true
    end
    function w:stop()
        if not self.alive then return end
        self.alive = false
        for record, job in pairs(jobs) do
            if type(deps.cancel) == "function" then pcall(deps.cancel, job) end
            jobs[record], active[record] = nil, nil
        end
        self.pendingCount = 0
        self.status = "Webhook Stopped"
    end
    function w:snapshot()
        local snapshot = {posted = {}, reserved = {}}
        for key, record in pairs(history) do
            local target = record.state == "posted" and snapshot.posted or snapshot.reserved
            target[key] = {code = record.code, at = record.at, order = record.order}
        end
        return snapshot
    end
    local initialUrl, reason = endpoint()
    w.status = initialUrl and "Webhook Ready" or (reason == "disabled" and "Webhook Off" or "Webhook URL Not Configured")
    return w
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local Tween = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
if not player then warn("XV Redeemer: run in a client") return end
local playerGui = player:WaitForChild("PlayerGui", 20)
if not playerGui then warn("XV Redeemer: PlayerGui not ready") return end
local env = getgenv and getgenv() or _G
local KEY, GUI_NAME = "__xv_redeemer", "XVRedeemer"
local previous = env[KEY] or env.__xv_redeemer_prev
env.__xv_settings_store = createSettingsStore(Config, {
    encode = function(value) return game:GetService("HttpService"):JSONEncode(value) end,
    decode = function(value) return game:GetService("HttpService"):JSONDecode(value) end,
    read = type(readfile) == "function" and readfile or nil,
    write = type(writefile) == "function" and writefile or nil,
})
local saved = env.__xv_settings_store:load() or {}
if previous and previous.alive ~= false and not previous.closing and type(previous.snapshot) == "function" then
    local ok, snapshot = pcall(previous.snapshot)
    if ok and type(snapshot) == "table" then saved = snapshot end
end
local stopped = previous and type(previous.stop) == "function" and pcall(previous.stop)
if previous and not stopped and type(previous) == "table" then
    previous.alive = false
    for _, connection in ipairs(previous.connections or {}) do pcall(connection.Disconnect, connection) end
    for _, undo in ipairs(previous.restore or {}) do pcall(undo) end
    for thread in pairs(previous.jobs or {}) do pcall(task.cancel, thread) end
    for _, tween in pairs(previous.tweens or {}) do pcall(tween.Cancel, tween) end
end
for _, name in ipairs({GUI_NAME, "PrivateAutoCodeRedeemer"}) do
    local oldGui = playerGui:FindFirstChild(name)
    if oldGui then oldGui:Destroy() end
end
local state = {alive = true, connections = {}, jobs = {}, tweens = {}, restore = {},
    width = saved.width or 316, height = 316, collapsed = saved.collapsed == true,
    x = saved.x, y = saved.y}
env[KEY] = state
state.submissionLedger = saved.submissionLedger or {}
local engine, refresh, fit, redemptionWebhook, ensureSetup, adminHelper, gui
state.stop = function()
    if not state.alive then return end
    if state.persistSettings then state.persistSettings(true) end
    state.alive = false
    if redemptionWebhook then pcall(redemptionWebhook.stop, redemptionWebhook) end
    if adminHelper then pcall(adminHelper.stop, adminHelper) end
    if engine then pcall(engine.stop, engine) end
    for _, connection in ipairs(state.connections) do pcall(connection.Disconnect, connection) end
    for _, undo in ipairs(state.restore) do pcall(undo) end
    for thread in pairs(state.jobs) do pcall(task.cancel, thread) end
    for _, tween in pairs(state.tweens) do pcall(tween.Cancel, tween) end
    if gui and gui.Parent then gui:Destroy() end
    if env[KEY] == state then env[KEY] = nil end
end
local notification, notificationRemote, codesScript, codeBox, codeButton, codesFlags
local codesEnabled, buttonConnected, codeBoxReady = true, false, false
local flight, readyReason = nil, "connecting to game..."

local function connect(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(state.connections, connection)
    return connection
end
local function after(seconds, callback)
    local thread
    thread = task.delay(seconds, function()
        state.jobs[thread] = nil
        if state.alive then callback() end
    end)
    state.jobs[thread] = true
    return thread
end
local function defer(callback)
    local thread
    thread = task.defer(function()
        state.jobs[thread] = nil
        if state.alive then callback() end
    end)
    state.jobs[thread] = true
    return thread
end
local function cancelJob(thread)
    if not thread then return end
    state.jobs[thread] = nil
    pcall(task.cancel, thread)
end
local function titleCase(value)
    return (value:gsub("%a[%w']*", function(word) return word:sub(1, 1):upper() .. word:sub(2) end))
end
local function animate(item, properties, duration)
    local old = state.tweens[item]
    if old then old:Cancel() end
    local tween = Tween:Create(item, TweenInfo.new(duration or 0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), properties)
    state.tweens[item] = tween
    tween.Completed:Once(function() if state.tweens[item] == tween then state.tweens[item] = nil end end)
    tween:Play()
end
local function make(class, parent, properties)
    local object = Instance.new(class)
    for key, value in pairs(properties or {}) do object[key] = value end
    object.Parent = parent
    return object
end
-- One built-in Halloween palette. All ornaments use native, passive UI shapes.
Halloween = {
    background = Color3.fromRGB(10, 7, 9),
    surfaceTop = Color3.fromRGB(17, 11, 15),
    surfaceBottom = Color3.fromRGB(10, 7, 9),
    accent = Color3.fromRGB(255, 70, 150),
    highlight = Color3.fromRGB(255, 170, 205),
    muted = Color3.fromRGB(150, 138, 150),
    white = Color3.fromRGB(248, 244, 248),
    purple = Color3.fromRGB(255, 70, 150),
    green = Color3.fromRGB(250, 68, 147),
    red = Color3.fromRGB(255, 85, 95),
    card = Color3.fromRGB(18, 12, 16),
    field = Color3.fromRGB(7, 4, 6),
    off = Color3.fromRGB(38, 26, 34),
}

local accent, highlight, muted = Halloween.accent, Halloween.highlight, Halloween.muted
local white, cardColor, fieldColor = Halloween.white, Halloween.card, Halloween.field
local function mobileLayout()
    return Input.TouchEnabled and not Input.KeyboardEnabled
end
local function fitScale(width, height, area)
    local limit = mobileLayout() and 0.76 or 1
    return math.min(limit, math.max(0.1, (area.X - 24) / width), math.max(0.1, (area.Y - 24) / height))
end
local function round(object, radius) make("UICorner", object, {CornerRadius = UDim.new(0, radius)}) end
local function stroke(object, color, alpha)
    return make("UIStroke", object, {Color = color, Transparency = alpha or 0.7, Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border})
end
local function text(parent, name, value, position, size, fontSize, color, bold)
    return make("TextLabel", parent, {Name = name, Text = value, Position = position, Size = size,
        Font = bold and Enum.Font.GothamBold or Enum.Font.GothamMedium, TextSize = fontSize,
        TextColor3 = color or white, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd})
end
local function ease(item, properties, duration, style)
    local old = state.tweens[item]
    if old then old:Cancel() end
    local tween = Tween:Create(item, TweenInfo.new(duration, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), properties)
    state.tweens[item] = tween
    tween.Completed:Once(function() if state.tweens[item] == tween then state.tweens[item] = nil end end)
    tween:Play()
end
-- Press feedback. Marked so window close (which disconnects everything) is unaffected.
local function pressable(b)
    local bounce = make("UIScale", b, {Scale = 1})
    connect(b.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            ease(bounce, {Scale = 0.95}, 0.08)
        end
    end)
    local function release() ease(bounce, {Scale = 1}, 0.28, Enum.EasingStyle.Back) end
    connect(b.InputEnded, release)
    connect(b.MouseLeave, release)
end
local function button(parent, name, label, position, size, primary)
    local bg = primary and Color3.fromRGB(196, 52, 115) or Color3.fromRGB(27, 18, 24)
    local hover = primary and Color3.fromRGB(234, 64, 137) or Color3.fromRGB(44, 27, 38)
    local b = make("TextButton", parent, {Name = name, Text = label, Position = position, Size = size,
        Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = white,
        BackgroundColor3 = bg, AutoButtonColor = false, BorderSizePixel = 0})
    round(b, 8)
    local outline = stroke(b, primary and Color3.fromRGB(255, 170, 205) or accent, primary and 0.55 or 0.78)
    connect(b.MouseEnter, function()
        ease(b, {BackgroundColor3 = hover}, 0.16)
        ease(outline, {Transparency = 0.2}, 0.16)
    end)
    connect(b.MouseLeave, function()
        ease(b, {BackgroundColor3 = bg}, 0.22)
        ease(outline, {Transparency = primary and 0.55 or 0.78}, 0.22)
    end)
    pressable(b)
    return b
end
-- ON / OFF chip used by the Helper window. Returns render(on).
local function makeSwitch(parent, position, z)
    local chip = make("TextLabel", parent, {Name = "chip", Position = position, Size = UDim2.fromOffset(38, 20),
        BackgroundColor3 = Halloween.off, Text = "OFF", Font = Enum.Font.GothamBold, TextSize = 10,
        TextColor3 = muted, BorderSizePixel = 0, ZIndex = z})
    round(chip, 5)
    chip:SetAttribute("xv_window_animation", true)
    local last
    return function(on)
        on = on == true
        if on == last then return end
        chip.Text = on and "ON" or "OFF"
        local props = {BackgroundColor3 = on and accent or Halloween.off, TextColor3 = on and Halloween.background or muted}
        if last == nil then chip.BackgroundColor3, chip.TextColor3 = props.BackgroundColor3, props.TextColor3
        else ease(chip, props, 0.2) end
        last = on
    end
end

gui = make("ScreenGui", playerGui, {Name = GUI_NAME, ResetOnSpawn = false, IgnoreGuiInset = false,
    DisplayOrder = 90, ZIndexBehavior = Enum.ZIndexBehavior.Sibling})
state.gui = gui
gui:SetAttribute("theme", "XV")
local root = make("Frame", gui, {Name = "safe_area", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1})
local shadow = make("Frame", root, {Name = "shadow", BackgroundColor3 = Color3.new(0, 0, 0),
    BackgroundTransparency = 0.65, BorderSizePixel = 0, ZIndex = 0})
round(shadow, 24)
local shadowScale = make("UIScale", shadow, {Scale = 1})
local panel = make("CanvasGroup", root, {Name = "panel", Size = UDim2.fromOffset(state.width, state.height),
    BackgroundColor3 = Halloween.background, BackgroundTransparency = 1,
    BorderSizePixel = 0, GroupTransparency = 1})
round(panel, 14)
local panelStroke = stroke(panel, accent, 0.3)
panelStroke.Thickness = 1.5

panelStroke.Transparency = 0.45
local surface = make("Frame", panel, {Name = "surface", Size = UDim2.fromScale(1, 1), ZIndex = 0,
    BackgroundColor3 = Halloween.background, BackgroundTransparency = 0, BorderSizePixel = 0})
round(surface, 14)

make("UIGradient", surface, {Rotation = 90, Color = ColorSequence.new(
    Color3.fromRGB(255, 255, 255), Color3.fromRGB(175, 165, 172))})
function state.makeBadge(parent, name, x, y, size)
    local badge = make("Frame", parent, {Name = name, Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.fromRGB(10, 7, 9), BorderSizePixel = 0})
    round(badge, size / 2)
    stroke(badge, accent, 0.1).Thickness = 1.5
    make("TextLabel", badge, {Name = "mark", Text = "XV", Font = Enum.Font.GothamBlack, TextSize = 11,
        TextColor3 = highlight, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1)})
    return badge
end
function state.headerRule(parent, y)
    return make("Frame", parent, {Name = "header_rule", Position = UDim2.fromOffset(0, y),
        Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = accent, BackgroundTransparency = 0.55, BorderSizePixel = 0})
end
local scale = make("UIScale", panel, {Name = "ui_scale", Scale = 1})
-- ── Header ──────────────────────────────────────────────────────
local header = make("Frame", panel, {Name = "header", Size = UDim2.new(1, 0, 0, 42),
    BackgroundTransparency = 1, BorderSizePixel = 0, Active = true})
local avatar = make("ImageLabel", header, {Name = "avatar", Position = UDim2.fromOffset(10, 8),
    Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Halloween.card, Image = "", BorderSizePixel = 0})
round(avatar, 8)
stroke(avatar, accent, 0.4)
local dot = make("Frame", header, {Name = "dot", Position = UDim2.fromOffset(33, 31), Size = UDim2.fromOffset(8, 8),
    BackgroundColor3 = muted, BorderSizePixel = 0, ZIndex = 3})
round(dot, 4)
state.headerDot = dot
text(header, "title", "XV REDEEMER", UDim2.fromOffset(48, 7), UDim2.new(1, -116, 0, 16), 13, highlight, true)
local display = text(header, "display_name", player.DisplayName, UDim2.fromOffset(48, 23),
    UDim2.new(1, -116, 0, 13), 10, muted)

local function headerButton(name, label, x)
    local b = make("TextButton", header, {Name = name, Text = label,
        Position = UDim2.new(1, x, 0, 10), Size = UDim2.fromOffset(24, 24),
        Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = muted,
        BackgroundTransparency = 1, AutoButtonColor = false, BorderSizePixel = 0})
    pressable(b)
    return b
end
local expand = headerButton("expand", "−", -60)
local close = headerButton("close", "×", -32)

-- ── Bottom dock ─────────────────────────────────────────────────
local TAB_NAMES = {"Auto", "Feed"}
local dock = make("CanvasGroup", panel, {Name = "dock", Position = UDim2.new(0, 0, 1, -36),
    Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = Halloween.card, BorderSizePixel = 0})
local tabSlider = make("Frame", dock, {Name = "slider", Position = UDim2.new(0, 24, 0, 0),
    Size = UDim2.new(0.5, -48, 0, 2), BackgroundColor3 = accent, BorderSizePixel = 0})
local tabButtons = {}
for i, name in ipairs(TAB_NAMES) do
    tabButtons[i] = make("TextButton", dock, {Name = "tab_" .. name:lower(), Text = name:upper(),
        Position = UDim2.new((i - 1) / 2, 0, 0, 2), Size = UDim2.new(0.5, 0, 1, -2),
        Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = muted, BackgroundTransparency = 1,
        AutoButtonColor = false, BorderSizePixel = 0})
end

local content = make("CanvasGroup", panel, {Name = "content", Position = UDim2.fromOffset(10, 46),
    Size = UDim2.new(1, -20, 1, -90), BackgroundTransparency = 1})

local tabPages = {}
for i = 1, #TAB_NAMES do
    tabPages[i] = make("Frame", content, {Name = "page_" .. TAB_NAMES[i]:lower(),
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = i == 1})
end

local activeTab
local function selectTab(index)
    if activeTab == index then return end
    local first = activeTab == nil
    activeTab = index
    for i, page in ipairs(tabPages) do page.Visible = i == index end
    for i, tb in ipairs(tabButtons) do tb.TextColor3 = i == index and white or muted end
    local at = UDim2.new((index - 1) / 2, 24, 0, 0)
    if first then tabSlider.Position = at return end
    ease(tabSlider, {Position = at}, 0.3)
    tabPages[index].Position = UDim2.fromOffset(0, 14)
    ease(tabPages[index], {Position = UDim2.fromOffset(0, 0)}, 0.3)
end
for i, tb in ipairs(tabButtons) do
    connect(tb.Activated, function() selectTab(i) end)
end
selectTab(1)


local function card(name, y, h, parent)
    local frame = make("Frame", parent, {Name = name, Position = UDim2.fromOffset(0, y),
        Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = Color3.fromRGB(19, 12, 17), BorderSizePixel = 0})
    round(frame, 9)
    stroke(frame, accent, 0.82)
    return frame
end
local toggles = {}

-- Code readout: status, code, and one bar segment per expected part.
local statusCard = card("status", 0, 74, tabPages[1])
local dot = make("Frame", statusCard, {Name = "dot", Visible = false, BackgroundColor3 = muted, BorderSizePixel = 0})
local statusLabel = text(statusCard, "message", "Connecting To Game...", UDim2.fromOffset(10, 6),
    UDim2.new(1, -90, 0, 13), 10, muted)
local progressCount = text(statusCard, "progress_count", "0 Parts", UDim2.new(1, -80, 0, 6),
    UDim2.fromOffset(70, 13), 10, accent, true)
progressCount.TextXAlignment = Enum.TextXAlignment.Right
local field = make("Frame", statusCard, {Name = "field", Position = UDim2.fromOffset(8, 24),
    Size = UDim2.new(1, -16, 0, 34), BackgroundColor3 = Halloween.field, BorderSizePixel = 0})
round(field, 6)
local fieldStroke = stroke(field, accent, 0.85)
local preview = text(field, "preview", "Waiting For Parts...", UDim2.fromOffset(8, 5),
    UDim2.new(1, -16, 1, -10), 18, white, true)
preview.TextXAlignment = Enum.TextXAlignment.Center
preview.TextScaled = true
make("UITextSizeConstraint", preview, {MinTextSize = 8, MaxTextSize = 18})
local progressTrack = make("Frame", statusCard, {Name = "progress_track", Position = UDim2.fromOffset(8, 64),
    Size = UDim2.new(1, -16, 0, 4), BackgroundColor3 = Halloween.off, BorderSizePixel = 0, ClipsDescendants = true})
local progressFill = make("Frame", progressTrack, {Name = "fill", Size = UDim2.fromScale(0, 1),
    BackgroundColor3 = accent, BorderSizePixel = 0})
local segmentGaps, segmentCount = {}, 1
local function setSegments(count)
    count = math.clamp(count, 1, Config.MaxParts)
    if count == segmentCount then return end
    segmentCount = count
    for _, gap in ipairs(segmentGaps) do gap:Destroy() end
    table.clear(segmentGaps)
    for i = 1, count - 1 do
        segmentGaps[i] = make("Frame", progressTrack, {Name = "gap", AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.fromScale(i / count, 0), Size = UDim2.new(0, 3, 1, 0),
            BackgroundColor3 = Color3.fromRGB(19, 12, 17), BorderSizePixel = 0, ZIndex = 3})
    end
end
local lastProgress, lastPartsRevision, lastProgressMode = -1, -1, nil

local function tileFrame(name, column, row)
    local frame = card(name, 80 + (row - 1) * 58, 52, tabPages[1])
    frame.Position = UDim2.new((column - 1) * 0.5, (column - 1) * 3, 0, 80 + (row - 1) * 58)
    frame.Size = UDim2.new(0.5, -3, 0, 52)
    return frame
end
local function toggleTile(name, label, column, row, getter, setter)
    local frame = tileFrame(name, column, row)
    local bar = make("Frame", frame, {Name = "bar", AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(3, 10), BackgroundColor3 = muted, BorderSizePixel = 0})
    round(bar, 2)
    local caption = text(frame, "label", label, UDim2.fromOffset(17, 10), UDim2.new(1, -23, 0, 15), 11, white, true)
    local value = text(frame, "value", "OFF", UDim2.fromOffset(17, 28), UDim2.new(1, -23, 0, 13), 10, muted, true)
    local hit = make("TextButton", frame, {Name = "hit", Text = "", BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1), ZIndex = 5})
    pressable(hit)
    local last
    local function update()
        local on = getter() == true
        if on == last then return end
        value.Text = on and "ON" or "OFF"
        value.TextColor3 = on and accent or muted
        ease(bar, {Size = UDim2.fromOffset(3, on and 36 or 10), BackgroundColor3 = on and accent or muted}, 0.3, Enum.EasingStyle.Back)
        ease(frame, {BackgroundColor3 = on and Color3.fromRGB(48, 17, 34) or Color3.fromRGB(19, 12, 17)}, 0.25)
        last = on
    end
    connect(hit.Activated, function()
        setter(not getter())
        update()
        if state.persistSettings then state.persistSettings() end
    end)
    update()
    table.insert(toggles, update)
end
toggleTile("auto_redeem", "AUTO REDEEM", 1, 1,
    function() return engine and engine.enabled or false end,
    function(v) engine:setEnabled(v) if v then ensureSetup() end end)
toggleTile("auto_part_guesser", "GUESSER", 2, 1,
    function() return engine and engine.guess or false end, function(v) engine:setGuess(v) end)
toggleTile("parts_mode", "PARTS MODE", 1, 2,
    function() return engine and engine.partsMode or false end, function(v) engine:setPartsMode(v) end)
local partsCard = tileFrame("parts", 2, 2)
local countHint = text(partsCard, "parts_label", "Parts", UDim2.fromOffset(8, 5), UDim2.new(1, -16, 0, 13), 10, muted, true)
countHint.TextXAlignment = Enum.TextXAlignment.Center
local minus = button(partsCard, "minus", "−", UDim2.fromOffset(8, 22), UDim2.fromOffset(28, 24))
local amount = text(partsCard, "amount", "3", UDim2.new(0, 40, 0, 22), UDim2.new(1, -80, 0, 24), 15, accent, true)
amount.TextXAlignment = Enum.TextXAlignment.Center
local plus = button(partsCard, "plus", "+", UDim2.new(1, -36, 0, 22), UDim2.fromOffset(28, 24))
connect(minus.Activated, function() engine:setAmount(engine.amount - 1) end)
connect(plus.Activated, function() engine:setAmount(engine.amount + 1) end)

local function action(name, label, index, primary)
    return button(tabPages[1], name, label, UDim2.new((index - 1) / 4, (index - 1) * 2, 0, 198),
        UDim2.new(1 / 4, -5, 0, 28), primary)
end
local clear = action("clear", "CLEAR", 1)
local adminButton = action("admin_abuse_helper", "HELPER", 2)
local optimizeButton = action("xv_optimizer", "BOOST", 3)
local senderButton = action("sender", "SEND", 4, true)
optimizeButton.TextScaled = true
make("UITextSizeConstraint", optimizeButton, {MinTextSize = 7, MaxTextSize = 11})
connect(clear.Activated, function()
    state.submissionLedger = {}
    engine:clear(true)
end)

-- ── REDEEMS tab: everything redeemed, plus anything the redeem spawned ────────
do
    local page = tabPages[2]
    local RED = Color3.fromRGB(255, 96, 96)
    local counter = text(page, "redeems_count", "REDEEMED · 0", UDim2.fromOffset(2, 0), UDim2.new(1, -4, 0, 22), 11, accent, true)
    local empty = text(page, "redeems_empty", "Nothing redeemed yet", UDim2.fromOffset(0, 40), UDim2.new(1, 0, 0, 20), 12, muted)
    empty.TextXAlignment = Enum.TextXAlignment.Center
    local list = make("ScrollingFrame", page, {Name = "redeems_list", Position = UDim2.fromOffset(0, 26),
        Size = UDim2.new(1, 0, 1, -26), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = accent, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y})
    make("UIListLayout", list, {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder})
    make("UIPadding", list, {PaddingRight = UDim.new(0, 5)})

    local entries, total, okCount = {}, 0, 0
    local function clean(value)
        value = tostring(value or ""):gsub("<[^>]*>", ""):gsub("%s+", " "):match("^%s*(.-)%s*$")
        return value
    end
    -- pull a spawned / received thing out of the game's response text
    local function parseReward(message)
        local msg = clean(message)
        if msg == "" then return nil end
        local reward = msg:match("[Bb]rainrot%s*[:%-]%s*(.+)")
            or msg:match("[Ss]pawned%s*[:%-]?%s*(.+)")
            or msg:match("[Rr]edeemed%s+[Bb]rainrot%s*[:%-]?%s*(.+)")
        local kind = "Spawned"
        if not reward then
            reward = msg:match("[Yy]ou%s+[Rr]eceived%s+(.+)") or msg:match("[Yy]ou%s+[Gg]ot%s+(.+)")
                or msg:match("[Cc]laimed%s+(.+)") or msg:match("[Rr]eward%s*[:%-]%s*(.+)")
            kind = "Got"
        end
        if not reward then return nil end
        reward = reward:match("^([^!;]+)") or reward
        reward = reward:gsub("%s+has%s+been%s+spawned.*$", ""):gsub("[%.%s]+$", "")
        if reward == "" then return nil end
        if #reward > 38 then reward = reward:sub(1, 36) .. "…" end
        return kind .. ": " .. reward
    end

    local function setReward(entry, value, nearby)
        if not entry.frame.Parent or entry.reward.Text ~= "" then return end
        entry.reward.Text = (nearby and "Spawned nearby: " or "") .. value
        entry.reward.Visible = true
        entry.badge.Visible = true
    end

    -- if the game's text names nothing, look for a model that appeared near the player right after a success
    local function watchSpawn(entry, onDetected)
        local found = {}
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root then return end
        local origin = root.Position
        local connection
        connection = workspace.DescendantAdded:Connect(function(object)
            if not object:IsA("Model") or #found >= 2 then return end
            if Players:GetPlayerFromCharacter(object) or object:FindFirstChildOfClass("Humanoid") then return end
            local ok, pivot = pcall(object.GetPivot, object)
            if not ok or (pivot.Position - origin).Magnitude > 120 then return end
            local name = clean(object.Name)
            if name == "" or name:lower():find("effect") or name:lower():find("particle") then return end
            for _, n in ipairs(found) do if n == name then return end end
            found[#found + 1] = name
        end)
        task.delay(3, function()
            if connection then connection:Disconnect() end
            if #found > 0 then
                local detected = table.concat(found, ", ")
                setReward(entry, detected, true)
                if type(onDetected) == "function" then pcall(onDetected, detected) end
            end
        end)
    end

    function state.logRedeem(code, success, message, onRewardDetected)
        total += 1
        if success then okCount += 1 end
        empty.Visible = false
        local frame = make("Frame", list, {Name = "entry", Size = UDim2.new(1, 0, 0, 56), LayoutOrder = -total,
            BackgroundColor3 = Color3.fromRGB(12, 8, 10), BackgroundTransparency = 0.22, BorderSizePixel = 0})
        round(frame, 9)
        stroke(frame, success and accent or RED, success and 0.5 or 0.62)
        local codeLabel = text(frame, "code", tostring(code):upper(), UDim2.fromOffset(10, 5), UDim2.new(1, -86, 0, 18), 12, success and white or RED, true)
        codeLabel.TextTruncate = Enum.TextTruncate.AtEnd
        local when = text(frame, "time", os.date("%H:%M:%S"), UDim2.new(1, -76, 0, 5), UDim2.fromOffset(66, 18), 10, muted)
        when.TextXAlignment = Enum.TextXAlignment.Right
        local note = text(frame, "result", clean(message) ~= "" and clean(message) or (success and "Redeemed" or "Failed"),
            UDim2.fromOffset(10, 23), UDim2.new(1, -20, 0, 14), 11, success and Color3.fromRGB(200, 200, 210) or Color3.fromRGB(190, 130, 130))
        note.TextTruncate = Enum.TextTruncate.AtEnd
        local badge = make("Frame", frame, {Name = "badge", Position = UDim2.fromOffset(10, 39), Size = UDim2.fromOffset(6, 6),
            BackgroundColor3 = accent, BorderSizePixel = 0, Visible = false})
        round(badge, 3)
        local reward = text(frame, "reward", "", UDim2.fromOffset(22, 35), UDim2.new(1, -32, 0, 14), 11, highlight, true)
        reward.TextTruncate = Enum.TextTruncate.AtEnd
        reward.Visible = false
        local entry = {frame = frame, reward = reward, badge = badge}
        entries[#entries + 1] = entry
        if #entries > 60 then table.remove(entries, 1).frame:Destroy() end
        counter.Text = "REDEEMED · " .. okCount .. (total > okCount and ("  ·  FAILED " .. (total - okCount)) or "")
        if success then
            local value = parseReward(message)
            if value then setReward(entry, value) end
            local webhookReward = value and value:match("^Spawned:%s*(.+)$") or nil
            if webhookReward then
                return webhookReward
            else
                -- Reuse the same nearby-model fallback as the REDEEMS tab, and
                -- pass its result back to the webhook after the short scan window.
                watchSpawn(entry, onRewardDetected)
            end
        end
    end
end

-- Local announcement testing.
local SD = {w = 190, h = 152, head = 40} -- sender size: 50% of the old 370x300 window
local senderShadow = make("Frame", root, {Name = "sender_shadow", Visible = false,
    BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.65,
    BorderSizePixel = 0, ZIndex = 99})
round(senderShadow, 14)
local senderShadowScale = make("UIScale", senderShadow, {Scale = 1})
local senderWindow = make("CanvasGroup", root, {Name = "announcement_sender", Visible = false,
    Size = UDim2.fromOffset(SD.w, SD.h), BackgroundColor3 = Halloween.background,
    BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 100})
round(senderWindow, 14)
stroke(senderWindow, accent, 0.3).Thickness = 1.5
local senderSurface = make("Frame", senderWindow, {Name = "surface", Size = UDim2.fromScale(1, 1), ZIndex = 0,
    BackgroundColor3 = Halloween.background, BackgroundTransparency = 0, BorderSizePixel = 0})
round(senderSurface, 14)
senderWindow:SetAttribute("theme", "XV")
local senderScale = make("UIScale", senderWindow, {Scale = 1})
local senderHeader = make("Frame", senderWindow, {Name = "header", Size = UDim2.new(1, -54, 0, SD.head),
    BackgroundTransparency = 1, Active = true})
state.makeBadge(senderWindow, "badge", 8, 8, 24)
text(senderHeader, "title", "SENDER", UDim2.fromOffset(38, 10), UDim2.new(1, -42, 0, 20), 11, white, true)
state.headerRule(senderWindow, SD.head - 1, 10)
local senderExpand = button(senderWindow, "expand", "−", UDim2.new(1, -48, 0, 10), UDim2.fromOffset(20, 20))
senderExpand.TextSize = 14
local senderClose = button(senderWindow, "close", "×", UDim2.new(1, -24, 0, 10), UDim2.fromOffset(20, 20))
senderClose.TextSize = 14
local senderBody = make("CanvasGroup", senderWindow, {Name = "body", Position = UDim2.fromOffset(0, SD.head),
    Size = UDim2.new(1, 0, 1, -SD.head), BackgroundTransparency = 1})
local announcementBox = make("TextBox", senderBody, {Name = "message", Position = UDim2.fromOffset(10, 4),
    Size = UDim2.new(1, -20, 0, 60), BackgroundColor3 = Color3.fromRGB(12, 8, 10),
    BackgroundTransparency = 0.22, Text = "", PlaceholderText = "Type An Announcement...",
    PlaceholderColor3 = muted, TextColor3 = white, TextSize = 11, Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, MultiLine = true, ClearTextOnFocus = false, BorderSizePixel = 0})
round(announcementBox, 8)
do
    local outline = stroke(announcementBox, accent, 0.5)
    connect(announcementBox.Focused, function() animate(outline, {Color = accent, Transparency = 0.18}) end)
    connect(announcementBox.FocusLost, function() animate(outline, {Color = accent, Transparency = 0.5}) end)
end
make("UIPadding", announcementBox, {PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6),
    PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)})
local senderStatus = text(senderBody, "status", "Shown Only On Your Screen", UDim2.fromOffset(11, 68),
    UDim2.new(1, -22, 0, 14), 10, muted)
local send = button(senderBody, "send", "SEND", UDim2.new(1, -80, 1, -30), UDim2.fromOffset(70, 22), true)
send.TextSize = 11
for _, item in ipairs({senderWindow, senderShadow, senderBody}) do item:SetAttribute("xv_window_animation", true) end
local senderPosition = saved.senderPosition
local senderPointer, senderClosing = nil, false
local senderCollapsed, senderEpoch = saved.senderCollapsed == true, 0
local function fitSender(smooth, duration)
    if state.closing or senderClosing then return end
    local usable = root.AbsoluteSize
    if usable.X < 10 or usable.Y < 10 then return end
    local height = senderCollapsed and SD.head or SD.h
    local factor = fitScale(SD.w, height, usable)
    senderScale.Scale, senderShadowScale.Scale = factor, factor
    if not senderPosition then
        local proposedX = (state.x or 12) + state.width * scale.Scale + 18
        local x = proposedX + SD.w * factor + 12 <= usable.X and proposedX or (usable.X - SD.w * factor) / 2
        senderPosition = Vector2.new(x, state.y or (usable.Y - SD.h * factor) / 2)
    end
    senderPosition = Vector2.new(
        math.clamp(senderPosition.X, -(SD.w * factor - 40), usable.X - 40),
        math.clamp(senderPosition.Y, -(height * factor - 40), usable.Y - 40))
    local position = UDim2.fromOffset(senderPosition.X, senderPosition.Y)
    local size = UDim2.fromOffset(SD.w, height)
    if smooth then animate(senderWindow, {Position = position, Size = size}, duration or 0.12)
    else senderWindow.Position, senderWindow.Size = position, size end
    senderShadow.Visible = senderWindow.Visible
    local shadowPosition = position + UDim2.fromOffset(0, 5)
    if smooth then animate(senderShadow, {Position = shadowPosition, Size = size}, duration or 0.12)
    else senderShadow.Position, senderShadow.Size = shadowPosition, size end
    senderExpand.Text = senderCollapsed and "+" or "−"
    senderWindow:SetAttribute("collapsed", senderCollapsed)
end
connect(senderButton.Activated, function()
    if state.closing then return end
    ensureSetup()
    senderEpoch += 1
    senderClosing = false
    senderWindow.Visible = true
    senderWindow.GroupTransparency = 1
    senderShadow.BackgroundTransparency = 1
    senderBody.Visible, senderBody.GroupTransparency = not senderCollapsed, 0
    fitSender(false)
    animate(senderWindow, {GroupTransparency = 0}, 0.22)
    animate(senderShadow, {BackgroundTransparency = 0.65}, 0.22)
end)
connect(senderClose.Activated, function()
    if senderClosing or state.closing then return end
    senderEpoch += 1
    local version = senderEpoch
    senderClosing = true
    announcementBox:ReleaseFocus()
    senderPointer = nil
    animate(senderWindow, {GroupTransparency = 1, Size = senderWindow.Size - UDim2.fromOffset(12, 12),
        Position = senderWindow.Position + UDim2.fromOffset(6 * senderScale.Scale, 6 * senderScale.Scale)}, 0.22)
    animate(senderShadow, {BackgroundTransparency = 1, Size = senderWindow.Size - UDim2.fromOffset(12, 12),
        Position = senderWindow.Position + UDim2.fromOffset(6 * senderScale.Scale, 6 * senderScale.Scale + 5)}, 0.22)
    after(0.24, function()
        if senderEpoch ~= version then return end
        senderWindow.Visible = false
        senderShadow.Visible = false
        senderClosing = false
        fitSender(false)
    end)
end)
connect(senderExpand.Activated, function()
    if senderClosing or state.closing then return end
    senderEpoch += 1
    local version = senderEpoch
    senderCollapsed = not senderCollapsed
    announcementBox:ReleaseFocus()
    if senderCollapsed then
        animate(senderBody, {GroupTransparency = 1}, 0.12)
        after(0.13, function() if senderEpoch == version then senderBody.Visible = false end end)
    else
        senderBody.Visible, senderBody.GroupTransparency = true, 1
        after(0.12, function()
            if senderEpoch == version then animate(senderBody, {GroupTransparency = 0}, 0.24) end
        end)
    end
    fitSender(true, 0.36)
end)
connect(senderHeader.InputBegan, function(input)
    if senderClosing or state.closing then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        senderPointer = {input = input, start = input.Position, position = senderPosition}
    end
end)
connect(Input.InputChanged, function(input)
    if not senderPointer then return end
    local mouse = senderPointer.input.UserInputType == Enum.UserInputType.MouseButton1
    if (mouse and input.UserInputType ~= Enum.UserInputType.MouseMovement) or (not mouse and input ~= senderPointer.input) then return end
    local delta = input.Position - senderPointer.start
    senderPosition = senderPointer.position + Vector2.new(delta.X, delta.Y)
    fitSender(false)
end)
connect(Input.InputEnded, function(input) if senderPointer and senderPointer.input == input then senderPointer = nil end end)
connect(Input.WindowFocusReleased, function() senderPointer = nil end)
connect(root:GetPropertyChangedSignal("AbsoluteSize"), function() if senderWindow.Visible then fitSender(false) end end)
local sendNumber = 0
connect(send.Activated, function()
    if senderClosing or state.closing then return end
    local message = announcementBox.Text:match("^%s*(.-)%s*$")
    if message == "" then senderStatus.Text = "Type A Message First" return end
    if not notificationRemote or not notificationRemote:IsDescendantOf(ReplicatedStorage) then
        senderStatus.Text = "Announcement Event Unavailable" return
    end
    if type(firesignal) ~= "function" then senderStatus.Text = "Firesignal Is Required" return end
    sendNumber += 1
    local id = "xv-local-test:" .. tostring(os.clock()) .. ":" .. sendNumber
    local ok = pcall(firesignal, notificationRemote.OnClientEvent, message, 4, nil, "Top", Config.SammyUserId, id, false)
    senderStatus.Text = ok and "Sent Locally" or "Could Not Send The Local Test"
    if ok then announcementBox.Text = "" end
end)

local toolRows = {}
local updateToolRows
local toolWindows = {}
local function makeToolWindow(name, title, size)
    local windowShadow = make("Frame", root, {Name = name .. "_shadow", Visible = false,
        BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.65,
        BorderSizePixel = 0, ZIndex = 119})
    round(windowShadow, 14)
    local shadowScale = make("UIScale", windowShadow, {Scale = 1})
    local window = make("CanvasGroup", root, {Name = name, Visible = false,
        Size = UDim2.fromOffset(size.X, size.Y), BackgroundColor3 = Halloween.background,
        BackgroundTransparency = 1, GroupTransparency = 1, BorderSizePixel = 0, ZIndex = 120})
    round(window, 14) stroke(window, accent, 0.3).Thickness = 1.5
    local surface = make("Frame", window, {Name = "surface", Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Halloween.background, BackgroundTransparency = 0,
        BorderSizePixel = 0, ZIndex = 0})
    round(surface, 14)
    window:SetAttribute("theme", "XV")
    local header = make("Frame", window, {Name = "header", Size = UDim2.new(1, -66, 0, 52),
        BackgroundTransparency = 1, Active = true, ZIndex = 121})
    local windowBadge = state.makeBadge(window, "badge", 10, 11, 30)
    windowBadge.ZIndex = 122
    text(header, "title", title:upper(), UDim2.fromOffset(48, 16), UDim2.new(1, -52, 0, 20), 12, white, true)
    state.headerRule(window, 51).ZIndex = 122
    local collapseButton = button(window, "expand", "−", UDim2.new(1, -58, 0, 14), UDim2.fromOffset(22, 22))
    collapseButton.ZIndex = 122 collapseButton.TextSize = 16
    local closeButton = button(window, "close", "×", UDim2.new(1, -32, 0, 14), UDim2.fromOffset(22, 22))
    closeButton.ZIndex = 122 closeButton.TextSize = 16
    local body = make("CanvasGroup", window, {Name = "body", Position = UDim2.fromOffset(14, 52),
        Size = UDim2.new(1, -28, 1, -62), BackgroundTransparency = 1, ZIndex = 121})
    for _, item in ipairs({window, windowShadow, body}) do item:SetAttribute("xv_window_animation", true) end
    local windowScale = make("UIScale", window, {Scale = 1})
    local position, pointer, closing, collapsed, epoch = nil, nil, false, false, 0
    local function hide()
        epoch += 1
        closing, pointer = false, nil
        window.Visible, windowShadow.Visible = false, false
    end
    toolWindows[#toolWindows + 1] = {window = window, shadow = windowShadow, hide = hide}
    local function place(smooth, duration)
        local area = root.AbsoluteSize
        if area.X < 10 or area.Y < 10 then return end
        local height = collapsed and 52 or size.Y
        local factor = fitScale(size.X, height, area)
        windowScale.Scale, shadowScale.Scale = factor, factor
        position = position or Vector2.new((area.X - size.X * factor) / 2, (area.Y - size.Y * factor) / 2)
        position = Vector2.new(math.clamp(position.X, 12, math.max(12, area.X - size.X * factor - 12)),
            math.clamp(position.Y, 12, math.max(12, area.Y - height * factor - 12)))
        local at, dimensions = UDim2.fromOffset(position.X, position.Y), UDim2.fromOffset(size.X, height)
        if smooth then
            animate(window, {Position = at, Size = dimensions}, duration or 0.12)
            animate(windowShadow, {Position = at + UDim2.fromOffset(0, 5), Size = dimensions}, duration or 0.12)
        else
            window.Position, window.Size = at, dimensions
            windowShadow.Position, windowShadow.Size = at + UDim2.fromOffset(0, 5), dimensions
        end
        collapseButton.Text = collapsed and "+" or "−"
        window:SetAttribute("collapsed", collapsed)
    end
    local function open()
        if state.closing then return end
        for _, other in ipairs(toolWindows) do
            if other.window ~= window then other.hide() end
        end
        epoch += 1 closing, pointer = false, nil
        local bodyTween = state.tweens[body]
        if bodyTween then bodyTween:Cancel() state.tweens[body] = nil end
        window.Visible, windowShadow.Visible = true, true
        body.Visible, body.GroupTransparency = not collapsed, 0
        place(false)
        local dimensions, at = window.Size, window.Position
        window.Size, window.Position = dimensions - UDim2.fromOffset(12, 12), at + UDim2.fromOffset(6 * windowScale.Scale, 6 * windowScale.Scale)
        window.GroupTransparency, windowShadow.BackgroundTransparency = 1, 1
        animate(window, {GroupTransparency = 0, Position = at, Size = dimensions}, 0.24)
        animate(windowShadow, {BackgroundTransparency = 0.65}, 0.24)
        updateToolRows()
    end
    local function close()
        if closing or not window.Visible then return end
        epoch += 1 local version = epoch closing, pointer = true, nil
        for _, box in ipairs(body:QueryDescendants("TextBox")) do box:ReleaseFocus() end
        animate(window, {GroupTransparency = 1, Size = window.Size - UDim2.fromOffset(12, 12),
            Position = window.Position + UDim2.fromOffset(6 * windowScale.Scale, 6 * windowScale.Scale)}, 0.22)
        animate(windowShadow, {BackgroundTransparency = 1}, 0.22)
        after(0.24, function()
            if version ~= epoch then return end
            window.Visible, windowShadow.Visible, closing = false, false, false
            place(false)
        end)
    end
    connect(closeButton.Activated, close)
    connect(collapseButton.Activated, function()
        if closing or state.closing then return end
        window.GroupTransparency, windowShadow.BackgroundTransparency = 0, 0.65
        epoch += 1 local version = epoch collapsed = not collapsed
        if collapsed then
            animate(body, {GroupTransparency = 1}, 0.12)
            after(0.13, function() if version == epoch then body.Visible = false end end)
        else
            body.Visible, body.GroupTransparency = true, 1
            after(0.12, function() if version == epoch then animate(body, {GroupTransparency = 0}, 0.24) end end)
        end
        place(true, 0.36)
    end)
    connect(header.InputBegan, function(input)
        if closing or state.closing then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            window.GroupTransparency, windowShadow.BackgroundTransparency = 0, 0.65
            pointer = {input = input, start = input.Position, position = position or Vector2.zero}
        end
    end)
    connect(Input.InputChanged, function(input)
        if not pointer then return end
        local mouse = pointer.input.UserInputType == Enum.UserInputType.MouseButton1
        if (mouse and input.UserInputType ~= Enum.UserInputType.MouseMovement) or (not mouse and input ~= pointer.input) then return end
        local delta = input.Position - pointer.start
        position = pointer.position + Vector2.new(delta.X, delta.Y) place(false)
    end)
    connect(Input.InputEnded, function(input) if pointer and pointer.input == input then pointer = nil end end)
    connect(Input.WindowFocusReleased, function() pointer = nil end)
    connect(root:GetPropertyChangedSignal("AbsoluteSize"), function() if window.Visible and not closing then place(false) end end)
    return window, body, open
end
local function toolToggle(parent, name, label, y, getter, setter)
    local row = make("Frame", parent, {Name = name, Position = UDim2.fromOffset(0, y),
        Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1, ZIndex = 122})
    text(row, "label", label, UDim2.fromOffset(24, 9), UDim2.new(1, -108, 0, 24), 13, white, true)
    local switch = make("TextButton", row, {Name = "switch", Text = "", Position = UDim2.new(1, -62, 0, 11),
        Size = UDim2.fromOffset(38, 20), BackgroundTransparency = 1, AutoButtonColor = false, ZIndex = 123})
    local render = makeSwitch(switch, UDim2.fromOffset(0, 0), 123)
    local function update() render(getter() == true) end
    update()
    connect(switch.Activated, function()
        setter(not (getter() == true)) update()
        if state.persistSettings then state.persistSettings() end
    end)
    toolRows[#toolRows + 1] = update
    return row
end
local function toolSection(parent, name, y, height)
    local section = make("Frame", parent, {Name = name, Position = UDim2.fromOffset(12, y),
        Size = UDim2.new(1, -24, 0, height), BackgroundColor3 = cardColor,
        BackgroundTransparency = 0.12, BorderSizePixel = 0, ZIndex = 0})
    round(section, 16) stroke(section, accent, 0.6)
    return section
end
local function toolDivider(parent, name, y, inset)
    inset = inset or 24
    return make("Frame", parent, {Name = name, Position = UDim2.fromOffset(inset, y),
        Size = UDim2.new(1, -inset * 2, 0, 1), BackgroundColor3 = accent,
        BackgroundTransparency = 0.78, BorderSizePixel = 0, ZIndex = 1})
end
updateToolRows = function()
    for _, update in ipairs(toolRows) do pcall(update) end
end
-- ── XV Helper: Auto Buy (proximity prompts) + Standstill (anchors your character) ──
local adminWindow, adminBody, openAdminWindow = makeToolWindow("xv_helper_window", "XV Helper", Vector2.new(210, 214))
local adminStatus = text(adminBody, "status", "Helper Idle", UDim2.fromOffset(2, 0), UDim2.new(1, -4, 0, 22), 11, highlight, true)
toolSection(adminBody, "helper_options_panel", 26, 88)
toolDivider(adminBody, "helper_divider", 70)
adminHelper = (function()
    local ProximityPromptService = game:GetService("ProximityPromptService")
    local h = {alive = true, autoBuy = type(saved.adminAbuse) == "table" and saved.adminAbuse.autoBuy == true,
        standstill = false, status = "Helper Idle"}
    local connections = {}
    local function anchor(on)
        local character = player.Character
        local rootPart = character and character:FindFirstChild("HumanoidRootPart")
        if rootPart then rootPart.Anchored = on == true end
    end
    local function refreshStatus()
        local parts = {}
        if h.autoBuy then parts[#parts + 1] = "Auto Buy" end
        if h.standstill then parts[#parts + 1] = "Standstill" end
        h.status = #parts > 0 and (table.concat(parts, " · ") .. " On") or "Helper Idle"
        if adminStatus then adminStatus.Text = h.status end
    end
    connections[#connections + 1] = ProximityPromptService.PromptShown:Connect(function(prompt)
        if not h.alive or not h.autoBuy or not prompt or not prompt.Parent then return end
        if type(fireproximityprompt) == "function" then
            pcall(fireproximityprompt, prompt)
        else
            task.spawn(function()
                pcall(function()
                    prompt:InputHoldBegin()
                    task.wait(prompt.HoldDuration or 0)
                    prompt:InputHoldEnd()
                end)
            end)
        end
    end)
    -- standstill resets on respawn
    connections[#connections + 1] = player.CharacterAdded:Connect(function()
        h.standstill = false
        refreshStatus()
        if updateToolRows then updateToolRows() end
    end)
    task.spawn(function()
        while h.alive do
            if h.standstill then anchor(true) end
            task.wait(0.35)
        end
    end)
    function h:setAutoBuy(value) self.autoBuy = value == true refreshStatus() end
    function h:setStandstill(value) self.standstill = value == true anchor(self.standstill) refreshStatus() end
    function h:snapshot() return {autoBuy = self.autoBuy} end
    function h:stop()
        self.alive = false
        for _, connection in ipairs(connections) do pcall(connection.Disconnect, connection) end
        if self.standstill then anchor(false) end
        self.standstill = false
    end
    refreshStatus()
    return h
end)()
toolToggle(adminBody, "auto_buy", "Auto Buy", 30,
    function() return adminHelper and adminHelper.autoBuy end,
    function(v) if adminHelper then adminHelper:setAutoBuy(v) end end)
toolToggle(adminBody, "standstill", "Standstill", 72,
    function() return adminHelper and adminHelper.standstill end,
    function(v) if adminHelper then adminHelper:setStandstill(v) end end)
local adminInfo = text(adminBody, "info", "Auto Buy fires nearby buy prompts. Standstill anchors you in place until you respawn.",
    UDim2.fromOffset(2, 124), UDim2.new(1, -4, 0, 44), 10, muted)
adminInfo.TextWrapped = true
adminInfo.TextYAlignment = Enum.TextYAlignment.Top
connect(adminButton.Activated, openAdminWindow)

-- Safe, client-side graphics optimization. It deliberately avoids deleting
-- map objects, player avatars/clothing, or changing networking/gameplay flags.
local xvOptimizerLoaded = false
local function loadXVOptimizer()
    if xvOptimizerLoaded then
        optimizeButton.Text = "Optimized"
        return true
    end
    optimizeButton.Text = "Loading"
    local ok, err = pcall(function()
        local Lighting = game:GetService("Lighting")
        local Workspace = game:GetService("Workspace")
        local RenderSettings = settings().Rendering

        RenderSettings.QualityLevel = Enum.QualityLevel.Level01
        pcall(function()
            RenderSettings.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
        end)

        Lighting.GlobalShadows = false
        Lighting.FogEnd = 1000000
        Lighting.EnvironmentDiffuseScale = 0
        Lighting.EnvironmentSpecularScale = 0
        for _, effect in ipairs(Lighting:GetChildren()) do
            if effect:IsA("PostEffect") then
                pcall(function() effect.Enabled = false end)
            elseif effect:IsA("Atmosphere") or effect:IsA("Clouds") then
                pcall(function() effect.Enabled = false end)
            end
        end

        local terrain = Workspace:FindFirstChildOfClass("Terrain")
        if terrain then
            pcall(function()
                terrain.Decoration = false
                terrain.WaterWaveSize = 0
                terrain.WaterWaveSpeed = 0
                terrain.WaterReflectance = 0
            end)
        end
    end)

    if ok then
        xvOptimizerLoaded = true
        optimizeButton.Text = "Optimized"
        optimizeButton.TextColor3 = highlight
        return true
    end

    optimizeButton.Text = "BOOST"
    warn("XV Optimizer: " .. tostring(err))
    return false
end
connect(optimizeButton.Activated, function()
    if state.closing then return end
    loadXVOptimizer()
end)
-- Drag, resize and collapse.
local handles = {}
for _, corner in ipairs({"bottom_right"}) do
    local h = make("TextButton", panel, {Name = "resize_" .. corner, Text = corner == "bottom_right" and "◢" or "",
        Position = corner == "top_right" and UDim2.new(1, -18, 0, 0) or UDim2.new(1, -18, 1, -18),
        Size = UDim2.fromOffset(18, 18), BackgroundTransparency = 1, TextColor3 = accent,
        TextTransparency = 0.3, TextSize = 12, AutoButtonColor = false, ZIndex = 20})
    handles[corner] = h
end
fit = function(smooth, duration)
    if not state.alive or state.closing then return end
    local usable = root.AbsoluteSize
    if usable.X < 10 or usable.Y < 10 then return end
    local mobile = mobileLayout()
    if not mobile then
        state.width = math.clamp(state.width, 300, math.max(300, math.min(600, usable.X - 24)))
        state.height = 316
    end
    local w = state.collapsed and 300 or (mobile and math.min(state.width, 300) or state.width)
    local h = state.collapsed and 46 or (mobile and math.min(state.height, 704) or state.height)
    local factor = fitScale(w, h, usable)
    scale.Scale, shadowScale.Scale = factor, factor
    state.x = math.clamp(state.x or (usable.X - w * factor) / 2, -(w * factor - 40), usable.X - 40)
    state.y = math.clamp(state.y or (usable.Y - h * factor) / 2, -(h * factor - 40), usable.Y - 40)
    local props = {Position = UDim2.fromOffset(state.x, state.y), Size = UDim2.fromOffset(w, h)}
    if smooth then animate(panel, props, duration or 0.12)
    else
        if state.tweens[panel] then state.tweens[panel]:Cancel() state.tweens[panel] = nil end
        for key, value in pairs(props) do panel[key] = value end
    end
    local shadowProps = {Position = props.Position + UDim2.fromOffset(0, 5), Size = props.Size}
    if smooth then animate(shadow, shadowProps, duration or 0.12)
    else
        if state.tweens[shadow] then state.tweens[shadow]:Cancel() state.tweens[shadow] = nil end
        for key, value in pairs(shadowProps) do shadow[key] = value end
    end
    for _, handle in pairs(handles) do handle.Visible = not state.collapsed and not mobile end
    expand.Text = state.collapsed and "+" or "−"
    gui:SetAttribute("collapsed", state.collapsed)
    gui:SetAttribute("mobile_layout", mobile)
end
local pointer
local function beginPointer(input, mode)
    if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
    pointer = {input = input, mode = mode, start = input.Position, x = state.x, y = state.y,
        width = state.width, height = state.height, factor = scale.Scale}
    animate(panelStroke, {Transparency = 0.14})
end
connect(header.InputBegan, function(input) beginPointer(input, "move") end)
for mode, handle in pairs(handles) do connect(handle.InputBegan, function(input) beginPointer(input, mode) end) end
connect(Input.InputChanged, function(input)
    if not pointer then return end
    local mouse = pointer.input.UserInputType == Enum.UserInputType.MouseButton1
    if (mouse and input.UserInputType ~= Enum.UserInputType.MouseMovement) or (not mouse and input ~= pointer.input) then return end
    local delta = input.Position - pointer.start
    if pointer.mode == "move" then state.x, state.y = pointer.x + delta.X, pointer.y + delta.Y
    else
        state.width = pointer.width + delta.X / pointer.factor
        state.height = 316
    end
    fit(false)
end)
local function endPointer() pointer = nil animate(panelStroke, {Transparency = 0.38}) end
connect(Input.InputEnded, function(input) if pointer and pointer.input == input then endPointer() end end)
connect(Input.WindowFocusReleased, endPointer)
connect(root:GetPropertyChangedSignal("AbsoluteSize"), function() fit(false) end)
local windowEpoch = 0
local function setCollapsed(value)
    windowEpoch += 1
    local version = windowEpoch
    state.collapsed = value
    if value then
        animate(content, {GroupTransparency = 1}, 0.12)
        animate(dock, {GroupTransparency = 1}, 0.12)
        after(0.13, function()
            if windowEpoch == version then content.Visible = false dock.Visible = false end
        end)
    else
        content.Visible, dock.Visible = true, true
        content.GroupTransparency, dock.GroupTransparency = 1, 1
        after(0.12, function()
            if windowEpoch == version then
                animate(content, {GroupTransparency = 0}, 0.24)
                animate(dock, {GroupTransparency = 0}, 0.24)
            end
        end)
    end
    fit(true, 0.36)
end
connect(expand.Activated, function() setCollapsed(not state.collapsed) end)
connect(player:GetPropertyChangedSignal("DisplayName"), function() display.Text = player.DisplayName end)
after(0, function()
    local ok, url = pcall(Players.GetUserThumbnailAsync, Players, player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
    if state.alive and ok then avatar.Image = url end
end)

local function resolve(rootObject, names)
    local current = rootObject
    for _, name in ipairs(names) do
        current = current and current:FindFirstChild(name)
        if not current then return nil end
    end
    return current
end

local boxActiveConnection
local function refreshCodeObjects()
    local box = resolve(playerGui, {"Codes", "Codes", "CodeRedeem", "TextBox"})
    local confirm = resolve(playerGui, {"Codes", "Codes", "Confirm"})
    if not box or not box:IsA("TextBox") or not confirm or not confirm:IsA("GuiButton") then
        if boxActiveConnection then boxActiveConnection:Disconnect() boxActiveConnection = nil end
        codeBox, codeButton, buttonConnected, codeBoxReady = nil, nil, false, false
        return
    end
    if confirm ~= codeButton then buttonConnected = false end
    if box ~= codeBox then
        if boxActiveConnection then boxActiveConnection:Disconnect() end
        codeBox = box
        codeBoxReady = box.Active
        boxActiveConnection = connect(box:GetPropertyChangedSignal("Active"), function()
            if box ~= codeBox then return end
            codeBoxReady = false
            if not box.Active then return end
            defer(function()
                if box ~= codeBox or not box.Active then return end
                codeBoxReady = true
                if flight and flight.box == box then
                    local missed = flight
                    flight = nil
                    local ok, err = pcall(missed.callback, false, "Game Reply Not Captured")
                    if not ok then warn("XV Redeemer: " .. tostring(err)) end
                end
                if engine then engine:wake() end
            end)
        end)
    end
    codeButton = confirm
end
local function adapterReady()
    if not notificationRemote or not notificationRemote:IsDescendantOf(ReplicatedStorage) then
        return false, readyReason or "Waiting For The Announcement Event"
    end
    if not notification or not state.responsesConnected then return false, "Response Listener Unavailable" end
    if type(firesignal) ~= "function" or type(getconnections) ~= "function" then return false, "Executor Needs Firesignal And Getconnections" end
    if not codesEnabled then return false, "Codes Are Disabled By The Game" end
    if flight or (engine and engine.pending) then return false, "Waiting For The Game To Finish" end
    if not codeBox or not codeBox.Parent or not codeButton or not codeButton.Parent then refreshCodeObjects() end
    if not codeBox or not codeButton then return false, "Waiting For The Game's Code Box" end
    if not codeBox.Active or not codeBoxReady then return false, "Waiting For The Game To Finish" end
    if not buttonConnected then
        buttonConnected = #getconnections(codeButton.Activated) > 0
        if not buttonConnected then return false, "Waiting For The Confirm Button" end
    end
    return true
end
refresh = function()
    if not engine or not state.alive then return end
    if updateToolRows then updateToolRows() end
    for _, update in ipairs(toggles) do update() end
    amount.Text = tostring(engine.amount)
    amount.TextTransparency = engine.partsMode and 0 or 0.55
    countHint.Text = engine.partsMode and "Parts Required"
        or (engine.guess and "Guess Each Part" or "Single Code")
    local collected    = #engine.parts
    local target       = engine.partsMode and engine.amount
                         or (engine.guess and math.max(collected, 1) or 1)
    local unknownTotal = engine.guess and not engine.partsMode
    local fraction     = (not unknownTotal and target > 0)
                         and math.min(collected / target, 1) or 0
    local mode
    if     engine.pending                    then mode = "Checking"
    elseif collected > 0                     then mode = "Parts"
    elseif engine.enabled then mode = "Waiting"
    else                                          mode = "Off"
    end
    statusLabel.Text = titleCase(engine.status or "")
    progressCount.Text = unknownTotal and (collected .. (collected == 1 and " Part" or " Parts"))
        or (collected .. " / " .. target .. " Parts")
    if collected > 0 then
        preview.Text = table.concat(engine.parts, "+")
    elseif engine.pending then
        preview.Text = engine.pending.shown
    elseif engine.lastSubmitted then
        preview.Text = "Last: " .. engine.lastShown
    elseif engine.enabled then
        preview.Text = "Waiting For Parts..."
    else
        preview.Text = "Auto Redeem Is Off"
    end
    if lastPartsRevision ~= engine.partsRevision then
        lastPartsRevision = engine.partsRevision
        if collected > 0 then
            fieldStroke.Color, fieldStroke.Transparency = highlight, 0
            ease(fieldStroke, {Color = accent, Transparency = 0.75}, 0.7)
        end
    end
    local modeKey = mode .. "Animated"
    if lastProgressMode ~= modeKey then
        lastProgressMode, lastProgress = modeKey, -1
        local old = state.tweens[progressFill]
        if old then old:Cancel() state.tweens[progressFill] = nil end
        progressFill.Position = UDim2.fromScale(0, 0)
        progressFill.Visible = mode ~= "Waiting"
        if mode == "Checking" then
            progressFill.Size = UDim2.fromScale(0.22, 1)
            local sweep = Tween:Create(progressFill, TweenInfo.new(0.65, Enum.EasingStyle.Sine,
                Enum.EasingDirection.InOut, -1, true), {Position = UDim2.fromScale(0.78, 0)})
            state.tweens[progressFill] = sweep
            sweep:Play()
        else progressFill.Size = UDim2.fromScale(0, 1) end
    end
    if mode == "Parts" and lastProgress ~= fraction then
        lastProgress = fraction
        if fraction == 0 then
            if state.tweens[progressFill] then state.tweens[progressFill]:Cancel() end
            progressFill.Size = UDim2.fromScale(0, 1)
        else animate(progressFill, {Size = UDim2.fromScale(fraction, 1)}, 0.14) end
    end
    setSegments(engine.partsMode and engine.amount or target)
    progressTrack:SetAttribute("collected", collected)
    progressTrack:SetAttribute("target", unknownTotal and -1 or target)
    progressTrack:SetAttribute("fraction", unknownTotal and -1 or fraction)
    progressTrack:SetAttribute("activity", mode)
    dot.BackgroundColor3 = (engine.enabled) and Halloween.green or muted
    if state.headerDot then state.headerDot.BackgroundColor3 = dot.BackgroundColor3 end
    gui:SetAttribute("enabled", engine.enabled)
    gui:SetAttribute("parts_collected", #engine.parts)
    gui:SetAttribute("status", engine.status)
    gui:SetAttribute("last_response", engine.lastResponse)
    gui:SetAttribute("last_submitted", engine.lastSubmitted)
    gui:SetAttribute("submissions", engine.submissions or 0)
    gui:SetAttribute("ready", notificationRemote ~= nil and state.responsesConnected == true)
    gui:SetAttribute("submission_method", "Button")
    gui:SetAttribute("collection_latency_ms", (engine.lastLatency or 0) * 1000)
end
local refreshQueued = false
local function requestRefresh()
    if state.persistSettings then state.persistSettings() end
    if refreshQueued or not state.alive then return end
    refreshQueued = true
    defer(function()
        refreshQueued = false
        if state.alive then refresh() end
    end)
end
local webhookHttp = game:GetService("HttpService")
local webhookRequest = type(request) == "function" and request
    or (type(http_request) == "function" and http_request)
    or (type(syn) == "table" and type(syn.request) == "function" and syn.request)
local webhookRecognizer
local function recognizeWebhookReward(message)
    if not webhookRecognizer then
        local animalsData
        pcall(function()
            local datas = ReplicatedStorage:FindFirstChild("Datas")
            local animals = datas and datas:FindFirstChild("Animals")
            if animals then animalsData = require(animals) end
        end)
        webhookRecognizer = createWebhookRewardRecognizer(animalsData)
    end
    return webhookRecognizer(message)
end
redemptionWebhook = createRedemptionWebhook(Config, {
    defer = defer, cancel = cancelJob, now = os.clock, request = webhookRequest,
    encode = function(payload) return webhookHttp:JSONEncode(payload) end,
    recognizeReward = recognizeWebhookReward,
    playerName = function() return player.DisplayName end,
    serverName = function() return "Steal a Brainrot" end,
    avatarUrl = function()
        return "https://www.roblox.com/headshot-thumbnail/image?userId=" .. tostring(player.UserId) .. "&width=150&height=150&format=png"
    end,
    changed = function(w)
        gui:SetAttribute("webhook_status", w.status)
        gui:SetAttribute("webhook_enabled", Config.WebhookEnabled == true)
        gui:SetAttribute("webhook_posts", w.postedCount)
        gui:SetAttribute("webhook_failures", w.failedCount)
    end,
}, saved.webhook)
state.webhook = redemptionWebhook
gui:SetAttribute("webhook_status", redemptionWebhook.status)
gui:SetAttribute("webhook_enabled", Config.WebhookEnabled == true)
local function submitCode(code, callback)
    local box, confirm = codeBox, codeButton
    local record = {at = os.clock(), outcome = "pending",}
    state.submissionLedger[code] = record
    local function completed(success, message)
        local lower = tostring(message or ""):lower()
        if success then record.outcome = "success"
        elseif lower == "textbox rejected the code" or lower == "confirm button could not be activated" then record.outcome = "local"
        elseif lower:find("invalid code", 1, true) or lower:find("code is invalid", 1, true)
            or (lower:find("already", 1, true) and (lower:find("redeem", 1, true)))
            or lower:find("expired", 1, true) or lower:find("sold out", 1, true)
            or lower:find("please wait", 1, true) or lower:find("cooldown", 1, true)
            or lower:find("too fast", 1, true) or lower:find("try again later", 1, true) then record.outcome = "definite"
        else record.outcome = "uncertain" end
        callback(success, message)
    end
    flight = {callback = completed, box = box, code = code}
    box.Text = code
    if box.Text ~= code then flight = nil completed(false, "Textbox Rejected The Code") return end
    local ok = pcall(firesignal, confirm.Activated)
    if not ok then flight = nil completed(false, "Confirm Button Could Not Be Activated") end
end
engine = createEngine(Config, {
    now = os.clock, after = after, defer = defer, cancel = cancelJob,
    changed = requestRefresh, ready = adapterReady,
    ensureSetup = function() if ensureSetup then ensureSetup() end end,
    clearTextbox = function()
        if codeBox and codeBox.Parent and codeBox.Active and not flight then codeBox.Text = "" end
    end,
    submit = submitCode,
    skipReplayCode = function(code) return state.skipReplayCode and state.skipReplayCode(code) end,
}, saved)
state.engine = engine
state.config = Config
state.snapshot = function()
    local snapshot = engine:snapshot()
    snapshot.webhook = redemptionWebhook and redemptionWebhook:snapshot() or {}
    snapshot.adminAbuse = adminHelper and adminHelper:snapshot() or {}
    snapshot.width, snapshot.height, snapshot.x, snapshot.y = state.width, state.height, state.x, state.y
    snapshot.collapsed = state.collapsed
    snapshot.senderPosition, snapshot.senderCollapsed = senderPosition, senderCollapsed
    snapshot.senderOpen = senderWindow.Visible and not senderClosing
    return snapshot
end
connect(close.Activated, function()
    if state.closing then return end
    if state.persistSettings then state.persistSettings(true) end
    state.closing = true
    engine:stop()
    if adminHelper then adminHelper:stop() end
    pointer, senderPointer = nil, nil
    announcementBox:ReleaseFocus()
    for _, connection in ipairs(state.connections) do connection:Disconnect() end
    local targetSize = panel.Size - UDim2.fromOffset(12, 12)
    local targetPosition = panel.Position + UDim2.fromOffset(6 * scale.Scale, 6 * scale.Scale)
    animate(panel, {GroupTransparency = 1, Size = targetSize, Position = targetPosition}, 0.22)
    animate(shadow, {BackgroundTransparency = 1, Size = targetSize,
        Position = targetPosition + UDim2.fromOffset(0, 5)}, 0.22)
    if senderWindow.Visible then animate(senderWindow, {GroupTransparency = 1}, 0.18) end
    if senderShadow.Visible then animate(senderShadow, {BackgroundTransparency = 1}, 0.18) end
    for _, tool in ipairs(toolWindows) do
        if tool.window.Visible then animate(tool.window, {GroupTransparency = 1}, 0.18) end
        if tool.shadow.Visible then animate(tool.shadow, {BackgroundTransparency = 1}, 0.18) end
    end
    after(0.24, state.stop)
end)
connect(gui.Destroying, function() if state.alive then state.stop() end end)
local objectRefreshQueued = false
connect(playerGui.DescendantAdded, function(child)
    if child.Name == "Codes" or child.Name == "TextBox" or child.Name == "Confirm" then
        if objectRefreshQueued then return end
        objectRefreshQueued = true
        defer(function()
            objectRefreshQueued = false
            if state.alive then refreshCodeObjects() engine:wake() end
        end)
    end
end)

state.settingsRestoring = true
state.skipReplayCode = function(code)
    local record = state.submissionLedger[code]
    if not record then return false end
    if record.outcome == "pending" or record.outcome == "uncertain" then return true end
    return false
end
state.persistSettings = function(immediate)
    if not state.alive or state.closing or state.settingsRestoring or not engine then return end
    local function writePreferences()
        state.settingsJob = nil
        if not state.alive or state.closing then return end
        local value = engine:snapshot()
        value.adminAbuse = adminHelper and adminHelper:snapshot() or {}
        local ok, reason = env.__xv_settings_store:save(value)
        if gui and gui.Parent then
            gui:SetAttribute("settings_saved", ok)
            gui:SetAttribute("settings_save_status", reason)
        end
    end
    if immediate then
        if state.settingsJob then cancelJob(state.settingsJob) state.settingsJob = nil end
        writePreferences()
    elseif not state.settingsJob then state.settingsJob = after(0.2, writePreferences) end
end
state.routeAnnouncement = function(_, ...)
    if not state.alive or not engine then return false end
    local message, _, _, location, sender, _, remove = ...
    if remove or location ~= "Top" or type(message) ~= "string"
        or tonumber(sender) ~= Config.SammyUserId then return false end
    local plain = message:gsub("<[^>]*>", ""):gsub("&apos;", "'"):gsub("&amp;", "&")
    -- Detect Sammy's trigger phrase anywhere in a sentence, case-insensitively.
    -- Punctuation/dots and surrounding words are allowed; this announcement is
    -- consumed only as a switch signal and is never passed to the code parser.
    local triggerText = plain:lower():gsub("[%c]", " ")
    local autoRedeemTrigger = triggerText:match("%f[%a]use%s+code%f[%A]")
        or triggerText:match("%f[%a]code%s+is%f[%A]")
    if autoRedeemTrigger then
        if not engine.enabled then
            engine:setEnabled(true)
            ensureSetup()
        end
        return true
    end
    if engine.enabled and plain:match("^[A-Za-z0-9]+$") then
        return engine:receive(...)
    end
    return false
end

local announcementConnection
local function bindNotificationRemote()
    if not notification or type(notification.Start) ~= "function" then return false end
    local ok, upvalues = pcall(debug.getupvalues, notification.Start)
    if not ok then return false end
    local found
    for _, value in pairs(upvalues) do
        if typeof(value) == "Instance" and value:IsA("RemoteEvent") and value:IsDescendantOf(ReplicatedStorage) then
            if found and found ~= value then readyReason = "announcement event is ambiguous" return false end
            found = value
        end
    end
    if not found then return false end
    if notificationRemote == found and announcementConnection and announcementConnection.Connected then return true end
    if announcementConnection then announcementConnection:Disconnect() end
    notificationRemote = found
    announcementConnection = connect(found.OnClientEvent, function(...)
        state.routeAnnouncement(false, ...)
    end)
    gui:SetAttribute("announcement_remote", found:GetFullName())
    connect(found.AncestryChanged, function()
        if state.alive and not found:IsDescendantOf(ReplicatedStorage) and notificationRemote == found then
            announcementConnection:Disconnect()
            notificationRemote = nil
            readyReason = "announcement event changed · reconnecting"
            defer(function() bindNotificationRemote() engine:wake() end)
        end
    end)
    return true
end
-- One step of a falling piece. Drag is exponential so it behaves the same at any frame rate.
local function stepPaper(p, dt, gravity, drag)
    local damping = math.exp(-drag * dt)
    p.vx *= damping
    p.vy = p.vy * damping + gravity * dt
    p.t += dt
    local sway = p.vy > 0 and math.sin(p.t * p.swaySpeed + p.phase) * p.sway or 0
    p.x += (p.vx + sway) * dt
    p.y += p.vy * dt
    p.angle += p.spin * dt
    return math.cos(p.t * p.flip + p.phase)
end
do
    local party, partyStep
    local function endParty()
        if partyStep then partyStep:Disconnect() partyStep = nil end
        if party then party:Destroy() party = nil end
    end
    table.insert(state.restore, endParty)
    local colors = {accent, accent, highlight, white, Color3.fromRGB(196, 52, 115)}
    local function between(a, b) return a + math.random() * (b - a) end

    function state.celebrate(name)
        if not state.alive then return end
        endParty()
        local screen = make("ScreenGui", playerGui, {Name = "XVRedeemerConfetti", ResetOnSpawn = false,
            IgnoreGuiInset = true, DisplayOrder = 200, ZIndexBehavior = Enum.ZIndexBehavior.Sibling})
        party = screen
        local camera = workspace.CurrentCamera
        local view = camera and camera.ViewportSize or Vector2.new(1280, 720)
        local W, H = view.X, view.Y
        local unit = math.clamp(math.min(W, H) / 720, 0.7, 1.4)
        local mobile = mobileLayout()

        local function piece(color)
            return make("Frame", screen, {AnchorPoint = Vector2.new(0.5, 0.5), Visible = false,
                BackgroundColor3 = color, BorderSizePixel = 0})
        end
        -- Three uneven pops from alternating sides, like party poppers pulled by hand.
        local pops = {{side = 1, at = 0}, {side = -1, at = 0.13}, {side = 1, at = 0.38}}
        local function launch(p, pop)
            p.delay = pop.at + math.random() * 0.06
            p.x = pop.side == 1 and -10 or W + 10
            p.y = H * between(0.72, 0.8)
            local aim, power = math.rad(between(28, 78)), between(0.5, 1)
            p.vx = pop.side * math.cos(aim) * W * 4.2 * power
            p.vy = -math.sin(aim) * H * 3.2 * power
            p.t, p.angle, p.phase = 0, between(0, 360), between(0, math.pi * 2)
            p.spin, p.flip = between(-500, 500), between(5, 17)
            p.sway, p.swaySpeed = between(15, 90) * unit, between(1.8, 5.5)
            return p
        end

        local papers, ribbons = {}, {}
        for index = 1, mobile and 70 or 110 do
            local color = colors[math.random(1, #colors)]
            local w = between(5, 12) * unit
            local p = launch({color = color, back = color:Lerp(Color3.new(0, 0, 0), 0.45), w = w,
                h = w * between(0.5, 1.8), frame = piece(color)}, pops[(index - 1) % #pops + 1])
            papers[index] = p
        end
        for index = 1, mobile and 9 or 16 do
            local color = colors[math.random(1, #colors)]
            local ribbon = launch({segments = {}, trail = {}, clock = 0}, pops[(index - 1) % #pops + 1])
            for s = 1, 7 do ribbon.segments[s] = piece(color) end
            ribbons[index] = ribbon
        end

        -- Stamped title with a thick outline instead of a notification card.
        local banner = make("CanvasGroup", screen, {Name = "banner", AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.26), Size = UDim2.fromOffset(math.min(460, W - 16), 170),
            BackgroundTransparency = 1, ZIndex = 5})
        local function line(label, value, y, height, size, color, tilt)
            local item = make("TextLabel", banner, {Name = label, Text = value, Position = UDim2.fromOffset(10, y),
                Size = UDim2.new(1, -20, 0, height), BackgroundTransparency = 1, Font = Enum.Font.LuckiestGuy,
                TextColor3 = color, TextScaled = true, Rotation = tilt})
            make("UITextSizeConstraint", item, {MaxTextSize = size, MinTextSize = 10})
            make("UIStroke", item, {Color = Color3.fromRGB(35, 6, 22), Thickness = 3.5})
        end
        line("heading", "REDEEMED!", 8, 58, 52, accent, -4)
        line("reward", name, 72, 46, 34, white, 2)
        line("praise", "good boy", 124, 30, 24, highlight, -2)
        local pop = make("UIScale", banner, {Scale = 0.2})
        ease(pop, {Scale = 1}, 0.45, Enum.EasingStyle.Back)

        local age, leaving = 0, false
        partyStep = RunService.RenderStepped:Connect(function(delta)
            if party ~= screen then return end
            local dt = math.min(delta, 1 / 30)
            age += dt
            local fade = math.clamp((age - 3.4) / 0.9, 0, 1)
            for _, p in ipairs(papers) do
                if p.delay > 0 then p.delay -= dt continue end
                local face = stepPaper(p, dt, H * 1.05, 3.4)
                local frame = p.frame
                frame.Visible = p.y < H + 40
                frame.Position = UDim2.fromOffset(p.x, p.y)
                frame.Size = UDim2.fromOffset(math.max(1, p.w * math.abs(face)), p.h)
                frame.Rotation = p.angle
                frame.BackgroundColor3 = face >= 0 and p.color or p.back
                frame.BackgroundTransparency = fade
            end
            for _, r in ipairs(ribbons) do
                if r.delay > 0 then r.delay -= dt continue end
                stepPaper(r, dt, H * 0.95, 2.8)
                r.clock += dt
                if r.clock >= 0.028 or #r.trail == 0 then
                    r.clock = 0
                    table.insert(r.trail, 1, {x = r.x, y = r.y})
                    r.trail[9] = nil
                end
                local px, py = r.x, r.y
                for s, segment in ipairs(r.segments) do
                    local point = r.trail[s + 1]
                    if not point then break end
                    local curl = math.sin(r.t * 11 - s * 1.25 + r.phase) * 6 * unit
                    local qx, qy = point.x + curl, point.y
                    local dx, dy = qx - px, qy - py
                    segment.Visible = math.min(py, qy) < H + 40
                    segment.Position = UDim2.fromOffset((px + qx) / 2, (py + qy) / 2)
                    segment.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 1.5, (4.5 - s * 0.35) * unit)
                    segment.Rotation = math.deg(math.atan2(dy, dx))
                    segment.BackgroundTransparency = fade
                    px, py = qx, qy
                end
            end
            if age > 3.3 and not leaving then
                leaving = true
                ease(banner, {GroupTransparency = 1}, 0.45)
                ease(pop, {Scale = 0.85}, 0.45)
            end
            if age > 4.4 then endParty() end
        end)
    end
end

local function installResponses()
    if state.responsesConnected then return end
    local expectedSource = codesScript:GetFullName()
    for _, name in ipairs({"Success", "Error"}) do
        local original = notification[name]
        if type(original) ~= "function" then error("notification response methods changed") end
        local wrapper
        wrapper = function(self, message, ...)
            local caller = debug.info(2, "s")
            local pending = flight
            -- Only the actual CodesController response belongs to this attempt.
            -- Normal notifications and other controllers are forwarded without collection.
            if state.alive and pending and caller == expectedSource and not pending.box.Active then
                local code, nativeMessage = pending.code, tostring(message or "")
                local reporter, isSuccess = redemptionWebhook, name == "Success"
                flight = nil
                local ok, err = pcall(pending.callback, isSuccess, nativeMessage)
                local detectedWebhookReward
                if state.logRedeem then
                    local logged, reward = pcall(state.logRedeem, code, isSuccess, nativeMessage, function(value)
                        if type(value) == "string" and value ~= "" then detectedWebhookReward = value end
                    end)
                    if logged and type(reward) == "string" and reward ~= "" then
                        detectedWebhookReward = reward
                    end
                end
                if not ok then warn("XV Redeemer: " .. tostring(err)) end
                if isSuccess then
                    -- Wait for the 3 s nearby-model scan before naming the reward.
                    task.delay(3.25, function()
                        local recognized, known = pcall(recognizeWebhookReward, nativeMessage)
                        local name = (recognized and known) or detectedWebhookReward
                        state.celebrate(name or ("code " .. code))
                    end)
                end
                if isSuccess and reporter then
                    -- The REDEEMS tab's fallback detector scans for 3 seconds.
                    -- Wait for it before building the Rich Embed so the actual
                    -- spawned Brainrot name can be included instead of sending too early.
                    task.delay(3.25, function()
                        local webhookMessage = nativeMessage
                        if detectedWebhookReward then
                            webhookMessage ..= "\nBrainrot: " .. detectedWebhookReward
                        end
                        local reported = pcall(reporter.successful, reporter, code, webhookMessage)
                        if not reported then warn("XV Redeemer: Webhook Reporting Failed") end
                    end)
                end
            end
            return original(self, message, ...)
        end
        notification[name] = wrapper
        table.insert(state.restore, function() if notification[name] == wrapper then notification[name] = original end end)
    end
    state.responsesConnected = true
end
state.lifecycle = {
    state = state, engine = engine, rep = ReplicatedStorage, refresh = refresh,
    resolve = resolve, connect = connect, after = after, defer = defer,
    bind = bindNotificationRemote, installResponses = installResponses,
    refreshCodeObjects = refreshCodeObjects,
}
state.lifecycle.capable = function(c)
    return type(firesignal) == "function" and type(getconnections) == "function"
        and type(debug.getupvalues) == "function"
end
state.lifecycle.applyControllers = function(c)
    codesScript, notification = c.codesScript, c.notification
end
state.lifecycle.applyFlags = function(c)
    codesFlags = c.codesFlags
end
state.lifecycle.failCapability = function(c)
    readyReason = "Executor Needs Firesignal, Getconnections And Debug.getupvalues"
    c.engine.status = readyReason c.refresh()
end
state.lifecycle.failResponses = function(c, err)
    c.engine.status = "Response Listener Unavailable"
    gui:SetAttribute("error", tostring(err)) c.refresh()
end
state.lifecycle.finish = function(c)
    if notificationRemote then readyReason = nil end
    c.engine:wake() c.refresh()
end
state.lifecycle.controllers = function(c)
    local controllers = c.rep:WaitForChild("Controllers", 15)
    local noticeScript = controllers and controllers:WaitForChild("NotificationController", 15)
    c.codesScript = controllers and controllers:WaitForChild("CodesController", 15)
    if not c.state.alive then return false end
    if not noticeScript or not c.codesScript then
        c.engine.status = "Game Controllers Unavailable" c.refresh() return false
    end
    local ok, result = pcall(require, noticeScript)
    if not c.state.alive then return false end
    if not ok or type(result) ~= "table" then
        c.engine.status = "Notification Controller Unavailable" c.refresh() return false
    end
    c.notification = result c.applyControllers(c)
    return true
end
state.lifecycle.flags = function(c)
    local flagsScript = c.resolve(c.rep, {"Shared", "Flags", "CodesFlags"})
    if flagsScript then pcall(function() c.codesFlags = require(flagsScript) end) end
    c.applyFlags(c)
    if not c.codesFlags or not c.codesFlags.Enabled or not c.codesFlags.Enabled.Changed then return end
    local function updateCodesEnabled()
        local ok, value = pcall(function() return c.codesFlags.Enabled:Get() end)
        codesEnabled = ok and value == true c.engine:wake()
    end
    c.connect(c.codesFlags.Enabled.Changed, updateCodesEnabled)
    updateCodesEnabled()
end
state.lifecycle.announcement = function(c)
    if c.bind() then return end
    c.engine.status = "Waiting For The Announcement Event"
    for retry = 1, 5 do
        c.after(retry * 2, function()
            if c.bind() then
                c.engine.status = c.engine.enabled and "waiting for announcement..." or "auto redeem off"
                c.refresh() c.engine:wake()
            end
        end)
    end
end
state.lifecycle.network = function(c)
    local netContainer = c.resolve(c.rep, {"Packages", "Net"})
    if not netContainer then return end
    c.connect(netContainer.ChildAdded, function(child)
        if child:IsA("RemoteEvent") then c.defer(function() c.bind() c.engine:wake() end) end
    end)
end
state.lifecycle.run = function(c)
    if not c.capable(c) then c.failCapability(c) return end
    if not c.controllers(c) then return end
    c.flags(c)
    local connected, err = pcall(c.installResponses)
    if not connected then c.failResponses(c, err) return end
    c.refreshCodeObjects()
    c.announcement(c)
    c.network(c)
    c.finish(c)
end
local function setup()
    return state.lifecycle.run(state.lifecycle)
end
local setupStarted = false
ensureSetup = function()
    if setupStarted or not state.alive then return end
    setupStarted = true
    defer(function()
        local ok, err = pcall(setup)
        if not ok then
            gui:SetAttribute("error", tostring(err))
            engine.status = "Connection Setup Failed"
            refresh()
        end
        if not state.responsesConnected then setupStarted = false end
    end)
end
-- Keyboard shortcut: turns Auto Redeem on. Ignored while typing.
connect(Input.InputBegan, function(input, processed)
    if processed or state.closing or input.KeyCode ~= XV.AutoRedeemKey then return end
    if Input:GetFocusedTextBox() or engine.enabled then return end
    engine:setEnabled(true)
    ensureSetup()
end)
content.Visible, dock.Visible = not state.collapsed, not state.collapsed
do
    -- Full-screen watermark in its own ScreenGui; TextLabels never block clicks.
    local mark = make("ScreenGui", playerGui, {Name = "XVRedeemerWatermark", ResetOnSpawn = false,
        IgnoreGuiInset = true, DisplayOrder = 89, ZIndexBehavior = Enum.ZIndexBehavior.Sibling})
    table.insert(state.restore, function() mark:Destroy() end)
    local field = make("Frame", mark, {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromScale(1.3, 1.3), BackgroundTransparency = 1, Rotation = -25})
    local columns, rows = 4, 7
    for row = 0, rows - 1 do
        for column = 0, columns - 1 do
            make("TextLabel", field, {Text = "discord.gg/8TZNef9A7",
                Position = UDim2.fromScale((column + (row % 2) * 0.5) / columns, row / rows),
                Size = UDim2.fromScale(0.9 / columns, 0.5 / rows), BackgroundTransparency = 1,
                Font = Enum.Font.GothamBold, TextScaled = true,
                TextColor3 = Color3.fromRGB(255, 70, 150), TextTransparency = 0.85})
        end
    end
end
senderBody.Visible = not senderCollapsed
fit(false)
refresh()
state.settingsRestoring = false
state.persistSettings(true)
ensureSetup() -- Capture recent trusted announcements even while the switches are off.
scale.Scale *= 0.9
animate(panel, {GroupTransparency = 0}, 0.3)
ease(scale, {Scale = scale.Scale / 0.9}, 0.45, Enum.EasingStyle.Back)


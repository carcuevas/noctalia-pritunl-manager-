--!nonstrict

local state = noctalia.state.get("profiles") or {}
local modes = {}
local confirmRemove = nil
local draft = ""
local draftKey = 0
local isOpen = false

local function send(action, id, mode)
  noctalia.state.set("command", { action = action, id = id, mode = mode })
end

local function addProfile(value)
  if state.busy then
    return
  end
  if type(value) == "string" then
    draft = value
  end
  noctalia.state.set("command", { action = "add", uri = draft })
  if draft:match("^%s*pritunl://%S+%s*$") then
    draft = ""
    draftKey += 1
  end
end

local render

local function profileCard(profile)
  local id = profile.id
  local defaultMode = noctalia.getConfig("default_mode") == "ovpn" and "ovpn" or "wg"
  local mode = modes[id] or defaultMode
  local pending = id == state.pendingId
  local active = profile.connected or pending
  local registrationKey = profile.registrationKey or ""
  local enabled = not state.busy
  local details = profile.connected and "Connected"
    or pending and (state.hasSso and "Sign-on required" or "Connecting…")
    or registrationKey ~= "" and "Device approval required"
    or "Disconnected"

  local controls = {}
  if active then
    table.insert(controls, ui.button({
      text = pending and "Cancel connection" or "Disconnect",
      enabled = enabled,
      onClick = function() send("disconnect", id) end,
    }))
  elseif confirmRemove == id then
    table.insert(controls, ui.button({
      text = "Remove profile",
      enabled = enabled,
      onClick = function()
        confirmRemove = nil
        send("remove", id)
        render()
      end,
    }))
    table.insert(controls, ui.button({
      text = "Cancel",
      onClick = function()
        confirmRemove = nil
        render()
      end,
    }))
  else
    table.insert(controls, ui.select({
      options = { "WireGuard", "OpenVPN" },
      selectedIndex = mode == "ovpn" and 1 or 0,
      enabled = enabled,
      onChange = function(index)
        modes[id] = tonumber(index) == 1 and "ovpn" or "wg"
        render()
      end,
    }))
    table.insert(controls, ui.button({
      text = "Connect",
      enabled = enabled,
      onClick = function() send("connect", id, mode) end,
    }))
    table.insert(controls, ui.button({
      glyph = "trash",
      tooltip = "Remove profile",
      enabled = enabled,
      onClick = function()
        confirmRemove = id
        render()
      end,
    }))
  end

  local rows = {
    ui.label({ text = profile.name, fontWeight = "bold", maxLines = 1 }),
    ui.label({ text = details, color = profile.connected and "primary" or "on_surface_variant" }),
  }
  if registrationKey ~= "" then
    table.insert(rows, ui.column({ key = "registration", gap = 6, padding = 8, fill = "surface", radius = 6 }, {
      ui.label({ text = "Device registration key" }),
      ui.label({ text = registrationKey, fontWeight = "bold", color = "primary" }),
      ui.button({
        text = "Copy registration key",
        onClick = function()
          if noctalia.copyToClipboard(registrationKey, "text/plain") then
            noctalia.notify("Pritunl", "Registration key copied.")
          end
        end,
      }),
    }))
  end
  table.insert(rows, ui.row({ key = "controls", gap = 6 }, controls))

  return ui.column({ key = id, gap = 6, padding = 10, fill = "surface_variant", radius = 8 }, rows)
end

function render()
  if not isOpen then
    return
  end

  local rows = {
    ui.row({ gap = 8, align = "center" }, {
      ui.label({ text = "Pritunl", fontWeight = "bold", flexGrow = 1 }),
      ui.button({ glyph = "refresh", tooltip = "Refresh profiles", onClick = function() send("refresh") end }),
      ui.button({ glyph = "close", tooltip = "Close", onClick = function() panel.close() end }),
    }),
    ui.row({ gap = 8 }, {
      ui.input({
        key = "profile-url-" .. draftKey,
        value = draft,
        placeholder = "pritunl:// profile URL",
        password = true,
        flexGrow = 1,
        enabled = not state.busy,
        onChange = function(value) draft = value end,
        onSubmit = function(value)
          addProfile(value)
          render()
        end,
      }),
      ui.button({
        text = "Add profile",
        enabled = not state.busy,
        onClick = function()
          addProfile()
          render()
        end,
      }),
    }),
  }

  if state.status and state.status ~= "" then
    table.insert(rows, ui.label({ text = state.status, maxLines = 2 }))
  end
  if state.error and state.error ~= "" then
    table.insert(rows, ui.label({ text = state.error, color = "error", maxLines = 2 }))
  end
  if state.hasSso then
    table.insert(rows, ui.button({ text = "Open sign-on link", onClick = function() send("sign-on") end }))
  end

  local cards = {}
  for _, profile in ipairs(state.entries or {}) do
    table.insert(cards, profileCard(profile))
  end
  if #cards == 0 and (not state.error or state.error == "") then
    table.insert(cards, ui.label({ text = state.entries and "No Pritunl profiles yet." or "Loading profiles…" }))
  end
  table.insert(rows, ui.scroll({ flexGrow = 1, gap = 8 }, cards))

  panel.render(ui.column({ flexGrow = 1, gap = 8, padding = 12 }, rows))
end

function onOpen()
  isOpen = true
  render()
  send("refresh")
end

function onClose()
  isOpen = false
  draft = ""
  draftKey += 1
  confirmRemove = nil
end

function onConfigChanged()
  render()
end

noctalia.state.watch("profiles", function(value)
  state = value or {}
  render()
end)

--!nonstrict

local profiles = {}
local listError = ""
local actionError = ""
local busy = false
local refreshing = false
local status = ""
local pendingId = nil
local pendingUntil = 0
local ssoUrl = nil
local nextRefresh = 0
local profileRevision = 0

local function publish()
  noctalia.state.set("profiles", {
    entries = profiles,
    error = actionError ~= "" and actionError or listError,
    busy = busy,
    status = status,
    pendingId = pendingId,
    hasSso = ssoUrl ~= nil,
  })
end

local function findProfile(id)
  for _, profile in ipairs(profiles) do
    if profile.id == id then
      return profile
    end
  end
  return nil
end

local function clearPending()
  pendingId = nil
  pendingUntil = 0
  ssoUrl = nil
end

local function listProfiles(done)
  if not noctalia.commandExists("pritunl-client") then
    done(nil, "Install pritunl-client and start its service.")
    return
  end

  local launched = noctalia.runAsync({ "pritunl-client", "list", "-j" }, function(result)
    if result.exitCode ~= 0 or result.timedOut or result.stdoutTruncated then
      done(nil, "Could not read Pritunl profiles. Check the client service.")
      return
    end

    local raw = result.stdout
    local decoded = noctalia.json.decode(raw)
    if raw:match("^%s*null%s*$") then
      decoded = {}
    elseif not raw:match("^%s*%[") or type(decoded) ~= "table" then
      done(nil, "Pritunl returned an invalid profile list.")
      return
    end

    local entries = {}
    for _, profile in ipairs(decoded) do
      if type(profile) ~= "table" or type(profile.id) ~= "string" or profile.id == ""
          or profile.id:sub(1, 1) == "-" then
        done(nil, "Pritunl returned an invalid profile.")
        return
      end
      table.insert(entries, {
        id = profile.id,
        name = type(profile.name) == "string" and profile.name ~= "" and profile.name or profile.id,
        connected = profile.connected == true,
        registrationKey = type(profile.registration_key) == "string" and profile.registration_key or "",
      })
    end
    done(entries, "")
  end)
  if not launched then
    done(nil, "Could not start pritunl-client.")
  end
end

local function applyList(entries, err)
  listError = err
  profiles = entries or {}
  if not pendingId or not entries then
    return
  end

  local pending = findProfile(pendingId)
  if not pending or pending.connected then
    clearPending()
  elseif os.time() >= pendingUntil then
    actionError = ssoUrl and "Single sign-on did not complete." or "Pritunl did not report an active connection."
    clearPending()
  end
end

local function refresh()
  if busy or refreshing then
    return
  end
  refreshing = true
  nextRefresh = os.time() + (pendingId and 2 or noctalia.getConfig("refresh_seconds") or 10)
  local revision = profileRevision
  listProfiles(function(entries, err)
    refreshing = false
    if not busy and revision == profileRevision then
      applyList(entries, err)
      publish()
    end
  end)
end

local function finish(err)
  busy = false
  status = ""
  actionError = err or ""
  publish()
  nextRefresh = 0
  refresh()
end

local function run(argv, failure, done)
  if not noctalia.runAsync(argv, function(result)
    if result.exitCode ~= 0 or result.timedOut then
      finish(failure)
    else
      done(result)
    end
  end) then
    finish("Could not start pritunl-client.")
  end
end

local function openSignOn()
  if ssoUrl and not noctalia.runAsync({ "xdg-open", ssoUrl }) then
    actionError = "Could not open the sign-on link. Check that xdg-open is available."
    publish()
  end
end

local function startProfile(id, mode)
  status = mode == "ovpn" and "Starting OpenVPN…" or "Starting WireGuard…"
  publish()
  run({ "pritunl-client", "start", "-m", mode, id }, "Could not start the Pritunl profile.", function(result)
    local output = result.stdout .. "\n" .. result.stderr
    ssoUrl = output:match("Single sign%-on authentication required[^\n]*\n%s*(https?://[^%s]+)")
    pendingId = id
    pendingUntil = os.time() + (ssoUrl and 300 or 20)
    finish()
    openSignOn()
  end)
end

local function connectProfile(id, mode)
  local toStop = {}
  for _, profile in ipairs(profiles) do
    if profile.id ~= id and (profile.connected or profile.id == pendingId) then
      table.insert(toStop, profile.id)
    end
  end

  local function stopNext(index)
    local otherId = toStop[index]
    if not otherId then
      startProfile(id, mode)
      return
    end

    status = "Disconnecting other Pritunl profiles…"
    publish()
    run({ "pritunl-client", "stop", otherId }, "Could not stop the previous Pritunl profile.", function()
      if otherId == pendingId then
        clearPending()
      end
      stopNext(index + 1)
    end)
  end

  stopNext(1)
end

local function onCommand(command)
  if type(command) ~= "table" then
    return
  end
  if command.action == "refresh" then
    actionError = ""
    refresh()
    return
  elseif command.action == "sign-on" then
    openSignOn()
    return
  end

  if busy then
    return
  end

  local action = command.action
  if action == "add" then
    local uri = type(command.uri) == "string" and command.uri:match("^%s*(pritunl://%S+)%s*$")
    if not uri then
      actionError = "Enter a pritunl:// profile URL."
      publish()
      return
    end

    profileRevision += 1
    busy = true
    actionError = ""
    status = "Adding profile…"
    publish()
    run({ "pritunl-client", "add", uri }, "Could not add the profile. Check the URL and server connection.", function()
      finish()
    end)
    return
  end

  if action ~= "connect" and action ~= "disconnect" and action ~= "remove" then
    return
  end

  profileRevision += 1
  busy = true
  actionError = ""
  status = "Checking profiles…"
  publish()
  listProfiles(function(entries, err)
    applyList(entries, err)
    local profile = findProfile(command.id)
    if not profile then
      finish(entries and "The profile is no longer available." or err)
      return
    end

    local active = profile.connected or profile.id == pendingId
    if action == "connect" then
      if active or profile.registrationKey ~= "" then
        finish("The profile is active or awaiting device approval.")
        return
      end
      connectProfile(profile.id, command.mode == "ovpn" and "ovpn" or "wg")
    elseif action == "disconnect" then
      status = "Disconnecting…"
      publish()
      run({ "pritunl-client", "stop", profile.id }, "Could not disconnect the profile.", function()
        if profile.id == pendingId then
          clearPending()
        end
        finish()
      end)
    elseif active then
      finish("Disconnect the profile before removing it.")
    else
      status = "Removing profile…"
      publish()
      run({ "pritunl-client", "remove", profile.id }, "Could not remove the profile.", finish)
    end
  end)
end

function update()
  if os.time() >= nextRefresh then
    refresh()
  end
end

function onConfigChanged()
  nextRefresh = 0
end

function onResume()
  nextRefresh = 0
end

function onIpc(event)
  if event == "refresh" then
    onCommand({ action = "refresh" })
  end
end

noctalia.setUpdateInterval(1000)
noctalia.state.watch("command", function(command)
  if type(command) == "table" and command.action == "add" then
    noctalia.state.set("command", nil)
  end
  onCommand(command)
end)
refresh()

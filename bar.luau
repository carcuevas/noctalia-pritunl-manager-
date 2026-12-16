--!nonstrict

local function render(state)
  local connected = nil
  for _, profile in ipairs(state.entries or {}) do
    if profile.connected then
      connected = profile.name
      break
    end
  end

  barWidget.setGlyph(connected and "circle-letter-p-filled" or "letter-p")
  barWidget.setGlyphColor(connected and "#F04444" or "on_surface")
  barWidget.setTooltip(state.error and state.error ~= "" and state.error
    or connected and ("Pritunl: " .. connected)
    or state.hasSso and "Pritunl: Sign-on required"
    or state.pendingId and "Pritunl: Connecting…"
    or "Pritunl: Disconnected")
end

function onClick()
  noctalia.togglePanel("carcuevas/pritunl-manager:panel")
end

function onMiddleClick()
  noctalia.state.set("command", { action = "refresh" })
end

noctalia.state.watch("profiles", render)
render(noctalia.state.get("profiles") or {})

import "%rGui/hints/hints.nut" as hints
from "%rGui/hydrophoneState.nut" import hydrophoneIsActive, hydrophoneFovCenterX, hydrophoneFovCenterY, noiseLocId, noiseColor, signalColor, launchLocId, launchColor, isLockShown, lockDistColor, hydrophoneLockRange, hydrophoneLockTimeLeft, rechargeLocId, rechargeColor
from "%rGui/options/measureUnits.nut" import DISTANCE, measureUnitsCfg
from "%rGui/globals/ui_library.nut" import *
from "math" import abs

const HINT_PLACE = "hydrophoneHint"

const CONE_RADIUS_GAP_MUL = 1.07

const FOV_CENTER_NOISE = 1

let rowHeight = shHud(3) + hdpx(4)
let columnsGap = hdpx(10)
let hotkeyGap = hdpx(4)

let hydrophoneFovCenter = Computed(function(prev) {
  if (!hydrophoneIsActive.get())
    return null
  let x = hydrophoneFovCenterX.get()
  let y = hydrophoneFovCenterY.get()
  if (prev == FRP_INITIAL || prev == null)
    return [x, y]
  return [
    abs(prev[0] - x) > FOV_CENTER_NOISE ? x : prev[0]
    abs(prev[1] - y) > FOV_CENTER_NOISE ? y : prev[1]
  ]
})

let mkText = @(text, color) {
  rendObj = ROBJ_TEXT
  font = Fonts.tiny_text_hud
  text
  color
}

let mkRowCell = @(content) {
  size = [SIZE_TO_CONTENT, rowHeight]
  valign = ALIGN_CENTER
  children = content
}

let mkWatchedText = @(locIdW, colorW) @() {
  watch = [locIdW, colorW]
  children = mkText(loc(locIdW.get()), colorW.get())
}

let mkStaticText = @(locId, colorW) @() {
  watch = colorW
  children = mkText(loc(locId), colorW.get())
}

let lockRangeText = Computed(@() measureUnitsCfg.get() == null ? ""
  : DISTANCE.getMeasureUnitsText(hydrophoneLockRange.get()))

let launchText = @() {
  watch = [isLockShown, launchLocId, launchColor, lockDistColor, lockRangeText, hydrophoneLockTimeLeft]
  flow = FLOW_HORIZONTAL
  children = !isLockShown.get() ? mkText(loc(launchLocId.get()), launchColor.get())
    : [
        mkText($"{loc("hud/hydrophone/targetLocked")}: ", launchColor.get())
        mkText(lockRangeText.get(), lockDistColor.get())
        mkText($" ({hydrophoneLockTimeLeft.get()} {loc("measureUnits/seconds")})", launchColor.get())
      ]
}

let mkHint = @(shortcut) hints("".concat("{{", shortcut, "}}"),
  { place = HINT_PLACE, showShortcutsNameIfNotAssign = true })

let mkCombination = @(first, second) {
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  gap = hotkeyGap
  children = [first, mkText("+", 0xFFFFFFFF), second]
}

function mkHydrophoneMeasureHints(coneRadius) {
  let coneOffsetX = hdpx(coneRadius) * CONE_RADIUS_GAP_MUL

  let rows = [
    {
      hotkey = mkHint("submarine_mouse_aim_x+submarine_mouse_aim_y")
      text = mkWatchedText(noiseLocId, noiseColor)
    }
    {
      hotkey = mkCombination(mkHint("ID_SHIP_WEAPON_ALL"), mkHint("submarine_mouse_aim_y"))
      text = mkStaticText("hud/hydrophone/signalAmplification", signalColor)
    }
    {
      hotkey = null
      text = launchText
    }
    {
      hotkey = mkHint("ID_SUBMARINE_WEAPON_TORPEDOES")
      text = mkWatchedText(rechargeLocId, rechargeColor)
    }
  ]

  let hotkeysColumn = {
    flow = FLOW_VERTICAL
    halign = ALIGN_CENTER
    children = rows.map(@(row) mkRowCell(row.hotkey))
  }

  let textsColumn = {
    flow = FLOW_VERTICAL
    halign = ALIGN_LEFT
    children = rows.map(@(row) mkRowCell(row.text))
  }

  let block = {
    flow = FLOW_HORIZONTAL
    gap = columnsGap
    children = [hotkeysColumn, textsColumn]
  }

  return function() {
    let center = hydrophoneFovCenter.get()
    return {
      watch = hydrophoneFovCenter
      pos = center == null ? null : [center[0] + coneOffsetX, center[1] - rowHeight * rows.len() * 0.5]
      children = center == null ? null : block
    }
  }
}

return {
  mkHydrophoneMeasureHints
}

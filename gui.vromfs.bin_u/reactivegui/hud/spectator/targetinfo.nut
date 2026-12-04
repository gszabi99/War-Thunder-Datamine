import "%rGui/style/fontsState.nut" as fontsState
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
from "%rGui/style/hudTextStyle.nut" import liveStatsShade
from "%appGlobals/hud/spectatorState.nut" import spectatorTarget
from "%appGlobals/hud/hudLiveStatsState.nut" import spectatorLiveStatsView

const TEXT_COLOR = 0xFFFFFFFF

let bottomGap = px("0.06@shHud + 1@sIco")
let waitPadding = freeze([0, 0, px("12@sf/@pf"), 0])
let panelPadding = freeze([px("1.5@sIco"), cssConst("sIco")])
let cellPadding = freeze([0, cssConst("tablePad")])
let rowSize = freeze([SIZE_TO_CONTENT, cssConst("rows16height")])
let iconBoxSize = freeze([cssConst("mIco") + 2 * px("0.5@sIco"), cssConst("mIco")])
let fontNormal = fontsState.get("normal")
let fontMedium = fontsState.get("medium")

let waitingText = mkText(loc("spectator/waiting_for_target_spawn"), fontNormal, TEXT_COLOR,
  { key = "spectatorTargetWait", hplace = ALIGN_CENTER, padding = waitPadding })


let iconTextOvr = freeze({ hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, fontFx = FFT_SHADOW,
  fontFxColor = 0x80000000, fontFxFactor = min(64, 24 * cssConst("dp")) })


let mkIcon = @(icon) {
  size = iconBoxSize
  children = mkText(icon, fontMedium, TEXT_COLOR, iconTextOvr)
}

function mkPlate(plate, sf) {
  let { id, icon, label, text } = plate
  let key = $"spectatorLiveStat_{id}"
  return {
    key
    size = rowSize
    padding = cellPadding
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    behavior = Behaviors.Button
    skipDirPadNav = true
    onElemState = withHint(sf, key, @() label)
    onDetach = tooltipDetach(sf, key)
    children = [
      icon == null ? null : mkIcon(icon)
      mkText(text, fontNormal, TEXT_COLOR, liveStatsShade)
    ]
  }
}


function mkTargetInfo(target, liveStatsView) {
  let plateSf = {}
  function getPlateSf(id) {
    if (id not in plateSf)
      plateSf[id] <- Watched(0)
    return plateSf[id]
  }

  function liveStatsRow() {
    let plates = liveStatsView.get()?.plates
    let res = { watch = liveStatsView }
    return plates == null ? res : res.__update({
      hplace = ALIGN_CENTER
      padding = panelPadding
      children = {
        size = rowSize
        flow = FLOW_HORIZONTAL
        children = plates.map(@(plate) mkPlate(plate, getPlateSf(plate.id)))
      }
    })
  }

  return function() {
    let isWaiting = target.get()?.isWaiting ?? false
    let stateText = target.get()?.stateText
    return {
      watch = target
      flow = FLOW_VERTICAL
      children = [
        isWaiting ? waitingText : null
        stateText == null ? null
          : mkText(stateText, fontNormal, TEXT_COLOR, const { key = "spectatorTargetState", hplace = ALIGN_CENTER })
        stateText == null ? null : liveStatsRow
      ]
    }
  }
}


let targetInfoHeight = Watched(0)

let targetInfo = freeze({
  hplace = ALIGN_CENTER
  vplace = ALIGN_BOTTOM
  pos = [0, -bottomGap]
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = @(_, elem) targetInfoHeight.set(elem.getHeight())
  onDetach = @() targetInfoHeight.set(0)
  children = mkTargetInfo(spectatorTarget, spectatorLiveStatsView)
})

return freeze({ mkTargetInfo, targetInfo, targetInfoHeight })

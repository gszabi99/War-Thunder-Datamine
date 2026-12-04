



from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, textArea, mkIconPicture
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor

let fontSmall = fontsState.get("small")
let fontNormal = fontsState.get("normal")
let fontMedium = fontsState.get("medium")
let activeTextColor = cssColor("activeTextColor")
let commonTextColor = cssColor("commonTextColor")
let headerBgColor = cssColor("frameHeaderBackgroundColor")
let panelBgColor = cssColor("frameDarkTransparentBgColor")

let headerH = cssConst("frameHeaderHeight")
let headerPad = cssConst("frameHeaderPadding")
let blockInterval = cssConst("blockInterval")
let dpPx = cssConst("dp")
let iconSize = cssConst("cIco")
let flagSize = [px("40@sf/@pf"), px("28@sf/@pf")]
let flagGap = px("5@sf/@pf")
let vsGap = px("0.01@sf")
let vehiclesListH = px("4@cIco + 8@blockInterval")
let vehiclesH = headerH + vehiclesListH
let teamNameDy = ((iconSize - calc_str_box("A", { font = fontMedium })[1]) / 2.0 + 0.5).tointeger()
let listPadding = [blockInterval, headerPad]

let textPad = freeze([1, 0])
let teamPadding = [blockInterval, headerPad, 0, headerPad]


let iconTextOvr = freeze({ hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, fontFx = FFT_SHADOW,
  fontFxColor = 0x80000000, fontFxFactor = min(64, 24 * dpPx) })


let centerPx = @(outer, inner) roundPx((outer - inner) / 2.0)

let mkHeader = @(text) {
  size = [FLEX, headerH]
  padding = [0, headerPad]
  rendObj = ROBJ_SOLID
  color = headerBgColor
  children = mkText(text, fontMedium, activeTextColor,
    { pos = [0, centerPx(headerH, calc_str_box(text, { font = fontMedium })[1])] })
}

let mkFlags = @(flags, y) {
  pos = [0, y]
  flow = FLOW_HORIZONTAL
  children = flags.map(@(image) {
    size = flagSize
    margin = [0, flagGap, 0, 0]
    rendObj = ROBJ_IMAGE
    image = mkIconPicture(image, flagSize[0], flagSize[1])
  })
}

function mkFlagsRow(flags) {
  let [flagsA, flagsB] = flags
  let vsText = loc("country/VS")
  let flagY = flagsB == null ? 0 : centerPx(calc_str_box(vsText, { font = fontMedium })[1] + 2, flagSize[1])
  
  return {
    padding = [blockInterval, 0]
    flow = FLOW_HORIZONTAL
    children = [
      mkFlags(flagsA, flagY)
      flagsB == null ? null
        : mkText(vsText, fontMedium, activeTextColor, { margin = [0, 0, 0, vsGap], padding = textPad })
      flagsB == null ? null : mkFlags(flagsB, flagY).__update({ margin = [0, 0, 0, vsGap] })
    ]
  }
}

function mkInfoRow(row) {
  let { id, title, value, tooltip = "" } = row
  let key = $"session_info_{id}"
  return {
    key
    size = FLEX_H
    margin = [blockInterval, 0, 0, 0]
    flow = FLOW_HORIZONTAL
    behavior = tooltip == "" ? null : Behaviors.Button
    skipDirPadNav = true
    onHover = tooltip == "" ? null : withHoverTooltip(key, @() { content = tooltip })
    onDetach = tooltip == "" ? null : @() hideTooltip(key)
    children = [
      mkText(title, fontSmall, commonTextColor, { padding = textPad })
      {
        size = FLEX_H
        margin = [0, 0, 0, 2 * blockInterval]
        children = textArea(value, fontSmall, activeTextColor, { halign = ALIGN_RIGHT })
      }
    ]
  }
}

function mkVehicleRow(row) {
  let { icon, text } = row
  return {
    size = FLEX_H
    minHeight = iconSize
    margin = [blockInterval, 0, 0, 0]
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      icon == null ? null : {
        size = iconSize
        margin = [0, blockInterval, 0, 0]
        children = mkText(icon, fontNormal, cssColor("controlColor"), iconTextOvr)
      }
      textArea(text, fontSmall, activeTextColor)
    ]
  }
}

let teamSeparator = freeze({ size = [dpPx, vehiclesListH], rendObj = ROBJ_SOLID, color = headerBgColor })

let mkTeamVehicles = @(team, idx) {
  size = FLEX_H
  children = [
    idx == 0 ? null : teamSeparator
    {
      size = FLEX_H
      padding = teamPadding
      flow = FLOW_HORIZONTAL
      children = [
        mkText(team.teamName, fontMedium, commonTextColor,
          { margin = [blockInterval, 2 * blockInterval, 0, 0], pos = [0, teamNameDy] })
        { size = FLEX_H, flow = FLOW_VERTICAL, children = team.rows.map(mkVehicleRow) }
      ]
    }
  ]
}

let mkContent = @(contentH, ctor) @(innerW, _offset, _viewH) @() ctor().__update({
  size = [innerW, SIZE_TO_CONTENT]
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = @(_initial, elem) contentH.set(elem.getHeight())
})

function mkSessionInfoPanel(infoW, width, height) {
  let listContentH = Watched(0)
  let listContent = mkContent(listContentH, function() {
    let { flags = null, rows = [], slotbarOverride = "" } = infoW.get()
    return {
      watch = infoW
      padding = listPadding
      flow = FLOW_VERTICAL
      children = flags == null ? null : [mkFlagsRow(flags)]
        .extend(rows.filter(@(r) r.value != null).map(mkInfoRow))
        .append(slotbarOverride == "" ? null
          : { size = FLEX_H, margin = [blockInterval, 0, 0, 0],
              children = textArea(slotbarOverride, fontSmall, commonTextColor) })
    }
  })
  let listH = height - headerH
  let listFull = scrollBox({ size = [width, listH], contentHeight = listContentH }, listContent)
  let listShort = scrollBox({ size = [width, listH - vehiclesH], contentHeight = listContentH }, listContent)
  let vehiclesContentH = Watched(0)
  let vehiclesList = scrollBox({ size = [width, vehiclesListH], contentHeight = vehiclesContentH },
    mkContent(vehiclesContentH, @() {
      watch = infoW
      flow = FLOW_HORIZONTAL
      children = (infoW.get()?.vehicles ?? []).map(mkTeamVehicles)
    }))
  let vehiclesBlock = {
    size = [FLEX, vehiclesH]
    flow = FLOW_VERTICAL
    children = [mkHeader(loc("multiplayer/allowedVehiclesByTeams")), vehiclesList]
  }
  let hasVehicles = Computed(@() infoW.get()?.vehicles != null)
  let header = mkHeader(loc("multiplayer/sessionSettings"))
  return @() {
    watch = hasVehicles
    size = [width, height]
    rendObj = ROBJ_SOLID
    color = panelBgColor
    flow = FLOW_VERTICAL
    children = [
      header
      hasVehicles.get() ? listShort : listFull
      hasVehicles.get() ? vehiclesBlock : null
    ]
  }
}

return mkSessionInfoPanel

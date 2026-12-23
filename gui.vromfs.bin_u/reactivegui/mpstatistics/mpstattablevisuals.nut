from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip
from "%rGui/components/psnIconEmbed.nut" import psnIconToEmbed, mkPsnIconEmbed
from "%rGui/components/commonBg.nut" import toColor
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let fontNormal = fontsState.get("normal")
let isLowWidth = cssConst("isWide") == 0
let fontSmall = fontsState.get("small")
let cellFont = isLowWidth ? fontSmall : fontNormal
let headerIconFont = fontsState.get(isLowWidth ? "normal" : "medium")
let rowH = cssConst("rows16height")
const weaponIds = ["mine", "additionalGuns", "torpedo", "rocket", "bomb"]
let icoSize = cssConst("tableIcoSize")
let flagSize = cssConst("cIco")

let flagMargin = [0, px("0.005@sf")]
let squadIcoSize = px("0.033@sf")
let autoSquadIcoSize = px("0.025@sf")
let cellPad = cssConst("tablePad")
let dpPx = cssConst("dp")
let headerMinH = px("0.037@scrn_tgt")
let teamIcoSize = px("0.04@scrn_tgt")
let teamTextPad = px("0.01@scrn_tgt")

let headerIconDy = px("6@sf/@pf")

let mkImage = @(image, w, h, color = 0xFFFFFFFF) (image ?? "") == "" ? null : {
  size = [w, h]
  vplace = ALIGN_CENTER
  rendObj = ROBJ_IMAGE
  image = mkIconPicture(image, w, h)
  keepAspect = KEEP_ASPECT_FIT
  color
}

function cellSize(col, h = rowH) {
  let { width, weight } = col
  return [width ?? flex(weight), h]
}

function mkBonusIcon(cell, cellKey) {
  let { bonusIcon = null, bonusTooltip = "" } = cell
  let icon = mkImage(bonusIcon, icoSize, icoSize)
  if (icon == null)
    return null
  let key = $"{cellKey}_bonus"
  return icon.__update({
    key
    behavior = Behaviors.Button
    eventPassThrough = true
    skipDirPadNav = true
    onHover = withHoverTooltip(key, @() { content = bonusTooltip })
    onDetach = @() hideTooltip(key)
  })
}

function mkCellContent(id, cell, invert, key, colors) {
  let color = toColor(cell?.color ?? cssColors.commonTextColor)
  if (id == "unitIcon") {
    let { image = "", weapons = {} } = cell
    let icons = [mkBonusIcon(cell, key)]
      .extend(weaponIds.filter(@(wId) wId in weapons)
        .map(@(wId) mkImage(weapons[wId].icon, (weapons[wId].ratio * icoSize + 0.5).tointeger(), icoSize)))
      .append({
        size = icoSize
        vplace = ALIGN_CENTER
        children = mkImage(image, icoSize, icoSize, toColor(cell?.color ?? 0xFFFFFFFF))
      })
    return {
      hplace = invert ? ALIGN_LEFT : ALIGN_RIGHT
      vplace = ALIGN_CENTER
      flow = FLOW_HORIZONTAL
      gap = 2 * dpPx
      children = invert ? icons.reverse() : icons
    }
  }
  if (id == "squad") {
    if (cell?.squadIcon == null)
      return null
    let { iconSquad, topSquad, team, hasTwoDigitSquadNumber } = cell.squadIcon
    let isTop = topSquad == "yes"
    let isAuto = iconSquad == "autosquad"
    let size = isAuto ? autoSquadIcoSize : squadIcoSize
    let fontSize = hasTwoDigitSquadNumber ? fontsState.getSizePx(13) : null
    return {
      size
      hplace = ALIGN_CENTER
      vplace = ALIGN_CENTER
      children = [
        mkImage(isAuto ? (isTop ? "#ui/gameuiskin#table_best_autosquad_background.svg" : "#ui/gameuiskin#table_autosquad_background")
            : $"#ui/gameuiskin#icon_{isTop ? "best_" : ""}squad{team == "red" ? "_enemy" : ""}.svg",
          size, size)
        mkText(cell.text, fontSmall, color, { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, fontSize })
      ]
    }
  }
  let isName = id == "name"
  let srcText = cell?.text ?? ""
  let text = psnIconToEmbed(srcText)
  return {
    size = FLEX
    margin = [0, cellPad]
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    text
    embed = text == srcText ? null : mkPsnIconEmbed(cellFont)
    colorTable = colors
    font = cellFont
    color
    halign = !isName ? ALIGN_CENTER : invert ? ALIGN_RIGHT : ALIGN_LEFT
    valign = ALIGN_CENTER
    preformatted = FMT_NO_WRAP
    textOverflow = TOVERFLOW_ELLIPSIS 
  }
}

let mkHeaderCell = @(col, key) {
  size = cellSize(col, headerMinH)
  behavior = Behaviors.Button
  skipDirPadNav = true
  onHover = col.tooltip == "" ? null : withHoverTooltip(key, @() { content = col.tooltip })
  key
  children = col.icon != ""
      ? mkText(col.icon, headerIconFont, cssColors.controlColor,
          { pos = [0, headerIconDy], hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
    : col.tooltip == "" ? null
    : mkText(col.tooltip, cellFont, cssColors.activeTextColor,
        { size = FLEX_H, vplace = ALIGN_CENTER, preformatted = FMT_NO_WRAP, textOverflow = TOVERFLOW_ELLIPSIS }) 
}

let mkFlag = @(image, key) mkImage(image, flagSize, (0.66 * flagSize).tointeger())?.__update({ key, margin = flagMargin })

function mkTeamInfo(team, isLeft, colors, flagKeyPrefix, overrideFlagKey) {
  let { text = null, teamIco = null, countries = [], overrideCountry = null } = team
  let parts = [
    text == null ? null : mkText(text, fontNormal, cssColors.activeTextColor,
      { vplace = ALIGN_CENTER, padding = isLeft ? [0, teamTextPad, 0, 0] : [0, 0, 0, teamTextPad] })
    teamIco == null ? null : mkImage($"#ui/gameuiskin#mp_logo_{teamIco}.svg", teamIcoSize, teamIcoSize,
      team.side == "blue" ? colors.teamBlueColor : colors.teamRedColor)
    { flow = FLOW_HORIZONTAL, vplace = ALIGN_CENTER,
      children = countries.map(@(c, idx) mkFlag(c, $"{flagKeyPrefix}{idx}")) }
    mkFlag(overrideCountry, overrideFlagKey)
  ]
  return {
    hplace = isLeft ? ALIGN_RIGHT : ALIGN_LEFT
    margin = isLeft ? [0, cellPad, 0, 0] : [0, 0, 0, cellPad]
    flow = FLOW_HORIZONTAL
    children = isLeft ? parts : [parts[1], parts[3], parts[2], parts[0]]
  }
}

return freeze({
  rowH
  cellPad
  dpPx
  headerMinH
  teamIcoSize
  cellSize
  mkCellContent
  mkHeaderCell
  mkTeamInfo
})

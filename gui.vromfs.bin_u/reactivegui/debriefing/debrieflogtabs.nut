from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/psnIconEmbed.nut" import psnIconToEmbed, mkPsnIconEmbed
from "%rGui/components/scrollbar.nut" import makeSideScroll
from "math" import ceil
import "regexp2" as regexp2
from "%rGui/components/text.nut" import mkText, mkIconPicture, textArea
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/utils/cacheByKey.nut" import cacheByKey
from "%rGui/ctrlsState.nut" import showConsoleButtons
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/teamColors.nut" as teamColors
import "%appGlobals/style/cssColors.nut" as cssColors

let font = fontsState.get("small")
let fontStyle = freeze({ font })
let ascent = ceil(get_font_metrics(font).ascent).tointeger()
let logPad = cssConst("debrPad")
let sepH = cssConst("debrSepWidth")
let radioSize = cssConst("checkboxSize")
let radioEndPad = px("4@sf/@pf_outdated")
let radioFont = fontsState.get("normal")
let radioY = roundPx(0.5 * (radioSize - calc_str_box("A", { font = radioFont })[1]))
let radioImage = cacheByKey(@(name) mkIconPicture($"#ui/gameuiskin#radiobutton_{name}.svg", radioSize))
let soundWt = require_optional("sound_wt")
let logInset = [logPad, logPad]
let wrapIndent = px("0.03@scrn_tgt")
let separator = freeze({
  size = [FLEX, sepH]
  margin = [0, logPad]
  vplace = ALIGN_BOTTOM
  pos = [0, roundPx(0.5 * sepH)]
  rendObj = ROBJ_SOLID
  color = cssColors.debrSepColor
})
let markupTag = regexp2("<[^>]*>")
let emptyLog = freeze({ text = "", links = freeze([]) })

function mkPlayerLink(link, colors, psnEmbed, onPlayerCard, onPlayerContext) {
  let label = psnIconToEmbed(link.label)
  let width = ceil(calc_str_box(markupTag.replace("", label), fontStyle)[0]).tointeger()
    + (label == link.label ? 0 : psnEmbed.psnIcon.size[0])
  return {
    size = [width, ascent]
    behavior = onPlayerCard == null && onPlayerContext == null ? null : Behaviors.Button
    function onClick(event) {
      let mouseButton = event?.button ?? 0
      if (mouseButton == 0)
        onPlayerCard?(link.token)
      else if (mouseButton == 1)
        onPlayerContext?(link.token)
    }
    children = {
      size = FLEX_H
      rendObj = ROBJ_TEXTAREA
      behavior = Behaviors.TextArea
      color = cssColors.activeTextColor
      colorTable = colors
      font
      text = link.color == null ? label : $"{link.color}{label}</Color>"
      embed = psnEmbed
    }
  }
}

function mkLogLayout(key, props, header = null) {
  let { content, onPlayerCard = null, onPlayerContext = null } = props
  let psnEmbed = mkPsnIconEmbed(font, 0, true)
  let colors = Computed(@() cssColorTable.__merge(teamColors.get()))
  let logText = function() {
    let parsed = content.get() ?? emptyLog
    return textArea(psnIconToEmbed(parsed.text), font, cssColorTable.white, {
      key
      hangingIndent = wrapIndent
      colorTable = colors.get()
      embed = parsed.links.reduce(function(out, link) {
        out[link.key] <- mkPlayerLink(link, colors.get(), psnEmbed, onPlayerCard, onPlayerContext)
        return out
      }, clone psnEmbed)
    }).__update({ watch = [content, colors] })
  }
  let scroll = makeSideScroll({ size = FLEX_H, padding = logInset, children = logText }, { needReservePlace = false })
  return { size = FLEX, flow = FLOW_VERTICAL, children = [header, scroll] }
}

function mkBattleLogTab(props) {
  let { filters, selectedFilter, onSelectFilter } = props
  let radios = filters.map(function(item, index) {
    let flags = Watched(0)
    let label = mkText(item.text, radioFont, cssColorTable.white, { pos = [radioSize, radioY] })
    let width = radioSize + calc_str_box(item.text, { font = radioFont })[0] + radioEndPad
    let focusFrame = mkFocusFrame()
    function select() {
      if (selectedFilter.get() != index) {
        soundWt?.playSound("choose")
        onSelectFilter(index)
      }
    }
    return function() {
      let state = flags.get()
      let focus = (state & S_HOVER) != 0 && showConsoleButtons.get() ? focusFrame : null
      let image = "".concat(selectedFilter.get() == index ? "checked_" : "unchecked_",
        (state & S_ACTIVE) != 0 ? "active" : (state & S_HOVER) != 0 ? "hover" : "")
      return {
        watch = [selectedFilter, flags, showConsoleButtons]
        key = item.id
        size = [width, radioSize]
        behavior = Behaviors.Button, onElemState = @(v) flags.set(v), onClick = select
        children = [
          { size = radioSize, rendObj = ROBJ_IMAGE, image = radioImage(image) }
          label
          focus
        ]
      }
    }
  })
  let header = {
    size = FLEX_H
    children = [{ key = "battle_log_filter", size = [SIZE_TO_CONTENT, radioSize + 2 * logPad],
      padding = logPad, flow = FLOW_HORIZONTAL, children = radios }, separator]
  }
  return mkLogLayout("debriefBattleLogText", props, header)
}

let mkChatHistoryTab = @(props) mkLogLayout("debriefChatHistoryText", props)

return freeze({ mkBattleLogTab, mkChatHistoryTab })




from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, textArea, mkIconPicture
from "%sqstd/string.nut" import utf8ToLower
from "%rGui/utils/cacheByKey.nut" import cacheByKey
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let soundWt = require_optional("sound_wt")
let fontNormal = fontsState.get("normal")
let iconSize = cssConst("cIco")
let pickerW = px("1@sliderWidth + 1@blockInterval + 1@dmInfoTextWidth + 2@tablePad + 2@framePadding")
let listPad = px("@listboxPad-1@listboxItemsInterval")
let listMaxH = max(0, px(
  "sh - 1@maxAccountHeaderHeight - 70@sf/@pf - 1@frameFooterHeight - 1@frameHeaderHeight - 1@buttonHeight - 8@blockInterval")
  - 2 * listPad)

let rowH = calc_str_box("A", { font = fontNormal })[1] + 2

let textIndent = 3 * calc_str_box(" ", { font = fontNormal })[0]
let editIcon = "!#ui/images/profile/ic_change.svg"

function keepInView(offset, viewH, idx) {
  let top = idx * rowH
  offset.set(clamp(offset.get(), top + rowH - viewH, top))
}

function mkRow(item, idx, rowW, offset, viewH, p, hovered) {
  let { id, headerName } = item
  let { selectedId, onSelect } = p
  function select() {
    if (selectedId.get() == id)
      return
    soundWt?.playSound("choose")
    onSelect(id)
  }
  let xmbNode = XmbNode({ function onFocus() {
    keepInView(offset, viewH, idx)
    select()
  } })
  return function() {
    let isSelected = selectedId.get() == id
    return {
      watch = [selectedId, hovered]
      key = $"headerBg_{id}"
      size = [rowW, rowH]
      behavior = Behaviors.Button
      xmbNode
      onElemState = @(s) hovered.set((s & S_HOVER) != 0)
      onDetach = @() hovered.set(false)
      onClick = select
      rendObj = ROBJ_SOLID
      color = isSelected ? cssColors.listboxSelOptionColor
        : hovered.get() ? cssColors.listboxHoverOptionColor
        : 0
      valign = ALIGN_CENTER
      children = textArea(headerName, fontNormal, isSelected ? 0xFFFFFFFF : cssColors.commonTextColor,
        { pos = [textIndent, 0] })
    }
  }
}

function mkHeaderBgPicker(p) {
  let { items, selectedId, onClose } = p
  let scrollOffsY = Watched(0)
  let hoverById = cacheByKey(@(_) Watched(false))
  let filterText = Watched("")
  let shownItems = Computed(function() {
    let text = utf8ToLower(filterText.get())
    let entries = items.get() ?? []
    return text == "" ? entries : entries.filter(@(item) item.searchName.contains(text))
  })
  let contentH = Computed(@() shownItems.get().len() * rowH)
  let listH = Computed(@() min(listMaxH, contentH.get()))
  local lastIndex = null
  local lastFilter = null
  function showSelected(entries) {
    let id = selectedId.get()
    let idx = entries.findindex(@(item) item.id == id)
    let filter = filterText.get()
    if (idx == lastIndex && filter == lastFilter)
      return
    lastIndex = idx
    lastFilter = filter
    if (idx == null)
      scrollOffsY.set(0)
    else
      keepInView(scrollOffsY, listH.get(), idx)
  }
  let innerW = pickerW - 2 * cssConst("framePadding")
  let listW = innerW - 2 * listPad
  function rows(rowW, offset, viewH) {
    let xmbNode = XmbContainer({ wrap = false, isViewport = true })
    return @() {
      watch = shownItems
      onAttach = @() gui_scene.requestHoverUpdate()
      flow = FLOW_VERTICAL
      xmbNode
      children = shownItems.get().map(@(item, idx)
        mkRow(item, idx, rowW, offset, viewH, p, hoverById(item.id))) 
    }
  }
  let filterBox = editBox({ id = "filter_header", editHint = loc("contacts/search_placeholder"),
    onCancel = @(_) filterText.get() != "" ? filterText.set("") : onClose() },
    filterText, @(_id, text) filterText.set(text), [innerW, cssConst("buttonHeight")])
  let list = @() {
    watch = listH
    padding = listPad
    children = scrollBox({ size = [listW, listH.get()], contentHeight = contentH, scrollOffsY }, rows)
  }
  return wndNavFrame({ title = loc("showcase/choose_header_screen"), width = pickerW, onClose, isModal = false,
    closeHotkey = "", content = { flow = FLOW_VERTICAL, children = [filterBox, list] },
    frameOvr = {
      stopMouse = true
      function onAttach() {
        showSelected(shownItems.get())
        shownItems.subscribe(showSelected)
      }
      onDetach = @() shownItems.unsubscribe(showSelected)
    } })
}

function mkChangeBgButton(onClick) {
  let icon = mkIconPicture(editIcon, iconSize)
  let content = @(sf, _isEnabled, _textColor) {
    size = FLEX_V
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    gap = cssConst("buttonTextPadding")
    children = [
      mkText(loc("showcase/changeBg"), fontNormal, (sf & S_ACTIVE) != 0 ? cssColors.buttonFontColorPushed
        : (sf & S_HOVER) != 0 ? cssColors.menuButtonTextColorHover : cssColors.buttonFontColor)
      { size = iconSize, rendObj = ROBJ_IMAGE, image = icon,
        color = (sf & S_ACTIVE) != 0 ? cssColors.buttonFontColorPushed : 0xFFFFFFFF }
    ]
  }
  return button({ id = "profileChangeBgButton", visualStyle = "noFrame", hotkey = "J:R.Thumb", minWidth = 0, margin = 0,
    content }, onClick)
}

return freeze({ mkHeaderBgPicker, mkChangeBgButton })

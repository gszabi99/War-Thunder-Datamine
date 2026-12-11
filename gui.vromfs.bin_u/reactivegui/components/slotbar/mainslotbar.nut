


from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/unitSlot.nut" import mkUnitSlot, unitSlotSize
from "%rGui/components/slotbar/slotsRow.nut" import mkSlotsRow
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/components/blurPanel.nut" import blurPanel
from "%rGui/components/tooltip.nut" import withHoverTooltip
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, hideTooltipCard
from "%rGui/components/checkBoxImg.nut" import checkBoxImg, mkCheckBoxImgPic
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/components/actionsList.nut" import mkActionsList
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%appGlobals/slotbar/mainSlotbarState.nut" import getMainSlotbarModel, MAIN_SLOTBAR_ACTION
from "eventbus" import eventbus_send
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let soundWt = require_optional("sound_wt")
let dpPx = cssConst("dp")
let barW = cssConst("slotbarWidthFull")
let topH = cssConst("slotbarTop")
let rowH = cssConst("slotbarHeight")
let cellW = cssConst("slot_width")
let slotInterval = cssConst("slot_interval")
let rowPad = slotInterval + cssConst("slotScrollButtonWidth")
let rowViewW = cssConst("slotsCount") * cellW
let padTop = cssConst("slotbar_pad_top")
let slotSize = [unitSlotSize[0], rowH - padTop - cssConst("slotbar_pad_bottom")]
let blockInterval = cssConst("blockInterval")
let flagSize = [cssConst("cIco"), px("0.66@cIco")]
let flagPos = [0, roundPx(0.5 * (topH - flagSize[1]))]
let tabPad = px("1@slotsHeaderBoxPadding")
let lineH = 2 * dpPx
let shoulderSize = px("1@buttonIconHeight")
let shoulderPad = [0, blockInterval]
let infoIcoSize = cssConst("cIco")
let checkBoxSize = cssConst("checkboxImgSize")

let autoRefillBoxSize = [infoIcoSize + px("@checkboxSize + 2*@sf/@pf_outdated"), cssConst("checkboxSize")]
let autoRefillCheckPos = [(autoRefillBoxSize[0] - 0.5 * (autoRefillBoxSize[1] + checkBoxSize) + 0.5).tointeger(),
  roundPx(0.5 * (autoRefillBoxSize[1] - checkBoxSize))]
let autoRefillBoxMargin = [0, 0, 0, roundPx(0.5 * autoRefillBoxSize[1])]
let autoRefillBoxPos = [0, roundPx(0.5 * (topH - autoRefillBoxSize[1]))]
let autoRefillMargin = [0, 2 * blockInterval, 0, 0]
let customizeIconPos = [cssConst("buttonImgPadding"), roundPx(0.5 * (topH - infoIcoSize))]
let shadeSize = [FLEX, rowH + cssConst("slotbarOffset") + topH - cssConst("bh")]
let font = fontsState.get("normal")

let slotbarBg = blurPanel.__merge({ children = { rendObj = ROBJ_SOLID, size = FLEX, color = cssColors.blurSlotbarForegroundColor } })
let barH = cssConst("scrollBarVisibleSize")
let knobColor = @(sf) (sf & S_ACTIVE) != 0 ? cssColors.activeTextColor
  : (sf & S_HOVER) != 0 ? cssColors.scrollbarSliderColorHover
  : cssColors.scrollbarSliderColor
let actionsMinW = px("1@mainMenuButtonWidth") + 2 * cssConst("actionsListPadding")

const DBL_CLICK_SEC = 0.4

function mkMainSlotbar(owner, slotbarParams = {}) {
  let { hasShoulderHotkeys = true } = slotbarParams
  let { screen, itemW } = getMainSlotbarModel(owner)
  let sendAction = @(action, params = {}) eventbus_send(MAIN_SLOTBAR_ACTION, { ...params, owner, action })
  let slotKey = @(id) $"{owner}Slot{id}"
  let countriesW = Computed(@() screen.get().countries)
  let countryIdxW = Computed(@() screen.get().countryIdx)
  let slotsW = Computed(@() screen.get().slots)
  let selectedIdW = Computed(@() screen.get().selectedId)
  let selectedIdxW = Computed(@() slotsW.get().findindex(@(s) s.idInCountry == selectedIdW.get()))
  let isShadedW = Computed(@() screen.get().isShaded)
  let actionsW = Computed(@() screen.get().actions)
  let actionsKey = $"{owner}SlotActions"
  let closeActions = @(actions) sendAction("closeActions", { seq = actions.seq })
  
  function openActions(actions) {
    if (screen.get().actions != actions)
      return
    let anchor = gui_scene.getCompAABBbyKey(slotKey(actions.id))
    if (anchor == null || anchor.r <= anchor.l)
      return closeActions(actions)
    addModalWindow({ key = actionsKey, children = mkActionsList({
      key = $"{actionsKey}List"
      anchor
      minWidth = actionsMinW
      items = actions.items.map(@(item, idx) { ...item, key = $"{owner}SlotAction{idx}",
        onClick = @() sendAction("slotAction", { actionName = item.actionName, seq = actions.seq }) })
      onClose = @() closeActions(actions)
      getCursorKey = @() showConsoleButtons.get() ? $"{owner}SlotAction0" : null
    }) })
  }
  function showActions(actions) {
    if (actions == null) {
      gui_scene.clearTimer(actionsKey)
      return removeModalWindow(actionsKey)
    }
    
    gui_scene.resetTimeout(0, function() {
      if (screen.get().actions == actions)
        gui_scene.resetTimeout(0, @() openActions(actions), actionsKey)
    }, actionsKey)
  }
  let contentWW = Computed(@() slotsW.get().len() * cellW)
  let rowHW = Watched(rowH)
  let stateFlagsByKey = {}
  let activateTimer = $"{owner}SlotActivate"
  let clearActivate = @(_value = null) gui_scene.clearTimer(activateTimer)
  let showSlotIdx

  function getStateFlags(key) {
    if (key not in stateFlagsByKey)
      stateFlagsByKey[key] <- Watched(0)
    return stateFlagsByKey[key]
  }

  function mkSlot(slot, idx) {
    let { idInCountry } = slot
    let key = slotKey(idInCountry)
    let viewW = itemW(idInCountry)
    let stateFlags = getStateFlags(key)
    let isSelectedW = Computed(@() idInCountry == selectedIdW.get())
    let xmbNode = XmbNode({ onFocus = @() showSlotIdx?(idx) })
    function activate() {
      clearActivate()
      sendAction("activate", { id = idInCountry })
    }
    
    function onClick(evt) {
      if (!isSelectedW.get()) {
        clearActivate()
        sendAction("select", { id = idInCountry })
      }
      else if (evt?.devId == DEVID_JOYSTICK || evt?.devId == DEVID_KEYBOARD)
        activate()
      else {
        
        let countryIdx = screen.get().countryIdx
        gui_scene.resetTimeout(DBL_CLICK_SEC,
          @() screen.get().countryIdx == countryIdx && screen.get().selectedId == idInCountry ? activate() : null,
          activateTimer)
      }
    }
    function onDoubleClick() {
      clearActivate()
      sendAction("dblClick", { id = idInCountry })
    }
    return @() {
      watch = [viewW, isSelectedW]
      key = viewW
      size = [cellW, rowH]
      padding = [padTop, slotInterval, 0, slotInterval]
      onDetach = @() clearActivate()
      children = viewW.get()?.view == null ? null : mkUnitSlot(viewW.get().view, {
        key
        size = slotSize
        stateFlags
        xmbNode
        isSelected = isSelectedW.get()
        onClick
        onRightClick = @(_) activate()
        onDoubleClick
        onHover = (viewW.get().view?.tooltipId ?? "") == "" ? null
          : @(on, evt) on ? requestTooltipCard(key, viewW.get().view.tooltipId, evt.targetRect) : hideTooltipCard(key)
        onDetach = @() hideTooltipCard(key)
      })
    }
  }

  let slotsRow = @() {
    watch = slotsW
    flow = FLOW_HORIZONTAL
    children = slotsW.get().map(mkSlot)
  }

  let { rowView, rowOffset, setOffset, maxOffset, showIdx } = mkSlotsRow({
    key = $"{owner}SlotRowView"
    viewW = rowViewW
    cellW
    rowHW
    contentWW
    selectedIdxW
    content = slotsRow
  })
  showSlotIdx = showIdx
  let barSf = Watched(0)
  function rowScrollBar() {
    let knob = { key = "knob", size = [flex(rowViewW), flex(1)], rendObj = ROBJ_SOLID, color = knobColor(barSf.get()) }
    return {
      watch = [contentWW, rowOffset, barSf]
      children = maxOffset() == 0 ? null : {
        size = [rowViewW, barH]
        behavior = Behaviors.Slider
        skipDirPadNav = true
        orientation = O_HORIZONTAL
        min = 0
        max = maxOffset()
        unit = 1
        fValue = rowOffset.get()
        onChange = setOffset
        onElemState = @(sf) barSf.set(sf)
        onDetach = @() barSf.set(0)
        rendObj = ROBJ_SOLID
        color = cssColors.scrollbarBgColor
        flow = FLOW_HORIZONTAL
        knob
        children = [
          { size = [flex(rowOffset.get()), flex(1)] }
          knob
          { size = [flex(maxOffset() - rowOffset.get()), flex(1)] }
        ]
      }
    }
  }

  let showRepairBoxW = Computed(@() screen.get().showRepairBox)

  function mkCountryTab(country, isChosen, label) {
    let { countryIdx, countryIcon, isEnabled, tooltipText } = country
    let key = $"{owner}Country{countryIdx}"
    let stateFlags = getStateFlags(key)
    let onHover = tooltipText == "" ? null : withHoverTooltip(key, @() { content = tooltipText })
    let flagPic = mkIconPicture(countryIcon, flagSize[0], flagSize[1])
    let { name, textW, textH } = label
    let labelSize = [textW + blockInterval, SIZE_TO_CONTENT]
    let labelPos = [0, roundPx(0.5 * (topH - textH))]
    return watchElemState(function(sf) {
      let isHover = (sf & S_HOVER) != 0 && !isChosen && isEnabled
      let lineColor = isChosen || ((sf & S_ACTIVE) != 0 && isEnabled) ? cssColors.headerOptionSelectedColor
        : isHover ? cssColors.headerOptionHoverColor
        : 0
      let textColor = !isEnabled ? cssColors.itemLockedColor
        : isChosen ? cssColors.activeTextColor
        : cssColors.minorTextColor
      return {
        key
        size = FLEX_V
        margin = [0, dpPx]
        behavior = Behaviors.Button
        
        onClick = isEnabled && !isChosen ? @() sendAction("country", { countryId = countryIdx }) : null
        onHover
        function onDetach() {
          stateFlags.set(0)
          onHover?(false)
        }
        children = [
          isChosen ? { key = $"{key}Selected", size = FLEX, margin = [0, 0, lineH, 0],
            rendObj = ROBJ_SOLID, color = cssColors.buttonColor } : null
          lineColor == 0 ? null : { size = [FLEX, lineH], vplace = ALIGN_BOTTOM, rendObj = ROBJ_SOLID, color = lineColor }
          {
            size = FLEX_V
            padding = [0, tabPad]
            flow = FLOW_HORIZONTAL
            children = [
              {
                size = flagSize
                pos = flagPos
                rendObj = ROBJ_IMAGE
                image = flagPic
                keepAspect = KEEP_ASPECT_FIT
                picSaturate = isEnabled ? 1.0 : 0.0
              }
              mkText(name, font, textColor, { size = labelSize, pos = labelPos, padding = [0, 0, 0, blockInterval] })
            ]
          }
        ]
      }
    }, { stateFlags })
  }

  function tabLabel(name) {
    let [textW, textH] = calc_str_box(name, { font })
    return { name, textW = textW.tointeger(), textH }
  }

  function tabs() {
    let countries = countriesW.get()
    let labels = countries.map(@(c) tabLabel(loc(c.countryFull)))
    let refillWidth = showRepairBoxW.get() ? 2 * (autoRefillBoxSize[0] + autoRefillBoxMargin[3]) : 0
    let shoulderWidth = 4 * blockInterval + (hasShoulderHotkeys && showConsoleButtons.get() ? 2 * shoulderSize : 0)
    let available = barW - topH - autoRefillMargin[1] - refillWidth - shoulderWidth
    let fixedTabWidth = flagSize[0] + 2 * tabPad + blockInterval + 2 * dpPx
    let needsShort = labels.reduce(@(width, label) width + fixedTabWidth + label.textW, 0) > available
    return {
      watch = [countriesW, countryIdxW, showRepairBoxW, showConsoleButtons]
      key = $"{owner}CountryTabs"
      size = FLEX_V
      flow = FLOW_HORIZONTAL
      children = countries.map(@(c, idx) mkCountryTab(c, c.countryIdx == countryIdxW.get(), needsShort
        ? tabLabel(loc($"{c?.country ?? c.countryFull}/short", labels[idx].name)) : labels[idx]))
    }
  }

  function mkShoulder(padKey, way) {
    let step = @() sendAction("countryStep", { way })
    let hotkeys = hasShoulderHotkeys ? [[$"^{padKey}", step]] : null
    let icon = hasShoulderHotkeys ? mkImageCompByDargKey(padKey, null, { height = shoulderSize, vplace = ALIGN_CENTER })
      : null
    return @() {
      watch = showConsoleButtons
      key = $"{owner}CountryStep{way}"
      size = FLEX_V
      padding = shoulderPad
      minWidth = 2 * blockInterval
      valign = ALIGN_CENTER
      behavior = Behaviors.Button
      onClick = step
      hotkeys
      children = showConsoleButtons.get() ? icon : null
    }
  }

  let checkPic = mkCheckBoxImgPic()
  function mkAutoRefillBox(mode, icon, hint) {
    let key = $"{owner}AutoRefill{mode}"
    let stateFlags = Watched(0)
    let isOnW = Computed(@() screen.get().autoRefill[mode])
    let iconPic = mkIconPicture(icon, infoIcoSize)
    let onHover = withHoverTooltip(key, @() { content = loc(hint) })
    let focusFrame = mkFocusFrame()
    return watchElemState(function(sf) {
      let isHover = (sf & S_HOVER) != 0
      return {
        watch = [isOnW, showConsoleButtons]
        key
        size = autoRefillBoxSize
        margin = autoRefillBoxMargin
        pos = autoRefillBoxPos
        behavior = Behaviors.Button
        function onClick() {
          soundWt?.playSound(isOnW.get() ? "uncheck" : "check")
          sendAction("autoRefill", { mode, value = !isOnW.get() })
        }
        onHover
        function onDetach() {
          stateFlags.set(0)
          onHover(false)
        }
        children = [
          { size = infoIcoSize, rendObj = ROBJ_IMAGE, image = iconPic,
            color = isHover ? 0xFFFFFFFF : isOnW.get() ? 0xFFEEEEEE : 0xFF999999 }
          checkBoxImg(isOnW.get(), isHover, checkPic, { pos = autoRefillCheckPos })
          showConsoleButtons.get() && isHover ? focusFrame : null
        ]
      }
    }, { stateFlags })
  }

  let customizeIcon = mkIconPicture("ui/gameuiskin#slot_modifications.svg", infoIcoSize)
  let customizeFocusFrame = mkFocusFrame()
  let customizeStateFlags = Watched(0)
  let customizeButton = watchElemState(function(sf) {
    let isPushed = (sf & S_ACTIVE) != 0
    let isHover = (sf & S_HOVER) != 0
    let fill = isPushed ? cssColors.menuButtonColorPushed : isHover ? cssColors.menuButtonColorHover : 0
    return {
      watch = showConsoleButtons
      key = $"{owner}CountriesCustomization"
      size = topH
      rendObj = ROBJ_BOX
      fillColor = fill
      borderColor = isPushed ? cssColors.menuButtonBorderColorPushed : fill
      borderWidth = dpPx
      behavior = Behaviors.Button
      onDetach = @() customizeStateFlags.set(0)
      function onClick() {
        soundWt?.playSound("click")
        sendAction("customizeCountries")
      }
      children = [
        { size = infoIcoSize, pos = customizeIconPos, rendObj = ROBJ_IMAGE, image = customizeIcon,
          color = isPushed ? cssColors.menuButtonTextColorPushed
            : isHover ? cssColors.activeImageColor
            : cssColors.buttonFontColor }
        showConsoleButtons.get() && isHover ? customizeFocusFrame : null
      ]
    }
  }, { stateFlags = customizeStateFlags })

  let autoRefillBoxes = [
    mkAutoRefillBox(0, "ui/gameuiskin#slot_repair.svg", "shop/auto_repair")
    mkAutoRefillBox(1, "ui/gameuiskin#btn_weapons.svg", "shop/auto_buy_weapons")
  ]
  let autoRefillSettings = @() {
    watch = showRepairBoxW
    size = FLEX_V
    margin = autoRefillMargin
    flow = FLOW_HORIZONTAL
    children = [customizeButton].extend(showRepairBoxW.get() ? autoRefillBoxes : [])
  }

  let topBarChildren = [
    {
      key = $"{owner}CountryStrip"
      size = FLEX
      clipChildren = true
      flow = FLOW_HORIZONTAL
      children = [mkShoulder("J:LB", -1), tabs, mkShoulder("J:RB", 1)]
    }
    autoRefillSettings
  ]
  let hasTopBarW = Computed(@() screen.get().hasTopBar)
  let topBar = function() {
    let isShown = hasTopBarW.get()
    return {
      watch = hasTopBarW
      key = $"{owner}TopBar"
      size = [FLEX, topH]
      pos = [0, -topH]
      flow = FLOW_HORIZONTAL
      rendObj = isShown ? ROBJ_SOLID : null
      color = cssColors.slotbarTopBgColor
      children = isShown ? topBarChildren : null
    }
  }

  let shade = @() {
    watch = isShadedW
    size = shadeSize
    pos = [0, -topH]
    rendObj = ROBJ_SOLID
    color = cssColors.shadeBackgroundColor
    opacity = isShadedW.get() ? 1.0 : 0.0
    transitions = [{ prop = AnimProp.opacity, duration = isShadedW.get() ? 0.3 : 0.1,
      easing = isShadedW.get() ? InQuad : OutQuad }]
  }

  let bottomSeparator = {
    size = [FLEX, 3 * dpPx]
    vplace = ALIGN_BOTTOM
    rendObj = ROBJ_SOLID
    color = cssColors.listboxSelOptionColor
  }
  let sideSeparator = {
    size = [dpPx, FLEX]
    pos = [barW, 0]
    rendObj = ROBJ_SOLID
    color = cssColors.separatorBlockColor
  }
  let hasPresetsPanelW = Computed(@() screen.get().hasPresetsPanel)
  let separator = @() { watch = hasPresetsPanelW, key = $"{owner}Separator",
    ...(hasPresetsPanelW.get() ? bottomSeparator : sideSeparator) }

  let row = {
    size = FLEX
    padding = [0, rowPad]
    flow = FLOW_VERTICAL
    children = [rowView, rowScrollBar]
  }

  return {
    size = [barW, rowH]
    function onAttach() {
      countryIdxW.subscribe(clearActivate)
      selectedIdW.subscribe(clearActivate)
      actionsW.subscribe(showActions)
      showActions(actionsW.get())
    }
    function onDetach() {
      countryIdxW.unsubscribe(clearActivate)
      selectedIdW.unsubscribe(clearActivate)
      clearActivate()
      actionsW.unsubscribe(showActions)
      showActions(null)
      let actions = screen.get().actions
      if (actions != null)
        closeActions(actions)
    }
    children = [
      slotbarBg
      separator
      topBar
      row
      shade
    ]
  }
}

return freeze({ mkMainSlotbar })

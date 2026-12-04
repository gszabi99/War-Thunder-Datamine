import "%scripts/controls/help/controlsHelpTabs.nut" as helpTabs
from "%scripts/user/playerCountry.nut" import profileCountrySq
from "%scripts/controls/hotas.nut" import hotasControlImagePath
from "%scripts/controls/controlsUtils.nut" import getControlsList
from "%scripts/controls/controlsConsts.nut" import CONTROL_TYPE
from "%scripts/dargScreenBridge.nut" import locText
from "types" import Table
from "%scripts/langUtils/language.nut" import getLanguageName
from "%scripts/controls/controlsVisual.nut" import getLocalizedControlName
from "%scripts/controls/controlsCompatibility.nut" import joystickGetCurSettings, getShortcuts
from "%sqStdLibs/helpers/u.nut" import search, isTMatrix
from "controls" import isXInputDevice
from "math" import ceil
from "string" import format
from "mission" import get_current_mission_name
from "guiMission" import get_meta_mission_info_by_name
from "%sqstd/datablock.nut" import blkFromPath
from "hudActionBarConst" import EII_BULLET
from "%globalScripts/inputDeviceConsts.nut" import *
from "%globalScripts/loc_helpers.nut" import locCtrlId
from "%scripts/dagui_library.nut" import *

let { g_mission_type } = require("%scripts/missions/missionType.nut")
let { g_hud_action_bar_type } = require("%scripts/hud/hudActionBarType.nut")
let gamepadIcons = require("%scripts/controls/gamepadIcons.nut")
let helpMarkup = require("%scripts/controls/help/controlsHelpMarkup.nut")
let shortcutsAxisListModule = require("%scripts/controls/shortcutsList/shortcutsAxis.nut")
let unitTypes = require("%scripts/unit/unitTypesList.nut")
let helpTypes = require("%scripts/controls/help/controlsHelpTypes.nut")

function buildActionbarItemView(item, actionBar) {
  let actionBarType = g_hud_action_bar_type.getByActionItem(item)
  let viewItem = {}

  viewItem.id                 <- item.id
  viewItem.selected           <- item?.selected ?? false
  viewItem.active             <- item?.active ?? false

  if (item.type == EII_BULLET)
    viewItem.icon <- item.icon
  else
    viewItem.icon <- actionBarType.getIcon(item, null,
      getAircraftByName(actionBar?.unitId ?? ""), actionBar?.hudUnitType ?? "")

  return viewItem
}


const REMAPPED_KEY_POSITIONS = { [0x10] = "Q", [0x11] = "W", [0x15] = "Y", [0x1E] = "A", [0x2C] = "Z" }

let HelpModel = class {
  visibleTabs = null
  titles = null
  curTabIdx = 0
  curSubTabIdx = 0
  missionType = null
  preset = null
  page = null
  pageUnitType = null
  pageUnitTag = null
  modifierSymbols = null

  kbdKeysRemapByLang = {
    German = { Y = "Z", Z = "Y" }
    French = { Q = "A", A = "Q", W = "Z", Z = "W" }
  }

  constructor(contentSet, missionType, preset) {
    this.missionType = missionType
    this.preset = preset
    this.visibleTabs = helpTabs.getTabs(contentSet)
    let preselectedTab = helpTabs.getPreferableType(contentSet)
    foreach (idx, group in this.visibleTabs)
      foreach (sIdx, subTab in group.list)
        if (subTab == preselectedTab) {
          this.curSubTabIdx = sIdx
          this.curTabIdx = idx
        }

    this.titles = this.visibleTabs.map(@(group) {
      title = locText(group.title)
      subTabs = group.list.len() > 1 ? group.list.map(@(t) locText(t.subTabName)) : []
    })
  }

  function getCurrentSubTab() {
    let list = this.visibleTabs?[this.curTabIdx].list
    let tab = list?[this.curSubTabIdx] ?? list?[0]
    let ctrlHelpCfgName = g_mission_type.getControlHelpName()

    if (tab?.name == "MISSION_OBJECTIVES" && ctrlHelpCfgName != null) {
      let helpCfg = helpTypes[ctrlHelpCfgName]
      let addCfg = { pageFillfuncName = null } 
      let fieldsToAddToMissionHelp = [
        "pageId", "actionBars", "linkLines", "defaultValues",
        "imagePattern", "hasImageByCountries", "customUpdateSheetFunc"
      ]

      foreach (fieldToAdd in fieldsToAddToMissionHelp) {
        let val = helpCfg?[fieldToAdd]
        if (val != null)
          addCfg[fieldToAdd] <- val
      }
      return tab.__merge(addCfg)
    }

    return tab
  }

  function select(action, idx) {
    if (action == "tab" && idx != this.curTabIdx && idx in this.visibleTabs) {
      this.curTabIdx = idx
      this.curSubTabIdx = 0
    }
    else if (action == "subTab" && idx != this.curSubTabIdx && idx in this.visibleTabs[this.curTabIdx].list)
      this.curSubTabIdx = idx
    else
      return false
    return true
  }

  function getView() {
    let tab = this.getCurrentSubTab()
    return { tabs = this.titles, curTabIdx = this.curTabIdx, curSubTabIdx = this.curSubTabIdx,
      page = tab != null ? this.buildPage(tab) : null }
  }

  function buildPage(tab) {
    this.pageUnitType = unitTypes.getByBit(tab?.pageUnitTypeBit)
    this.pageUnitTag = tab?.pageUnitTag
    this.page = { id = tab?.pageId, overrides = {}, links = tab?.linkLines.links, obstacles = tab?.linkLines.obstacles }

    let fill = tab?.pageFillfuncName == null ? null : this[tab.pageFillfuncName]
    if (fill != null)
      fill()
    else
      this.fillHelpPage(tab)
    tab?.customUpdateSheetFunc(this.page.overrides)
    return this.page.id != null ? this.page : null
  }

  function fillHelpPage(tab) {
    let basePresets = this.preset.getBasePresetNames()
    let haveIconsForControls = isXInputDevice() ||
      (search(basePresets, @(val) val == "keyboard" || val == "keyboard_shooter") != null)
    this.showDefaultControls(tab, haveIconsForControls)
    if ("moveControlsFrames" in tab)
      tab.moveControlsFrames(haveIconsForControls, this.page.overrides)

    local curCountry = profileCountrySq.get().slice(8)
    if ("hasImageByCountries" in tab)
      curCountry = isInArray(curCountry, tab.hasImageByCountries)
                     ? curCountry
                     : tab.defaultValues.country

    this.page.overrides.help_background_image <- { image = format((tab?.imagePattern ?? ""), curCountry) }
    this.fillActionBars(tab)
    this.updatePlatformControls()
  }

  function getModifierSymbol(id) {
    if (id in this.modifierSymbols)
      return this.modifierSymbols[id]

    let symbol = shortcutsAxisListModule[id]?.symbol
    this.modifierSymbols[id] <- symbol == null ? "" : colorize("axisSymbolColor", $"{loc(symbol)}{loc("ui/colon")}")
    return this.modifierSymbols[id]
  }

  function fillAllTexts() {
    let keyMap = this.kbdKeysRemapByLang?[getLanguageName()] ?? {}
    foreach (physicalKey, label in keyMap)
      this.page.overrides[physicalKey] <- { text = label }

    let scTextFull = []
    let tipTexts = {} 
    this.modifierSymbols = {}

    let shortcutsList = getControlsList(this.pageUnitType, this.pageUnitTag ? [this.pageUnitTag] : [])
      .filter(@(item) item.needShowInHelp)

    for (local i = 0; i < shortcutsList.len(); i++) {
      let item = shortcutsList[i]
      let name = (item instanceof Table) ? item.id : item
      let isAxis = item instanceof Table && item.type == CONTROL_TYPE.AXIS
      let isHeader = item instanceof Table && ("type" in item) && (item.type == CONTROL_TYPE.HEADER || item.type == CONTROL_TYPE.SECTION)
      let shortcutNames = []
      let axisModifierButtons = []
      local scText = ""

      if (isHeader) {
        scTextFull.append([colorize("activeTextColor", loc($"hotkeys/{name}"))])
      }
      else {
        if (isAxis) {
          foreach (axisSc in shortcutsAxisListModule.types) {
            if (axisSc.type == CONTROL_TYPE.AXIS_SHORTCUT) {
              axisModifierButtons.append(axisSc.id)
              if (axisSc.id == "")
                shortcutNames.append(name)
              else
                shortcutNames.append($"{name}_{axisSc.id}")
            }
          }
        }
        else
          shortcutNames.append(name)

        let shortcuts = getShortcuts(shortcutNames, this.preset)
        let btnList = {} 

        for (local sc = 0; sc < shortcuts.len(); sc++) {
          let text = this.getShortcutText(shortcuts[sc], btnList)
          if (text != "" && (!isAxis || axisModifierButtons[sc] != "")) 
            scText = "".concat(scText, scText != "" ? ";  " : "",
              isAxis ? this.getModifierSymbol(axisModifierButtons[sc]) : "", text)
        }

        scText = "".concat(loc($"{isAxis ? "controls/" : "hotkeys/"}{name}"), loc("ui/colon"), scText)

        foreach (btnName, isMain in btnList)
          if (btnName in tipTexts) {
            tipTexts[btnName].isMain = tipTexts[btnName].isMain || isMain
            if (isMain)
              tipTexts[btnName].text =  "\n".concat(scText, tipTexts[btnName].text)
            else
              tipTexts[btnName].text = "\n".concat(tipTexts[btnName].text, scText)
          }
          else
            tipTexts[btnName] <- { text = scText, isMain = isMain }

        scTextFull[scTextFull.len() - 1].append(scText)
      }
    }

    this.page.overrides.full_shortcuts_texts <- { columns = scTextFull.map(@(texts) "\n".join(texts, true)) }

    foreach (btnName, btn in tipTexts) {
      let id = btnName.replace(" ", "_")
      this.page.overrides[id] <- (this.page.overrides?[id] ?? {}).__merge({ tooltip = btn.text, mainKey = btn.isMain })
    }
  }

  function getShortcutText(shortcut, btnList) {
    let scText = []
    for (local i = 0; i < shortcut.len(); i++) {
      let sc = shortcut[i]
      if (!sc)
        continue

      let textArr = []
      for (local k = 0; k < sc.dev.len(); k++) {
        textArr.append(getLocalizedControlName(this.preset, sc.dev[k], sc.btn[k]))
        let position = sc.dev[k] == STD_KEYBOARD_DEVICE_ID ? REMAPPED_KEY_POSITIONS?[sc.btn[k]] : null
        local btnName = position ?? this.preset.getButtonName(sc.dev[k], sc.btn[k])
        if (btnName == "MWUp" || btnName == "MWDown")
          btnName = "MMB"
        if (btnName in btnList)
          btnList[btnName] = btnList[btnName] || (i == 0)
        else
          btnList[btnName] <- (i == 0)
      }
      if (textArr.len() > 0) {
        let text = " + ".join(textArr)
        scText.append($"<color=@hotkeyColor>{text}</color>")
      }
    }
    return ", ".join(scText)
  }

  function initGamepadPage() {
    this.updateGamepadIcons()
    this.updateGamepadTexts()
  }

  function updateGamepadIcons() {
    foreach (name, _val in gamepadIcons.fullIconsList)
      this.page.overrides[$"ctrl_img_{name}"] <- { image = gamepadIcons.getTexture(name) }
  }

  function updateGamepadTexts() {
    let forceButtons = (this.pageUnitType == unitTypes.AIRCRAFT) ? ["camx"] : (this.pageUnitType == unitTypes.TANK) ? ["ID_ACTION_BAR_ITEM_5"] : []
    let ignoreButtons = ["ID_CONTINUE_SETUP"]
    let ignoreAxis = ["camx", "camy"]
    let customLocalization = { ["camx"] = "controls/help/camx" }

    let curJoyParams = joystickGetCurSettings()
    let axisIds = [
      { id = "joy_axis_l", x = 0, y = 1 }
      { id = "joy_axis_r", x = 2, y = 3 }
    ]

    let joystickButtons = array(gamepadIcons.TOTAL_BUTTON_INDEXES, null)
    let joystickAxis = array(axisIds.len() * 2, null)

    let scList = getControlsList(this.pageUnitType, this.pageUnitTag ? [this.pageUnitTag] : [])

    let shortcutNames = scList.filter(function(sc) {
      if (sc.type == CONTROL_TYPE.SHORTCUT || sc.type == CONTROL_TYPE.AXIS_SHORTCUT)
        return ignoreButtons.findvalue(@(b) b == sc.id) == null || forceButtons.findvalue(@(b) b == sc.id) != null

      if (sc.type == CONTROL_TYPE.AXIS) {
        if (forceButtons.findvalue(@(b) b == sc.id) != null)
          return true 
        if (ignoreAxis.findvalue(@(b) b == sc.id) != null)
          return false

        let axisId = curJoyParams.getAxis(sc.axisIndex).axisId
        if (axisId != -1 && axisId < joystickAxis.len()) {
          joystickAxis[axisId] = joystickAxis[axisId] ?? []
          joystickAxis[axisId].append(sc.id)
        }
      }

      return false
    }).map(@(sc) sc.id)

    let shortcuts = getShortcuts(shortcutNames, this.preset)
    foreach (i, item in shortcuts) {
      if (item.len() == 0)
        continue

      foreach (_itemIdx, itemButton in item) {
        if (itemButton.dev.len() > 1) 
          continue

        foreach (idx, devId in itemButton.dev)
          if (devId == JOYSTICK_DEVICE_0_ID) {
            let btnId = itemButton.btn[idx]
            if (!(btnId in joystickButtons))
              continue

            joystickButtons[btnId] = joystickButtons[btnId] ?? []
            joystickButtons[btnId].append(shortcutNames[i])
          }
      }
    }

    let bullet =$"-{nbsp}"
    foreach (btnId, actions in joystickButtons) {
      let idSuffix = gamepadIcons.getButtonNameByIdx(btnId)
      if (idSuffix == "")
        continue

      local title = ""
      local tooltip = ""

      if (actions) {
        local titlesCount = 0
        const sliceBtn = "button"
        const sliceDirpad = "dirpad"
        let slicedSuffix = idSuffix.slice(0, 6)
        local maxActionsInTitle = 2
        if (slicedSuffix == sliceBtn || slicedSuffix == sliceDirpad)
          maxActionsInTitle = 1

        for (local a = 0; a < actions.len(); a++) {
          let actionId = actions[a]

          local shText = loc($"hotkeys/{actionId}")
          if (customLocalization?[actionId])
            shText = loc(customLocalization[actionId])

          if (titlesCount < maxActionsInTitle) {
            title = "".concat(title, title.len() ? $"{loc("ui/semicolon")}\n" : "", shText)
            titlesCount++
          }

          tooltip = "".concat(tooltip, tooltip.len() ? "\n" : "", bullet, shText)
        }
      }
      title = title.len() ? title : "---"
      tooltip = tooltip.len() ? tooltip : loc("controls/unmapped")
      tooltip = "".concat(loc("controls/help/press"), loc("ui/colon"), "\n", tooltip)
      this.page.overrides[$"joy_{idSuffix}"] <- { text = title, tooltip }
    }

    foreach (axis in axisIds) {
      let actionsX = (axis.x < joystickAxis.len() && joystickAxis[axis.x]) ? joystickAxis[axis.x] : []
      let actionsY = (axis.y < joystickAxis.len() && joystickAxis[axis.y]) ? joystickAxis[axis.y] : []

      let actionIdX = actionsX.len() ? actionsX[0] : null
      let isIgnoredX = actionIdX && isInArray(actionIdX, ignoreAxis)
      let titleX = (actionIdX && !isIgnoredX) ? loc($"controls/{actionIdX}") : "---"

      let actionIdY = actionsY.len() ? actionsY[0] : null
      let isIgnoredY = actionIdY && isInArray(actionIdY, ignoreAxis)
      let titleY = (actionIdY && !isIgnoredY) ? loc($"controls/{actionIdY}") : "---"

      local tooltipX = ""
      for (local a = 0; a < actionsX.len(); a++)
        tooltipX = "".concat(tooltipX, tooltipX.len() ? "\n" : "", bullet, loc($"controls/{actionsX[a]}"))
      tooltipX = tooltipX.len() ? tooltipX : loc("controls/unmapped")
      tooltipX = "".concat(loc("controls/help/mouse_aim_x"), loc("ui/colon"), "\n", tooltipX)

      local tooltipY = ""
      for (local a = 0; a < actionsY.len(); a++)
        tooltipY = "".concat(tooltipY, tooltipY.len() ? "\n" : "", bullet, loc($"controls/{actionsY[a]}"))
      tooltipY = tooltipY.len() ? tooltipY : loc("controls/unmapped")
      tooltipY = "".concat(loc("controls/help/mouse_aim_y"), loc("ui/colon"), "\n", tooltipY)

      this.page.overrides[axis.id] <- { text = $"{titleX} + {titleY}", tooltip = "\n\n".concat(tooltipX, tooltipY) }
    }

    let shareTitle = locCtrlId(helpMarkup.btnBackLocId)
    this.page.overrides.joy_btn_share <- { text = shareTitle,
      tooltip = "".concat(loc("controls/help/press"), loc("ui/colon"), "\n", shareTitle) }

    let mouse_aim_x = (this.pageUnitType == unitTypes.AIRCRAFT) ? "controls/mouse_aim_x" : "controls/gm_mouse_aim_x"
    let mouse_aim_y = (this.pageUnitType == unitTypes.AIRCRAFT) ? "controls/mouse_aim_y" : "controls/gm_mouse_aim_y"
    let titleX = loc(mouse_aim_x)
    let titleY = loc(mouse_aim_y)
    let tooltipX = "".concat(loc("controls/help/mouse_aim_x"), loc("ui/colon"), "\n", loc(mouse_aim_x))
    let tooltipY = "".concat(loc("controls/help/mouse_aim_y"), loc("ui/colon"), "\n", loc(mouse_aim_y))
    this.page.overrides.joy_mouse <- { text = $"{titleX} + {titleY}", tooltip = "\n\n".concat(tooltipX, tooltipY) }
  }

  function showDefaultControls(tab, isDefaultControls) {
    let frameForHideIds = (tab?.defaultControlsIds ?? [])
    foreach (item in frameForHideIds)
      if ("frameId" in item)
        this.page.overrides[item.frameId] <- { hidden = !isDefaultControls }

    let frame = { hidden = isDefaultControls }
    this.page.overrides.not_default_controls_frame <- frame
    if (isDefaultControls)
      return

    frame.rows <- frameForHideIds.filter(@(item) item?.shortcut != null).map(@(item) {
      text = loc($"controls/help/{item.shortcut}_0")
      shortcutId = item.shortcut
    })
  }

  function updatePlatformControls() {
    let isGamepadPreset = isXInputDevice()
    foreach (id, isShow in {
      controller_switching_ammo = isGamepadPreset
      keyboard_switching_ammo = !isGamepadPreset
      controller_smoke_screen_label = isGamepadPreset
      smoke_screen_label = !isGamepadPreset
      controller_medicalkit_label = isGamepadPreset
      medicalkit_label = !isGamepadPreset
      controller_voice_msg_label = isGamepadPreset
      voice_msg_label = !isGamepadPreset
    })
      this.page.overrides[id] <- { hidden = !isShow }
  }

  function fillMissionObjectivesTexts() {
    let misHelpPageId = this.missionType?.helpPageId ?? g_mission_type.getHelpPageIdForCurrentMission()
    if (misHelpPageId == null)
      return

    this.page.id = misHelpPageId

    local altitudeBottom = 0
    local altitudeTop = 0
    let misInfoBlk = get_meta_mission_info_by_name(get_current_mission_name())
    let misBlk = misInfoBlk?.mis_file ? blkFromPath(misInfoBlk.mis_file) : null
    let areasBlk = misBlk?.areas
    if (areasBlk) {
      for (local i = 0; i < areasBlk.blockCount(); i++) {
        let block = areasBlk.getBlock(i)
        if (block && block.type == "Cylinder" && isTMatrix(block.tm)) {
          altitudeBottom = ceil(block.tm[3].y)
          altitudeTop = ceil(block.tm[1].y + block.tm[3].y)
          break
        }
      }
    }

    if (altitudeBottom && altitudeTop)
      this.page.overrides.air_capture_zone_desc <- { text = " ".concat(
        loc("hints/tutorial_newbie/air_domination/air_capture_zone"),
        loc("hints/tutorial_newbie/air_domination/air_capture_zone/altitudes", {
          altitudeBottom = colorize("userlogColoredText", altitudeBottom),
          altitudeTop = colorize("userlogColoredText", altitudeTop)
        })
      ) }
  }

  function fillHotas4Image() {
    this.page.overrides.image <- { image = hotasControlImagePath }
  }

  function fillActionBars(tab) {
    foreach (actionBar in (tab?.actionBars ?? [])) {
      let actionBarItems = actionBar?.items ?? []
      if (actionBarItems.len() == 0)
        continue

      this.page.overrides[actionBar.nest] <- { items = actionBarItems.map(@(item) buildActionbarItemView(item, actionBar)) }
    }
  }
}

return HelpModel

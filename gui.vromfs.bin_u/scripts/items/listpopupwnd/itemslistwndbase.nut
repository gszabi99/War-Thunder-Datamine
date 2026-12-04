from "dagor.workcycle" import defer
import "%sqstd/math.nut" as stdMath
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/sqDagui/daguiUtil.nut" import setPopupMenuPosAndAlign, move_mouse_on_child_by_value, move_mouse_on_obj
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/dagui_library.nut" import *


let ItemsListWndBase = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneTplName = "%gui/items/universalSpareApplyWnd.tpl"

  itemsList = null
  alignObj = null
  align = ALIGN.BOTTOM

  curItem = null
  showAmount = true

  function getSceneTplView() {
    let showAmount = this.showAmount
    return {
      items = handyman.renderCached("%gui/items/item.tpl", {
        items = this.itemsList.map(@(i) i.getViewData({ showAmount }))
      })
      columns = stdMath.calc_golden_ratio_columns(this.itemsList.len())

      align = this.align
      position = "50%pw-50%w, 50%ph-50%h"
      hasPopupMenuArrow = checkObj(this.alignObj)
    }
  }

  function initScreen() {
    this.setCurItem(this.itemsList[0])
    this.updateWndAlign()
    let curScene= this.scene
    defer(@() defer(function() {
      if (curScene.isValid())
        move_mouse_on_child_by_value(curScene.findObject("items_list"))
    }))

    if (this.itemsList.findindex(@(i) i.hasTimer()) != null)
      this.scene.findObject("update_timer")?.setUserData(this)
  }

  function updateWndAlign() {
    if (checkObj(this.alignObj))
      this.align = setPopupMenuPosAndAlign(this.alignObj, this.align, this.scene.findObject("frame_obj"))
  }

  function setCurItem(item) {
    this.curItem = item
    this.scene.findObject("header_text").setValue(this.curItem.getName())
    this.scene.findObject("buttonActivate").enable(!this.curItem.isExpired())
  }

  function onTimer(_obj, _dt) {
    let listObj = this.scene.findObject("items_list")
    if (!listObj?.isValid())
      return

    for (local i = 0; i < this.itemsList.len(); ++i) {
      let item = this.itemsList[i]
      if (!item.hasTimer())
        continue

      let itemObj = listObj.getChild(i)
      let timeTxtObj = itemObj.findObject("expire_time")
      timeTxtObj.setValue(item.getTimeLeftText())
    }

    this.scene.findObject("buttonActivate").enable(!this.curItem.isExpired())
  }

  function onItemSelect(obj) {
    let value = obj.getValue()
    if (value in this.itemsList)
      this.setCurItem(this.itemsList[value])
  }

  function onActivate() {}
  function onButtonMax() {}

  function afterModalDestroy() {
    move_mouse_on_obj(this.alignObj)
  }
}

register_gui_handler("ItemsListWndBase", ItemsListWndBase)

return freeze({
  ItemsListWndBase
})
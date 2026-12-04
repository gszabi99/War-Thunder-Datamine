from "eventbus" import eventbus_subscribe
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener, removeEventListenersByEnv
from "%scripts/sqDagui/framework/msgBox.nut" import is_active_msg_box_in_scene
from "%scripts/dagui_library.nut" import *





function mkDargDialogBridge(actionEvent, setField, getFocusSeq, actions, ungated = {}) {
  local current = null

  function open(dialog) {
    current?.goBack()
    current = dialog
    add_event_listener("MsgBoxCreated", @(_) setField("hasMsgBox", true), dialog)
    
    function onMsgBoxDestroy(_) {
      let hasMsgBox = is_active_msg_box_in_scene(get_cur_gui_scene())
      setField("hasMsgBox", hasMsgBox)
      if (!hasMsgBox)
        setField("focusSeq", getFocusSeq() + 1)
    }
    add_event_listener("ModalWndDestroy", onMsgBoxDestroy, dialog)
  }

  function release(dialog) {
    if (current != dialog)
      return false
    current = null
    removeEventListenersByEnv("MsgBoxCreated", dialog)
    removeEventListenersByEnv("ModalWndDestroy", dialog)
    return true
  }

  
  eventbus_subscribe(actionEvent, function(p) {
    if (current != null && (p.action in ungated || !(get_cur_gui_scene()?.hasModalObject() ?? false)))
      actions?[p.action](current, p)
  })

  return { open, release, isCurrent = @(dialog) current == dialog }
}

return mkDargDialogBridge

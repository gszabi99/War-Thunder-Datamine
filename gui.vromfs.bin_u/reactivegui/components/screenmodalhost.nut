

from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow

function mkScreenModalHost(key, isOpenW, mkModal, onScreenGone) {
  let show = @(isOpen) isOpen ? addModalWindow(mkModal().__merge({ key })) : removeModalWindow(key)
  return {
    size = 0
    function onAttach() {
      isOpenW.subscribe(show)
      show(isOpenW.get())
    }
    function onDetach() {
      isOpenW.unsubscribe(show)
      removeModalWindow(key)
      if (isOpenW.get())
        onScreenGone()
    }
  }
}

return mkScreenModalHost

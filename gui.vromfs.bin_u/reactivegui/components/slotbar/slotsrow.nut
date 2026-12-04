



from "%rGui/globals/ui_library.nut" import *

function mkSlotsRow(p) {
  let { key, viewW, cellW, rowHW, contentWW, selectedIdxW, content, topRoom = 0 } = p
  let onRowDetach = p?.onDetach
  let rowOffset = Watched(0)
  let maxOffset = @() max(0, contentWW.get() - viewW)
  function setOffset(offset) {
    rowOffset.set(clamp(offset, 0, maxOffset()))
    
    gui_scene.requestHoverUpdate()
  }
  let showIdx = @(idx) idx == null ? null : setOffset(clamp(rowOffset.get(), (idx + 1) * cellW - viewW, idx * cellW))
  let clampOffset = @(_) rowOffset.get() > maxOffset() ? setOffset(rowOffset.get()) : null
  
  let rowXmb = XmbContainer({ isViewport = true })

  let rowView = @() {
    watch = [rowHW, rowOffset]
    size = [viewW, rowHW.get()]
    function onAttach() {
      selectedIdxW.subscribe(showIdx)
      contentWW.subscribe(clampOffset)
      showIdx(selectedIdxW.get())
    }
    function onDetach() {
      selectedIdxW.unsubscribe(showIdx)
      contentWW.unsubscribe(clampOffset)
      rowOffset.set(0)
      onRowDetach?()
    }
    children = {
      key
      pos = [0, -topRoom]
      size = [viewW, rowHW.get() + topRoom]
      clipChildren = true
      behavior = Behaviors.WheelScroll
      onWheelScroll = @(delta) delta == 0 ? null : setOffset(rowOffset.get() + (delta > 0 ? -cellW : cellW))
      children = {
        pos = [-rowOffset.get(), topRoom]
        xmbNode = rowXmb
        children = content
      }
    }
  }

  return { rowView, rowOffset, setOffset, maxOffset, showIdx }
}

return freeze({ mkSlotsRow })

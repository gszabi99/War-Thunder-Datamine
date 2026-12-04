from "%rGui/utils/cacheDasScriptForView.nut" import getDasScriptByPath
from "%rGui/globals/ui_library.nut" import *


let getProps = @(props) type(props) == "function" ? props() : props

function createScriptComponent(scriptPath, props = {}) {
  return @(width, height) {
    size = [width, height]
    rendObj = ROBJ_DAS_CANVAS
    script = getDasScriptByPath(scriptPath)
    drawFunc = "render"
    setupFunc = "setup"
  }.__update(getProps(props))
}

function createScriptComponentWithPos(scriptPath, props = {}) {
  return @(pos, size) {
    pos = [pos[0], pos[1]]
    size = [size[0], size[1]]
    rendObj = ROBJ_DAS_CANVAS
    script = getDasScriptByPath(scriptPath)
    drawFunc = "render"
    setupFunc = "setup"
  }.__update(getProps(props))
}

return freeze({
  createScriptComponent,
  createScriptComponentWithPos
})

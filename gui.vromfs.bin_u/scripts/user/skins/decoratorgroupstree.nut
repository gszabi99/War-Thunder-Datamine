from "%scripts/dargScreenBridge.nut" import locText

let isGroupItem = @(id) id.indexof("/") == null
let getGroupId = @(id) id.split("/")?[0] ?? ""

function getTreeSelection(treeData, itemId, allowGroupSelection = false) {
  let isElementVisible = @(elementId) treeData.findindex(@(v) v.id == elementId && !v.hidden) != null
  let findGroupIndex = @(group) treeData.findindex(@(v) v.id == group && !v.hidden)
  let findFirstVisibleCategoryIndexInGroup = @(group)
    treeData.findindex(@(v) getGroupId(v.id) == group && !isGroupItem(v.id) && !v.hidden)
  let hasNoGroups = @(groupId) treeData.findvalue(@(v) v.id == groupId)?.isNoGroups ?? false

  let [ group = "", category = "" ] = itemId.split("/")
  if (group == "" || !isElementVisible(group)) {
    let openedGroup = treeData.findvalue(@(v) isGroupItem(v.id) && !v.hidden)?.id
    let index = (allowGroupSelection || hasNoGroups(openedGroup)) ? findGroupIndex(openedGroup)
      : findFirstVisibleCategoryIndexInGroup(openedGroup)
    return { openedGroup, index }
  }

  if (category == "" || !isElementVisible($"{group}/{category}")) {
    let index = (allowGroupSelection || hasNoGroups(group)) ? findGroupIndex(group) : findFirstVisibleCategoryIndexInGroup(group)
    return { openedGroup = group, index }
  }

  let index = treeData.findindex(@(v) v.id == $"{group}/{category}")
  return { openedGroup = group, index }
}

function getTreeRows(tree, openedGroup) {
  return tree.filter(@(r) !r.hidden && (isGroupItem(r.id) || getGroupId(r.id) == openedGroup))
    .map(@(r) { id = r.id, text = r?.text ?? locText(r.itemText), isTop = isGroupItem(r.id),
      isCollapsable = isGroupItem(r.id) && !(r?.isNoGroups ?? false), isCollapsed = r.id != openedGroup,
      unseen = r?.unseen ?? false })
}

return freeze({ getTreeSelection, getTreeRows })

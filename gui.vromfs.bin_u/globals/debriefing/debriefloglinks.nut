const OPEN_LINK = "<link="
const CLOSE_LINK = "</link>"

function findLinkAttributeEnd(text, start) {
  local depth = 0
  for (local i = start; i < text.len(); i++) {
    if (text[i] == '<')
      depth++
    else if (text[i] == '>') {
      if (depth == 0)
        return i
      depth--
    }
  }
  return null
}

function trackColors(text, colors) {
  local offset = 0
  while (true) {
    let start = text.indexof("<", offset)
    let end = start == null ? null : text.indexof(">", start + 1)
    if (end == null)
      return
    let tag = text.slice(start, end + 1)
    let lower = tag.tolower()
    if (lower.startswith("<color="))
      colors.append(tag)
    else if (lower == "</color>" && colors.len() > 0)
      colors.pop()
    offset = end + 1
  }
}

function splitLogLinks(text) {
  let result = []
  let links = []
  let colors = []
  foreach (line in text.split("\n")) {
    let lower = line.tolower()
    local offset = 0
    while (offset < line.len()) {
      let start = lower.indexof(OPEN_LINK, offset)
      let prefix = line.slice(offset, start ?? line.len())
      result.append(prefix)
      trackColors(prefix, colors)
      if (start == null)
        break
      let attrStart = start + OPEN_LINK.len()
      let attrEnd = findLinkAttributeEnd(line, attrStart)
      if (attrEnd == null) {
        if (!lower.slice(attrStart).startswith("bl_")) {
          result.append(line.slice(start))
          trackColors(line.slice(attrStart), colors)
        }
        break
      }
      let end = lower.indexof(CLOSE_LINK, attrEnd + 1)
      if (end == null) {
        let tail = line.slice(attrEnd + 1)
        result.append(tail)
        trackColors(tail, colors)
        break
      }

      let token = line.slice(attrStart, attrEnd)
      let label = line.slice(attrEnd + 1, end)
      if (token.startswith("PL_") && token.len() > 3 && label != "") {
        let key = $"debrLink{links.len()}"
        links.append({ key, token, label, playerName = token.slice(3), color = colors.len() > 0 ? colors.top() : null })
        result.append($"<{key}/>")
      }
      else
        result.append(label)
      offset = end + CLOSE_LINK.len()
    }
    result.append("\n")
  }
  if (result.len() > 0)
    result.pop()
  return { text = "".join(result), links }
}

return freeze({ splitLogLinks })

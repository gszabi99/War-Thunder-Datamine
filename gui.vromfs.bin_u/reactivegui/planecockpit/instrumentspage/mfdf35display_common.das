module mfdF35Display_common
require darg
require FlightModelWrap
require HeroManager
require Unit

def is_f35_page_hidden(rdata : ElemRenderData& const) : bool
  let fmw = get_watched_hero() |> as_fmw()
  if fmw == null || fmw.cockpit == null
    return false
  let center = rdata.pos + rdata.size * 0.5
  for index in range(*fmw.cockpit |> getMfdDisplayCount())
    if !(*fmw.cockpit |> isMfdDisplayHidden(index))
      continue
    let rect = *fmw.cockpit |> getMfdDisplayRect(index)
    if (center.x >= rect.x && center.x < rect.x + rect.z &&
        center.y >= rect.y && center.y < rect.y + rect.w)
      return true
  return false

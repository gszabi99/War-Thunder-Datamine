hint {
  behaviour:t='Timer'
  hintStyle:t='<<style>>'

  <<#rows>>
  hintRow {
    <<#isWrapInRowAllowed>>
    width:t='p.p.w'
    flow:t='h-flow'
    <</isWrapInRowAllowed>>
    flow-align:t='<<flowAlign>>'
    <<#slices>>
    <<#shortcut>>
    <<@shortcut>>
    <</shortcut>>
    <<#image>>
    img {
      <<#sizeStyle>>sizeStyle:t='<<sizeStyle>>'<</sizeStyle>>
      pos:t='0, @hintRowCenterOffsetY - 50%h'
      position:t='relative'
      background-image:t='<<image>>'
      background-repeat:t='aspect-ratio'
      <<#color>>style:t='background-color:<<color>>;'<</color>>
    }
    <</image>>
    <<#text>>
    textareaNoTab {
      text:t='<<textValue>>'
    }
    <</text>>
    <</slices>>
  }
  <</rows>>
}

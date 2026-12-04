weaponry_item {
  id:t='<<id>>'
  height:t='<<sizeMultiplier>>@modItemHeight'
  width:t='(<<itemWidth>>*<<sizeMultiplier>>)@modItemWidth'
  left:t='(<<posX>> + 0.5 * <<itemWidth>>) * <<sizeMultiplier>>@modCellWidth - 0.5w'
  top:t='(<<posY>> + 0.5) * <<sizeMultiplier>>@modCellHeight - 0.5h'
  position:t='absolute'
  <<#isBundle>>
  isBundle='yes'
  <</isBundle>>
  flow:t='vertical'
  total-input-transparent:t='yes'
  css-hier-invalidate:t='yes'
  equipped:t='<<optEquipped>>'
  status:t= '<<optStatus>>'
  <<#wideItemWithSlider>>wideItemWithSlider:t='yes'<</wideItemWithSlider>>
  <<#isTooltipByHold>>
  tooltipId:t='<<tooltipId>>'
  tooltip:t=''
  on_unhover:t='onModUnhover'
  <</isTooltipByHold>>

  tdiv {
    id:t='modItem_discount'
    pos:t='pw-w, -1@discountBoxDownHeight + 10@sf/@pf'
    position:t='absolute'
    <<^isShowDiscount>>
    display:t='hide'
    <</isShowDiscount>>
    discount{
      id:t='discount'
      type:t='weaponryItem'
      tooltip:t='<<discountTooltip>>'
      text:t='<<discountText>>'
    }
  }
  weaponBody {
    id:t='centralBlock'
    holderId:t='<<id>>'
    size:t='pw, ph'
    pos:t='50%pw-50%w, 0'
    position:t='absolute'
    behaviour:t='button'
    on_click:t='onModItemClick'
    on_dbl_click:t = 'onModItemDblClick'

    <<#isTooltipByHold>>
    tooltipId:t='<<tooltipId>>'
    on_pushed:t='gcb.delayedTooltipPush'
    on_hold_start:t='gcb.delayedTooltipHoldStart'
    on_hold_stop:t='gcb.delayedTooltipHoldStop'
    on_hover:t='gcb.delayedTooltipHover'
    on_unhover:t='gcb.delayedTooltipHover'
    <</isTooltipByHold>>

    <<#wideItemWithSlider>>
    behaviour:t='wrapBroadcast'
    horizontalByShifts:t='yes'
    on_wrap_right:t='onModIncreaseBullets'
    on_wrap_left:t='onModDecreaseBullets'
    <</wideItemWithSlider>>

    topLine {}
    wallpaper {
      size:t='pw, ph'
      position:t='absolute'
      css-hier-invalidate:t='yes'
      pattern {}
    }

    <<#isTooltipOnIcon>>
    <<^isTooltipByHold>>
    tdiv {
      size:t='1@modItemHeight, 1@modItemHeight'
      position:t='absolute'
      input-transparent:t='yes'
      title:t='$tooltipObj'
      tooltip-float:t='horizontal'
      tooltipObj {
        id:t='tooltip_<<id>>'
        tooltipId:t='<<tooltipId>>'
        on_tooltip_open:t='onGenericTooltipOpen'
        on_tooltip_close:t='onTooltipObjClose'
        display:t='hide'
      }
    }
    <</isTooltipByHold>>
    <</isTooltipOnIcon>>
    include "%gui/weaponry/weaponIcon.tpl"
    <<^hideWink>>
    itemWinkBlock { buttonWink { _transp-timer:t='0' } }
    <</hideWink>>
    hoverHighlight {}

    img {
      id:t='status_icon'
      size:t='0.75@newWidgetIconHeight, 0.75@newWidgetIconHeight'
      pos:t='1@weaponIconPadding, 1@weaponIconPadding'
      position:t='absolute'
      background-image:t='<<statusIconImg>>'
      background-svg-size:t='0.75@newWidgetIconHeight, 0.75@newWidgetIconHeight'
    }

    tdiv {
      size:t='fw, ph'
      pos:t='0,50%ph-50%h'
      position:t='relative'
      padding:t='1@dp, 2@dp'
      flow:t='vertical'
      css-hier-invalidate:t='yes'

      tdiv {
        size:t='pw, fh'
        max-height:t='2ph/3'
        css-hier-invalidate:t='yes'
        tdiv {
          width:t='fw'
          height:t='ph'
          css-hier-invalidate:t='yes'
          unseenShellMark {
            id:t='unseen_shell_mark'
            display:t='hide'
          }
          textareaNoTab {
            id:t='name'
            <<#hideNameTextAndCenterIcon>>
              display:t='hide'
            <</hideNameTextAndCenterIcon>>
            max-width:t='pw'
            height:t='ph'
            smallFont:t='yes'
            pare-text:t='yes'
            position:t='relative'
            text:t='<<nameText>>'
          }
          bestShellMark {
            id:t='best_shell_mark'
            display:t='hide'
          }
        }

        <<#wideItemWithSlider>>
        textareaNoTab {
          id:t='price'
          smallFont:t='yes'
          text:t='<<priceText>>'
          hideEmptyText:t='yes'
          padding-right:t='3@sf/@pf'
          <<^isShowPrice>>display:t='hide'<</isShowPrice>>
        }
        tdiv{
          id:t='modItem_statusBlock'
          pos:t='0,0'
          position:t='relative'
          css-hier-invalidate:t='yes'
          <<#hideStatus>>display:t='hide'<</hideStatus>>
          statusImg {
            id:t='status_image'
            holderId:t='<<id>>'
            size:t='1@modStatusHeight, 1@modStatusHeight'
            pos:t='0,0'
            position:t='relative'
            behaviour:t='button'
            on_click:t='onModCheckboxClick'
            <<^isShowStatusImg>>display:t='hide'<</isShowStatusImg>>
          }
        }
        <</wideItemWithSlider>>

        <<#additionalWeaponrName>>
        textareaNoTab {
          id:t='additionalWeaponrName'
          width:t='fw'
          height:t='ph'
          smallFont:t='yes'
          pare-text:t='yes'
          position:t='relative'
          text-align:t='right'
          text:t='<<additionalWeaponrName>>'
        }
        <</additionalWeaponrName>>
      }
      tdiv {
        id:t='bullets_amount_choice_block'
        width:t='pw'
        padding-bottom:t='1@dp'
        flow:t='vertical'
        css-hier-invalidate:t='yes'
        <<#hideBulletsChoiceBlock>>
        display:t='hide'
        enable:t='no'
        <</hideBulletsChoiceBlock>>

        textAreaCentered {
          id:t='bulletsCountText'
          pos:t='50%pw-50%w, 0'
          position:t='relative'
          tinyFont:t='yes'
          text:t='<<bulletsCountText>>'
        }
        textareaNoTab {
          id:t='ammoCountText'
          pos:t='pw-w, 0'
          position:t='relative'
          smallFont:t='yes'
          display:t='hide'
          text:t=''
        }

        tdiv {
          width:t='pw'
          padding:t='1@dp, 0'
          css-hier-invalidate:t='yes'

          <<#needSliderButtons>>
          Button_text {
            id:t='buttonDec'
            holderId:t='<<id>>'
            pos:t='0, 50%ph - 50%h'
            position:t='relative'
            class:t='sliderValueButton'
            type:t='weaponryAmount'
            text:t='-'
            skip-navigation:t='yes'
            tooltip:t='#unit/bulletsDecrease'
            btnName:t='LB'
            bulletsLimit:t='<<decBulletsLimit>>'
            on_click:t='onModDecreaseBullets'

            ButtonImg{}
          }
          <</needSliderButtons>>

          invisSlider {
            id:t='invisBulletsSlider'
            size:t='fw, 2@scrn_tgt/100.0'
            margin:t='0.5@sliderThumbWidth, 0'
            pos:t='0, 50%ph-50%h'
            position:t='relative'
            value:t='<<invSliderValue>>'
            min:t='0'
            max:t='<<invSliderMax>>'
            on_change_value:t='onModChangeBulletsSlider'
            groupIdx:t = '<<sliderGroupIdx>>'
            horizontalByShifts:t='yes'
            skip-navigation:t='yes'

            ammoTrackMarks {
              id:t='ammo_track_marks'
              display:t='hide'
              ammoTrackZone {
                id:t='ammo_slow_zone'
                type:t='slow'
                pattern { type:t='dark_diag_lines' }
              }
            }

            expProgress {
              id:t='bulletsSlider'
              width:t='pw'
              pos:t='50%pw-50%w, 50%ph-50%h'
              position:t="absolute"
              <<#sliderProgressType>>
              type:t='<<sliderProgressType>>'
              <</sliderProgressType>>
              <<^sliderProgressType>>
              type:t='new'
              <</sliderProgressType>>
              value:t='<<sliderValue>>'
              max:t='<<sliderMax>>'
            }

            ammoTrackTicks {
              id:t='ammo_track_ticks'
              display:t='hide'
              ammoTrackZone { id:t='ammo_red_zone'; type:t='red' }
              ammoTrackTick { id:t='ammo_slow_tick'; type:t='slow' }
              ammoTrackTick { id:t='ammo_red_tick'; type:t='red' }
            }

            sliderButton {
              type:t='various'
              id:t='slider_button'
              <<^needSliderButtons>>
              display:t='hide'
              <</needSliderButtons>>
            }
          }

          <<#needSliderButtons>>
          Button_text {
            id:t='buttonInc'
            holderId:t='<<id>>'
            pos:t='0, 50%ph - 50%h'
            position:t='relative'
            class:t='sliderValueButton'
            type:t='weaponryAmount'
            text:t='+'
            tooltip:t='#unit/bulletsIncrease'
            btnName:t='RB'
            skip-navigation:t='yes'
            bulletsLimit:t='<<incBulletsLimit>>'
            on_click:t='onModIncreaseBullets'

            ButtonImg{}
          }
          <</needSliderButtons>>
        }
      }
      tdiv{
        pos:t='pw-w-1@dp, ph-h-2@dp'
        position:t='absolute'
        max-width:t='pw'
        css-hier-invalidate:t='yes'
        tdiv {
          id:t='mod_research_block'
          width:t='p.p.w - 4@dp'
          pos:t='pw-w-1@dp, ph-h-3@dp'
          position:t='relative'
          flow:t='vertical'
          <<#hideProgressBlock>>display:t='hide'<</hideProgressBlock>>

          textareaNoTab {
            id:t='mod_research_text'
            pos:t='0.5pw - 0.5w, 0'
            position:t='relative'
            tinyFont:t='yes'
            text:t=''
          }
          tdiv {
            width:t='pw'

            modResearchProgress {
              id:t='mod_research_progress'
              value:t='<<researchProgress>>'
              type:t='<<progressType>>'
              paused:t='<<progressPaused>>'
            }
            modResearchProgress {
              id:t='mod_research_progress_old'
              type:t='old'
              position:t='absolute'
              value:t='<<oldResearchProgress>>'
              paused:t='<<progressPaused>>'
              <<#isShowOldResearchProgress>>display:t='hide'<</isShowOldResearchProgress>>
            }
          }
        }
        <<^wideItemWithSlider>>
        textareaNoTab {
          id:t='price'
          smallFont:t='yes'
          text:t='<<priceText>>'
          pos:t='0, ph-h'
          position:t='relative'
          hideEmptyText:t='yes'
          padding-right:t='3@sf/@pf'
          <<^isShowPrice>>display:t='hide'<</isShowPrice>>
        }
        tdiv{
          id:t='modItem_statusBlock'
          pos:t='0,0'
          position:t='relative'
          css-hier-invalidate:t='yes'
          <<#hideStatus>>
          display:t='hide'
          <</hideStatus>>
          statusImg {
            id:t='status_image'
            holderId:t='<<id>>'
            size:t='1@modStatusHeight, 1@modStatusHeight'
            pos:t='0,0'
            position:t='relative'
            behaviour:t='button'
            on_click:t='onModCheckboxClick'
            skip-navigation:t='yes'
            <<^isShowStatusImg>>
            display:t='hide'
            <</isShowStatusImg>>
          }
          RadioButton {
            id:t='status_radio'
            <<#hideStatusRadio>>
            display:t='hide'
            <</hideStatusRadio>>
            RadioButtonImg {
              holderId:t='<<id>>'
              on_click:t='onModCheckboxClick'
            }
          }
        }
        <</wideItemWithSlider>>
      }
    }

    <<#additionalWeaponryIcon>>
    tdiv {
      id:t='modItem_additionalWeaponryIcon'
      include "%gui/weaponry/weaponIcon.tpl"
    }
    <</additionalWeaponryIcon>>

    tdiv{
      id:t='modItem_visualHasMenu'
      size:t='19@sf/@pf, 10@sf/@pf'
      position:t='absolute'
      pos:t='0.5pw - 0.5w, ph'
      <<#hideVisualHasMenu>>display:t='hide'<</hideVisualHasMenu>>

      background-repeat:t='expand'
      background-position:t='0, 0'
      background-image:t='#ui/gameuiskin#drop_menu_arrow_bg.svg'
      background-svg-size:t='19@sf/@pf, 10@sf/@pf'
      background-color:t='@dropMenuArrowColor'
    }

    changeShellHint {
      id:t='change_shell_hint'
      hasMenu:t='no'
      textareaNoTab {
        pos:t='0.5pw-0.5w, 0.5ph-0.5h'
        position:t='relative'
        smallFont:t='yes'
        text:t='#weaponry/ammoLoad/clickToChange'
      }
    }
  }

  <<^isTooltipByHold>>
  <<^isTooltipOnIcon>>
  title:t='$tooltipObj'
  tooltip-float:t='horizontal'
  tooltipObj {
    id:t='tooltip_<<id>>'
    tooltipId:t='<<tooltipId>>'
    on_tooltip_open:t='onGenericTooltipOpen'
    on_tooltip_close:t='onTooltipObjClose'
    display:t='hide'
  }
  <</isTooltipOnIcon>>
  <</isTooltipByHold>>

  modSlotButtonsNest {
    id:t='modSlotButtonsNest'
    display:t='hide'
    on_unhover:t='onModButtonNestUnhover'
    Button_text{
      id:t='altActionBtn'
      holderId:t='<<id>>'
      class:t='additional'
      text:t=''
      canShow:t='<<altBtnCanShow>>'
      tooltip:t='<<altBtnTooltip>>'
      btnName:t='X'
      on_click:t='onAltModAction'
      <<#altButtonStyle>>
        visualStyle:t='<<altButtonStyle>>'
      <</altButtonStyle>>
      <<^altButtonStyle>>
        visualStyle:t='purchase'
      <</altButtonStyle>>
      skip-navigation:t='yes'
      buttonWink {}
      buttonGlance{}
      textarea {
        id:t='altBtnBuyText'
        text:t='<<altBtnBuyText>>'
        class:t='buttonText'
        text-align:t='center'
        smallFont:t='yes'
      }
      ButtonImg {}
    }

    div {
      flow:t='horizontal'
      css-hier-invalidate:t='yes'
      min-width:t='pw'

      Button_text{
        id:t='actionBtn'
        holderId:t='<<id>>'
        class:t='additional'
        canShow:t='<<actionBtnCanShow>>'
        <<#actionButtonStyle>>
          visualStyle:t='<<actionButtonStyle>>'
        <</actionButtonStyle>>
        <<^actionButtonStyle>>
          visualStyle:t='common'
        <</actionButtonStyle>>
        skip-navigation:t='yes'
        text:t='<<actionBtnText>>'
        on_click:t='onModActionBtn'
        <<#isTooltipByHold>>
        on_pushed:t='gcb.delayedTooltipChildPush'
        on_hold_start:t='gcb.delayedTooltipChildHoldStart'
        on_hold_stop:t='gcb.delayedTooltipChildHoldStop'
        <</isTooltipByHold>>
        btnName:t='A'
        hasIncreasedTopMargin:t='yes'
        buttonWink {}
        buttonGlance{}
        ButtonImg {}
      }
    }

    Button_text{
      id:t='goToModTutorial'
      canShow:t='<<canShowGoToModTutorialBtn>>'
      holderId:t='<<id>>'
      class:t='additional'
      visualStyle:t='common'
      skip-navigation:t='yes'
      on_click:t='onGoToModTutorial'
      btnName:t='RT'
      hasIncreasedTopMargin:t='yes'
      ButtonImg {}
      <<#isTooltipByHold>>
      on_pushed:t='gcb.delayedTooltipChildPush'
      on_hold_start:t='gcb.delayedTooltipChildHoldStart'
      on_hold_stop:t='gcb.delayedTooltipChildHoldStop'
      <</isTooltipByHold>>

      tdiv {
        id:t='goToModTutorial_new_icon'
        height:t='ph'
        top:t='0, 0.5ph-0.5h'
        position:t='relative'
        display:t='hide'
        newIconWidgetImg {
          background-image:t='#ui/gameuiskin#new_icon.svg'
        }
      }
      btnText {
        margin-left:t='1@blockInterval'
        text:t='#mod/test'
      }
    }

    <<#isTooltipByHold>>
    dummy {
      id:t='actionHoldDummy'
      behavior:t='accesskey'
      btnName:t='A'
      canShow:t='<<actionHoldDummyCanShow>>'
      on_pushed:t='gcb.delayedTooltipChildPush'
      on_hold_start:t='gcb.delayedTooltipChildHoldStart'
      on_hold_stop:t='gcb.delayedTooltipChildHoldStop'
    }
    <</isTooltipByHold>>
  }

  <<#shortcutIcon>>
  ButtonImg{
    btnName:t='<<shortcutIcon>>'
    showOnSelect:t='yes'
  }
  <</shortcutIcon>>
}

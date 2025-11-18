using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/UI }
using { /Verse.org/Colors }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/SpatialMath}
using { /Fortnite.com/UI}
using { /Verse.org/Assets }
using { /Verse.org/Concurrency}

# Defender slot data for shop
defender_shop_slot := struct<concrete>:
    @editable
    DefenderIndex : int = 0  # Index in Config.Defenders array
    @editable
    AvailableImage : texture = MasterAssets.Placeholder  # Image when defender is available
    @editable
    SoldOutImage : texture = MasterAssets.Placeholder  # Image when sold out
    @editable
    ImageSize : vector2 = vector2{X := 100.0, Y := 100.0}
    
    # Defender Name Text
    @editable
    DefenderName : string = "Defender"
    @editable
    DefenderNameTextSize : float = 20.0
    @editable
    DefenderNameTextColor : color = NamedColors.White
    @editable
    DefenderNamePosition : vector2 = vector2{X := 0.0, Y := -40.0}  # offset from slot center
    @editable
    DefenderNameJustification : text_justification = text_justification.Center
    
    # Defender Description Text
    @editable
    DefenderDescription : string = "Description"
    @editable
    DefenderDescriptionTextSize : float = 14.0
    @editable
    DefenderDescriptionTextColor : color = NamedColors.Gray
    @editable
    DefenderDescriptionPosition : vector2 = vector2{X := 0.0, Y := -15.0}  # offset from slot center
    @editable
    DefenderDescriptionJustification : text_justification = text_justification.Center
    @editable
    ShowDescription : logic = true
    
    # Purchase Counter Text
    @editable
    PurchaseCounterTextSize : float = 24.0
    @editable
    PurchaseCounterTextColor : color = NamedColors.Yellow
    @editable
    PurchaseCounterPosition : vector2 = vector2{X := 0.0, Y := 10.0}  # offset from slot center
    @editable
    PurchaseCounterJustification : text_justification = text_justification.Center
    @editable
    ShowPurchaseCounter : logic = true

    # ✅ NEW - Price display
    @editable
    ShowPrice : logic = true
    @editable
    PriceTextSize : float = 18.0
    @editable
    PriceTextColor : color = NamedColors.Yellow
    @editable
    PricePosition : vector2 = vector2{X := 0.0, Y := 50.0}  # Below counter
    @editable
    PriceJustification : text_justification = text_justification.Center

# Scroll controller for defender list
defender_scroll_controller := class:
    var SlotWidgets : []widget = array{}
    var VisibleStart : int = 0
    var WindowSize : int = 3

    Apply() : void =
        for (Idx -> Widget : SlotWidgets):
            if (Idx >= VisibleStart and Idx < VisibleStart + WindowSize):
                Widget.SetVisibility(widget_visibility.Visible)
            else:
                Widget.SetVisibility(widget_visibility.Collapsed)

    OnUp() : void =
        if (VisibleStart > 0):
            set VisibleStart = VisibleStart - 1
            Apply()

    OnDown() : void =
        if (VisibleStart + WindowSize < SlotWidgets.Length):
            set VisibleStart = VisibleStart + 1
            Apply()

# Click handler for purchase buttons
defender_purchase_handler := class:
    Owner : defender_shop_ui_manager = defender_shop_ui_manager{}
    DefenderIdx : int = 0

    OnClick(Msg : widget_message) : void =
        Owner.PurchaseDefender(Msg, DefenderIdx)

# Editable wrapper for padding
padding_config := struct<concrete>:
    @editable Left   : float = 24.0
    @editable Right  : float = 24.0
    @editable Top    : float = 28.0
    @editable Bottom : float = 36.0

# Panel/background config
panel_config := class<concrete>:
    @editable Texture : texture = MasterAssets.Placeholder
    @editable Size    : vector2 = vector2{ X := 900.0, Y := 600.0 }
    @editable Offset  : vector2 = vector2{ X := 0.0,  Y := 0.0 }
    @editable Padding : padding_config = padding_config{}
    @editable UseTexture     : logic = true
    @editable SolidColor     : color = NamedColors.Black
    @editable SolidOpacity   : float = 0.86

# Audio config
audio_config := class<concrete>:
    @editable OpenUI : audio_player_device = audio_player_device{}
    @editable CloseUI : audio_player_device = audio_player_device{}
    @editable UpDown : audio_player_device = audio_player_device{}
    @editable PurchaseSuccess : audio_player_device = audio_player_device{}
    @editable PurchaseFail : audio_player_device = audio_player_device{}

# HUD message config
hud_config := class<concrete>:
    @editable PurchaseSuccessMessage : hud_message_device = hud_message_device{}
    @editable LimitReachedMessage : hud_message_device = hud_message_device{}
    @editable PurchaseFailMessage : hud_message_device = hud_message_device{}

timer_config := class<concrete>:
    @editable EnableAutoClose : logic = true
    @editable AutoCloseTime : float = 60.0  # Seconds before auto-close
    @editable TimerText : string = "UI Closing in"
    @editable TimerTextSize : float = 16.0
    @editable TimerTextColor : color = NamedColors.White
    @editable TimerPosition : vector2 = vector2{X := 0.0, Y := -250.0}  # Offset from screen center
    @editable ShowTimer : logic = true

# Main shop UI manager
defender_shop_ui_manager := class(creative_device):
    @editable
    TowerDefenseController : tower_defense_controller = tower_defense_controller{}
    
    @editable
    DefenderSlots : []defender_shop_slot = array{}
    
    @editable
    OpenShopTrigger : trigger_device = trigger_device{}
    
    @editable
    CloseShopTrigger : trigger_device = trigger_device{}

    @editable
    Panel : panel_config = panel_config{}

    @editable
    Audio : audio_config = audio_config{}

    @editable
    HUD : hud_config = hud_config{}

    @editable
    SlotSize : vector2 = vector2{X := 400.0, Y := 120.0}

    @editable
    Timer : timer_config = timer_config{}

    var PlayerCanvas : [player]canvas = map{}
    var PlayerScrollControllers : [player]defender_scroll_controller = map{}
    var PlayerSlotContexts : [player][int]tuple(texture_block, texture_block, button_loud, button_loud, text_block, text_block, text_block) = map{}
    var PlayerTimerTexts : [player]text_block = map{}
    var PlayerTimerTasks : [player]task(void) = map{}
    var PlayerTimerSession : [player]int = map{}  # Change to int counter
    var NumSlotsVisible : int = 3

    OnBegin<override>()<suspends>:void=
        GetPlayspace().PlayerAddedEvent().Subscribe(OnPlayerAdded)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        
        for (Player : GetPlayspace().GetPlayers()):
            if (Player.IsActive[]):
                InitializePlayer(Player)

        OpenShopTrigger.TriggeredEvent.Subscribe(OnOpenTriggerActivated)
        CloseShopTrigger.TriggeredEvent.Subscribe(OnCloseTriggerActivated)

        spawn{ UpdateAllPurchaseCounters() }

    UpdateAllPurchaseCounters()<suspends> : void =
        loop:
            Sleep(0.1)
            for (PlayerKey -> Canvas : PlayerCanvas):
                if (Agent := agent[PlayerKey]):
                    UpdatePlayerCounters(PlayerKey, Agent)

    UpdatePlayerCounters(Player : player, Agent : agent) : void =
        if (not Player.IsActive[]):  # ← ADD THIS
            return
        if (State := TowerDefenseController.States[Agent], Contexts := PlayerSlotContexts[Player]):
            for (DefenderIdx -> Slot : DefenderSlots):
                if (Context := Contexts[DefenderIdx]):
                    AvailableImg := Context(0)
                    SoldOutImg := Context(1)
                    PurchaseBtn := Context(2)
                    SoldOutBtn := Context(3)
                    CounterText := Context(4)
                    CounterTextRed := Context(5)
                    
                    # Get current purchase count
                    var CurrentCount : int = 0
                    if (StoredCount := State.DefenderPurchaseCounts[Slot.DefenderIndex]):
                        set CurrentCount = StoredCount
                    
                    # Get purchase limit from rebirth config
                    var Limit : int = 999
                    if (State.SelectedKingRoute >= 0, State.SelectedKingRoute < State.Config.KingRoutes.Length):
                        if (Route := State.Config.KingRoutes[State.SelectedKingRoute]):
                            if (State.CurrentRebirthLevel >= 0, State.CurrentRebirthLevel < Route.RouteRebirths.Length):
                                if (RebirthCfg := Route.RouteRebirths[State.CurrentRebirthLevel]):
                                    if (Slot.DefenderIndex < RebirthCfg.DefenderPurchaseLimits.Length):
                                        if (StoredLimit := RebirthCfg.DefenderPurchaseLimits[Slot.DefenderIndex]):
                                            set Limit = StoredLimit
                    
                    # Calculate remaining
                    Remaining := Limit - CurrentCount
                    
                    # Update both counter texts
                    if (Slot.ShowPurchaseCounter?):
                        CounterText.SetText(MakeMessage("{Remaining}/{Limit}"))
                        CounterTextRed.SetText(MakeMessage("{Remaining}/{Limit}"))
                    
                    # Update visuals based on availability
                    if (Remaining <= 0):
                        # Sold out
                        AvailableImg.SetVisibility(widget_visibility.Hidden)
                        SoldOutImg.SetVisibility(widget_visibility.Visible)
                        PurchaseBtn.SetVisibility(widget_visibility.Hidden)
                        SoldOutBtn.SetVisibility(widget_visibility.Visible)
                        if (Slot.ShowPurchaseCounter?):
                            CounterText.SetVisibility(widget_visibility.Hidden)
                            CounterTextRed.SetVisibility(widget_visibility.Visible)
                    else:
                        # Available
                        AvailableImg.SetVisibility(widget_visibility.Visible)
                        SoldOutImg.SetVisibility(widget_visibility.Hidden)
                        PurchaseBtn.SetVisibility(widget_visibility.Visible)
                        SoldOutBtn.SetVisibility(widget_visibility.Hidden)
                        if (Slot.ShowPurchaseCounter?):
                            CounterText.SetVisibility(widget_visibility.Visible)
                            CounterTextRed.SetVisibility(widget_visibility.Hidden)

    OnOpenTriggerActivated(MaybeAgent : ?agent):void=
        if (Agent := MaybeAgent?, Player := player[Agent]):
            if (not Player.IsActive[]):  # ← ADD THIS
                return
            ShowUI(Player)
    
    OnCloseTriggerActivated(MaybeAgent : ?agent):void=
        if (Agent := MaybeAgent?, Player := player[Agent]):
            if (not Player.IsActive[]):  # ← ADD THIS
                return
            RemoveUI(Player)
        
    OnPlayerAdded(Player:player):void =
        if (not Player.IsActive[]):  # ← ADD THIS
            return
        InitializePlayer(Player)

    OnPlayerRemoved(Player:player):void=
        if (not Player.IsActive[]):  # ← ADD THIS
            return
        RemoveUI(Player)

    InitializePlayer(Player:player):void =
        Print("Shop UI: Player initialized")

    ShowUI(Player:player):void=
        if (not Player.IsActive[]):  # ← ADD THIS
            return
        if (Agent := agent[Player]):
            Audio.OpenUI.Play(Agent)
            if (PlayerUI := GetPlayerUI[Player]):
                # Increment session to kill any old timers
                var NewSession:int = 1
                if (OldSession := PlayerTimerSession[Player]):
                    set NewSession = OldSession + 1
                if (set PlayerTimerSession[Player] = NewSession) {}
                
                Canvas := BuildMainCanvas(Player)
                PlayerUI.AddWidget(Canvas, player_ui_slot{InputMode := ui_input_mode.All})
                if (set PlayerCanvas[Player] = Canvas) {}
                
                UpdatePlayerCounters(Player, Agent)
                
                if (Timer.EnableAutoClose?):
                    spawn{RunAutoCloseTimer(Player, NewSession)}

    RemoveUI(Player:player):void=
        if (not Player.IsActive[]):  # ← ADD THIS
            return
        # Invalidate any running timer immediately
        var Next:int = 1
        if (Old := PlayerTimerSession[Player]):
            set Next = Old + 1
        if (set PlayerTimerSession[Player] = Next) {}
        
        if (Agent := agent[Player]):
            Audio.CloseUI.Play(Agent)
        
        # Remove UI
        if (Canvas := PlayerCanvas[Player], PlayerUI := GetPlayerUI[Player]):
            PlayerUI.RemoveWidget(Canvas)
        
        # Clean up PlayerCanvas
        var TmpCanvas:[player]canvas = map{}
        for (K->V:PlayerCanvas, K <> Player):
            if (set TmpCanvas[K] = V) {}
        set PlayerCanvas = TmpCanvas
        
        # Clean up PlayerScrollControllers
        var TmpControllers:[player]defender_scroll_controller = map{}
        for (K->V:PlayerScrollControllers, K <> Player):
            if (set TmpControllers[K] = V) {}
        set PlayerScrollControllers = TmpControllers
        
        # Clean up PlayerSlotContexts
        var TmpContexts:[player][int]tuple(texture_block, texture_block, button_loud, button_loud, text_block, text_block, text_block) = map{}
        for (K->V:PlayerSlotContexts, K <> Player):
            if (set TmpContexts[K] = V) {}
        set PlayerSlotContexts = TmpContexts
        
        # Clean up PlayerTimerTexts
        var TmpTimerTexts:[player]text_block = map{}
        for (K->V:PlayerTimerTexts, K <> Player):
            if (set TmpTimerTexts[K] = V) {}
        set PlayerTimerTexts = TmpTimerTexts
    
        # NOTE: Do NOT clear PlayerTimerSession map here anymore
                    

    RunAutoCloseTimer(Player:player, MySession:int)<suspends>:void=
        if (not Player.IsActive[]):  # ← ADD THIS
            return
        if (Timer.EnableAutoClose = false):
            return
        
        var TimeRemaining:float = Timer.AutoCloseTime
        
        loop:
            # Exit if I’m not the active session anymore (or session missing)
            if (Current := PlayerTimerSession[Player]):
                if (Current <> MySession):
                    return
            else:
                return
            
            # Exit if UI is gone
            if (PlayerCanvas[Player] = false):
                return
            
            if (TimeRemaining <= 0.0):
                RemoveUI(Player)
                return
            
            if (TimerText := PlayerTimerTexts[Player], Timer.ShowTimer?):
                if (Seconds := Floor[TimeRemaining]):
                    TimerText.SetText(MakeMessage("{Timer.TimerText} {Seconds}..."))
            
            Sleep(1.0)
            set TimeRemaining = TimeRemaining - 1.0

    GetNumVisibleSlots():int=
        Count := DefenderSlots.Length
        if (Count >= NumSlotsVisible):
            NumSlotsVisible
        else:
            Count

    UpPressed(Msg:widget_message):void=
        if (Player := player[Msg.Player]):
            if (not Player.IsActive[]):  # ← ADD THIS
                return
            if (Agent := agent[Player]):
                Audio.UpDown.Play(Agent)
            if (Controller := PlayerScrollControllers[Player]):
                Controller.OnUp()
    
    DownPressed(Msg:widget_message):void=
        if (Player := player[Msg.Player]):
            if (not Player.IsActive[]):  # ← ADD THIS
                return
            if (Agent := agent[Player]):
                Audio.UpDown.Play(Agent)
            if (Controller := PlayerScrollControllers[Player]):
                Controller.OnDown()
    
    ClosePressed(Msg:widget_message):void=
        if (Player := player[Msg.Player]):
            if (not Player.IsActive[]):  # ← ADD THIS
                return
            RemoveUI(Player)

    PurchaseDefender(Msg : widget_message, DefenderIdx : int) : void =
        if (Player := player[Msg.Player], Agent := agent[Player]):
            if (not Player.IsActive[]):  # ← ADD THIS
                return
            if (State := TowerDefenseController.States[Agent]):
                if (DefenderIdx >= 0, DefenderIdx < DefenderSlots.Length):
                    if (Slot := DefenderSlots[DefenderIdx]):
                        # Get current count
                        var CurrentCount : int = 0
                        if (StoredCount := State.DefenderPurchaseCounts[Slot.DefenderIndex]):
                            set CurrentCount = StoredCount
                        
                        # Get limit
                        var Limit : int = 999
                        if (State.SelectedKingRoute >= 0, State.SelectedKingRoute < State.Config.KingRoutes.Length):
                            if (Route := State.Config.KingRoutes[State.SelectedKingRoute]):
                                if (State.CurrentRebirthLevel > 0, State.CurrentRebirthLevel <= Route.RouteRebirths.Length):
                                    if (RebirthCfg := Route.RouteRebirths[State.CurrentRebirthLevel - 1]):
                                        if (Slot.DefenderIndex < RebirthCfg.DefenderPurchaseLimits.Length):
                                            if (StoredLimit := RebirthCfg.DefenderPurchaseLimits[Slot.DefenderIndex]):
                                                set Limit = StoredLimit
                        
                        # Check if limit reached
                        if (CurrentCount >= Limit):
                            Audio.PurchaseFail.Play(Agent)
                            HUD.LimitReachedMessage.Show(Agent)
                            return
                        
                        # ✅ GET DEFENDER CONFIG
                        if (Slot.DefenderIndex >= 0, Slot.DefenderIndex < State.Config.Defenders.Length):
                            if (Defender := State.Config.Defenders[Slot.DefenderIndex]):
                                
                                # ✅ CHECK IF PLAYER CAN AFFORD
                                CurrentCurrency := TowerDefenseController.EconomyManager.GetCurrencyAmount(Player, Defender.CurrencyType)
                                if (CurrentCurrency < Defender.PurchaseCost):
                                    Print("CANNOT AFFORD: Need {Defender.PurchaseCost} {Defender.CurrencyType}, have {CurrentCurrency}")
                                    Audio.PurchaseFail.Play(Agent)
                                    HUD.PurchaseFailMessage.Show(Agent)
                                    return
                                
                                # ✅ SPEND CURRENCY
                                TowerDefenseController.EconomyManager.AddCurrency(Player, Defender.CurrencyType, -Defender.PurchaseCost)
                                Print("SPENT {Defender.PurchaseCost} {Defender.CurrencyType} - Remaining: {CurrentCurrency - Defender.PurchaseCost}")
                                
                                # ✅ INCREMENT PURCHASE COUNTER
                                if (set State.DefenderPurchaseCounts[Slot.DefenderIndex] = CurrentCount + 1) {}
                                
                                # ✅ ADD THIS - SAVE TO PERSISTENCE
                                TowerDefenseController.TDPersistenceManager.UpdateDefenderPurchaseCount(Player, Slot.DefenderIndex, CurrentCount + 1)
                                
                                # ✅ TRIGGER PURCHASE (spawns defender)
                                Defender.PurchaseTrigger.Trigger(Agent)
                                
                                # ✅ SUCCESS FEEDBACK
                                Audio.PurchaseSuccess.Play(Agent)
                                HUD.PurchaseSuccessMessage.Show(Agent)

    BuildMainCanvas(Player:player):canvas=
        if (not Player.IsActive[]):  # ← ADD THIS
            return canvas{}
        # Build defender slots
        StackBox := stack_box{ Orientation := orientation.Vertical }
        var AllSlotWidgets : []widget = array{}
        
        for (SlotIdx := 0..DefenderSlots.Length-1):
            Row := BuildDefenderSlot(Player, SlotIdx)
            StackBox.AddWidget(stack_box_slot{ Widget := Row, Padding := margin{Bottom := 10.0} })
            set AllSlotWidgets += array{ Row }
    
        # Scroller
        ScrollController := defender_scroll_controller{
            SlotWidgets := AllSlotWidgets,
            VisibleStart := 0,
            WindowSize := GetNumVisibleSlots()
        }
        ScrollController.Apply()
        if (set PlayerScrollControllers[Player] = ScrollController) {}
    
        # Control buttons
        UpBtn    := button_loud{ DefaultText := MakeMessage("▲") }
        DownBtn  := button_loud{ DefaultText := MakeMessage("▼") }
        CloseBtn := button_loud{ DefaultText := MakeMessage("Close Shop") }
    
        UpBtn.OnClick().Subscribe(Self.UpPressed)
        DownBtn.OnClick().Subscribe(Self.DownPressed)
        CloseBtn.OnClick().Subscribe(Self.ClosePressed)

        # Background
        BgTex := texture_block{
            DefaultImage := Panel.Texture,
            DefaultDesiredSize := Panel.Size
        }
        BgSolid := color_block{
            DefaultColor := Panel.SolidColor,
            DefaultOpacity := 1.0,
            DefaultDesiredSize := Panel.Size
        }
        
        if (Panel.UseTexture?):
            BgSolid.SetVisibility(widget_visibility.Hidden)
        else:
            BgTex.SetVisibility(widget_visibility.Hidden)
    
        ButtonRow := stack_box{
            Orientation := orientation.Horizontal,
            Slots := array{
                stack_box_slot{ Widget := UpBtn},
                stack_box_slot{ Widget := CloseBtn, Padding := margin{ Left := 12.0, Right := 12.0 } },
                stack_box_slot{ Widget := DownBtn }
            }
        }

        # Timer text - calculate initial seconds
        var InitialSeconds:int = 0
        if (FloorResult := Floor[Timer.AutoCloseTime]):
            set InitialSeconds = FloorResult

        TimerText := text_block{
            DefaultText := MakeMessage("{Timer.TimerText} {InitialSeconds}..."),
            DefaultTextColor := Timer.TimerTextColor,
            DefaultTextSize := Timer.TimerTextSize,
            DefaultJustification := text_justification.Center,
            DefaultShadowColor := NamedColors.Black,
            DefaultShadowOffset := option{vector2{X := 1.0, Y := 1.0}}
        }
        if (Timer.ShowTimer = false or Timer.EnableAutoClose = false):
            TimerText.SetVisibility(widget_visibility.Hidden)

        if (set PlayerTimerTexts[Player] = TimerText) {}
    
        # Content area
        AreaW := Panel.Size.X - (Panel.Padding.Left + Panel.Padding.Right)
        AreaH := Panel.Size.Y - (Panel.Padding.Top + Panel.Padding.Bottom + 80.0)
    
        ContentFrame := color_block{
            DefaultColor := NamedColors.Black,
            DefaultOpacity := 0.0,
            DefaultDesiredSize := vector2{ X := AreaW, Y := AreaH }
        }
        
        StackAreaOverlay := overlay{
            Slots := array{
                overlay_slot{
                    Widget := ContentFrame,
                    HorizontalAlignment := horizontal_alignment.Fill,
                    VerticalAlignment   := vertical_alignment.Fill
                },
                overlay_slot{
                    Widget := StackBox,
                    HorizontalAlignment := horizontal_alignment.Fill,
                    VerticalAlignment   := vertical_alignment.Top,
                    Padding := margin{Top := 20.0}
                }
            }
        }
    
        # Panel overlay
        PanelOverlay := overlay{
            Slots := array{
                overlay_slot{
                    Widget := BgSolid,
                    HorizontalAlignment := horizontal_alignment.Fill,
                    VerticalAlignment   := vertical_alignment.Fill
                },
                overlay_slot{
                    Widget := BgTex,
                    HorizontalAlignment := horizontal_alignment.Fill,
                    VerticalAlignment   := vertical_alignment.Fill
                },
                overlay_slot{
                    Widget := StackAreaOverlay,
                    HorizontalAlignment := horizontal_alignment.Center,
                    VerticalAlignment   := vertical_alignment.Center,
                    Padding := margin{ Top := Panel.Padding.Top }
                },
                overlay_slot{
                    Widget := ButtonRow,
                    HorizontalAlignment := horizontal_alignment.Center,
                    VerticalAlignment   := vertical_alignment.Bottom,
                    Padding := margin{ Bottom := -75.0 }  # Reduced from Panel.Padding.Bottom to move closer to actual bottom
                }
            }
        }
    
        # Canvas
        return canvas:
            Slots := array{
                canvas_slot{
                    Widget := PanelOverlay,
                    Anchors := anchors{
                        Minimum := vector2{ X := 0.5, Y := 0.5 },
                        Maximum := vector2{ X := 0.5, Y := 0.5 }
                    },
                    Alignment := vector2{ X := 0.5, Y := 0.5 },
                    Offsets := margin{
                        Left   := Panel.Offset.X,
                        Top    := Panel.Offset.Y,
                        Right  := Panel.Size.X,
                        Bottom := Panel.Size.Y
                    }
                },
                canvas_slot{
                    Widget := TimerText,
                    Anchors := anchors{
                        Minimum := vector2{ X := 0.5, Y := 0.5 },
                        Maximum := vector2{ X := 0.5, Y := 0.5 }
                    },
                    Alignment := vector2{ X := 0.0, Y := 0.5 },
                    Offsets := margin{
                        Left := Timer.TimerPosition.X,
                        Top := Timer.TimerPosition.Y,
                        Right := 0.0,
                        Bottom := 0.0
                    },
                    SizeToContent := true
                }
            }

    BuildDefenderSlot(Player:player, SlotIdx:int):widget=
        if (not Player.IsActive[]):  # ← ADD THIS
            return stack_box{Orientation := orientation.Horizontal}
        if (SlotIdx < DefenderSlots.Length, Slot := DefenderSlots[SlotIdx]):
            RowW := SlotSize.X
            RowH := SlotSize.Y
            BtnW := 180.0
    
            # Images
            AvailableImg := texture_block{
                DefaultImage := Slot.AvailableImage,
                DefaultDesiredSize := Slot.ImageSize
            }
            SoldOutImg := texture_block{
                DefaultImage := Slot.SoldOutImage,
                DefaultDesiredSize := Slot.ImageSize
            }
            SoldOutImg.SetVisibility(widget_visibility.Hidden)
    
            # Defender name text
            NameText := text_block{
                DefaultText := MakeMessage(Slot.DefenderName),
                DefaultTextColor := Slot.DefenderNameTextColor,
                DefaultTextSize := Slot.DefenderNameTextSize,
                DefaultJustification := Slot.DefenderNameJustification,
                DefaultShadowColor := NamedColors.Black,
                DefaultShadowOffset := option{vector2{X := 1.0, Y := 1.0}}
            }
    
            # Defender description text
            DescriptionText := text_block{
                DefaultText := MakeMessage(Slot.DefenderDescription),
                DefaultTextColor := Slot.DefenderDescriptionTextColor,
                DefaultTextSize := Slot.DefenderDescriptionTextSize,
                DefaultJustification := Slot.DefenderDescriptionJustification,
                DefaultShadowColor := NamedColors.Black,
                DefaultShadowOffset := option{vector2{X := 1.0, Y := 1.0}}
            }
            if (Slot.ShowDescription = false):
                DescriptionText.SetVisibility(widget_visibility.Hidden)
    
            # Purchase counter text
            CounterText := text_block{
                DefaultText := MakeMessage("0/0"),
                DefaultTextColor := Slot.PurchaseCounterTextColor,
                DefaultTextSize := Slot.PurchaseCounterTextSize,
                DefaultJustification := Slot.PurchaseCounterJustification,
                DefaultShadowColor := NamedColors.Black,
                DefaultShadowOffset := option{vector2{X := 2.0, Y := 2.0}}
            }
    
            # Purchase counter text (red - for sold out)
            CounterTextRed := text_block{
                DefaultText := MakeMessage("0/0"),
                DefaultTextColor := NamedColors.Red,
                DefaultTextSize := Slot.PurchaseCounterTextSize,
                DefaultJustification := Slot.PurchaseCounterJustification,
                DefaultShadowColor := NamedColors.Black,
                DefaultShadowOffset := option{vector2{X := 2.0, Y := 2.0}}
            }
            CounterTextRed.SetVisibility(widget_visibility.Hidden)
    
            # ✅ NEW - Price text (will be updated with actual cost)
            PriceText := text_block{
                DefaultText := MakeMessage("$0"),
                DefaultTextColor := Slot.PriceTextColor,
                DefaultTextSize := Slot.PriceTextSize,
                DefaultJustification := Slot.PriceJustification,
                DefaultShadowColor := NamedColors.Black,
                DefaultShadowOffset := option{vector2{X := 1.0, Y := 1.0}}
            }
            if (Slot.ShowPrice = false):
                PriceText.SetVisibility(widget_visibility.Hidden)
    
            # ✅ UPDATE PRICE TEXT WITH ACTUAL DEFENDER COST
            if (Slot.DefenderIndex >= 0, Slot.DefenderIndex < TowerDefenseController.PlayerConfigs.Length):
                # Find the config that has this defender
                for (Cfg : TowerDefenseController.PlayerConfigs):
                    if (Slot.DefenderIndex < Cfg.Defenders.Length):
                        if (Defender := Cfg.Defenders[Slot.DefenderIndex]):
                            PriceText.SetText(MakeMessage("${Defender.PurchaseCost}"))
    
            # Image container using CANVAS for direct X/Y positioning
            ImageCanvas := canvas{
                Slots := array{
                    canvas_slot{
                        Widget := AvailableImg,
                        Anchors := anchors{Minimum := vector2{X := 0.5, Y := 0.5}, Maximum := vector2{X := 0.5, Y := 0.5}},
                        Alignment := vector2{X := 0.5, Y := 0.5},
                        Offsets := margin{Left := 0.0, Top := 0.0, Right := Slot.ImageSize.X, Bottom := Slot.ImageSize.Y}
                    },
                    canvas_slot{
                        Widget := SoldOutImg,
                        Anchors := anchors{Minimum := vector2{X := 0.5, Y := 0.5}, Maximum := vector2{X := 0.5, Y := 0.5}},
                        Alignment := vector2{X := 0.5, Y := 0.5},
                        Offsets := margin{Left := 0.0, Top := 0.0, Right := Slot.ImageSize.X, Bottom := Slot.ImageSize.Y}
                    },
                    canvas_slot{
                        Widget := NameText,
                        Anchors := anchors{Minimum := vector2{X := 0.5, Y := 0.5}, Maximum := vector2{X := 0.5, Y := 0.5}},
                        Alignment := vector2{X := 0.5, Y := 0.5},
                        Offsets := margin{Left := Slot.DefenderNamePosition.X, Top := Slot.DefenderNamePosition.Y, Right := 0.0, Bottom := 0.0}
                    },
                    canvas_slot{
                        Widget := DescriptionText,
                        Anchors := anchors{Minimum := vector2{X := 0.5, Y := 0.5}, Maximum := vector2{X := 0.5, Y := 0.5}},
                        Alignment := vector2{X := 0.5, Y := 0.5},
                        Offsets := margin{Left := Slot.DefenderDescriptionPosition.X, Top := Slot.DefenderDescriptionPosition.Y, Right := 0.0, Bottom := 0.0}
                    },
                    canvas_slot{
                        Widget := CounterText,
                        Anchors := anchors{Minimum := vector2{X := 0.5, Y := 0.5}, Maximum := vector2{X := 0.5, Y := 0.5}},
                        Alignment := vector2{X := 0.0, Y := 0.5},
                        Offsets := margin{Left := Slot.PurchaseCounterPosition.X, Top := Slot.PurchaseCounterPosition.Y, Right := 0.0, Bottom := 0.0}
                    },
                    canvas_slot{
                        Widget := CounterTextRed,
                        Anchors := anchors{Minimum := vector2{X := 0.5, Y := 0.5}, Maximum := vector2{X := 0.5, Y := 0.5}},
                        Alignment := vector2{X := 0.0, Y := 0.5},
                        Offsets := margin{Left := Slot.PurchaseCounterPosition.X, Top := Slot.PurchaseCounterPosition.Y, Right := 0.0, Bottom := 0.0}
                    },
                    # ✅ NEW - Add price text to canvas
                    canvas_slot{
                        Widget := PriceText,
                        Anchors := anchors{Minimum := vector2{X := 0.5, Y := 0.5}, Maximum := vector2{X := 0.5, Y := 0.5}},
                        Alignment := vector2{X := 0.0, Y := 0.5},
                        Offsets := margin{Left := Slot.PricePosition.X, Top := Slot.PricePosition.Y, Right := 0.0, Bottom := 0.0}
                    }
                }
            }
    
            ImageContainer := color_block{DefaultColor := NamedColors.Black, DefaultOpacity := 0.0, DefaultDesiredSize := vector2{X := RowW - BtnW, Y := RowH}}
            ImageArea := overlay{Slots := array{overlay_slot{Widget := ImageContainer, HorizontalAlignment := horizontal_alignment.Fill, VerticalAlignment := vertical_alignment.Fill}, overlay_slot{Widget := ImageCanvas, HorizontalAlignment := horizontal_alignment.Fill, VerticalAlignment := vertical_alignment.Fill}}}
    
            PurchaseBtn := button_loud{DefaultText := MakeMessage("Purchase")}
            SoldOutBtn := button_loud{DefaultText := MakeMessage("Sold Out")}
            SoldOutBtn.SetVisibility(widget_visibility.Hidden)
    
            BtnBg := color_block{DefaultColor := NamedColors.Black, DefaultOpacity := 0.0, DefaultDesiredSize := vector2{X := BtnW, Y := RowH}}
            ButtonArea := overlay{
                Slots := array{
                    overlay_slot{
                        Widget := BtnBg, 
                        HorizontalAlignment := horizontal_alignment.Fill, 
                        VerticalAlignment := vertical_alignment.Fill
                    }, 
                    overlay_slot{
                        Widget := PurchaseBtn, 
                        HorizontalAlignment := horizontal_alignment.Center, 
                        VerticalAlignment := vertical_alignment.Center,
                        Padding := margin{Left := 10.0}
                    }, 
                    overlay_slot{
                        Widget := SoldOutBtn, 
                        HorizontalAlignment := horizontal_alignment.Center, 
                        VerticalAlignment := vertical_alignment.Center,
                        Padding := margin{Left := 10.0}
                    }
                }
            }
    
            # ✅ STORE PRICE TEXT IN CONTEXT (now 7 elements)
            if (ExistingContexts := PlayerSlotContexts[Player]):
                var NewContexts : [int]tuple(texture_block, texture_block, button_loud, button_loud, text_block, text_block, text_block) = map{}
                for (K -> V : ExistingContexts):
                    if (set NewContexts[K] = V) {}
                if (set NewContexts[SlotIdx] = (AvailableImg, SoldOutImg, PurchaseBtn, SoldOutBtn, CounterText, CounterTextRed, PriceText)) {}
                if (set PlayerSlotContexts[Player] = NewContexts) {}
            else:
                if (set PlayerSlotContexts[Player] = map{SlotIdx => (AvailableImg, SoldOutImg, PurchaseBtn, SoldOutBtn, CounterText, CounterTextRed, PriceText)}) {}
    
            Handler := defender_purchase_handler{Owner := Self, DefenderIdx := SlotIdx}
            PurchaseBtn.OnClick().Subscribe(Handler.OnClick)
    
            return stack_box{Orientation := orientation.Horizontal, Slots := array{stack_box_slot{Widget := ImageArea}, stack_box_slot{Widget := ButtonArea}}}
    
        return stack_box{Orientation := orientation.Horizontal}

    MakeMessage<localizes>(Text:string):message = "{Text}"
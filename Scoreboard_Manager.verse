<#
====================================================================================================
Copyright (c) 2024 MapAcademy. All rights reserved.

 

This software and its associated documentation files (the "Software") are the

proprietary property of MapAcademy and are protected by copyright law.

 

The Software is provided to you under the terms of the MapAcademy End User

License Agreement (the "License"). You may use, copy, distribute, and modify

the Software solely in accordance with the terms of the License.

 

BY USING THE SOFTWARE, YOU AGREE TO BE BOUND BY THE TERMS OF THE LICENSE.

IF YOU DO NOT AGREE TO THE TERMS OF THE LICENSE, DO NOT USE THE SOFTWARE.

 

The Software is distributed on an "AS IS" basis, WITHOUT WARRANTY OF ANY KIND,

either express or implied, including without limitation any warranties of

MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE, or NON-INFRINGEMENT.

For more details, please refer to the MapAcademy End User License Agreement.
====================================================================================================
#>

using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }
using { /UnrealEngine.com/Temporary/UI }
using { /Fortnite.com/UI }
using { /Verse.org/Colors }
using { /Verse.org/Assets }
using { /Verse.org/Colors/NamedColors }

# TOWER DEFENSE SCOREBOARD MANAGER
# Displays player highest rounds and selected resource count

TT_ScoreboardSettings<localizes>:message = "Settings used to control how the leaderboard appears"
TT_SortLowToHigh<localizes>:message = "If enabled, will sort the leaderboard from low to high instead of high to low."
TT_TDPersistenceManager<localizes>:message = "The persistence manager that stores highest round data."
TT_EconomyManager<localizes>:message = "The economy manager that handles currency/resources."
TT_ResourceCurrencyName<localizes>:message = "The name of the currency/resource to display in the additional column (e.g., 'Gold', 'Gems'). Leave empty to not display resource."

UI_Scoreboard_Manager := class(creative_device):
    @editable{ToolTip := TT_TDPersistenceManager} TDPersistenceManager : Base_TD_Persistence_Manager = Base_TD_Persistence_Manager{}
    @editable{ToolTip := TT_EconomyManager} EconomyManager : economy_manager = economy_manager{}
    @editable{ToolTip := TT_ResourceCurrencyName} ResourceCurrencyName : string = ""
    @editable{ToolTip := TT_ScoreboardSettings} ScoreboardSettings : CustomUIScoreBoardSetting = CustomUIScoreBoardSetting{}
    @editable{ToolTip := TT_SortLowToHigh} SortLowToHigh : logic = false
    @editable StandaloneTextBlocks : []CanvasTextWidget = array{}

    var PlayerScoreboardMap : [player]Custom_UI_Scoreboard = map{}

    OnBegin<override>()<suspends>:void=
        if(ScoreboardSettings.AlwaysDisplayPersonalScore?):
            if:
                var NewNum : int = ScoreboardSettings.MaximumDisplayedPlayers
                set NewNum += 1
                ConvertedNum := type{_X : int where _X >= 1, _X <= 10}[NewNum]
            then:
                set ScoreboardSettings.MaximumDisplayedPlayers = ConvertedNum

        for(Player:GetPlayspace().GetPlayers()){InitiatePlayerScoreboard(Player)}
        GetPlayspace().PlayerAddedEvent().Subscribe(InitiatePlayerScoreboard)
        GetPlayspace().PlayerRemovedEvent().Subscribe(RemovePlayerFromScoreboards)
    
    InitiatePlayerScoreboard(Agent:agent) : void=
        if(Player := player[Agent]):
            if(PlayerExists := PlayerScoreboardMap[Player]):

            else:
                NewUIScoreboard := Custom_UI_Scoreboard{ScoreboardManager := Self, ScoreboardSettings := ScoreboardSettings}
                if(set PlayerScoreboardMap[Player] = NewUIScoreboard){}
                NewUIScoreboard.Initialize(Agent)

    RemovePlayerFromScoreboards(Agent:agent) : void=
        if(Player := player[Agent],NewPlayerScoreboardMap := PlayerScoreboardMap.WithRemovedKey(Player)?):
            set PlayerScoreboardMap = NewPlayerScoreboardMap

SB_Extra_Slot_Widgets := class():
    MainCanvas : canvas
    PositionTextBlock : text_block
    NameTextBlock : text_block
    ScoreTextBlock : text_block
    ResourceTextBlock : ?text_block = false
    RebirthTextBlock : ?text_block = false

PlayerWithValue := class():
    Player : player
    Value : float

Custom_UI_Scoreboard := class():
    var ScoreboardManager : UI_Scoreboard_Manager = UI_Scoreboard_Manager{}
    var ScoreboardSettings : CustomUIScoreBoardSetting = CustomUIScoreBoardSetting{}
    var UIScoreboardStackbox : stack_box = stack_box{Orientation := orientation.Vertical}
    var AllCustomCanvas : []SB_Extra_Slot_Widgets = array{}

    SBBackgroundImage : texture = MasterAssets.Placeholder

    Initialize(Agent:agent) : void=
        AddUI(Agent)
        spawn{InitializeStackBox()}
        spawn{UpdateUI(Agent)}

    AddUI(Agent : agent) : void=
        if(Player := player[Agent] , PlayerUI := GetPlayerUI[Player]):
            NewCanvas : canvas = canvas{}
            NewCanvas.AddWidget(ScoreboardSettings.MainScoreboardPosition.MakeCanvasSlot(UIScoreboardStackbox, false))
            BSet := ScoreboardSettings.ScoreboardBackgroundSettings.GetNewWidget()
            NewCanvas.AddWidget(ScoreboardSettings.ScoreboardBackgroundSettings.Position.MakeCanvasSlot(BSet, false))
            
            for(TextWidget : ScoreboardManager.StandaloneTextBlocks):
                NewTextBlock := TextWidget.GetNewWidget()
                NewCanvas.AddWidget(TextWidget.Position.MakeCanvasSlot(NewTextBlock, false))
            
            PlayerUI.AddWidget(NewCanvas)

    InitializeStackBox()<suspends> : void=
        Sleep(0.0)
        var SpacingAmount : float = 0.0
        for(idx := 1..ScoreboardSettings.MaximumDisplayedPlayers):
            NC := GetNewCanvas()
            if(idx <> 0):
                set SpacingAmount = ScoreboardSettings.ScoreboardSlotSettings.Spacing
            UIScoreboardStackbox.AddWidget(stack_box_slot:
                Widget := NC(0)
                HorizontalAlignment := horizontal_alignment.Fill
                VerticalAlignment := vertical_alignment.Top
                Padding := margin{Top := SpacingAmount}
            )
            set AllCustomCanvas += array{SB_Extra_Slot_Widgets{
                MainCanvas := NC(0)
                PositionTextBlock := NC(1)
                NameTextBlock := NC(2)
                ScoreTextBlock := NC(3)
                ResourceTextBlock := NC(4)
                RebirthTextBlock := NC(5)  # ✅ ADD THIS
            }}

    UpdateUI(Agent : agent)<suspends> : void=
        race:
            block:
                loop:
                    PlayerLeft := ScoreboardManager.GetPlayspace().PlayerRemovedEvent().Await()
                    if(PlayerLeft = Agent){break}

            loop:
                Sleep(0.1)

                NewSortedPlayers := GetSortedPlayers()
                var TopPlayers : []player = array{}

                for(S : AllCustomCanvas):
                    S.MainCanvas.SetVisibility(widget_visibility.Hidden)
                
                for(idx -> CurrentSlot : AllCustomCanvas, CP := NewSortedPlayers[idx]):
                    if(idx = ScoreboardSettings.MaximumDisplayedPlayers - 1 and ScoreboardSettings.AlwaysDisplayPersonalScore?):
                        for(IDX -> SP : NewSortedPlayers, SP.Player = Agent):
                            if(not TopPlayers.Find[SP.Player]):
                                CurrentSlot.PositionTextBlock.SetText(MasterS2M("#{IDX + 1}"))
                                CurrentSlot.NameTextBlock.SetTextColor(White)
                                CurrentSlot.NameTextBlock.SetText(MasterA2M(SP.Player))
                                FormattedValue := GetPlayersDisplayValue(SP.Player)
                                CurrentSlot.ScoreTextBlock.SetText(MasterS2M("{ScoreboardSettings.ScoreboardSlotSettings.DisplayPrefix}{FormattedValue}{ScoreboardSettings.ScoreboardSlotSettings.DisplaySuffix}"))
                                
                                if(ScoreboardManager.ResourceCurrencyName <> ""):
                                    if(ResourceTB := CurrentSlot.ResourceTextBlock?):
                                        ResourceValue := GetPlayerResourceValue(SP.Player)
                                        ResourceTB.SetText(MasterS2M("{ResourceValue}"))
                                
                                # ✅ ADD THIS HERE (using SP.Player):
                                if(RebirthTB := CurrentSlot.RebirthTextBlock?):
                                    RebirthLevel := GetPlayerRebirthLevel(SP.Player)
                                    RebirthTB.SetText(MasterS2M("R{RebirthLevel}"))
                                
                                if(NewColor := ScoreboardSettings.ScoreboardSlotSettings.DisplayPersonalNameDifferentColor?, Agent = SP.Player):
                                    CurrentSlot.NameTextBlock.SetTextColor(NewColor)
                                if(NewColor := ScoreboardSettings.ScoreboardSlotSettings.DisplayTopNameDifferentColor?, idx = 0):
                                    CurrentSlot.NameTextBlock.SetTextColor(NewColor)
                                CurrentSlot.MainCanvas.SetVisibility(widget_visibility.Visible)
                            else:
                                CurrentSlot.MainCanvas.SetVisibility(widget_visibility.Hidden)
                            
                    else:
                        set TopPlayers += array{CP.Player}
                        CurrentSlot.PositionTextBlock.SetText(MasterS2M("#{idx + 1}"))
                        CurrentSlot.NameTextBlock.SetTextColor(White)
                        CurrentSlot.NameTextBlock.SetText(MasterA2M(CP.Player))

                        FormattedValue := GetPlayersDisplayValue(CP.Player)
                        CurrentSlot.ScoreTextBlock.SetText(MasterS2M("{ScoreboardSettings.ScoreboardSlotSettings.DisplayPrefix}{FormattedValue}{ScoreboardSettings.ScoreboardSlotSettings.DisplaySuffix}"))

                        if(ScoreboardManager.ResourceCurrencyName <> ""):
                            if(ResourceTB := CurrentSlot.ResourceTextBlock?):
                                ResourceValue := GetPlayerResourceValue(CP.Player)
                                ResourceTB.SetText(MasterS2M("{ResourceValue}"))

                        # ✅ ADD THIS HERE (using CP.Player):
                        if(RebirthTB := CurrentSlot.RebirthTextBlock?):
                            RebirthLevel := GetPlayerRebirthLevel(CP.Player)
                            RebirthTB.SetText(MasterS2M("{RebirthLevel}"))

                        if(NewColor := ScoreboardSettings.ScoreboardSlotSettings.DisplayPersonalNameDifferentColor?, Agent = CP.Player):
                            CurrentSlot.NameTextBlock.SetTextColor(NewColor)
                        if(NewColor := ScoreboardSettings.ScoreboardSlotSettings.DisplayTopNameDifferentColor?, idx = 0):
                            CurrentSlot.NameTextBlock.SetTextColor(NewColor)
                        CurrentSlot.MainCanvas.SetVisibility(widget_visibility.Visible)

    GetPlayerRebirthLevel(Player:player)<transacts> : string=
        if:
            Player.IsActive[]
            PlayerStats := ScoreboardManager.TDPersistenceManager.GetPlayerStats[Player]
        then:
            # Get the selected route
            if(PlayerStats.SelectedKingRoute >= 0):
                # Look up the rebirth level for the selected route
                for(RouteProgress : PlayerStats.KingRouteProgressData):
                    if(RouteProgress.RouteIndex = PlayerStats.SelectedKingRoute):
                        return "{RouteProgress.RebirthLevel}"
            return "0"
        return "0"

    GetPlayerResourceValue(Player:player): string=
        if(ScoreboardManager.ResourceCurrencyName <> ""):
            ResourceAmount := ScoreboardManager.EconomyManager.GetCurrencyAmount(Player, ScoreboardManager.ResourceCurrencyName)
            return ScoreboardManager.EconomyManager.FormatNumberIntWithSuffix(ResourceAmount)
        return ""

    GetPlayersReadValue(Player:player)<transacts> : float=
        if:
            Player.IsActive[]
            PlayerStats := ScoreboardManager.TDPersistenceManager.GetPlayerStats[Player]
        then:
            return PlayerStats.HighestRoundReached * 1.0
        return 0.0

    GetPlayersDisplayValue(Player:player)<transacts> : string=
        if:
            Player.IsActive[]
            PlayerStats := ScoreboardManager.TDPersistenceManager.GetPlayerStats[Player]
        then:
            return "{PlayerStats.HighestRoundReached}"
        return "0"

    GetSortedPlayers() : []PlayerWithValue=
        var SortedArray : []PlayerWithValue = array{}
        for(Player : ScoreboardManager.GetPlayspace().GetPlayers() , PlayersValue := GetPlayersReadValue(Player)){set SortedArray += array{PlayerWithValue{Player := Player, Value := PlayersValue}}}
        for(I := 0..SortedArray.Length - 1):
            for(J := 0..SortedArray.Length - I - 2):
                if(E1 := SortedArray[J], E2 := SortedArray[J + 1]):
                    if(ScoreboardManager.SortLowToHigh?):
                        if(E1.Value > E2.Value):
                            if:
                                set SortedArray[J] = E2
                                set SortedArray[J + 1] = E1
                    else:
                        if(E1.Value < E2.Value):
                            if:
                                set SortedArray[J] = E2
                                set SortedArray[J + 1] = E1
        return SortedArray

    GetNewCanvas() : tuple(canvas, text_block, text_block, text_block, ?text_block, ?text_block)=
        NewCanvas : canvas = canvas{}
        var ScoreTB : text_block = text_block{}
        var PlacementTB : text_block = text_block{}
        var PlayerNameTB : text_block = text_block{}
        var ResourceTB : ?text_block = false
        var RebirthTB : ?text_block = false

        SlotBackgroundBlock := ScoreboardSettings.ScoreboardSlotSettings.SlotBackgroundOptions.GetNewWidget()
        NewCanvas.AddWidget(ScoreboardSettings.ScoreboardSlotSettings.SlotBackgroundOptions.Position.MakeCanvasSlot(SlotBackgroundBlock,false))

        for(TW : ScoreboardSettings.ScoreboardSlotSettings.TextWidgets):
            NewWidget := TW.GetNewWidget()
            if(TW.SBTextDisplayType = CustomUIScoreboardTextType.DisplayPlayerName){set PlayerNameTB = NewWidget}
            else if(TW.SBTextDisplayType = CustomUIScoreboardTextType.DisplayScoreboardPosition){set PlacementTB = NewWidget}
            else if(TW.SBTextDisplayType = CustomUIScoreboardTextType.DisplayHighestRound){set ScoreTB = NewWidget}
            else if(TW.SBTextDisplayType = CustomUIScoreboardTextType.DisplayResourceValue):
                if(ScoreboardManager.ResourceCurrencyName <> ""):
                    set ResourceTB = option{NewWidget}
            else if(TW.SBTextDisplayType = CustomUIScoreboardTextType.DisplayRebirthLevel):  # ✅ ADD THIS
                set RebirthTB = option{NewWidget}
            NewCanvas.AddWidget(TW.Position.MakeCanvasSlot(NewWidget, false))
        return (NewCanvas, PlacementTB, PlayerNameTB, ScoreTB, ResourceTB, RebirthTB)  # ✅ UPDATE RETURN

TT_MainScoreboardPosition<localizes>:message = "Position of the stackbox on the Players UI"
TT_ScoreboardBackgroundSettings<localizes>:message = "Controls an optional background to display behind the Scoreboard"
TT_ScoreboardSlotSettings<localizes>:message = "Settings used to control each individual slot on the leaderboard where players information will be held"
TT_AlwaysDisplayPersonalScore<localizes>:message = "If enabled, will always display the players personal score and position at the bottom of the leaderboard, even if they are not within the top of the leaderboard"
TT_MaximumDisplayedPlayers<localizes>:message = "Maximum amount of players that can be held on the scoreboard at a time."
CustomUIScoreBoardSetting := class<concrete>():
    @editable{ToolTip := TT_MainScoreboardPosition} MainScoreboardPosition : CanvasPosition = CanvasPosition{}
    @editable{ToolTip := TT_ScoreboardBackgroundSettings} ScoreboardBackgroundSettings : Canvas_Background_Widget = Canvas_Background_Widget{}
    @editable{ToolTip := TT_ScoreboardSlotSettings} ScoreboardSlotSettings : CustomScoreboardSlotSetting = CustomScoreboardSlotSetting{}
    @editable{ToolTip := TT_AlwaysDisplayPersonalScore} AlwaysDisplayPersonalScore : logic = false
    @editable{ToolTip := TT_MaximumDisplayedPlayers} var MaximumDisplayedPlayers : type{_X : int where _X >= 1, _X <= 10} = 10

TT_SlotBackgroundOptions<localizes>:message = "Settings used to control the background within the scoreboard slot"
TT_TextWidgets<localizes>:message = "A collection of text blocks added within the scoreboard slot. Can be used to display various player and leaderboard values"
TT_Spacing<localizes>:message = "The distance in-between each scoreboard slot / player"
TT_DisplaySuffix<localizes>:message = "The suffix that displays at the end of the players value.\nExample: 'XP' would result in : 135XP"
TT_DisplayPrefix<localizes>:message = "The prefix that displays at the beginning of the players value.\nExample: 'Score-' would result in : Score-135"
TT_DisplayPersonalNameDifferentColor<localizes>:message = "If Enabled, will display the player's own name, a different color than other players"
TT_DisplayTopNameDifferentColor<localizes>:message = "If Enabled, will display the top player's name, a different color than other players (Overrides Personal Name)"
CustomScoreboardSlotSetting := class<concrete>():
    @editable{ToolTip := TT_SlotBackgroundOptions} SlotBackgroundOptions : Canvas_Background_Widget = Canvas_Background_Widget{}
    @editable{ToolTip := TT_TextWidgets} TextWidgets : []CustomUIScoreboardTextWidget = array{}
    @editable{ToolTip := TT_Spacing} Spacing : float = 0.0
    @editable{ToolTip := TT_DisplaySuffix} DisplaySuffix : string = ""
    @editable{ToolTip := TT_DisplayPrefix} DisplayPrefix : string = ""
    @editable{ToolTip := TT_DisplayPersonalNameDifferentColor} DisplayPersonalNameDifferentColor : ?color = false
    @editable{ToolTip := TT_DisplayTopNameDifferentColor} DisplayTopNameDifferentColor : ?color = false

TT_SBTextDisplayType<localizes>:message = "Different options for this text widget to display. Will override the text's message"
CustomUIScoreboardTextWidget := class<concrete>(CanvasTextWidget):
    @editable{ToolTip := TT_SBTextDisplayType} SBTextDisplayType : CustomUIScoreboardTextType = CustomUIScoreboardTextType.DoNotOverride

CustomUIScoreboardTextType := enum:
    DoNotOverride
    DisplayPlayerName
    DisplayScoreboardPosition
    DisplayHighestRound
    DisplayResourceValue
    DisplayRebirthLevel
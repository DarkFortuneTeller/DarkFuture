// -----------------------------------------------------------------------------
// DFRelaxActionSystem
// -----------------------------------------------------------------------------
//
// - Gameplay System that handles relaxation actions, including immersive item use
//   via Consumable Animations.
//

module DarkFuture.Gameplay

import DarkFuture.Logging.*
import DarkFuture.System.*
import DarkFuture.DelayHelper.*
import DarkFuture.Utils.{
    DFRunGuard,
    DarkFutureSendRadioEvent,
    RandRangeInclusive
}
import DarkFuture.Settings.DFSettings
import DarkFuture.Main.{
    DFTimeSkipData
}
import DarkFuture.Needs.{
    DFNerveSystem
}
import DarkFuture.Conditions.{
    DFBiocorruptionConditionSystem
}
import DarkFuture.Services.{
    DFAnimationService,
    DFGameStateService,
    DFAnimDatum,
    DFAnimType,
    DFConsumableAnimSubType,
    DFConsumableAnimDatum,
    DFPlayerStateService
}

public enum DFRelaxActionItemUseItemType {
    Invalid = 0,
    FoodJunk = 1,
    FoodSnack = 2,
    FoodMeal = 3,
    FoodSpecial = 4,
    DrinkSoda = 5,
    DrinkEnergyDrink = 6,
    DrinkCoffee = 7,
    DrinkTeaDecaf = 8,
    DrinkWater = 9,
    DrinkSpecial = 10,
    Smoke = 11,
    AlcoholBeer = 12,
    AlcoholCocktail = 13,
    AlcoholWine = 14,
    AlcoholLiquor = 15,
    AlcoholSpecial = 16,
    NarcoticMrWhitey = 17,
    NarcoticBlackLace = 18,
    NarcoticGlitter = 19,
    NarcoticVanitol = 20,
    BoosterOlDonkey = 21,
    BoosterAssKick = 22,
    BoosterJellytricity = 23,
    BoosterRAMNugs = 24,
    BoosterCapacity = 25,
    BoosterStamina = 26,
    BoosterMemory = 27,
    PharmaTraumaKit = 28,
    PharmaEmergencyCardioregulator = 29,
    PharmaImmunosuppressant = 30,
    PharmaExcelafin = 31,
    PharmaAddiquit = 32,
    PharmaEndotrisine = 33,
    NarcoticCompatibility_Juice = 34
}

public struct DFRelaxActionItemUseCachedItem {
    public let tdbid: TweakDBID;
    public let type: DFRelaxActionItemUseItemType;
}

// PlayerPuppet - Add an input listener for Relax Action and Repeat.
//
@addField(PlayerPuppet)
public let m_DarkFutureRelaxActionInputListener: ref<DarkFutureRelaxActionInputListener>;

// PlayerPuppet - Unregister for the input listener on detach.
//
@wrapMethod(PlayerPuppet)
protected cb func OnDetach() -> Bool {
    //DFProfile();
    let r: Bool = wrappedMethod();

    this.UnregisterInputListener(this.m_DarkFutureRelaxActionInputListener);
    this.m_DarkFutureRelaxActionInputListener = null;

    return r;
}

// InputContextTransitionEvents - Add the Relax Action prompt
//
@addMethod(InputContextTransitionEvents)
private final const func DarkFutureEvaluateRelaxActionInputHint(show: Bool, stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>, source: CName) -> Void {
    //DFProfile();
    let settings: ref<DFSettings> = DFSettings.Get();
    if show && settings.relaxActionHotkeyEnabled && settings.relaxActionShowInputHint {
        let inputString: String;
        // Relax
        inputString = GetLocalizedTextByKey(n"DarkFutureRelaxActionPrompt");

        this.ShowInputHint(scriptInterface, n"DFRelaxAction", source, inputString, inkInputHintHoldIndicationType.Hold, true, 127);
    } else {
        this.RemoveInputHint(scriptInterface, n"DFRelaxAction", source);
    }
}

// InputContextTransitionEvents - Show the input hint when showing the generic exploration hints.
//
@wrapMethod(InputContextTransitionEvents)
protected final const func ShowGenericExplorationInputHints(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
    //DFProfile();
    wrappedMethod(stateContext, scriptInterface);

    this.DarkFutureEvaluateRelaxActionInputHint(true, stateContext, scriptInterface, n"Locomotion");
}

// InputContextTransitionEvents - Hide the input hint when showing the generic exploration hints.
//
@wrapMethod(InputContextTransitionEvents)
protected final func RemoveGenericExplorationInputHints(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
    //DFProfile();
    wrappedMethod(stateContext, scriptInterface);

    this.DarkFutureEvaluateRelaxActionInputHint(false, stateContext, scriptInterface, n"Locomotion");
}

// Input Listener
//
public class DarkFutureRelaxActionInputListener {
    protected cb func OnAction(action: ListenerAction, consumer: ListenerActionConsumer) -> Bool {
        if Equals(ListenerAction.GetName(action), n"DFRelaxAction") && Equals(ListenerAction.GetType(action), gameinputActionType.BUTTON_HOLD_COMPLETE) {
            //DFProfile();
            DFRelaxActionSystem.Get().HandleRelaxAction();
        }
    }
}

//
//
// HUD Tooltips
//
//

// InteractionsHubGameController - On Initialize, store a copy of the controller in the RelaxActionSystem.
//
@wrapMethod(InteractionsHubGameController)
protected cb func OnInitialize() -> Bool {
    //DFProfile();
    let r: Bool = wrappedMethod();

    DFRelaxActionSystem.Get().interactionsHubGameController = this;

    return r;
}

// InteractionsHubGameController - Add a method for displaying HUD Tooltips.
//
@addMethod(InteractionsHubGameController)
public final func DarkFutureDisplayCustomTooltip(data: ref<ATooltipData>) -> Void {
    //DFProfile();
    if IsDefined(this.m_TooltipsManager) {
        let dataList: array<ref<ATooltipData>>;
        ArrayPush(dataList, data);
        this.m_TooltipsManager.ShowTooltips(dataList);
        this.m_TooltipsManager.PlayShowingAnimation();
    };
}

// InteractionsHubGameController - Add a method for hiding HUD Tooltips.
//
@addMethod(InteractionsHubGameController)
public final func DarkFutureHideCustomTooltip() -> Void {
    //DFProfile();
    if IsDefined(this.m_TooltipsManager) {
        this.m_TooltipsManager.HideTooltips();
        this.m_TooltipsManager.PlayHidingAnimation();
    }
}

// DialogHubLogicController - After all of the choice items in a Dialog Hub have spawned, check to see
//                            if a tooltip should be displayed.
//
@wrapMethod(DialogHubLogicController)
private final func UpdateDialogHubData() -> Void {
    //DFProfile();
    wrappedMethod();
    this.DarkFutureUpdateRelaxActionItemUseTooltip();
}

// dialogWidgetGameController - If the total Hub count is greater than 1 (i.e., more than just us), stop the mode.
//
@wrapMethod(dialogWidgetGameController)
private final func AdjustHubsCount(count: Int32) -> Void {
    //DFProfile();
    wrappedMethod(count);

    if count > 1 {
        DFRelaxActionSystem.Get().ForceStopRelaxActionMode();
    }
}

// DialogHubLogicController - Add a method for updating (show/hide) the custom tooltip.
//
@addMethod(DialogHubLogicController)
protected func DarkFutureUpdateRelaxActionItemUseTooltip() -> Void {
    //DFProfile();
    let shouldShowTooltip: Bool = false;
    let tooltipType: DFRelaxActionItemUseItemType;
    let i: Int32 = 0;

    let itemControllerCount: Int32 = ArraySize(this.m_itemControllers);
    while i < itemControllerCount {
        if this.m_itemControllers[i].m_isSelected && NotEquals(this.m_itemControllers[i].DarkFutureRelaxActionItemUseChoiceItemType, DFRelaxActionItemUseItemType.Invalid) {
            tooltipType = this.m_itemControllers[i].DarkFutureRelaxActionItemUseChoiceItemType;
            shouldShowTooltip = true;
            break;
        }
        i += 1;
    }

    if shouldShowTooltip {
        this.DarkFutureIsDisplayingRelaxActionItemUseTooltip = true;
        DFRelaxActionSystem.Get().OnShowRelaxActionItemUseTooltip(tooltipType);
    } else {
        this.DarkFutureIsDisplayingRelaxActionItemUseTooltip = false;
        DFRelaxActionSystem.Get().OnHideRelaxActionItemUseTooltip();
    }
}

@addField(DialogHubLogicController)
private let DarkFutureIsDisplayingRelaxActionItemUseTooltip: Bool = false;

// DialogHubLogicController - When hiding any dialog hub, hide the custom tooltip.
//
@wrapMethod(DialogHubLogicController)
public final func FadeOutItems(fadeOutTime: Float) -> Void {
    //DFProfile();
    wrappedMethod(fadeOutTime);

    if this.DarkFutureIsDisplayingRelaxActionItemUseTooltip {
        this.DarkFutureIsDisplayingRelaxActionItemUseTooltip = false;
        DFRelaxActionSystem.Get().OnHideRelaxActionItemUseTooltip();
    }
}

// DialogChoiceLogicController - Add a field on each dialog choice entry that tracks whether or not this
//                               is an Immersive Item Use choice, and of what type.
//
@addField(DialogChoiceLogicController)
public let DarkFutureRelaxActionItemUseChoiceItemType: DFRelaxActionItemUseItemType;

// DialogChoiceLogicController - When caption parts are set, catch whether or not this is a Dark Future icon
//                               with data injected into the EnumName. We use this to determine exactly which
//                               choice entry is currently selected.
//
@wrapMethod(DialogChoiceLogicController)
public final func SetCaptionParts(const argList: script_ref<[ref<InteractionChoiceCaptionPart>]>) -> Void {
    //DFProfile();
    wrappedMethod(argList);

    for captionPart in Deref(argList) {
        if Equals(captionPart.GetType(), gamedataChoiceCaptionPartType.Icon) {
            let record: wref<ChoiceCaptionIconPart_Record> = (captionPart as InteractionChoiceCaptionIconPart).iconRecord;
            this.DarkFutureRelaxActionItemUseChoiceItemType = this.GetRelaxActionItemUseChoiceTypeFromEnumName(record.EnumName());
        }
    }
}

@addMethod(DialogChoiceLogicController)
private final func GetRelaxActionItemUseChoiceTypeFromEnumName(name: CName) -> DFRelaxActionItemUseItemType {
    //DFProfile();
    switch name {
        case n"DarkFutureRelaxActionItemUseSpecialFood":
            return DFRelaxActionItemUseItemType.FoodSpecial;
        case n"DarkFutureRelaxActionItemUseMeal":
            return DFRelaxActionItemUseItemType.FoodMeal;
        case n"DarkFutureRelaxActionItemUseSnack":
            return DFRelaxActionItemUseItemType.FoodSnack;
        case n"DarkFutureRelaxActionItemUseJunkFood":
            return DFRelaxActionItemUseItemType.FoodJunk;
        case n"DarkFutureRelaxActionItemUseSpecialDrink":
            return DFRelaxActionItemUseItemType.DrinkSpecial;
        case n"DarkFutureRelaxActionItemUseWater":
            return DFRelaxActionItemUseItemType.DrinkWater;
        case n"DarkFutureRelaxActionItemUseTeaDecaf":
            return DFRelaxActionItemUseItemType.DrinkTeaDecaf;
        case n"DarkFutureRelaxActionItemUseCoffee":
            return DFRelaxActionItemUseItemType.DrinkCoffee;
        case n"DarkFutureRelaxActionItemUseEnergyDrink":
            return DFRelaxActionItemUseItemType.DrinkEnergyDrink;
        case n"DarkFutureRelaxActionItemUseSoda":
            return DFRelaxActionItemUseItemType.DrinkSoda;
        case n"DarkFutureRelaxActionItemUseCigarette":
            return DFRelaxActionItemUseItemType.Smoke;
        case n"DarkFutureRelaxActionItemUseSpecialAlcohol":
            return DFRelaxActionItemUseItemType.AlcoholSpecial;
        case n"DarkFutureRelaxActionItemUseLiquor":
            return DFRelaxActionItemUseItemType.AlcoholLiquor;
        case n"DarkFutureRelaxActionItemUseWine":
            return DFRelaxActionItemUseItemType.AlcoholWine;
        case n"DarkFutureRelaxActionItemUseCocktail":
            return DFRelaxActionItemUseItemType.AlcoholCocktail;
        case n"DarkFutureRelaxActionItemUseBeer":
            return DFRelaxActionItemUseItemType.AlcoholBeer;
        case n"DarkFutureRelaxActionItemUseMrWhitey":
            return DFRelaxActionItemUseItemType.NarcoticMrWhitey;
        case n"DarkFutureRelaxActionItemUseBlackLace":
            return DFRelaxActionItemUseItemType.NarcoticBlackLace;
        case n"DarkFutureRelaxActionItemUseGlitter":
            return DFRelaxActionItemUseItemType.NarcoticGlitter;
        case n"DarkFutureRelaxActionItemUseVanitol":
            return DFRelaxActionItemUseItemType.NarcoticVanitol;
        case n"DarkFutureRelaxActionItemUseCompatibilityJuice":
            return DFRelaxActionItemUseItemType.NarcoticCompatibility_Juice;
        case n"DarkFutureRelaxActionItemUseOlDonkey":
            return DFRelaxActionItemUseItemType.BoosterOlDonkey;
        case n"DarkFutureRelaxActionItemUseAssKick":
            return DFRelaxActionItemUseItemType.BoosterAssKick;
        case n"DarkFutureRelaxActionItemUseJellytricity":
            return DFRelaxActionItemUseItemType.BoosterJellytricity;
        case n"DarkFutureRelaxActionItemUseRAMNugs":
            return DFRelaxActionItemUseItemType.BoosterRAMNugs;
        case n"DarkFutureRelaxActionItemUseCapacityBooster":
            return DFRelaxActionItemUseItemType.BoosterCapacity;
        case n"DarkFutureRelaxActionItemUseStaminaBooster":
            return DFRelaxActionItemUseItemType.BoosterStamina;
        case n"DarkFutureRelaxActionItemUseMemoryBooster":
            return DFRelaxActionItemUseItemType.BoosterMemory;
        case n"DarkFutureRelaxActionItemUseTraumaKit":
            return DFRelaxActionItemUseItemType.PharmaTraumaKit;
        case n"DarkFutureRelaxActionItemUseEmergencyCardioregulator":
            return DFRelaxActionItemUseItemType.PharmaEmergencyCardioregulator;
        case n"DarkFutureRelaxActionItemUseImmunosuppressant":
            return DFRelaxActionItemUseItemType.PharmaImmunosuppressant;
        case n"DarkFutureRelaxActionItemUseExcelafin":
            return DFRelaxActionItemUseItemType.PharmaExcelafin;
        case n"DarkFutureRelaxActionItemUseAddiquit":
            return DFRelaxActionItemUseItemType.PharmaAddiquit;
        case n"DarkFutureRelaxActionItemUseEndotrisine":
            return DFRelaxActionItemUseItemType.PharmaEndotrisine;
        default:
            return DFRelaxActionItemUseItemType.Invalid;
    }
}

/*public class RaycastTestDelay extends DFDelayCallback {
    public let DFVehicleSleepSystem: wref<DFVehicleSleepSystem>;

    public static func Create() -> ref<DFDelayCallback> {
        //DFProfile();
        return new RaycastTestDelay();
    }

    public func InvalidateDelayID() -> Void {
        //DFProfile();
        DFRelaxActionSystem.Get().raycastTestDelayID = GetInvalidDelayID();
    }

    public func Callback() -> Void {
        //DFProfile();
        DFRelaxActionSystem.Get().RaycastTest();
    }
}*/

class DFRelaxActionSystemEventListener extends DFSystemEventListener {
    private func GetSystemInstance() -> wref<DFRelaxActionSystem> {
        //DFProfile();
        return DFRelaxActionSystem.Get();
    }
}

public final class DFRelaxActionSystem extends DFSystem {
    private let QuestsSystem: ref<QuestsSystem>;
    private let UIInventorySystem: ref<UIInventoryScriptableSystem>;
    private let TransactionSystem: ref<TransactionSystem>;
    private let AnimationService: ref<DFAnimationService>;
    private let GameStateService: ref<DFGameStateService>;
    private let BiocorruptionCondition: ref<DFBiocorruptionConditionSystem>;

    private let lastConsumedTDBID: TweakDBID;
    public let animPlaybackCountRemaining: Int32 = 0;

    private let cachedSelectedItems: array<DFRelaxActionItemUseCachedItem>;

    private let danceAllowedSetThisSession: Bool = false;

    private let factListenerRelaxActionModeChangedID: Uint32;
    private let factListenerEvaluateInventoryID: Uint32;
    private let factListenerConsumeItemID: Uint32;
    private let factListenerSetForceLastPlaybackActionID: Uint32;
    private let factListenerClearPlaybackCountActionID: Uint32;
    private let factListenerDisplayNoItemMessageActionID: Uint32;
    private let factListenerDanceID: Uint32;
    private let factListenerRelaxActionEvaluateOptionsID: Uint32;
    private let factListenerPlayBraindanceID: Uint32;

    public let interactionsHubGameController: ref<InteractionsHubGameController>;

    public let raycastTestDelayID: DelayID;

    public final static func GetInstance(gameInstance: GameInstance) -> ref<DFRelaxActionSystem> {
        //DFProfile();
        let instance: ref<DFRelaxActionSystem> = GameInstance.GetScriptableSystemsContainer(gameInstance).Get(NameOf<DFRelaxActionSystem>()) as DFRelaxActionSystem;
        return instance;
    }

    public final static func Get() -> ref<DFRelaxActionSystem> {
        //DFProfile();
        return DFRelaxActionSystem.GetInstance(GetGameInstance());
    }

    //
    //  DFSystem Required Methods
    //
    private func SetupDebugLogging() -> Void {
        //DFProfile();
        this.debugEnabled = false;
    }

    public func GetSystemToggleSettingValue() -> Bool {
        //DFProfile();
        return this.Settings.relaxActionHotkeyEnabled;
    }

    private func GetSystemToggleSettingString() -> String {
        //DFProfile();
        return "relaxActionHotkeyEnabled";
    }

    public func DoPostSuspendActions() -> Void {
        //DFProfile();
        this.UnregisterRelaxActionListener();
    }

    public func DoPostResumeActions() -> Void {
        //DFProfile();
        this.RegisterRelaxActionListener();
    }

    public func GetSystems() -> Void {
        //DFProfile();
        let gameInstance: GameInstance = GetGameInstance();
        this.UIInventorySystem = GameInstance.GetScriptableSystemsContainer(gameInstance).Get(NameOf<UIInventoryScriptableSystem>()) as UIInventoryScriptableSystem;
        this.QuestsSystem = GameInstance.GetQuestsSystem(gameInstance);
        this.TransactionSystem = GameInstance.GetTransactionSystem(gameInstance);
        this.AnimationService = DFAnimationService.GetInstance(gameInstance);
        this.GameStateService = DFGameStateService.GetInstance(gameInstance);
        this.BiocorruptionCondition = DFBiocorruptionConditionSystem.GetInstance(gameInstance);
    }

    private func GetBlackboards(attachedPlayer: ref<PlayerPuppet>) -> Void {}

    public func SetupData() -> Void {}

    /*private final func RegisterRaycastTest() -> Void {
        //DFProfile();
        RegisterDFDelayCallback(this.DelaySystem, RaycastTestDelay.Create(), this.raycastTestDelayID, 2.0);
    }*/

    /*
    public final func RaycastTest() -> Void {
        FTLog("=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=- Raycast Test");

        let geometryDescription: ref<GeometryDescriptionQuery>;
        let geometryDescriptionResult: ref<GeometryDescriptionResult>;
        let queryFilter: QueryFilter;
        let currentPosition: Vector4 = this.player.GetWorldPosition();
        QueryFilter.AddGroup(queryFilter, n"Static");
        QueryFilter.AddGroup(queryFilter, n"PlayerBlocker");
        geometryDescription = new GeometryDescriptionQuery();
        geometryDescription.AddFlag(worldgeometryDescriptionQueryFlags.DistanceVector);
        geometryDescription.filter = queryFilter;
        geometryDescription.refPosition = currentPosition;
        geometryDescription.refDirection = Vector4(0.00, 0.00, -1.00, 0.00);
        geometryDescription.primitiveDimension = Vector4(0.20, 0.10, 0.10, 0.00);
        geometryDescription.maxDistance = 0.50;
        geometryDescription.maxExtent = 0.50;
        geometryDescription.probingPrecision = 10.00;
        geometryDescription.probingMaxDistanceDiff = 0.50;
        geometryDescriptionResult = GameInstance.GetSpatialQueriesSystem(GetGameInstance()).GetGeometryDescriptionSystem().QueryExtents(geometryDescription);
        FTLog(ToString(geometryDescriptionResult.collisionNormal));

        this.RegisterRaycastTest();
    }
    */

    private func RegisterListeners() -> Void {
        //DFProfile();
        let gameInstance: GameInstance = GetGameInstance();
        this.factListenerRelaxActionModeChangedID = GameInstance.GetQuestsSystem(gameInstance).RegisterListener(this.GetRelaxActionModeFact(), this, n"OnRelaxActionModeFactSet");
        this.factListenerEvaluateInventoryID = GameInstance.GetQuestsSystem(gameInstance).RegisterListener(this.GetEvaluateInventoryFact(), this, n"OnEvaluateInventoryFactSet");
        this.factListenerConsumeItemID = GameInstance.GetQuestsSystem(gameInstance).RegisterListener(this.GetConsumeItemFact(), this, n"OnConsumeItemFactSet");
        this.factListenerSetForceLastPlaybackActionID = GameInstance.GetQuestsSystem(gameInstance).RegisterListener(this.GetSetForceLastPlaybackActionFact(), this, n"OnSetForceLastPlaybackActionFactSet");
        this.factListenerClearPlaybackCountActionID = GameInstance.GetQuestsSystem(gameInstance).RegisterListener(this.GetClearPlaybackCountActionFact(), this, n"OnClearPlaybackCountActionFactSet");
        this.factListenerDisplayNoItemMessageActionID = GameInstance.GetQuestsSystem(gameInstance).RegisterListener(this.GetDisplayNoItemMessageActionFact(), this, n"OnDisplayNoItemMessageActionFactSet");
        this.factListenerDanceID = GameInstance.GetQuestsSystem(gameInstance).RegisterListener(this.GetDanceStartFact(), this, n"OnDanceFactSet");
        this.factListenerRelaxActionEvaluateOptionsID = GameInstance.GetQuestsSystem(gameInstance).RegisterListener(this.GetRelaxActionEvaluateOptionsFact(), this, n"OnRelaxActionEvaluateOptionsFactSet");
        this.factListenerPlayBraindanceID = GameInstance.GetQuestsSystem(gameInstance).RegisterListener(this.GetPlayBraindanceFact(), this, n"OnPlayBraindanceFactSet");
    }

    private func RegisterAllRequiredDelayCallbacks() -> Void {}

    public func InitSpecific(attachedPlayer: ref<PlayerPuppet>) -> Void {
        //DFProfile();
        this.RegisterRelaxActionListener();
    }

    private func UnregisterListeners() -> Void {
        //DFProfile();
        GameInstance.GetQuestsSystem(GetGameInstance()).UnregisterListener(this.GetRelaxActionModeFact(), this.factListenerRelaxActionModeChangedID);
        this.factListenerRelaxActionModeChangedID = 0u;

        GameInstance.GetQuestsSystem(GetGameInstance()).UnregisterListener(this.GetEvaluateInventoryFact(), this.factListenerEvaluateInventoryID);
        this.factListenerEvaluateInventoryID = 0u;

        GameInstance.GetQuestsSystem(GetGameInstance()).UnregisterListener(this.GetConsumeItemFact(), this.factListenerConsumeItemID);
        this.factListenerConsumeItemID = 0u;

        GameInstance.GetQuestsSystem(GetGameInstance()).UnregisterListener(this.GetSetForceLastPlaybackActionFact(), this.factListenerSetForceLastPlaybackActionID);
        this.factListenerSetForceLastPlaybackActionID = 0u;

        GameInstance.GetQuestsSystem(GetGameInstance()).UnregisterListener(this.GetClearPlaybackCountActionFact(), this.factListenerClearPlaybackCountActionID);
        this.factListenerClearPlaybackCountActionID = 0u;

        GameInstance.GetQuestsSystem(GetGameInstance()).UnregisterListener(this.GetDisplayNoItemMessageActionFact(), this.factListenerDisplayNoItemMessageActionID);
        this.factListenerDisplayNoItemMessageActionID = 0u;

        GameInstance.GetQuestsSystem(GetGameInstance()).UnregisterListener(this.GetDanceStartFact(), this.factListenerDanceID);
        this.factListenerDanceID = 0u;

        GameInstance.GetQuestsSystem(GetGameInstance()).UnregisterListener(this.GetPlayBraindanceFact(), this.factListenerPlayBraindanceID);
        this.factListenerPlayBraindanceID = 0u;

        GameInstance.GetQuestsSystem(GetGameInstance()).UnregisterListener(this.GetRelaxActionEvaluateOptionsFact(), this.factListenerRelaxActionEvaluateOptionsID);
        this.factListenerRelaxActionEvaluateOptionsID = 0u;
    }

    public func UnregisterAllDelayCallbacks() -> Void {}
    public func OnTimeSkipStart() -> Void {}
    public func OnTimeSkipCancelled() -> Void {}
    public func OnTimeSkipBegin() -> Void {}
    public func OnTimeSkipFinished(data: DFTimeSkipData) -> Void {}
    public func OnSettingChangedSpecific(changedSettings: array<String>) -> Void {}

    //
    // Public API
    //
    public final func ForceStopRelaxActionMode() -> Void {
        //DFProfile();
        // Call when an interrupting event should gracefully shut down the Relax Action scene and choice prompts.
        this.QuestsSystem.SetFact(this.GetForceShutdownActionFact(), 1);
    }

    //
    // System-Specific Methods
    //
    private final func GetRelaxActionModeFact() -> CName {
        //DFProfile();
        return n"df_fact_relax_action_mode";
    }

    private final func GetCanStandingMeditateFact() -> CName {
        //DFProfile();
        return n"df_fact_relax_action_can_standing_meditate";
    }

    private final func GetCanKneelingMeditateFact() -> CName {
        //DFProfile();
        return n"df_fact_relax_action_can_kneeling_meditate";
    }

    private final func GetCanDanceFact() -> CName {
        //DFProfile();
        return n"df_fact_relax_action_can_dance";
    }

    private final func GetCanSitGroundFact() -> CName {
        //DFProfile();
        return n"df_fact_relax_action_can_sit_ground";
    }

    private final func GetCanSitSurfaceFact() -> CName {
        //DFProfile();
        return n"df_fact_relax_action_can_sit_surface";
    }

    private final func GetCanLieGroundFact() -> CName {
        //DFProfile();
        return n"df_fact_relax_action_can_lie_ground";
    }

    private final func GetCanPlayBraindanceFact() -> CName {
        //DFProfile();
        return n"df_fact_relax_action_can_play_braindance";
    }

    private final func GetHasMealFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_meal";
    }

    private final func GetHasSnackFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_snack";
    }

    private final func GetHasJunkFoodFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_junkfood";
    }

    private final func GetHasSpecialFoodFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_specialfood";
    }

    private final func GetHasSpecialDrinkFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_specialdrink";
    }

    private final func GetHasWaterFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_water";
    }

    private final func GetHasTeaDecafFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_tea_decaf";
    }

    private final func GetHasCoffeeFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_coffee";
    }

    private final func GetHasEnergyDrinkFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_energydrink";
    }

    private final func GetHasSodaFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_soda";
    }

    private final func GetHasCigaretteFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_cigarette";
    }

    private final func GetHasSpecialAlcoholFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_specialalcohol";
    }

    private final func GetHasLiquorFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_liquor";
    }

    private final func GetHasWineFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_wine";
    }

    private final func GetHasCocktailFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_cocktail";
    }

    private final func GetHasBeerFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_beer";
    }

    private final func GetHasMrWhiteyFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_mrwhitey";
    }

    private final func GetHasBlackLaceFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_blacklace";
    }

    private final func GetHasGlitterFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_glitter";
    }

    private final func GetHasVanitolFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_vanitol";
    }

    private final func Compatibility_GetHasJuiceFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_compatibility_has_juice";
    }

    private final func GetHasOlDonkeyFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_oldonkey";
    }

    private final func GetHasAssKickFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_asskick";
    }

    private final func GetHasJellytricityFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_jellytricity";
    }

    private final func GetHasRAMNugsFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_ramnugs";
    }

    private final func GetHasCapacityBoosterFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_capacitybooster";
    }

    private final func GetHasStaminaBoosterFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_staminabooster";
    }

    private final func GetHasMemoryBoosterFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_memorybooster";
    }

    private final func GetHasTraumaKitFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_traumakit";
    }

    private final func GetHasEmergencyCardioregulatorFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_emergencycardioregulator";
    }

    private final func GetHasImmunosuppressantFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_immunosuppressant";
    }

    private final func GetHasExcelafinFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_excelafin";
    }

    private final func GetHasAddiquitFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_addiquit";
    }

    private final func GetHasEndotrisineFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_endotrisine";
    }

    private final func GetEvaluateInventoryFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_evaluate_inventory";
    }

    private final func GetConsumeItemFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_consume";
    }

    private final func GetAnimPlaybackCountRemainingFact() -> CName {
        //DFProfile();
        return n"df_fact_anim_playback_count_remaining";
    }

    private final func GetSetForceLastPlaybackActionFact() -> CName {
        //DFProfile();
        return n"df_fact_action_set_force_last_playback";
    }

    private final func GetClearPlaybackCountActionFact() -> CName {
        //DFProfile();
        return n"df_fact_action_clear_playback_count";
    }

    private final func GetForceShutdownActionFact() -> CName {
        //DFProfile();
        return n"df_fact_action_relax_action_force_shutdown";
    }

    private final func GetHasAnyFoodFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_any_food";
    }

    private final func GetHasAnyDrinkFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_any_drink";
    }

    private final func GetHasAnyViceFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_any_vice";
    }

    private final func GetHasAnyAlcoholFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_any_alcohol";
    }

    private final func GetHasAnyNarcoticFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_any_narcotic";
    }

    private final func GetHasAnyBoosterFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_any_booster";
    }

    private final func GetHasAnyMedicationFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_any_medication";
    }

    private final func GetHasAnyItemFact() -> CName {
        //DFProfile();
        return n"df_fact_immersive_item_has_any_item";
    }

    private final func GetDisplayNoItemMessageActionFact() -> CName {
        //DFProfile();
        return n"df_fact_action_display_no_item_message";
    }

    private final func GetDanceStartFact() -> CName {
        //DFProfile();
        return n"df_fact_action_dance_start";
    }

    private final func GetPlayBraindanceFact() -> CName {
        //DFProfile();
        return n"df_fact_action_braindance_start";
    }

    private final func GetRelaxActionEvaluateOptionsFact() -> CName {
        //DFProfile();
        return n"df_fact_relax_action_evaluate_options";
    }

    public final func HandleRelaxAction() -> Void {
        //DFProfile();
        if this.Settings.relaxActionHotkeyEnabled {
            this.TryToStartRelaxActionMode();
        }
    }

    private final func OnRelaxActionModeFactSet(value: Int32) -> Void {
        //DFProfile();
        if value == 0 {
            this.AnimationService.RegisterUnsetRadioRestrictionOverrideCallback();
            this.danceAllowedSetThisSession = false;

            // When exiting Relax Action Mode, make sure to hide any tooltips.
            this.OnHideRelaxActionItemUseTooltip();
        }
    }

    private final func EvaluateInventory() -> Void {
        //DFProfile();
        DFLog(this, "[~][~][~][~][~][~][~][~][~] Evaluating inventory!");

        this.InvalidateAllItemFlagFacts();
        ArrayClear(this.cachedSelectedItems);

        let gameInstance: GameInstance = GetGameInstance();
        if !DFNerveSystem.GetInstance(gameInstance).GetHasNausea() {
            this.SetCachedItemData(DFRelaxActionItemUseItemType.FoodSpecial, n"DarkFutureRelaxActionItemUseSpecialFood", this.GetHasSpecialFoodFact(), this.GetHasAnyFoodFact());
            this.SetCachedItemData(DFRelaxActionItemUseItemType.FoodMeal, n"DarkFutureRelaxActionItemUseMeal", this.GetHasMealFact(), this.GetHasAnyFoodFact());
            this.SetCachedItemData(DFRelaxActionItemUseItemType.FoodSnack, n"DarkFutureRelaxActionItemUseSnack", this.GetHasSnackFact(), this.GetHasAnyFoodFact());
            this.SetCachedItemData(DFRelaxActionItemUseItemType.FoodJunk, n"DarkFutureRelaxActionItemUseJunkFood", this.GetHasJunkFoodFact(), this.GetHasAnyFoodFact());
        }

        this.SetCachedItemData(DFRelaxActionItemUseItemType.DrinkSpecial, n"DarkFutureRelaxActionItemUseSpecialDrink", this.GetHasSpecialDrinkFact(), this.GetHasAnyDrinkFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.DrinkWater, n"DarkFutureRelaxActionItemUseWater", this.GetHasWaterFact(), this.GetHasAnyDrinkFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.DrinkTeaDecaf, n"DarkFutureRelaxActionItemUseTeaDecaf", this.GetHasTeaDecafFact(), this.GetHasAnyDrinkFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.DrinkCoffee, n"DarkFutureRelaxActionItemUseCoffee", this.GetHasCoffeeFact(), this.GetHasAnyDrinkFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.DrinkEnergyDrink, n"DarkFutureRelaxActionItemUseEnergyDrink", this.GetHasEnergyDrinkFact(), this.GetHasAnyDrinkFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.DrinkSoda, n"DarkFutureRelaxActionItemUseSoda", this.GetHasSodaFact(), this.GetHasAnyDrinkFact());

        if !DFPlayerStateService.GetInstance(gameInstance).GetInOverdose() {
            this.SetCachedItemData(DFRelaxActionItemUseItemType.Smoke, n"DarkFutureRelaxActionItemUseCigarette", this.GetHasCigaretteFact(), this.GetHasAnyViceFact());

            this.SetCachedItemData(DFRelaxActionItemUseItemType.AlcoholSpecial, n"DarkFutureRelaxActionItemUseSpecialAlcohol", this.GetHasSpecialAlcoholFact(), this.GetHasAnyViceFact(), this.GetHasAnyAlcoholFact());
            this.SetCachedItemData(DFRelaxActionItemUseItemType.AlcoholLiquor, n"DarkFutureRelaxActionItemUseLiquor", this.GetHasLiquorFact(), this.GetHasAnyViceFact(), this.GetHasAnyAlcoholFact());
            this.SetCachedItemData(DFRelaxActionItemUseItemType.AlcoholWine, n"DarkFutureRelaxActionItemUseWine", this.GetHasWineFact(), this.GetHasAnyViceFact(), this.GetHasAnyAlcoholFact());
            this.SetCachedItemData(DFRelaxActionItemUseItemType.AlcoholCocktail, n"DarkFutureRelaxActionItemUseCocktail", this.GetHasCocktailFact(), this.GetHasAnyViceFact(), this.GetHasAnyAlcoholFact());
            this.SetCachedItemData(DFRelaxActionItemUseItemType.AlcoholBeer, n"DarkFutureRelaxActionItemUseBeer", this.GetHasBeerFact(), this.GetHasAnyViceFact(), this.GetHasAnyAlcoholFact());

            this.SetCachedItemData(DFRelaxActionItemUseItemType.NarcoticMrWhitey, n"DarkFutureRelaxActionItemUseMrWhitey", this.GetHasMrWhiteyFact(), this.GetHasAnyViceFact(), this.GetHasAnyNarcoticFact());
            this.SetCachedItemData(DFRelaxActionItemUseItemType.NarcoticBlackLace, n"DarkFutureRelaxActionItemUseBlackLace", this.GetHasBlackLaceFact(), this.GetHasAnyViceFact(), this.GetHasAnyNarcoticFact());
            this.SetCachedItemData(DFRelaxActionItemUseItemType.NarcoticGlitter, n"DarkFutureRelaxActionItemUseGlitter", this.GetHasGlitterFact(), this.GetHasAnyViceFact(), this.GetHasAnyNarcoticFact());
            this.SetCachedItemData(DFRelaxActionItemUseItemType.NarcoticVanitol, n"DarkFutureRelaxActionItemUseVanitol", this.GetHasVanitolFact(), this.GetHasAnyViceFact(), this.GetHasAnyNarcoticFact());
            this.SetCachedItemData(DFRelaxActionItemUseItemType.NarcoticCompatibility_Juice, n"DarkFutureRelaxActionItemUseCompatibilityJuice", this.Compatibility_GetHasJuiceFact(), this.GetHasAnyViceFact(), this.GetHasAnyNarcoticFact());
        }

        this.SetCachedItemData(DFRelaxActionItemUseItemType.BoosterOlDonkey, n"DarkFutureRelaxActionItemUseOlDonkey", this.GetHasOlDonkeyFact(), this.GetHasAnyBoosterFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.BoosterAssKick, n"DarkFutureRelaxActionItemUseAssKick", this.GetHasAssKickFact(), this.GetHasAnyBoosterFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.BoosterJellytricity, n"DarkFutureRelaxActionItemUseJellytricity", this.GetHasJellytricityFact(), this.GetHasAnyBoosterFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.BoosterRAMNugs, n"DarkFutureRelaxActionItemUseRAMNugs", this.GetHasRAMNugsFact(), this.GetHasAnyBoosterFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.BoosterCapacity, n"DarkFutureRelaxActionItemUseCapacityBooster", this.GetHasCapacityBoosterFact(), this.GetHasAnyBoosterFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.BoosterStamina, n"DarkFutureRelaxActionItemUseStaminaBooster", this.GetHasStaminaBoosterFact(), this.GetHasAnyBoosterFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.BoosterMemory, n"DarkFutureRelaxActionItemUseMemoryBooster", this.GetHasMemoryBoosterFact(), this.GetHasAnyBoosterFact());

        this.SetCachedItemData(DFRelaxActionItemUseItemType.PharmaTraumaKit, n"DarkFutureRelaxActionItemUseTraumaKit", this.GetHasTraumaKitFact(), this.GetHasAnyMedicationFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.PharmaEmergencyCardioregulator, n"DarkFutureRelaxActionItemUseEmergencyCardioregulator", this.GetHasEmergencyCardioregulatorFact(), this.GetHasAnyMedicationFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.PharmaImmunosuppressant, n"DarkFutureRelaxActionItemUseImmunosuppressant", this.GetHasImmunosuppressantFact(), this.GetHasAnyMedicationFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.PharmaExcelafin, n"DarkFutureRelaxActionItemUseExcelafin", this.GetHasExcelafinFact(), this.GetHasAnyMedicationFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.PharmaAddiquit, n"DarkFutureRelaxActionItemUseAddiquit", this.GetHasAddiquitFact(), this.GetHasAnyMedicationFact());
        this.SetCachedItemData(DFRelaxActionItemUseItemType.PharmaEndotrisine, n"DarkFutureRelaxActionItemUseEndotrisine", this.GetHasEndotrisineFact(), this.GetHasAnyMedicationFact());

        if this.debugEnabled {
            DFLog(this, "cachedSelectedItems: ");
            for item in this.cachedSelectedItems {
                DFLog(this, "  " + TDBID.ToStringDEBUG(item.tdbid) + ", " + ToString(item.type));
            }
        }
    }

    private final func OnEvaluateInventoryFactSet(value: Int32) -> Void {
        //DFProfile();
        if value > 0 {
            this.EvaluateInventory();

            // Allow the scene to continue.
            this.QuestsSystem.SetFact(this.GetEvaluateInventoryFact(), 0);
        }
    }

    private final func SetCachedItemData(type: DFRelaxActionItemUseItemType, tag: CName, hasItemTypeFact: CName, hasItemTypeCategoryFact: CName, opt hasItemTypeSubcategoryFact: CName) -> Void {
        //DFProfile();
        let outList: array<wref<gameItemData>>;
        let cachedItem: DFRelaxActionItemUseCachedItem;
        this.TransactionSystem.GetItemListByTag(this.player, tag, outList);

        if ArraySize(outList) > 0 {
            // TODO - Sort by best, worst
            this.QuestsSystem.SetFact(hasItemTypeFact, 1);
            this.QuestsSystem.SetFact(this.GetHasAnyItemFact(), 1);
            this.QuestsSystem.SetFact(hasItemTypeCategoryFact, 1);
            if NotEquals(hasItemTypeSubcategoryFact, n"") {
                this.QuestsSystem.SetFact(hasItemTypeSubcategoryFact, 1);
            }

            cachedItem.tdbid = outList[0].GetID().GetTDBID();
            cachedItem.type = type;
            ArrayPush(this.cachedSelectedItems, cachedItem);
        }
    }

    private final func OnConsumeItemFactSet(value: Int32) -> Void {
        //DFProfile();
        if value > 0 {
            let typeToConsume: DFRelaxActionItemUseItemType = IntEnum<DFRelaxActionItemUseItemType>(value);
            if NotEquals(typeToConsume, DFRelaxActionItemUseItemType.Invalid) {
                this.SetUpDataAndQueueAnimForItem(this.GetCachedItemTDBIDFromType(typeToConsume));

                // Hide any currently displayed tooltip.
                this.OnHideRelaxActionItemUseTooltip();
            }
        }
    }

    private final func OnSetForceLastPlaybackActionFactSet(value: Int32) -> Void {
        //DFProfile();
        if value > 0 {
            this.animPlaybackCountRemaining = 1;
            this.QuestsSystem.SetFact(this.GetAnimPlaybackCountRemainingFact(), 1);

            // Allow the graph to continue.
            this.QuestsSystem.SetFact(this.GetSetForceLastPlaybackActionFact(), 0);
        }
    }

    private final func OnClearPlaybackCountActionFactSet(value: Int32) -> Void {
        //DFProfile();
        if value > 0 {
            this.animPlaybackCountRemaining = 0;
            this.QuestsSystem.SetFact(this.GetAnimPlaybackCountRemainingFact(), 0);

            // Allow the graph to continue.
            this.QuestsSystem.SetFact(this.GetClearPlaybackCountActionFact(), 0);
        }
    }

    private final func OnDisplayNoItemMessageActionFactSet(value: Int32) -> Void {
        //DFProfile();
        if value > 0 {
            let notificationTitle: String = GetLocalizedTextByKey(n"RelaxActionNoItemMessage");
            let notificationEvent: ref<UIInGameNotificationEvent> = new UIInGameNotificationEvent();
            notificationEvent.m_notificationType = UIInGameNotificationType.GenericNotification;
            notificationEvent.m_title = notificationTitle;
            notificationEvent.m_overrideCurrentNotification = true;

            GameInstance.GetUISystem(GetGameInstance()).QueueEvent(notificationEvent);

            this.QuestsSystem.SetFact(this.GetDisplayNoItemMessageActionFact(), 0);
        }
    }

    public final func OnShowRelaxActionItemUseTooltip(type: DFRelaxActionItemUseItemType) -> Void {
        //DFProfile();
        if NotEquals(type, DFRelaxActionItemUseItemType.Invalid) {
            let tooltipData: ref<IdentifiedWrappedTooltipData> = this.GetTooltipDataFromCachedItemType(type);
            if IsDefined(this.interactionsHubGameController) && IsDefined(tooltipData) {
                this.interactionsHubGameController.DarkFutureDisplayCustomTooltip(tooltipData);
            }
        }
    }

    public final func OnHideRelaxActionItemUseTooltip() -> Void {
        //DFProfile();
        if IsDefined(this.interactionsHubGameController) {
            this.interactionsHubGameController.DarkFutureHideCustomTooltip();
        }
    }

    private final func GetTooltipDataFromCachedItemType(type: DFRelaxActionItemUseItemType) -> ref<IdentifiedWrappedTooltipData> {
        //DFProfile();
        let identifiedTooltipData: ref<IdentifiedWrappedTooltipData>;
        let item: wref<UIInventoryItem>;
        let uiInventoryItemTooltip: ref<UIInventoryItemTooltipWrapper>;

        let cachedItemTDBID: TweakDBID = this.GetCachedItemTDBIDFromType(type);

        if ItemID.IsValid(ItemID.FromTDBID(cachedItemTDBID)) {
            item = this.UIInventorySystem.GetPlayerItem(ItemID.FromTDBID(cachedItemTDBID));
            identifiedTooltipData = new IdentifiedWrappedTooltipData();

            let context: ref<ItemDisplayContextData> = ItemDisplayContextData.Make(this.player, ItemDisplayContext.Tooltip);
            context.AddTag(n"RelaxAction");

            uiInventoryItemTooltip = UIInventoryItemTooltipWrapper.Make(item, context);
            identifiedTooltipData.m_data = uiInventoryItemTooltip;
            identifiedTooltipData.m_identifier = n"itemTooltip";
            identifiedTooltipData.m_tooltipOwner = this.player.GetEntityID();
        };

        return identifiedTooltipData;
    }

    private final func GetCachedItemTDBIDFromType(type: DFRelaxActionItemUseItemType) -> TweakDBID {
        //DFProfile();
        for item in this.cachedSelectedItems {
            if Equals(item.type, type) {
                return item.tdbid;
            }
        }

        return t"";
    }

    private final func IsPlayerInAllowedStateForRelaxActionAnimation() -> Bool {
        //DFProfile();
        // By this point we already know that the player isn't moving, in an elevator, etc.
        // Only check for states that might change since we last checked.

        let gameInstance: GameInstance = GetGameInstance();

        let validGameState: Bool = this.GameStateService.IsValidGameState(this);

        let isInCombat: Bool = this.player.IsInCombat();
        let isPhoneCallActive: Bool = GameInstance.GetPhoneManager(gameInstance).IsPhoneCallActive();
        let isPlayerPursuedByNCPD: Bool = this.player.GetPreventionSystem().IsChasingPlayer();

        if validGameState &&
            !isInCombat &&
            !isPhoneCallActive &&
            !isPlayerPursuedByNCPD {
                return true;
        }

        DFLog(this, "    Returning false. State: ");
        DFLog(this, "        validGameState (expected true): " + ToString(validGameState));
        DFLog(this, "        isInCombat (expected false): "  + ToString(isInCombat));
        DFLog(this, "        isPhoneCallActive (expected false): " + ToString(isPhoneCallActive));
        DFLog(this, "        isPlayerPursuedByNCPD (expected false): " + ToString(isPlayerPursuedByNCPD));

        return false;
    }

    private final func GetAnimFromItemTDBIDIfPlaybackValid(itemTDBID: TweakDBID) -> DFAnimDatum {
        //DFProfile();
        // Grab the Consumable Animation more directly, with far fewer opportunities
        // to bail out. The assumption is that most necessary sanity checks have already
        // been performed.
        let cannotPlay: Bool = false;

        // Find the animation to queue.
        let itemRecord: wref<Item_Record> = TweakDBInterface.GetItemRecord(itemTDBID);
        let anim: DFAnimDatum = this.AnimationService.FindConsumableAnimForItem(itemRecord);

        if DFRunGuard(this.AnimationService) {
            DFLog(this, "    RETURNING: RunGuard");
            cannotPlay = true;
        }

        if !this.IsPlayerInAllowedStateForRelaxActionAnimation() {
            DFLog(this, "    RETURNING: AllowedState");
            cannotPlay = true;
        }

        if cannotPlay {
            // Failsafe
            this.QuestsSystem.SetFact(this.GetConsumeItemFact(), 0);
            // TODO - Show warning
            let invalidAnim: DFAnimDatum;
            return invalidAnim;
        }

        return anim;
    }

    private final func SetUpDataAndQueueAnimForItem(itemTDBID: TweakDBID) {
        //DFProfile();
        if !ItemID.IsValid(ItemID.FromTDBID(itemTDBID)) {
            this.QuestsSystem.SetFact(this.GetConsumeItemFact(), 0);
            return;
        }

        let anim: DFAnimDatum = this.GetAnimFromItemTDBIDIfPlaybackValid(itemTDBID);

        if NotEquals(anim.type, DFAnimType.Invalid) {
            anim.consumableAnimData.fromRelaxAction = true;

            if Equals(itemTDBID, this.lastConsumedTDBID) && this.animPlaybackCountRemaining > 0 {
                // This is a repeat playback.
            } else {
                // This is a new item, start from the beginning.
                this.animPlaybackCountRemaining = anim.consumableAnimData.maxPlaybackCount;
                this.QuestsSystem.SetFact(this.GetAnimPlaybackCountRemainingFact(), this.animPlaybackCountRemaining);
            }

            this.lastConsumedTDBID = itemTDBID;

            this.AnimationService.QueueConsumableAnim(anim);
        }
    }

    public final func OnConsumeAnimFinished() -> Void {
        //DFProfile();
        // If there are no more repeats remaining, consume the item and apply its effects.
        DFLog(this, "[~][~][~][~][~][~][~][~][~] Attempting to consume item!");

        if !this.Settings.relaxActionEnableMultiStepConsumption {
            this.animPlaybackCountRemaining = 1;
            this.QuestsSystem.SetFact(this.GetAnimPlaybackCountRemainingFact(), 1);
        }

        if this.animPlaybackCountRemaining > 0 {
            this.DecrementAnimPlaybackCountRemaining();

            if this.animPlaybackCountRemaining == 0 {
                DFLog(this, "[~][~][~][~][~][~][~][~][~] lastConsumedTDBID: " + TDBID.ToStringDEBUG(this.lastConsumedTDBID));

                // TODO Bug with SynthSnack - You cannot do this this way. You need to get the actual tag from the item and use that to select the action.
                let record: ref<Item_Record> = TweakDBInterface.GetRecord(this.lastConsumedTDBID) as Item_Record;
                if IsDefined(record) {
                    if record.TagsContains(n"Food") {
                        ItemActionsHelper.EatItem(this.player, ItemID.FromTDBID(this.lastConsumedTDBID), true);
                        DFLog(this, "[~][~][~][~][~][~][~][~][~] Item eaten!");
                    } else if record.TagsContains(n"Drink") {
                        ItemActionsHelper.DrinkItem(this.player, ItemID.FromTDBID(this.lastConsumedTDBID), true);
                        DFLog(this, "[~][~][~][~][~][~][~][~][~] Item drank!");
                    } else {
                        ItemActionsHelper.ConsumeItem(this.player, ItemID.FromTDBID(this.lastConsumedTDBID), true);
                        DFLog(this, "[~][~][~][~][~][~][~][~][~] Item consumed!");
                    }

                } else {
                    DFLog(this, "[~][~][~][~][~][~][~][~][~] ERROR: The Item_Record of lastConsumedTDBID was invalid!");
                }
            } else {
                DFLog(this, "[~][~][~][~][~][~][~][~][~] animPlaybackCountRemaining: " + ToString(this.animPlaybackCountRemaining));
            }
        }

        // Allow the scene graph to continue.
        this.QuestsSystem.SetFact(n"df_fact_immersive_item_consume", 0);
    }

    private final func OnDanceFactSet(value: Int32) -> Void {
        //DFProfile();
        if value == 1 {
            let pocketRadio: ref<PocketRadio> = this.player.GetPocketRadio();
            if !pocketRadio.IsActive() {
                let randomRadioStation: Int32 = RandRangeInclusive(0, 2);
                let stationIdx: Int32;
                if randomRadioStation == 0 {
                    stationIdx = 8; //Impulse FM
                } else if randomRadioStation == 1 {
                    stationIdx = 4; // Night FM
                } else if randomRadioStation == 2 {
                    stationIdx = 1; // Radio Vexelstrom
                }
                DarkFutureSendRadioEvent(this.player, true, true, stationIdx);
            }

            //this.player.GetStimBroadcasterComponent().CreateStimRequest(gamedataStimType.SpreadFear, 5.0, 10.0);

            this.QuestsSystem.SetFact(this.GetDanceStartFact(), 0);
        }
    }

    private final func OnPlayBraindanceFactSet(value: Int32) -> Void {
        //DFProfile();
        if value == 1 {
            ItemActionsHelper.ConsumeItem(this.player, ItemID.FromTDBID(t"Items.braindances_LizziesBDs"), true);
            this.QuestsSystem.SetFact(this.GetPlayBraindanceFact(), 0);
        }
    }

    private final func OnRelaxActionEvaluateOptionsFactSet(value: Int32) -> Void {
        //DFProfile();
        if value == 1 {
            // Dance
            if this.BiocorruptionCondition.GetHasEuphoria() && !this.player.m_pocketRadio.IsRestricted() && !this.danceAllowedSetThisSession {
                this.QuestsSystem.SetFact(this.GetCanDanceFact(), 1);
                this.danceAllowedSetThisSession = true;
            } else {
                this.QuestsSystem.SetFact(this.GetCanDanceFact(), 0);
                this.danceAllowedSetThisSession = true;
            }

            // Lizzie's Braindances
            if this.IsLizziesBDsInstalled() {
                this.QuestsSystem.SetFact(this.GetCanPlayBraindanceFact(), 1);
            } else {
                this.QuestsSystem.SetFact(this.GetCanPlayBraindanceFact(), 0);
            }

            this.EvaluateInventory();

            this.player.m_pocketRadio.DFSetRestrictionOverride(true);

            // Allow the graph to continue.
            this.QuestsSystem.SetFact(this.GetRelaxActionEvaluateOptionsFact(), 0);
        }
    }

    public final func GetAnimPlaybackCountRemaining() -> Int32 {
        //DFProfile();
        return this.animPlaybackCountRemaining;
    }

    public final func RegisterRelaxActionListener() -> Void {
        //DFProfile();
        this.player.m_DarkFutureRelaxActionInputListener = new DarkFutureRelaxActionInputListener();
        this.player.RegisterInputListener(this.player.m_DarkFutureRelaxActionInputListener);
    }

    public final func UnregisterRelaxActionListener() -> Void {
        //DFProfile();
        this.player.UnregisterInputListener(this, n"DFRelaxAction");
        this.player.m_DarkFutureRelaxActionInputListener = null;
    }

    public final func DecrementAnimPlaybackCountRemaining() -> Void {
        //DFProfile();
        this.animPlaybackCountRemaining -= 1;
        this.QuestsSystem.SetFact(this.GetAnimPlaybackCountRemainingFact(), this.animPlaybackCountRemaining);
    }

    public final func GetInRelaxActionMode() -> Bool {
        //DFProfile();
        return this.QuestsSystem.GetFact(this.GetRelaxActionModeFact()) > 0;
    }

    private final func IsPlayerInAllowedStateForRelaxActionModeEnterAndShowMessage() -> Bool {
        //DFProfile();
        let gameInstance: GameInstance = GetGameInstance();
        let bbDefs: ref<AllBlackboardDefinitions> = GetAllBlackboardDefs();

        let validGameState: Bool = this.GameStateService.IsValidGameState(this);

        let bboard: ref<IBlackboard> = GameInstance.GetBlackboardSystem(gameInstance).GetLocalInstanced(this.player.GetEntityID(), bbDefs.PlayerStateMachine);
        let upperBodyState: Int32 = bboard.GetInt(bbDefs.PlayerStateMachine.UpperBody);
        let inLoreAnimationScene: Bool = bboard.GetBool(bbDefs.PlayerStateMachine.IsInLoreAnimationScene);
        let psmLocomotion: Int32 = bboard.GetInt(bbDefs.PlayerStateMachine.Locomotion);
        let isCrouching: Bool = psmLocomotion == 1;
        let isSprinting: Bool = psmLocomotion == 2;
        let isJumping: Bool = psmLocomotion == 4;
        let isCrouchSprinting: Bool = psmLocomotion == 11;
        let isCrouchDodging: Bool = psmLocomotion == 12;
        let meleeState: Int32 = bboard.GetInt(bbDefs.PlayerStateMachine.MeleeWeapon);
        let leftRangedState: Int32 = bboard.GetInt(bbDefs.PlayerStateMachine.LeftWeapon);
        let rightRangedState: Int32 = bboard.GetInt(bbDefs.PlayerStateMachine.RightWeapon);

        let isCarryingBody: Bool = bboard.GetInt(bbDefs.PlayerStateMachine.BodyCarrying) > 0;
        let isControllingDevice: Bool = bboard.GetBool(bbDefs.PlayerStateMachine.IsControllingDevice);
        let isControllingCamera: Bool = bboard.GetBool(bbDefs.PlayerStateMachine.IsControllingCamera);
        let isForceOpeningDoor: Bool = bboard.GetBool(bbDefs.PlayerStateMachine.IsForceOpeningDoor);

        let locomotionState: gamePSMDetailedLocomotionStates = IntEnum<gamePSMDetailedLocomotionStates>(bboard.GetInt(bbDefs.PlayerStateMachine.LocomotionDetailed));
        let isLocomotionStateAllowed: Bool = Equals(locomotionState, gamePSMDetailedLocomotionStates.Stand);

        let combatGadgetState: Int32 = bboard.GetInt(bbDefs.PlayerStateMachine.CombatGadget);
        let leftHandCyberwareState: Int32 = bboard.GetInt(bbDefs.PlayerStateMachine.LeftHandCyberware);

        let isPlayerInsideElevator: Bool = bboard.GetBool(bbDefs.PlayerStateMachine.IsPlayerInsideElevator);
        let isPlayerInsideMovingElevator: Bool = bboard.GetBool(bbDefs.PlayerStateMachine.IsPlayerInsideMovingElevator);
        isPlayerInsideElevator = isPlayerInsideElevator || isPlayerInsideMovingElevator;

        let isOnGround: Bool = bboard.GetBool(bbDefs.PlayerStateMachine.IsOnGround);
        let uploadingQuickHackIDs: array<TweakDBID> = FromVariant<array<TweakDBID>>(bboard.GetVariant(bbDefs.PlayerStateMachine.UploadingQuickHackIDs));
        let isUploadingQuickhacks: Bool = ArraySize(uploadingQuickHackIDs) > 0;

        let isInCombat: Bool = this.player.IsInCombat();
        let isReplacer: Bool = this.player.IsReplacer();
        let allowedSceneTier: Bool = PlayerPuppet.GetSceneTier(this.player) <= 2;
        let isSwimming: Bool = PlayerPuppet.IsSwimming(this.player);
        let isMountedToVehicle: Bool = VehicleComponent.IsMountedToVehicle(gameInstance, this.player);

        let isPlayerInWorkspot: Bool = GameInstance.GetWorkspotSystem(gameInstance).IsActorInWorkspot(this.player);
        let isPhoneCallActive: Bool = GameInstance.GetPhoneManager(gameInstance).IsPhoneCallActive();
        let isPlayerPursuedByNCPD: Bool = this.player.GetPreventionSystem().IsChasingPlayer();

        let uiInteractionsBboard: ref<IBlackboard> = GameInstance.GetBlackboardSystem(gameInstance).Get(bbDefs.UIInteractions);
        let dialogChoiceHubs: DialogChoiceHubs = FromVariant<DialogChoiceHubs>(uiInteractionsBboard.GetVariant(bbDefs.UIInteractions.DialogChoiceHubs));
        let noDialogueChoiceHubsShown: Bool = ArraySize(dialogChoiceHubs.choiceHubs) == 0;

        if isInCombat ||
            inLoreAnimationScene ||
            isForceOpeningDoor ||
            (!isLocomotionStateAllowed && !isCrouching && !isPlayerInWorkspot && !isSprinting && !isJumping && !isCrouchSprinting && !isCrouchDodging) ||
            combatGadgetState != 0 ||
            leftHandCyberwareState != 0 ||
            isPhoneCallActive ||
            isPlayerInsideElevator ||
            !isOnGround ||
            isUploadingQuickhacks ||
            isPlayerPursuedByNCPD {
                // Show message
                let UISystem: ref<UISystem> = GameInstance.GetUISystem(GetGameInstance());
                let notificationEvent: ref<UIInGameNotificationEvent> = new UIInGameNotificationEvent();
                notificationEvent.m_notificationType = UIInGameNotificationType.ActionRestriction;
                UISystem.QueueEvent(notificationEvent);
        }

        if validGameState &&
            !isInCombat &&
            meleeState == 0 &&
            leftRangedState == 0 &&
            rightRangedState == 0 &&
            noDialogueChoiceHubsShown &&
            !isReplacer &&
            !inLoreAnimationScene &&
            !isCrouching &&
            !isCarryingBody &&
            !isControllingDevice &&
            !isControllingCamera &&
            !isForceOpeningDoor &&
            allowedSceneTier &&
            !isSwimming &&
            !isMountedToVehicle &&
            !isPlayerInWorkspot &&
            upperBodyState != 4 &&
            isLocomotionStateAllowed &&
            combatGadgetState == 0 &&
            leftHandCyberwareState == 0 &&
            !isPhoneCallActive &&
            !isPlayerInsideElevator &&
            isOnGround &&
            !isUploadingQuickhacks &&
            !isPlayerPursuedByNCPD {
                return true;
        }

        DFLog(this, "    Returning false. State: ");
        DFLog(this, "        validGameState (expected true): " + ToString(validGameState));
        DFLog(this, "        isInCombat (expected false): "  + ToString(isInCombat));
        DFLog(this, "        meleeState (expected 0): " + ToString(meleeState));
        DFLog(this, "        leftRangedState (expected 0): " + ToString(leftRangedState));
        DFLog(this, "        rightRangedState (expected 0): " + ToString(rightRangedState));
        DFLog(this, "        noDialogueChoiceHubsShown (expected true): " + ToString(noDialogueChoiceHubsShown));
        DFLog(this, "        isReplacer (expected false): "  + ToString(isReplacer));
        DFLog(this, "        inLoreAnimationScene (expected false): " + ToString(inLoreAnimationScene));
        DFLog(this, "        isCrouching (expected false): " + ToString(isCrouching));
        DFLog(this, "        isCarryingBody (expected false): " + ToString(isCarryingBody));
        DFLog(this, "        isControllingDevice (expected false): " + ToString(isControllingDevice));
        DFLog(this, "        isControllingCamera (expected false): " + ToString(isControllingCamera));
        DFLog(this, "        isForceOpeningDoor (expected false): " + ToString(isForceOpeningDoor));
        DFLog(this, "        allowedSceneTier (expected true): " + ToString(allowedSceneTier));
        DFLog(this, "        isSwimming (expected false): "  + ToString(isSwimming));
        DFLog(this, "        isMountedToVehicle (expected false): "  + ToString(isMountedToVehicle));
        DFLog(this, "        isPlayerInWorkspot (expected false): "  + ToString(isPlayerInWorkspot));
        DFLog(this, "        upperBodyState (expected != 4): " + ToString(upperBodyState));
        DFLog(this, "        isLocomotionStateAllowed (expected true): " + ToString(isLocomotionStateAllowed));
        DFLog(this, "        combatGadgetState (expected 0): " + ToString(combatGadgetState));
        DFLog(this, "        leftHandCyberwareState (expected 0): " + ToString(leftHandCyberwareState));
        DFLog(this, "        isPhoneCallActive (expected false): " + ToString(isPhoneCallActive));
        DFLog(this, "        isPlayerInsideElevator (expected false): " + ToString(isPlayerInsideElevator));
        DFLog(this, "        isOnGround (expected true): " + ToString(isOnGround));
        DFLog(this, "        isUploadingQuickhacks (expected false): " + ToString(isUploadingQuickhacks));
        DFLog(this, "        isPlayerPursuedByNCPD (expected false): " + ToString(isPlayerPursuedByNCPD));

        return false;
    }

    private final func TryToStartRelaxActionMode() -> Void {
        //DFProfile();
        DFLog(this, "[~][~][~][~][~][~][~][~][~][~]");
        DFLog(this, "[~][~][~][~][~][~][~][~][~][~]");
        DFLog(this, "[~][~][~][~][~][~][~][~][~][~] Starting Relax Action Mode!");
        DFLog(this, "[~][~][~][~][~][~][~][~][~][~]");
        DFLog(this, "[~][~][~][~][~][~][~][~][~][~]");

        if this.IsPlayerInAllowedStateForRelaxActionModeEnterAndShowMessage() {
            this.QuestsSystem.SetFact(this.GetRelaxActionModeFact(), 1);
        }
    }

    private final func InvalidateAllItemFlagFacts() -> Void {
        //DFProfile();
        this.QuestsSystem.SetFact(this.GetHasAnyItemFact(), 0);

        this.QuestsSystem.SetFact(this.GetHasAnyFoodFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasAnyDrinkFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasAnyViceFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasAnyAlcoholFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasAnyNarcoticFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasAnyBoosterFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasAnyMedicationFact(), 0);

        this.QuestsSystem.SetFact(this.GetHasSpecialFoodFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasMealFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasSnackFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasJunkFoodFact(), 0);

        this.QuestsSystem.SetFact(this.GetHasSpecialDrinkFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasWaterFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasTeaDecafFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasCoffeeFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasEnergyDrinkFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasSodaFact(), 0);

        this.QuestsSystem.SetFact(this.GetHasCigaretteFact(), 0);

        this.QuestsSystem.SetFact(this.GetHasSpecialAlcoholFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasLiquorFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasWineFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasCocktailFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasBeerFact(), 0);

        this.QuestsSystem.SetFact(this.GetHasMrWhiteyFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasBlackLaceFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasGlitterFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasVanitolFact(), 0);
        this.QuestsSystem.SetFact(this.Compatibility_GetHasJuiceFact(), 0);

        this.QuestsSystem.SetFact(this.GetHasOlDonkeyFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasAssKickFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasJellytricityFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasRAMNugsFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasCapacityBoosterFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasStaminaBoosterFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasMemoryBoosterFact(), 0);

        this.QuestsSystem.SetFact(this.GetHasTraumaKitFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasImmunosuppressantFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasEmergencyCardioregulatorFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasExcelafinFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasAddiquitFact(), 0);
        this.QuestsSystem.SetFact(this.GetHasEndotrisineFact(), 0);
    }

    //
    // World Interactions
    //
    public final func ShowDumDumBlackLaceInhalerTooltip() -> Void {
        //DFProfile();
        this.OnShowRelaxActionItemUseTooltip(DFRelaxActionItemUseItemType.NarcoticBlackLace);
    }

    //
    //  Lizzie's BDs Detection
    //

    @if(ModuleExists("LizziesBDs.Main"))
    private final func IsLizziesBDsInstalled() -> Bool {
        //DFProfile();
        return true;
    }

    @if(!ModuleExists("LizziesBDs.Main"))
    private final func IsLizziesBDsInstalled() -> Bool {
        //DFProfile();
        return false;
    }
}

// -----------------------------------------------------------------------------
// DFMainSystem
// -----------------------------------------------------------------------------
//
// - The Dark Future Main System.
// - Handles mod-wide system startup and shutdown.
//

module DarkFuture.Main

import DarkFuture.Logging.*
import DarkFuture.Settings.*
import DarkFuture.System.DFSystem
import DarkFuture.Services.{
    DFGameStateService,
    DFCyberwareService,
    DFNotificationService,
    DFPlayerStateService,
    DFAnimationService,
    DFCrashAnimationService,
    DFWithdrawalAnimationService
}
import DarkFuture.Gameplay.{
    DFAlwaysOnEffects,
    DFCarryWeight,
    DFInteractionSystem,
    DFVehicleSleepSystem,
    DFVehicleSummonSystem,
    DFRandomEncounterSystem,
    DFStashCraftingSystem,
    DFModCompatSystem,
    DFBlackoutSystem,
    DFImpairedDrivingSystem,
    DFRelaxActionSystem
}
import DarkFuture.Needs.{
    DFHydrationSystem,
    DFNutritionSystem,
    DFEnergySystem,
    DFNerveSystem
}
import DarkFuture.Addictions.{
    DFAlcoholAddictionSystem,
    DFNicotineAddictionSystem,
    DFNarcoticAddictionSystem
}
import DarkFuture.Conditions.{
    DFInjuryConditionSystem,
    DFHumanityLossConditionSystem,
    DFBiocorruptionConditionSystem
}
import DarkFuture.UI.{
    DFHUDSystem,
    DFRevisedBackpackUISystem
}

//#IF FEATURE:DARK_FUTURE_GENERAL
public struct DFNeedChangeDatum {
    public let value: Float;
    public let delayedValue: Float;
    public let floor: Float;
    public let ceiling: Float;
    public let showLock: Bool;
    public let overcharge: Float;
}

public struct DFNeedsDatum {
    public let hydration: DFNeedChangeDatum;
    public let nutrition: DFNeedChangeDatum;
    public let energy: DFNeedChangeDatum;
//#ENDIF FEATURE:DARK_FUTURE_GENERAL

    //#IF FEATURE:NERVE
    public let nerve: DFNeedChangeDatum;
    //#ENDIF FEATURE:NERVE

//#IF FEATURE:DARK_FUTURE_GENERAL
}
//#ENDIF FEATURE:DARK_FUTURE_GENERAL

//#IF FEATURE:ADDICTIONS
public struct DFAddictionUpdateDatum {
    public let addictionAmount: Float;
    public let addictionAmountAsPercentage: Float;
    public let addictionStage: Int32;
    public let withdrawalLevel: Int32;
    public let remainingBackoffDuration: Float;
    public let remainingWithdrawalDuration: Float;
    public let isWithdrawalLevelWorsened: Bool;
}

public struct DFAddictionDatum {
    public let alcohol: DFAddictionUpdateDatum;
    public let nicotine: DFAddictionUpdateDatum;
    public let narcotic: DFAddictionUpdateDatum;
    public let newAddictionTreatmentDuration: Float;
}
//#ENDIF FEATURE:ADDICTIONS

//#IF FEATURE:HUMANITY_LOSS
public struct DFHumanityLossDatum {
    public let newTimeUntilNextCyberpsychosisAllowed: Float;
    public let newEndotrisineDuration: Float;
}
//#ENDIF FEATURE:HUMANITY_LOSS

//#IF FEATURE:BIOCORRUPTION
public struct DFBiocorruptionDatum {
    public let newCrashDuration: Float;
    public let newCrashStackCount: Uint32;
    public let highestCrashStackCount: Uint32;
    public let newTimeUntilRestless: Float;
    public let isRestless: Bool;
    public let crashOccuredDuringTimeskip: Bool;
}
//#ENDIF FEATURE:BIOCORRUPTION

//#IF FEATURE:BASIC_NEEDS
public struct DFEnergyChangePreview {
    public let change: Float;
    public let wouldCrash: Bool;
    public let indeterminate: Bool;
}

public struct DFFutureHoursData {
    public let futureNeedsData: array<DFNeedsDatum>;
//#ENDIF FEATURE:BASIC_NEEDS

    //#IF FEATURE:ADDICTIONS
    public let futureAddictionData: array<DFAddictionDatum>;
    //#ENDIF FEATURE:ADDICTIONS

    //#IF FEATURE:HUMANITY_LOSS
    public let futureHumanityLossData: array<DFHumanityLossDatum>;
    //#ENDIF FEATURE:HUMANITY_LOSS

    //#IF FEATURE:BIOCORRUPTION
    public let futureBiocorruptionData: array<DFBiocorruptionDatum>;
    //#ENDIF FEATURE:BIOCORRUPTION

//#IF FEATURE:BASIC_NEEDS
}
//#ENDIF FEATURE:BASIC_NEEDS

//#IF FEATURE:NERVE
public struct DFNerveChangePreview {
    public let change: Float;
    public let indeterminate: Bool;
}
//#ENDIF FEATURE:NERVE

public enum DFTimeSkipType {
    None = 0,
    TimeSkip = 1,
    FullSleep = 2,
    LimitedSleep = 3,
    Blackout = 4
}

public struct DFTimeSkipData {
    //#IF FEATURE:DARK_FUTURE_GENERAL
    public let targetNeedValues: DFNeedsDatum;
    //#ENDIF FEATURE:DARK_FUTURE_GENERAL

    //#IF FEATURE:ADDICTIONS
    public let targetAddictionValues: DFAddictionDatum;
    //#ENDIF FEATURE:ADDICTIONS

    //#IF FEATURE:HUMANITY_LOSS
    public let targetHumanityLossValues: DFHumanityLossDatum;
    //#ENDIF FEATURE:HUMANITY_LOSS

    //#IF FEATURE:BIOCORRUPTION
    public let targetBiocorruptionValues: DFBiocorruptionDatum;
    //#ENDIF FEATURE:BIOCORRUPTION

    public let hoursSkipped: Int32;
    public let timeSkipType: DFTimeSkipType;
    public let skipSevereNeedMessage: Bool;
}

//#IF FEATURE:ADDICTIONS
public enum DFAddictionProxyEffectType {
    Invalid = 0,
    Nicotine = 1,
    Alcohol = 2,
    Narcotic = 3
}
//#ENDIF FEATURE:ADDICTIONS

@wrapMethod(RadialWheelController)
protected cb func OnLateInit(evt: ref<LateInit>) -> Bool {
    //DFProfile();
    wrappedMethod(evt);

    // Now that we know that the Radial Wheel is done initializing, it's now safe to act on systems
    // that might apply status effects.
    DFMainSystem.Get().OnRadialWheelLateInitDone();

    //#IF FEATURE:HUD_NEEDS
    let widgetSlot: ref<inkWidget> = inkWidgetRef.Get(this.statusEffects.slotAnchorRef);
    DFHUDSystem.Get().SetRadialWheelStatusEffectListWidget(widgetSlot);
    //#ENDIF FEATURE:HUD_NEEDS
}

@wrapMethod(DeathMenuGameController)
protected cb func OnInitialize() -> Bool {
    //DFProfile();
    wrappedMethod();

    let mainSystem: ref<DFMainSystem> = DFMainSystem.Get();
    mainSystem.DispatchPlayerDeathEvent();
}

public class MainSystemPlayerDeathEvent extends CallbackSystemEvent {
    public static func Create() -> ref<MainSystemPlayerDeathEvent> {
        //DFProfile();
        return new MainSystemPlayerDeathEvent();
    }
}

public class MainSystemTimeSkipStartEvent extends CallbackSystemEvent {
    public static func Create() -> ref<MainSystemTimeSkipStartEvent> {
        //DFProfile();
        return new MainSystemTimeSkipStartEvent();
    }
}

public class MainSystemTimeSkipCancelledEvent extends CallbackSystemEvent {
    public static func Create() -> ref<MainSystemTimeSkipCancelledEvent> {
        //DFProfile();
        return new MainSystemTimeSkipCancelledEvent();
    }
}

public class MainSystemTimeSkipBeginEvent extends CallbackSystemEvent {
    public static func Create() -> ref<MainSystemTimeSkipBeginEvent> {
        //DFProfile();
        return new MainSystemTimeSkipBeginEvent();
    }
}

public class MainSystemTimeSkipFinishedEvent extends CallbackSystemEvent {
    private let data: DFTimeSkipData;

    public func GetData() -> DFTimeSkipData {
        //DFProfile();
        return this.data;
    }

    public static func Create(data: DFTimeSkipData) -> ref<MainSystemTimeSkipFinishedEvent> {
        //DFProfile();
        let event: ref<MainSystemTimeSkipFinishedEvent> = new MainSystemTimeSkipFinishedEvent();
        event.data = data;
        return event;
    }
}

public class MainSystemItemConsumedEvent extends CallbackSystemEvent {
    private let itemRecord: wref<Item_Record>;
    private let animateUI: Bool;
    private let noAnimation: Bool;

    public func GetItemRecord() -> wref<Item_Record> {
        //DFProfile();
        return this.itemRecord;
    }

    public func GetAnimateUI() -> Bool {
        //DFProfile();
        return this.animateUI;
    }

    public func GetNoAnimation() -> Bool {
        //DFProfile();
        return this.noAnimation;
    }

    public static func Create(itemRecord: wref<Item_Record>, animateUI: Bool, noAnimation: Bool) -> ref<MainSystemItemConsumedEvent> {
        //DFProfile();
        let event: ref<MainSystemItemConsumedEvent> = new MainSystemItemConsumedEvent();
        event.itemRecord = itemRecord;
        event.animateUI = animateUI;
        event.noAnimation = noAnimation;
        return event;
    }
}

public class MainSystemLifecycleInitEvent extends CallbackSystemEvent {
    public static func Create() -> ref<MainSystemLifecycleInitEvent> {
        //DFProfile();
        return new MainSystemLifecycleInitEvent();
    }
}

public class MainSystemLifecycleInitDoneEvent extends CallbackSystemEvent {
    public static func Create() -> ref<MainSystemLifecycleInitDoneEvent> {
        //DFProfile();
        return new MainSystemLifecycleInitDoneEvent();
    }
}

public class MainSystemLifecycleResumeEvent extends CallbackSystemEvent {
    public static func Create() -> ref<MainSystemLifecycleResumeEvent> {
        //DFProfile();
        return new MainSystemLifecycleResumeEvent();
    }
}

public class MainSystemLifecycleResumeDoneEvent extends CallbackSystemEvent {
    public static func Create() -> ref<MainSystemLifecycleResumeDoneEvent> {
        //DFProfile();
        return new MainSystemLifecycleResumeDoneEvent();
    }
}

public class MainSystemLifecycleSuspendEvent extends CallbackSystemEvent {
    public static func Create() -> ref<MainSystemLifecycleSuspendEvent> {
        //DFProfile();
        return new MainSystemLifecycleSuspendEvent();
    }
}

public class MainSystemLifecycleSuspendDoneEvent extends CallbackSystemEvent {
    public static func Create() -> ref<MainSystemLifecycleSuspendDoneEvent> {
        //DFProfile();
        return new MainSystemLifecycleSuspendDoneEvent();
    }
}

class DFMainSystemEventListeners extends ScriptableService {
    private func GetSystemInstance() -> wref<DFMainSystem> {
        //DFProfile();
        return DFMainSystem.Get();
    }

    public cb func OnLoad() {
        //DFProfile();
        GameInstance.GetCallbackSystem().RegisterCallback(NameOf<SettingChangedEvent>(), this, n"OnSettingChangedEvent", true);
    }

    private cb func OnSettingChangedEvent(event: ref<SettingChangedEvent>) {
        //DFProfile();
        this.GetSystemInstance().OnSettingChanged(event.GetData());
    }
}

public final class DFMainSystem extends ScriptableSystem {
    private let debugEnabled: Bool = false;

    public let player: ref<PlayerPuppet>;

    // Callback Handles
    private let playerAttachedCallbackID: Uint32;

    private let lateInitDone: Bool = false;

    // Version tracking
    private const let version: Float = 3.0;
    private persistent let lastKnownVersion: Float = 0.0;
    private persistent let hasShownActivationMessage: Bool = false;
    private persistent let hasShownUpgradeMessage_20: Bool = false;
    private persistent let hasShownUpgradeMessage_30: Bool = false;


    public final static func GetInstance(gameInstance: GameInstance) -> ref<DFMainSystem> {
        //DFProfile();
        let instance: ref<DFMainSystem> = GameInstance.GetScriptableSystemsContainer(gameInstance).Get(NameOf<DFMainSystem>()) as DFMainSystem;
        return instance;
    }

    public final static func Get() -> ref<DFMainSystem> {
        //DFProfile();
        return DFMainSystem.GetInstance(GetGameInstance());
    }

    //
    //  Startup and Shutdown
    //
    public func OnAttach() -> Void {
        //DFProfile();
        DFLogNoSystem(this.debugEnabled, this, "OnAttach");
        this.playerAttachedCallbackID = GameInstance.GetPlayerSystem(GetGameInstance()).RegisterPlayerPuppetAttachedCallback(this, n"PlayerAttachedCallback");
    }

    private final func PlayerAttachedCallback(playerPuppet: ref<GameObject>) -> Void {
        //DFProfile();
        if IsDefined(playerPuppet) {
            DFLogNoSystem(this.debugEnabled, this, "PlayerAttachedCallback playerPuppet TweakDBID: " + TDBID.ToStringDEBUG((playerPuppet as PlayerPuppet).GetRecord().GetID()));
            this.player = playerPuppet as PlayerPuppet;

            // Player Replacer / Act 2 Handling - If Late Init is already Done, start all systems.
            if this.lateInitDone {
                this.StartAll();

                //#IF FEATURE:DARK_FUTURE_GENERAL
                this.RefreshAlwaysOnEffects();
                //#ENDIF FEATURE:DARK_FUTURE_GENERAL
            }
        }
    }

    public final func OnRadialWheelLateInitDone() -> Void {
        //DFProfile();
        if !this.lateInitDone {
            this.lateInitDone = true;
            this.StartAll();

            //#IF FEATURE:DARK_FUTURE_GENERAL
            this.RefreshAlwaysOnEffects();
            //#ENDIF FEATURE:DARK_FUTURE_GENERAL
        }
    }

    // Initialize and resume in dependency order, then suspend in reverse order.
    private final func GetManagedSystems(gameInstance: GameInstance) -> array<ref<DFSystem>> {
        //DFProfile();
        let systems: array<ref<DFSystem>>;

        // Services
        ArrayPush(systems, DFGameStateService.GetInstance(gameInstance));
        ArrayPush(systems, DFNotificationService.GetInstance(gameInstance));
        ArrayPush(systems, DFPlayerStateService.GetInstance(gameInstance));
        ArrayPush(systems, DFAnimationService.GetInstance(gameInstance));
        ArrayPush(systems, DFCrashAnimationService.GetInstance(gameInstance));
        ArrayPush(systems, DFWithdrawalAnimationService.GetInstance(gameInstance));

        // Gameplay Systems
        ArrayPush(systems, DFVehicleSleepSystem.GetInstance(gameInstance));
        ArrayPush(systems, DFVehicleSummonSystem.GetInstance(gameInstance));
        ArrayPush(systems, DFInteractionSystem.GetInstance(gameInstance));
        ArrayPush(systems, DFStashCraftingSystem.GetInstance(gameInstance));
        ArrayPush(systems, DFRandomEncounterSystem.GetInstance(gameInstance));
        ArrayPush(systems, DFRelaxActionSystem.GetInstance(gameInstance));

        // Energy can request a blackout during InitSpecific.
        ArrayPush(systems, DFBlackoutSystem.GetInstance(gameInstance));

        // Basic Needs
        ArrayPush(systems, DFHydrationSystem.GetInstance(gameInstance));
        ArrayPush(systems, DFNutritionSystem.GetInstance(gameInstance));
        ArrayPush(systems, DFEnergySystem.GetInstance(gameInstance));

        // Impaired Driving (Depends on Energy System start-up)
        ArrayPush(systems, DFImpairedDrivingSystem.GetInstance(gameInstance));

        // Addictions
        ArrayPush(systems, DFAlcoholAddictionSystem.GetInstance(gameInstance));
        ArrayPush(systems, DFNicotineAddictionSystem.GetInstance(gameInstance));
        ArrayPush(systems, DFNarcoticAddictionSystem.GetInstance(gameInstance));

        // Cyberware Service
        ArrayPush(systems, DFCyberwareService.GetInstance(gameInstance));

        // Conditions
        ArrayPush(systems, DFInjuryConditionSystem.GetInstance(gameInstance));
        ArrayPush(systems, DFHumanityLossConditionSystem.GetInstance(gameInstance));
        ArrayPush(systems, DFBiocorruptionConditionSystem.GetInstance(gameInstance));

        // Nerve
        ArrayPush(systems, DFNerveSystem.GetInstance(gameInstance));

        // UI
        ArrayPush(systems, DFHUDSystem.GetInstance(gameInstance));
        ArrayPush(systems, DFRevisedBackpackUISystem.GetInstance(gameInstance));

        // Compatibility
        ArrayPush(systems, DFModCompatSystem.GetInstance(gameInstance));

        return systems;
    }

    private final func StartAll() -> Void {
        //DFProfile();
        let gameInstance: GameInstance = GetGameInstance();
        if !IsDefined(this.player) {
            DFLogNoSystem(DFSystemlessDebugEnabled(), this, "ERROR: PLAYER NOT DEFINED ON DFMainSystem:StartAll()", DFLogLevel.Error);
            return;
        }
        DFLogNoSystem(this.debugEnabled, this, "!!!!! DFMainSystem:StartAll !!!!!");

        //#IF !ENV:REDSCRIPT
        //GameInstance.GetQuestsSystem(gameInstance).SetFact(n"df_fact_is_modio_build", 1);
        //#ENDIF !ENV:REDSCRIPT

        // Settings
        DFSettings.GetInstance(gameInstance).Init(this.player);

        // Lifecycle Hook - Start
        this.DispatchLifecycleInitEvent();

        //#IF FEATURE:DARK_FUTURE_GENERAL
        // Perform pre-start tasks.
        this.DoPreStartUpTasks();
        //#ENDIF FEATURE:DARK_FUTURE_GENERAL

        for system in this.GetManagedSystems(gameInstance) {
            system.Init(this.player);
        }

        // Reconcile settings changes
        DFSettings.GetInstance(gameInstance).ReconcileSettings();

        // Lifecycle Hook - Done
        this.DispatchLifecycleInitDoneEvent();

        //#IF FEATURE:BASIC_NEEDS
        // Invalid Config Check
        this.CheckForInvalidConfiguration();
        //#ENDIF FEATURE:BASIC_NEEDS

        //#IF FEATURE:DARK_FUTURE_GENERAL
        // Codex Entries
        this.UpdateCodexEntries();

        // Activation Message
        this.TryToShowActivationMessageAndBars();

        // Maintenance
        this.DoStartUpMaintenanceTasks();

        // Version Updates
        if this.lastKnownVersion < 2.0 {
            this.Perform20UpgradeTasks();
            this.TryToInfer20Upgrade();
        }
        //#ENDIF FEATURE:DARK_FUTURE_GENERAL

        //#IF FEATURE:UPDATE_VIDEOS
        if this.lastKnownVersion < 3.0 {
            this.Perform30UpgradeTasks();
        }
        //#ENDIF FEATURE:UPDATE_VIDEOS

        this.lastKnownVersion = this.version;

        //#IF FEATURE:DARK_FUTURE_GENERAL
        this.SetDarkFutureEnabledFact(gameInstance, true);
        //#ENDIF FEATURE:DARK_FUTURE_GENERAL

        //#IF FEATURE:CONSUMABLE_ANIMS
        DFAnimationService.GetInstance(gameInstance).InitializeConsumableAnimationQuest();
        //#ENDIF FEATURE:CONSUMABLE_ANIMS
    }

    private final func ResumeAll() -> Void {
        //DFProfile();
        DFLogNoSystem(this.debugEnabled, this, "!!!!! DFMainSystem:ResumeAll !!!!!");
        let gameInstance: GameInstance = GetGameInstance();

        // Lifecycle Hook - Start
        this.DispatchLifecycleResumeEvent();

        for system in this.GetManagedSystems(gameInstance) {
            system.Resume();
        }

        // Lifecycle Hook - Done
        this.DispatchLifecycleResumeDoneEvent();

        //#IF FEATURE:BASIC_NEEDS
        // Invalid Config Check
        this.CheckForInvalidConfiguration();
        //#ENDIF FEATURE:BASIC_NEEDS

        //#IF FEATURE:DARK_FUTURE_GENERAL
        this.SetDarkFutureEnabledFact(gameInstance, true);
        //#ENDIF FEATURE:DARK_FUTURE_GENERAL
    }

    private final func SuspendAll() -> Void {
        //DFProfile();
        DFLogNoSystem(this.debugEnabled, this, "!!!!! DFMainSystem:SuspendAll !!!!!");

        let gameInstance: GameInstance = GetGameInstance();

        // Lifecycle Hook - Start
        this.DispatchLifecycleSuspendEvent();

        let systems: array<ref<DFSystem>> = this.GetManagedSystems(gameInstance);
        let i: Int32 = ArraySize(systems) - 1;
        while i >= 0 {
            systems[i].Suspend();
            i -= 1;
        }

        // Lifecycle Hook - Done
        this.DispatchLifecycleSuspendDoneEvent();

        //#IF FEATURE:DARK_FUTURE_GENERAL
        this.SetDarkFutureEnabledFact(gameInstance, false);
        //#ENDIF FEATURE:DARK_FUTURE_GENERAL
    }

    public final func OnSettingChanged(changedSettings: array<String>) -> Void {
        //DFProfile();
        let settings: ref<DFSettings> = DFSettings.Get();

        //#IF FEATURE:DARK_FUTURE_GENERAL
        if DFAlwaysOnEffects.ShouldRefresh(changedSettings) {
            this.RefreshAlwaysOnEffects();
        }
        //#ENDIF FEATURE:DARK_FUTURE_GENERAL

        if ArrayContains(changedSettings, "mainSystemEnabled") {
            if settings.mainSystemEnabled {
                this.ResumeAll();
            } else {
                this.SuspendAll();
            }

            //#IF FEATURE:DARK_FUTURE_GENERAL
            this.RefreshAlwaysOnEffects();
            //#ENDIF FEATURE:DARK_FUTURE_GENERAL
        }
    }

    public final func DispatchPlayerDeathEvent() -> Void {
        //DFProfile();
        DFLogNoSystem(this.debugEnabled, this, "!!!!! DFMainSystem:DispatchPlayerDeathEvent !!!!!");
        GameInstance.GetCallbackSystem().DispatchEvent(MainSystemPlayerDeathEvent.Create());
    }

    public final func DispatchTimeSkipStartEvent() -> Void {
        //DFProfile();
        GameInstance.GetCallbackSystem().DispatchEvent(MainSystemTimeSkipStartEvent.Create());
    }

    public final func DispatchTimeSkipCancelledEvent() -> Void {
        //DFProfile();
        GameInstance.GetCallbackSystem().DispatchEvent(MainSystemTimeSkipCancelledEvent.Create());
    }

    public final func DispatchTimeSkipBeginEvent() -> Void {
        //DFProfile();
        GameInstance.GetCallbackSystem().DispatchEvent(MainSystemTimeSkipBeginEvent.Create());
    }

    public final func DispatchTimeSkipFinishedEvent(data: DFTimeSkipData) -> Void {
        //DFProfile();
        GameInstance.GetCallbackSystem().DispatchEvent(MainSystemTimeSkipFinishedEvent.Create(data));
    }

    public final func DispatchItemConsumedEvent(itemRecord: wref<Item_Record>, animateUI: Bool, opt noAnimation: Bool) -> Void {
        //DFProfile();
        GameInstance.GetCallbackSystem().DispatchEvent(MainSystemItemConsumedEvent.Create(itemRecord, animateUI, noAnimation));
    }

    //
    //  Lifecycle Events for Dark Future Add-Ons and Mods
    //
    public final func DispatchLifecycleInitEvent() -> Void {
        //DFProfile();
        GameInstance.GetCallbackSystem().DispatchEvent(MainSystemLifecycleInitEvent.Create());
    }

    public final func DispatchLifecycleInitDoneEvent() -> Void {
        //DFProfile();
        GameInstance.GetCallbackSystem().DispatchEvent(MainSystemLifecycleInitDoneEvent.Create());
    }

    public final func DispatchLifecycleResumeEvent() -> Void {
        //DFProfile();
        GameInstance.GetCallbackSystem().DispatchEvent(MainSystemLifecycleResumeEvent.Create());
    }

    public final func DispatchLifecycleResumeDoneEvent() -> Void {
        //DFProfile();
        GameInstance.GetCallbackSystem().DispatchEvent(MainSystemLifecycleResumeDoneEvent.Create());
    }

    public final func DispatchLifecycleSuspendEvent() -> Void {
        //DFProfile();
        GameInstance.GetCallbackSystem().DispatchEvent(MainSystemLifecycleSuspendEvent.Create());
    }

    public final func DispatchLifecycleSuspendDoneEvent() -> Void {
        //DFProfile();
        GameInstance.GetCallbackSystem().DispatchEvent(MainSystemLifecycleSuspendDoneEvent.Create());
    }

    //#IF FEATURE:DARK_FUTURE_GENERAL
    //
    //  Dark Future Initialization and Maintenance
    //
    private final func GetDarkFutureEnabledFact() -> CName {
        //DFProfile();
        return n"dark_future_enabled";
    }

    private final func SetDarkFutureEnabledFact(gameInstance: GameInstance, enabled: Bool) -> Void {
        //DFProfile();
        GameInstance.GetQuestsSystem(gameInstance).SetFact(this.GetDarkFutureEnabledFact(), enabled ? 1 : 0);
    }

    private final func RefreshAlwaysOnEffects() -> Void {
        //DFProfile();
        DFAlwaysOnEffects.Refresh(this.player, this.debugEnabled);
    }

    public final func UpdateCodexEntries() -> Void {
        //DFProfile();
        DFCodex.UpdateEntries();
    }

    private final func DoPreStartUpTasks() -> Void {
        //DFProfile();
        this.UpdateEnums();
    }

    private final func UpdateEnums() -> Void {
        //DFProfile();
        let largestConst: Int64;
    //#ENDIF FEATURE:DARK_FUTURE_GENERAL

        //#IF FEATURE:CONDITIONS_BASE
        // Extend the base game gamedataProficiencyType enum.
        largestConst = EnumGetMax(n"gamedataProficiencyType");
        Reflection.GetEnum(n"gamedataProficiencyType").AddConstant(n"DarkFutureHumanityLoss", largestConst + Cast<Int64>(1));
        Reflection.GetEnum(n"gamedataProficiencyType").AddConstant(n"DarkFutureInjury", largestConst + Cast<Int64>(2));
        Reflection.GetEnum(n"gamedataProficiencyType").AddConstant(n"DarkFutureBiocorruption", largestConst + Cast<Int64>(3));
        //#ENDIF FEATURE:CONDITIONS_BASE

    //#IF FEATURE:DARK_FUTURE_GENERAL
        // Extend the base game UIInventoryItemWeaponBarsType enum.
        largestConst = EnumGetMax(n"UIInventoryItemWeaponBarsType");
        Reflection.GetEnum(n"UIInventoryItemWeaponBarsType").AddConstant(n"DarkFutureAlcohol", largestConst + Cast<Int64>(1));
        Reflection.GetEnum(n"UIInventoryItemWeaponBarsType").AddConstant(n"DarkFutureNicotine", largestConst + Cast<Int64>(2));
        Reflection.GetEnum(n"UIInventoryItemWeaponBarsType").AddConstant(n"DarkFutureCaffeinated", largestConst + Cast<Int64>(3));
        Reflection.GetEnum(n"UIInventoryItemWeaponBarsType").AddConstant(n"DarkFutureNarcotic", largestConst + Cast<Int64>(4));
        Reflection.GetEnum(n"UIInventoryItemWeaponBarsType").AddConstant(n"DarkFutureInjuryCure", largestConst + Cast<Int64>(5));

        // Extend the base game WeaponBarType enum.
        largestConst = EnumGetMax(n"WeaponBarType");
        Reflection.GetEnum(n"WeaponBarType").AddConstant(n"DarkFutureAlcoholStacks", largestConst + Cast<Int64>(1));
        Reflection.GetEnum(n"WeaponBarType").AddConstant(n"DarkFutureNicotineStacks", largestConst + Cast<Int64>(2));
        Reflection.GetEnum(n"WeaponBarType").AddConstant(n"DarkFutureCaffeinatedStacks", largestConst + Cast<Int64>(3));
        Reflection.GetEnum(n"WeaponBarType").AddConstant(n"DarkFutureNarcoticStacks", largestConst + Cast<Int64>(4));
        Reflection.GetEnum(n"WeaponBarType").AddConstant(n"DarkFutureEuphoriaBuildUpStacksAlcohol", largestConst + Cast<Int64>(5));
        Reflection.GetEnum(n"WeaponBarType").AddConstant(n"DarkFutureEuphoriaBuildUpStacksNarcotic", largestConst + Cast<Int64>(6));
        Reflection.GetEnum(n"WeaponBarType").AddConstant(n"DarkFutureInjuryProgress", largestConst + Cast<Int64>(7));
        Reflection.GetEnum(n"WeaponBarType").AddConstant(n"DarkFutureAlcoholTolerance", largestConst + Cast<Int64>(8));
        Reflection.GetEnum(n"WeaponBarType").AddConstant(n"DarkFutureNicotineTolerance", largestConst + Cast<Int64>(9));
        Reflection.GetEnum(n"WeaponBarType").AddConstant(n"DarkFutureNarcoticTolerance", largestConst + Cast<Int64>(10));

        // Extend the base game UIMenuNotificationType enum.
        largestConst = EnumGetMax(n"UIMenuNotificationType");
        Reflection.GetEnum(n"UIMenuNotificationType").AddConstant(n"DarkFutureCannotUseNausea", largestConst + Cast<Int64>(1));
        Reflection.GetEnum(n"UIMenuNotificationType").AddConstant(n"DarkFutureCannotUseOverdose", largestConst + Cast<Int64>(2));
    }

    private final func DoStartUpMaintenanceTasks() -> Void {
        //DFProfile();
        // Dark Future 2.0 Preview Release Fix: Remove the consolidated Condition Icon.
        StatusEffectHelper.RemoveStatusEffectsWithTag(this.player, n"DarkFutureBuffBarConditionIndicator");

        // Without Vice Affinity, no condition system updates the default Crash descriptions.
        if !DFHasBiocorruptionFeature() {
            DFApplyFoodAndDrinkDescriptionsWithoutBiocorruption();
        }
    }

    private final func TryToInfer20Upgrade() -> Void {
        //DFProfile();
        // Infer whether or not this is a clean installation, or an upgrade from legacy 1.x.
        // If a clean install, only show the activation message unless settings specify otherwise.
        // If an upgrade, show the 2.0 Upgrade message.

        /*let Settings: ref<DFSettings> = DFSettings.Get();
        if (DFGameStateService.Get().hasShownActivationMessage && Settings.upgradeMessagesEnabled) ||
           (Settings.forceShowUpgradeMessageOnNewGame && this.lastKnownVersion < 2.0) {
            // This is an upgrade! Show the 2.0 Upgrade message.
            this.TryToShowUpgradeMessage_20();
        }*/
    }

    private final func Perform20UpgradeTasks() -> Void {
        //DFProfile();
        // We no longer rely on Fast Travel locks. Improves uninstallation.
        FastTravelSystem.RemoveFastTravelLock(n"DarkFuture", GetGameInstance());
    }

    private final func TryToShowActivationMessageAndBars() -> Void {
        //DFProfile();
        // Legacy 1.x saves tracked activation on the game state service.
        if DFGameStateService.Get().hasShownActivationMessage {
            this.hasShownActivationMessage = true;
        }

        if !this.hasShownActivationMessage {
            this.hasShownActivationMessage = true;
            DFStartupMessages.ShowActivationMessageAndBars();
        }
    }
    //#ENDIF FEATURE:DARK_FUTURE_GENERAL

    //#IF FEATURE:UPDATE_VIDEOS
    //
    //  Version Upgrades and Messages
    //
    private final func Perform30UpgradeTasks() -> Void {
        //DFProfile();
        let settings: ref<DFSettings> = DFSettings.Get();
        if (DFGameStateService.Get().hasShownActivationMessage && settings.upgradeMessagesEnabled) ||
           (settings.forceShowUpgradeMessageOnNewGame && this.lastKnownVersion < 3.0) {
            this.TryToShowUpgradeMessage_30();
        }
    }

    private final func TryToShowUpgradeMessage_20() -> Void {
        //DFProfile();
        if !this.hasShownUpgradeMessage_20 {
            this.hasShownUpgradeMessage_20 = true;
            DFStartupMessages.ShowUpgradeMessage_20();
        }
    }

    private final func TryToShowUpgradeMessage_30() -> Void {
        //DFProfile();
        if !this.hasShownUpgradeMessage_30 {
            this.hasShownUpgradeMessage_30 = true;
            DFStartupMessages.ShowUpgradeMessage_30();
        }
    }
    //#ENDIF FEATURE:UPDATE_VIDEOS

    //#IF FEATURE:CARRY_WEIGHT
    //
    //  Carry Weight
    //
    public final func UpdateStrengthSkillBonuses() -> Void {
        //DFProfile();
        DFCarryWeight.UpdateStrengthSkillBonuses(this.player, this.debugEnabled);
    }
    //#ENDIF FEATURE:CARRY_WEIGHT

    //#IF FEATURE:BASIC_NEEDS
    //
    //  Basic Needs Configuration
    //
    public final func CheckForInvalidConfiguration() -> Void {
        //DFProfile();
        DFStartupMessages.CheckNeedThresholds();
    }
    //#ENDIF FEATURE:BASIC_NEEDS
}

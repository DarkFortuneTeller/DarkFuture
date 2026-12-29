// -----------------------------------------------------------------------------
// DFGameStateService
// -----------------------------------------------------------------------------
//
// - A service that allows querying whether or not the game's current state is
//   "valid" for the purposes of Dark Future in order to avoid intrusion into
//   cinematic moments, and other cases where we want to suspend the behavior
//   of the mod (while playing as Johnny Silverhand, while in the Edgerunner Fury
//   state, so on).
//
// - To obtain whether or not the current game state is valid, use IsValidGameState().
// - To obtain the specific game state, use GetGameState().
//

module DarkFuture.Services

import DarkFuture.Logging.*
import DarkFuture.System.*
import DarkFuture.Settings.*
import DarkFuture.Main.{
    DFMainSystem,
    DFTimeSkipData
}

//#IF FEATURE:BASIC_NEEDS
import DarkFuture.DelayHelper.*
//#ENDIF FEATURE:BASIC_NEEDS

public enum GameState {
    Valid = 0,
    Invalid = 1,
    TemporarilyInvalid = 2
}

@wrapMethod(PlayerPuppet)
protected cb func OnStatusEffectApplied(evt: ref<ApplyStatusEffectEvent>) -> Bool {
    //DFProfile();
    let gameStateService: ref<DFGameStateService> = DFGameStateService.Get();

    if IsSystemEnabledAndRunning(gameStateService) {
        let effectTags: array<CName> = evt.staticData.GameplayTags();
        if ArrayContains(effectTags, n"InFury") || gameStateService.IsWannabeEdgerunnerPsychosisEffect(evt.staticData.GetID()) {
            gameStateService.OnFuryStateChanged(true);
        }

        if ArrayContains(effectTags, n"CyberspacePresence") {
            gameStateService.OnCyberspaceStateChanged(true);
        }
    }

    wrappedMethod(evt);
}

@wrapMethod(PlayerPuppet)
protected cb func OnStatusEffectRemoved(evt: ref<RemoveStatusEffect>) -> Bool {
    //DFProfile();
    let gameStateService: ref<DFGameStateService> = DFGameStateService.Get();

    if IsSystemEnabledAndRunning(gameStateService) {
        let effectTags: array<CName> = evt.staticData.GameplayTags();
        if ArrayContains(effectTags, n"InFury") || gameStateService.IsWannabeEdgerunnerPsychosisEffect(evt.staticData.GetID()) {
            if !gameStateService.PlayerHasAnyFuryEffect() {
                gameStateService.OnFuryStateChanged(false);
            }
        }

        if ArrayContains(effectTags, n"CyberspacePresence") {
            gameStateService.OnCyberspaceStateChanged(false);
        }
    }

    wrappedMethod(evt);
}

//#IF FEATURE:BASIC_NEEDS
public class DFGameStateServiceFuryChangedEvent extends CallbackSystemEvent {
    private let data: Bool;

    public func GetData() -> Bool {
        //DFProfile();
        return this.data;
    }

    public static func Create(data: Bool) -> ref<DFGameStateServiceFuryChangedEvent> {
        //DFProfile();
        let event: ref<DFGameStateServiceFuryChangedEvent> = new DFGameStateServiceFuryChangedEvent();
        event.data = data;
        return event;
    }
}

public class DFGameStateServiceCyberspaceChangedEvent extends CallbackSystemEvent {
    private let data: Bool;

    public func GetData() -> Bool {
        //DFProfile();
        return this.data;
    }

    public static func Create(data: Bool) -> ref<DFGameStateServiceCyberspaceChangedEvent> {
        //DFProfile();
        let event: ref<DFGameStateServiceCyberspaceChangedEvent> = new DFGameStateServiceCyberspaceChangedEvent();
        event.data = data;
        return event;
    }
}

public class DFGameStateServiceSceneTierChangedEvent extends CallbackSystemEvent {
    private let data: GameplayTier;

    public func GetData() -> GameplayTier {
        //DFProfile();
        return this.data;
    }

    public static func Create(data: GameplayTier) -> ref<DFGameStateServiceSceneTierChangedEvent> {
        //DFProfile();
        let event: ref<DFGameStateServiceSceneTierChangedEvent> = new DFGameStateServiceSceneTierChangedEvent();
        event.data = data;
        return event;
    }
}

public class DFGameStateServiceSleepCinematicExitDelayCallback extends DFDelayCallback {
    public static func Create() -> ref<DFDelayCallback> {
        //DFProfile();
        return new DFGameStateServiceSleepCinematicExitDelayCallback();
    }

    public func InvalidateDelayID() -> Void {
        //DFProfile();
        let gameStateService: ref<DFGameStateService> = DFGameStateService.Get();
        gameStateService.sleepCinematicExitDelayID = GetInvalidDelayID();
    }

    public func Callback() -> Void {
        //DFProfile();
        DFGameStateService.Get().SetInSleepCinematic(false);
    }
}
//#ENDIF FEATURE:BASIC_NEEDS

class DFGameStateServiceEventListener extends DFSystemEventListener {
    private func GetSystemInstance() -> wref<DFGameStateService> {
        //DFProfile();
        return DFGameStateService.Get();
    }
}

public final class DFGameStateService extends DFSystem {
    // DO NOT DELETE - Used for inferring Legacy 1.x to 2.0 Upgrade
    public persistent let hasShownActivationMessage: Bool = false;

    private let blackboardSystem: ref<BlackboardSystem>;
    private let questsSystem: ref<QuestsSystem>;

    private let UISystemBlackboard: ref<IBlackboard>;
    private let UISystemDef: ref<UI_SystemDef>;
    private let playerStateMachineBlackboard: ref<IBlackboard>;
    private let playerSMDef: ref<PlayerStateMachineDef>;

    private let gameplayTierChangeListener: ref<CallbackHandle>;
    private let menuUpdateListener: ref<CallbackHandle>;
    private let baseGameIntroMissionFactListener: Uint32;
    private let baseGameQ101ShowerMissionFactListener: Uint32;
    private let phantomLibertyIntroFactListener: Uint32;
    private let baseGamePointOfNoReturnFactListener: Uint32;

    // Mod Support - Live The Montage, Prolonged Prologue, etc
    private let prologueAllowedStartFactListener: Uint32;

    private let gameplayTier: GameplayTier = GameplayTier.Tier1_FullGameplay;
    private let baseGameIntroMissionDone: Bool = false;
    private let baseGameQ101ShowerDone: Bool = false;
    private let phantomLibertyIntroDone: Bool = false;
    private let baseGamePointOfNoReturnDone: Bool = false;
    private let prologueAllowedStartDone: Bool = false;
    private let isInMenu: Bool = false;
    private let isReplacer: Bool = false;
    private let isInSleepCinematic: Bool = false;
    private let isSleepingInVehicle: Bool = false;
    public let isInFury: Bool = false;
    private let isInCyberspace: Bool = false;

    //#IF FEATURE:BASIC_NEEDS
    public let sleepCinematicExitDelayID: DelayID;
    private let sleepCinematicExitDelayInterval: Float = 1.0;
    //#ENDIF FEATURE:BASIC_NEEDS

    public final static func GetInstance(gameInstance: GameInstance) -> ref<DFGameStateService> {
        //DFProfile();
        let instance: ref<DFGameStateService> = GameInstance.GetScriptableSystemsContainer(gameInstance).Get(NameOf<DFGameStateService>()) as DFGameStateService;
        return instance;
    }

    public final static func Get() -> ref<DFGameStateService> {
        //DFProfile();
        return DFGameStateService.GetInstance(GetGameInstance());
    }

    //
    //  DFSystem Required Methods
    //
    private func RegisterAllRequiredDelayCallbacks() -> Void {}

    public func UnregisterAllDelayCallbacks() -> Void {
        //DFProfile();

        //#IF FEATURE:BASIC_NEEDS
        this.UnregisterDelayedSleepCinematicExit();
        //#ENDIF FEATURE:BASIC_NEEDS
    }

    public func SetupData() -> Void {}
    public func OnTimeSkipStart() -> Void {}
    public func OnTimeSkipCancelled() -> Void {}
    public func OnTimeSkipBegin() -> Void {}
    public func OnTimeSkipFinished(data: DFTimeSkipData) -> Void {}
    public func OnSettingChangedSpecific(changedSettings: array<String>) -> Void {}

    private func SetupDebugLogging() -> Void {
        //DFProfile();
        this.debugEnabled = false;
    }

    public func DoPostSuspendActions() -> Void {
        //DFProfile();
        this.gameplayTier = GameplayTier.Tier1_FullGameplay;
        this.baseGameIntroMissionDone = false;
        this.baseGameQ101ShowerDone = false;
        this.phantomLibertyIntroDone = false;
        this.prologueAllowedStartDone = false;
        this.isReplacer = false;
        this.isInSleepCinematic = false;
        this.isSleepingInVehicle = false;
        this.isInFury = false;
    }

    public func DoPostResumeActions() -> Void {
        //DFProfile();
        this.OnSceneTierChange(this.player.GetPlayerStateMachineBlackboard().GetInt(GetAllBlackboardDefs().PlayerStateMachine.SceneTier));
        this.OnBaseGameIntroMissionFactChanged(this.questsSystem.GetFact(n"q001_01_go_to_sleep_done"));
        this.OnBaseGameQ101ShowerMissionFactChanged(this.questsSystem.GetFact(n"q101_enable_activities_flat"));
        this.OnPhantomLibertyIntroFactChanged(this.questsSystem.GetFact(n"q301_00_done"));
        this.OnPrologueAllowedStartFactChanged(this.questsSystem.GetFact(n"df_prologue_allowed_start"));
        this.OnReplacerChanged(this.player.IsReplacer());
        this.OnFuryStateChanged(StatusEffectSystem.ObjectHasStatusEffectWithTag(this.player, n"InFury"), true);
        this.OnCyberspaceStateChanged(StatusEffectSystem.ObjectHasStatusEffectWithTag(this.player, n"CyberspacePresence"), true);
        this.SetInSleepCinematic(false);
        this.isSleepingInVehicle = false;
    }

    public func GetSystems() -> Void {
        //DFProfile();
        let gameInstance: GameInstance = GetGameInstance();
        this.blackboardSystem = GameInstance.GetBlackboardSystem(gameInstance);
        this.questsSystem = GameInstance.GetQuestsSystem(gameInstance);
    }

    private func GetBlackboards(attachedPlayer: ref<PlayerPuppet>) -> Void {
        //DFProfile();
        let allBlackboards: ref<AllBlackboardDefinitions> = GetAllBlackboardDefs();
        this.playerStateMachineBlackboard = this.blackboardSystem.GetLocalInstanced(attachedPlayer.GetEntityID(), allBlackboards.PlayerStateMachine);
        this.UISystemBlackboard = this.blackboardSystem.Get(allBlackboards.UI_System);
        this.playerSMDef = allBlackboards.PlayerStateMachine;
        this.UISystemDef = allBlackboards.UI_System;
    }

    private func RegisterListeners() -> Void {
        //DFProfile();
        this.gameplayTierChangeListener = this.playerStateMachineBlackboard.RegisterListenerInt(this.playerSMDef.SceneTier, this, n"OnSceneTierChange", true);
        this.menuUpdateListener = this.UISystemBlackboard.RegisterListenerBool(this.UISystemDef.IsInMenu, this, n"OnMenuUpdate");
        this.baseGameIntroMissionFactListener = this.questsSystem.RegisterListener(n"q001_01_go_to_sleep_done", this, n"OnBaseGameIntroMissionFactChanged");
        this.baseGameQ101ShowerMissionFactListener = this.questsSystem.RegisterListener(n"q101_enable_activities_flat", this, n"OnBaseGameQ101ShowerMissionFactChanged");
        this.baseGamePointOfNoReturnFactListener = this.questsSystem.RegisterListener(n"q115_point_of_no_return", this, n"OnBaseGamePointOfNoReturnFactChanged");
        this.phantomLibertyIntroFactListener = this.questsSystem.RegisterListener(n"q301_00_done", this, n"OnPhantomLibertyIntroFactChanged");
        this.prologueAllowedStartFactListener = this.questsSystem.RegisterListener(n"df_prologue_allowed_start", this, n"OnPrologueAllowedStartFactChanged");
    }

    private func UnregisterListeners() -> Void {
        //DFProfile();
        this.player.GetPlayerStateMachineBlackboard().UnregisterListenerInt(GetAllBlackboardDefs().PlayerStateMachine.SceneTier, this.gameplayTierChangeListener);
        this.gameplayTierChangeListener = null;

        this.UISystemBlackboard.UnregisterListenerBool(this.UISystemDef.IsInMenu, this.menuUpdateListener);
        this.menuUpdateListener = null;

        this.questsSystem.UnregisterListener(n"q001_01_go_to_sleep_done", this.baseGameIntroMissionFactListener);
        this.baseGameIntroMissionFactListener = 0u;

        this.questsSystem.UnregisterListener(n"q101_enable_activities_flat", this.baseGameQ101ShowerMissionFactListener);
        this.baseGameQ101ShowerMissionFactListener = 0u;

        this.questsSystem.UnregisterListener(n"q115_point_of_no_return", this.baseGamePointOfNoReturnFactListener);
        this.baseGamePointOfNoReturnFactListener = 0u;

        this.questsSystem.UnregisterListener(n"q301_00_done", this.phantomLibertyIntroFactListener);
        this.phantomLibertyIntroFactListener = 0u;

        this.questsSystem.UnregisterListener(n"df_prologue_allowed_start", this.prologueAllowedStartFactListener);
        this.prologueAllowedStartFactListener = 0u;
    }

    public func InitSpecific(attachedPlayer: ref<PlayerPuppet>) -> Void {
        //DFProfile();
        this.OnBaseGameIntroMissionFactChanged(this.questsSystem.GetFact(n"q001_01_go_to_sleep_done"));
        this.OnBaseGameQ101ShowerMissionFactChanged(this.questsSystem.GetFact(n"q101_enable_activities_flat"));
        this.OnPhantomLibertyIntroFactChanged(this.questsSystem.GetFact(n"q301_00_done"));
        this.OnPrologueAllowedStartFactChanged(this.questsSystem.GetFact(n"df_prologue_allowed_start"));
        this.OnReplacerChanged(this.player.IsReplacer());
    }

    public final func GetSystemToggleSettingValue() -> Bool {
        //DFProfile();
        // This system does not have a system-specific toggle.
        return true;
    }

    private final func GetSystemToggleSettingString() -> String {
        //DFProfile();
        // This system does not have a system-specific toggle.
        return "INVALID";
    }

    //
    //  System-Specific Methods
    //
    public final func SetInSleepCinematic(value: Bool) -> Void {
        //DFProfile();
        this.isInSleepCinematic = value;
    }

    //#IF FEATURE:VEHICLE_SLEEP
    public final func SetSleepingInVehicle(value: Bool) -> Void {
        //DFProfile();
        this.isSleepingInVehicle = value;

        // Work-around: Fake a SceneTierChanged event to force reevaluation of any systems that might have failed
        // against a game state check while the vehicle sleeping sequence was running.
        this.OnSceneTierChange(this.player.GetPlayerStateMachineBlackboard().GetInt(GetAllBlackboardDefs().PlayerStateMachine.SceneTier));
    }
    //#ENDIF FEATURE:VEHICLE_SLEEP

    //#IF FEATURE:BASIC_NEEDS
    public final func GetSleepingInVehicle() -> Bool {
        //DFProfile();
        return this.isSleepingInVehicle;
    }
    //#ENDIF FEATURE:BASIC_NEEDS

    protected cb func OnSceneTierChange(value: Int32) -> Void {
        //DFProfile();
        DFLog(this, "+++++++++++++++");
        DFLog(this, "+++++++++++++++ OnSceneTierChange value = " + ToString(value));
        DFLog(this, "+++++++++++++++");

        if NotEquals(IntEnum<GameplayTier>(value), GameplayTier.Undefined) {
            this.gameplayTier = IntEnum<GameplayTier>(value);

            //#IF FEATURE:BASIC_NEEDS
            GameInstance.GetCallbackSystem().DispatchEvent(DFGameStateServiceSceneTierChangedEvent.Create(this.gameplayTier));
            //#ENDIF FEATURE:BASIC_NEEDS
        }
    }

    protected cb func OnMenuUpdate(value: Bool) -> Void {
        //DFProfile();
        this.isInMenu = value;
    }

    private final func OnBaseGameIntroMissionFactChanged(value: Int32) -> Void {
        //DFProfile();
        DFLog(this, "OnBaseGameIntroMissionFactChanged value = " + ToString(value));
        this.baseGameIntroMissionDone = value == 1 ? true : false;
    }

    private final func OnBaseGameQ101ShowerMissionFactChanged(value: Int32) -> Void {
        //DFProfile();
        DFLog(this, "OnBaseGameQ101ShowerMissionFactChanged value = " + ToString(value));
        this.baseGameQ101ShowerDone = value == 1 ? true : false;
    }

    private final func OnBaseGamePointOfNoReturnFactChanged(value: Int32) -> Void {
        //DFProfile();
        DFLog(this, "OnBaseGamePointOfNoReturnFactChanged value = " + ToString(value));
        this.baseGamePointOfNoReturnDone = value == 1 ? true : false;
    }

    private final func OnPhantomLibertyIntroFactChanged(value: Int32) -> Void {
        //DFProfile();
        DFLog(this, "OnPhantomLibertyIntroFactChanged value = " + ToString(value));
        this.phantomLibertyIntroDone = value == 1 ? true : false;
    }

    private final func OnPrologueAllowedStartFactChanged(value: Int32) -> Void {
        //DFProfile();
        DFLog(this, "OnPrologueAllowedStartFactChanged value = " + ToString(value));
        this.prologueAllowedStartDone = value == 1 ? true : false;
    }

    private final func OnReplacerChanged(value: Bool) -> Void {
        //DFProfile();
        DFLog(this, "OnReplacerChange value = " + ToString(value));
        this.isReplacer = value;
    }

    public final func OnFuryStateChanged(value: Bool, opt noEvent: Bool) -> Void {
        //DFProfile();
        DFLog(this, "OnFuryStateChanged value = " + ToString(value));
        this.isInFury = value;

        //#IF FEATURE:BASIC_NEEDS
        if !noEvent {
            GameInstance.GetCallbackSystem().DispatchEvent(DFGameStateServiceFuryChangedEvent.Create(value));
        }
        //#ENDIF FEATURE:BASIC_NEEDS
    }

    public final func OnCyberspaceStateChanged(value: Bool, opt noEvent: Bool) -> Void {
        //DFProfile();
        DFLog(this, "OnCyberspaceStateChanged value = " + ToString(value));
        this.isInCyberspace = value;

        //#IF FEATURE:BASIC_NEEDS
        if !noEvent {
            GameInstance.GetCallbackSystem().DispatchEvent(DFGameStateServiceCyberspaceChangedEvent.Create(value));
        }
        //#ENDIF FEATURE:BASIC_NEEDS
    }

    public final func GetGameState(caller: ref<IScriptable>, opt ignoreTemporarilyInvalid: Bool, opt allowLimitedGameplay: Bool) -> GameState {
        //DFProfile();
        let callerName: String = NameToString(caller.GetClassName());

        if !this.Settings.mainSystemEnabled {
            DFLog(this, "GetGameState() returned Invalid for caller " + callerName + ": this.Settings.mainSystemEnabled=" + ToString(this.Settings.mainSystemEnabled));
            return GameState.Invalid;
        }

        if !this.baseGameIntroMissionDone && !this.baseGameQ101ShowerDone && !this.phantomLibertyIntroDone && !this.prologueAllowedStartDone {
            DFLog(this, "GetGameState() returned Invalid for caller " + callerName + ": this.baseGameIntroMissionDone=" + ToString(this.baseGameIntroMissionDone) + ", this.baseGameQ101ShowerDone=" + ToString(this.baseGameQ101ShowerDone) + ", this.phantomLibertyIntroDone=" + ToString(this.phantomLibertyIntroDone)  + ", this.prologueAllowedStartDone=" + ToString(this.prologueAllowedStartDone));
            return GameState.Invalid;
        }

        if this.baseGamePointOfNoReturnDone {
            DFLog(this, "GetGameState() returned Invalid for caller " + callerName + ": this.baseGamePointOfNoReturnDone=" + ToString(this.baseGamePointOfNoReturnDone));
            return GameState.Invalid;
        }

        if this.isReplacer {
            DFLog(this, "GetGameState() returned Invalid for caller " + callerName + ": this.isReplacer=" + ToString(this.isReplacer));
            return GameState.Invalid;
        }

        if this.isInCyberspace {
            DFLog(this, "GetGameState() returned Invalid for caller " + callerName + ": this.isInCyberspace=" + ToString(this.isInCyberspace));
            return GameState.Invalid;
        }

        if !ignoreTemporarilyInvalid && (this.isInSleepCinematic || this.isSleepingInVehicle) {
            DFLog(this, "GetGameState() returned Temporarily Invalid for caller " + callerName + ": this.isInSleepCinematic=" + ToString(this.isInSleepCinematic) + ", this.isSleepingInVehicle=" + ToString(this.isSleepingInVehicle));
            return GameState.TemporarilyInvalid;
        }

        if !ignoreTemporarilyInvalid && this.isInFury {
            DFLog(this, "GetGameState() returned Temporarily Invalid for caller " + callerName + ": this.isInFury=" + ToString(this.isInFury));
            return GameState.TemporarilyInvalid;
        }

        let gameplayTierValue: Int32 = EnumInt<GameplayTier>(this.gameplayTier);
        let highestAllowableTier: Int32 = ignoreTemporarilyInvalid ? 5 : (allowLimitedGameplay ? 3 : 2);
        if gameplayTierValue > highestAllowableTier {
            DFLog(this, "GetGameState() returned Temporarily Invalid for caller " + callerName + ": this.gameplayTierValue=" + ToString(gameplayTierValue) + ", highest allowable tier=" + ToString(highestAllowableTier));
            return GameState.TemporarilyInvalid;
        }

        return GameState.Valid;
    }

    public final func IsValidGameState(caller: ref<IScriptable>, opt ignoreTemporarilyInvalid: Bool, opt allowLimitedGameplay: Bool) -> Bool {
        //DFProfile();
        return Equals(this.GetGameState(caller, ignoreTemporarilyInvalid, allowLimitedGameplay), GameState.Valid);
    }

    public final func PlayerHasAnyFuryEffect() -> Bool {
        //DFProfile();
        if StatusEffectSystem.ObjectHasStatusEffectWithTag(this.player, n"InFury") {
            return true;
        }

        //#IF FEATURE:DARK_FUTURE_GENERAL
        if this.Settings.compatibilityWannabeEdgerunner {
            return StatusEffectSystem.ObjectHasStatusEffect(this.player, t"BaseStatusEffect.NewPsychosisEffectNormalFx") ||
                   StatusEffectSystem.ObjectHasStatusEffect(this.player, t"BaseStatusEffect.NewPsychosisEffectLightFx");
        }
        //#ENDIF FEATURE:DARK_FUTURE_GENERAL

        return false;
    }

    public final func IsInAnyMenu() -> Bool {
        //DFProfile();
        return this.isInMenu;
    }

    //#IF FEATURE:BASIC_NEEDS
    //
    //  Registration
    //
    public final func RegisterDelayedSleepCinematicExit() -> Void {
        //DFProfile();
        RegisterDFDelayCallback(this.delaySystem, DFGameStateServiceSleepCinematicExitDelayCallback.Create(), this.sleepCinematicExitDelayID, this.sleepCinematicExitDelayInterval);
    }

    public final func UnregisterDelayedSleepCinematicExit() -> Void {
        //DFProfile();
        UnregisterDFDelayCallback(this.delaySystem, this.sleepCinematicExitDelayID);
    }
    //#ENDIF FEATURE:BASIC_NEEDS

    //
    //  Wannabe Edgerunner
    //
    public final func IsWannabeEdgerunnerPsychosisEffect(id: TweakDBID) -> Bool {
        //DFProfile();

        //#IF FEATURE:DARK_FUTURE_GENERAL
        if this.Settings.compatibilityWannabeEdgerunner {
            return Equals(id, t"BaseStatusEffect.NewPsychosisEffectNormalFx") || Equals(id, t"BaseStatusEffect.NewPsychosisEffectLightFx");
        }
        //#ENDIF FEATURE:DARK_FUTURE_GENERAL

        return false;
    }
}

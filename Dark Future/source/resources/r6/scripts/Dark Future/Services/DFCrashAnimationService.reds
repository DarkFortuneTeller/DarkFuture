// -----------------------------------------------------------------------------
// DFCrashAnimationService
// -----------------------------------------------------------------------------
//
// - Selects and retries Crash animations for headaches and vomiting.
//   Biocorruption owns the pending gameplay effect. DFAnimationService owns playback order.
//

module DarkFuture.Services

import DarkFuture.Logging.*
import DarkFuture.System.*
import DarkFuture.Utils.*
import DarkFuture.DelayHelper.*
import DarkFuture.Settings.{
    DFSettings,
    DFCrashAnimSetting
}
import DarkFuture.Main.DFTimeSkipData
import DarkFuture.Conditions.{
    DFBiocorruptionConditionSystem,
    DFQueuedCrashType
}

private enum DFCrashAnimSeverity {
    Invalid = 0,
    Headache = 1,
    Vomit = 2
}

private struct DFCrashAnimDatum {
    let severity: DFCrashAnimSeverity;
}

public enum DFCrashAnimMode {
    FromCrash = 0,
    ForceHeadache = 1,
    ForceVomit = 2
}

public class ContextuallyDelayedCrashAnimationDelayCallback extends DFDelayCallback {
    let mode: DFCrashAnimMode;

    public static func Create(mode: DFCrashAnimMode) -> ref<DFDelayCallback> {
        //DFProfile();
        let self: ref<ContextuallyDelayedCrashAnimationDelayCallback> = new ContextuallyDelayedCrashAnimationDelayCallback();
        self.mode = mode;
        return self;
    }

    public func InvalidateDelayID() -> Void {
        //DFProfile();
        DFCrashAnimationService.Get().contextuallyDelayedCrashAnimationDelayID = GetInvalidDelayID();
    }

    public func Callback() -> Void {
        //DFProfile();
        DFCrashAnimationService.Get().TryToQueueCrashAnimation(this.mode);
    }
}

class DFCrashAnimationServiceEventListener extends DFSystemEventListener {
    private func GetSystemInstance() -> wref<DFCrashAnimationService> {
        //DFProfile();
        return DFCrashAnimationService.Get();
    }
}

public final class DFCrashAnimationService extends DFSystem {
    private let AnimationService: ref<DFAnimationService>;
    private let GameStateService: ref<DFGameStateService>;
    private let questsSystem: ref<QuestsSystem>;
    private let PlayerStateService: ref<DFPlayerStateService>;
    private let BiocorruptionCondition: ref<DFBiocorruptionConditionSystem>;
    private let factListenerPlayCrashAnim: Uint32;
    public let contextuallyDelayedCrashAnimationDelayID: DelayID;
    private const let contextuallyDelayedCrashAnimationDelayInterval: Float = 1.0;

    public final static func GetInstance(gameInstance: GameInstance) -> ref<DFCrashAnimationService> {
        //DFProfile();
        let instance: ref<DFCrashAnimationService> = GameInstance.GetScriptableSystemsContainer(gameInstance).Get(NameOf<DFCrashAnimationService>()) as DFCrashAnimationService;
        return instance;
    }

    public final static func Get() -> ref<DFCrashAnimationService> {
        //DFProfile();
        return DFCrashAnimationService.GetInstance(GetGameInstance());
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
        return NotEquals(this.Settings.crashAnimationSetting, DFCrashAnimSetting.Off);
    }

    private func GetSystemToggleSettingString() -> String {
        //DFProfile();
        return "crashAnimationSetting";
    }

    public func InitSpecific(attachedPlayer: ref<PlayerPuppet>) -> Void {}
    public func DoPostSuspendActions() -> Void {}

    public func DoPostResumeActions() -> Void {
        //DFProfile();
        // ResumeAll resumes every managed system, including disabled features.
        if !this.GetSystemToggleSettingValue() {
            this.Suspend();
        }
    }

    public func GetSystems() -> Void {
        //DFProfile();
        let gameInstance: GameInstance = GetGameInstance();
        this.AnimationService = DFAnimationService.GetInstance(gameInstance);
        this.GameStateService = DFGameStateService.GetInstance(gameInstance);
        this.questsSystem = gameInstance.GetQuestsSystem();
        this.PlayerStateService = DFPlayerStateService.GetInstance(gameInstance);
        this.BiocorruptionCondition = DFBiocorruptionConditionSystem.GetInstance(gameInstance);
    }

    private func GetBlackboards(attachedPlayer: ref<PlayerPuppet>) -> Void {}
    public func SetupData() -> Void {}
    private func RegisterAllRequiredDelayCallbacks() -> Void {}

    private func RegisterListeners() -> Void {
        //DFProfile();
        this.factListenerPlayCrashAnim = this.questsSystem.RegisterListener(this.GetStartCrashFactAction(), this, n"OnPlayCrashAnimFactChanged");
    }

    private func UnregisterListeners() -> Void {
        //DFProfile();
        this.questsSystem.UnregisterListener(this.GetStartCrashFactAction(), this.factListenerPlayCrashAnim);
        this.factListenerPlayCrashAnim = 0u;
    }

    public func UnregisterAllDelayCallbacks() -> Void {
        //DFProfile();
        this.UnregisterContextuallyDelayedCrashAnimation();
    }

    public func OnTimeSkipStart() -> Void {}
    public func OnTimeSkipCancelled() -> Void {}
    public func OnTimeSkipBegin() -> Void {}
    public func OnTimeSkipFinished(data: DFTimeSkipData) -> Void {}

    public func OnSettingChangedSpecific(changedSettings: array<String>) -> Void {
        //DFProfile();
        if Equals(this.state, DFSystemState.Uninitialized) { return; }

        if ArrayContains(changedSettings, this.GetSystemToggleSettingString()) {
            this.CancelPendingCrashAnimation();
            this.SetVomitAllowedFact();
        }
    }

    //
    //  Crash Animations
    //
    public final func TryToQueueCrashAfterEnergyChange(crashAllowed: Bool, crashStackCountFromTimeskip: Uint32) -> Void {
        //DFProfile();

        //#IF FEATURE:BLACKOUT
        if this.AnimationService.IsBlackoutQueued() { return; }
        //#ENDIF FEATURE:BLACKOUT

        if NotEquals(this.BiocorruptionCondition.GetCrashQueued(), DFQueuedCrashType.None) && crashAllowed {
            // The final Energy change from Euphoria depletion did not cause a Blackout.
            this.TryToQueueCrashAnimation(DFCrashAnimMode.FromCrash, crashStackCountFromTimeskip);
        }
    }

    public final func TryToQueueCrashAnimation(mode: DFCrashAnimMode, opt crashStackCountFromTimeskip: Uint32) -> Void {
        //DFProfile();
        if DFRunGuard(this) { return; }

        DFLog(this, "-----------");
        DFLog(this, "-----------");
        DFLog(this, "TryToStartCrashAnimation");
        DFLog(this, "-----------");
        DFLog(this, "-----------");

        if this.AnimationService.IsCrashQueued() {
            DFLog(this, "    Ignoring request, a crash animation is already queued!");
            return;
        }

        if this.AnimationService.IsCrashPlaying() {
            DFLog(this, "    Ignoring request, a crash animation is currently playing!");
            return;
        }

        let gs: GameState = this.GameStateService.GetGameState(this);
        if Equals(gs, GameState.Valid) {
            DFLog(this, "    Game State is Valid, continuing.");
        } else if Equals(gs, GameState.TemporarilyInvalid) {
            DFLog(this, "    Game State is Temporarily Invalid, checking again.");
            this.RegisterContextuallyDelayedCrashAnimation(mode);
            return;
        }

        if this.GetSystemToggleSettingValue() {
            let gameInstance: GameInstance = GetGameInstance();

            let vehicleObj: wref<VehicleObject>;
            VehicleComponent.GetVehicle(gameInstance, this.player, vehicleObj);
            let vc: wref<VehicleComponent> = vehicleObj.GetVehicleComponent();

            if !this.IsPlayerInAllowedStateForCrashAnimation() {
                DFLog(this, "    Player is not in allowed state for crash animation, checking again.");
                this.RegisterContextuallyDelayedCrashAnimation(mode);
                return;
            }

            let crashAnim: DFCrashAnimDatum;

            if Equals(this.Settings.crashAnimationSetting, DFCrashAnimSetting.HeadacheOnly) {
                crashAnim.severity = DFCrashAnimSeverity.Headache;

            } else if Equals(mode, DFCrashAnimMode.ForceVomit) {
                crashAnim.severity = DFCrashAnimSeverity.Vomit;

            } else if Equals(mode, DFCrashAnimMode.ForceHeadache) {
                crashAnim.severity = DFCrashAnimSeverity.Headache;

            } else {
                let biocorruptionLevel: Uint32 = this.BiocorruptionCondition.GetConditionLevel();
                if biocorruptionLevel == 0u {
                    crashAnim.severity = DFCrashAnimSeverity.Vomit;

                } else if biocorruptionLevel >= 1u {
                    let queuedCrashType: DFQueuedCrashType = this.BiocorruptionCondition.GetCrashQueued();
                    let crashStacks: Uint32;

                    if Equals(queuedCrashType, DFQueuedCrashType.FromTime) {
                        crashStacks = this.BiocorruptionCondition.GetLastKnownCrashStackCount();

                    } else if Equals(queuedCrashType, DFQueuedCrashType.FromTimeskip) && crashStackCountFromTimeskip > 0u {
                        crashStacks = crashStackCountFromTimeskip;

                    }

                    crashAnim.severity = crashStacks < this.BiocorruptionCondition.crashStackVomitThreshold ? DFCrashAnimSeverity.Headache : DFCrashAnimSeverity.Vomit;
                }
            }

            if IsDefined(vehicleObj) && IsDefined(vc) {
                DFLog(this, "    In a vehicle, checking again.");
                this.RegisterContextuallyDelayedCrashAnimation(mode);

            } else if this.AnimationService.IsFloorTooSteep() || !this.PlayerHasSpaceInFront() || this.IsCliffInFront() {
                DFLog(this, "    Floor too steep, cliff in front, or no room in front; checking again.");

                this.RegisterContextuallyDelayedCrashAnimation(mode);

            } else {
                DFLog(this, "    Playing anim!");
                this.AnimationService.QueueCrashAnim(crashAnim);
            }
        }
    }

    // TODO - Guard against being in a "Hostile" location.
    public final func IsPlayerInAllowedStateForCrashAnimation() -> Bool {
        //DFProfile();
        let gameInstance: GameInstance = GetGameInstance();
        let bbDefs: ref<AllBlackboardDefinitions> = GetAllBlackboardDefs();

        let bboard: ref<IBlackboard> = GameInstance.GetBlackboardSystem(gameInstance).Get(bbDefs.UIInteractions);
        let dialogChoiceHubs: DialogChoiceHubs = FromVariant<DialogChoiceHubs>(bboard.GetVariant(bbDefs.UIInteractions.DialogChoiceHubs));
        let noDialogueChoiceHubsShown: Bool = ArraySize(dialogChoiceHubs.choiceHubs) == 0;
        let inRelaxActionMode: Bool = this.AnimationService.IsInRelaxActionMode();
        let isOverdosing: Bool = this.PlayerStateService.GetInOverdose();

        if this.AnimationService.IsPlayerInAllowedStateForAnyAnimation() && (noDialogueChoiceHubsShown || inRelaxActionMode) && !isOverdosing {
            return true;
        }

        DFLog(this, "    Returning false. State: ");
        DFLog(this, "        noDialogueChoiceHubsShown (Expected: true): " + ToString(noDialogueChoiceHubsShown) + ", overridden by inRelaxActionMode: " + ToString(inRelaxActionMode));
        DFLog(this, "        isOverdosing (Expected: false): " + ToString(isOverdosing));

        return false;
    }

    public final func IsCliffInFront() -> Bool {
        //DFProfile();
        let raycastResult: TraceResult;
        let floorAngle: Float;
        let playerWorldPos: Vector4 = this.player.GetWorldPosition();
        let startPosition: Vector4 = playerWorldPos + Vector4(0.00, 0.00, 0.0, 0.00);
        let endPosition: Vector4 = playerWorldPos + Vector4(0.00, 0.00, 1.5, 0.00);
        if GameInstance.GetSpatialQueriesSystem(GetGameInstance()).SyncRaycastByCollisionGroup(startPosition, endPosition, n"Static", raycastResult, true, false) {
            floorAngle = Vector4.GetAngleBetween(Cast<Vector4>(raycastResult.normal), this.player.GetWorldUp());
            if floorAngle >= TDB.GetFloat(t"AIGeneralSettings.maxAllowedIncapacitatedFloorAngle") {
                DFLog(this, "      - Cliff in front!");
                return true;
            } else {
                return false;
            }
        };
        return false;
    }

    private final func PlayerHasSpaceInFront() -> Bool {
        //DFProfile();
        let hasSpace: Bool = SpatialQueriesHelper.HasSpaceInFront(this.player, 0.6, 0.90, 1.50, 1.25);
        if !hasSpace {
            DFLog(this, "      - Not enough space in front!");
        }
        return hasSpace;
    }

    public final func Play(anim: DFCrashAnimDatum) -> Void {
        //DFProfile();
        this.questsSystem.SetFact(this.GetCrashAnimSeverityFact(), EnumInt<DFCrashAnimSeverity>(anim.severity));
        this.questsSystem.SetFact(this.GetStartCrashFactAction(), 1);
    }

    // Allow an animation already playing to finish even if the setting changes.
    private final func OnPlayCrashAnimFactChanged(value: Int32) -> Void {
        //DFProfile();
        if value == 0 {
            // Tell the rest of the system that the animation finished playing.
            this.AnimationService.OnAnimFinishedPlaying();
        }
    }

    private final func SetVomitAllowedFact() -> Void {
        //DFProfile();
        if Equals(this.Settings.crashAnimationSetting, DFCrashAnimSetting.HeadacheOnly) || Equals(this.Settings.crashAnimationSetting, DFCrashAnimSetting.Off) {
            this.questsSystem.SetFact(n"df_fact_crash_anim_no_vomit", 1);
        } else {
            this.questsSystem.SetFact(n"df_fact_crash_anim_no_vomit", 0);
        }
    }

    private final func GetStartCrashFactAction() -> CName {
        //DFProfile();
        return n"df_fact_start_crash_anim";
    }

    private final func GetCrashAnimSeverityFact() -> CName {
        //DFProfile();
        return n"df_fact_crash_anim_severity";
    }

    public final func CancelPendingCrashAnimation() -> Void {
        //DFProfile();
        this.UnregisterContextuallyDelayedCrashAnimation();
        this.AnimationService.ClearQueuedCrash();
    }

    private final func RegisterContextuallyDelayedCrashAnimation(mode: DFCrashAnimMode) -> Void {
        //DFProfile();
        RegisterDFDelayCallback(this.delaySystem, ContextuallyDelayedCrashAnimationDelayCallback.Create(mode), this.contextuallyDelayedCrashAnimationDelayID, this.contextuallyDelayedCrashAnimationDelayInterval);
    }

    private final func UnregisterContextuallyDelayedCrashAnimation() -> Void {
        //DFProfile();
        UnregisterDFDelayCallback(this.delaySystem, this.contextuallyDelayedCrashAnimationDelayID);
    }
}

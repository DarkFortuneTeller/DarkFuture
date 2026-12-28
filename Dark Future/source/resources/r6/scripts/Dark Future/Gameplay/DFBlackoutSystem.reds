// -----------------------------------------------------------------------------
// DFBlackoutSystem
// -----------------------------------------------------------------------------
//
// - Selects blackout animations, handles vehicle dismounts and applies the
//   time skip when playback ends. DFAnimationService owns the playback queue.
//

module DarkFuture.Gameplay

import DarkFuture.Logging.*
import DarkFuture.System.*
import DarkFuture.Utils.*
import DarkFuture.DelayHelper.*
import DarkFuture.Settings.DFSettings
import DarkFuture.Main.{
    DFMainSystem,
    DFNeedsDatum,
    DFAddictionDatum,
    DFAddictionUpdateDatum,
    DFHumanityLossDatum,
    DFBiocorruptionDatum,
    DFFutureHoursData,
    DFTimeSkipData,
    DFTimeSkipType
}
import DarkFuture.Services.{
    DFAnimationService,
    DFGameStateService,
    DFNotificationService,
    GameState
}
import DarkFuture.Needs.DFEnergySystem

//#if feature:crash
import DarkFuture.Conditions.{
    DFBiocorruptionConditionSystem,
    DFQueuedCrashType
}
//#endif feature:crash

private enum DFBlackoutAnimType {
    Invalid = 0,
    Full = 1,
    Blocked = 2,
    Vehicle = 3,
    Bike = 4,
    VehicleMoving = 5,
    AutoDrive = 6
}

private enum DFBlackoutAnimFullSubtype {
    Invalid = 0,
    Back = 1,
    Left = 2,
    Right = 3
}

private enum DFBlackoutBikeDismountAnimType {
    Invalid = 0,
    Limited = 1,
    Blocked = 2,
    Full = 3
}

public struct DFBlackoutAnimDatum {
    let type: DFBlackoutAnimType;
    let subType: DFBlackoutAnimFullSubtype;
}

// VehicleComponent - Add a method to force dismount the player from a bike.
//                    Modified version of VehicleComponent.OnDelayedBikeKnockOffEvent().
//
@addMethod(VehicleComponent)
public final func DarkFutureForceBikeDismount(player: ref<PlayerPuppet>) -> Void {
    //DFProfile();
    DFLogNoSystem(DFSystemlessDebugEnabled(), this, "####### FORCING BIKE DISMOUNT");
    let bike: ref<BikeObject> = this.GetVehicle() as BikeObject;
    let driver: ref<GameObject> = VehicleComponent.GetDriverMounted(bike.GetGame(), this.GetVehicle().GetEntityID());
    if driver != null {
        if IsDefined(driver as PlayerPuppet) {
            DFLogNoSystem(DFSystemlessDebugEnabled(), this, "####### EXECUTING");
            // Apply a collision vector that is offset by a few degrees to ensure that V is sent clear of the bike.
            let collisionForceVector: Vector4 = -bike.GetLinearVelocity();
            bike.AddCollisionForce(collisionForceVector);
        } else {
            DFLogNoSystem(DFSystemlessDebugEnabled(), this, "####### DRIVER NOT PLAYERPUPPET");
        }
    } else {
        DFLogNoSystem(DFSystemlessDebugEnabled(), this, "####### DRIVER NULL");
    }
    this.ToggleVehicleSystems(false, false, false);
}

public class BlackoutForceBikeDismountRecheckAnimValidityDelayCallback extends DFDelayCallback {
    public static func Create() -> ref<DFDelayCallback> {
        //DFProfile();
        return new BlackoutForceBikeDismountRecheckAnimValidityDelayCallback();
    }

    public func InvalidateDelayID() -> Void {
        //DFProfile();
        DFBlackoutSystem.Get().blackoutForceBikeDismountRecheckAnimValidityDelayID = GetInvalidDelayID();
    }

    public func Callback() -> Void {
        //DFProfile();
        DFBlackoutSystem.Get().OnBlackoutForceBikeDismountCheckAnimValidity();
    }
}

public class ContextuallyDelayedBlackoutAnimationDelayCallback extends DFDelayCallback {
    public static func Create() -> ref<DFDelayCallback> {
        //DFProfile();
        return new ContextuallyDelayedBlackoutAnimationDelayCallback();
    }

    public func InvalidateDelayID() -> Void {
        //DFProfile();
        DFBlackoutSystem.Get().contextuallyDelayedBlackoutAnimationDelayID = GetInvalidDelayID();
    }

    public func Callback() -> Void {
        //DFProfile();
        DFBlackoutSystem.Get().TryToQueueBlackoutAnimation();
    }
}

class DFBlackoutSystemEventListener extends DFSystemEventListener {
    private func GetSystemInstance() -> wref<DFBlackoutSystem> {
        //DFProfile();
        return DFBlackoutSystem.Get();
    }
}

public final class DFBlackoutSystem extends DFSystem {
    private let AnimationService: ref<DFAnimationService>;
    private let GameStateService: ref<DFGameStateService>;
    private let NotificationService: ref<DFNotificationService>;
    private let QuestsSystem: ref<QuestsSystem>;
    private let AutoDriveSystem: ref<AutoDriveSystem>;
    private let EnergySystem: ref<DFEnergySystem>;
    private let ImpairedDrivingSystem: ref<DFImpairedDrivingSystem>;
    private let blackoutMotorcycleSequenceFailsafeCounter: Int32 = 0;
    private let shouldRestoreRadioAfterBlackout: Bool = false;
    private let factListenerPlayBlackoutAnim: Uint32;
    public let contextuallyDelayedBlackoutAnimationDelayID: DelayID;
    public let blackoutForceBikeDismountRecheckAnimValidityDelayID: DelayID;
    private const let contextuallyDelayedBlackoutAnimationDelayInterval: Float = 0.25;
    private const let blackoutForceBikeDismountRecheckAnimValidityDelayInterval: Float = 0.5;

    public final static func GetInstance(gameInstance: GameInstance) -> ref<DFBlackoutSystem> {
        //DFProfile();
        let instance: ref<DFBlackoutSystem> = GameInstance.GetScriptableSystemsContainer(gameInstance).Get(NameOf<DFBlackoutSystem>()) as DFBlackoutSystem;
        return instance;
    }

    public final static func Get() -> ref<DFBlackoutSystem> {
        //DFProfile();
        return DFBlackoutSystem.GetInstance(GetGameInstance());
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
        return this.Settings.blackoutEnabled;
    }

    private func GetSystemToggleSettingString() -> String {
        //DFProfile();
        return "blackoutEnabled";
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
        this.NotificationService = DFNotificationService.GetInstance(gameInstance);
        this.QuestsSystem = gameInstance.GetQuestsSystem();
        this.AutoDriveSystem = GameInstance.GetScriptableSystemsContainer(gameInstance).Get(NameOf<AutoDriveSystem>()) as AutoDriveSystem;
        this.EnergySystem = DFEnergySystem.GetInstance(gameInstance);
        this.ImpairedDrivingSystem = DFImpairedDrivingSystem.GetInstance(gameInstance);
    }

    private func GetBlackboards(attachedPlayer: ref<PlayerPuppet>) -> Void {}
    public func SetupData() -> Void {}
    private func RegisterAllRequiredDelayCallbacks() -> Void {}

    private func RegisterListeners() -> Void {
        //DFProfile();
        this.factListenerPlayBlackoutAnim = this.QuestsSystem.RegisterListener(this.GetStartBlackoutFactAction(), this, n"OnPlayBlackoutAnimFactChanged");
    }

    private func UnregisterListeners() -> Void {
        //DFProfile();
        this.QuestsSystem.UnregisterListener(this.GetStartBlackoutFactAction(), this.factListenerPlayBlackoutAnim);
        this.factListenerPlayBlackoutAnim = 0u;
    }

    public func UnregisterAllDelayCallbacks() -> Void {
        //DFProfile();
        this.UnregisterContextuallyDelayedBlackoutAnimation();
        this.UnregisterBlackoutForceBikeDismountRecheckAnimValidity();
    }

    public func OnTimeSkipStart() -> Void {}
    public func OnTimeSkipCancelled() -> Void {}
    public func OnTimeSkipBegin() -> Void {}
    public func OnTimeSkipFinished(data: DFTimeSkipData) -> Void {}

    public func OnSettingChangedSpecific(changedSettings: array<String>) -> Void {
        //DFProfile();
        if Equals(this.state, DFSystemState.Uninitialized) { return; }

        if ArrayContains(changedSettings, this.GetSystemToggleSettingString()) {
            // Startup reconciliation can follow a request from Energy's InitSpecific.
            this.UnregisterAllDelayCallbacks();
            this.AnimationService.ClearQueuedBlackout();

            //#if feature:crash
            this.AnimationService.ClearQueuedCrash();
            //#endif feature:crash

            this.CheckIfPlayerShouldBlackOut();
        }
    }

    //
    //  Blackout Animations
    //
    public final func RequestBlackoutFromEnergy() -> Void {
        //DFProfile();

        //#if feature:crash
        let biocorruption: ref<DFBiocorruptionConditionSystem> = DFBiocorruptionConditionSystem.Get();
        // Ensure that a vomit takes place, if necessary. If this Blackout turns out not to include a vomit,
        // we'll get that data back after the event and can re-queue it at that time.
        // TODO - Check Crash stack count
        if NotEquals(biocorruption.GetCrashQueued(), DFQueuedCrashType.None) && biocorruption.GetConditionLevel() > 1u {
            this.QuestsSystem.SetFact(this.AnimationService.GetNextBlackoutShouldIncludeCrashFact(), 1);

            // If a Crash animation is already queued, unqueue it.
            this.AnimationService.UnqueuePendingCrashAnim();
        } else {
            this.QuestsSystem.SetFact(this.AnimationService.GetNextBlackoutShouldIncludeCrashFact(), 0);
        }
        //#else
        //this.QuestsSystem.SetFact(this.AnimationService.GetNextBlackoutShouldIncludeCrashFact(), 0);
        //#endif feature:crash

        this.TryToQueueBlackoutAnimation();
    }

    public final func TryToQueueBlackoutAnimation() -> Void {
        //DFProfile();
        if DFRunGuard(this) { return; }

        DFLog(this, "-----------");
        DFLog(this, "-----------");
        DFLog(this, "TryToStartBlackoutAnimation");
        DFLog(this, "-----------");
        DFLog(this, "-----------");

        if !this.GetSystemToggleSettingValue() {
            DFLog(this, "    Setting disabled!");
            return;
        }

        if this.AnimationService.IsBlackoutQueued() {
            DFLog(this, "    Ignoring request, a blackout animation is already queued!");
            return;
        }

        if this.AnimationService.IsBlackoutPlaying() {
            DFLog(this, "    Ignoring request, a blackout animation is currently playing!");
            return;
        }

        let gs: GameState = this.GameStateService.GetGameState(this);
        if Equals(gs, GameState.Valid) {
            DFLog(this, "    Game State is Valid, continuing.");
        } else if Equals(gs, GameState.TemporarilyInvalid) {
            DFLog(this, "    Game State is Temporarily Invalid, checking again.");
            this.RegisterContextuallyDelayedBlackoutAnimation();
            return;
        }

        if this.ImpairedDrivingSystem.controlLossHappeningNow {
            DFLog(this, "    Impaired driving action in progress, checking again.");
            this.RegisterContextuallyDelayedBlackoutAnimation();
            return;
        }

        let gameInstance: GameInstance = GetGameInstance();

        let vehicleObj: wref<VehicleObject>;
        VehicleComponent.GetVehicle(gameInstance, this.player, vehicleObj);
        let vc: wref<VehicleComponent> = vehicleObj.GetVehicleComponent();

        if !this.IsPlayerInAllowedStateForBlackoutAnimation() {
            DFLog(this, "    Player is not in allowed state for blackout animation, checking again.");
            this.RegisterContextuallyDelayedBlackoutAnimation();
            return;
        }

        let blackoutAnim: DFBlackoutAnimDatum;

        let hasSpaceBehind: Bool = this.PlayerHasSpaceBehind(0.90, 1.50, 1.25);
        let hasSpaceLeft: Bool = this.PlayerHasSpaceLeft(0.90, 1.50, 1.25);
        let hasSpaceRight: Bool = this.PlayerHasSpaceRight(0.90, 1.50, 1.25);
        let cliffBehind: Bool = this.IsCliffBehind();
        let floorTooSteep: Bool = this.AnimationService.IsFloorTooSteep();

        let validFullAnims: array<DFBlackoutAnimFullSubtype>;
        if !floorTooSteep {
            if !cliffBehind && hasSpaceBehind {
                DFLog(this, "    Full - Back allowed!");
                ArrayPush(validFullAnims, DFBlackoutAnimFullSubtype.Back);
            }

            if hasSpaceLeft {
                DFLog(this, "    Full - Left allowed!");
                ArrayPush(validFullAnims, DFBlackoutAnimFullSubtype.Left);
            }

            if hasSpaceRight {
                DFLog(this, "    Full - Right allowed!");
                ArrayPush(validFullAnims, DFBlackoutAnimFullSubtype.Right);
            }
        }

        if IsDefined(vehicleObj) && IsDefined(vc) {
            if vehicleObj.IsQuest() {
                DFLog(this, "    In a quest vehicle, checking again.");
                this.RegisterContextuallyDelayedBlackoutAnimation();
                return;

            } else if vehicleObj == (vehicleObj as BikeObject) {
                let recordID: TweakDBID = vc.GetVehicle().GetRecordID();
                let vehicleRecord: ref<Vehicle_Record> = TweakDBInterface.GetVehicleRecord(recordID);
                let vehicleDataPackage: ref<VehicleDataPackage_Record> = vehicleRecord.VehDataPackage();
                let collisionForce: Vector4 = -vehicleObj.GetLinearVelocity();

                if Vector4.Length(collisionForce) > (vehicleDataPackage.KnockOffForce() * 1.5) && Vector4.Length(collisionForce) <= (vehicleDataPackage.KnockOffForce() * 1.75) {
                    DFLog(this, "    On a motorcycle and within speed tolerance; starting sequence!");
                    vc.DarkFutureForceBikeDismount(this.player);
                    this.RegisterBlackoutForceBikeDismountCheckAnimValidity();
                } else {
                    DFLog(this, "    On a motorcycle, but going too fast/slow for forced dismount!");
                    if Vector4.Length(collisionForce) > (vehicleDataPackage.KnockOffForce() * 1.75) {
                        DFLog(this, "        Forcing brakes!");
                        vehicleObj.ForceBrakesUntilStoppedOrFor(4.0);
                    }

                    this.RegisterContextuallyDelayedBlackoutAnimation();
                    return;
                }
            } else if VehicleComponent.IsDriver(gameInstance, this.player) {
                if this.AutoDriveSystem.GetAutodriveEnabled() {
                    if this.AutoDriveSystem.GetAutodriveIsDelamain() {
                        DFLog(this, "    In a Delamain! Checking again.");
                        this.RegisterContextuallyDelayedBlackoutAnimation();
                    } else {
                        DFLog(this, "    In a vehicle (moving) with AutoDrive; stopping vehicle and starting sequence!");
                        this.AutoDriveSystem.SetAutodriveEnabled(false);
                        vehicleObj.ForceBrakesUntilStoppedOrFor(4.0);
                        blackoutAnim.type = DFBlackoutAnimType.AutoDrive;
                        this.AnimationService.QueueBlackoutAnim(blackoutAnim);
                    }

                } else if this.GetVehicleSpeedInMph(vehicleObj) > 1 {
                    DFLog(this, "    In a vehicle (moving); starting sequence!");
                    vehicleObj.ForceBrakesUntilStoppedOrFor(4.0);
                    blackoutAnim.type = DFBlackoutAnimType.VehicleMoving;
                    this.AnimationService.QueueBlackoutAnim(blackoutAnim);
                } else {
                    DFLog(this, "    In a vehicle (stationary); playing anim!");
                    blackoutAnim.type = DFBlackoutAnimType.Vehicle;
                    this.AnimationService.QueueBlackoutAnim(blackoutAnim);
                }
            } else {
                DFLog(this, "    Passenger in a vehicle, checking again.");
                this.RegisterContextuallyDelayedBlackoutAnimation();
            }
        } else if ArraySize(validFullAnims) > 0 {
            DFLog(this, "    Playing full anim!");
            blackoutAnim.type = DFBlackoutAnimType.Full;
            blackoutAnim.subType = validFullAnims[RandRangeInclusive(0, ArraySize(validFullAnims) - 1)];

            this.AnimationService.QueueBlackoutAnim(blackoutAnim);

        } else {
            DFLog(this, "    Playing blocked anim!");

            blackoutAnim.type = DFBlackoutAnimType.Blocked;
            this.AnimationService.QueueBlackoutAnim(blackoutAnim);
        }
    }

    private final func GetVehicleSpeedInMph(vehicleObj: ref<VehicleObject>) -> Int32 {
        //DFProfile();
        let speedValue: Int32 = -1;

        if IsDefined(vehicleObj) {
            let rawSpeed: Float = vehicleObj.GetCurrentSpeed();
            let velocity: Float = AbsF(rawSpeed);
            let multiplier: Float = GameInstance.GetStatsDataSystem(GetGameInstance()).GetValueFromCurve(n"vehicle_ui", velocity, n"speed_to_multiplier");
            speedValue = RoundMath(velocity * multiplier);
        }

        return speedValue;
    }

    private final func GetLastBlackoutHoursSleptFact() -> CName {
        //DFProfile();
        return n"df_fact_last_blackout_hours_slept";
    }

    // A blackout already playing must finish its time skip and restore the radio
    // even if the system was suspended during playback.
    private final func OnPlayBlackoutAnimFactChanged(value: Int32) -> Void {
        //DFProfile();
        if value == 0 {
            // Clear the notification queue prior to blacking out.
            this.NotificationService.ClearAllNotificationQueues();

            // Calculate future hours.
            let calculatedFutureHours: DFFutureHoursData = DFInteractionSystem.Get().GetCalculatedValuesForFutureHours(DFTimeSkipType.Blackout, GameTime.Hours(GameInstance.GetTimeSystem(GetGameInstance()).GetGameTime()));

            // "Sleep"
            let hoursSlept: Int32 = this.QuestsSystem.GetFact(this.GetLastBlackoutHoursSleptFact());
            let tsd: DFTimeSkipData;
            tsd.hoursSkipped = hoursSlept;
            tsd.targetNeedValues = calculatedFutureHours.futureNeedsData[hoursSlept - 1];
            tsd.targetAddictionValues = calculatedFutureHours.futureAddictionData[hoursSlept - 1];
            tsd.targetHumanityLossValues = calculatedFutureHours.futureHumanityLossData[hoursSlept - 1];
            tsd.targetBiocorruptionValues = calculatedFutureHours.futureBiocorruptionData[hoursSlept - 1];
            tsd.timeSkipType = DFTimeSkipType.Blackout;
            tsd.skipSevereNeedMessage = true;
            DFMainSystem.Get().DispatchTimeSkipFinishedEvent(tsd);

            // Standard time skip handling.
            GameTimeUtils.FastForwardPlayerState(this.player);

            // Restore radio.
            this.HandleRadioOnBlackout(true);

            // Tell the rest of the system that the animation finished playing.
            this.AnimationService.OnAnimFinishedPlaying();
        }
    }

    public final func OnBlackoutForceBikeDismountCheckAnimValidity() -> Void {
        //DFProfile();
        if DFRunGuard(this) { return; }
        if (this.player.IsMovingHorizontally() || this.player.IsMovingVertically() || VehicleComponent.IsMountedToVehicle(GetGameInstance(), this.player)) && this.blackoutMotorcycleSequenceFailsafeCounter < 50 {
            DFLog(this, "    Player still moving, trying again. Failsafe counter: " + ToString(this.blackoutMotorcycleSequenceFailsafeCounter));
            this.blackoutMotorcycleSequenceFailsafeCounter += 1;
            this.RegisterBlackoutForceBikeDismountCheckAnimValidity();
            return;
        }

        // Reset the counter.
        this.blackoutMotorcycleSequenceFailsafeCounter = 0;

        if !this.IsPlayerInAllowedStateForForcedBikeDismountBlackoutAnimation() {
            DFLog(this, "    Player in invalid state after dismount (such as swimming); playing alternative anim!");
            this.QuestsSystem.SetFact(this.GetBlackoutForceBikeDismountAnimValidityStateFact(), EnumInt<DFBlackoutBikeDismountAnimType>(DFBlackoutBikeDismountAnimType.Limited));

        } else if this.AnimationService.IsFloorTooSteep() || !this.PlayerHasSpaceBehind(0.90, 1.50, 1.25) || this.IsCliffBehind() {
            DFLog(this, "    Floor too steep or no room behind; playing blocked anim!");
            this.QuestsSystem.SetFact(this.GetBlackoutForceBikeDismountAnimValidityStateFact(), EnumInt<DFBlackoutBikeDismountAnimType>(DFBlackoutBikeDismountAnimType.Blocked));

        } else {
            DFLog(this, "    Playing full anim!");
            this.QuestsSystem.SetFact(this.GetBlackoutForceBikeDismountAnimValidityStateFact(), EnumInt<DFBlackoutBikeDismountAnimType>(DFBlackoutBikeDismountAnimType.Full));
        }

        let blackoutAnim: DFBlackoutAnimDatum;
        blackoutAnim.type = DFBlackoutAnimType.Bike;
        this.AnimationService.QueueBlackoutAnim(blackoutAnim);
    }

    public final func HandleRadioOnBlackout(turnOn: Bool) -> Void {
        //DFProfile();
        DFLog(this, "    Handling radio: " + ToString(turnOn));
        if turnOn {
            if this.shouldRestoreRadioAfterBlackout {
                this.shouldRestoreRadioAfterBlackout = false;
                DarkFutureSendRadioEvent(this.player, true, false, 0);
            }
        } else {
            let pocketRadio: ref<PocketRadio> = this.player.GetPocketRadio();
            if pocketRadio.IsActive() {
                this.shouldRestoreRadioAfterBlackout = true;
                DarkFutureSendRadioEvent(this.player, false, false, -1);
            }
        }
    }

    private final func IsCliffBehind() -> Bool {
        //DFProfile();
        let raycastResult: TraceResult;
        let floorAngle: Float;
        let playerWorldPos: Vector4 = this.player.GetWorldPosition();
        let startPosition: Vector4 = playerWorldPos + Vector4(0.00, 0.00, 0.00, 0.00);
        let endPosition: Vector4 = playerWorldPos + Vector4(0.00, 0.00, -1.5, 0.00);
        if GameInstance.GetSpatialQueriesSystem(GetGameInstance()).SyncRaycastByCollisionGroup(startPosition, endPosition, n"Static", raycastResult, true, false) {
            floorAngle = Vector4.GetAngleBetween(Cast<Vector4>(raycastResult.normal), this.player.GetWorldUp());
            if floorAngle >= TDB.GetFloat(t"AIGeneralSettings.maxAllowedIncapacitatedFloorAngle") {
                DFLog(this, "      - Cliff behind!");
                return true;
            } else {
                return false;
            }
        };
        return false;
    }

    private final func PlayerHasSpaceBehind(areaWidth: Float, areaLength: Float, areaHeight: Float) -> Bool {
        //DFProfile();
        let gameInstance: GameInstance = GetGameInstance();
        let SQS: ref<SpatialQueriesSystem> = GameInstance.GetSpatialQueriesSystem(gameInstance);

        let boxDimensions: Vector4;
        let boxOrientation: EulerAngles;
        let fitTestOvelap: TraceResult;
        let overlapSuccessStatic: Bool;
        let overlapSuccessVehicle: Bool;
        let queryDirection: Vector4 = this.player.GetWorldForward() * -1.0;
        queryDirection.Z = 0.00;
        queryDirection = Vector4.Normalize(queryDirection);
        boxDimensions.X = areaWidth * 0.50;
        boxDimensions.Y = areaLength * 0.50;
        boxDimensions.Z = areaHeight * 0.50;
        let queryPosition: Vector4 = this.player.GetWorldPosition();
        queryPosition.Z += boxDimensions.Z + 0.6; // Ground clearance
        queryPosition += boxDimensions.Y * queryDirection;
        boxOrientation = Quaternion.ToEulerAngles(Quaternion.BuildFromDirectionVector(queryDirection));
        overlapSuccessStatic = SQS.Overlap(boxDimensions, queryPosition, boxOrientation, n"Static", fitTestOvelap);
        overlapSuccessVehicle = SQS.Overlap(boxDimensions, queryPosition, boxOrientation, n"Vehicle", fitTestOvelap);
        let hasSpace: Bool = !overlapSuccessStatic && !overlapSuccessVehicle;
        if !hasSpace {
            DFLog(this, "      - Not enough space behind!");
        }
        return hasSpace;
    }

    private final func PlayerHasSpaceLeft(areaWidth: Float, areaLength: Float, areaHeight: Float) -> Bool {
        //DFProfile();
        let gameInstance: GameInstance = GetGameInstance();
        let SQS: ref<SpatialQueriesSystem> = GameInstance.GetSpatialQueriesSystem(gameInstance);

        let boxDimensions: Vector4;
        let boxOrientation: EulerAngles;
        let fitTestOvelap: TraceResult;
        let overlapSuccessStatic: Bool;
        let overlapSuccessVehicle: Bool;
        let queryDirection: Vector4 = this.player.GetWorldRight() * -1.0;
        queryDirection.Z = 0.00;
        queryDirection = Vector4.Normalize(queryDirection);
        boxDimensions.X = areaWidth * 0.50;
        boxDimensions.Y = areaLength * 0.50;
        boxDimensions.Z = areaHeight * 0.50;
        let queryPosition: Vector4 = this.player.GetWorldPosition();
        queryPosition.Z += boxDimensions.Z + 0.6; // Ground clearance
        queryPosition += boxDimensions.Y * queryDirection;
        boxOrientation = Quaternion.ToEulerAngles(Quaternion.BuildFromDirectionVector(queryDirection));
        overlapSuccessStatic = SQS.Overlap(boxDimensions, queryPosition, boxOrientation, n"Static", fitTestOvelap);
        overlapSuccessVehicle = SQS.Overlap(boxDimensions, queryPosition, boxOrientation, n"Vehicle", fitTestOvelap);
        let hasSpace: Bool = !overlapSuccessStatic && !overlapSuccessVehicle;
        if !hasSpace {
            DFLog(this, "      - Not enough space behind!");
        }
        return hasSpace;
    }

    private final func PlayerHasSpaceRight(areaWidth: Float, areaLength: Float, areaHeight: Float) -> Bool {
        //DFProfile();
        let gameInstance: GameInstance = GetGameInstance();
        let SQS: ref<SpatialQueriesSystem> = GameInstance.GetSpatialQueriesSystem(gameInstance);

        let boxDimensions: Vector4;
        let boxOrientation: EulerAngles;
        let fitTestOvelap: TraceResult;
        let overlapSuccessStatic: Bool;
        let overlapSuccessVehicle: Bool;
        let queryDirection: Vector4 = this.player.GetWorldRight();
        queryDirection.Z = 0.00;
        queryDirection = Vector4.Normalize(queryDirection);
        boxDimensions.X = areaWidth * 0.50;
        boxDimensions.Y = areaLength * 0.50;
        boxDimensions.Z = areaHeight * 0.50;
        let queryPosition: Vector4 = this.player.GetWorldPosition();
        queryPosition.Z += boxDimensions.Z + 0.6; // Ground clearance
        queryPosition += boxDimensions.Y * queryDirection;
        boxOrientation = Quaternion.ToEulerAngles(Quaternion.BuildFromDirectionVector(queryDirection));
        overlapSuccessStatic = SQS.Overlap(boxDimensions, queryPosition, boxOrientation, n"Static", fitTestOvelap);
        overlapSuccessVehicle = SQS.Overlap(boxDimensions, queryPosition, boxOrientation, n"Vehicle", fitTestOvelap);
        let hasSpace: Bool = !overlapSuccessStatic && !overlapSuccessVehicle;
        if !hasSpace {
            DFLog(this, "      - Not enough space behind!");
        }
        return hasSpace;
    }

    private final func IsExitVehicleBlocked() -> Bool {
        //DFProfile();
        let vehicle: ref<VehicleObject>;
        let vehicleWeak: wref<VehicleObject>;
        let gameInstance: GameInstance = GetGameInstance();

        if StatusEffectSystem.ObjectHasStatusEffectWithTag(this.player, n"VehicleScene") {
            return true;
        };
        if StatusEffectSystem.ObjectHasStatusEffectWithTag(this.player, n"VehicleCombat") {
            return true;
        };
        if StatusEffectSystem.ObjectHasStatusEffectWithTag(this.player, n"VehicleBlockExit") {
            return true;
        };
        if GameInstance.GetPhotoModeSystem(gameInstance).IsPhotoModeActive() {
            return true;
        };
        if GameInstance.GetRacingSystem(gameInstance).IsRaceInProgress() {
            return true;
        };

        VehicleComponent.GetVehicle(gameInstance, this.player, vehicleWeak);
        vehicle = vehicleWeak;
        if IsDefined(vehicle) && vehicle.IsFlippedOver() && vehicle.RecordHasTag(n"Important") {
            return true;
        };

        return false;
    }

    public final func CheckIfPlayerShouldBlackOut() -> Void {
        //DFProfile();
        if DFRunGuard(this) { return; }

        if this.EnergySystem.GetNeedValue() == 0.0 {
            this.TryToQueueBlackoutAnimation();
        }
    }

    private final func IsPlayerInAllowedStateForForcedBikeDismountBlackoutAnimation() -> Bool {
        //DFProfile();
        let validGameState: Bool = this.GameStateService.IsValidGameState(this);
        let isSwimming: Bool = PlayerPuppet.IsSwimming(this.player);

        if validGameState &&
            !isSwimming {
                return true;
        }

        DFLog(this, "    Returning false. State: ");
        DFLog(this, "        validGameState (expected true): " + ToString(validGameState));
        DFLog(this, "        isSwimming (expected false): "  + ToString(isSwimming));

        return false;
    }

    private final func IsPlayerInAllowedStateForBlackoutAnimation() -> Bool {
        //DFProfile();
        let bbDefs: ref<AllBlackboardDefinitions> = GetAllBlackboardDefs();

        let psmBBoard: ref<IBlackboard> = this.player.GetPlayerStateMachineBlackboard();
        let uiBBoard: ref<IBlackboard> = GameInstance.GetBlackboardSystem(GetGameInstance()).Get(bbDefs.UIInteractions);
        let dialogChoiceHubs: DialogChoiceHubs = FromVariant<DialogChoiceHubs>(uiBBoard.GetVariant(bbDefs.UIInteractions.DialogChoiceHubs));
        let noDialogueChoiceHubsShown: Bool = ArraySize(dialogChoiceHubs.choiceHubs) == 0;
        let inRelaxActionMode: Bool = this.AnimationService.IsInRelaxActionMode();

        let variantData: Variant = psmBBoard.GetVariant(GetAllBlackboardDefs().PlayerStateMachine.SecurityZoneData);
        let securityData: SecurityAreaData;
        if IsDefined(variantData) {
            securityData = FromVariant<SecurityAreaData>(variantData);
        };

        let blockTimeSkip: Bool = psmBBoard.GetInt(bbDefs.PlayerStateMachine.Combat) == 1 ||
                                  StatusEffectSystem.ObjectHasStatusEffectWithTag(this.player, n"NoTimeSkip") ||
                                  this.player.IsMovingVertically() ||
                                  PlayerPuppet.IsSwimming(this.player) ||
                                  securityData.securityAreaType > ESecurityAreaType.SAFE ||
                                  GameInstance.GetPhoneManager(GetGameInstance()).IsPhoneCallActive() ||
                                  psmBBoard.GetBool(bbDefs.PlayerStateMachine.Carrying);

        if this.AnimationService.IsPlayerInAllowedStateForAnyAnimation(true, this.IsExitVehicleBlocked()) &&
            (noDialogueChoiceHubsShown || inRelaxActionMode) &&
            (!blockTimeSkip || inRelaxActionMode) {
                return true;
        }

        DFLog(this, "    Returning false. State: ");
        DFLog(this, "        noDialogueChoiceHubsShown (Expected: true): " + ToString(noDialogueChoiceHubsShown) + ", overridden by inRelaxActionMode: " + ToString(inRelaxActionMode));
        DFLog(this, "        blockTimeSkip (Expected: false): " + ToString(blockTimeSkip) + ", overridden by inRelaxActionMode: " + ToString(inRelaxActionMode));

        return false;
    }

    public final func Play(anim: DFBlackoutAnimDatum) -> Void {
        //DFProfile();
        this.QuestsSystem.SetFact(this.GetFullBlackoutAnimSubtypeFactAction(), EnumInt<DFBlackoutAnimFullSubtype>(anim.subType));
        this.QuestsSystem.SetFact(this.GetStartBlackoutFactAction(), EnumInt<DFBlackoutAnimType>(anim.type));
    }

    private final func GetFullBlackoutAnimSubtypeFactAction() -> CName {
        //DFProfile();
        return n"df_fact_blackout_anim_full_subtype";
    }

    private final func GetStartBlackoutFactAction() -> CName {
        //DFProfile();
        return n"df_fact_start_blackout_anim";
    }

    private final func GetBlackoutForceBikeDismountCheckAnimValidityFactAction() -> CName {
        //DFProfile();
        return n"df_fact_action_blackout_force_bike_dismount_check_anim_validity";
    }

    private final func GetBlackoutForceBikeDismountAnimValidityStateFact() -> CName {
        //DFProfile();
        return n"df_fact_blackout_force_bike_dismount_anim_validity_state";
    }

    private final func RegisterContextuallyDelayedBlackoutAnimation() -> Void {
        //DFProfile();
        RegisterDFDelayCallback(this.DelaySystem, ContextuallyDelayedBlackoutAnimationDelayCallback.Create(), this.contextuallyDelayedBlackoutAnimationDelayID, this.contextuallyDelayedBlackoutAnimationDelayInterval);
    }

    private final func RegisterBlackoutForceBikeDismountCheckAnimValidity() -> Void {
        //DFProfile();
        RegisterDFDelayCallback(this.DelaySystem, BlackoutForceBikeDismountRecheckAnimValidityDelayCallback.Create(), this.blackoutForceBikeDismountRecheckAnimValidityDelayID, this.blackoutForceBikeDismountRecheckAnimValidityDelayInterval);
    }

    private final func UnregisterContextuallyDelayedBlackoutAnimation() -> Void {
        //DFProfile();
        UnregisterDFDelayCallback(this.DelaySystem, this.contextuallyDelayedBlackoutAnimationDelayID);
    }

    private final func UnregisterBlackoutForceBikeDismountRecheckAnimValidity() -> Void {
        //DFProfile();
        UnregisterDFDelayCallback(this.DelaySystem, this.blackoutForceBikeDismountRecheckAnimValidityDelayID);
    }
}

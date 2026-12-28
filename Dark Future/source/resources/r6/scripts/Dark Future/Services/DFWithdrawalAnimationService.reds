// -----------------------------------------------------------------------------
// DFWithdrawalAnimationService
// -----------------------------------------------------------------------------
//
// - Selects withdrawal animations after time skips and handles playback and first-playback messages.
//

module DarkFuture.Services

import DarkFuture.Logging.*
import DarkFuture.System.*
import DarkFuture.Utils.*
import DarkFuture.Settings.DFSettings
import DarkFuture.Main.{
    DFAddictionDatum,
    DFAddictionUpdateDatum,
    DFTimeSkipData,
    DFTimeSkipType
}
import DarkFuture.Addictions.{
    DFAddictionSystemBase,
    DFNicotineAddictionSystem,
    DFAlcoholAddictionSystem,
    DFNarcoticAddictionSystem
}

private struct DFFutureAllowedWithdrawalAnims {
    public persistent let allowNicotine: Bool;
    public persistent let allowAlcohol: Bool;
    public persistent let allowNarcotic: Bool;
}

private enum DFAddictionWithdrawalAnimSeverity {
    Invalid = 0,
    Low = 1,
    High = 2
}

private struct DFWithdrawalAnimDatum {
    let type: DFAddictionType;
    let severity: DFAddictionWithdrawalAnimSeverity;
}

class DFWithdrawalAnimationServiceEventListener extends DFSystemEventListener {
    private func GetSystemInstance() -> wref<DFWithdrawalAnimationService> {
        //DFProfile();
        return DFWithdrawalAnimationService.Get();
    }
}

public final class DFWithdrawalAnimationService extends DFSystem {
    private persistent let futureAllowedWithdrawalAnims: DFFutureAllowedWithdrawalAnims;

    private let AnimationService: ref<DFAnimationService>;
    private let QuestsSystem: ref<QuestsSystem>;
    private let NotificationService: ref<DFNotificationService>;
    private let NicotineAddictionSystem: ref<DFNicotineAddictionSystem>;
    private let AlcoholAddictionSystem: ref<DFAlcoholAddictionSystem>;
    private let NarcoticAddictionSystem: ref<DFNarcoticAddictionSystem>;
    private let factListenerPlayWithdrawalAnim: Uint32;
    private let awaitingPlaybackCompletion: Bool;
    public final static func GetInstance(gameInstance: GameInstance) -> ref<DFWithdrawalAnimationService> {
        //DFProfile();
        let instance: ref<DFWithdrawalAnimationService> = GameInstance.GetScriptableSystemsContainer(gameInstance).Get(NameOf<DFWithdrawalAnimationService>()) as DFWithdrawalAnimationService;
        return instance;
    }

    public final static func Get() -> ref<DFWithdrawalAnimationService> {
        //DFProfile();
        return DFWithdrawalAnimationService.GetInstance(GetGameInstance());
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
        return this.Settings.withdrawalAnimationsEnabled;
    }

    private func GetSystemToggleSettingString() -> String {
        //DFProfile();
        return "withdrawalAnimationsEnabled";
    }

    public func InitSpecific(attachedPlayer: ref<PlayerPuppet>) -> Void {}

    public func DoPostSuspendActions() -> Void {
        //DFProfile();
        this.AnimationService.ClearQueuedWithdrawalAnim();
    }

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
        this.QuestsSystem = gameInstance.GetQuestsSystem();
        this.NotificationService = DFNotificationService.GetInstance(gameInstance);
        this.NicotineAddictionSystem = DFNicotineAddictionSystem.GetInstance(gameInstance);
        this.AlcoholAddictionSystem = DFAlcoholAddictionSystem.GetInstance(gameInstance);
        this.NarcoticAddictionSystem = DFNarcoticAddictionSystem.GetInstance(gameInstance);
    }

    private func GetBlackboards(attachedPlayer: ref<PlayerPuppet>) -> Void {}
    public func SetupData() -> Void {}
    private func RegisterAllRequiredDelayCallbacks() -> Void {}

    private func RegisterListeners() -> Void {}

    private func UnregisterListeners() -> Void {
        //DFProfile();
        this.UnregisterPlaybackCompletionListener();
    }

    public func UnregisterAllDelayCallbacks() -> Void {}
    public func OnTimeSkipStart() -> Void {}
    public func OnTimeSkipCancelled() -> Void {}
    public func OnTimeSkipBegin() -> Void {}
    public func OnTimeSkipFinished(data: DFTimeSkipData) -> Void {}

    public func OnSettingChangedSpecific(changedSettings: array<String>) -> Void {}

    //
    // Withdrawal Animations
    //
    public final func ClearRetriesForWorsenedWithdrawals(addictionData: DFAddictionDatum) -> Void {
        //DFProfile();
        // Fallback sounds consume any pending retry for the addictions that worsened.
        if addictionData.nicotine.isWithdrawalLevelWorsened {
            this.futureAllowedWithdrawalAnims.allowNicotine = false;
        }

        if addictionData.alcohol.isWithdrawalLevelWorsened {
            this.futureAllowedWithdrawalAnims.allowAlcohol = false;
        }

        if addictionData.narcotic.isWithdrawalLevelWorsened {
            this.futureAllowedWithdrawalAnims.allowNarcotic = false;
        }
    }

    // A selection suppresses fallback sounds even when playback must wait for another time skip.
    public final func SelectWithdrawalAnimation(addictionData: DFAddictionDatum, timeSkipType: DFTimeSkipType) -> Bool {
        //DFProfile();
        if DFRunGuard(this) { return false; }

        DFLog(this, "-----------");
        DFLog(this, "-----------");
        DFLog(this, "SelectWithdrawalAnimation");
        DFLog(this, "-----------");
        DFLog(this, "-----------");

        // Which addiction withdrawal is currently the most severe?
        let mostSevereAddiction: DFAddictionType = DFAddictionType.None;
        let mostSevereAddictionWithdrawalNerveLimit: Float = 100.0;
        let mostSevereAddictionWithdrawalAnimSeverity: DFAddictionWithdrawalAnimSeverity;

        let nicotineNerveLimits: array<Float> = this.NicotineAddictionSystem.GetAddictionNeedLimits();
        let nicotineNerveLimit: Float = nicotineNerveLimits[addictionData.nicotine.withdrawalLevel];

        // Clean up any stale flags.
        if addictionData.nicotine.withdrawalLevel == 0 {
            DFLog(this, "    Cleaning up possibly stale flag: allowNicotine");
            this.futureAllowedWithdrawalAnims.allowNicotine = false;
        }
        if addictionData.alcohol.withdrawalLevel == 0 {
            DFLog(this, "    Cleaning up possibly stale flag: allowAlcohol");
            this.futureAllowedWithdrawalAnims.allowAlcohol = false;
        }
        if addictionData.narcotic.withdrawalLevel == 0 {
            DFLog(this, "    Cleaning up possibly stale flag: allowNarcotic");
            this.futureAllowedWithdrawalAnims.allowNarcotic = false;
        }

        // Select an animation.
        if addictionData.nicotine.withdrawalLevel > 0 && nicotineNerveLimit <= mostSevereAddictionWithdrawalNerveLimit && (addictionData.nicotine.isWithdrawalLevelWorsened || this.futureAllowedWithdrawalAnims.allowNicotine) {
            DFLog(this, "    Nicotine withdrawal worsened OR we are allowing playback anyway...");
            if addictionData.nicotine.withdrawalLevel == 2 {
                DFLog(this, "    Nicotine withdrawal = 2...");
                if Equals(this.NicotineAddictionSystem.GetHasEverPlayedTier1WithdrawalAnim(), false) || RandRangeInclusive(1, 100) <= this.Settings.withdrawalAnimationChance {
                    DFLog(this, "    We've never played Nicotine Withdrawal Stage 2 animation before, or, the random roll succeeded!");
                    mostSevereAddiction = DFAddictionType.Nicotine;
                    mostSevereAddictionWithdrawalNerveLimit = nicotineNerveLimit;
                    mostSevereAddictionWithdrawalAnimSeverity = DFAddictionWithdrawalAnimSeverity.Low;
                }

            } else if addictionData.nicotine.withdrawalLevel >= 3 {
                DFLog(this, "    Nicotine withdrawal >= 3...");
                if Equals(this.NicotineAddictionSystem.GetHasEverPlayedTier2WithdrawalAnim(), false) || RandRangeInclusive(1, 100) <= this.Settings.withdrawalAnimationChance {
                    DFLog(this, "    We've never played Nicotine Withdrawal Stage 3 animation before, or, the random roll succeeded!");
                    mostSevereAddiction = DFAddictionType.Nicotine;
                    mostSevereAddictionWithdrawalNerveLimit = nicotineNerveLimit;
                    mostSevereAddictionWithdrawalAnimSeverity = DFAddictionWithdrawalAnimSeverity.High;
                }
            }
        }

        let alcoholNerveLimits: array<Float> = this.AlcoholAddictionSystem.GetAddictionNeedLimits();
        let alcoholNerveLimit: Float = alcoholNerveLimits[addictionData.alcohol.withdrawalLevel];
        if addictionData.alcohol.withdrawalLevel > 0 && alcoholNerveLimit <= mostSevereAddictionWithdrawalNerveLimit && (addictionData.alcohol.isWithdrawalLevelWorsened || this.futureAllowedWithdrawalAnims.allowAlcohol) {
            DFLog(this, "    Alcohol withdrawal worsened OR we are allowing playback anyway...");
            if addictionData.alcohol.withdrawalLevel == 2 {
                DFLog(this, "    Alcohol withdrawal = 2...");
                if Equals(this.AlcoholAddictionSystem.GetHasEverPlayedTier1WithdrawalAnim(), false) || RandRangeInclusive(1, 100) <= this.Settings.withdrawalAnimationChance {
                    DFLog(this, "    We've never played Alcohol Withdrawal Stage 2 animation before, or, the random roll succeeded!");
                    mostSevereAddiction = DFAddictionType.Alcohol;
                    mostSevereAddictionWithdrawalNerveLimit = alcoholNerveLimit;
                    mostSevereAddictionWithdrawalAnimSeverity = DFAddictionWithdrawalAnimSeverity.Low;
                }

            } else if addictionData.alcohol.withdrawalLevel >= 3 {
                DFLog(this, "    Alcohol withdrawal >= 3...");
                if Equals(this.AlcoholAddictionSystem.GetHasEverPlayedTier2WithdrawalAnim(), false) || RandRangeInclusive(1, 100) <= this.Settings.withdrawalAnimationChance {
                    DFLog(this, "    We've never played Alcohol Withdrawal Stage 3 animation before, or, the random roll succeeded!");
                    mostSevereAddiction = DFAddictionType.Alcohol;
                    mostSevereAddictionWithdrawalNerveLimit = alcoholNerveLimit;
                    mostSevereAddictionWithdrawalAnimSeverity = DFAddictionWithdrawalAnimSeverity.High;
                }
            }
        }

        let narcoticNerveLimits: array<Float> = this.NarcoticAddictionSystem.GetAddictionNeedLimits();
        let narcoticNerveLimit: Float = narcoticNerveLimits[addictionData.narcotic.withdrawalLevel];
        if addictionData.narcotic.withdrawalLevel > 0 && narcoticNerveLimit <= mostSevereAddictionWithdrawalNerveLimit && (addictionData.narcotic.isWithdrawalLevelWorsened || this.futureAllowedWithdrawalAnims.allowNarcotic) {
            DFLog(this, "    Narcotic withdrawal worsened OR we are allowing playback anyway...");
            if addictionData.narcotic.withdrawalLevel == 2 {
                DFLog(this, "    Narcotic withdrawal = 2...");
                if Equals(this.NarcoticAddictionSystem.GetHasEverPlayedTier1WithdrawalAnim(), false) || RandRangeInclusive(1, 100) <= this.Settings.withdrawalAnimationChance {
                    DFLog(this, "    We've never played Narcotic Withdrawal Stage 2 animation before, or, the random roll succeeded!");
                    mostSevereAddiction = DFAddictionType.Narcotic;
                    mostSevereAddictionWithdrawalNerveLimit = narcoticNerveLimit;
                    mostSevereAddictionWithdrawalAnimSeverity = DFAddictionWithdrawalAnimSeverity.Low;
                }

            } else if addictionData.narcotic.withdrawalLevel >= 3 {
                DFLog(this, "    Narcotic withdrawal >= 3...");
                if Equals(this.NarcoticAddictionSystem.GetHasEverPlayedTier2WithdrawalAnim(), false) || RandRangeInclusive(1, 100) <= this.Settings.withdrawalAnimationChance {
                    DFLog(this, "    We've never played Narcotic Withdrawal Stage 3 animation before, or, the random roll succeeded!");
                    mostSevereAddiction = DFAddictionType.Narcotic;
                    mostSevereAddictionWithdrawalNerveLimit = narcoticNerveLimit;
                    mostSevereAddictionWithdrawalAnimSeverity = DFAddictionWithdrawalAnimSeverity.High;
                }
            }
        }

        if Equals(mostSevereAddiction, DFAddictionType.None) {
            DFLog(this, "    We did not pick a Withdrawal Animation.");
            return false;
        }

        DFLog(this, "    We are going to play a Withdrawal Animation! mostSevereAddiction Type: " + ToString(mostSevereAddiction) + ", mostSevereAddictionWithdrawalNerveLimit: " + ToString(mostSevereAddictionWithdrawalNerveLimit));

        // Clear any existing audio notifications.
        this.NotificationService.ClearOutOfCombatAudioNotifications();

        let withdrawalAnim: DFWithdrawalAnimDatum;
        withdrawalAnim.type = mostSevereAddiction;
        withdrawalAnim.severity = mostSevereAddictionWithdrawalAnimSeverity;

        // If for any reason we can't queue this, or it is unqueued, allow it to be queued in the future irrespective of the Withdrawal Level worsening.
        if Equals(mostSevereAddiction, DFAddictionType.Nicotine) {
            this.futureAllowedWithdrawalAnims.allowNicotine = true;

        } else if Equals(mostSevereAddiction, DFAddictionType.Alcohol) {
            this.futureAllowedWithdrawalAnims.allowAlcohol = true;

        } else if Equals(mostSevereAddiction, DFAddictionType.Narcotic) {
            this.futureAllowedWithdrawalAnims.allowNarcotic = true;
        }

        // Did this Timeskip originate from a Blackout? If so, stop here and don't queue the animation. (We've already watched a lot.) We can try to play
        // it later on the next timeskip (futureAllowedWithdrawalAnims), if the condition is still valid.
        if Equals(timeSkipType, DFTimeSkipType.Blackout) {
            DFLog(this, "    Timeskip originated from Blackout. Exiting!");
            DFLog(this, "    futureAllowedWithdrawalAnims.allowNicotine: " + ToString(this.futureAllowedWithdrawalAnims.allowNicotine));
            DFLog(this, "    futureAllowedWithdrawalAnims.allowAlcohol: " + ToString(this.futureAllowedWithdrawalAnims.allowAlcohol));
            DFLog(this, "    futureAllowedWithdrawalAnims.allowNarcotic: " + ToString(this.futureAllowedWithdrawalAnims.allowNarcotic));
            return true;

        // Are we in an invalid state to play an animation? If so, stop here and don't queue the animation. We can try to play it later on the next
        // timeskip (futureAllowedWithdrawalAnims), if the condition is still valid.
        } else if !this.IsPlayerInAllowedStateForAddictionWithdrawalAnimation() {
            DFLog(this, "    Player is not in allowed state for withdrawal animation. Exiting!");
            DFLog(this, "    futureAllowedWithdrawalAnims.allowNicotine: " + ToString(this.futureAllowedWithdrawalAnims.allowNicotine));
            DFLog(this, "    futureAllowedWithdrawalAnims.allowAlcohol: " + ToString(this.futureAllowedWithdrawalAnims.allowAlcohol));
            DFLog(this, "    futureAllowedWithdrawalAnims.allowNarcotic: " + ToString(this.futureAllowedWithdrawalAnims.allowNarcotic));
            return true;

        }

        // If a blackout or crash is already queued, retry on the next time skip.

        //#IF FEATURE:BLACKOUT
        if this.AnimationService.IsBlackoutQueued() { return true; }
        //#ENDIF FEATURE:BLACKOUT

        //#IF FEATURE:CRASH
        if this.AnimationService.IsCrashQueued() { return true; }
        //#ENDIF FEATURE:CRASH

        this.AnimationService.QueueWithdrawalAnim(withdrawalAnim);
        return true;
    }

    private final func IsPlayerInAllowedStateForAddictionWithdrawalAnimation() -> Bool {
        //DFProfile();
        let gameInstance: GameInstance = GetGameInstance();
        let bbDefs: ref<AllBlackboardDefinitions> = GetAllBlackboardDefs();

        let bboard: ref<IBlackboard> = GameInstance.GetBlackboardSystem(gameInstance).Get(bbDefs.UIInteractions);
        let dialogChoiceHubs: DialogChoiceHubs = FromVariant<DialogChoiceHubs>(bboard.GetVariant(bbDefs.UIInteractions.DialogChoiceHubs));
        let noDialogueChoiceHubsShown: Bool = ArraySize(dialogChoiceHubs.choiceHubs) == 0;
        let inRelaxActionMode: Bool = this.AnimationService.IsInRelaxActionMode();

        // Since this is always the result of a time skip, ignore ground state checks. (Player can't skip time in mid-air, and
        // this was causing spurious failures when exiting a bed.)
        if this.AnimationService.IsPlayerInAllowedStateForAnyAnimation(false, false, true) && (noDialogueChoiceHubsShown || inRelaxActionMode) {
            return true;
        }

        DFLog(this, "    Returning false. State: ");
        DFLog(this, "        noDialogueChoiceHubsShown (Expected: true): " + ToString(noDialogueChoiceHubsShown) + ", overridden by inRelaxActionMode: " + ToString(inRelaxActionMode));

        return false;
    }

    public final func PreparePlayback(anim: DFWithdrawalAnimDatum) -> Void {
        //DFProfile();
        // Set first time playback and message data, and clear flags that would have allowed this anim to play in the future.
        if Equals(anim.type, DFAddictionType.Nicotine) {
            this.SetAddictionSystemWithdrawalAnimationFirstTimePlaybackData(this.NicotineAddictionSystem, anim.severity);
            this.futureAllowedWithdrawalAnims.allowNicotine = false;

        } else if Equals(anim.type, DFAddictionType.Alcohol) {
            this.SetAddictionSystemWithdrawalAnimationFirstTimePlaybackData(this.AlcoholAddictionSystem, anim.severity);
            this.futureAllowedWithdrawalAnims.allowAlcohol = false;

        } else if Equals(anim.type, DFAddictionType.Narcotic) {
            this.SetAddictionSystemWithdrawalAnimationFirstTimePlaybackData(this.NarcoticAddictionSystem, anim.severity);
            this.futureAllowedWithdrawalAnims.allowNarcotic = false;
        }
    }

    private final func SetAddictionSystemWithdrawalAnimationFirstTimePlaybackData(addictionSystem: ref<DFAddictionSystemBase>, animSeverity: DFAddictionWithdrawalAnimSeverity) -> Void {
        //DFProfile();
        if Equals(animSeverity, DFAddictionWithdrawalAnimSeverity.Low) && Equals(addictionSystem.GetHasEverPlayedTier1WithdrawalAnim(), false) {
            this.NotificationService.SetMessage(GetLocalizedTextByKey(addictionSystem.GetWithdrawalAnimationLowFirstTimeMessageKey()), SimpleMessageType.Negative);
            addictionSystem.SetHasEverPlayedTier1WithdrawalAnim(true);
        } else if Equals(animSeverity, DFAddictionWithdrawalAnimSeverity.High) && Equals(addictionSystem.GetHasEverPlayedTier2WithdrawalAnim(), false) {
            this.NotificationService.SetMessage(GetLocalizedTextByKey(addictionSystem.GetWithdrawalAnimationHighFirstTimeMessageKey()), SimpleMessageType.Negative);
            addictionSystem.SetHasEverPlayedTier2WithdrawalAnim(true);
        }
    }

    public final func Play(anim: DFWithdrawalAnimDatum) -> Void {
        //DFProfile();
        // An animation already playing must release the shared queue even if the setting is turned off.
        this.RegisterPlaybackCompletionListener();

        this.QuestsSystem.SetFact(this.GetAddictionWithdrawalAnimSeverityFact(), EnumInt<DFAddictionWithdrawalAnimSeverity>(anim.severity));
        this.QuestsSystem.SetFact(this.GetAddictionWithdrawalAnimType(), EnumInt<DFAddictionType>(anim.type));
        this.QuestsSystem.SetFact(this.GetStartWithdrawalAnimFactAction(), 1);
    }

    private final func OnPlayWithdrawalAnimFactChanged(value: Int32) -> Void {
        //DFProfile();
        if value == 0 && this.awaitingPlaybackCompletion {
            this.UnregisterPlaybackCompletionListener();

            // Tell the rest of the system that the animation finished playing.
            this.AnimationService.OnAnimFinishedPlaying();
        }
    }

    private final func GetAddictionWithdrawalAnimSeverityFact() -> CName {
        //DFProfile();
        return n"df_fact_addiction_withdrawal_anim_severity";
    }

    private final func GetAddictionWithdrawalAnimType() -> CName {
        //DFProfile();
        return n"df_fact_addiction_withdrawal_anim_type";
    }

    private final func GetStartWithdrawalAnimFactAction() -> CName {
        //DFProfile();
        return n"df_fact_start_addiction_withdrawal_anim";
    }

    //
    //  Registration
    //
    private final func RegisterPlaybackCompletionListener() -> Void {
        //DFProfile();
        this.factListenerPlayWithdrawalAnim = this.QuestsSystem.RegisterListener(this.GetStartWithdrawalAnimFactAction(), this, n"OnPlayWithdrawalAnimFactChanged");
        this.awaitingPlaybackCompletion = true;
    }

    //
    //  Unregistration
    //
    private final func UnregisterPlaybackCompletionListener() -> Void {
        //DFProfile();
        if !this.awaitingPlaybackCompletion { return; }

        this.QuestsSystem.UnregisterListener(this.GetStartWithdrawalAnimFactAction(), this.factListenerPlayWithdrawalAnim);
        this.factListenerPlayWithdrawalAnim = 0u;
        this.awaitingPlaybackCompletion = false;
    }
}

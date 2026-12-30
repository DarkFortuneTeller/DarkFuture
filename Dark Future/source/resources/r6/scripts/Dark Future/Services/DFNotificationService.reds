// -----------------------------------------------------------------------------
// DFNotificationService
// -----------------------------------------------------------------------------
//
// - A service that handles the playback of SFX, VFX, and message-based Notifications.
//

module DarkFuture.Services

import DarkFuture.Logging.*
import DarkFuture.System.*
import DarkFuture.DelayHelper.*
import DarkFuture.Utils.IsCoinFlipSuccessful
import DarkFuture.Main.DFTimeSkipData
import DarkFuture.Needs.DFEnergySystem
import DarkFuture.UI.DFHUDBarType

//#IF FEATURE:CONDITIONS_BASE
import DarkFuture.UI.DFHUDSegmentedIndicatorSegmentType
import DarkFuture.Conditions.DFConditionSystemBase
//#ENDIF FEATURE:CONDITIONS_BASE

/*
    General guidelines for notifications to help ensure good UX:

      * Audio cues *should not* play simultaneously, as they are often "grunts" in the player's voice.
          * The highest-priority cue should win (random if tie).

      * VFX can play simultaneously; most VFX seem to stack well with each other.
          * Some looping VFX require a callback to stop them.

      * HUD UI display (bar display, bar pulses, etc) can play simultaneously.

      * Warning messages can only display one at a time.
          * Warning messages are *distracting and interruptive*. Only use these when it is actually important.
          * When multiple messages of the same context try to display at around the same time, we should display
            a "combined" version instead to cut down on the amount of message spam.
          * In general, SFX, VFX, and UI HUD displays are more immersive and less distracting.
*/

public enum DFMessageContext {
    None = 0,
    Need = 1,
    CriticalNeed = 2,
    AlcoholAddiction = 3,
    NicotineAddiction = 4,
    NarcoticAddiction = 5,
    InjuryCondition = 6,
    HumanityLossCondition = 7,
    Cyberpsychosis = 8,
    BiocorruptionCondition = 9,
    Overdose = 10,
    EuphoriaAddiction = 11
}

public struct DFAudioCue {
    public let audio: CName;
    public let priority: Int32;
}

public struct DFVisualEffect {
    public let visualEffect: CName;
    public let stopCallback: ref<DFNotificationCallback>;
}

public struct DFBarUIDisplay {
    public let bar: DFHUDBarType;
    public let pulse: Bool;
    public let forceBright: Bool;
    public let ignoreSceneTier: Bool;
    public let showLock: Bool;
}

//#IF FEATURE:CONDITIONS_BASE
public struct DFSegmentedIndicatorUIDisplay {
    public let targetSegment: DFHUDSegmentedIndicatorSegmentType;
    public let pulse: Bool;
    public let forceBright: Bool;
    public let ignoreSceneTier: Bool;
}
//#ENDIF FEATURE:CONDITIONS_BASE

public struct DFMessage {
    public let key: CName;
    public let type: SimpleMessageType;
    public let context: DFMessageContext;
    public let combinedContextKey: CName;
    public let useCombinedContextKey: Bool;
    public let allowPlaybackInCombat: Bool;
    public let passKeyAsString: Bool;
    public let duration: Float;
}

public struct DFNotification {
    public let sfx: DFAudioCue;
    public let vfx: DFVisualEffect;
    public let needsUI: DFBarUIDisplay;
    public let message: DFMessage;

    //#IF FEATURE:CONDITIONS_BASE
    public let progression: DFProgressionNotification;
    //#ENDIF FEATURE:CONDITIONS_BASE

    public let callback: ref<DFNotificationCallback>;
    public let audioSceneFact: DFFactNameValue;
    public let allowPlaybackInCombat: Bool;
    public let allowLimitedGameplay: Bool;
    public let preventVFXIfIncompatibleVFXApplied: Bool;
}

//#IF FEATURE:CONDITIONS_BASE
public struct DFProgressionNotification {
    public let value: Int32;
    public let remainingPointsToLevelUp: Int32;
    public let barDelta: Int32;
    public let actualDelta: Int32;
    public let titleKey: CName;
    public let type: gamedataProficiencyType;
    public let currentLevel: Int32;
    public let isLevelMaxed: Bool;
    public let source: ref<DFConditionSystemBase>;
}

public class DFProgressionViewData extends ProgressionViewData {
    public let actualDelta: Int32;
}
//#ENDIF FEATURE:CONDITIONS_BASE

public struct DFFactNameValue {
    public let name: CName;
    public let value: Int32;
}

public struct DFNotificationPlaybackSet {
    public let sfxToPlay: DFAudioCue;
    public let vfxToPlay: array<DFVisualEffect>;
    public let needsUIToShow: array<DFBarUIDisplay>;

    //#IF FEATURE:CONDITIONS_BASE
    public let conditionsUIToShow: array<DFSegmentedIndicatorUIDisplay>;
    //#ENDIF FEATURE:CONDITIONS_BASE

    public let messagesToShow: array<DFMessage>;

    //#IF FEATURE:CONDITIONS_BASE
    public let progressionsToShow: DFProgressionNotificationPlaybackSet;
    //#ENDIF FEATURE:CONDITIONS_BASE

    public let factsToSet: array<DFFactNameValue>;
    public let callbacks: array<ref<DFNotificationCallback>>;
}

//#IF FEATURE:CONDITIONS_BASE
public struct DFProgressionNotificationPlaybackSet {
    public let injury: DFProgressionNotification;
    public let humanityLoss: DFProgressionNotification;
    public let biocorruption: DFProgressionNotification;
}
//#ENDIF FEATURE:CONDITIONS_BASE

public struct DFTutorial {
    public let title: String;
    public let message: String;
    public let iconID: TweakDBID;
    public let video: ResourceAsyncRef;
    public let videoType: VideoType;
}

public final class DFNotificationCallback extends IScriptable {
    // To use, extend this class and provide an implementation for Callback().
    public func Callback() -> Void {};
}

public class ProcessOutOfCombatNotificationQueueDelayCallback extends DFDelayCallback {
    public let NotificationService: wref<DFNotificationService>;
    public let allowLimitedGameplay: Bool = false;

    public static func Create(NotificationService: wref<DFNotificationService>, allowLimitedGameplay: Bool) -> ref<DFDelayCallback> {
        //DFProfile();
        let self: ref<ProcessOutOfCombatNotificationQueueDelayCallback> = new ProcessOutOfCombatNotificationQueueDelayCallback();
        self.NotificationService = NotificationService;
        self.allowLimitedGameplay = allowLimitedGameplay;
        return self;
    }

    public func InvalidateDelayID() -> Void {
        //DFProfile();
        this.NotificationService.processOutOfCombatNotificationQueueDelayID = GetInvalidDelayID();
    }

    public func Callback() -> Void {
        //DFProfile();
        this.NotificationService.OnProcessOutOfCombatNotificationQueue(this.allowLimitedGameplay);
    }
}

public class ProcessInCombatNotificationQueueDelayCallback extends DFDelayCallback {
    public let NotificationService: wref<DFNotificationService>;

    public static func Create(NotificationService: wref<DFNotificationService>) -> ref<DFDelayCallback> {
        //DFProfile();
        let self: ref<ProcessInCombatNotificationQueueDelayCallback> = new ProcessInCombatNotificationQueueDelayCallback();
        self.NotificationService = NotificationService;
        return self;
    }

    public func InvalidateDelayID() -> Void {
        //DFProfile();
        this.NotificationService.processInCombatNotificationQueueDelayID = GetInvalidDelayID();
    }

    public func Callback() -> Void {
        //DFProfile();
        this.NotificationService.OnProcessInCombatNotificationQueue();
    }
}

public class DisplayNextMessageDelayCallback extends DFDelayCallback {
    public let NotificationService: wref<DFNotificationService>;

    public static func Create(NotificationService: wref<DFNotificationService>) -> ref<DFDelayCallback> {
        //DFProfile();
        let self: ref<DisplayNextMessageDelayCallback> = new DisplayNextMessageDelayCallback();
        self.NotificationService = NotificationService;
        return self;
    }

    public func InvalidateDelayID() -> Void {
        //DFProfile();
        this.NotificationService.displayNextMessageDelayID = GetInvalidDelayID();
    }

    public func Callback() -> Void {
        //DFProfile();
        this.NotificationService.DisplayQueuedMessages();
    }
}

public class DisplayNextTutorialDelayCallback extends DFDelayCallback {
    public let NotificationService: wref<DFNotificationService>;

    public static func Create(NotificationService: wref<DFNotificationService>) -> ref<DFDelayCallback> {
        //DFProfile();
        let self: ref<DisplayNextTutorialDelayCallback> = new DisplayNextTutorialDelayCallback();
        self.NotificationService = NotificationService;
        return self;
    }

    public func InvalidateDelayID() -> Void {
        //DFProfile();
        this.NotificationService.displayNextTutorialDelayID = GetInvalidDelayID();
    }

    public func Callback() -> Void {
        //DFProfile();
        this.NotificationService.OnDisplayNextTutorial();
    }
}

public class DisplayNeedsHUDUIEvent extends CallbackSystemEvent {
    private let data: DFBarUIDisplay;

    public func GetData() -> DFBarUIDisplay {
        //DFProfile();
        return this.data;
    }

    public static func Create(data: DFBarUIDisplay) -> ref<DisplayNeedsHUDUIEvent> {
        //DFProfile();
        let event: ref<DisplayNeedsHUDUIEvent> = new DisplayNeedsHUDUIEvent();
        event.data = data;
        return event;
    }
}

class DFNotificationServiceEventListener extends DFSystemEventListener {
    private func GetSystemInstance() -> wref<DFNotificationService> {
        //DFProfile();
        return DFNotificationService.Get();
    }
}

public final class DFNotificationService extends DFSystem {
    private let blackboardSystem: ref<BlackboardSystem>;

    //#IF FEATURE:CONDITIONS_BASE
    private let itemsNotificationQueue: ref<ItemsNotificationQueue>;
    //#ENDIF FEATURE:CONDITIONS_BASE

    private let questsSystem: ref<QuestsSystem>;
    private let EnergySystem: ref<DFEnergySystem>;
    private let GameStateService: ref<DFGameStateService>;
    private let PlayerStateService: ref<DFPlayerStateService>;

    public let backpackController: ref<BackpackMainGameController>;

    private let inCombatNotificationQueue: array<DFNotification>;
    private let outOfCombatNotificationQueue: array<DFNotification>;
    private let messageQueue: array<DFMessage>;
    private let tutorialQueue: array<DFTutorial>;

    public let processInCombatNotificationQueueDelayID: DelayID;
    public let processOutOfCombatNotificationQueueDelayID: DelayID;
    public let displayNextMessageDelayID: DelayID;
    public let displayNextTutorialDelayID: DelayID;

    private let processNotificationQueueDelayInterval: Float = 1.0;
    private let displayNextMessageDelayInterval: Float = 3.0;
    private let displayNextTutorialDelayInterval: Float = 1.0;
    private let displayNextMessageBackoffDelayInterval: Float = 6.0;

    public final static func GetInstance(gameInstance: GameInstance) -> ref<DFNotificationService> {
        //DFProfile();
        let instance: ref<DFNotificationService> = GameInstance.GetScriptableSystemsContainer(gameInstance).Get(NameOf<DFNotificationService>()) as DFNotificationService;
        return instance;
    }

    public final static func Get() -> ref<DFNotificationService> {
        //DFProfile();
        return DFNotificationService.GetInstance(GetGameInstance());
    }

    //
    //  DFSystem Required Methods
    //
    public func DoPostResumeActions() -> Void {
        //DFProfile();
        // Tutorials survive a suspend (their "shown" flag is already set), so resume displaying any that are queued.
        if ArraySize(this.tutorialQueue) > 0 {
            this.RegisterDisplayNextTutorialCallback(this.displayNextTutorialDelayInterval);
        }
    }

    private func GetBlackboards(attachedPlayer: ref<PlayerPuppet>) -> Void {}
    public func SetupData() -> Void {}
    private func RegisterListeners() -> Void {}
    private func RegisterAllRequiredDelayCallbacks() -> Void {}
    private func UnregisterListeners() -> Void {}
    public func OnTimeSkipStart() -> Void {}
    public func OnTimeSkipCancelled() -> Void {}
    public func OnTimeSkipBegin() -> Void {}
    public func OnTimeSkipFinished(data: DFTimeSkipData) -> Void {}
    public func OnSettingChangedSpecific(changedSettings: array<String>) -> Void {}

    private func SetupDebugLogging() -> Void {
        //DFProfile();
        this.debugEnabled = false;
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

    public func DoPostSuspendActions() -> Void {
        //DFProfile();
        this.ClearAllNotificationQueues();
    }

    public func GetSystems() -> Void {
        //DFProfile();
        let gameInstance: GameInstance = GetGameInstance();
        this.blackboardSystem = GameInstance.GetBlackboardSystem(gameInstance);
        this.questsSystem = GameInstance.GetQuestsSystem(gameInstance);
        this.EnergySystem = DFEnergySystem.GetInstance(gameInstance);
        this.GameStateService = DFGameStateService.GetInstance(gameInstance);
        this.PlayerStateService = DFPlayerStateService.GetInstance(gameInstance);
    }

    public func InitSpecific(attachedPlayer: ref<PlayerPuppet>) -> Void {
        //DFProfile();
        this.ClearAllNotificationQueues();
    }

    public func UnregisterAllDelayCallbacks() -> Void {
        //DFProfile();
        this.UnregisterProcessOutOfCombatNotificationQueueCallback();
        this.UnregisterProcessInCombatNotificationQueueCallback();
        this.UnregisterDisplayNextMessageCallback();
        this.UnregisterDisplayNextTutorialCallback();
    }

    //
    //  Notifications
    //
    public final func ClearAllNotificationQueues() -> Void {
        //DFProfile();
        ArrayClear(this.inCombatNotificationQueue);
        ArrayClear(this.outOfCombatNotificationQueue);
        ArrayClear(this.messageQueue);
    }

    public final func QueueNotification(notification: DFNotification, opt forceImmediatePlayback: Bool) -> Void {
        //DFProfile();
        DFLog(this, "QueueNotification notification: " + ToString(notification));

        if notification.allowPlaybackInCombat && this.player.IsInCombat() {
            ArrayPush(this.inCombatNotificationQueue, notification);
            if forceImmediatePlayback {
                this.OnProcessInCombatNotificationQueue();
            } else {
                this.RegisterProcessInCombatNotificationQueueCallback();
            }

        } else {
            ArrayPush(this.outOfCombatNotificationQueue, notification);
            if forceImmediatePlayback {
                this.OnProcessOutOfCombatNotificationQueue(notification.allowLimitedGameplay);
            } else {
                this.RegisterProcessOutOfCombatNotificationQueueCallback(notification.allowLimitedGameplay);
            }
        }
    }

    public final func OnProcessOutOfCombatNotificationQueue(allowLimitedGameplay: Bool) -> Void {
        //DFProfile();
        if ArraySize(this.outOfCombatNotificationQueue) > 0 {
            let gs: GameState = this.GameStateService.GetGameState(this, false, allowLimitedGameplay);
            let inCombat: Bool = this.player.IsInCombat();

            if Equals(gs, GameState.Valid) {
                if !inCombat {
                    this.ProcessNotificationQueue(this.outOfCombatNotificationQueue);
                } else {
                    this.RegisterProcessOutOfCombatNotificationQueueCallback(allowLimitedGameplay);
                }

            } else if Equals(gs, GameState.TemporarilyInvalid) {
                this.RegisterProcessOutOfCombatNotificationQueueCallback(allowLimitedGameplay);

            } else {
                // We are in an invalid game state, dispose of the notification queue.
                ArrayClear(this.outOfCombatNotificationQueue);
            }
        }
    }

    public final func OnProcessInCombatNotificationQueue() -> Void {
        //DFProfile();
        if ArraySize(this.inCombatNotificationQueue) > 0 {
            let gs: GameState = this.GameStateService.GetGameState(this);

            if Equals(gs, GameState.Valid) {
                this.ProcessNotificationQueue(this.inCombatNotificationQueue);

            } else if Equals(gs, GameState.TemporarilyInvalid) {
                this.RegisterProcessInCombatNotificationQueueCallback();

            } else {
                // We are in an invalid game state, dispose of the notification queue.
                ArrayClear(this.inCombatNotificationQueue);
            }
        }
    }

    private final func ProcessNotificationQueue(notificationQueue: script_ref<array<DFNotification>>) -> Void {
        //DFProfile();
        DFLog(this, "ProcessNotificationQueue notificationQueue: " + ToString(notificationQueue));
        /*
            How the notification queue is processed:

            First, go through each queued notification:
                Find any Audio Scene Quest Facts. Store it.
                If no Audio Scene Quest Fact set, find the highest-priority audio cue. Select randomly for ties. Store the winner.
                Find any VFX and store in an array. These can play simultaneously.
                Find any UI display notifications and store in an array. These can play simultaneously.
                Find any messages. Combine any messages that share the same context as appropriate.

                //#IF FEATURE:CONDITIONS_BASE
                Find any progression notifications. Select the latest one of any type. Discard the rest.
                //#ENDIF FEATURE:CONDITIONS_BASE

            Then:
                Play the audio cue.
                Play all stored VFX.
                Play all UI display notifications.

                //#IF FEATURE:CONDITIONS_BASE
                Play all of the progression notifications.
                //#ENDIF FEATURE:CONDITIONS_BASE

                Play all messages.
                Set all quest facts (for use by Quest Phases and Scenes).
        */
        let nps: DFNotificationPlaybackSet;
        nps.sfxToPlay = DFAudioCue(n"", 9999);

        while ArraySize(Deref(notificationQueue)) > 0 {
            let notification: DFNotification = ArrayPop(Deref(notificationQueue));

            // Audio Scene Fact
            let audioSceneFactSet: Bool = false;
            if NotEquals(notification.audioSceneFact.name, n"") {
                ArrayPush(nps.factsToSet, notification.audioSceneFact);
                audioSceneFactSet = true;
            }

            // SFX
            if !audioSceneFactSet && NotEquals(notification.sfx.audio, n"") {
                if notification.sfx.priority < nps.sfxToPlay.priority { // Lower is higher priority
                    nps.sfxToPlay = notification.sfx;
                } else if notification.sfx.priority == nps.sfxToPlay.priority {
                    if IsCoinFlipSuccessful() {
                        nps.sfxToPlay = notification.sfx;
                        DFLog(this, "Picking new audio at random or equal priority");
                    } else {
                        DFLog(this, "Ignoring new audio cue (priorities were equal and random chance failed)");
                    }
                } else {
                    DFLog(this, "Ignoring new audio cue (priority was less than current queued audio)");
                }
            }

            // VFX
            if NotEquals(notification.vfx.visualEffect, n"") {
                if this.PlayerStateService.HasIncompatibleVFXApplied() && notification.preventVFXIfIncompatibleVFXApplied {
                    DFLog(this, "Ignoring new VFX (an incompatible VFX was applied and preventVFXIfIncompatibleVFXApplied = true)");
                } else {
                    ArrayPush(nps.vfxToPlay, notification.vfx);
                }
            }

            // HUD UI
            if NotEquals(notification.needsUI.bar, DFHUDBarType.None) {
                ArrayPush(nps.needsUIToShow, notification.needsUI);
            }

            //#IF FEATURE:CONDITIONS_BASE
            this.SelectProgressionNotification(notification.progression, nps.progressionsToShow);
            //#ENDIF FEATURE:CONDITIONS_BASE

            // Message
            if NotEquals(notification.message.key, n"") {
                let i: Int32 = 0;
                let duplicateContextFound: Bool = false;
                while i < ArraySize(nps.messagesToShow) && !duplicateContextFound {
                    if Equals(nps.messagesToShow[i].context, notification.message.context) {
                        // If a combined context key is provided, use it.
                        if NotEquals(notification.message.combinedContextKey, n"") {
                            nps.messagesToShow[i].useCombinedContextKey = true;
                        }
                        duplicateContextFound = true;
                    }
                    i += 1;
                }

                // Add this message to the list if no duplicate contexts were found.
                if !duplicateContextFound {
                    ArrayPush(nps.messagesToShow, notification.message);
                }
            }

            // Persistent Effect Callbacks
            if NotEquals(notification.callback, null) {
                ArrayPush(nps.callbacks, notification.callback);
            }
        }

        //#IF FEATURE:CONDITIONS_BASE
        this.SuppressProgressionNotificationsForQueuedMessages(nps);
        //#ENDIF FEATURE:CONDITIONS_BASE

        this.PlayNotificationPlaybackSet(nps);
    }

    private final func PlayNotificationPlaybackSet(nps: DFNotificationPlaybackSet) -> Void {
        //DFProfile();
        DFLog(this, "PlayNotificationPlaybackSet nps: " + ToString(nps));

        // Play the audio cue.
        if NotEquals(nps.sfxToPlay.audio, n"") {
            let evt: ref<SoundPlayEvent> = new SoundPlayEvent();
            evt.soundName = nps.sfxToPlay.audio;
            this.player.QueueEvent(evt);
        }

        // Play all VFX.
        for vfx in nps.vfxToPlay {
            GameObjectEffectHelper.StartEffectEvent(this.player, vfx.visualEffect, false, null, false);
            if vfx.stopCallback != null {
                vfx.stopCallback.Callback();
            }
        }

        // Display any requested UI.
        for needsUI in nps.needsUIToShow {
            GameInstance.GetCallbackSystem().DispatchEvent(DisplayNeedsHUDUIEvent.Create(needsUI));
        }

        // Display any messages.
        for message in nps.messagesToShow {
            ArrayPush(this.messageQueue, message);
        }
        if ArraySize(this.messageQueue) > 0 {
            this.DisplayQueuedMessages();
        }

        //#IF FEATURE:CONDITIONS_BASE
        this.PushProgressionNotification(nps.progressionsToShow.injury);
        this.PushProgressionNotification(nps.progressionsToShow.humanityLoss);
        this.PushProgressionNotification(nps.progressionsToShow.biocorruption);
        //#ENDIF FEATURE:CONDITIONS_BASE

        // Set any facts.
        for fact in nps.factsToSet {
            this.questsSystem.SetFact(fact.name, fact.value);
        }

        // Make any persistent effect callbacks.
        for pec in nps.callbacks {
            pec.Callback();
        }
    }

    //
    //  Messages
    //
    //  Each message has a Context. If multiple share the same context, set the flag
    //  to use the combined context key instead of storing a new one. This allows
    //  one message to stand in for multiple at once, cutting down on spam.
    //
    //  Warning messages can become annoying, or meaningless noise, very fast.
    //  They should be used sparingly and combined with contexts whenever possible
    //  in order for them to retain their impact.

    // To reduce complexity, if the player exits combat, and then re-enters it, they may see messages while in combat
    // that were part of an out-of-combat notification set.
    public final func DisplayQueuedMessages() -> Void {
        //DFProfile();
        DFLog(this, "DisplayQueuedMessages - Message Queue: " + ToString(this.messageQueue));
        if ArraySize(this.messageQueue) > 0 {
            let gs: GameState = this.GameStateService.GetGameState(this);

            if Equals(gs, GameState.Valid) {
                let message: DFMessage = ArrayPop(this.messageQueue);

                if message.useCombinedContextKey {
                    if message.passKeyAsString {
                        this.SetMessage(NameToString(message.combinedContextKey), message.type, message.duration);
                    } else {
                        this.SetMessage(GetLocalizedTextByKey(message.combinedContextKey), message.type, message.duration);
                    }

                } else {
                    if message.passKeyAsString {
                        this.SetMessage(NameToString(message.key), message.type, message.duration);
                    } else {
                        this.SetMessage(GetLocalizedTextByKey(message.key), message.type, message.duration);
                    }
                }

                if ArraySize(this.messageQueue) > 0 {
                    this.RegisterDisplayNextMessageCallback(this.displayNextMessageBackoffDelayInterval);
                }

            } else if Equals(gs, GameState.TemporarilyInvalid) {
                this.RegisterDisplayNextMessageCallback(this.displayNextMessageDelayInterval);

            } else {
                // We are now in an invalid game state, dispose of the message queue.
                ArrayClear(this.messageQueue);
            }
        }
    }

    public final func SetMessage(const message: script_ref<String>, opt msgType: SimpleMessageType, opt duration: Float) -> Void {
        //DFProfile();
        let warningMsg: SimpleScreenMessage;
        warningMsg.isShown = true;
        if duration > 0.0 {
            warningMsg.duration = duration;
        } else {
            warningMsg.duration = 5.00;
        }
        warningMsg.message = Deref(message);
        if NotEquals(msgType, SimpleMessageType.Undefined) {
        warningMsg.type = msgType;
        };
        GameInstance.GetBlackboardSystem(GetGameInstance()).Get(GetAllBlackboardDefs().UI_Notifications).SetVariant(GetAllBlackboardDefs().UI_Notifications.WarningMessage, ToVariant(warningMsg), true);
    }

    //
    //  Tutorials
    //
    public final func QueueTutorial(tutorial: DFTutorial) -> Void {
        //DFProfile();
        ArrayPush(this.tutorialQueue, tutorial);
        this.RegisterDisplayNextTutorialCallback(this.displayNextTutorialDelayInterval);
    }

    public final func OnDisplayNextTutorial() -> Void {
        //DFProfile();
        if ArraySize(this.tutorialQueue) > 0 {
            if this.GameStateService.IsValidGameState(this) && !this.player.IsInCombat() {
                let tutorial: DFTutorial = ArrayPop(this.tutorialQueue);

                let blackboardDef: ref<IBlackboard> = this.blackboardSystem.Get(GetAllBlackboardDefs().UIGameData);
                let myMargin: inkMargin = inkMargin(0.0, 0.0, 0.0, 0.0);
                let popupSettingsDatum: PopupSettings;
                popupSettingsDatum.closeAtInput = true;
                popupSettingsDatum.pauseGame = true;
                popupSettingsDatum.fullscreen = true;
                popupSettingsDatum.position = PopupPosition.LowerLeft;
                popupSettingsDatum.hideInMenu = true;
                popupSettingsDatum.margin = myMargin;


                let tutorialTitle: String = tutorial.title;
                let tutorialMessage: String = tutorial.message;
                let popupDatum: PopupData;
                popupDatum.title = tutorialTitle;
                popupDatum.message = tutorialMessage;
                popupDatum.isModal = true;
                if Equals(ResourceAsyncRef.GetPath(tutorial.video), r"") {
                    popupDatum.videoType = VideoType.Unknown;
                    popupDatum.iconID = tutorial.iconID;
                } else {
                    popupDatum.videoType = tutorial.videoType;
                    popupDatum.video = tutorial.video;
                }

                blackboardDef.SetVariant(GetAllBlackboardDefs().UIGameData.Popup_Settings, ToVariant(popupSettingsDatum));
                blackboardDef.SetVariant(GetAllBlackboardDefs().UIGameData.Popup_Data, ToVariant(popupDatum));
                blackboardDef.SignalVariant(GetAllBlackboardDefs().UIGameData.Popup_Data);

                if ArraySize(this.tutorialQueue) > 0 {
                    this.RegisterDisplayNextTutorialCallback(this.displayNextTutorialDelayInterval);
                }
            } else {
                this.RegisterDisplayNextTutorialCallback(this.displayNextTutorialDelayInterval);
            }
        }
    }

    //#IF FEATURE:CONDITIONS_BASE
    //
    //  Progression Notification
    //
    public final func SetItemsNotificationQueue(controller: ref<ItemsNotificationQueue>) -> Void {
        //DFProfile();
        if IsDefined(controller) {
            this.itemsNotificationQueue = controller;
        }
    }

    public final func PlayDarkFutureProgressionNotificationSFXNegative() -> Void {
        //DFProfile();
        let evt: ref<SoundPlayEvent> = new SoundPlayEvent();
        evt.soundName = n"vfx_fullscreen_memory_replenish";
        this.player.QueueEvent(evt);
    }

    public final func PlayDarkFutureProgressionNotificationSFXPositive() -> Void {
        //DFProfile();
        let evt: ref<SoundPlayEvent> = new SoundPlayEvent();
        evt.soundName = n"q303_06a_roulette_highlights";
        this.player.QueueEvent(evt);
        // q304_sc_01_briefing_somi_close
        // q304_sc_01_briefing_kurt_photo_01
        // q304_sc_01_briefing_load
        // q304_sc_01_briefing_somi_glitch
        // q001_sc_01_biomon_close
    }
    //#ENDIF FEATURE:CONDITIONS_BASE

    //#IF FEATURE:ADDICTIONS
    //
    //  Addictions - Out-of-Combat Audio Notifications
    //
    public final func ClearOutOfCombatAudioNotifications() -> Void {
        //DFProfile();
        let i: Int32 = ArraySize(this.outOfCombatNotificationQueue) - 1;
        while i >= 0 {
            if NotEquals(this.outOfCombatNotificationQueue[i].sfx.audio, n"") {
                ArrayErase(this.outOfCombatNotificationQueue, i);
            }
            i -= 1;
        }
    }
    //#ENDIF FEATURE:ADDICTIONS

    //#IF FEATURE:CONDITIONS_BASE
    //
    //  Conditions - Progression Notifications
    //
    private final func SelectProgressionNotification(progression: DFProgressionNotification, out pending: DFProgressionNotificationPlaybackSet) -> Void {
        //DFProfile();
        if Equals(progression.titleKey, n"") {
            return;
        }

        if Equals(progression.type, DFEnum_gamedataProficiencyType(n"DarkFutureInjury")) {
            if this.ShouldReplaceProgressionNotification(progression, pending.injury) {
                pending.injury = progression;
            }
        } else if Equals(progression.type, DFEnum_gamedataProficiencyType(n"DarkFutureHumanityLoss")) {
            if this.ShouldReplaceProgressionNotification(progression, pending.humanityLoss) {
                pending.humanityLoss = progression;
            }
        } else if Equals(progression.type, DFEnum_gamedataProficiencyType(n"DarkFutureBiocorruption")) {
            if this.ShouldReplaceProgressionNotification(progression, pending.biocorruption) {
                pending.biocorruption = progression;
            }
        }
    }

    private final func ShouldReplaceProgressionNotification(candidate: DFProgressionNotification, current: DFProgressionNotification) -> Bool {
        //DFProfile();
        if candidate.currentLevel == current.currentLevel {
            return candidate.value > current.value;
        }

        return candidate.currentLevel > current.currentLevel;
    }

    private final func SuppressProgressionNotificationsForQueuedMessages(out nps: DFNotificationPlaybackSet) -> Void {
        //DFProfile();
        // Condition special handling - If there are any Progression notifications with the same Condition type as a queued Message, clear them.
        let emptyNotification: DFProgressionNotification;
        for message in nps.messagesToShow {
            if Equals(message.context, DFMessageContext.InjuryCondition) {
                nps.progressionsToShow.injury = emptyNotification;
            } else if Equals(message.context, DFMessageContext.HumanityLossCondition) {
                nps.progressionsToShow.humanityLoss = emptyNotification;
            } else if Equals(message.context, DFMessageContext.BiocorruptionCondition) {
                nps.progressionsToShow.biocorruption = emptyNotification;
            }
        }
    }

    public final func PushProgressionNotification(notification: DFProgressionNotification) -> Void {
        //DFProfile();
        if Equals(notification.titleKey, n"") {
            return;
        }

        if IsDefined(this.itemsNotificationQueue) {
            DFLog(this, "Progression Notification: " + ToString(notification));
            let colorTheme: CName = notification.actualDelta > 0 ? n"DarkFuture" : n"Skills";
            this.itemsNotificationQueue.PushDarkFutureProgressNotification(notification.value, notification.remainingPointsToLevelUp, notification.barDelta, notification.actualDelta, colorTheme, GetLocalizedTextByKey(notification.titleKey), notification.type, notification.currentLevel, notification.isLevelMaxed);
        }

        if IsDefined(notification.source) {
            notification.source.SetLastDisplayedProgressionNotificationValue(notification.value);
        }
    }
    //#ENDIF FEATURE:CONDITIONS_BASE

    //#IF FEATURE:BLACKOUT
    //
    //  Blackout - Overdose Notifications
    //
    public final func ClearOverdoseNotificationFromBlackout() -> Void {
        //DFProfile();
        let i: Int32 = ArraySize(this.inCombatNotificationQueue) - 1;
        while i >= 0 {
            if Equals(this.inCombatNotificationQueue[i].message.context, DFMessageContext.Overdose) {
                ArrayRemove(this.inCombatNotificationQueue, this.inCombatNotificationQueue[i]);
            }

            i -= 1;
        }

        i = ArraySize(this.outOfCombatNotificationQueue) - 1;
        while i >= 0 {
            if Equals(this.outOfCombatNotificationQueue[i].message.context, DFMessageContext.Overdose) {
                ArrayRemove(this.outOfCombatNotificationQueue, this.outOfCombatNotificationQueue[i]);
            }

            i -= 1;
        }
    }
    //#ENDIF FEATURE:BLACKOUT

    //
    //  Registration
    //
    private final func RegisterProcessOutOfCombatNotificationQueueCallback(allowLimitedGameplay: Bool) -> Void {
        //DFProfile();
        RegisterDFDelayCallback(this.delaySystem, ProcessOutOfCombatNotificationQueueDelayCallback.Create(this, allowLimitedGameplay), this.processOutOfCombatNotificationQueueDelayID, this.processNotificationQueueDelayInterval);
    }

    private final func RegisterProcessInCombatNotificationQueueCallback() -> Void {
        //DFProfile();
        RegisterDFDelayCallback(this.delaySystem, ProcessInCombatNotificationQueueDelayCallback.Create(this), this.processInCombatNotificationQueueDelayID, this.processNotificationQueueDelayInterval);
    }

    private final func RegisterDisplayNextMessageCallback(interval: Float) -> Void {
        //DFProfile();
        RegisterDFDelayCallback(this.delaySystem, DisplayNextMessageDelayCallback.Create(this), this.displayNextMessageDelayID, interval);
    }

    private final func RegisterDisplayNextTutorialCallback(interval: Float) -> Void {
        //DFProfile();
        RegisterDFDelayCallback(this.delaySystem, DisplayNextTutorialDelayCallback.Create(this), this.displayNextTutorialDelayID, interval);
    }

    //
    //  Unregistration
    //
    private final func UnregisterProcessOutOfCombatNotificationQueueCallback() -> Void {
        //DFProfile();
        UnregisterDFDelayCallback(this.delaySystem, this.processOutOfCombatNotificationQueueDelayID);
    }

    private final func UnregisterProcessInCombatNotificationQueueCallback() -> Void {
        //DFProfile();
        UnregisterDFDelayCallback(this.delaySystem, this.processInCombatNotificationQueueDelayID);
    }

    private final func UnregisterDisplayNextMessageCallback() -> Void {
        //DFProfile();
        UnregisterDFDelayCallback(this.delaySystem, this.displayNextMessageDelayID);
    }

    private final func UnregisterDisplayNextTutorialCallback() -> Void {
        //DFProfile();
        UnregisterDFDelayCallback(this.delaySystem, this.displayNextTutorialDelayID);
    }
}

// -----------------------------------------------------------------------------
// DFStartupMessages
// -----------------------------------------------------------------------------
//
// - Builds Dark Future's configuration warnings, welcome message and upgrade tutorials.
// - DFMainSystem tracks which messages have already been shown in the save.
//

module DarkFuture.Main

import DarkFuture.Logging.*
import DarkFuture.Settings.DFSettings
import DarkFuture.Services.{DFNotificationService, DFTutorial}

//#IF FEATURE:HUD_NEEDS
import DarkFuture.Services.{DFBarUIDisplay, DFNotification}
import DarkFuture.UI.DFHUDBarType
//#ENDIF FEATURE:HUD_NEEDS

public abstract class DFStartupMessages {
    public static func ShowActivationMessageAndBars() -> Void {
        //DFProfile();
        DFStartupMessages.QueueVideoTutorial(
            n"DarkFutureTutorialActivateTitle",
            n"DarkFutureTutorialActivate",
            r"darkfuture\\movies\\dark_future_welcome.bk2"
        );

        //#IF FEATURE:HUD_NEEDS
        // Requesting the hydration bar forces all bars to display on first startup.
        let uiToShow: DFBarUIDisplay;
        uiToShow.bar = DFHUDBarType.Hydration;

        let oneTimeBarDisplay: DFNotification;
        oneTimeBarDisplay.allowPlaybackInCombat = false;
        oneTimeBarDisplay.needsUI = uiToShow;
        DFNotificationService.Get().QueueNotification(oneTimeBarDisplay);
        //#ENDIF FEATURE:HUD_NEEDS
    }

    private static func QueueVideoTutorial(titleKey: CName, messageKey: CName, videoPath: ResRef) -> Void {
        //DFProfile();
        let tutorial: DFTutorial;
        tutorial.title = GetLocalizedTextByKey(titleKey);
        tutorial.message = GetLocalizedTextByKey(messageKey);
        tutorial.videoType = VideoType.Tutorial_1360x768;
        let raRef: ResourceAsyncRef = ResourceAsyncRef();
        ResourceAsyncRef.SetPath(raRef, videoPath);
        tutorial.video = raRef;
        DFNotificationService.Get().QueueTutorial(tutorial);
    }

    //#IF FEATURE:BASIC_NEEDS
    //
    //  Basic Needs - Threshold Validation
    //
    public static func CheckNeedThresholds() -> Void {
        //DFProfile();
        let settings: ref<DFSettings> = DFSettings.Get();
        if settings.basicNeedThresholdValue1V2 > settings.basicNeedThresholdValue2V2 &&
           settings.basicNeedThresholdValue2V2 > settings.basicNeedThresholdValue3V2 &&
           settings.basicNeedThresholdValue3V2 > settings.basicNeedThresholdValue4V2 {
            return;
        }

        let warning: DFTutorial;
        warning.title = GetLocalizedTextByKey(n"DarkFutureErrorInvalidConfigurationTitle");
        warning.message = GetLocalizedTextByKey(n"DarkFutureErrorInvalidConfigurationBasicNeedThresholds");
        warning.iconID = t"";
        DFNotificationService.Get().QueueTutorial(warning);
    }
    //#ENDIF FEATURE:BASIC_NEEDS

    //#IF FEATURE:UPDATE_VIDEOS
    //
    //  Version Upgrade Videos
    //
    public static func ShowUpgradeMessage_20() -> Void {
        //DFProfile();
        DFStartupMessages.QueueVideoTutorial(
            n"DarkFutureTutorialActivateUpdateTitle",
            n"DarkFutureTutorialActivate_V20",
            r"darkfuture\\movies\\dark_future_update_2_0.bk2"
        );
    }

    public static func ShowUpgradeMessage_30() -> Void {
        //DFProfile();
        DFStartupMessages.QueueVideoTutorial(
            n"DarkFutureTutorialActivateUpdateTitle",
            n"DarkFutureTutorialActivate_V30",
            r"darkfuture\\movies\\dark_future_update_3_0.bk2"
        );
    }
    //#ENDIF FEATURE:UPDATE_VIDEOS
}

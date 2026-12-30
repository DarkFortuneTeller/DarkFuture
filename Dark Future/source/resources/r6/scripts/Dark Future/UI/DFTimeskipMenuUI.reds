// -----------------------------------------------------------------------------
// DFTimeskipMenuUI
// -----------------------------------------------------------------------------
//
// - Handles the UI meters in the Timeskip Menu.
//

import DarkFuture.Logging.*
import DarkFuture.Settings.{
    DFSettings,
    DFSleepQualitySetting
}
import DarkFuture.Main.{
    DFMainSystem,
    DFNeedsDatum,
    DFNeedChangeDatum,
    DFFutureHoursData,
    DFTimeSkipData,
    DFTimeSkipType
}

//#IF FEATURE:ADDICTIONS
import DarkFuture.Main.DFAddictionDatum
//#ENDIF FEATURE:ADDICTIONS

//#IF FEATURE:HUMANITY_LOSS
import DarkFuture.Main.DFHumanityLossDatum
//#ENDIF FEATURE:HUMANITY_LOSS

//#IF FEATURE:BIOCORRUPTION
import DarkFuture.Main.DFBiocorruptionDatum
//#ENDIF FEATURE:BIOCORRUPTION

import DarkFuture.Services.DFGameStateService
import DarkFuture.Gameplay.DFInteractionSystem
import DarkFuture.Needs.{
    DFHydrationSystem,
    DFNutritionSystem,
    DFEnergySystem
}
import DarkFuture.UI.{
    DFNeedsMenuBar,
    DFNeedsMenuBarSetupData
}
import DarkFuture.Utils.{
    DFIsSleeping,
    IsPlayerInBadlands,
    DFHDRColor,
    GetDarkFutureHDRColor
}

//#IF FEATURE:NERVE
import DarkFuture.Needs.DFNerveSystem
//#ENDIF FEATURE:NERVE

//#IF FEATURE:CRASH
import DarkFuture.Settings.DFCrashAnimSetting
//#ENDIF FEATURE:CRASH

@addField(TimeskipGameController)
private let GameStateService: wref<DFGameStateService>;

@addField(TimeskipGameController)
private let Settings: wref<DFSettings>;

@addField(TimeskipGameController)
private let MainSystem: wref<DFMainSystem>;

@addField(TimeskipGameController)
private let InteractionSystem: wref<DFInteractionSystem>;

@addField(TimeskipGameController)
private let HydrationSystem: wref<DFHydrationSystem>;

@addField(TimeskipGameController)
private let NutritionSystem: wref<DFNutritionSystem>;

@addField(TimeskipGameController)
private let EnergySystem: wref<DFEnergySystem>;

//#IF FEATURE:NERVE
@addField(TimeskipGameController)
private let NerveSystem: wref<DFNerveSystem>;

@addField(TimeskipGameController)
private let nerveBar: ref<DFNeedsMenuBar>;
//#ENDIF FEATURE:NERVE

@addField(TimeskipGameController)
private let barCluster: ref<inkVerticalPanel>;

@addField(TimeskipGameController)
private let energyBar: ref<DFNeedsMenuBar>;

@addField(TimeskipGameController)
private let nutritionBar: ref<DFNeedsMenuBar>;

@addField(TimeskipGameController)
private let hydrationBar: ref<DFNeedsMenuBar>;

@addField(TimeskipGameController)
private let calculatedFutureValues: DFFutureHoursData;

@addField(TimeskipGameController)
private let timeSkipType: DFTimeSkipType;

@addField(TimeskipGameController)
private let timeskipAllowed: Bool = true;

@addField(TimeskipGameController)
private let timeskipAllowedReasonLabel: wref<inkText>;

//
//  Base Game Methods
//
//  HubTimeSkipController - Time Skip Button Press
//
@wrapMethod(HubTimeSkipController)
protected cb func OnTimeSkipButtonPressed(e: ref<inkPointerEvent>) -> Bool {
    //DFProfile();
    if e.IsAction(n"click") {
        DFInteractionSystem.GetInstance(GetGameInstance()).SetSkippingTimeFromHubMenu(true);
    }

    wrappedMethod(e);
}


//  TimeskipGameController - Initialization
//
@wrapMethod(TimeskipGameController)
protected cb func OnInitialize() -> Bool {
    //DFProfile();
    let gameInstance: GameInstance = GetGameInstance();

    this.Settings = DFSettings.GetInstance(gameInstance);
    this.MainSystem = DFMainSystem.GetInstance(gameInstance);
    this.GameStateService = DFGameStateService.GetInstance(gameInstance);
    this.InteractionSystem = DFInteractionSystem.GetInstance(gameInstance);
    this.HydrationSystem = DFHydrationSystem.GetInstance(gameInstance);
    this.NutritionSystem = DFNutritionSystem.GetInstance(gameInstance);
    this.EnergySystem = DFEnergySystem.GetInstance(gameInstance);

    //#IF FEATURE:NERVE
    this.NerveSystem = DFNerveSystem.GetInstance(gameInstance);
    //#ENDIF FEATURE:NERVE

    let timeSystem: ref<TimeSystem> = GameInstance.GetTimeSystem(gameInstance);

    if this.Settings.mainSystemEnabled {
        this.MainSystem.DispatchTimeSkipStartEvent();
        this.timeSkipType = this.GetTimeskipType();
        this.calculatedFutureValues = this.InteractionSystem.GetCalculatedValuesForFutureHours(this.timeSkipType, GameTime.Hours(timeSystem.GetGameTime()));
    }

    wrappedMethod();
    let root: ref<inkCompoundWidget> = this.GetRootCompoundWidget();

    this.CreateNeedsBarCluster(root.GetWidget(n"container") as inkCanvas);
    this.CreateTimeskipAllowedReasonWidget(root);
    this.SetOriginalValuesInUI();
    this.UpdateAllBarsAppearance();
    this.UpdateUI();
}

// TimeskipGameController - Disable the Confirm button if TimeSkip is not allowed.
//
@wrapMethod(TimeskipGameController)
protected cb func OnGlobalInput(e: ref<inkPointerEvent>) -> Bool {
    //DFProfile();
    if e.IsHandled() {
      return false;
    };
    if e.IsAction(n"click") || e.IsAction(n"one_click_confirm") {
        if this.Settings.mainSystemEnabled {
            if this.timeskipAllowed {
                wrappedMethod(e);
            } else {
                // Time skip is not allowed.
            }
        } else {
            wrappedMethod(e);
        }
    } else {
        wrappedMethod(e);
    }
}

// TimeskipGameController - Animate the bars as time progresses.
//
@wrapMethod(TimeskipGameController)
protected cb func OnUpdate(timeDelta: Float) -> Bool {
    //DFProfile();
    wrappedMethod(timeDelta);

    if this.Settings.mainSystemEnabled {
        // Derive the current hour the same way as the wrapped method.
        let angle: Float;
        let diff: Float;
        let h: Int32;

        if !this.m_inputEnabled {
            if IsDefined(this.m_progressAnimProxy) && this.m_progressAnimProxy.IsPlaying() {
                angle = Deg2Rad(inkWidgetRef.GetRotation(this.m_currentTimePointerRef));

                if angle > this.m_targetTimeAngle {
                    diff = Rad2Deg(6.28 - angle + this.m_targetTimeAngle);
                } else {
                    diff = Rad2Deg(this.m_targetTimeAngle - angle);
                };

                h = RoundF(diff / 360.00 * 24.00);  // h = The remaining number of hours to wait.
                this.UpdateUIDuringTimeskip(h);
            };
        }
    }
}

// TimeskipGameController - Dispatch Time Skip Begin event.
@wrapMethod(TimeskipGameController)
private final func Apply() -> Void {
    //DFProfile();
    this.MainSystem.DispatchTimeSkipBeginEvent();
    wrappedMethod();
}

// TimeskipGameController - Dispatch Time Skip Finished event.
//
@wrapMethod(TimeskipGameController)
protected cb func OnCloseAfterFinishing(proxy: ref<inkAnimProxy>) -> Bool {
    //DFProfile();
    if this.Settings.mainSystemEnabled {
        this.GameStateService.RegisterDelayedSleepCinematicExit();

        let tsd: DFTimeSkipData;
        tsd.hoursSkipped = this.m_hoursToSkip;
        tsd.targetNeedValues = this.calculatedFutureValues.futureNeedsData[this.m_hoursToSkip - 1];

        //#IF FEATURE:ADDICTIONS
        tsd.targetAddictionValues = this.calculatedFutureValues.futureAddictionData[this.m_hoursToSkip - 1];
        //#ENDIF FEATURE:ADDICTIONS

        //#IF FEATURE:HUMANITY_LOSS
        tsd.targetHumanityLossValues = this.calculatedFutureValues.futureHumanityLossData[this.m_hoursToSkip - 1];
        //#ENDIF FEATURE:HUMANITY_LOSS

        //#IF FEATURE:BIOCORRUPTION
        tsd.targetBiocorruptionValues = this.calculatedFutureValues.futureBiocorruptionData[this.m_hoursToSkip - 1];
        //#ENDIF FEATURE:BIOCORRUPTION

        tsd.timeSkipType = this.timeSkipType;

        //#IF FEATURE:CRASH
        // If blacking out or crashing with appropriate setting enabled, skip any severe need messages from this change.
        tsd.skipSevereNeedMessage = NotEquals(this.Settings.crashAnimationSetting, DFCrashAnimSetting.Off) && tsd.targetBiocorruptionValues.crashOccuredDuringTimeskip;
        //#ENDIF FEATURE:CRASH

        //#IF FEATURE:BLACKOUT
        if this.Settings.blackoutEnabled && tsd.targetNeedValues.energy.value == 0.0 {
            tsd.skipSevereNeedMessage = true;
        }
        //#ENDIF FEATURE:BLACKOUT

        this.MainSystem.DispatchTimeSkipFinishedEvent(tsd);
    }
    wrappedMethod(proxy);
}

// TimeskipGameController - Dispatch Time Skip Cancelled event.
//
@wrapMethod(TimeskipGameController)
protected cb func OnCloseAfterCanceling(proxy: ref<inkAnimProxy>) -> Bool {
    //DFProfile();
    if this.Settings.mainSystemEnabled {
        this.GameStateService.RegisterDelayedSleepCinematicExit();
        this.MainSystem.DispatchTimeSkipCancelledEvent();
    }
    wrappedMethod(proxy);
}

// TimeskipGameController - Menu was closed, clear values.
//
@wrapMethod(TimeskipGameController)
protected cb func OnUninitialize() -> Bool {
    //DFProfile();
    if this.Settings.mainSystemEnabled {
        this.GameStateService.RegisterDelayedSleepCinematicExit();
        this.InteractionSystem.SetSkippingTimeFromHubMenu(false);
    }

    wrappedMethod();
}

// TimeskipGameController - Update UI based on selected time to wait.
//
@wrapMethod(TimeskipGameController)
private final func UpdateTargetTime(angle: Float) -> Void {
    //DFProfile();
    wrappedMethod(angle);
    this.UpdateUI();
}

@wrapMethod(TimeskipGameController)
private final func SetTimeSkipText(textWidgetRef: inkTextRef, textParamsRef: ref<inkTextParams>, hours: Int32) -> Void {
    //DFProfile();
    wrappedMethod(textWidgetRef, textParamsRef, hours);

    if DFIsSleeping(this.timeSkipType) {
        textParamsRef = new inkTextParams();
        textParamsRef.AddNumber("value", hours);
        inkTextRef.SetLocalizedText(textWidgetRef, n"DarkFutureTimeskipSleepText", textParamsRef);
    }
}

//
//  New Methods
//

@addMethod(TimeskipGameController)
private final func SetOriginalValuesInUI() -> Void {
    //DFProfile();
    if !this.Settings.mainSystemEnabled { return; }

    this.hydrationBar.SetOriginalValue(this.HydrationSystem.GetNeedValue());
    this.nutritionBar.SetOriginalValue(this.NutritionSystem.GetNeedValue());
    this.energyBar.SetOriginalValue(this.EnergySystem.GetNeedValue());

    this.UpdateBarLimit(this.hydrationBar, this.HydrationSystem.GetNeedMax());
    this.UpdateBarLimit(this.nutritionBar, this.NutritionSystem.GetNeedMax());
    this.UpdateBarLimit(this.energyBar, this.EnergySystem.GetNeedMax());

    //#IF FEATURE:NERVE
    this.nerveBar.SetOriginalValue(this.NerveSystem.GetNeedValue());
    this.UpdateBarLimit(this.nerveBar, this.NerveSystem.GetNeedMax());
    //#ENDIF FEATURE:NERVE
}

@addMethod(TimeskipGameController)
private final func CreateNeedsBarCluster(parent: ref<inkCompoundWidget>) -> Void {
    //DFProfile();
    this.barCluster = new inkVerticalPanel();
    this.barCluster.SetVisible(this.GameStateService.IsValidGameState(this, true));
    this.barCluster.SetName(n"NeedsBarCluster");
    this.barCluster.SetAnchor(inkEAnchor.TopCenter);
    this.barCluster.SetAnchorPoint(Vector2(0.5, 0.5));
    this.barCluster.SetMargin(inkMargin(-20.0, 0.0, 0.0, 0.0));
    this.barCluster.Reparent(parent, 12);

    // Without Nerve, the first row stays empty to preserve the vertical position of the basic needs.
    let rowOne: ref<inkHorizontalPanel> = new inkHorizontalPanel();
    rowOne.SetName(n"NeedsBarClusterRowOne");
    rowOne.SetSize(Vector2(100.0, 60.0));
    rowOne.SetHAlign(inkEHorizontalAlign.Center);
    rowOne.SetVAlign(inkEVerticalAlign.Center);
    rowOne.SetAnchor(inkEAnchor.Fill);
    rowOne.SetAnchorPoint(Vector2(0.5, 0.5));
    rowOne.SetMargin(inkMargin(0.0, 0.0, 0.0, 50.0));
    rowOne.Reparent(this.barCluster);

    let rowTwo: ref<inkHorizontalPanel> = new inkHorizontalPanel();
    rowTwo.SetName(n"NeedsBarClusterRowTwo");
    rowTwo.SetSize(Vector2(100.0, 60.0));
    rowTwo.SetVAlign(inkEVerticalAlign.Center);
    rowTwo.SetAnchor(inkEAnchor.Fill);
    rowTwo.SetAnchorPoint(Vector2(0.5, 0.5));
    rowTwo.SetMargin(inkMargin(0.0, 0.0, 0.0, 50.0));
    rowTwo.Reparent(this.barCluster);

    let hydrationIconPath: ResRef = r"base\\gameplay\\gui\\widgets\\healthbar\\atlas_buffinfo.inkatlas";
    let hydrationIconName: CName = n"hydrated";

    let nutritionIconPath: ResRef = r"base\\gameplay\\gui\\common\\icons\\mappin_icons.inkatlas";
    let nutritionIconName: CName = n"food_vendor";

    let energyIconPath: ResRef = r"base\\gameplay\\gui\\common\\icons\\mappin_icons.inkatlas";
    let energyIconName: CName = n"wait";

    let barSetupData: DFNeedsMenuBarSetupData;

    //#IF FEATURE:NERVE
    let nerveIconPath: ResRef = r"base\\gameplay\\gui\\common\\icons\\mappin_icons.inkatlas";
    let nerveIconName: CName = n"illegal";

    barSetupData = DFNeedsMenuBarSetupData(rowOne, n"nerveBar", nerveIconPath, nerveIconName, GetLocalizedTextByKey(n"DarkFutureUILabelNerve"), 485.0, 100.0, 0.0, 0.0, true, true, GetLocalizedTextByKey(n"DarkFutureEuphoriaResourceName"));
    this.nerveBar = new DFNeedsMenuBar();
    this.nerveBar.Init(barSetupData);

    let energyRow: ref<inkHorizontalPanel> = rowOne;
    let nutritionRightMargin: Float = 0.0;
    let showEmptyEnergyBar: Bool = false;
    //#ELSE
    //let energyRow: ref<inkHorizontalPanel> = rowTwo;
    //let nutritionRightMargin: Float = 100.0;
    //let showEmptyEnergyBar: Bool = true;
    //#ENDIF FEATURE:NERVE

    barSetupData = DFNeedsMenuBarSetupData(rowTwo, n"hydrationBar", hydrationIconPath, hydrationIconName, GetLocalizedTextByKey(n"DarkFutureUILabelHydration"), 485.0, 100.0, 0.0, 0.0, true, false, "");
    this.hydrationBar = new DFNeedsMenuBar();
    this.hydrationBar.Init(barSetupData);

    barSetupData = DFNeedsMenuBarSetupData(rowTwo, n"nutritionBar", nutritionIconPath, nutritionIconName, GetLocalizedTextByKey(n"DarkFutureUILabelNutrition"), 485.0, nutritionRightMargin, 0.0, 0.0, true, false, "");
    this.nutritionBar = new DFNeedsMenuBar();
    this.nutritionBar.Init(barSetupData);

    barSetupData = DFNeedsMenuBarSetupData(energyRow, n"energyBar", energyIconPath, energyIconName, GetLocalizedTextByKey(n"DarkFutureUILabelEnergy"), 485.0, 0.0, 0.0, 0.0, showEmptyEnergyBar, true, "");
    this.energyBar = new DFNeedsMenuBar();
    this.energyBar.Init(barSetupData);
}

@addMethod(TimeskipGameController)
private final func CreateTimeskipAllowedReasonWidget(parent: ref<inkCompoundWidget>) -> Void {
    //DFProfile();
    let reasonWidget: ref<inkVerticalPanel> = new inkVerticalPanel();
    reasonWidget.SetVisible(this.GameStateService.IsValidGameState(this, true));
    reasonWidget.SetName(n"ReasonWidget");
    reasonWidget.SetFitToContent(true);
    reasonWidget.SetSize(Vector2(150.0, 32.0));
    reasonWidget.SetHAlign(inkEHorizontalAlign.Center);
    reasonWidget.SetVAlign(inkEVerticalAlign.Bottom);
    reasonWidget.SetAnchor(inkEAnchor.BottomCenter);
    reasonWidget.SetAnchorPoint(Vector2(0.5, 0.5));
    reasonWidget.SetMargin(inkMargin(0.0, 0.0, 0.0, 600.0));
    reasonWidget.Reparent(parent, 2);

    let reasonLabel: ref<inkText> = new inkText();
    reasonLabel.SetName(n"TimeskipAllowedReasonLabel");
    reasonLabel.SetFontFamily("base\\gameplay\\gui\\fonts\\raj\\raj.inkfontfamily");
    reasonLabel.SetFontSize(38);
    reasonLabel.SetSize(Vector2(150.0, 32.0));
    reasonLabel.SetHorizontalAlignment(textHorizontalAlignment.Center);
    reasonLabel.SetHAlign(inkEHorizontalAlign.Center);
    reasonLabel.SetVAlign(inkEVerticalAlign.Bottom);
    reasonLabel.SetAnchor(inkEAnchor.BottomCenter);
    reasonLabel.SetMargin(inkMargin(0.0, 0.0, 0.0, 0.0));
    reasonLabel.SetStyle(r"base\\gameplay\\gui\\common\\main_colors.inkstyle");
    reasonLabel.BindProperty(n"tintColor", n"MainColors.Red");
    reasonLabel.Reparent(reasonWidget);

    this.timeskipAllowedReasonLabel = reasonWidget.GetWidget(n"TimeskipAllowedReasonLabel") as inkText;
}

@addMethod(TimeskipGameController)
private final func UpdateUI() -> Void {
    //DFProfile();
    if !this.GameStateService.IsValidGameState(this, true) { return; }

    let index: Int32 = this.m_hoursToSkip - 1;
    let target: DFNeedsDatum = this.calculatedFutureValues.futureNeedsData[index];
    this.UpdateForecastBars(target, false);

    //#IF FEATURE:NERVE
    if this.Settings.nerveLossIsFatal && target.nerve.value <= 1.0 {
        this.SetTimeskipAvailability(false, n"DarkFutureTimeskipReasonFatal");
        return;
    }

    // The player cannot sleep for less time than it would take for Euphoria to wear off.
    if DFIsSleeping(this.timeSkipType) && target.nerve.overcharge > 0.0 {
        this.SetTimeskipAvailability(false, n"DarkFutureTimeskipReasonEuphoria");
        return;
    }
    //#ENDIF FEATURE:NERVE

    this.SetTimeskipAvailability(true, this.GetTimeskipWarning(index));
}

@addMethod(TimeskipGameController)
private final func SetTimeskipAvailability(allowed: Bool, reasonKey: CName) -> Void {
    //DFProfile();
    this.timeskipAllowed = allowed;
    this.UpdateConfirmButton(allowed);
    this.RefreshTimeskipAllowedReasonWidget(allowed, reasonKey);
}

@addMethod(TimeskipGameController)
private final func GetTimeskipWarning(index: Int32) -> CName {
    //DFProfile();

    //#IF FEATURE:BLACKOUT
    if this.Settings.blackoutEnabled && this.calculatedFutureValues.futureNeedsData[index].energy.value <= 1.0 {
        return n"DarkFutureTimeskipReasonBlackout";
    }
    //#ENDIF FEATURE:BLACKOUT

    if !DFIsSleeping(this.timeSkipType) {
        return n"";
    }

    //#IF FEATURE:NERVE
    if this.NerveSystem.GetNeedStage() >= this.NerveSystem.insomniaNeedStageThreshold {
        return n"DarkFutureTimeskipReasonNerveNoRecovery";
    }
    //#ENDIF FEATURE:NERVE

    let hasHungerPangs: Bool = this.NutritionSystem.GetNeedStage() >= this.NutritionSystem.hungerPangNeedStageThreshold;
    let hasThirstPangs: Bool = this.HydrationSystem.GetNeedStage() >= this.HydrationSystem.thirstPangNeedStageThreshold;
    if hasHungerPangs || hasThirstPangs {
        return n"DarkFutureTimeskipReasonNutritionHydrationNoRecovery";
    }

    //#IF FEATURE:BIOCORRUPTION
    let isRestless: Bool = this.calculatedFutureValues.futureBiocorruptionData[index].isRestless;
    let energy: Float = this.calculatedFutureValues.futureNeedsData[index].energy.value;
    if isRestless && energy >= this.EnergySystem.GetRestlessEnergyRecoveryLimit() {
        return n"DarkFutureTimeskipReasonRestlessNoRecovery";
    }
    //#ENDIF FEATURE:BIOCORRUPTION

    if Equals(this.timeSkipType, DFTimeSkipType.LimitedSleep) {
        return n"DarkFutureTimeskipReasonLimitedSleepVehicle";
    }

    return n"";
}

@addMethod(TimeskipGameController)
private final func GetTimeskipType() -> DFTimeSkipType {
    //DFProfile();
    let sleepingInBed: Bool = this.InteractionSystem.IsPlayerSleeping();
    let sleepingInVehicle: Bool = this.GameStateService.GetSleepingInVehicle();

    if sleepingInVehicle {
        let inBadlands: Bool = IsPlayerInBadlands(this.GameStateService.player);

        if (inBadlands && Equals(this.Settings.vehicleSleepQualityBadlandsV2, DFSleepQualitySetting.Limited)) {
            return DFTimeSkipType.LimitedSleep;

        } else if !inBadlands && Equals(this.Settings.vehicleSleepQualityCity, DFSleepQualitySetting.Limited) {
            return DFTimeSkipType.LimitedSleep;

        } else {
            return DFTimeSkipType.FullSleep;
        }

    } else if sleepingInBed {
        return DFTimeSkipType.FullSleep;

    } else {
        return DFTimeSkipType.TimeSkip;
    }
}

@addMethod(TimeskipGameController)
private final func UpdateAllBarsAppearance() -> Void {
    //DFProfile();
    let useProjectE3UI: Bool = this.Settings.compatibilityProjectE3UI;
    this.hydrationBar.UpdateAppearance(useProjectE3UI);
    this.nutritionBar.UpdateAppearance(useProjectE3UI);
    this.energyBar.UpdateAppearance(useProjectE3UI);

    //#IF FEATURE:NERVE
    this.nerveBar.UpdateAppearance(useProjectE3UI);
    this.nerveBar.UpdateOverchargeAppearance(this.NerveSystem.GetOverchargeValue(), useProjectE3UI);
    //#ENDIF FEATURE:NERVE
}

@addMethod(TimeskipGameController)
private final func UpdateUIDuringTimeskip(remainingHoursToSkip: Int32) -> Void {
    //DFProfile();
    if !this.Settings.mainSystemEnabled { return; }

    let elapsedHours: Int32 = this.m_hoursToSkip - remainingHoursToSkip;
    if elapsedHours <= 0 { return; }

    let current: DFNeedsDatum = this.calculatedFutureValues.futureNeedsData[elapsedHours - 1];
    this.hydrationBar.SetOriginalValue(current.hydration.value);
    this.nutritionBar.SetOriginalValue(current.nutrition.value);
    this.energyBar.SetOriginalValue(current.energy.value);

    //#IF FEATURE:NERVE
    this.nerveBar.SetOriginalValue(current.nerve.value);
    //#ENDIF FEATURE:NERVE

    let target: DFNeedsDatum = this.calculatedFutureValues.futureNeedsData[this.m_hoursToSkip - 1];
    this.UpdateForecastBars(target, true);
}

@addMethod(TimeskipGameController)
private final func UpdateForecastBars(target: DFNeedsDatum, isSkipping: Bool) -> Void {
    //DFProfile();
    let hydrationMax: Float = isSkipping ? 100.0 : target.hydration.ceiling;
    this.hydrationBar.SetUpdatedValue(target.hydration.value, hydrationMax);
    this.UpdateBarLimit(this.hydrationBar, target.hydration.ceiling);

    let nutritionMax: Float = isSkipping ? 100.0 : target.nutrition.ceiling;
    this.nutritionBar.SetUpdatedValue(target.nutrition.value, nutritionMax);
    this.UpdateBarLimit(this.nutritionBar, target.nutrition.ceiling);

    this.energyBar.SetUpdatedValue(target.energy.value, target.energy.ceiling, target.energy.showLock);
    this.UpdateBarLimit(this.energyBar, target.energy.ceiling);

    //#IF FEATURE:NERVE
    this.nerveBar.SetUpdatedValue(target.nerve.value, target.nerve.ceiling, target.nerve.showLock);
    this.UpdateBarLimit(this.nerveBar, target.nerve.ceiling);
    this.UpdateNerveBarOvercharge(target.nerve.overcharge);
    //#ENDIF FEATURE:NERVE
}

@addMethod(TimeskipGameController)
private final func UpdateConfirmButton(state: Bool) -> Void {
    //DFProfile();
    let confirmContainer: ref<inkHorizontalPanel> = this.GetRootCompoundWidget().GetWidget(n"hints/container/ok") as inkHorizontalPanel;
    let confirmAction: ref<inkText> = confirmContainer.GetWidget(n"action") as inkText;
    let confirmInputIcon: ref<inkImage> = confirmContainer.GetWidget(n"inputIcon") as inkImage;
    if state {
        confirmAction.BindProperty(n"tintColor", n"MainColors.Blue");
        confirmInputIcon.BindProperty(n"tintColor", n"MainColors.Blue");
    } else {
        confirmAction.BindProperty(n"tintColor", n"MainColors.MildBlue");
        confirmInputIcon.BindProperty(n"tintColor", n"MainColors.MildBlue");
    }
}

@addMethod(TimeskipGameController)
private final func RefreshTimeskipAllowedReasonWidget(timeskipAllowed: Bool, opt reasonText: CName) -> Void {
    //DFProfile();
    if timeskipAllowed {
        inkWidgetRef.SetTintColor(this.m_diffTimeLabel, GetDarkFutureHDRColor(DFHDRColor.PanelRed));
    } else {
        inkTextRef.SetText(this.m_diffTimeLabel, "Blocked");
        inkWidgetRef.SetTintColor(this.m_diffTimeLabel, GetDarkFutureHDRColor(DFHDRColor.ActivePanelRed));
    }

    if NotEquals(reasonText, n"") {
        this.timeskipAllowedReasonLabel.SetText(GetLocalizedTextByKey(reasonText));
    } else {
        this.timeskipAllowedReasonLabel.SetText("");
    }
}

@addMethod(TimeskipGameController)
private final func UpdateBarLimit(bar: ref<DFNeedsMenuBar>, newLimitValue: Float) -> Void {
    //DFProfile();
    let currentLimitPct: Float = 1.0 - (newLimitValue / 100.0);
    bar.SetProgressEmpty(currentLimitPct);
}

//#IF FEATURE:NERVE
@addMethod(TimeskipGameController)
private final func UpdateNerveBarOvercharge(newOverchargeValue: Float) -> Void {
    //DFProfile();
    let currentOverchargePct: Float = newOverchargeValue / 100.0;
    this.nerveBar.SetProgressOvercharge(currentOverchargePct);
    this.nerveBar.UpdateOverchargeAppearance(newOverchargeValue, this.Settings.compatibilityProjectE3UI);
}
//#ENDIF FEATURE:NERVE

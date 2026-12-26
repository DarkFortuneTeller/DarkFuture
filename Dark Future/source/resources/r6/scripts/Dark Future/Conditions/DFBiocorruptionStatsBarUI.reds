// -----------------------------------------------------------------------------
// DFBiocorruptionStatsBarUI
// -----------------------------------------------------------------------------
//
// - The Euphoria build-up stat bar on Alcohol and Narcotic item tooltips: its name, values, blocked-reason
//   text and fill. Which items show it is decided by DFShouldShowEuphoriaBuildUpBar (DFInventoryStatsBarOverrides).
//

module DarkFuture.Conditions

import DarkFuture.System.{
    DFSystem,
    IsSystemEnabledAndRunning
}
import DarkFuture.Services.{
    DFPlayerStateService,
    DFManagedEffectType,
    DFManagedEffect
}
import DarkFuture.Utils.{
    GetDarkFutureHDRColor,
    DFHDRColor
}

//  NewItemTooltipStatBarController - Return the player-facing name of the Euphoria build-up stat bar.
//
@wrapMethod(NewItemTooltipStatBarController)
private final func BarTypeToName(barType: WeaponBarType) -> String {
    //DFProfile();
    if Equals(barType, DFEnum_WeaponBarType(n"DarkFutureEuphoriaBuildUpStacksAlcohol")) || Equals(barType, DFEnum_WeaponBarType(n"DarkFutureEuphoriaBuildUpStacksNarcotic")) {
        return GetLocalizedTextByKey(n"DarkFutureEuphoriaBuildUpStatBarDisplayName");

    } else {
        return wrappedMethod(barType);
    }
}

@addMethod(NewItemTooltipStatBarController)
public final func DarkFutureSetEuphoriaBuildUpStackStatBarValues(bar: wref<UIInventoryItemWeaponBar>) -> Void {
    //DFProfile();
    let PlayerStateService: ref<DFPlayerStateService> = DFPlayerStateService.Get();
    let BiocorruptionConditionSystem: ref<DFBiocorruptionConditionSystem> = DFBiocorruptionConditionSystem.Get();

    if IsSystemEnabledAndRunning(BiocorruptionConditionSystem) {
        let activeStacks: Uint32 = PlayerStateService.GetAllManagedEffectEuphoriaActiveStacks();
        bar.Value = Cast<Float>(activeStacks);
        bar.MaxValue = Cast<Float>(BiocorruptionConditionSystem.requiredBuildupForEuphoriaPerBiocorruptionLevel[Cast<Int32>(BiocorruptionConditionSystem.GetConditionLevel())]);
    }
}

@addMethod(NewItemTooltipStatBarController)
public final func DarkFutureSetEuphoriaBuildUpStackStatBarText(bar: wref<UIInventoryItemWeaponBar>) -> Void {
    //DFProfile();
    let BiocorruptionConditionSystem: ref<DFBiocorruptionConditionSystem> = DFBiocorruptionConditionSystem.Get();

    if IsSystemEnabledAndRunning(BiocorruptionConditionSystem) {
        let blockedReason: DFEuphoriaBlockedReason = BiocorruptionConditionSystem.EuphoriaBlockedReason();
        if BiocorruptionConditionSystem.GetHasEuphoria() {
            inkWidgetRef.Get(this.m_statValue).SetTintColor(HDRColor(1.0, 1.0, 1.0, 1.0));
            inkTextRef.SetText(this.m_statValue, "");

        } else if NotEquals(blockedReason, DFEuphoriaBlockedReason.None) {
            if Equals(blockedReason, DFEuphoriaBlockedReason.AddictionTreatment) {
                inkWidgetRef.Get(this.m_statValue).SetTintColor(GetDarkFutureHDRColor(DFHDRColor.ActivePanelRed));
                inkTextRef.SetText(this.m_statValue, GetLocalizedTextByKey(n"DarkFutureEuphoriaBlockedStatBarDescAddictionTreatment"));

            } else if Equals(blockedReason, DFEuphoriaBlockedReason.Cyberpsychosis) {
                inkWidgetRef.Get(this.m_statValue).SetTintColor(GetDarkFutureHDRColor(DFHDRColor.ActivePanelRed));
                inkTextRef.SetText(this.m_statValue, GetLocalizedTextByKey(n"DarkFutureEuphoriaBlockedStatBarDescCyberpsychosis"));

            } else if Equals(blockedReason, DFEuphoriaBlockedReason.Overdose) {
                inkWidgetRef.Get(this.m_statValue).SetTintColor(GetDarkFutureHDRColor(DFHDRColor.ActivePanelRed));
                inkTextRef.SetText(this.m_statValue, GetLocalizedTextByKey(n"DarkFutureEuphoriaBlockedStatBarDescOverdose"));

            } else if Equals(blockedReason, DFEuphoriaBlockedReason.Withdrawal) {
                inkWidgetRef.Get(this.m_statValue).SetTintColor(GetDarkFutureHDRColor(DFHDRColor.ActivePanelRed));
                inkTextRef.SetText(this.m_statValue, GetLocalizedTextByKey(n"DarkFutureEuphoriaBlockedStatBarDescWithdrawal"));
            }
        } else {
            inkWidgetRef.Get(this.m_statValue).SetTintColor(HDRColor(1.0, 1.0, 1.0, 1.0));
            inkTextRef.SetText(this.m_statValue, "");
        }
    }
}

//  NewItemTooltipStatBarController - (Called on every hover event) Populate the Euphoria build-up stat bar.
//
@wrapMethod(NewItemTooltipStatBarController)
public final func Setup(itemType: gamedataItemType, bar: wref<UIInventoryItemWeaponBar>, comparedBar: wref<UIInventoryItemWeaponBar>) -> Void {
    //DFProfile();
    if Equals(bar.Type, DFEnum_WeaponBarType(n"DarkFutureEuphoriaBuildUpStacksAlcohol")) || Equals(bar.Type, DFEnum_WeaponBarType(n"DarkFutureEuphoriaBuildUpStacksNarcotic")) {
        this.DarkFutureSetEuphoriaBuildUpStackStatBarValues(bar);
        wrappedMethod(itemType, bar, comparedBar);
        this.DarkFutureSetEuphoriaBuildUpStackStatBarText(bar);

        let BiocorruptionConditionSystem: ref<DFBiocorruptionConditionSystem> = DFBiocorruptionConditionSystem.Get();
        let maxBuildUpStackCount: Uint32 = BiocorruptionConditionSystem.requiredBuildupForEuphoriaPerBiocorruptionLevel[Cast<Int32>(BiocorruptionConditionSystem.GetConditionLevel())];
        this.DarkFutureSetUpCustomSeparatorOverlay(maxBuildUpStackCount, 0u);
    } else {
        wrappedMethod(itemType, bar, comparedBar);
    }
}

@addMethod(NewItemTooltipStatBarController)
private final func DarkFutureGetAnimateBarEuphoriaStackPercentages(type: DFManagedEffectType) -> DFStatsBarData {
    //DFProfile();
    let gameInstance: GameInstance = GetGameInstance();
    let PlayerStateService: ref<DFPlayerStateService> = DFPlayerStateService.GetInstance(gameInstance);
    let BiocorruptionConditionSystem: ref<DFBiocorruptionConditionSystem> = DFBiocorruptionConditionSystem.GetInstance(gameInstance);
    let percentage: Float;
    let comparedPercentage: Float;

    let managedEffect: DFManagedEffect = PlayerStateService.GetManagedEffectByType(type);
    let stacksFromItem: Int32 = this.DarkFutureLastItemManagedEffectApplicableStackCountMax;
    let maxActiveStackCount: Int32 = Cast<Int32>(PlayerStateService.GetManagedEffectActiveStacksAtThisAddictionStageByType(type));
    let maxToleranceStackCount: Int32 = Cast<Int32>(PlayerStateService.GetManagedEffectToleranceStacksAtThisAddictionStageByType(type));
    let euphoriaBuildUpStackCount: Int32 = Cast<Int32>(PlayerStateService.GetAllManagedEffectEuphoriaActiveStacks());
    let activeStacksAlreadyApplied: Int32 = ArraySize(managedEffect.activeEffectEnergyChanges);

    let maxBuildUpStackCount: Uint32 = BiocorruptionConditionSystem.requiredBuildupForEuphoriaPerBiocorruptionLevel[Cast<Int32>(BiocorruptionConditionSystem.GetConditionLevel())];

    if BiocorruptionConditionSystem.GetHasEuphoria() {
        percentage = 1.0;
    } else {
        percentage = MinF(Cast<Float>(euphoriaBuildUpStackCount) / Cast<Float>(maxBuildUpStackCount), 1.0);
    }

    if stacksFromItem == 0 {
        comparedPercentage = 0.0;

    } else {
        if percentage < 1.0 {
            let clampedByMaxActive: Int32;
            if managedEffect.toleranceEffectCount < maxToleranceStackCount {
                let afterTolerance: Int32 = (managedEffect.toleranceEffectCount + stacksFromItem) - maxToleranceStackCount;
                if afterTolerance > 0 {
                    clampedByMaxActive = Min(afterTolerance, maxActiveStackCount - activeStacksAlreadyApplied);
                    comparedPercentage = MinF(Cast<Float>(clampedByMaxActive) / Cast<Float>(maxBuildUpStackCount), 1.0 - percentage);
                }
            } else {
                clampedByMaxActive = Min(stacksFromItem, maxActiveStackCount - activeStacksAlreadyApplied);
                comparedPercentage = MinF(Cast<Float>(clampedByMaxActive) / Cast<Float>(maxBuildUpStackCount), 1.0 - percentage);
            }
        }
    }

    let r: DFStatsBarData;
    r.percentage = percentage;
    r.comparedPercentage = comparedPercentage;
    return r;
}

//  NewItemTooltipStatBarController - (Called on every hover event) Correctly populate the Euphoria build-up bar percentage.
//
@wrapMethod(NewItemTooltipStatBarController)
private final func AnimateBars(barType: WeaponBarType, percentage: Float, comparedPercentage: Float, isBetter: Bool) -> Void {
    //DFProfile();
    let statsBarData: DFStatsBarData;

    if Equals(barType, DFEnum_WeaponBarType(n"DarkFutureEuphoriaBuildUpStacksAlcohol")) {
        statsBarData = this.DarkFutureGetAnimateBarEuphoriaStackPercentages(DFManagedEffectType.Alcohol);

    } else if Equals(barType, DFEnum_WeaponBarType(n"DarkFutureEuphoriaBuildUpStacksNarcotic")) {
        statsBarData = this.DarkFutureGetAnimateBarEuphoriaStackPercentages(DFManagedEffectType.Narcotic);

    } else {
        wrappedMethod(barType, percentage, comparedPercentage, isBetter);
        return;
    }

    inkWidgetRef.Get(this.m_statValue).SetTintColor(HDRColor(1.0, 1.0, 1.0, 1.0));
    inkTextRef.SetText(this.m_statValue, "");
    wrappedMethod(barType, statsBarData.percentage, statsBarData.comparedPercentage, true);
}

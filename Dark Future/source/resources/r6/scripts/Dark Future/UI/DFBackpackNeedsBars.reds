// -----------------------------------------------------------------------------
// DFBackpackNeedsBars
// -----------------------------------------------------------------------------
//
// - Displays current needs and consumable previews in both backpack menus.
//

module DarkFuture.UI

import DarkFuture.Main.{
    DFNeedsDatum,
    DFNeedChangeDatum,
    DFEnergyChangePreview
}
import DarkFuture.Settings.DFSettings
import DarkFuture.Needs.{
    DFHydrationSystem,
    DFNutritionSystem,
    DFEnergySystem,
    DFGetHasNausea
}

//#IF FEATURE:NERVE
import DarkFuture.Main.DFNerveChangePreview
import DarkFuture.Needs.DFNerveSystem
//#ENDIF FEATURE:NERVE

public final class DFBackpackNeedsBars extends IScriptable {
    private let Settings: wref<DFSettings>;
    private let HydrationSystem: wref<DFHydrationSystem>;
    private let NutritionSystem: wref<DFNutritionSystem>;
    private let EnergySystem: wref<DFEnergySystem>;

    private let barCluster: ref<inkVerticalPanel>;
    private let hydrationBar: ref<DFNeedsMenuBar>;
    private let nutritionBar: ref<DFNeedsMenuBar>;
    private let energyBar: ref<DFNeedsMenuBar>;
    private let fadeProxy: ref<inkAnimProxy>;

    //#IF FEATURE:NERVE
    private let NerveSystem: wref<DFNerveSystem>;
    private let nerveBar: ref<DFNeedsMenuBar>;
    private let startedInOvercharge: Bool;
    //#ENDIF FEATURE:NERVE

    public final func Init(cluster: ref<inkVerticalPanel>, rowName: CName, settings: ref<DFSettings>) -> Void {
        //DFProfile();
        let gameInstance: GameInstance = GetGameInstance();
        this.Settings = settings;
        this.HydrationSystem = DFHydrationSystem.GetInstance(gameInstance);
        this.NutritionSystem = DFNutritionSystem.GetInstance(gameInstance);
        this.EnergySystem = DFEnergySystem.GetInstance(gameInstance);
        this.barCluster = cluster;

        let rowOne: ref<inkHorizontalPanel> = new inkHorizontalPanel();
        rowOne.SetName(rowName);
        rowOne.SetSize(Vector2(100.0, 60.0));
        rowOne.SetHAlign(inkEHorizontalAlign.Center);
        rowOne.SetVAlign(inkEVerticalAlign.Center);
        rowOne.SetAnchor(inkEAnchor.Fill);
        rowOne.SetAnchorPoint(Vector2(0.5, 0.5));
        rowOne.SetMargin(inkMargin(0.0, 0.0, 0.0, 36.0));
        rowOne.Reparent(this.barCluster);

        let barSetupData: DFNeedsMenuBarSetupData;

        //#IF FEATURE:NERVE
        this.NerveSystem = DFNerveSystem.GetInstance(gameInstance);
        this.startedInOvercharge = this.Settings.mainSystemEnabled && this.NerveSystem.GetOverchargeValue() > 0.0;

        let nerveIconPath: ResRef = r"base\\gameplay\\gui\\common\\icons\\mappin_icons.inkatlas";
        let nerveIconName: CName = n"illegal";
        barSetupData = DFNeedsMenuBarSetupData(rowOne, n"nerveBar", nerveIconPath, nerveIconName, GetLocalizedTextByKey(n"DarkFutureUILabelNerve"), 400.0, 100.0, 0.0, 0.0, true, false, GetLocalizedTextByKey(n"DarkFutureEuphoriaResourceName"));
        this.nerveBar = new DFNeedsMenuBar();
        this.nerveBar.Init(barSetupData);
        //#ENDIF FEATURE:NERVE

        //#IF FEATURE:BIOCORRUPTION
        let showBasicNeedLimits: Bool = true;
        //#ELSE
        //let showBasicNeedLimits: Bool = false;
        //#ENDIF FEATURE:BIOCORRUPTION

        let hydrationIconPath: ResRef = r"base\\gameplay\\gui\\widgets\\healthbar\\atlas_buffinfo.inkatlas";
        let hydrationIconName: CName = n"hydrated";

        let nutritionIconPath: ResRef = r"base\\gameplay\\gui\\common\\icons\\mappin_icons.inkatlas";
        let nutritionIconName: CName = n"food_vendor";

        let energyIconPath: ResRef = r"base\\gameplay\\gui\\common\\icons\\mappin_icons.inkatlas";
        let energyIconName: CName = n"wait";

        barSetupData = DFNeedsMenuBarSetupData(rowOne, n"hydrationBar", hydrationIconPath, hydrationIconName, GetLocalizedTextByKey(n"DarkFutureUILabelHydration"), 400.0, 100.0, 0.0, 0.0, showBasicNeedLimits, false, "");
        this.hydrationBar = new DFNeedsMenuBar();
        this.hydrationBar.Init(barSetupData);

        barSetupData = DFNeedsMenuBarSetupData(rowOne, n"nutritionBar", nutritionIconPath, nutritionIconName, GetLocalizedTextByKey(n"DarkFutureUILabelNutrition"), 400.0, 100.0, 0.0, 0.0, showBasicNeedLimits, false, "");
        this.nutritionBar = new DFNeedsMenuBar();
        this.nutritionBar.Init(barSetupData);

        barSetupData = DFNeedsMenuBarSetupData(rowOne, n"energyBar", energyIconPath, energyIconName, GetLocalizedTextByKey(n"DarkFutureUILabelEnergy"), 400.0, 0.0, 0.0, 0.0, false, false, "");
        this.energyBar = new DFNeedsMenuBar();
        this.energyBar.Init(barSetupData);

        this.ShowCurrentValues();
    }

    public final func ShowCurrentValues() -> Void {
        //DFProfile();
        if !this.Settings.mainSystemEnabled { return; }

        this.SetCurrentValue(this.hydrationBar, this.HydrationSystem.GetNeedValue(), this.HydrationSystem.GetNeedMax());
        this.SetCurrentValue(this.nutritionBar, this.NutritionSystem.GetNeedValue(), this.NutritionSystem.GetNeedMax());
        this.SetCurrentValue(this.energyBar, this.EnergySystem.GetNeedValue(), this.EnergySystem.GetNeedMax());

        //#IF FEATURE:NERVE
        this.SetCurrentValue(this.nerveBar, this.NerveSystem.GetNeedValue(), this.NerveSystem.GetNeedMax());
        this.UpdateNerveBarOvercharge(this.NerveSystem.GetOverchargeValue());
        //#ENDIF FEATURE:NERVE
    }

    private final func SetCurrentValue(bar: ref<DFNeedsMenuBar>, value: Float, maximum: Float) -> Void {
        //DFProfile();
        bar.SetOriginalValue(value);
        bar.SetUpdatedValue(value, maximum);
        this.UpdateBarLimit(bar, maximum);
    }

    public final func PreviewConsumable(itemData: wref<gameItemData>) -> Void {
        //DFProfile();
        if !this.Settings.mainSystemEnabled || !IsDefined(itemData) || !itemData.HasTag(n"Consumable") { return; }

        let itemRecord: wref<Item_Record> = TweakDBInterface.GetItemRecord(itemData.GetID().GetTDBID());
        let needsData: DFNeedsDatum = GetConsumableNeedsData(itemRecord);

        // Show the change in Energy if player meets the energy management effect criteria.
        let energyMax: Float = this.EnergySystem.GetNeedMaxAfterItemUse(itemRecord);
        let energyPreview: DFEnergyChangePreview = this.EnergySystem.GetItemEnergyChangePreviewAmountWithCrashInfo(itemRecord);
        this.energyBar.SetUpdatedValue(this.EnergySystem.GetNeedValue() + energyPreview.change, energyMax, false, energyPreview.indeterminate);

        // Biocorruption can limit the increase in Hydration and Nutrition.
        let hydrationMax: Float = this.HydrationSystem.GetNeedMaxAfterItemUse(itemRecord);
        this.PreviewBasicNeed(this.hydrationBar, this.HydrationSystem.GetNeedValue(), hydrationMax, needsData.hydration);

        let nutritionMax: Float = this.NutritionSystem.GetNeedMaxAfterItemUse(itemRecord);
        if DFGetHasNausea() {
            // Player has nausea from low Nerve.
            this.nutritionBar.SetUpdatedValue(this.NutritionSystem.GetNeedValue(), nutritionMax);
        } else {
            this.PreviewBasicNeed(this.nutritionBar, this.NutritionSystem.GetNeedValue(), nutritionMax, needsData.nutrition);
        }

        //#IF FEATURE:NERVE
        this.PreviewNerve(itemRecord, needsData.nerve);
        //#ENDIF FEATURE:NERVE
    }

    private final func PreviewBasicNeed(bar: ref<DFNeedsMenuBar>, current: Float, maximum: Float, change: DFNeedChangeDatum) -> Void {
        //DFProfile();
        let previewValue: Float = current + change.value;
        let previewLimit: Float = MinF(MaxF(change.ceiling, current), maximum);
        bar.SetUpdatedValue(previewValue, previewLimit);
        this.UpdateBarLimit(bar, maximum);
    }

    private final func UpdateBarLimit(bar: ref<DFNeedsMenuBar>, newLimitValue: Float) -> Void {
        //DFProfile();
        let currentLimitPct: Float = 1.0 - (newLimitValue / 100.0);
        bar.SetProgressEmpty(currentLimitPct);
    }

    public final func UpdateAppearance() -> Void {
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

    public final func SetVisible(visible: Bool, opt immediate: Bool) -> Void {
        //DFProfile();
        if IsDefined(this.fadeProxy) {
            this.fadeProxy.Stop();
        }

        let targetOpacity: Float = visible ? 1.0 : 0.0;
        if immediate {
            this.barCluster.SetOpacity(targetOpacity);
        } else {
            let fade: ref<inkAnimTransparency> = new inkAnimTransparency();
            fade.SetStartTransparency(this.barCluster.GetOpacity());
            fade.SetEndTransparency(targetOpacity);
            fade.SetDuration(0.075);
            let animation: ref<inkAnimDef> = new inkAnimDef();
            animation.AddInterpolator(fade);
            this.fadeProxy = this.barCluster.PlayAnimation(animation);
        }

        if visible {
            this.UpdateAppearance();
        }
    }

    //#IF FEATURE:NERVE
    //
    //  Nerve - Preview and Overcharge
    //
    private final func PreviewNerve(itemRecord: wref<Item_Record>, change: DFNeedChangeDatum) -> Void {
        //DFProfile();
        // Handle Addiction Withdrawal and Alcohol
        let nerveMax: Float = this.NerveSystem.GetNeedMaxAfterItemUse(itemRecord);
        let nerveValue: Float = this.NerveSystem.GetNeedValue();
        let nervePreview: DFNerveChangePreview = this.NerveSystem.GetItemNerveChangePreviewAmount(itemRecord);
        let potentialNewValue: Float = nerveValue + nervePreview.change;

        if nerveValue > potentialNewValue {
            // Decreasing
            if nerveValue >= change.floor {
                if potentialNewValue < change.floor {
                    potentialNewValue = change.floor;
                }
            } else {
                potentialNewValue = nerveValue;
            }
        } else if nerveValue < potentialNewValue {
            // Increasing
            if nerveValue <= change.ceiling {
                if potentialNewValue > change.ceiling {
                    potentialNewValue = change.ceiling;
                }
            } else {
                potentialNewValue = nerveValue;
            }
        }

        this.nerveBar.SetUpdatedValue(potentialNewValue, nerveMax, false, nervePreview.indeterminate);
        this.UpdateBarLimit(this.nerveBar, nerveMax);

        // TODO - Anything that would obviously force a crash, like Addiquit, should show that change.
        this.UpdateNerveBarOvercharge(this.NerveSystem.GetOverchargeValue(), nervePreview.indeterminate);
    }

    private final func UpdateNerveBarOvercharge(newOverchargeValue: Float, opt showIndeterminateValue: Bool) -> Void {
        //DFProfile();
        let currentOverchargePct: Float = newOverchargeValue / 100.0;
        this.nerveBar.SetProgressOvercharge(currentOverchargePct);
        this.nerveBar.UpdateOverchargeAppearance(newOverchargeValue, this.Settings.compatibilityProjectE3UI, !this.startedInOvercharge && currentOverchargePct > 0.0, showIndeterminateValue);
    }
    //#ENDIF FEATURE:NERVE
}

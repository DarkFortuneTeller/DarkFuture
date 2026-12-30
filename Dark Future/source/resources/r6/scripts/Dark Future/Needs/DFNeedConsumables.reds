// -----------------------------------------------------------------------------
// DFNeedConsumables
// -----------------------------------------------------------------------------
//
// - Provides consumable item data for Basic Needs.
// - Handles method overrides for consumable usage in various scenarios.
//

import DarkFuture.Main.{
    DFNeedsDatum,
    DFNeedChangeDatum
}
import DarkFuture.Needs.DFGetHasNausea
import DarkFuture.Services.{
    DFNotificationService,
    DFPlayerStateService
}
import DarkFuture.Settings.*
import DarkFuture.Logging.*

// Allow certain types of consumables (Black Lace, etc) to be used in combat.
// Fix a base game bug that prevented Inhalers and Injectors from being swapped between in the Backpack Inventory (but not
// in Quick Access or the Radial Menu).
// Disallow the use of food outside of combat based on Nerve.
@replaceMethod(InventoryGPRestrictionHelper)
public final static func CanUse(const itemData: script_ref<InventoryItemData>, playerPuppet: wref<PlayerPuppet>) -> Bool {
    //DFProfile();
    let bb: ref<IBlackboard>;
    let canUse: Bool = InventoryGPRestrictionHelper.CanInteractByEquipmentArea(itemData, playerPuppet);

    // Edit Start
    if Equals(Deref(itemData).ItemType, gamedataItemType.Prt_Program) {
        bb = GameInstance.GetBlackboardSystem(GetGameInstance()).GetLocalInstanced(playerPuppet.GetEntityID(), GetAllBlackboardDefs().PlayerStateMachine);
        if bb.GetInt(GetAllBlackboardDefs().PlayerStateMachine.Combat) == 1 {
            canUse = false;
        }
    } else if Equals(Deref(itemData).EquipmentArea, gamedataEquipmentArea.Consumable) {
        bb = GameInstance.GetBlackboardSystem(GetGameInstance()).GetLocalInstanced(playerPuppet.GetEntityID(), GetAllBlackboardDefs().PlayerStateMachine);
        // TODO - Cannot use with Addiquit?
        let consumable: ref<gameItemData> = Deref(itemData).GameItemData;
        let inOverdose: Bool = DFPlayerStateService.Get().GetInOverdose();
        if inOverdose && (consumable.HasTag(n"DarkFutureManagedConsumableAlcohol") ||
                          consumable.HasTag(n"DarkFutureManagedConsumableNicotine") ||
                          consumable.HasTag(n"DarkFutureManagedConsumableNarcotic")) {

            DFNotificationService.Get().backpackController.DarkFutureCustomBackpackNotificationOverride = DFBackpackNotificationType.CannotUseOverdose;
            canUse = false;

        } else if bb.GetInt(GetAllBlackboardDefs().PlayerStateMachine.Combat) == 1 {
            // Allow the use of inhalers, injectors, and any items with Combat Use Allowed tag while in combat.
            let itemType: gamedataItemType = consumable.GetItemType();
            if Equals(itemType, gamedataItemType.Con_Inhaler) || Equals(itemType, gamedataItemType.Con_Injector) {
                canUse = true;
            } else if consumable.HasTag(n"DarkFutureConsumableCombatUseAllowed") {
                canUse = true;
            } else {
                canUse = false;
            }

        } else {
            // Disallow the use of food and drinks outside of combat based on Nerve.
            // Dark Future 3.0 - Simplification, only block eating when Nauseous, to avoid needing to support vomiting due to world interactions
            // when drinking.
            let isFood: Bool = consumable.HasTag(n"Food");
            if isFood && DFGetHasNausea() {
                DFNotificationService.Get().backpackController.DarkFutureCustomBackpackNotificationOverride = DFBackpackNotificationType.CannotUseNausea;
                canUse = false;

            } else {
                canUse = true;
            }
        }
        // Edit End
    }
    return canUse;
}

// Allow certain types of consumables (Black Lace, etc) to be used in combat.
// Fix a base game bug that prevented Inhalers and Injectors from being swapped between in the Backpack Inventory (but not
// in Quick Access or the Radial Menu).
// Disallow the use of food outside of combat based on Nerve and Crash status.
@replaceMethod(InventoryGPRestrictionHelper)
public final static func CanUse(itemData: wref<UIInventoryItem>, playerPuppet: wref<PlayerPuppet>) -> Bool {
    //DFProfile();
    let bb: ref<IBlackboard>;
    let canUse: Bool = InventoryGPRestrictionHelper.CanInteractByEquipmentArea(itemData, playerPuppet);
    if Equals(itemData.GetItemType(), gamedataItemType.Prt_Program) {
        bb = GameInstance.GetBlackboardSystem(GetGameInstance()).GetLocalInstanced(playerPuppet.GetEntityID(), GetAllBlackboardDefs().PlayerStateMachine);
        if bb.GetInt(GetAllBlackboardDefs().PlayerStateMachine.Combat) == 1 {
            canUse = false;
        }
    } else if Equals(itemData.GetItemRecord().ItemCategory().Type(), gamedataItemCategory.Consumable) {
        bb = GameInstance.GetBlackboardSystem(GetGameInstance()).GetLocalInstanced(playerPuppet.GetEntityID(), GetAllBlackboardDefs().PlayerStateMachine);
        // TODO - Cannot use with Addiquit?
        let inOverdose: Bool = DFPlayerStateService.Get().GetInOverdose();
        if inOverdose && (itemData.m_realItemData.HasTag(n"DarkFutureManagedConsumableAlcohol") ||
                          itemData.m_realItemData.HasTag(n"DarkFutureManagedConsumableNicotine") ||
                          itemData.m_realItemData.HasTag(n"DarkFutureManagedConsumableNarcotic")) {

            DFNotificationService.Get().backpackController.DarkFutureCustomBackpackNotificationOverride = DFBackpackNotificationType.CannotUseOverdose;
            canUse = false;

        } else if bb.GetInt(GetAllBlackboardDefs().PlayerStateMachine.Combat) == 1 {
            // Allow the use of inhalers, injectors, and any items with Combat Use Allowed tag while in combat.
            let itemType: gamedataItemType = itemData.m_realItemData.GetItemType();
            if Equals(itemType, gamedataItemType.Con_Inhaler) || Equals(itemType, gamedataItemType.Con_Injector) {
                canUse = true;
            } else if itemData.m_realItemData.HasTag(n"DarkFutureConsumableCombatUseAllowed") {
                canUse = true;
            } else {
                canUse = false;
            }

        } else {
            // Disallow the use of food outside of combat based on Nerve.
            // Dark Future 3.0 - Simplification, only block eating when Nauseous, to avoid needing to support vomiting due to world interactions
            // when drinking.
            let isFood: Bool = itemData.m_realItemData.HasTag(n"Food");
            if isFood && DFGetHasNausea() {
                DFNotificationService.Get().backpackController.DarkFutureCustomBackpackNotificationOverride = DFBackpackNotificationType.CannotUseNausea;
                canUse = false;

            } else {
                canUse = true;
            }
        }
        // Edit End
    }
    return canUse;
}

public enum DFBackpackNotificationType {
    None = 0,
    CannotUseNausea = 1,
    CannotUseOverdose = 2
}

@addField(BackpackMainGameController)
public let DarkFutureCustomBackpackNotificationOverride: DFBackpackNotificationType = DFBackpackNotificationType.None;

@wrapMethod(BackpackMainGameController)
protected cb func OnInitialize() -> Bool {
    //DFProfile();
    wrappedMethod();

    DFNotificationService.Get().backpackController = this;
}

@wrapMethod(BackpackMainGameController)
protected cb func OnUninitialize() -> Bool {
    //DFProfile();
    wrappedMethod();

    DFNotificationService.Get().backpackController = null;
}

// TODO - Same for Revised Backpack
@wrapMethod(BackpackMainGameController)
private final func ShowNotification(gameInstance: GameInstance, type: UIMenuNotificationType) -> Void {
    //DFProfile();
    if NotEquals(this.DarkFutureCustomBackpackNotificationOverride, DFBackpackNotificationType.None) {
        if Equals(this.DarkFutureCustomBackpackNotificationOverride, DFBackpackNotificationType.CannotUseNausea) {
            this.DarkFutureShowCustomNotification(gameInstance, DFEnum_UIMenuNotificationType(n"DarkFutureCannotUseNausea"));

        } else if Equals(this.DarkFutureCustomBackpackNotificationOverride, DFBackpackNotificationType.CannotUseOverdose) {
            this.DarkFutureShowCustomNotification(gameInstance, DFEnum_UIMenuNotificationType(n"DarkFutureCannotUseOverdose"));
        }
    } else {
        wrappedMethod(gameInstance, type);
    }
}

@addMethod(BackpackMainGameController)
private final func DarkFutureShowCustomNotification(gameInstance: GameInstance, type: UIMenuNotificationType) -> Void {
    //DFProfile();
    // Clear the override.
    this.DarkFutureCustomBackpackNotificationOverride = DFBackpackNotificationType.None;

    // Send a custom notification.
    let inventoryNotification: ref<UIMenuNotificationEvent> = new UIMenuNotificationEvent();
    inventoryNotification.m_notificationType = type;
    GameInstance.GetUISystem(gameInstance).QueueEvent(inventoryNotification);
}

@wrapMethod(UIMenuNotificationQueue)
protected cb func OnUINotification(evt: ref<UIMenuNotificationEvent>) -> Bool {
    //DFProfile();
    let useCustomNotification: Bool = false;
    let notificationData: gameuiGenericNotificationData;
    let userData: ref<UIMenuNotificationViewData> = new UIMenuNotificationViewData();
    if Equals(evt.m_notificationType, DFEnum_UIMenuNotificationType(n"DarkFutureCannotUseNausea")) {
        useCustomNotification = true;
        userData.title = GetLocalizedTextByKey(n"DarkFutureNauseaNerveNoFoodUseNotification");

    } else if Equals(evt.m_notificationType, DFEnum_UIMenuNotificationType(n"DarkFutureCannotUseMaxStacks")) {
        useCustomNotification = true;
        userData.title = GetLocalizedTextByKey(n"DarkFutureMaxStacksNoUseNotification");

    } else if Equals(evt.m_notificationType, DFEnum_UIMenuNotificationType(n"DarkFutureCannotUseOverdose")) {
        useCustomNotification = true;
        userData.title = GetLocalizedTextByKey(n"DarkFutureOverdoseNoUseNotification");

    } else {
        wrappedMethod(evt);
    }

    if useCustomNotification {
        userData.soundEvent = n"QuestSuccessPopup";
        userData.soundAction = n"OnOpen";
        userData.animContainer = evt.m_animContainer;
        userData.notificationType = evt.m_notificationType;
        notificationData.time = this.m_duration;
        notificationData.widgetLibraryItemName = n"popups_side";
        notificationData.notificationData = userData;
        this.AddNewNotificationData(notificationData);
    }
}

//  ConsumeAction - If the player's Nerve is too low, disallow consuming food when activated in the world.
//
@wrapMethod(ConsumeAction)
public func IsVisible(const context: script_ref<GetActionsContext>, objectActionsCallbackController: wref<gameObjectActionsCallbackController>) -> Bool {
    //DFProfile();

    if DFPlayerStateService.Get().GetInOverdose() || (DFGetHasNausea() && this.GetItemData().HasTag(n"Food")) {
        return false;
    }

    return wrappedMethod(context, objectActionsCallbackController);
}

public func DFHasBiocorruptionFeature() -> Bool {
    //DFProfile();

    //#IF FEATURE:BIOCORRUPTION
    return true;
    //#ELSE
    //return false;
    //#ENDIF FEATURE:BIOCORRUPTION
}

public func DFApplyOverdriveDescriptions(settings: ref<DFSettings>) -> Void {
    //DFProfile();
    let energyPerStack: Int32 = Cast<Int32>(settings.energyNarcoticTier1);

    //#IF FEATURE:ADDICTIONS
    TweakDBManager.SetFlat(t"DarkFutureStatusEffect.Narcotic_UIData.intValues", [energyPerStack, 3, 3]);
    TweakDBManager.SetFlat(t"DarkFutureStatusEffect.MrWhitey_OnEquip_UIData.intValues", [1, 4, Cast<Int32>(settings.nerveNarcoticsRev2), energyPerStack, 3, 3]);
    //#ELSE
    //TweakDBManager.SetFlat(t"DarkFutureStatusEffect.Narcotic_UIData.intValues", [energyPerStack]);
    //TweakDBManager.SetFlat(t"DarkFutureStatusEffect.MrWhitey_OnEquip_UIData.intValues", [1, 4, energyPerStack]);
    //#ENDIF FEATURE:ADDICTIONS

    TweakDBManager.UpdateRecord(t"DarkFutureStatusEffect.Narcotic_UIData");
    TweakDBManager.UpdateRecord(t"DarkFutureStatusEffect.MrWhitey_OnEquip_UIData");
}

public func DFApplyFoodAndDrinkDescriptionsWithoutBiocorruption() -> Void {
    //DFProfile();
    let emptyIntArray: array<Int32>;

    TweakDBManager.SetFlat(t"DarkFutureStatusEffect.Nourishment_UIData.localizedDescription", GetLocalizedTextByKey(n"DarkFutureConsumableUIDescriptionNourishmentNoBiocorruption"));
    TweakDBManager.SetFlat(t"DarkFutureStatusEffect.Nourishment_UIData.intValues", emptyIntArray);
    TweakDBManager.SetFlat(t"BaseStatusEffect.WellFed_inline4.description", GetLocalizedTextByKey(n"DarkFutureEffectDescriptionWellFedNoBiocorruption"));
    TweakDBManager.SetFlat(t"BaseStatusEffect.WellFed_inline4.intValues", emptyIntArray);

    TweakDBManager.SetFlat(t"DarkFutureStatusEffect.Hydrated_UIData.localizedDescription", GetLocalizedTextByKey(n"DarkFutureConsumableUIDescriptionHydratedNoBiocorruption"));
    TweakDBManager.SetFlat(t"DarkFutureStatusEffect.Hydrated_UIData.intValues", [5]);
    TweakDBManager.SetFlat(t"BaseStatusEffect.Sated_inline2.description", GetLocalizedTextByKey(n"DarkFutureEffectDescriptionSatedNoBiocorruption"));
    TweakDBManager.SetFlat(t"BaseStatusEffect.Sated_inline2.intValues", [5]);

    TweakDBManager.UpdateRecord(t"DarkFutureStatusEffect.Nourishment_UIData");
    TweakDBManager.UpdateRecord(t"BaseStatusEffect.WellFed_inline4");

    TweakDBManager.UpdateRecord(t"DarkFutureStatusEffect.Hydrated_UIData");
    TweakDBManager.UpdateRecord(t"BaseStatusEffect.Sated_inline2");
}

public func GetConsumableNeedsData(itemRecord: wref<Item_Record>) -> DFNeedsDatum {
    //DFProfile();
    // Consumable Need Restoration Values
    let Settings: ref<DFSettings> = DFSettings.Get();

    let HydrationTier1: Float = Settings.hydrationTier1;  // Soda, convenience drinks
    let HydrationTier2: Float = Settings.hydrationTier2;  // Water
    let HydrationTier3: Float = Settings.hydrationTier3;  // Large water

    let NutritionTier1: Float = Settings.nutritionTier1;  // Small convenience snacks
    let NutritionTier2: Float = Settings.nutritionTier2;  // Protein bars, etc
    let NutritionTier3: Float = Settings.nutritionTier3;  // Meals
    let NutritionTier4: Float = Settings.nutritionTier4;  // Large Meals

    let BoosterPenaltyTier1: Float = -15.0;
    let BoosterPenaltyTier2: Float = -25.0;

    //#IF FEATURE:NERVE
    let NervePenaltyDeathTest: Float = -95.0;
    //#ENDIF FEATURE:NERVE

    let DrugEnergyPenalty: Float = -40.0;

    let consumableBasicNeedsData: DFNeedsDatum;

    // Default values
    consumableBasicNeedsData.hydration.ceiling = 100.0;
    consumableBasicNeedsData.hydration.floor = 0.0;

    consumableBasicNeedsData.nutrition.ceiling = 100.0;
    consumableBasicNeedsData.nutrition.floor = 0.0;

    consumableBasicNeedsData.energy.ceiling = 100.0;
    consumableBasicNeedsData.energy.floor = 0.0;

    //#IF FEATURE:NERVE
    consumableBasicNeedsData.nerve.ceiling = 100.0;
    consumableBasicNeedsData.nerve.floor = 0.0;
    //#ENDIF FEATURE:NERVE

    // Hydration
    if itemRecord.TagsContains(n"DarkFutureConsumableHydration") {
        if itemRecord.TagsContains(n"DarkFutureConsumableHydrationTier1") {
            consumableBasicNeedsData.hydration.value = HydrationTier1;
        } else if itemRecord.TagsContains(n"DarkFutureConsumableHydrationTier2") {
            consumableBasicNeedsData.hydration.value = HydrationTier2;
        } else if itemRecord.TagsContains(n"DarkFutureConsumableHydrationTier3") {
            consumableBasicNeedsData.hydration.value = HydrationTier3;
        }
    }

    // Nutrition
    if itemRecord.TagsContains(n"DarkFutureConsumableNutrition") {
        if itemRecord.TagsContains(n"DarkFutureConsumableNutritionTier1") {
            consumableBasicNeedsData.nutrition.value = NutritionTier1;
        } else if itemRecord.TagsContains(n"DarkFutureConsumableNutritionTier2") {
            consumableBasicNeedsData.nutrition.value = NutritionTier2;
        } else if itemRecord.TagsContains(n"DarkFutureConsumableNutritionTier3") {
            consumableBasicNeedsData.nutrition.value = NutritionTier3;
        } else if itemRecord.TagsContains(n"DarkFutureConsumableNutritionTier4") {
            consumableBasicNeedsData.nutrition.value = NutritionTier4;
        }
    }

    if itemRecord.TagsContains(n"DarkFutureConsumableBoosterNutritionCost") {
        if itemRecord.TagsContains(n"DarkFutureConsumableBoosterNutritionCostTier1") {
            consumableBasicNeedsData.nutrition.value = BoosterPenaltyTier1;
        } else if itemRecord.TagsContains(n"DarkFutureConsumableBoosterNutritionCostTier2") {
            consumableBasicNeedsData.nutrition.value = BoosterPenaltyTier2;
        }
    }

    // Addiction Treatment / Overdose Cure Drug
    if itemRecord.TagsContains(n"DarkFutureConsumableAddictionTreatmentDrug") || itemRecord.TagsContains(n"DarkFutureConsumableOverdoseCureDrug") {
        consumableBasicNeedsData.energy.value = DrugEnergyPenalty;
    }

    //#IF FEATURE:NERVE
    // Nerve Death Test Item
    if itemRecord.TagsContains(n"DarkFutureConsumableNerveDeathTest") {
        consumableBasicNeedsData.nerve.value = NervePenaltyDeathTest;
    }
    //#ENDIF FEATURE:NERVE

    return consumableBasicNeedsData;
}

private func GetFoodRecordFromIdleAnywhereFactValue(value: Int32) -> TweakDBID {
    //DFProfile();
    switch value {
        case 0:
            return t"Items.LowQualityFood";
        case 1:
            return t"Items.LowQualityFood1";
        case 2:
            return t"Items.LowQualityFood2";
        case 3:
            return t"Items.LowQualityFood3";
        case 4:
            return t"Items.LowQualityFood4";
        case 5:
            return t"Items.LowQualityFood5";

        //case 6: // Mr. Whitey
        //    return t"Items.LowQualityFood6";

        case 7:
            return t"Items.LowQualityFood7";
        case 8:
            return t"Items.LowQualityFood8";
        case 9:
            return t"Items.LowQualityFood9";
        case 10:
            return t"Items.LowQualityFood10";
        case 11:
            return t"Items.LowQualityFood11";
        case 12:
            return t"Items.LowQualityFood12";
        case 13:
            return t"Items.LowQualityFood13";
        case 14:
            return t"Items.LowQualityFood14";
        case 15:
            return t"Items.LowQualityFood15";
        case 16:
            return t"Items.LowQualityFood16";
        case 17:
            return t"Items.LowQualityFood17";
        case 18:
            return t"Items.LowQualityFood18";
        case 19:
            return t"Items.LowQualityFood19";
        case 20:
            return t"Items.LowQualityFood20";
        case 21:
            return t"Items.LowQualityFood21";
        case 22:
            return t"Items.LowQualityFood22";
        case 23:
            return t"Items.LowQualityFood23";
        case 24:
            return t"Items.LowQualityFood24";
        case 25:
            return t"Items.LowQualityFood25";
        case 26:
            return t"Items.LowQualityFood26";
        case 27:
            return t"Items.LowQualityFood27";
        case 28:
            return t"Items.LowQualityFood28";
        case 29:
            return t"Items.MediumQualityFood";
        case 30:
            return t"Items.MediumQualityFood1";
        case 31:
            return t"Items.MediumQualityFood2";
        case 32:
            return t"Items.MediumQualityFood3";
        case 33:
            return t"Items.MediumQualityFood4";
        case 34:
            return t"Items.MediumQualityFood5";
        case 35:
            return t"Items.MediumQualityFood6";
        case 36:
            return t"Items.MediumQualityFood7";
        case 37:
            return t"Items.MediumQualityFood8";
        case 38:
            return t"Items.MediumQualityFood9";
        case 39:
            return t"Items.MediumQualityFood10";

        //case 40: // Mr. Whitey
        //    return t"Items.MediumQualityFood11";

        case 41:
            return t"Items.MediumQualityFood12";
        case 42:
            return t"Items.MediumQualityFood13";

        //case 43: // Mr. Whitey
        //    return t"Items.MediumQualityFood14";
        //case 44: // Mr. Whitey
        //    return t"Items.MediumQualityFood15";

        case 45:
            return t"Items.MediumQualityFood16";
        case 46:
            return t"Items.MediumQualityFood17";
        case 47:
            return t"Items.MediumQualityFood18";
        case 48:
            return t"Items.MediumQualityFood19";
        case 49:
            return t"Items.MediumQualityFood20";
        case 50:
            return t"Items.GoodQualityFood";
        case 51:
            return t"Items.GoodQualityFood1";
        case 52:
            return t"Items.GoodQualityFood2";
        case 53:
            return t"Items.GoodQualityFood3";
        case 54:
            return t"Items.GoodQualityFood4";
        case 55:
            return t"Items.GoodQualityFood5";
        case 56:
            return t"Items.GoodQualityFood6";
        case 57:
            return t"Items.GoodQualityFood7";
        case 58:
            return t"Items.GoodQualityFood8";
        case 59:
            return t"Items.GoodQualityFood9";
        case 60:
            return t"Items.GoodQualityFood10";
        case 61:
            return t"Items.GoodQualityFood11";
        case 62:
            return t"Items.GoodQualityFood12";
        case 63:
            return t"Items.GoodQualityFood13";
        case 64:
            return t"Items.NomadsFood1";
        case 65:
            return t"Items.NomadsFood2";
        case 66:
            return t"Items.HawtDawgKabanos";
        case 67:
            return t"Items.HawtDawgClassic";
        case 68:
            return t"Items.HawtDawgCheese";
        case 69:
            return t"Items.HawtDawgChilli";
        default:
            return t"";
    }
}

private func GetDrinkRecordFromIdleAnywhereFactValue(value: Int32) -> TweakDBID {
    //DFProfile();
    switch value {
        case 0:
            return t"Items.LowQualityDrink";
        case 1:
            return t"Items.LowQualityDrink1";
        case 2:
            return t"Items.LowQualityDrink2";
        case 3:
            return t"Items.LowQualityDrink3";
        case 4:
            return t"Items.LowQualityDrink4";
        case 5:
            return t"Items.LowQualityDrink5";
        case 6:
            return t"Items.LowQualityDrink6";
        case 7:
            return t"Items.LowQualityDrink7";
        case 8:
            return t"Items.LowQualityDrink8";
        case 9:
            return t"Items.LowQualityDrink9";
        case 10:
            return t"Items.LowQualityDrink10";
        case 11:
            return t"Items.LowQualityDrink11";
        case 12:
            return t"Items.LowQualityDrink12";
        case 13:
            return t"Items.LowQualityDrink13";
        case 14:
            return t"Items.MediumQualityDrink";
        case 15:
            return t"Items.MediumQualityDrink1";
        case 16:
            return t"Items.MediumQualityDrink2";
        case 17:
            return t"Items.MediumQualityDrink3";
        case 18:
            return t"Items.MediumQualityDrink4";
        case 19:
            return t"Items.MediumQualityDrink5";
        case 20:
            return t"Items.MediumQualityDrink6";
        case 21:
            return t"Items.MediumQualityDrink7";
        case 22:
            return t"Items.MediumQualityDrink8";
        case 23:
            return t"Items.MediumQualityDrink9";
        case 24:
            return t"Items.MediumQualityDrink10";
        case 25:
            return t"Items.MediumQualityDrink11";
        case 26:
            return t"Items.MediumQualityDrink12";
        case 27:
            return t"Items.MediumQualityDrink13";
        case 28:
            return t"Items.MediumQualityDrink14";
        case 29:
            return t"Items.GoodQualityDrink";
        case 30:
            return t"Items.GoodQualityDrink1";
        case 31:
            return t"Items.GoodQualityDrink2";
        case 32:
            return t"Items.GoodQualityDrink3";
        case 33:
            return t"Items.GoodQualityDrink4";
        case 34:
            return t"Items.GoodQualityDrink5";
        case 35:
            return t"Items.GoodQualityDrink6";
        case 36:
            return t"Items.GoodQualityDrink7";
        case 37:
            return t"Items.GoodQualityDrink8";
        case 38:
            return t"Items.GoodQualityDrink9";
        case 39:
            return t"Items.GoodQualityDrink10";
        case 40:
            return t"Items.GoodQualityDrink11";
        case 41:
            return t"Items.NomadsDrink1";
        case 42:
            return t"Items.NomadsDrink2";
        default:
            return t"";
    }
}

//#IF FEATURE:ADDICTIONS
private func GetAlcoholRecordFromIdleAnywhereFactValue(value: Int32) -> TweakDBID {
    //DFProfile();
    switch value {
        case 0:
            return t"Items.LowQualityAlcohol";
        case 1:
            return t"Items.LowQualityAlcohol1";
        case 2:
            return t"Items.LowQualityAlcohol2";
        case 3:
            return t"Items.LowQualityAlcohol3";
        case 4:
            return t"Items.LowQualityAlcohol4";
        case 5:
            return t"Items.LowQualityAlcohol5";
        case 6:
            return t"Items.LowQualityAlcohol6";
        case 7:
            return t"Items.LowQualityAlcohol7";
        case 8:
            return t"Items.LowQualityAlcohol8";
        case 9:
            return t"Items.LowQualityAlcohol9";
        case 10:
            return t"Items.MediumQualityAlcohol";
        case 11:
            return t"Items.MediumQualityAlcohol1";
        case 12:
            return t"Items.MediumQualityAlcohol2";
        case 13:
            return t"Items.MediumQualityAlcohol3";
        case 14:
            return t"Items.MediumQualityAlcohol4";
        case 15:
            return t"Items.MediumQualityAlcohol5";
        case 16:
            return t"Items.MediumQualityAlcohol6";
        case 17:
            return t"Items.MediumQualityAlcohol7";
        case 18:
            return t"Items.GoodQualityAlcohol";
        case 19:
            return t"Items.GoodQualityAlcohol1";
        case 20:
            return t"Items.GoodQualityAlcohol2";
        case 21:
            return t"Items.GoodQualityAlcohol3";
        case 22:
            return t"Items.GoodQualityAlcohol4";
        case 23:
            return t"Items.GoodQualityAlcohol5";
        case 24:
            return t"Items.GoodQualityAlcohol6";
        case 25:
            return t"Items.TopQualityAlcohol";
        case 26:
            return t"Items.TopQualityAlcohol1";
        case 27:
            return t"Items.TopQualityAlcohol2";
        case 28:
            return t"Items.TopQualityAlcohol3";
        case 29:
            return t"Items.TopQualityAlcohol4";
        case 30:
            return t"Items.TopQualityAlcohol5";
        case 31:
            return t"Items.TopQualityAlcohol6";
        case 32:
            return t"Items.TopQualityAlcohol7";
        case 33:
            return t"Items.TopQualityAlcohol8";
        case 34:
            return t"Items.TopQualityAlcohol9";
        case 35:
            return t"Items.TopQualityAlcohol10";
        case 36:
            return t"Items.ExquisiteQualityAlcohol";
        case 37:
            return t"Items.NomadsAlcohol1";
        case 38:
            return t"Items.NomadsAlcohol2";
        default:
            return t"";
    }
}
//#ENDIF FEATURE:ADDICTIONS

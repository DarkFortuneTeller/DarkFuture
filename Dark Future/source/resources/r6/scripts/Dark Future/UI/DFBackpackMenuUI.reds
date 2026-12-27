// -----------------------------------------------------------------------------
// DFBackpackMenuUI
// -----------------------------------------------------------------------------
//
// - Handles the UI meters in the Backpack Inventory.
//

import DarkFuture.Settings.DFSettings
import DarkFuture.Services.DFGameStateService
import DarkFuture.UI.DFBackpackNeedsBars

@addField(BackpackMainGameController)
private let GameStateService: wref<DFGameStateService>;

@addField(BackpackMainGameController)
private let Settings: wref<DFSettings>;

@addField(BackpackMainGameController)
private let needsBars: ref<DFBackpackNeedsBars>;

//
//  Base Game Methods
//

//  BackpackMainGameController - Initialization
//
@wrapMethod(BackpackMainGameController)
protected cb func OnInitialize() -> Bool {
    //DFProfile();
    let gameInstance: GameInstance = GetGameInstance();
    this.Settings = DFSettings.GetInstance(gameInstance);
    this.GameStateService = DFGameStateService.GetInstance(gameInstance);
    this.CreateNeedsBarCluster(this.GetRootCompoundWidget());

    wrappedMethod();
}

//  BackpackMainGameController - Update the UI when hovering over consumable items.
//
@wrapMethod(BackpackMainGameController)
protected cb func OnItemDisplayHoverOver(evt: ref<ItemDisplayHoverOverEvent>) -> Bool {
    //DFProfile();
    let val: Bool = wrappedMethod(evt);

    if this.Settings.mainSystemEnabled {
        let sortingDropdown: ref<DropdownListController> = inkWidgetRef.GetController(this.m_sortingDropdown) as DropdownListController;
        if !sortingDropdown.IsOpened() && IsDefined(evt.uiInventoryItem) {
            this.needsBars.PreviewConsumable(evt.uiInventoryItem.GetItemData());
        }
    }

    return val;
}

//  BackpackMainGameController - Show or hide the UI when selecting filters.
//
@wrapMethod(BackpackMainGameController)
protected cb func OnItemFilterClick(evt: ref<inkPointerEvent>) -> Bool {
    //DFProfile();
    let val: Bool = wrappedMethod(evt);

    if !this.GameStateService.IsValidGameState(this, true) {
        this.needsBars.SetVisible(false, true);
    } else if evt.IsAction(n"click") {
        this.UpdateNeedsBarFilter();
    }

    return val;
}

//  BackpackMainGameController - Show or hide the UI when the filter buttons spawn.
//  (The spawned button may be an active filter that should allow the UI to appear on menu load.)
//
@wrapMethod(BackpackMainGameController)
protected cb func OnFilterButtonSpawned(widget: ref<inkWidget>, callbackData: ref<BackpackFilterButtonSpawnedCallbackData>) -> Bool {
    //DFProfile();
    let val: Bool = wrappedMethod(widget, callbackData);

    if this.GameStateService.IsValidGameState(this, true) {
        this.UpdateNeedsBarFilter();
    } else {
        this.needsBars.SetVisible(false, true);
    }

    return val;
}

//  BackpackMainGameController - Update the UI when leaving the hover state of an item.
//
@wrapMethod(BackpackMainGameController)
protected cb func OnItemDisplayHoverOut(evt: ref<ItemDisplayHoverOutEvent>) -> Bool {
    //DFProfile();
    this.needsBars.ShowCurrentValues();
    return wrappedMethod(evt);
}

//
//  New Methods
//
@addMethod(BackpackMainGameController)
private final func CreateNeedsBarCluster(parent: ref<inkCompoundWidget>) -> Void {
    //DFProfile();
    let cluster: ref<inkVerticalPanel> = new inkVerticalPanel();
    cluster.SetOpacity(0.0);
    cluster.SetName(n"NeedsBarCluster");
    cluster.SetAnchor(inkEAnchor.TopCenter);
    cluster.SetAnchorPoint(Vector2(0.5, 0.5));
    cluster.SetScale(Vector2(1.0, 1.0));
    cluster.SetTranslation(Vector2(0.0, 240.0));
    cluster.Reparent(parent, 12);

    this.needsBars = new DFBackpackNeedsBars();
    this.needsBars.Init(cluster, n"NeedsBarClusterRowOne", this.Settings);
}

@addMethod(BackpackMainGameController)
private final func UpdateNeedsBarFilter() -> Void {
    //DFProfile();
    let filter: ItemFilterCategory = this.m_activeFilter.GetFilterType();

    // More Inventory Filters Compatibility
    let moreInventoryFiltersFoodFilterID: Int32 = 24;
    let showBars: Bool = Equals(filter, ItemFilterCategory.Consumables) || Equals(filter, ItemFilterCategory.AllItems) || Equals(EnumInt(filter), moreInventoryFiltersFoodFilterID);
    this.needsBars.SetVisible(showBars);
}

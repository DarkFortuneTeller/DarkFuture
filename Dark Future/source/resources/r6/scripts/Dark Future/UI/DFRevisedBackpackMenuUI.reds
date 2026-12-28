// -----------------------------------------------------------------------------
// DFRevisedBackpackMenuUI
// -----------------------------------------------------------------------------
//
// - Handles the UI meters in the Revised Backpack Inventory, if installed.
//

module DarkFuture.UI

@if(ModuleExists("RevisedBackpack"))
import RevisedBackpack.{
    RevisedCustomEventBackpackOpened,
    RevisedCustomEventItemHoverOver,
    RevisedCustomEventItemHoverOut,
    RevisedCustomEventCategorySelected
}

import Codeware.UI.VirtualResolutionWatcher
import DarkFuture.Settings.DFSettings
import DarkFuture.Services.DFGameStateService
import DarkFuture.Logging.*
import DarkFuture.System.*
import DarkFuture.Main.DFTimeSkipData

class DFRevisedBackpackUISystemEventListeners extends DFSystemEventListener {
    private func GetSystemInstance() -> wref<DFRevisedBackpackUISystem> {
        //DFProfile();
        return DFRevisedBackpackUISystem.Get();
    }

    public cb func OnLoad() {
        //DFProfile();
        super.OnLoad();

        GameInstance.GetCallbackSystem().RegisterCallback(NameOf<RevisedCustomEventBackpackOpened>(), this, n"OnRevisedBackpackOpenedEvent", true);
        GameInstance.GetCallbackSystem().RegisterCallback(NameOf<RevisedCustomEventItemHoverOver>(), this, n"OnRevisedCustomEventItemHoverOverEvent", true);
        GameInstance.GetCallbackSystem().RegisterCallback(NameOf<RevisedCustomEventItemHoverOut>(), this, n"OnRevisedCustomEventItemHoverOutEvent", true);
        GameInstance.GetCallbackSystem().RegisterCallback(NameOf<RevisedCustomEventCategorySelected>(), this, n"OnRevisedCustomEventCategorySelectedEvent", true);
    }

    private cb func OnRevisedBackpackOpenedEvent(event: ref<RevisedCustomEventBackpackOpened>) {
        //DFProfile();
        this.GetSystemInstance().OnRevisedBackpackOpened(event.opened);
    }

    private cb func OnRevisedCustomEventItemHoverOverEvent(event: ref<RevisedCustomEventItemHoverOver>) {
        //DFProfile();
        this.GetSystemInstance().OnRevisedBackpackItemHoverOver(event.data);
    }

    private cb func OnRevisedCustomEventItemHoverOutEvent(event: ref<RevisedCustomEventItemHoverOut>) {
        //DFProfile();
        this.GetSystemInstance().OnRevisedBackpackItemHoverOut();
    }

    private cb func OnRevisedCustomEventCategorySelectedEvent(event: ref<RevisedCustomEventCategorySelected>) {
        //DFProfile();
        this.GetSystemInstance().OnRevisedRevisedBackpackCategorySelectedEvent(event.categoryId);
    }
}

public final class DFRevisedBackpackUISystem extends DFSystem {
    private let widgetSlot: ref<inkCompoundWidget>;
    private let virtualResolutionWatcher: ref<VirtualResolutionWatcher>;
    private let GameStateService: wref<DFGameStateService>;
    private let needsBars: ref<DFBackpackNeedsBars>;

    public final static func GetInstance(gameInstance: GameInstance) -> ref<DFRevisedBackpackUISystem> {
        //DFProfile();
        let instance: ref<DFRevisedBackpackUISystem> = GameInstance.GetScriptableSystemsContainer(gameInstance).Get(NameOf<DFRevisedBackpackUISystem>()) as DFRevisedBackpackUISystem;
        return instance;
    }

    public final static func Get() -> ref<DFRevisedBackpackUISystem> {
        //DFProfile();
        return DFRevisedBackpackUISystem.GetInstance(GetGameInstance());
    }

    //
    //  Revised Backpack Custom Event Handlers
    //
    public final func OnRevisedBackpackOpened(opened: Bool) -> Void {
        //DFProfile();
        DFLog(this, "RevisedBackpack: OnRevisedBackpackOpened, opened: " + ToString(opened));
        if opened {
            let gameInkSystem: ref<inkSystem> = GameInstance.GetInkSystem();
            let inkHUD: ref<inkCompoundWidget> = gameInkSystem.GetLayer(n"inkMenuLayer").GetVirtualWindow();
            let fullScreenSlot: ref<inkCompoundWidget> = inkHUD.GetWidgetByPathName(n"Root/RevisedBackpackNeedBarFullScreenSlot") as inkCompoundWidget;

            if !IsDefined(fullScreenSlot) {
                fullScreenSlot = this.CreateFullScreenSlot(inkHUD);
            }

            this.widgetSlot = this.CreateWidgetSlot(fullScreenSlot);
            this.CreateNeedsBarCluster(this.widgetSlot);
            this.needsBars.UpdateAppearance();

            // Watch for changes to client resolution. Set the correct resolution now to scale all widgets.
            this.virtualResolutionWatcher = new VirtualResolutionWatcher();
            this.virtualResolutionWatcher.Initialize(GetGameInstance());
            this.virtualResolutionWatcher.ScaleWidget(fullScreenSlot);

            this.widgetSlot.SetVisible(this.Settings.mainSystemEnabled);

        } else {
            this.widgetSlot.SetVisible(false);
            this.widgetSlot = null;
            this.needsBars = null;
        }
    }

    public final func OnRevisedBackpackItemHoverOver(itemData: ref<gameItemData>) -> Void {
        //DFProfile();
        DFLog(this, "RevisedBackpack: OnRevisedBackpackItemHoverOver, itemData: " + ToString(itemData));
        if IsDefined(this.needsBars) {
            this.needsBars.PreviewConsumable(itemData);
        }
    }

    public final func OnRevisedBackpackItemHoverOut() -> Void {
        //DFProfile();
        DFLog(this, "RevisedBackpack: OnRevisedBackpackItemHoverOut");
        if IsDefined(this.needsBars) {
            this.needsBars.ShowCurrentValues();
        }
    }

    public final func OnRevisedRevisedBackpackCategorySelectedEvent(categoryId: Int32) -> Void {
        //DFProfile();
        DFLog(this, "RevisedBackpack: OnRevisedRevisedBackpackCategorySelectedEvent, categoryId: " + ToString(categoryId));
        if !IsDefined(this.needsBars) { return; }

        if this.GameStateService.IsValidGameState(this, true) {
            // 10 = All Items, 50 = Consumables
            this.needsBars.SetVisible(Equals(categoryId, 10) || Equals(categoryId, 50));
        } else {
            this.needsBars.SetVisible(false, true);
        }
    }

    //
    //  DFSystem Required Methods
    //
    private func SetupDebugLogging() -> Void {}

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

    public func GetSystems() -> Void {
        //DFProfile();
        let gameInstance: GameInstance = GetGameInstance();
        this.Settings = DFSettings.GetInstance(gameInstance);
        this.GameStateService = DFGameStateService.GetInstance(gameInstance);
    }

    private func GetBlackboards(attachedPlayer: ref<PlayerPuppet>) -> Void {}
    public func SetupData() -> Void {}
    private func RegisterListeners() -> Void {}
    private func RegisterAllRequiredDelayCallbacks() -> Void {}
    private func UnregisterListeners() -> Void {}
    public func UnregisterAllDelayCallbacks() -> Void {}
    public func OnTimeSkipStart() -> Void {}
    public func OnTimeSkipCancelled() -> Void {}
    public func OnTimeSkipBegin() -> Void {}
    public func OnTimeSkipFinished(data: DFTimeSkipData) -> Void {}
    public func InitSpecific(attachedPlayer: ref<PlayerPuppet>) -> Void {}
    public func DoPostSuspendActions() -> Void {}
    public func DoPostResumeActions() -> Void {}
    public func OnSettingChangedSpecific(changedSettings: array<String>) -> Void {}

    private final func CreateFullScreenSlot(inkHUD: ref<inkCompoundWidget>) -> ref<inkCompoundWidget> {
        //DFProfile();
        // Create a full-screen slot with dimensions 3840x2160, so that when it is rescaled by Codeware VirtualResolutionWatcher,
        // all of its contents and relative positions are also resized.

        let fullScreenSlot: ref<inkCompoundWidget> = new inkCanvas();
        fullScreenSlot.SetName(n"RevisedBackpackNeedBarFullScreenSlot");
        fullScreenSlot.SetSize(Vector2(3840.0, 2160.0));
        fullScreenSlot.SetRenderTransformPivot(Vector2(0.0, 0.0));
        fullScreenSlot.Reparent(inkHUD.GetWidgetByPathName(n"Root") as inkCompoundWidget);

        return fullScreenSlot;
    }

    private final func CreateWidgetSlot(parent: ref<inkCompoundWidget>) -> ref<inkCompoundWidget> {
        //DFProfile();
        // Create the slot.
        let widgetSlot: ref<inkCompoundWidget> = new inkCanvas();
        widgetSlot.SetName(n"RevisedBackpackNeedBarWidgetSlot");
        widgetSlot.SetFitToContent(true);
        widgetSlot.Reparent(parent);

        return widgetSlot;
    }

    private final func CreateNeedsBarCluster(parent: ref<inkCompoundWidget>) -> Void {
        //DFProfile();
        let cluster: ref<inkVerticalPanel> = new inkVerticalPanel();
        cluster.SetOpacity(0.0);
        cluster.SetName(n"RevisedBackpackNeedsBarCluster");
        cluster.SetAnchor(inkEAnchor.TopCenter);
        cluster.SetAnchorPoint(Vector2(0.5, 0.5));
        cluster.SetScale(Vector2(0.85, 0.85));
        cluster.SetTranslation(Vector2(1920.0, 240.0));
        cluster.Reparent(parent, 12);

        this.needsBars = new DFBackpackNeedsBars();
        this.needsBars.Init(cluster, n"RevisedBackpackNeedsBarClusterRowOne", this.Settings);
    }
}

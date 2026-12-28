// -----------------------------------------------------------------------------
// DFItemConsumptionHooks
// -----------------------------------------------------------------------------
//
// - Shared item consumption events.
//

import DarkFuture.Main.DFMainSystem
import DarkFuture.Logging.*

//  ItemActionsHelper - The main "item consumed" event hook for Dark Future.
//
@wrapMethod(ItemActionsHelper)
public final static func ProcessItemAction(gi: GameInstance, executor: wref<GameObject>, itemData: wref<gameItemData>, actionID: TweakDBID, fromInventory: Bool) -> Bool {
    //DFProfile();
    let actionUsed: Bool = wrappedMethod(gi, executor, itemData, actionID, fromInventory);

    if actionUsed {
        let actionType: CName = TweakDBInterface.GetObjectActionRecord(actionID).ActionName();
        if Equals(actionType, n"Consume") || Equals(actionType, n"Eat") || Equals(actionType, n"Drink") {
            DFMainSystem.Get().DispatchItemConsumedEvent(TweakDBInterface.GetItemRecord(itemData.GetID().GetTDBID()), false);
        }
    }

    return actionUsed;
}

//#IF ENV:REDSCRIPT
//  ItemActionsHelper - The main "item consumed" event hook for Dark Future.
//
@wrapMethod(ItemActionsHelper)
public final static func ProcessItemAction(gi: GameInstance, executor: wref<GameObject>, itemData: wref<gameItemData>, actionID: TweakDBID, fromInventory: Bool, quantity: Int32) -> Bool {
    //DFProfile();
    let actionUsed: Bool = wrappedMethod(gi, executor, itemData, actionID, fromInventory, quantity);

    if actionUsed {
        let actionType: CName = TweakDBInterface.GetObjectActionRecord(actionID).ActionName();
        if Equals(actionType, n"Consume") || Equals(actionType, n"Eat") || Equals(actionType, n"Drink") {
            DFMainSystem.Get().DispatchItemConsumedEvent(TweakDBInterface.GetItemRecord(itemData.GetID().GetTDBID()), false);
        }
    }

    return actionUsed;
}
//#ENDIF ENV:REDSCRIPT

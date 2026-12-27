// -----------------------------------------------------------------------------
// DFAlwaysOnEffects
// -----------------------------------------------------------------------------
//
// - Refreshes gameplay effects after startup and when their settings change.
//

module DarkFuture.Gameplay

import DarkFuture.Logging.*
import DarkFuture.Settings.DFSettings

public abstract class DFAlwaysOnEffects {
    public static func ShouldRefresh(changedSettings: array<String>) -> Bool {
        //DFProfile();

        //#if feature:carry_weight
        return ArrayContains(changedSettings, "reducedCarryWeight");
        //#else
        //return false;
        //#endif
    }

    public static func Refresh(player: ref<PlayerPuppet>, debugEnabled: Bool) -> Void {
        //DFProfile();

        //#if feature:stamina_recovery
        if DFSettings.Get().mainSystemEnabled {
            StatusEffectHelper.ApplyStatusEffect(player, t"DarkFutureStatusEffect.DarkFutureAlwaysOnStaminaRegen");
        }
        //#endif

        //#if feature:carry_weight
        DFCarryWeight.RefreshCapacity(player);
        DFCarryWeight.UpdateStrengthSkillBonuses(player, debugEnabled);
        //#endif
    }
}

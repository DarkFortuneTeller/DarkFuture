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

        //#IF FEATURE:CARRY_WEIGHT
        return ArrayContains(changedSettings, "reducedCarryWeight");
        //#ELSE
        //return false;
        //#ENDIF FEATURE:CARRY_WEIGHT
    }

    public static func Refresh(player: ref<PlayerPuppet>, debugEnabled: Bool) -> Void {
        //DFProfile();

        //#IF FEATURE:STAMINA_RECOVERY
        if DFSettings.Get().mainSystemEnabled {
            StatusEffectHelper.ApplyStatusEffect(player, t"DarkFutureStatusEffect.DarkFutureAlwaysOnStaminaRegen");
        }
        //#ENDIF FEATURE:STAMINA_RECOVERY

        //#IF FEATURE:CARRY_WEIGHT
        DFCarryWeight.RefreshCapacity(player);
        DFCarryWeight.UpdateStrengthSkillBonuses(player, debugEnabled);
        //#ENDIF FEATURE:CARRY_WEIGHT
    }
}

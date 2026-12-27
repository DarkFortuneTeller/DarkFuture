// -----------------------------------------------------------------------------
// DFCarryWeight
// -----------------------------------------------------------------------------
//
// - Adjusts carry capacity and the Solo skill bonuses that contribute to it.
//

module DarkFuture.Gameplay

import DarkFuture.Logging.*
import DarkFuture.Main.DFMainSystem
import DarkFuture.Settings.{DFSettings, DFReducedCarryWeightAmount}

@wrapMethod(PlayerDevelopmentData)
private final const func ModifyProficiencyLevel(proficiencyIndex: Int32, isDebug: Bool, opt levelIncrease: Int32) -> Void {
    //DFProfile();
    wrappedMethod(proficiencyIndex, isDebug, levelIncrease);

    let strengthSkillIndex: Int32 = this.GetProficiencyIndexByType(gamedataProficiencyType.StrengthSkill);
    if Equals(strengthSkillIndex, proficiencyIndex) {
        DFLogNoSystem(DFSystemlessDebugEnabled(), this, "ModifyProficiencyLevel: Updating Strength Skill Proficiency Carry Weight bonus.");
        DFMainSystem.Get().UpdateStrengthSkillBonuses();
    }
}

public abstract class DFCarryWeight {
    public static func RefreshCapacity(player: ref<PlayerPuppet>) -> Void {
        //DFProfile();
        let settings: ref<DFSettings> = DFSettings.Get();
        if settings.mainSystemEnabled {
            if Equals(settings.reducedCarryWeight, DFReducedCarryWeightAmount.Full) {
                if !StatusEffectSystem.ObjectHasStatusEffect(player, t"DarkFutureStatusEffect.DarkFutureAlwaysOnCarryCapacityFull") {
                    StatusEffectHelper.ApplyStatusEffect(player, t"DarkFutureStatusEffect.DarkFutureAlwaysOnCarryCapacityFull");
                }
            } else {
                StatusEffectHelper.RemoveStatusEffect(player, t"DarkFutureStatusEffect.DarkFutureAlwaysOnCarryCapacityFull");
            }

            if Equals(settings.reducedCarryWeight, DFReducedCarryWeightAmount.Half) {
                if !StatusEffectSystem.ObjectHasStatusEffect(player, t"DarkFutureStatusEffect.DarkFutureAlwaysOnCarryCapacityHalf") {
                    StatusEffectHelper.ApplyStatusEffect(player, t"DarkFutureStatusEffect.DarkFutureAlwaysOnCarryCapacityHalf");
                }
            } else {
                StatusEffectHelper.RemoveStatusEffect(player, t"DarkFutureStatusEffect.DarkFutureAlwaysOnCarryCapacityHalf");
            }

        } else {
            StatusEffectHelper.RemoveStatusEffect(player, t"DarkFutureStatusEffect.DarkFutureAlwaysOnCarryCapacity");
        }
    }

    public static func UpdateStrengthSkillBonuses(player: ref<PlayerPuppet>, debugEnabled: Bool) -> Void {
        //DFProfile();
        let developmentData: ref<PlayerDevelopmentData> = PlayerDevelopmentSystem.GetInstance(player).GetDevelopmentData(player);
        let newLevel: Int32 = developmentData.GetProficiencyLevel(gamedataProficiencyType.StrengthSkill);
        StatusEffectHelper.RemoveStatusEffectsWithTag(player, n"DarkFutureStrengthSkillCarryWeightPenalty");
        DFLogNoSystem(debugEnabled, player, "    Solo Skill: " + ToString(newLevel));

        let strengthSkillLevel5NewBonus: Int32;
        let strengthSkillLevel25NewBonus: Int32;

        let reducedCarryWeightSettingValue: DFReducedCarryWeightAmount = DFSettings.Get().reducedCarryWeight;
        if Equals(reducedCarryWeightSettingValue, DFReducedCarryWeightAmount.Full) {
            strengthSkillLevel5NewBonus = 20;
            strengthSkillLevel25NewBonus = 30;
            if newLevel >= 25 {
                StatusEffectHelper.ApplyStatusEffect(player, t"DarkFutureStatusEffect.StrengthSkillPenaltyFull25");

            } else if newLevel >= 5 {
                StatusEffectHelper.ApplyStatusEffect(player, t"DarkFutureStatusEffect.StrengthSkillPenaltyFull5");
            }

        } else if Equals(reducedCarryWeightSettingValue, DFReducedCarryWeightAmount.Half) {
            strengthSkillLevel5NewBonus = 25;
            strengthSkillLevel25NewBonus = 50;
            if newLevel >= 25 {
                StatusEffectHelper.ApplyStatusEffect(player, t"DarkFutureStatusEffect.StrengthSkillPenaltyHalf25");

            } else if newLevel >= 5 {
                StatusEffectHelper.ApplyStatusEffect(player, t"DarkFutureStatusEffect.StrengthSkillPenaltyHalf5");
            }

        } else if Equals(reducedCarryWeightSettingValue, DFReducedCarryWeightAmount.Off) {
            strengthSkillLevel5NewBonus = 50;
            strengthSkillLevel25NewBonus = 100;
        }

        // Update the descriptions in the Skill Proficiencies UI
        TweakDBManager.SetFlat(t"Proficiencies.StrengthSkill_inline1.intValues", [strengthSkillLevel5NewBonus]);
        TweakDBManager.SetFlat(t"Proficiencies.StrengthSkill_inline7.intValues", [strengthSkillLevel25NewBonus]);
        TweakDBManager.UpdateRecord(t"Proficiencies.StrengthSkill_inline1");
        TweakDBManager.UpdateRecord(t"Proficiencies.StrengthSkill_inline7");
    }
}

// -----------------------------------------------------------------------------
// DFCodex
// -----------------------------------------------------------------------------
//
// - Keeps tutorial entries and their descriptions in sync with Dark Future settings.
//

module DarkFuture.Main

import DarkFuture.Logging.*
import DarkFuture.Settings.*

//#if feature:conditions_base
import DarkFuture.Conditions.DFConditionSystemBase
//#endif feature:conditions_base

public abstract class DFCodex {
    public static func UpdateEntries() -> Void {
        //DFProfile();
        let journal: ref<JournalManager> = GameInstance.GetJournalManager(GetGameInstance());
        let settings: ref<DFSettings> = DFSettings.Get();

        // Activate the always-on entries before their descriptions.
        let entries: array<String>;

        //#if feature:basic_needs
        ArrayPush(entries, "codex/tutorials/playercharacter/basic_needs");
        //#endif feature:basic_needs

        //#if feature:nerve
        ArrayPush(entries, "codex/tutorials/playercharacter/nerve");
        //#else
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/nerve", false);
        //#endif feature:nerve

        //#if feature:vehicle_sleep
        ArrayPush(entries, "codex/tutorials/playercharacter/sleeping_in_vehicles");
        //#endif feature:vehicle_sleep

        for path in entries {
            journal.ChangeEntryState(path, "gameJournalCodexEntry", gameJournalEntryState.Active, JournalNotifyOption.Notify);
        }
        for path in entries {
            journal.ChangeEntryState(path + "/desc", "gameJournalCodexDescription", gameJournalEntryState.Active, JournalNotifyOption.Notify);
        }

        //#if feature:addictions
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/addiction", settings.addictionEnabled);
        //#else
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/addiction", false);
        //#endif feature:addictions

        //#if feature:conditions_base
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/conditions", DFConditionSystemBase.ShouldShowConditionsOverview(settings));
        //#else
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/conditions", false);
        //#endif feature:conditions_base

        //#if feature:injury
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/injury", settings.injuryConditionEnabled);
        //#else
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/injury", false);
        //#endif feature:injury

        //#if feature:humanity_loss
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/humanity_loss", settings.humanityLossConditionEnabled);
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/cyberpsychosis", settings.humanityLossConditionEnabled && settings.humanityLossCyberpsychosisEnabled);
        //#else
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/humanity_loss", false);
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/cyberpsychosis", false);
        //#endif feature:humanity_loss

        //#if feature:biocorruption
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/biocorruption", settings.biocorruptionConditionEnabled);
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/biocorruption_crash", settings.biocorruptionConditionEnabled);
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/biocorruption_restless", settings.biocorruptionConditionEnabled);
        //#else
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/biocorruption", false);
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/biocorruption_crash", false);
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/biocorruption_restless", false);
        //#endif feature:biocorruption

        //#if feature:fast_travel
        let travel: DFFastTravelSetting = settings.fastTravelSettingV2;
        let enabled: Bool = Equals(travel, DFFastTravelSetting.Enabled);
        let metroOnly: Bool = Equals(travel, DFFastTravelSetting.DisabledAllowMetro);
        if enabled || metroOnly || Equals(travel, DFFastTravelSetting.Disabled) {
            DFCodex.SetEntry(journal, "codex/tutorials/exploration/fasttravel", enabled, "/fasttravel_desc");
            DFCodex.SetEntry(journal, "codex/tutorials/exploration/fasttravel_metrogatesonly", metroOnly);
        }
        //#endif feature:fast_travel
    }

    private static func SetEntry(journal: ref<JournalManager>, path: String, enabled: Bool, opt descriptionSuffix: String) -> Void {
        //DFProfile();
        let state: gameJournalEntryState = enabled ? gameJournalEntryState.Active : gameJournalEntryState.Inactive;
        let suffix: String = Equals(descriptionSuffix, "") ? "/desc" : descriptionSuffix;
        journal.ChangeEntryState(path, "gameJournalCodexEntry", state, JournalNotifyOption.Notify);
        journal.ChangeEntryState(path + suffix, "gameJournalCodexDescription", state, JournalNotifyOption.Notify);
    }
}

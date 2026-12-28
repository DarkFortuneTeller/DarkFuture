// -----------------------------------------------------------------------------
// DFCodex
// -----------------------------------------------------------------------------
//
// - Keeps tutorial entries and their descriptions in sync with Dark Future settings.
//

module DarkFuture.Main

import DarkFuture.Logging.*
import DarkFuture.Settings.*

//#IF FEATURE:CONDITIONS_BASE
import DarkFuture.Conditions.DFConditionSystemBase
//#ENDIF FEATURE:CONDITIONS_BASE

public abstract class DFCodex {
    public static func UpdateEntries() -> Void {
        //DFProfile();
        let journal: ref<JournalManager> = GameInstance.GetJournalManager(GetGameInstance());
        let settings: ref<DFSettings> = DFSettings.Get();

        // Activate the always-on entries before their descriptions.
        let entries: array<String>;

        //#IF FEATURE:BASIC_NEEDS
        ArrayPush(entries, "codex/tutorials/playercharacter/basic_needs");
        //#ENDIF FEATURE:BASIC_NEEDS

        //#IF FEATURE:NERVE
        ArrayPush(entries, "codex/tutorials/playercharacter/nerve");
        //#ELSE
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/nerve", false);
        //#ENDIF FEATURE:NERVE

        //#IF FEATURE:VEHICLE_SLEEP
        ArrayPush(entries, "codex/tutorials/playercharacter/sleeping_in_vehicles");
        //#ENDIF FEATURE:VEHICLE_SLEEP

        for path in entries {
            journal.ChangeEntryState(path, "gameJournalCodexEntry", gameJournalEntryState.Active, JournalNotifyOption.Notify);
        }
        for path in entries {
            journal.ChangeEntryState(path + "/desc", "gameJournalCodexDescription", gameJournalEntryState.Active, JournalNotifyOption.Notify);
        }

        //#IF FEATURE:ADDICTIONS
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/addiction", settings.addictionEnabled);
        //#ELSE
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/addiction", false);
        //#ENDIF FEATURE:ADDICTIONS

        //#IF FEATURE:CONDITIONS_BASE
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/conditions", DFConditionSystemBase.ShouldShowConditionsOverview(settings));
        //#ELSE
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/conditions", false);
        //#ENDIF FEATURE:CONDITIONS_BASE

        //#IF FEATURE:INJURY
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/injury", settings.injuryConditionEnabled);
        //#ELSE
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/injury", false);
        //#ENDIF FEATURE:INJURY

        //#IF FEATURE:HUMANITY_LOSS
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/humanity_loss", settings.humanityLossConditionEnabled);
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/cyberpsychosis", settings.humanityLossConditionEnabled && settings.humanityLossCyberpsychosisEnabled);
        //#ELSE
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/humanity_loss", false);
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/cyberpsychosis", false);
        //#ENDIF FEATURE:HUMANITY_LOSS

        //#IF FEATURE:BIOCORRUPTION
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/biocorruption", settings.biocorruptionConditionEnabled);
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/biocorruption_crash", settings.biocorruptionConditionEnabled);
        DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/biocorruption_restless", settings.biocorruptionConditionEnabled);
        //#ELSE
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/biocorruption", false);
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/biocorruption_crash", false);
        //DFCodex.SetEntry(journal, "codex/tutorials/playercharacter/biocorruption_restless", false);
        //#ENDIF FEATURE:BIOCORRUPTION

        //#IF FEATURE:FAST_TRAVEL
        let travel: DFFastTravelSetting = settings.fastTravelSettingV2;
        let enabled: Bool = Equals(travel, DFFastTravelSetting.Enabled);
        let metroOnly: Bool = Equals(travel, DFFastTravelSetting.DisabledAllowMetro);
        if enabled || metroOnly || Equals(travel, DFFastTravelSetting.Disabled) {
            DFCodex.SetEntry(journal, "codex/tutorials/exploration/fasttravel", enabled, "/fasttravel_desc");
            DFCodex.SetEntry(journal, "codex/tutorials/exploration/fasttravel_metrogatesonly", metroOnly);
        }
        //#ENDIF FEATURE:FAST_TRAVEL
    }

    private static func SetEntry(journal: ref<JournalManager>, path: String, enabled: Bool, opt descriptionSuffix: String) -> Void {
        //DFProfile();
        let state: gameJournalEntryState = enabled ? gameJournalEntryState.Active : gameJournalEntryState.Inactive;
        let suffix: String = Equals(descriptionSuffix, "") ? "/desc" : descriptionSuffix;
        journal.ChangeEntryState(path, "gameJournalCodexEntry", state, JournalNotifyOption.Notify);
        journal.ChangeEntryState(path + suffix, "gameJournalCodexDescription", state, JournalNotifyOption.Notify);
    }
}

// -----------------------------------------------------------------------------
// DFLogging
// -----------------------------------------------------------------------------
//
// - Helper function for logging.
//

module DarkFuture.Logging

import DarkFuture.System.DFSystem

public enum DFLogLevel {
    Debug = 0,
    Warning = 1,
    Error = 2
}

public func DFSystemlessDebugEnabled() -> Bool {
    return false;
}

// =====================================
// Dark Future Function Profiling Toggle
// =====================================
public func IsDarkFutureProfilingEnabled() -> Bool { return false; }

public func DFProfile() -> Void {
    //#IF ENV:REDSCRIPT
    if IsDarkFutureProfilingEnabled() {
        let entries: array<StackTraceEntry> = GetStackTrace(1, true);
        let entry: StackTraceEntry = entries[0];
        let trace: String = "";

        if IsDefined(entry.object) {
            trace = s"[CLASS:\(entry.class)][FUNC:\(entry.function)]";
        } else {
            trace = s"[FUNC:\(entry.function)]";
        }
        //FTLog("[DarkFuture][Profile] " + trace);
    }
    //#ENDIF ENV:REDSCRIPT
}

public func DFLog(class: ref<DFSystem>, message: String, opt level: DFLogLevel) -> Void {
    //#IF ENV:REDSCRIPT
    if class.IsDebugEnabled() {
        let entries: array<StackTraceEntry> = GetStackTrace(1, true);
        let entry: StackTraceEntry = entries[0];
        let trace: String = "";

        if IsDefined(entry.object) {
            trace = s"[\(entry.class)][\(entry.function)]";
        } else {
            trace = s"[\(entry.function)]";
        }

        switch level {
            case DFLogLevel.Warning:
                //LogChannelWarning(n"DEBUG", "[DarkFuture]$WARN$ " + trace + ": " + message);
                break;
            case DFLogLevel.Error:
                //LogChannelError(n"DEBUG", "[DarkFuture]!ERR~! " + trace + ": " + message);
                break;
            default:
                //LogChannel(n"DEBUG", "[DarkFuture]#INFO# " + trace + ": " + message);
                break;
        }
    }
    //#ENDIF ENV:REDSCRIPT
}

public func DFLogNoSystem(enabled: Bool, const class: ref<IScriptable>, message: String, opt level: DFLogLevel) -> Void {
    //#IF ENV:REDSCRIPT
    if enabled {
        let entries: array<StackTraceEntry> = GetStackTrace(1, true);
        let entry: StackTraceEntry = entries[0];
        let trace: String = "";

        if IsDefined(entry.object) {
            trace = s"[\(entry.class)][\(entry.function)]";
        } else {
            trace = s"[\(entry.function)]";
        }

        switch level {
            case DFLogLevel.Warning:
                //LogChannelWarning(n"DEBUG", "[DarkFuture]$WARN$ " + trace + ": " + message);
                break;
            case DFLogLevel.Error:
                //LogChannelError(n"DEBUG", "[DarkFuture]!ERR~! " + trace + ": " + message);
                break;
            default:
                //LogChannel(n"DEBUG", "[DarkFuture]#INFO# " + trace + ": " + message);
                break;
        }
    }
    //#ENDIF ENV:REDSCRIPT
}

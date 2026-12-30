import AppKit
import SwiftUI
import Combine
import CoreAudio
import CoreBluetooth
import IOBluetooth
import IOKit
import IOKit.ps
import CoreWLAN
import CoreLocation
import EventKit
import UniformTypeIdentifiers
import ApplicationServices   // Accessibility API (AXUIElement) for quake window control
import QuartzCore            // CADisplayLink — vsync-synced panel animation


// MARK: - Bootstrap

#if DEBUG
MainActor.assumeIsolated { _severaBuildSelfCheck() }   // -DDEBUG builds (make dev / make check) assert the usage→project grouping first
_spotifyLinkSelfCheck()                                  // and the Music tab's pasted-link parser
_cleanCommandSelfCheck()                                 // and the clipboard command cleaner
_parseAmountSelfCheck()                                  // and the Currency tab's amount parser
_hoursSummarySelfCheck()                                 // and the Hours TL;DR's reply reading and table
_updateVersionSelfCheck()                                // and the release version comparison
_pomodoroSelfCheck()                                     // and the pomodoro's phase switching
#endif

// Self-check / scripting: `Kajo --clean-url <url>` prints the cleaned URL and exits.
if let i = CommandLine.arguments.firstIndex(of: "--clean-url"), i + 1 < CommandLine.arguments.count {
    print(cleanedURL(CommandLine.arguments[i + 1]) ?? CommandLine.arguments[i + 1])
    exit(0)
}

// `Kajo --clean-cmd <text>` prints one press of the command cleaner (run it again on the output for the next step).
if let i = CommandLine.arguments.firstIndex(of: "--clean-cmd"), i + 1 < CommandLine.arguments.count {
    print(cleanedCommand(CommandLine.arguments[i + 1])?.text ?? CommandLine.arguments[i + 1])
    exit(0)
}

// Same binary, second bundle: "Kajo Viewer.app" (Makefile `viewer`) is a plain document viewer, see Scratch.swift.
if Bundle.main.bundleIdentifier == "fi.mangusti.kajo.viewer" { runViewerApp() }

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()

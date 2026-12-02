import Foundation
import Testing
@testable import AmikaCore

// The companion web app (amika-watch-bridge/web, docs/COMPANION_APP.md) shows the same texts, colours and looks as the
// apps and follows the same hourly rules. It does not keep a second copy: this test writes them from AmikaCore into
// amika-watch-bridge/web/src/generated/core.json (bundled in the app) and core-cases.json (worked examples the web unit
// tests replay through the TypeScript port of TimeText, QuietHours and HourlyPolicy), and fails when the committed file differs from what AmikaCore says
// now. After changing AmikaCore: `UPDATE_WEB_CORE=1 swift test --filter CompanionWebExport`, then rebuild the web app.
@Suite struct CompanionWebExportTests {
    static let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("amika-watch-bridge/web/src/generated")

    func paletteJSON(_ p: Palette) -> [String: Any] {
        ["background": p.background.hex, "surface": p.surface.hex, "text": p.text.hex, "text_secondary": p.textSecondary.hex,
         "accent_text": p.accentText.hex, "accent_fill": p.accentFill.hex, "on_accent": p.onAccent.hex, "danger": p.danger.hex,
         "warning": p.warning.hex, "success": p.success.hex, "chip_tint_alpha": p.chipTintAlpha]
    }

    func export() -> [String: Any] {
        var states: [String: Any] = [:]
        for state in PetState.allCases {
            let look = PetLook.of(state)
            states[state.rawValue] = [
                "eyes": look.eyes.rawValue, "mouth": look.mouth.rawValue, "extra": look.extra.rawValue, "blush": look.blush,
                "head_tilt": look.headTilt, "label": state.spokenLabel,
            ] as [String: Any]
        }
        var errors: [String: Any] = [:]
        for failure in [AmikaFailure.bridgeDown, .openAmikaDown, .iPhoneWiFiOff, .micDenied, .speechToTextFailed, .textToSpeechFailed,
                        .bridgeAuthFailed, .pcAsleep, .replyTimeout, .gmailAuthExpired, .outlookAuthExpired, .noAudioReceived] {
            let row = ErrorMatrix.row(failure)
            errors[String(describing: failure)] = [
                "text": row.phoneText ?? row.watchText ?? "", "button": (row.phoneButton ?? row.watchButton) as Any? ?? NSNull(),
            ] as [String: Any]
        }

        // Hourly: what she says and whether she speaks, for the Bridge's /settings keys.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        func date(_ hour: Int, _ minute: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: hour, minute: minute))!
        }
        var spoken: [[String: Any]] = []
        for (h, m) in [(0, 0), (0, 5), (1, 0), (9, 0), (11, 59), (12, 0), (12, 30), (13, 0), (15, 0), (23, 0), (23, 45)] {
            spoken.append(["hour": h, "minute": m, "twelve": TimeText.spoken(date(h, m), calendar: calendar, clock: .twelve),
                           "twenty_four": TimeText.spoken(date(h, m), calendar: calendar, clock: .twentyFour)])
        }
        let settingsCases: [[String: Any]] = [
            [:],
            ["hourly_enabled": false],
            ["hourly_digest_enabled": false],
            ["hourly_enabled": false, "hourly_digest_enabled": false],
            ["voice_enabled": false],
            ["haptics_only": true],
            ["quiet_hours_enabled": false],
            ["quiet_start": "22:30", "quiet_end": "06:15"],
            ["quiet_start": "13:00", "quiet_end": "16:00"],
            ["quiet_start": "08:00", "quiet_end": "08:00"],
            ["quiet_start": "nonsense", "quiet_end": "25:00"],
        ]
        var hourly: [[String: Any]] = []
        for dictionary in settingsCases {
            let settings = AmikaSettings(wc: dictionary)
            for (h, m) in [(0, 0), (6, 0), (6, 15), (7, 0), (8, 0), (13, 0), (15, 0), (16, 0), (22, 0), (22, 30), (23, 0)] {
                for (summary, needs) in [("You have 2 that need you: Sarah about dinner.", 2), ("", 0)] {
                    let action = HourlyPolicy.decide(at: date(h, m), calendar: calendar, settings: settings, mute: nil,
                                                     conditions: DeviceConditions(), needsReply: needs)
                    let line = TimeText.hourlyAnnouncement(at: date(h, m), calendar: calendar, clock: .twelve,
                                                           includeTime: settings.hourlyTimeVoice,
                                                           digestSummary: settings.hourlyDigest ? summary : nil)
                    hourly.append(["settings": dictionary, "hour": h, "minute": m, "summary": summary, "needs_reply": needs,
                                   "speak": action.speak, "reason": action.reason, "line": line,
                                   "quiet": settings.quietHours.contains(date(h, m), calendar: calendar)])
                }
            }
        }
        var greetings: [String] = []
        for hour in 0..<24 { greetings.append(HomeGreeting.text(hour: hour)) }

        return [
            "note": "Generated from AmikaCore by CompanionWebExportTests. Do not edit.",
            "pet_states": states,
            "pet_palette": [
                "pink": PetPalette.pink, "hair": PetPalette.hair, "hair_shade": PetPalette.hairShade, "skin": PetPalette.skin,
                "eye": PetPalette.eye, "iris": PetPalette.iris, "eye_shine": PetPalette.eyeShine, "blush": PetPalette.blush,
                "blossom": PetPalette.blossom, "blossom_center": PetPalette.blossomCenter, "ribbon": PetPalette.ribbon,
                "collar_red": PetPalette.collarRed, "collar_white": PetPalette.collarWhite, "accent_glow": PetPalette.accentGlow,
                "gear": PetPalette.gear, "sparkle": PetPalette.sparkle,
            ],
            "palettes": ["light": paletteJSON(AmikaPalette.phone(.pink, .light)), "dark": paletteJSON(AmikaPalette.phone(.pink, .dark))],
            "stage_glow_alpha": Palette.stageGlowAlpha,
            "spacing": ["xxs": AmikaSpacing.xxs, "xs": AmikaSpacing.xs, "s": AmikaSpacing.s, "m": AmikaSpacing.m, "l": AmikaSpacing.l,
                        "xl": AmikaSpacing.xl, "xxl": AmikaSpacing.xxl, "min_tap": AmikaSpacing.minTap],
            "errors": errors,
            "delete_all": ["confirmation": DeleteAll.confirmation, "confirm_word": DeleteAll.confirmWord,
                           "force_button": DeleteAll.forceButton, "force_warning": DeleteAll.forceWarning],
            "greetings": greetings,
            "outcome_window_s": PetState.outcomeWindow,
            "cases": ["spoken_time": spoken, "hourly": hourly],
        ]
    }

    @Test func webCoreMatchesAmikaCore() throws {
        var core = export()
        let cases: [String: Any] = ["note": core["note"] as Any, "cases": core.removeValue(forKey: "cases") as Any]
        for (name, value) in [("core.json", core), ("core-cases.json", cases)] {
            let file = Self.folder.appendingPathComponent(name)
            let data = try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes])
            if ProcessInfo.processInfo.environment["UPDATE_WEB_CORE"] == "1" {
                try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
                try (String(decoding: data, as: UTF8.self) + "\n").write(to: file, atomically: true, encoding: .utf8)
            }
            let committed = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? NSDictionary
            let current = try JSONSerialization.jsonObject(with: data) as? NSDictionary
            #expect(committed != nil && committed == current,
                    "amika-watch-bridge/web/src/generated/\(name) is out of date: run UPDATE_WEB_CORE=1 swift test --filter CompanionWebExport and rebuild the web app")
        }
    }

    /// The palettes the web app uses pass the same contrast proof as the apps (4.5:1 for text).
    @Test func webPalettesPassContrast() {
        for scheme in Scheme.allCases {
            for pair in AmikaPalette.phone(.pink, scheme).contrastPairs {
                #expect(Contrast.ratio(pair.text, pair.background) >= 4.5, "\(scheme) \(pair.name)")
            }
        }
    }
}

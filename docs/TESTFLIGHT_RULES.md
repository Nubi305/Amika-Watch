# What App Store Connect checks at upload, and what is checked here without an account

No paid Apple Developer account exists yet, so no build has been uploaded. This page lists each rule App Store Connect
applies to an uploaded build, its source, and how this repository checks it offline: `testflight_preflight.py` reads
the repository, `check_ipa.py` and `appstore_check.py` (with `macho_scan.py`) read the built `.ipa`. The TestFlight
workflow's **rehearsal** job runs all three on an archive made as for the App Store with signing off, on macOS, with
no secret; `ipa.yml` runs `appstore_check.py` on every free build too (it reports there, and never stops that build).

**On a real archive:** TestFlight run 47630574319 (rehearsal job, macos-26, commit 5e5a0e6, no secret) archived the
app as for the App Store with signing off; check_ipa and appstore_check passed every offline rule. It saw the
required-reason APIs below in all four bundles it had then (DiskSpace in the iPhone app only), found each one declared in that
bundle's manifest, and found none in llama.framework. The upload itself: not measured.

Read 2026-12-06. Apple's documentation pages are drawn by JavaScript; they were read through their JSON form
(developer.apple.com/tutorials/data/documentation/<path>.json). Apple publishes no list of ITMS error codes: a code
named below without an Apple page comes from Apple's developer forums and is marked "(forums)".

## The rules

| Rule | Source | Checked by | Status |
|---|---|---|---|
| **Privacy manifest**: a bundle whose code uses a required-reason API (file timestamps, system boot time, disk space, active keyboards, UserDefaults) declares it with one of Apple's reasons, or the upload is refused (ITMS-91053, forums); every bundle that holds an executable needs its own, at its root | developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api; …/adding-a-privacy-manifest-to-your-app-or-third-party-sdk | preflight (`Config/Privacy/<target>/PrivacyInfo.xcprivacy` exists, well formed, copied by project.yml); appstore_check `manifest` (each built binary's symbols and names against its bundle's manifest) | fixed (ea43737): there was none; passed on run 47630574319 |
| **Manifest well formed**: unknown keys or values are refused (ITMS-91056, forums) | adding-a-privacy-manifest page | appstore_check `manifest` | fixed (ea43737); passed on run 47630574319 |
| **Purpose string** for each protected API the binaries reference, not blank, under 4,000 bytes (ITMS-90683); APIs referenced only by a framework count too | developer.apple.com/documentation/uikit/requesting-access-to-protected-resources; …/bundleresources/protected-resources | preflight (HealthKit); appstore_check `purpose` (Objective-C classes the binaries import, Swift symbols, selectors) | passed: every API used has its string (below); passed on run 47630574319 |
| **App icon**: an asset-catalog icon, CFBundleIconName in the built Info.plist (ITMS-90713, forums); no alpha or transparency (ITMS-90717, forums); a single 1024 x 1024 source serves iOS and watchOS | developer.apple.com/documentation/xcode/configuring-your-app-icon | preflight (the PNG); check_ipa (the built key) | passed: IPA runs 47601673607 and 47624692769 |
| **Watch app**: WKCompanionAppBundleIdentifier is the iPhone app's bundle ID; the Watch app's and each extension's ID start with the parent's ID and a dot | …/wkcompanionappbundleidentifier; Xcode help (search result) and forums | check_ipa | passed in real builds (the runs above) |
| **Versions**: CFBundleShortVersionString and CFBundleVersion are up to three period-separated integers, at most 18 characters; each extension and the Watch app carry the iPhone app's two numbers (ITMS-90473, forums); a build number rises with each upload of a version | …/cfbundleshortversionstring; …/cfbundleversion; TN2420 | appstore_check `version`; the rising number: testflight.yml uses the run number, App Store Connect's own record is not checkable without an account | passed on run 47630574319 |
| **Launch screen** in the iPhone app | Apple's upload error (forums) | appstore_check `launch` | passed on run 47630574319 |
| **Frameworks** only at `<app>/Frameworks`, none in an extension, no loose .dylib | developer.apple.com/documentation/bundleresources/placing-content-in-a-bundle | appstore_check `frameworks` | passed on run 47630574319 |
| **Framework Info.plist** has its identifier, executable, both version keys and MinimumOSVersion (ITMS-90360, forums) | forums | appstore_check `frameworks` | passed: llama.framework b13004's own Info.plist has all five (MinimumOSVersion 16.4) |
| **No simulator slice** in anything shipped (ITMS-90087, forums) | forums and third-party SDK guides | appstore_check `slices` (every executable's architectures and platform) | passed: llama.framework's ios-arm64 slice is arm64, platform iOS; the simulator slice fetch_llama_xcframework.sh builds is a separate slice of the XCFramework that Xcode never embeds in a device build ; passed on run 47630574319 |
| **Xcode 26 and the iOS 26 / watchOS 26 SDK** for every upload since 2026-04-28; iOS target 13 or later since 2026-09-09 | developer.apple.com/news/upcoming-requirements; …/help/app-store-connect/manage-builds/upload-builds | appstore_check `sdk` (DTXcode, DTSDKName, MinimumOSVersion) | passed on run 47630574319 (deployment targets iOS 26.0, watchOS 26.0) |
| **Export compliance**: without ITSAppUsesNonExemptEncryption each build shows "Missing Compliance" until it is answered; the system's own encryption (HTTPS through URLSession) is "typically" exempt | …/itsappusesnonexemptencryption; …/app-build-statuses; …/security/complying-with-encryption-export-regulations | preflight and appstore_check (a note) | not set on purpose: the account holder declares it (TESTFLIGHT_DAY.md, step 9) |
| **Bundle ID held by the team, app record made**: bundle IDs are unique across all teams; one a free team registered stays with it (Apple states no way to move it; forums: only Apple Support has deleted one, case by case), so the paid team uses a new prefix | developer.apple.com/forums/thread/80294, /thread/80342, /thread/107350 (forums) | asc_check.py in the upload job, before the archive, with the API key (GET /v1/apps, /v1/bundleIds; registers nothing); the archive step names a held Watch, extension or App Group ID | not checkable without an account; the check fails early with words (TESTFLIGHT_DAY.md step 8) |
| **File types** the iPhone app exports and opens (UTExportedTypeDeclarations, CFBundleDocumentTypes): a unique reverse-DNS identifier of A–Z, a–z, 0–9, hyphens and periods, never starting public, dyn or com.apple; an exported type conforms to public.data or com.apple.package; no upload refusal for them stated | developer.apple.com/documentation/uniformtypeidentifiers/defining-file-and-data-types-for-your-app | preflight and appstore_check `doctypes` (notes only); see [File types](#file-types-keep-her-memory) | phone-memory f912e7bf: `app.amika.memory` passes the documented rules; not under the bundle prefix (not stated whether that matters) |
| **No BoringSSL or swift-crypto in a shipped bundle** (the project's own rule: the iPhone build uses only the system's CryptoKit, for export compliance) | AmikaCore/Package.swift (swift-crypto `.when(platforms: [.linux])`) | appstore_check `crypto` (a text search of every executable and bundle name; a note) | to read on the next IPA run that has the rule |
| **Signing**, the provisioning profiles' entitlements, the app record, build numbers already used | App Store Connect | none | not checkable without an account |

### Which required-reason APIs the code uses, and the reasons declared

The manifests are `Config/Privacy/<target>/PrivacyInfo.xcprivacy`, one for each of the five shipped bundles (the iPhone
app, the Watch app, the Watch faces, the widgets and the Share extension); project.yml copies each into its bundle.
AmikaCore is linked into all five and Shared into the first four (the Share extension takes only PetStore.swift and
AmikaLog.swift), so all five declare what they use. The Share extension (added after run 47630574319) is not yet read
on an archive: not measured.

| Category | Where in the code | Reason (Apple's words, shortened) | In |
|---|---|---|---|
| UserDefaults | settings across the app; the App Group store shared with the widgets (Shared/PetStore.swift) | CA92.1 this app only; 1C8F.1 the same App Group | all five |
| SystemBootTime | `ProcessInfo.systemUptime` for elapsed times (PhonePocket, PhoneDeviceDay, HoldToTalk, TurnVerdicts, MemoryStore) | 35F9.1 elapsed time between events in the app | all five |
| FileTimestamp | `modificationDate` of the art pack's staging folders in the app's own container (ArtPack.swift) | C617.1 files inside the app's container | all five |
| DiskSpace | `volumeAvailableCapacityForImportantUsage`: Setup shows the free space before her mind's download, and the storage check says when the iPhone is nearly full (PhoneSetup, PhoneResilience) | E174.1 room to write files; 85F4.1 shown to the user | the iPhone app |
| ActiveKeyboards | not used | | none |

**llama.framework** (llama.cpp b13004, the pinned release zip's ios-arm64 slice, read here with `macho_scan.py`): it
imports none of these APIs (it uses `clock_gettime`, not on Apple's list) and no protected API, so it needs no
manifest. It is not on Apple's list of SDKs that must ship a signed manifest (developer.apple.com/support/
third-party-SDK-requirements). A later llama.cpp pin must be read again; appstore_check does that on each archive.

Tracking is off, no tracking domains, no collected data types: Amika sends nothing to the project or to anyone else
(her data goes only to the user's own devices and own Bridge). The App Privacy answers in App Store Connect are the
account holder's to give.

### Protected APIs and their purpose strings

| API | Binary | Purpose string |
|---|---|---|
| Camera (AVCaptureDevice) | iPhone | NSCameraUsageDescription |
| Microphone (AVAudioApplication.requestRecordPermission) | iPhone, Watch | NSMicrophoneUsageDescription in both |
| Speech recognition (SFSpeechRecognizer, SpeechAnalyzer) | iPhone | NSSpeechRecognitionUsageDescription |
| Location (CLLocationManager) | iPhone | NSLocationWhenInUseUsageDescription |
| Calendars (EKEventStore) | iPhone | NSCalendarsFullAccessUsageDescription |
| Face ID (LAContext) | iPhone | NSFaceIDUsageDescription |
| Local network (NWBrowser, Bonjour) | iPhone | NSLocalNetworkUsageDescription, NSBonjourServices |
| AlarmKit | iPhone | NSAlarmKitUsageDescription |
| HealthKit (HKHealthStore) | Watch (heart rate, steps, energy, workouts, sleep); iPhone (sleep, steps, heart rate when asked: PhoneHealth.swift) | NSHealthShareUsageDescription and NSHealthUpdateUsageDescription in both |

Nothing was missing. Two strings were short ("Amika needs mic to hear you", "Amika needs local network to find your PC
Bridge"); App Review, not the upload, judges whether a string explains enough. store-ready step 1 rewrote them, and
the two health-write strings, to say what, when and where it stays; `lint_plists.py` now fails any purpose string
under 70 characters or without a "when" clause.

## Export compliance (ITSAppUsesNonExemptEncryption)

Amika's encryption, today and with "Keep her memory" (D-427): HTTPS through URLSession, and Apple's CryptoKit
(AES-256-GCM, a key from PBKDF2) sealing the user's own memory file. No other crypto library, nothing proprietary.

- **What Apple says is exempt:** "Typically, the use of encryption that's built into the operating system—for
  example, when your app makes HTTPS connections using URLSession—is exempt from export documentation upload
  requirements, whereas the use of proprietary encryption is not." (developer.apple.com/documentation/security/
  complying-with-encryption-export-regulations). App Store Connect's table: an app whose encryption is "limited to
  that within the Apple operating system" needs no documentation in App Store Connect (developer.apple.com/help/
  app-store-connect/reference/app-information/export-compliance-documentation-for-encryption; read as a summary).
- **CryptoKit:** no Apple page read names CryptoKit, PBKDF2 or data at rest. That CryptoKit counts as "within the
  Apple operating system" is the plain reading (it is a system framework), **not stated by Apple**.
- **The key:** "Set the value for this key to NO … to indicate that your app—including any third-party libraries
  you link against—either uses no encryption, or only uses encryption that's exempt"; without it App Store Connect
  "walks you through an export compliance questionnaire every time you upload a new version"
  (…/information-property-list/itsappusesnonexemptencryption). So once the account holder has decided "exempt",
  `ITSAppUsesNonExemptEncryption = NO` in AmikaPhone/Info.plist ends the question on each upload. **Not set yet**:
  the determination is theirs.
- **The yearly report:** "If your app uses exempt forms of encryption, you might alternatively be required to
  submit a year-end self-classification report to the U.S. government" (the complying page). Whether it applies to
  OS-only encryption is a US export rule (BIS, the annual self-classification report), not answered on Apple's pages.
- **A file the app seals with a passphrase** ("Keep her memory"): Apple's pages read say nothing about encryption
  of the user's own data, at rest or with a passphrase: **not stated**. They sort by *where* the encryption comes
  from (built into the operating system, or proprietary), not by what it protects. One detail to settle before the
  answer: phone-memory's `CryptoMemorySealer` (f912e7bf) computes PBKDF2 in the app's own code, as a loop over
  CryptoKit's HMAC (RFC 8018), so the passphrase-to-key step is not a system call; AES-GCM, HKDF and HMAC are
  CryptoKit's. Whether a key derivation written in the app on system primitives is still "limited to that within
  the Apple operating system": **not stated**. The system does ship PBKDF2 (CommonCrypto's
  `CCKeyDerivationPBKDF`); using it on Apple platforms would leave no crypto of the app's own on the phone.
- **Who decides:** "it's your responsibility to review the Export Administration Regulation to determine whether
  your app's use of encryption requires a formal classification" (…/overview-of-export-compliance; read as a
  summary). **Only the account holder can confirm** the answer, the key and the report; nothing here is legal advice.

## File types (Keep her memory)

phone-memory's build (f912e7bf) declares `app.amika.memory` (`.amikamemory`, conforms to public.data) as an exported
type, a document type that opens it (Viewer, Owner) and `LSSupportsOpeningDocumentsInPlace` false. What Apple states
(developer.apple.com/documentation/uniformtypeidentifiers/defining-file-and-data-types-for-your-app):

- "Define an exported type when your app is the canonical source" of the type; "The identifiers you create for your
  app need to be unique." "To ensure uniqueness, start by using a reverse DNS format that begins with
  `com.companyName`." Characters: A–Z, a–z, 0–9, hyphens and periods. "Don't use `public`, `dyn`, or `com.apple` as
  the prefix." An exported type conforms to public.data or com.apple.package.
- **Not under the bundle prefix:** `app.amika.memory` does not start with `AMIKA_BUNDLE_PREFIX`. Apple's page asks
  for a unique reverse-DNS identifier; that it must match the bundle ID, or a domain the team owns: **not stated**.
  `amika.app` is a domain the project does not hold (not checked who does); if another app exported the same
  identifier, which one iOS picks: not stated. A type under the prefix (`<prefix>.memory`) changes with each
  prefix, so files from the free build would carry another type than the TestFlight build's: keeping one fixed
  identifier is the reason to stay off the prefix. Nothing here says the upload is refused either way.
- **Review:** no upload error (ITMS) or App Review guideline about file-type declarations, the document picker or
  `LSSupportsOpeningDocumentsInPlace` was found; they need no purpose string and no privacy-manifest entry (the
  picker gives the app only the file the user picks). **Not stated** is the honest status, not "allowed".
- **Privacy manifest:** the build reads the picked file's size (`fileSizeKey`), not its dates; size is not one of
  the FileTimestamp APIs listed, so no new reason (the manifest's C617.1 covers only the app's own container). If it
  ever reads a picked file's dates, FileTimestamp's 3B52.1 (files the user granted access to, as through a document
  picker) is the reason to add.

## Entitlements: what a paid team gets, by Apple's pages

| Entitlement | Target | How a paid team gets it | Free Apple ID |
|---|---|---|---|
| `com.apple.developer.healthkit` | iPhone, Watch | the HealthKit capability (Xcode, or automatic signing) | yes (supported-capabilities table) |
| `com.apple.developer.healthkit.access` | iPhone, Watch | HealthKit capability and its checkboxes; no request form | as HealthKit |
| `com.apple.developer.healthkit.background-delivery` | Watch | Apple's page does not say; most likely the HealthKit capability's checkbox: **not confirmed** | not confirmed |
| `com.apple.security.application-groups` | all five | the App Groups capability, the group ID registered (automatic signing registers it); group names are unique across Apple, so whether a paid team can register `group.com.amika26698.amikawatch` after a free team did is **not measured** | yes |
| `com.apple.developer.kernel.increased-memory-limit` | iPhone | no capability row and no request form on Apple's pages; not on the managed-capability list, so most likely self-serve: **not confirmed** | not listed (F-phone-07) |
| `com.apple.developer.kernel.extended-virtual-addressing` | not used | the capability in Xcode | no |
| background inference (`com.apple.developer.background-tasks.continued-processing.gpu`, F-phone-07) | not used today | the "Background GPU Access" capability; no approval needed, and background GPU is iPad-only today, per an Apple engineer in the forums: **not confirmed on an Apple page** | not listed |

None of these is on Apple's request-form ("managed capability") list as far as it was read. Whether each one signs
is **not measured** until a paid team's first archive.

## From a free install to TestFlight

- **Her data does not carry over.** An app's identity is its team ID and bundle ID together; iOS refuses an upgrade
  whose identity differs ("rejecting upgrade"), and the only way around it is a special entitlement Apple grants on
  request (TN2319; forums). So the free install has to be deleted before the TestFlight build installs, and deleting
  it removes its data. Keychain items under the old team's ID can't be read by the new team's app. TestFlight's exact
  behaviour: **not measured**.
- **Where her memory lives:** `Application Support/Memory/memory.sqlite3` in the iPhone app's own container
  (PhoneHerMind.swift), not in the App Group; the App Group holds only what the widgets show.
- **Export and import today:** none for her iPhone memory. Settings' **Export My Data** downloads the Mac Bridge's
  data (`GET /export`) and appears only when a Bridge offers it; `MemoryStore.importMacStore` (AmikaCore) can bring
  the Mac's memory file into an empty iPhone memory once, but no screen in the app calls it today.

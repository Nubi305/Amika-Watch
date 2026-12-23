# TestFlight day: from "I bought the account" to Amika on your iPhone and Watch

**Never installed the free build?** Skip everything about it: nothing to delete in step 11 and no memory to lose.

Everything here happens in a web browser and on the iPhone: no Mac, and no other computer if you don't have one.
Nothing has been uploaded yet (no account exists), so the upload's own steps are **not measured**; the workflow's
checks before signing pass on every build today.

**On the iPhone alone.** Steps 2 to 9 are on Apple's and GitHub's websites in Safari. Whether App Store Connect and
the developer website work at phone size, or need the desktop site: **not stated** on Apple's pages read for this
(Apple's page on the App Store Connect app for iPhone lists builds, testers and reviews, and says nothing about API
keys, identifiers or agreements). If a page is cut off or a button is missing, Safari's page menu (the **AA** or
page-settings button in the address bar) > **Request Desktop Website**, and zoom in: not measured on a phone.

**Before you start.** Use your own Apple Account (two-factor authentication on), not the spare one from the free
install. You type its password only on Apple's pages. The TestFlight app comes from another team than the free
install, and iOS won't put one over the other, so the free one is deleted in step 11 with what it keeps.

**Keep her memory first.** In the free Amika: Settings > Privacy & Data > **Export her memory…** saves her memory to
a file in Files, sealed with a passphrase you choose (write it down). In the TestFlight Amika (step 12), her setup
shows a **Bring her memory from a file** row while her memory there is still empty; later it is Settings > Privacy &
Data > **Bring her memory from a file…**. Either way, the same passphrase. Not measured on a phone.

1. **Wait for Apple's confirmation e-mail.** Apple: "If you haven't received a membership confirmation within 24
   hours of your purchase, contact us."
2. **Accept the agreement.** appstoreconnect.apple.com > **Business**: accept the newest agreement. App Store
   Connect won't create an app until it is accepted.
3. **Pick the app's ID.** developer.apple.com > Account > Certificates, IDs & Profiles > **Identifiers** > **+** >
   App IDs > App. Description: Amika. Bundle ID, Explicit: `<prefix>.amikawatch`, where `<prefix>` is new for this
   account, for example `com.amika` followed by digits you make up. Don't reuse `com.amika26698`: a free Apple ID that
   installed Amika holds it, and Apple states no way to move it. If Apple says the ID **is not available**, change
   the digits and try again. Tick **HealthKit**, **App Groups** and **Increased Memory Limit**, then Register. The other four IDs, made by automatic signing in step 8, are this one followed by
   `.watchkitapp`, `.watchkitapp.faces`, `.widgets` and `.share` (the Share to Amika extension); if Xcode asks for
   them by hand, register each the same way, with **App Groups** ticked, and for
   `.watchkitapp` also **HealthKit** (the Watch reads Health, with background delivery). The iPhone app also asks for more
memory for her mind (`increased-memory-limit`). The Identifiers page lists **Increased Memory Limit** among the
capabilities. App Store Connect's API has no type for it, so CI can't tick it for you. Uploads have signed and
gone up with this entitlement since 2026-12-17, so it never stops a build; ticking it makes sure the signed app keeps it. If the ID was registered
without it, open Identifiers > `<prefix>.amikawatch` > Capabilities, tick **Increased Memory Limit**, then Save. Each
upload checks the signed app for it and says in the run's summary whether it is there
([TESTFLIGHT_RULES.md](TESTFLIGHT_RULES.md)).
4. **Make the app record.** App Store Connect > **Apps** > **+** > **New App**: iOS, a name (App Store names are
   unique: if "Amika" is taken, add a word), language, the bundle ID from step 3, any SKU (e.g. AMIKA1), Full Access.
   The bundle ID can't change after the first upload.
5. **Make the API key.** App Store Connect > **Users and Access** > **Integrations** > App Store Connect API.
   The first time, click **Request Access**. Then **Team Keys** > **+**: a name (e.g. GitHub), Access **Admin**,
   Generate. **Download** the `.p8` file (Apple offers it once), and copy the **Key ID** and the **Issuer ID** shown
   on that page. On an iPhone, Safari saves it to **Files** (Downloads, unless you changed where Safari saves) as
   `AuthKey_` + the Key ID + `.p8`; keep it there until step 7. Where Safari puts downloads on this phone: check
   Downloads in Files; not measured on a phone.
6. **Find your Team ID.** developer.apple.com > Account > **Membership details** > Team ID (10 characters).
7. **Give them to GitHub.** github.com > the Amika repository > Settings > Secrets and variables > **Actions**.
   - **Secrets** tab > New repository secret, four times: `ASC_KEY_ID` (the Key ID), `ASC_ISSUER_ID` (the Issuer
     ID), `ASC_KEY_P8_BASE64` (all of the `.p8` file's text, from `-----BEGIN` to the end; its base64 works too),
     `AMIKA_TEAM_ID` (the Team ID).
   - **The `.p8` text on an iPhone** (none of these is measured on a phone; Apple's and GitHub's pages for it were
     not readable from here, so: **not stated**). The file is plain text, a few lines long.
     1. In **Files**, press and hold `AuthKey_….p8` > **Rename**, and change `.p8` to `.txt` (keep a copy if you
        like: press and hold > Duplicate first). Tap it: the text shows. Press and hold a word > **Select All** >
        **Copy**. In GitHub's **Secret** box: press and hold > **Paste**.
     2. If the text doesn't show or won't select: press and hold the file > **Share** > **Notes** (or any app that
        opens text), then Select All > Copy there and paste into GitHub. Delete that note afterwards: it is the key.
     3. Not this: Share > **Copy** copies the *file*, and a web page's text box may paste nothing or a file name.
     Whatever you paste, the workflow checks it before anything slow: if it isn't a key it stops in step 8 with
     `ASC_KEY_P8_BASE64 does not hold a private key`; paste it again. Afterwards, delete the `.p8`/`.txt` from Files
     (and Recently Deleted) once the upload worked: Apple offers it once, so a new key is the way back if it's lost.
   - **Variables** tab > New repository variable: `AMIKA_BUNDLE_PREFIX` = the prefix from step 3, without
     `.amikawatch`.
8. **Build and upload.** The build needs a release record first: `docs/releases/<build>.md` for exactly this code,
   with release-QA's SHIP ([releases/README.md](releases/README.md)). Without one the upload stops at `release-check`
   and says why; `mode` = `check` asks without building.
   Actions > **TestFlight** > Run workflow > Run. The checks and the archive took 15 minutes
   on the rehearsal run 47630574319; signing and the upload: not measured. What it prints when something is wrong:
   - `TestFlight is not set up (missing: …)`: a secret or the variable from step 7 is missing or misspelled.
   - `ASC_KEY_P8_BASE64 does not hold a private key`: the pasted text isn't the whole `.p8` (step 7, the `.p8` on
     an iPhone); replace the secret with the whole text and run the workflow again.
   - `blocker: …` (the preflight): something in the app would be refused; it names the file. Tell whoever keeps
     the project.
   - `App Store Connect refused the API key (401)`: a secret from step 7 is wrong; check all three key secrets.
   - `The API key may not read apps (403)`: the key isn't Admin; make a new one (step 5).
   - `… registered to this team but has no app record`: do step 4.
   - `No app record for … and the team doesn't hold that bundle ID`: steps 3 and 4 used another ID, or another
     team holds it; set `AMIKA_BUNDLE_PREFIX` to the prefix you registered (or a new one, then steps 3 and 4).
   - `problem: …` (appstore_check): a rule App Store Connect would refuse; it names the rule.
   - `Uploaded build N.`: done. Nothing is ever printed of the key.
9. **Answer the export question.** App Store Connect > Apps > Amika > **TestFlight**. When the build shows
   **Missing Compliance** (after processing; Apple doesn't say how long processing takes), click Manage and answer.
   Amika's only encryption is Apple's own (HTTPS, and CryptoKit for her memory file), which Apple calls "typically"
   exempt; the answer, and whether a yearly US self-classification report applies, are yours to decide
   ([TESTFLIGHT_RULES.md](TESTFLIGHT_RULES.md#export-compliance-itsappusesnonexemptencryption)). Once decided, ask
   for `ITSAppUsesNonExemptEncryption = NO` in the app, and later uploads stop asking.
10. **Add yourself as a tester.** TestFlight > Internal Testing > **+**: a group name, then add yourself (you are an
    App Store Connect user already). Up to 100 internal testers.
11. **Install on the iPhone.** The build is a 188.3 MB .ipa (IPA run 49594627242 on 2130e1a1, the hand-over
    build; about 217 MB unpacked, Watch app about 38 MB); what TestFlight downloads and what iPhone Storage shows:
    not measured. Delete the free Amika (press and hold its icon > Remove App > Delete App). Install
    **TestFlight** from the App Store, open the invitation (e-mail, or TestFlight itself), and tap **Install**.
    The Watch app comes with it: on the Watch, or in the iPhone's Watch app > Available Apps > Install.
12. **Open Amika.** Her setup walks you through the rest, as in the free build: after **Say hi** it asks for your
    helpline country (suggested from your region; Continue keeps it). Her mind is a **2.5 GB** download on Wi-Fi,
    and Amika asks for **3.5 GB** free first; if the iPhone gives her less than 3.0 GB of memory she warns before
    the download, and does not stop you. Not measured on iOS 27. A TestFlight build lasts 90 days; run the
    workflow again (step 8) for a new one, and TestFlight updates her without deleting anything.

## Her face on widgets, the Watch face and her messages (after the first build)

Until these are ticked, every surface works with a stand-in drawn face, and Amika's Settings > **Where she shows up**
says what each would add. Each is a few clicks in the developer portal; the API key can't do them.

13. **App Groups on the widgets and the Watch face** (D-606). developer.apple.com > Account > Certificates, IDs &
    Profiles > **Identifiers**. Click `<prefix>.amikawatch.widgets` > tick **App Groups** > **Configure** > tick
    `group.<prefix>.amikawatch` > **Continue** > **Save** (confirm the profile warning). Do the same for
    `<prefix>.amikawatch.watchkitapp.faces`. Then run **TestFlight** with **extension_app_group** `on`.
    What it adds: her face, her mood and what's next on the Lock Screen, StandBy, the Watch face and the Smart Stack.
14. **Communication Notifications on the app.** Same page: click `<prefix>.amikawatch` > tick **Communication
    Notifications** > **Save**. Then run **TestFlight** with **communication_notifications** `on`. What it adds: her
    messages come from "Amika" with her face, in one thread, and you can let her through a Focus (Settings > Focus >
    a Focus > **Apps** > add Amika). Not measured on a real iPhone yet.

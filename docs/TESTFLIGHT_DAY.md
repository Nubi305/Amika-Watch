# TestFlight day: from "I bought the account" to Amika on your iPhone and Watch

Everything here happens in a web browser and on the iPhone: no Mac. Nothing has been uploaded yet (no account exists),
so the upload's own steps are **not measured**; the workflow's checks before signing pass on every build today.

**Before you start.** Use your own Apple Account (two-factor authentication on), not the spare one from the free
install. You type its password only on Apple's pages. Her memory on the iPhone **starts over**: the TestFlight app
comes from another team than the free install, and iOS won't put one over the other, so the free one is deleted
in step 9 with what it keeps.

1. **Wait for Apple's confirmation e-mail.** Apple: "If you haven't received a membership confirmation within 24
   hours of your purchase, contact us."
2. **Accept the agreement.** appstoreconnect.apple.com > **Business**: accept the newest agreement. App Store
   Connect won't create an app until it is accepted.
3. **Pick the app's ID.** developer.apple.com > Account > Certificates, IDs & Profiles > **Identifiers** > **+** >
   App IDs > App. Description: Amika. Bundle ID, Explicit: `<prefix>.amikawatch`, where `<prefix>` is new for this
   account, for example `com.amika` followed by digits you make up. Don't reuse `com.amika26698`: a free Apple ID that
   installed Amika holds it, and Apple states no way to move it. If Apple says the ID **is not available**, change
   the digits and try again. Tick **HealthKit** and **App Groups**, then Register.
4. **Make the app record.** App Store Connect > **Apps** > **+** > **New App**: iOS, a name (App Store names are
   unique: if "Amika" is taken, add a word), language, the bundle ID from step 3, any SKU (e.g. AMIKA1), Full Access.
   The bundle ID can't change after the first upload.
5. **Make the API key.** App Store Connect > **Users and Access** > **Integrations** > App Store Connect API.
   The first time, click **Request Access**. Then **Team Keys** > **+**: a name (e.g. GitHub), Access **Admin**,
   Generate. **Download** the `.p8` file (Apple offers it once), and copy the **Key ID** and the **Issuer ID** shown
   on that page.
6. **Find your Team ID.** developer.apple.com > Account > **Membership details** > Team ID (10 characters).
7. **Give them to GitHub.** github.com > the Amika repository > Settings > Secrets and variables > **Actions**.
   - **Secrets** tab > New repository secret, four times: `ASC_KEY_ID` (the Key ID), `ASC_ISSUER_ID` (the Issuer
     ID), `ASC_KEY_P8_BASE64` (open the `.p8` in a text editor and paste all of it, from `-----BEGIN` to the end;
     its base64 works too), `AMIKA_TEAM_ID` (the Team ID).
   - **Variables** tab > New repository variable: `AMIKA_BUNDLE_PREFIX` = the prefix from step 3, without
     `.amikawatch`.
8. **Build and upload.** Actions > **TestFlight** > Run workflow > Run. The checks and the archive took 15 minutes
   on the rehearsal run 47630574319; signing and the upload: not measured. What it prints when something is wrong:
   - `TestFlight is not set up (missing: …)`: a secret or the variable from step 7 is missing or misspelled.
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
11. **Install on the iPhone.** Delete the free Amika (press and hold its icon > Remove App > Delete App). Install
    **TestFlight** from the App Store, open the invitation (e-mail, or TestFlight itself), and tap **Install**.
    The Watch app comes with it: on the Watch, or in the iPhone's Watch app > Available Apps > Install.
12. **Open Amika.** Her setup walks you through the rest, as the first time. A TestFlight build lasts 90 days; run
    the workflow again (step 8) for a new one, and TestFlight updates her without deleting anything.

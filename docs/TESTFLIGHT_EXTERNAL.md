# External testing on TestFlight: the pack

For when the person decides to invite people beyond their own App Store Connect team (internal testers need none
of this). **Placeholders only:** no name, address, phone number or e-mail of anyone is written in this repository;
the account holder types the real ones into App Store Connect. Apple's pages read on 2026-12-06 are cited; what they
don't say is marked **not stated**.

## What Apple asks, and when

- External testers: "you can invite up to 10,000 external testers per app"; "You can test a build for up to 90
  days." (help/app-store-connect/test-a-beta-version/invite-external-testers; …/testflight-overview)
- **Beta App Review:** "The first build you submit requires a full review, but later builds for the same version might
  not." "You can submit up to six builds for TestFlight App Review within a 24-hour period." How long a review takes:
  not stated. (invite-external-testers)
- **Test Information** (TestFlight > Test Information): "In the Beta App Description text field, enter a description of
  your beta version. This field is required." "In the Feedback Email field, enter the email address where testers can
  contact you through the TestFlight app. This is also the reply-to address in email invitations to testers."
  (…/provide-test-information)
- **Review information:** the page's link "TestFlight App Review information properties" now leads to App Review
  information (help/app-store-connect/reference/app-information/platform-version-information): "Contact: Name, email,
  phone number" ("Enter the phone number in international format, including a plus sign (+)"); "Notes ... up to 4000
  bytes"; "Sign-in information for a demo account" only "If your app requires a login to use it." Which of these
  TestFlight's own review form marks required: not stated on the pages read.
- **Export compliance:** "Specify encryption use for your build to avoid the beta being marked as Missing Compliance."
  (…/provide-export-compliance-information-for-beta-builds). The key, in Apple's words: "Set the value for this key to
  NO in your app's Information Property List file to indicate that your app—including any third-party libraries you
  link against—either uses no encryption, or only uses encryption that's exempt from export compliance
  requirements" ... "If you don't have the ITSAppUsesNonExemptEncryption key in your app's Info.plist file, App Store
  Connect walks you through an export compliance questionnaire every time you upload a new version of your app."
  (documentation/bundleresources/information-property-list/itsappusesnonexemptencryption). **Not set in
  `AmikaPhone/Info.plist`:** the answer is the account holder's (docs/TESTFLIGHT_RULES.md, Export compliance, and its
  PBKDF2 point for Keep her memory). Once decided, the line to add is:

  ```xml
  <key>ITSAppUsesNonExemptEncryption</key>
  <false/>
  ```

## Text to paste (edit before use)

**Beta App Description** (required):

> Amika is a companion who lives on your iPhone and talks with you through your Apple Watch. Her mind, memory and
> voice run on the iPhone; nothing you say leaves it. After setup she asks to download her mind (about 2.5 GB, Wi-Fi
> recommended). She is an AI, not a therapist or an emergency service.

**Feedback Email:** `<FEEDBACK EMAIL: set in App Store Connect only>`

**What to Test:**

> 1. Setup: download her mind, pair the Watch (optional), and say hello.
> 2. Talk on the iPhone and on the Watch; interrupt her while she speaks.
> 3. Ask her to remember something, then ask about it the next day.
> 4. Turn on Airplane Mode and talk to her: she should still answer.
> 5. Settings > Privacy & Data > Delete All My Amika Data.
> If Amika closes unexpectedly, please send feedback from the TestFlight app with a word on what you were doing.

**Review notes** (for Apple's reviewer):

> No login and no account: the app works with no sign-in. On first launch it asks to download its language model
> (about 2.5 GB) from huggingface.co; the reviewer may skip it, and a smaller on-device mode answers meanwhile.
> A Mac is optional and not needed for review. Health access is optional. The crisis card shows free helplines when
> a message sounds like a crisis. Encryption: HTTPS through the system and Apple's
> CryptoKit only (see the export compliance answer).

**Contact (App Review):** `<FIRST NAME>` `<LAST NAME>` · `<+COUNTRY PHONE>` · `<EMAIL>`, typed into App Store
Connect only.

**Sign-in information:** none (no login).

## Checks before submitting

- `ITSAppUsesNonExemptEncryption` decided and set (or answered in App Store Connect for this build).
- Privacy policy: whether TestFlight's external review asks for a URL is **not stated** on the pages read; the
  phone-first privacy text is `PRIVACY.md` (what is true today; two open choices may change it,
  `docs/drafts/PRIVACY_phone_first.md`).
- The model download and Delete All work on the build under review (TESTFLIGHT_DAY step 12).

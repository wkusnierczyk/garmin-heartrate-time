# Does keeping a copy of the heart rate need a user-data statement

Spike for #3, researched 2026-12-02. Written for whoever designs and builds the face.

**This is not legal advice.** It is a reading of Garmin's published terms and of public guidance from
data-protection authorities, by a non-lawyer. Each conclusion carries a confidence mark, and the
decision is the owner's.

How each claim is marked:

- **documented**: stated in a cited SDK page or URL, quoted where the wording matters.
- **read from the SDK tooling**: read from a file the SDK ships, with the file named.
- **assumed**: reasoning or recollection, not checked against a source.
- **to measure**: to be checked on the owner's watch or account; procedures are in
  [What must be checked by the owner](#what-must-be-checked-by-the-owner).

SDK pages are cited relative to the `doc/` folder of the current SDK (the path in
`~/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg`; Connect IQ 9.3.0 on the day of
reading).

## Short answer

1. **Garmin does not clearly require a privacy policy** for a face that only stores data on the watch,
   but its terms are ambiguous ("collect" is not defined), and its review guidelines require the store
   description to be complete and accurate. A plain statement in the description is the least that
   satisfies both readings. *Confidence: medium.*
2. **The GDPR most likely does not apply to the developer** for this processing, as long as the data
   stays in the face's storage on the watch and no network path exists. The French authority (CNIL)
   describes this exact case, a health application that stores data only locally. *Confidence:
   medium-high.* It rests on conditions that become design invariants (see
   [Conditions](#the-conditions-the-conclusion-rests-on)).
3. **Recommended**: say it plainly in the store description and the README, add a short privacy page in
   the repository and link it, give the face a *Clear history* setting, and cap retention at the longest
   selectable period (a week). Options and open decisions are at the end.

## Garmin

### Which permissions the heart-rate APIs need

| API | Manifest permission | Allowed in a watch face | Source |
| --- | --- | --- | --- |
| `Activity.getActivityInfo().currentHeartRate` | none: the `Toybox.Activity` page has no *Requires Permission* line | yes (assumed from general use; #1 confirms) | documented, `Toybox/Activity.html`, `Toybox/Activity/Info.html` |
| `ActivityMonitor.getHeartRateHistory()` | none: no *Requires Permission* line on the page | to confirm in #1 | documented, `Toybox/ActivityMonitor.html` |
| `SensorHistory.getHeartRateHistory()` | `SensorHistory` | yes per the tooling; the docs table omits the watch-face column | documented, `Toybox/SensorHistory.html`; read from the SDK tooling |
| `Toybox.Sensor` (`Sensor.getInfo()`, sensor events) | `Sensor` | only together with `Background` per the tooling; the API page lists no *Watch Face* app type | documented, `Toybox/Sensor.html`; read from the SDK tooling |
| `UserProfile.getHeartRateZones()` (for bands in the distribution plot) | `UserProfile` | yes | documented, `Toybox/UserProfile.html`, permissions table |
| `Toybox.Background` (a temporal event that samples while the face is not drawn) | `Background` | yes | documented, `Toybox/Background.html`, permissions table |
| `Application.Storage` (where the face's own copy lives) | none | yes | documented, `Toybox/Application/Storage.html` |

Two sources disagree on what a watch face may declare:

- The permissions table in `docs/Core_Topics/Manifest_and_Permissions.html` (documented) marks, for
  *Watch Face*, only `Background`, `Communications`, `ComplicationSubscriber`, `Positioning` and
  `UserProfile`. `Sensor` and `SensorHistory` have no mark in that column.
- `bin/projectInfo.xml` in the SDK (read from the SDK tooling: the `<permissionMap appType="watchface">`
  element, which the manifest editor uses) lists for a watch face: `Ant`, `BluetoothLowEnergy`,
  `Communications`, `PushNotification` and `Sensor` (each `dependsOn="Background"`), and `Background`,
  `ComplicationSubscriber`, `Notifications`, `Positioning`, `SensorHistory`, `UserProfile`.

The tooling file is the newer and more specific of the two, so `SensorHistory` in a watch face is
taken as allowed (assumed; widely used by published faces). Which of these APIs the face ends up using
is the subject of #1 and #2. What matters here: **the set of declared permissions decides what the
user is told on install**, and a design that reads `currentHeartRate` and writes to `Storage` declares
nothing at all.

### What the user is shown on install

- **documented**: "Certain modules expose personal information about the user or expose communication
  to the internet. To use these modules, permission must be requested from the user at the time of
  installation." (`docs/Core_Topics/Manifest_and_Permissions.html`, *Permissions*).
- **documented, one listing observed**: the public store page of a comparable face groups permissions
  into categories. *Activity Graph* (<https://apps.garmin.com/apps/ee6b1395-de8f-4a44-9f9c-f5255e9d2820>)
  lists "Communication & Data Transmission", "Location & Tracking", "Fitness & Sensor Data" and "User
  Profile". The page was read through a fetch tool that summarises, so the labels are probably exact but
  were not seen first-hand.
- **assumed**: `SensorHistory` (and `Sensor`) fall under "Fitness & Sensor Data"; `Background` has a
  label of its own about running in the background. **To measure**: the exact prompt (procedure 1).
- **Consequence (reasoned)**: the permission prompt tells the user that the face *may read* sensor
  data. It never says that the face *keeps a copy*, nor for how long. And with no declared permission
  (the `currentHeartRate` design) the user is shown nothing. Neither case replaces a statement by the
  developer.

### The Connect IQ Developer Agreement

Current text: <https://developer.garmin.com/downloads/connect-iq/sdks/agreement.html>, "Updated August
6, 2024" (documented; it "supersedes and replaces" the 2017 licence still shipped in the SDK as
`resources/readme/licenses/CIQ-LICENSE-AGREEMENT.html`, whose privacy section is nearly the same).
Exhibit A, *Application Requirements*, section I, *Privacy*:

> a. Privacy Policy. If your Application will collect any data from users of the Application, then you
> must have a privacy policy for the Application that complies with all applicable Laws. You must
> update your privacy policy if you change the way you collect, use, store, or disclose user data.
> [...] Your privacy policy or other notices or terms must make it clear that any data submitted to the
> Application is submitted to you and not to Garmin and that Garmin has no responsibility or liability
> for any such data.

> b. Data Retention. You are not permitted to retain user data for longer than needed for the
> reasonable operation of your Application unless the user gives you express consent to retain the
> user's data for a longer period.

> d. Other Data Restrictions. Your Application may only access and/or collect information from Garmin
> about a user or the user's activities if the user gives you express prior consent, and your
> Application may only use that information when, and for the limited purposes for which, the user has
> given you express consent. In addition, you or your Application may not: (i) retain any data you
> receive from Garmin concerning a user or the user's activities without the user's express consent,
> (ii) retain any user data collected through the Application or from Garmin after a user has revoked
> consent or asked you to delete such data; [...]

Reading:

- "Collect" and "user data" are not defined anywhere in the agreement (documented: checked the
  definitions section). Clause a speaks of data "submitted to you", and section II (*Security; Data*)
  of "user data residing on server(s) or systems owned or operated by you": the drafting has the
  developer receiving data in mind. On that reading a face whose data never reaches the developer does
  not "collect", and no privacy policy is required. *Confidence: medium.* No statement from Garmin
  confirms it.
- Clause d is written about "your Application", not only "you": "Your Application may only access
  and/or collect information from Garmin about a user [...] if the user gives you express prior
  consent", and "your Application may not retain any data you receive from Garmin [...] without the
  user's express consent". Read strictly, a face that reads the heart rate from the watch and keeps it
  needs the user's express consent. The install-time permission prompt is the platform's consent
  mechanism (assumed: Garmin's intent), but it exists only if the face declares a sensor permission,
  and it does not mention keeping data. This is the strongest argument in Garmin's own terms for an
  explicit statement, and an argument for a way to delete (clause d (ii)). *Confidence that a
  statement is expected: medium-high.*
- Clause b fits the retention policy of #5: keeping nothing that no selectable period can show is
  "needed for the reasonable operation" of the face. Keeping more would not be.

### The App Review Guidelines

`docs/App_Review_Guidelines/Overview.html` (documented; "Last Updated: Oct 13th, 2021"; online at
<https://developer.garmin.com/connect-iq/app-review-guidelines/>).

Section 3.c, *Privacy and Data Use*:

> If your app collects and processes any user data, including any personal data, you must comply with
> privacy laws and any other applicable laws and regulations, as well as all privacy requirements
> stated in the Connect IQ Developer Agreement.

> Data Minimization: Think carefully before collecting and using personal data. It is a best practice
> (and often a required practice) that you take all steps to minimize the collection, processing, and
> retention of personal data as much as possible.

> Notice: Publish and make available your own privacy policy or other notice concerning your
> processing of personal data and how users may contact you to exercise any of their privacy rights.
> You cannot rely on Garmin's privacy policies, which only describe Garmin's privacy practices.

> Permissions: Where appropriate, seek permission from users prior to collecting location data or data
> that may be considered sensitive. [...] You are responsible for complying with any legal obligations
> to obtain consent, even if doing so would require you to take steps outside of the Connect IQ
> framework for your particular use case.

Section 4.a, *Describe Your App Accurately and Completely*:

> The information you provide about your app when submitting it to the app store should include a
> complete description of all features and any minimum requirements, limitations, or dependencies.

Section 1.c, *Medical Apps*:

> If your app is intended for use in the diagnosis, cure, mitigation, treatment or prevention of
> disease or other conditions, you must be prepared to submit documentation from any relevant
> regulatory agencies [...]. Otherwise, you must update the app's description, features and
> functionality to ensure it does not indicate any use for the purposes of diagnosis, cure, prevention,
> mitigation or treatment of disease or other conditions and is intended for informational purposes
> only.

Reading:

- "Privacy policy **or other notice**": a notice in the store description is an accepted form.
  Recording is a feature and a week of retention is a limitation, so section 4.a asks for both in the
  description anyway. *Confidence: high* that a statement in the description is expected; this does not
  depend on how "collect" is read.
- Section 1.c matters for wording: a face that plots heart rate must not suggest that it detects or
  monitors a condition. A one-line "not a medical device, for information only" belongs in the
  description. *Confidence: high.*

### The store submission page and form

- **documented**: `docs/Core_Topics/Publishing_to_the_Store.html` has a *GDPR* section:

  > If your solution collects personal data in any way, including using the Communications permission
  > to collect or retain personal data (potentially in conjunction with Sensor, Sensor History, or
  > Position permissions) or using any other mechanism, you are responsible for ensuring that your
  > solution is in compliance with GDPR.

  Garmin's own example of "collecting" is the `Communications` permission combined with a sensor
  permission, that is, data leaving the watch. "or using any other mechanism" keeps it open.
- **documented**: the public page <https://developer.garmin.com/connect-iq/submit-an-app/> mentions no
  privacy-policy field ("Once the binary has been validated you will be able to add a description and
  screen shots.").
- **indirect, to measure**: a developer-forum thread
  (<https://forums.garmin.com/developer/connect-iq/f/discussion/380558/privacy-policy>, undated, "over
  2 years ago") shows that the upload form asks a yes/no question about collecting user data and wants
  a hosted page when the answer is yes: "This says I need to host a page that explains what I intend to
  do with the data", and later "I'll assume you are correct and click NO for my data field." The
  replies are developers' opinions, not Garmin's: "I assume 'collect user data' in this context means
  that the app sends user data over the network to a server that stores the data", and local use "does
  not constitute 'data collection' (as far the privacy policy goes)". The form sits behind the
  developer login and was not seen. The owner has been through it for Matrix Time and Climber Time
  (procedure 2).

## Beyond Garmin: the GDPR

Sources: the GDPR (<https://eur-lex.europa.eu/eli/reg/2016/679/oj>); EDPB Guidelines 01/2020 on
connected vehicles, version 2.0, 9 March 2021
(<https://edpb.europa.eu/system/files/documents/2021-03/edpb_guidelines_202001_connected_vehicles_v2.0_adopted_en.pdf>);
CNIL, *Recommendation on mobile applications*, 8 April 2025, courtesy English translation, "Only the
French version is legally binding"
(<https://cnil.fr/sites/cnil/files/2025-05/recommendation-mobiles-app.pdf>). Quotations from the two
guidance documents were read in the documents themselves; the GDPR articles are cited from memory of
well-known provisions and from the recitals as quoted by the CNIL.

| # | Conclusion | Confidence |
| --- | --- | --- |
| 1 | Heart rate of an identifiable wearer is personal data, and "data concerning health" (Art. 4(15)), a special category under Art. 9(1). | high |
| 2 | The wearer looking at their own heart rate on their own watch is "a purely personal or household activity" (Art. 2(2)(c)): the GDPR does not apply to the wearer. | high |
| 3 | The developer, who only supplies software and never receives or can reach the data, is neither controller nor processor of it; the GDPR does not apply to the face as a "means of processing". | medium-high |
| 4 | Therefore no GDPR duty of a privacy notice (Arts. 13, 14), a legal basis or Art. 9 consent, a record of processing, or a DPIA falls on the developer for the on-watch record. | medium-high (follows from 3) |
| 5 | The ePrivacy rule on storing information on a user's device (Art. 5(3) of Directive 2002/58/EC) is not triggered, and would be exempt if it were. | medium-high |
| 6 | Being transparent anyway, minimising what is kept and offering erasure is what the authorities ask of software suppliers in exactly this position. | high (that it is recommended; it is not an obligation) |

### Why conclusion 3

Recital 18 of the GDPR adds a sentence that could catch the developer: "However, this Regulation
applies to controllers or processors which provide the means for processing personal data for such
personal or household activities." The question is whether a developer whose software runs only on the
user's device is such a controller or processor.

The CNIL addresses it in section 3.3, *Processing covered by the household exemption* (documented):

> The CNIL recommends analysing the following two cumulative criteria in order to determine whether
> the means of processing provided by a third party are not subject to the GDPR:
> the processing is initiated at the discretion of the person (here the user of the application),
> carried out under their control and solely on their behalf, i.e. decided and implemented by them;
> the processing is carried out in a compartmentalised environment, i.e. without the possible
> involvement of a third party in this data: the third party has provided the means of processing, but
> it can no longer act downstream on the data.
> The CNIL considers that, in those circumstances, the actor merely provides software to the user's
> service. The GDPR is not applicable to the software provided.

and gives this case among its examples:

> Health mobile application: this is the case where the application records and stores data only
> locally, without an external connection and for exclusively personal purposes, without the
> application offering functionalities to provide a remote service to its user. In this case, the data
> is entirely under the control of the user, without possible intervention of third parties on it.

The EDPB says the same of applications that process data inside a vehicle (documented, paragraphs 74
and 75):

> 74. Applications such as the above involve processing carried out for the performance of purely
> personal activities by a natural person (i.e., without the transfer of personal data to a data
> controller or data processor). Therefore, in accordance with art. 2(2) GDPR, these applications fall
> outside the scope of the GDPR.
>
> 75. However, if the GDPR does not apply to the processing of personal data by a natural person in
> the course of a purely personal or household activity, it does apply to controllers or processors,
> which provide the means for processing personal data for such personal or household activities (car
> manufacturers, service provider, etc.) in accordance with recital 18 GDPR. Hence, when they are
> acting as data controller or data processor, they must develop secure in-car application and with due
> respect to the principle of privacy by design and by default.

Why the confidence is medium-high and not high:

- The CNIL text is a recommendation of one national authority, and the English text is a courtesy
  translation. The EDPB's paragraph 75 keeps the door open ("when they are acting as data controller or
  data processor") without saying when a pure software supplier does.
- The CNIL's first criterion says the processing is "initiated at the discretion of the person". A
  face that starts recording as soon as it is installed, without saying so, meets that less clearly
  than one whose description says it records. **The statement itself is part of what makes the
  exemption fit.**
- No court ruling on this exact situation was looked for or found.

### Why conclusion 5

The CNIL (section 3.1, documented) describes the ePrivacy rule as applying when "a reading or writing
operation is carried out on the user's terminal **via an electronic communication network**". A face
that writes to its own storage on the watch, with no network involved, performs no such operation. If
it did, the rule exempts what is "strictly necessary in order to provide an information society service
explicitly requested by the user", and storing the readings is what plotting them requires. Whether a
sideways reading could still apply was not researched further.

### The conditions the conclusion rests on

Conclusions 3 to 5 hold only while all of these are true. They are design constraints, and the public
statement will repeat them, so they should be enforced, not just intended:

1. **No network path.** The manifest declares no `Communications` permission (nor `BluetoothLowEnergy`
   or `Ant`). A CI check on the manifests is cheap and makes the statement in the listing true by
   construction.
2. **No analytics, no crash reporting of the developer's own, no companion app.**
3. **The record is not written anywhere a third party reads it**: only `Application.Storage`, never
   `Properties` (settings are synchronised to Garmin Connect, assumed from *Properties and App
   Settings*), never a FIT file, never a published complication.
4. **Premium does not weaken it.** If a Premium unlock ever involves a network call, the heart rate
   must not travel with it, and the wording "no internet access" must change to match. Garmin's own
   store payment (the route Matrix Time Premium uses) needs no network code in the face (assumed).
5. **Garmin is out of scope.** Garmin processes the wearer's heart rate under its own terms; the face's
   statement should say that it speaks only for the face.

Not assessed: laws outside the EU (for example US state consumer-health-data laws), EU consumer law,
and the EU Data Act. The developer receiving no data makes most of them unlikely to bite, but that is
an assumption (*confidence: low, not researched*).

## What others state

### Sibling faces

Read in `~/dev/garmin/` on 2026-12-02:

- `garmin-matrix-time/store/lite/description.txt`, `store/premium/description.txt`,
  `garmin-climber-time/store/lite/description.txt` and both READMEs: no privacy or data statement of
  any kind.
- `garmin-matrix-time/manifest.xml`, `manifest-premium.xml`, `garmin-climber-time/manifest.xml`,
  `garmin-ferrata-time/manifest.xml`: `<iq:permissions/>`, empty.

That is consistent: those faces read nothing about the wearer and store only settings. Heartrate Time
is the first face of the family that keeps data about the wearer, so there is no family wording to
copy, and the playbook has no section on it.

### Comparable store apps

A small sample, found by search; not a survey.

| App | What it does | What it states | Source |
| --- | --- | --- | --- |
| *Activity Graph* (TomasSlavicek) | Four hours of heart rate, altitude and temperature under the time; "the graphs backfill from your device history" | Nothing on data handling in the forum post or the visible store description; the listing shows the permission categories quoted above | [forum](https://forums.garmin.com/developer/connect-iq/f/showcase/440050/activity-graph-is-back-the-2018-original), [store](https://apps.garmin.com/apps/ee6b1395-de8f-4a44-9f9c-f5255e9d2820) |
| *HTR* | Four-hour heart-rate graph | Nothing on data handling; "the code is checked offline" about its unlock | [forum](https://forums.garmin.com/developer/connect-iq/f/showcase/447970/watch-face-htr-4-hour-heart-rate-graph-move-reminder-and-weather) |
| *Glyph* faces (independent developer, Spain) | Faces with optional heart-rate complication | A hosted privacy page although nothing leaves the watch: "Glyph watch faces do not make network requests", "The only data Glyph stores is your personal preference settings for each watch face" | <https://glyph-c97.pages.dev/privacy> |
| A developer's generic policy for Garmin faces | Faces with analytics | A hosted policy, because anonymous usage events are sent to an analytics service | <https://sites.google.com/view/gsphere-privacy/inicio> |

Pattern (from this sample only): faces that plot heart rate from the system's history say nothing;
developers who publish a privacy page do so either because data leaves the watch or as a courtesy. No
face was found that keeps its own heart-rate record and says so, which is this face's situation. The
store pages were read through a summarising fetch tool and descriptions were truncated, so "says
nothing" means "nothing in what could be read".

## Recommendation

### 1. Say it plainly, in the store description and the README

Proposed paragraph for `store/lite/description.txt` (and Premium's, later):

> Your heart rate stays on your watch. To draw its plots, Heartrate Time keeps its own record of your
> heart rate on the watch, for at most 7 days; older readings are deleted automatically. Nothing is
> sent anywhere: the face has no internet access, no phone app and no analytics, and its developer
> never receives your data. To erase the record at any time, choose Clear history in the face's
> settings, or uninstall the face.
>
> Heartrate Time is not a medical device. Its plots are for information only.

Proposed section for `README.md` (or `docs/privacy.md`, linked from the README):

> ## Your data
>
> - **What is recorded:** your heart rate, as the watch reports it, with the time of each reading.
>   Nothing else about you.
> - **Where it stays:** in the face's own storage on your watch. The face has no internet access, no
>   companion app and no analytics. Its developer never receives your data, and neither does anyone
>   else through the face.
> - **For how long:** at most 7 days, the longest period the face can plot. Older readings are deleted
>   automatically.
> - **How to erase it:** *Clear history* in the face's settings, on the watch or in Garmin Connect, or
>   uninstall the face.
> - **What this does not cover:** your watch and Garmin Connect record your heart rate under Garmin's
>   own privacy policy, whether or not this face is installed.
> - **Not a medical device:** the plots are for information only, not for diagnosis or treatment.
> - **Contact:** open an issue in this repository.

Every sentence there is a promise that the design and the tests must keep. Before publishing, each must
be true: "7 days" must match the constant #5 settles, "uninstall" must be confirmed (procedure 3),
"no internet access" must be backed by the manifest, and *Clear history* must exist. Adjust the wording
to the design, never the other way round by accident.

### 2. A *Clear history* setting: advisable

- It is what the developer agreement's clause d (ii) and the guidelines' "how users may [...] exercise
  any of their privacy rights" point at, and it makes the description's promise checkable.
- It costs little: `Application.Storage.deleteValue()` on the history keys (documented,
  `Toybox/Application/Storage.html`). `Storage.clearValues()` (documented: "Clear the object store for
  the application") would also wipe any other stored state, so prefer deleting the history keys.
- By the family rule every setting is changeable on the watch too, so it belongs in the on-watch menu,
  with a confirmation. In Garmin Connect a setting is a value, not a button (assumed): a toggle that
  the face acts on and resets is the usual workaround, to be designed with the settings.
- It is the retention policy's manual case, so it belongs with #5 (which already lists "when the user
  asks to erase it").

An optional further step is a *Record history* switch (off: the face shows only the live heart rate, or
only what the system history offers). It is the strongest form of "at the discretion of the person",
but it is a second mode to design and test. Not needed for the conclusion above; listed as an option.

### 3. A privacy-policy page: not required on the evidence, but cheap and recommended

A page of the README section above, in the repository (`docs/privacy.md`), reachable by a stable URL.
Reasons: it settles the ambiguity of "collect" in Garmin's terms whichever way a reviewer reads it; the
upload form may ask for a URL (procedure 2); and the developer agreement forbids moving a policy
without a redirect, so a repository path is a better home than a document elsewhere. If it exists it
must be kept true: the agreement requires updating it when data handling changes.

### 4. Retention

Keep nothing older than the longest selectable period, and say the number in the listing. This follows
clause b of the agreement and the guidelines' data minimisation, and it is already the direction of #5.

### Options for the owner

| Option | What | For | Against |
| --- | --- | --- | --- |
| A | Statement in the store description and the README; *Clear history*; a week's cap | Meets the guidelines' "or other notice" and "complete description"; least effort | No URL to give if the upload form asks for one |
| **B (recommended)** | A, plus `docs/privacy.md` linked from the description and the README | Covers both readings of "collect"; ready for the form and for Premium | One more page to keep true |
| C | B, plus a *Record history* switch | Strongest position; the wearer decides | A second mode to design, mock and test |
| D | B, plus a first-run notice on the watch | Explicit, hard to miss | A watch face has no input to acknowledge a notice (assumed); awkward; no source asks for it |
| E | Nothing, as the sibling faces and most comparable faces | No effort | Leaves the description incomplete under section 4.a; weakest position on clause d; the wearer is not told |

## What must be checked by the owner

On the epix Pro 47 mm (`epix2pro47mm`) or in the owner's accounts. None of it blocks the design; each
confirms a sentence of the proposed wording.

1. **The install-time permission prompt.** Build a throwaway face that declares `SensorHistory`,
   `UserProfile` and `Background`, upload it as a beta app, and install it from the Connect IQ Store
   app on the phone. Record, by screenshot, the exact text of the prompt and of the listing's
   permissions section. Repeat with no permissions declared and confirm that nothing is shown. This
   settles what the wearer is told without the developer's statement. It can ride on the first beta
   upload of the face.
2. **The upload form.** On the next upload (or by opening the edit page of Matrix Time in the developer
   dashboard), record every question about user data and privacy: the exact wording, whether it is a
   yes/no, and whether a URL is mandatory when the answer is yes. This decides between options A and B
   on Garmin's side, and how the owner answers for this face.
3. **Whether uninstalling erases the record.** Side-load a build that writes a recognisable value to
   `Application.Storage` and shows it. Confirm that it shows, uninstall the face through the Connect IQ
   Store app (not by deleting the `.prg` over USB), reinstall, and check that the value is gone. Then
   the same for an update over an installed version (the value should survive), and for switching to
   another face and back (it should survive). The description may say "or uninstall the face" only if
   the first check passes. Shared with #5.
4. **Whether the record is reachable from outside the face.** The SDK says storage "is only available
   to the application and is not accessible by the end user" (documented,
   `docs/Core_Topics/Persisting_Data.html`). Connect the watch over USB and look under `GARMIN/Apps/`
   for the face's data file after it has stored the value of procedure 3; note whether it is visible
   and readable. If it is, "stays on your watch" is still true, but the README should not claim that
   nobody else can read it.

## Open decisions for the owner

1. Which option (A to E); the recommendation is B.
2. Whether the privacy page lives in `README.md` or in `docs/privacy.md`, and whether the store
   description links it.
3. Whether to add a *Record history* switch (option C), now or in the backlog.
4. The contact route named in the statement: repository issues, or an e-mail address.
5. Whether the manifests get a CI check that no network permission is declared, so that the
   statement cannot go stale unnoticed.
6. Whether this is worth an hour of a lawyer's time before Premium is sold. On the evidence here it is
   not needed for Lite; the residual risk is the medium confidence on Garmin's undefined "collect" and
   the reliance on one authority's recommendation for the GDPR conclusion.

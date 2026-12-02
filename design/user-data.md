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

1. **Garmin's terms can be read two ways.** On the lenient reading ("collect" means the developer
   receives data) nothing beyond an accurate description is required. On the strict reading of clause
   d of the developer agreement and of guideline 3.c, an application that keeps data it reads from the
   watch needs the user's **express consent**, and a notice is not consent. Neither reading is
   confirmed by Garmin. *Confidence that a plain statement is expected: high. Confidence that the
   install-time permission prompt plus that statement is enough consent: medium.*
2. **The GDPR most likely does not apply to the developer** for this processing, as long as the data
   stays in the face's storage on the watch and no network path exists. The French authority (CNIL)
   describes this exact case, a health application that stores data only locally. *Confidence:
   medium-high.* It rests on conditions that become design invariants (see
   [Conditions](#the-conditions-the-conclusion-rests-on)).
3. **The ePrivacy rule on storing information on a user's device probably does reach the face's
   writes**, and what keeps it from requiring a separate consent is its exemption for what a service
   the user explicitly asked for strictly needs. That exemption holds only if the user knows that
   recording is what the face does. *Confidence that no separate consent is needed: medium.*
4. **Recommended** (option C below): say it plainly, first, in the store description and the README;
   a short privacy page, given as the listing's privacy-policy URL; declare the sensor permission the
   face uses so that an install prompt exists; a *Clear history* setting; retention capped at the
   longest selectable period. **C is conditional**: it counts the install prompt as the wearer's act
   of agreement, and whether installing really requires accepting that prompt is still to be measured
   (procedure 1). If it does not, the fallback is a *Record history* switch (option D), or recording
   only after the wearer turns it on (option E). The prompt never covers *keeping* the data, with or
   without the measurement: on the strict reading only E does. How far to go is the main open decision.

## Garmin

### Which permissions the heart-rate APIs need

| API | Manifest permission | Allowed in a watch face | Source |
| --- | --- | --- | --- |
| `Activity.getActivityInfo().currentHeartRate` | none: the `Toybox.Activity` page has no *Requires Permission* line | yes (assumed from general use; #1 confirms) | documented, `Toybox/Activity.html`, `Toybox/Activity/Info.html` |
| `ActivityMonitor.getHeartRateHistory()` | none: no *Requires Permission* line on the page | to confirm in #1 | documented, `Toybox/ActivityMonitor.html` |
| `SensorHistory.getHeartRateHistory()` | `SensorHistory` | yes per the tooling; the docs table has no mark in its *Watch Face* column | documented, `Toybox/SensorHistory.html`; read from the SDK tooling |
| `Toybox.Sensor` (`Sensor.getInfo()`, sensor events) | `Sensor` | only together with `Background` per the tooling; the API page lists no *Watch Face* app type | documented, `Toybox/Sensor.html`; read from the SDK tooling |
| `UserProfile.getHeartRateZones()` (for bands in the distribution plot) | `UserProfile` | yes | documented, `Toybox/UserProfile.html`, permissions table |
| `Toybox.Background` (a temporal event that runs while the face is not drawn) | `Background` | yes | documented, `Toybox/Background.html`, permissions table |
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
taken as allowed (assumed; widely used by published faces).

**The likely design declares permissions, but that is not settled here.** The storage spike (#2)
recommends recording by archiving the system's heart-rate history, read with `SensorHistory`, from the
face and possibly from a background sweep; it leaves the background service and the use of the user's
zones as open decisions. Its note, `design/recording.md`, is **not in this branch**: it arrives with
the pull request of #2 (#26, a draft into `dev-0.1.0` on the day of writing), and it is a
recommendation awaiting the owner, not a decision. This note depends on it and on #1: if they land as
proposed, the manifest declares `SensorHistory`, perhaps `Background`, perhaps `UserProfile`; if #1
rules the history out, the design reads only `currentHeartRate`, writes to `Storage` and declares
nothing. Both cases are carried through the options below. What matters here: **the
set of declared permissions decides what the user is told, and asked, on install.**

### What the user is shown on install

- **documented**: "Certain modules expose personal information about the user or expose communication
  to the internet. To use these modules, permission must be requested from the user at the time of
  installation." (`docs/Core_Topics/Manifest_and_Permissions.html`, *Permissions*).
- **documented** (read from the HTML of a public store page,
  <https://apps.garmin.com/apps/ee6b1395-de8f-4a44-9f9c-f5255e9d2820>, which carries the store's
  interface strings): the listing's *App Permissions* section opens "This app requires the following:"
  (the string table also has "This app requires access to:") and groups the permissions under headings.
  The ones this face may declare:

  | Permission | Heading | Text shown |
  | --- | --- | --- |
  | `SensorHistory` | "Fitness & Sensor Data" | "Heart rate, barometer, temperature, and altitude history." |
  | `Sensor` | "Fitness & Sensor Data" | "Sensor data (i.e., ANT+, heart rate, compass)." |
  | `UserProfile` | "User Profile" | "Your Garmin Connect™ fitness profile." |
  | `Background` | "Background Activity" | "Run in the background when inactive (may affect battery life)." |

  Which heading each text sits under is taken from the string names (for example
  `appDetail_info_permissions_child_SensorHistory`, `..._parent_fitnessAndSensor`); the pairing of
  `SensorHistory` and `Sensor` with "Fitness & Sensor Data" is inferred from them.
- **To measure**: that the prompt in the phone's Connect IQ Store app uses the same texts, and that
  the wearer has to accept it before the face installs (procedure 1).
- **Consequence (reasoned)**: the prompt tells the user that the face *accesses* the heart-rate
  history, and the user accepts that to install. No text mentions *keeping* data, or for how long. And
  with no declared permission the user is shown, and asked, nothing. Neither case replaces a statement
  by the developer; only the first gives an act of acceptance to point to.

### The Connect IQ Developer Agreement

Current text: <https://developer.garmin.com/downloads/connect-iq/sdks/agreement.html>, "Updated August
6, 2024" (documented; it "supersedes and replaces" the 2017 licence still shipped in the SDK as
`resources/readme/licenses/CIQ-LICENSE-AGREEMENT.html`). Exhibit A, *Application Requirements*,
section I, *Privacy*:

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

The 2017 licence differs in one way that matters here: its clause on the privacy policy listed what
the policy must "clearly and conspicuously" disclose, namely (a) the user data collected, (b) "how you
collect, use, store and disclose user data", (c) "how long you retain the user data", (d) "how users
can opt-out of having their user data collected, used and disclosed", and (e) that data goes to the
developer and not to Garmin. The 2024 text keeps only (e) and the duty to update. The old list is no
longer binding, but it is Garmin's own outline of what such a statement covers, and the proposed
wording below follows it, including the opt-out.

Reading:

- "Collect" and "user data" are not defined anywhere in the agreement (documented: the definitions
  section has neither). Clause a speaks of data "submitted to you", and section II (*Security; Data*)
  of "user data residing on server(s) or systems owned or operated by you": the drafting has the
  developer receiving data in mind. On that reading a face whose data never reaches the developer does
  not "collect", and no privacy policy is required. *Confidence: medium.* No statement from Garmin
  confirms it.
- **Clause d is the strict reading, and it is about consent, not notice.** Its first sentence binds
  "Your Application", not only "you": it may "access and/or collect information from Garmin about a
  user [...] if the user gives you express prior consent". Its second binds "you or your Application",
  which may not "(i) retain any data you receive from Garmin concerning a user [...] without the
  user's express consent". A face that reads the heart rate from the watch and keeps it falls under
  the first sentence plainly, and under (i) if "you receive" is read to cover what the application
  holds on the watch. Then:
  - *Access* needs "express prior consent". The install-time permission prompt is the mechanism the
    platform provides for exactly that (documented: "permission must be requested from the user at the
    time of installation"), and accepting it is an express act. It exists only if the face declares a
    sensor permission.
  - *Retention* needs "express consent" too, and no prompt text mentions keeping data. What the user
    has agreed to keep can only come from what the developer told them before they installed (the
    description) or from an act inside the face (a switch).
  - (ii) requires that a user can revoke and have the data deleted.
- Clause b fits the retention policy of #5: keeping nothing that no selectable period can show is
  "needed for the reasonable operation" of the face. Keeping more would not be.

### The App Review Guidelines

`docs/App_Review_Guidelines/Overview.html` (documented; "Last Updated: Oct 13th, 2021"; online at
<https://developer.garmin.com/connect-iq/app-review-guidelines/>, where only the SDK copy was read).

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
> that may be considered sensitive. After obtaining permission, use the data only in accordance with
> that permission. You are responsible for complying with any legal obligations to obtain consent, even
> if doing so would require you to take steps outside of the Connect IQ framework for your particular
> use case.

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
- **The *Permissions* paragraph points the same way as clause d.** Heart rate "may be considered
  sensitive", so permission is to be sought "prior to collecting", and the last sentence says outright
  that the platform's own prompt may not be enough: steps "outside of the Connect IQ framework" may be
  needed. It is hedged ("Where appropriate", "legal obligations to obtain consent"), and the heading it
  sits under says "general considerations [...] (not legal advice)", so it is guidance, not a rule that
  a reviewer applies mechanically. It is still Garmin saying that a first-run consent step is something
  an application may owe.
- Section 1.c matters for wording: a face that plots heart rate must not suggest that it detects or
  monitors a condition. A one-line "not a medical device, for information only" belongs in the
  description. *Confidence: high.*

### The publishing page and the upload form

- **documented**: `docs/Core_Topics/Publishing_to_the_Store.html` has a *GDPR* section. It says
  developers "should review the GDPR to determine what obligations they may have", and:

  > These obligations may include the following:
  > Asking for consent for collection of personal data.
  > Providing access to information on what personal data concerning them is being processed, where
  > and for what purpose.
  > Providing access to any personal data collected from them free of charge.
  > Ability for a user to erase their presence entirely within your product, including the ability to
  > halt third party processing of personal data.
  >
  > If your solution collects personal data in any way, including using the Communications permission
  > to collect or retain personal data (potentially in conjunction with Sensor, Sensor History, or
  > Position permissions) or using any other mechanism, you are responsible for ensuring that your
  > solution is in compliance with GDPR.

  Two things follow. Garmin's own example of "collecting" is the `Communications` permission combined
  with a sensor permission, that is, data leaving the watch, though "or using any other mechanism"
  keeps it open. And the list, which is conditional ("may include") on the GDPR applying, names the two
  measures this note is about: asking for consent, and letting the user erase. The second supports
  *Clear history* whatever the answer on the first.
- **documented** (the upload form's interface strings, carried in the HTML of the public store page
  cited above; the form itself is behind the developer login and was not seen):
  - a section titled "Privacy Policy" with the question "Does your app collect user data?";
  - "If your app collects user data, you must provide a link to your app's privacy policy.";
  - a field "Privacy Policy URL", and the error "Privacy Policy URL is required if your app collects
    user data.";
  - a notice: "Before submitting this application, please ensure that it is in compliance with all
    applicable laws, including data protection and privacy laws."

  So the form asks about the *app* ("Does your app collect user data?"), does not define "collect",
  and makes a URL mandatory on yes. A listing has a "Privacy Policy" entry (string
  `appDetail_info_privacy_policy`), presumably shown when a URL was given (assumed). **To measure**:
  the form as the owner sees it (procedure 2).
- **documented, opinion only**: a developer-forum thread
  (<https://forums.garmin.com/developer/connect-iq/f/discussion/380558/privacy-policy>, undated, "over
  2 years ago") shows how developers answer it. For a data field that reads the user's weight to
  display a figure: "I'll assume you are correct and click NO for my data field." The replies are
  developers' views, not Garmin's: "I assume 'collect user data' in this context means that the app
  sends user data over the network to a server that stores the data", and local use "does not
  constitute 'data collection' (as far the privacy policy goes)". None of the cases discussed there
  keeps a record on the watch.

## Beyond Garmin: the GDPR and the ePrivacy Directive

Sources, each read in the document itself unless said otherwise:

- the GDPR (<https://eur-lex.europa.eu/eli/reg/2016/679/oj>): the articles are cited from memory of
  well-known provisions, recitals 18 and 78 as quoted by the CNIL and the EDPB;
- EDPB Guidelines 01/2020 on connected vehicles, version 2.0, 9 March 2021
  (<https://edpb.europa.eu/system/files/documents/2021-03/edpb_guidelines_202001_connected_vehicles_v2.0_adopted_en.pdf>);
- CNIL, *Recommendation on mobile applications*, 8 April 2025, courtesy English translation, "Only the
  French version is legally binding"
  (<https://cnil.fr/sites/cnil/files/2025-05/recommendation-mobiles-app.pdf>);
- Directive 2002/58/EC (the ePrivacy Directive), Article 5(3) as amended by Directive 2009/136/EC,
  read at <https://www.legislation.gov.uk/eudr/2002/58/article/5> through a fetch tool that returned it
  in pieces; its last sentence also as quoted in the EDPB guidelines below;
- EDPB Guidelines 2/2023 on the Technical Scope of Art. 5(3) of the ePrivacy Directive, version 2.0,
  7 October 2024
  (<https://www.edpb.europa.eu/system/files/2024-10/edpb_guidelines_202302_technical_scope_art_53_eprivacydirective_v2_en_0.pdf>).

| # | Conclusion | Confidence |
| --- | --- | --- |
| 1 | Heart rate of an identifiable wearer is personal data, and "data concerning health" (Art. 4(15)), a special category under Art. 9(1). | high |
| 2 | The wearer looking at their own heart rate on their own watch is "a purely personal or household activity" (Art. 2(2)(c)): the GDPR does not apply to the wearer. | high |
| 3 | The developer, who only supplies software and never receives or can reach the data, is neither controller nor processor of it; the GDPR does not apply to the face as a "means of processing". | medium-high |
| 4 | Therefore no GDPR duty of a privacy notice (Arts. 13, 14), a legal basis or Art. 9 consent, a record of processing, or a DPIA falls on the developer for the on-watch record. | medium-high (follows from 3) |
| 5a | Article 5(3) of the ePrivacy Directive is *not triggered* by the face's writes to its own storage. | low: the EDPB's reading points the other way |
| 5b | No separate consent is needed under Article 5(3), because storing the readings is strictly necessary for a service the user explicitly requested. | medium, and only if the user is told that the face records |
| 6 | Being transparent anyway, minimising what is kept, keeping it secure and offering erasure is what the authorities ask of software suppliers in exactly this position. | high (that it is recommended; it is not an obligation) |

### Why conclusion 3

Recital 18 of the GDPR adds a sentence that could catch the developer: "However, this Regulation
applies to controllers or processors which provide the means for processing personal data for such
personal or household activities." The question is whether a developer whose software runs only on the
user's device is such a controller or processor.

The CNIL addresses it in section 3.3, *Processing covered by the household exemption*:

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

The EDPB says the same of applications that process data inside a vehicle (paragraphs 74 and 75):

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
- The CNIL's first criterion says the processing is "initiated at the discretion of the person [...]
  decided and implemented by them". A face that starts recording as soon as it is installed, without
  saying so, meets that less clearly than one whose description says it records, and less clearly
  again than one the wearer switches on. **Telling the user, and the user's choice, are part of what
  makes the exemption fit.**
- No court ruling on this exact situation was looked for or found.

### Why conclusions 5a and 5b

Article 5(3), as amended in 2009:

> Member States shall ensure that the storing of information, or the gaining of access to information
> already stored, in the terminal equipment of a subscriber or user is only allowed on condition that
> the subscriber or user concerned has given his or her consent, having been provided with clear and
> comprehensive information, in accordance with Directive 95/46/EC, inter alia, about the purposes of
> the processing. This shall not prevent any technical storage or access for the sole purpose of
> carrying out the transmission of a communication over an electronic communications network, or as
> strictly necessary in order for the provider of an information society service explicitly requested
> by the subscriber or user to provide the service.

**5a, whether the rule is triggered.** The first version of this note relied on the CNIL's sentence
that the rule applies when "a reading or writing operation is carried out on the user's terminal via an
electronic communication network" (section 3.1, quoting the French transposition). The directive's own
text has no such condition, and the EDPB's guidelines say why and go further:

- On the network (section 2.3): the 2009 amendment "extended the protection of terminal equipment by
  deleting the reference to the 'use of electronic communications network' as a means to store
  information or to gain access", so that "as long as a device has a network interface that makes it
  eligible for connection (even if such connection is not in place), Article 5(3) ePD applies to every
  entity that would store and gain access to information already stored in the terminal equipment
  whatever the means of access to the terminal equipment is, and whether connected or disconnected from
  a network". A device connected indirectly, "for example, through Bluetooth" to a smartphone, "would
  itself be considered a terminal equipment" (section 3.4). A Garmin watch is that.
- On storing (section 2.6): "Typically, information is not stored in the terminal equipment of a user
  or subscriber through direct access to the memory of the device by another party, but rather by
  instructing software on the terminal equipment to generate specific information. Storage taking place
  through such instructions is considered to be initiated directly by the other party. This includes
  making use of established protocols such as browser cookie storage as well as customized software,
  regardless of who created or installed the protocols or software on the terminal equipment."
- On access (section 3): where "local applications installed in the terminal equipment uses some
  information strictly inside the terminal, as it might be the case for smartphone system APIs", this
  "would not constitute a 'gaining of access to information already stored' in the meaning of Article
  5(3) ePD as long as the information does not leave the device".

So the face's *reading* of the heart rate is outside the rule while nothing leaves the watch, but its
*writing* of the record is, on the EDPB's reading, storage "initiated directly by" whoever wrote the
software: the developer. The same guidelines list, among storage "beyond the scope of Article 5(3)",
"storage on the terminal equipment by the user or subscriber themselves" and by "processes and programs
executed on the terminal equipment"; a face whose recording the wearer switched on could be argued into
that, but the guidelines do not say where the line runs. The safe assumption is that the rule is
triggered. *Confidence that it is not: low.*

**5b, whether consent is then needed.** The guidelines stop there on purpose: they "do not analyse the
application of the exemptions", and "it would have to be assessed if a consent is needed or whether an
exemption under Article 5(3) ePD could apply". The exemption that fits is the second: storage "strictly
necessary in order for the provider of an information society service explicitly requested by the
subscriber or user to provide the service". The CNIL applies it to applications in general (section
5.1: consent is necessary for storage or access "unless they [...] are strictly necessary in order to
provide an information society service explicitly requested by the user"). A face that plots a week of
heart rate cannot do so without storing it, so "strictly necessary" is met for what a plot can show
and for nothing beyond it. Two weak points remain:

- "Explicitly requested" is true only if the user knows what they asked for. A face named Heartrate
  Time whose description says it records and plots the heart rate has been asked to do that by whoever
  installs it. A face that does not say so has not.
- Whether a free watch face is an "information society service" (in EU law, normally a service
  provided for remuneration, at a distance, by electronic means: assumed, not researched) is not
  settled by the sources read. The authorities apply the exemption to applications without raising the
  point.

*Confidence that no separate ePrivacy consent is needed: medium.* An act of consent in the face (the
opt-in option below) would make the question moot.

### Why conclusion 6

- The EDPB's paragraph 75 continues with recital 78 of the GDPR: "producers of the products, services
  and applications should be encouraged to take into account the right to data protection when
  developing and designing such products, services and applications".
- The CNIL, of applications that meet its two criteria (section 3.3): it "encourages publishers and
  developers of this type of application to follow the following best practices: ensure the security of
  their applications [...]; Design their applications in line with the GDPR's data minimisation and
  security principles to limit the risks users face in the event of a data breach."
- Garmin's guideline 3.c, *Data Minimization*, quoted above.

### The conditions the conclusion rests on

Conclusions 3 to 5 hold only while all of these are true. They are design constraints, and the public
statement will repeat them, so they should be enforced, not just intended:

1. **No network path.** The manifest declares none of the permissions through which a watch face can
   reach outside the watch: `Communications`, `PushNotification` ("Send and receive information using
   the Internet", per the store's text for it), `BluetoothLowEnergy`, `Ant`. All four are in the
   tooling's list for watch faces. A CI check on the manifests is cheap and makes the statement in the
   listing true by construction.
2. **No analytics, no crash reporting of the developer's own, no companion app.**
3. **The record is not written anywhere a third party reads it**: only `Application.Storage`, never
   `Properties` (settings are synchronised to Garmin Connect, assumed from *Properties and App
   Settings*).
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
- `garmin-haptic-time` has a README and a design note only: no manifest and no store text yet.

That is consistent: those faces read nothing about the wearer and store only settings. Heartrate Time
is the first face of the family that keeps data about the wearer, so there is no family wording to
copy, and the playbook has no section on it.

### Comparable store apps

A small sample, found by search; not a survey.

| App | What it does | What it states | Source |
| --- | --- | --- | --- |
| *Activity Graph* (TomasSlavicek) | Four hours of heart rate, altitude and temperature under the time; "the graphs backfill from your device history" | Nothing on data handling in the forum post or the store description; the listing shows four permission headings, "Communication & Data Transmission", "Location & Tracking", "Fitness & Sensor Data", "User Profile" | [forum](https://forums.garmin.com/developer/connect-iq/f/showcase/440050/activity-graph-is-back-the-2018-original), [store](https://apps.garmin.com/apps/ee6b1395-de8f-4a44-9f9c-f5255e9d2820) |
| *HTR* | Four-hour heart-rate graph | Nothing on data handling; "the code is checked offline" about its unlock | [forum](https://forums.garmin.com/developer/connect-iq/f/showcase/447970/watch-face-htr-4-hour-heart-rate-graph-move-reminder-and-weather) |
| *Glyph* faces (independent developer, Spain) | Faces with an optional heart-rate complication; only the current value is read, nothing about the wearer is stored | A hosted privacy page: "Glyph watch faces do not make network requests", "The only data Glyph stores is your personal preference settings for each watch face". It also names the developer as "data controller", gives GDPR legal bases and lists data-subject rights, for the data the developer does hold: a waitlist e-mail, logs of the marketing website, support mail | <https://glyph-c97.pages.dev/privacy> |
| A developer's generic policy for Garmin faces | Faces with analytics | A hosted policy, because anonymous usage events are sent to an analytics service | <https://sites.google.com/view/gsphere-privacy/inicio> |

Pattern (from this sample only): faces that plot heart rate from the system's history say nothing;
developers who publish a privacy page do so either because data leaves the watch or as a courtesy. The
Glyph page is the nearest to a model: a developer in the EU who takes the controller role only for
what reaches him (the website and mail) and describes the on-watch reading as outside it, which is the
position of conclusion 3. It bears on this face in one more way: if the statement names a contact
route by e-mail, the developer becomes the controller of that correspondence, a small duty that a
repository-issues route avoids. No face was found that keeps its own heart-rate record and says so,
which is this face's situation. The store and policy pages were read through a summarising fetch tool,
so "says nothing" means "nothing in what could be read".

## Recommendation

### 1. Say it plainly, first, in the store description and the README

Proposed opening of `store/lite/description.txt` (and Premium's, later), before the feature list, so
that it is read before installing and not found afterwards:

> Heartrate Time records your heart rate on your watch and plots it: the last hour, the day, the last
> 24 hours or the week.
>
> Your heart rate stays on your watch. The face reads the heart-rate history your watch already keeps
> and stores its own copy on the watch, for at most 7 days; older readings are deleted automatically.
> Nothing is sent anywhere: the face has no internet access, no phone app and no analytics, and its
> developer never receives your data. To erase the record at any time, choose Clear history in the
> face's settings, or uninstall the face.
>
> Heartrate Time is not a medical device. Its plots are for information only.

Proposed section for `README.md` (or `docs/privacy.md`, linked from the README):

> ## Your data
>
> - **What is recorded:** your heart rate, as the watch reports it, with the time of each reading.
>   Nothing else about you is stored.
> - **What is read but not stored:** *(one line per declared permission, as the design settles)* your
>   heart-rate zones from your Garmin profile, to colour the bands of the distribution plot; they are
>   read each time and never stored.
> - **Why the store lists permissions:** "Heart rate, barometer, temperature, and altitude history":
>   the face reads the heart-rate history and nothing else from that list. "Run in the background when
>   inactive": a few times a day the face copies new readings into its record so that the plot has no
>   gaps. "Your Garmin Connect fitness profile": the heart-rate zones above, and nothing else from the
>   profile.
> - **Where it stays:** in the face's own storage on your watch. The face has no internet access, no
>   companion app and no analytics. Its developer never receives your data, and neither does anyone
>   else through the face.
> - **For how long:** at most 7 days, the longest period the face can plot. Older readings are deleted
>   automatically.
> - **How to erase it, or stop:** *Clear history* in the face's settings, on the watch or in Garmin
>   Connect, or uninstall the face. *(With a Record history switch: turn it off to stop recording.)*
> - **What this does not cover:** your watch and Garmin Connect record your heart rate under Garmin's
>   own privacy policy, whether or not this face is installed.
> - **Not a medical device:** the plots are for information only, not for diagnosis or treatment.
> - **Contact:** open an issue in this repository.

Every sentence there is a promise that the design and the tests must keep. Before publishing, each must
be true: "7 days" must match the constant #5 settles; "uninstall" must be confirmed (procedure 3); "no
internet access" must be backed by the manifest; *Clear history* must exist; and the permission lines
must list exactly the permissions the manifest declares, with what each is used for (drop the zones
and background lines if `UserProfile` or `Background` is not declared, and the store description
should carry the same one-line reasons if either is). Adjust the wording to the design, never the
other way round by accident.

### 2. A *Clear history* setting: advisable

- It is what clause d (ii) of the developer agreement, the publishing page's "Ability for a user to
  erase", and the guidelines' "how users may [...] exercise any of their privacy rights" point at, and
  it makes the description's promise checkable.
- It costs little: `Application.Storage.deleteValue()` on the history keys (documented,
  `Toybox/Application/Storage.html`). `Storage.clearValues()` (documented: "Clear the object store for
  the application") would also wipe any other stored state, so prefer deleting the history keys.
- By the family rule every setting is changeable on the watch too, so it belongs in the on-watch
  settings menu (`getSettingsView`), which takes input and can ask for a confirmation. In Garmin
  Connect a setting is a value, not a button (assumed): a toggle that the face acts on and resets is
  the usual workaround, to be designed with the settings.
- It is the retention policy's manual case, so it belongs with #5 (which already lists "when the user
  asks to erase it").

### 3. A privacy page, given as the listing's privacy-policy URL

A page of the README section above, in the repository (`docs/privacy.md`), reachable by a stable URL.
The upload form asks "Does your app collect user data?" and wants a URL on yes. The form asks about the
app, and this app records the wearer's heart rate, so the plain answer is yes, with the page as the
URL; answering no relies on the developers' reading that "collect" means "send to a server". Yes costs
one page and puts a privacy-policy entry on the listing (assumed); it cannot be wrong under either
reading. The developer agreement forbids moving a policy without a redirect, so a repository path is a
better home than a document elsewhere, and requires updating it when data handling changes.

### 4. Retention

Keep nothing older than the longest selectable period, and say the number in the listing. This follows
clause b of the agreement and the guidelines' data minimisation, and it is already the direction of #5.

### 5. Consent: the options, and why the recommendation stops where it does

The strict reading (clause d; guideline 3.c, *Permissions*; the publishing page's "Asking for
consent") asks for more than notice. There are three ways to give the wearer an act of agreement, in
rising strength and cost:

- **The install prompt, deliberately.** Declare the sensor permission the face uses, so that the store
  shows "Heart rate, barometer, temperature, and altitude history." and the wearer accepts it to
  install. With the design #2 recommends this comes for free, since `SensorHistory` is declared anyway.
  It becomes a decision only if #1 moves the design to `currentHeartRate` alone: then a face that
  declares nothing asks nothing, and the choice is between adding a `SensorHistory` read that the
  design does not need (declaring a permission the code never uses would be a prompt that says
  something untrue) and one of the two steps below. Cost: a permission list can put a cautious user
  off; none otherwise. Limit: the prompt covers access, not keeping.
- **A *Record history* switch, on by default.** The wearer can stop recording without uninstalling,
  which is the "revoked consent" of clause d (ii) and the "opt-out" of Garmin's older policy outline.
  With it off the face shows the live heart rate and whatever the system history offers at that
  moment, and stores nothing. Cost: a second mode to design, mock and test (what each plot period
  shows when nothing is recorded); one more setting. Limit: recording still starts without an act
  inside the face.
- **Opt-in: the same switch, off by default, with a first-run notice.** Until the wearer turns
  recording on in the settings, the face stores nothing and says so where the plot would be ("Recording
  is off. Turn it on in the settings to plot your heart rate: it is kept on the watch for 7 days.").
  The notice is drawn by the face; the acknowledgement is the settings menu, since a watch face takes
  no input of its own. This is express consent to keeping, in the wearer's own hand, and it answers
  clause d, guideline 3.c, the CNIL's "initiated at the discretion of the person" and Article 5(3) all
  at once. Cost: the face's first screen is an instruction instead of its plot, on every install and in
  the reviewer's first look; some wearers will never find the setting and will judge the face broken;
  the plot starts empty unless it backfills from the system history once switched on; and it is the
  largest design and test addition of the three.

**The recommendation stays short of opt-in**, for these reasons, argued against the strict reading
rather than around it:

1. *The platform's consent to access is the install prompt, if the design declares a permission and
   if the prompt works as documented.* Garmin's documentation says permission "must be requested from
   the user at the time of installation", and the store's strings show what the wearer is told. If
   installing requires accepting that, it is express and prior, which is what clause d's first sentence
   asks. That "if" is not established: the prompt was not seen, and procedure 1 measures it. Until
   then this reason is a documented expectation, not a fact, and the recommendation is conditional on
   it.
2. *What is consented to is fixed by what the wearer was told.* Recording is not a side effect of this
   face; it is the face. A wearer who reads "records your heart rate on your watch [...] for at most 7
   days" at the top of the listing, then accepts a prompt naming the heart-rate history, has agreed to
   that. This is weaker than a switch, and it is why the statement has to open the description and not
   trail it. It is also the same act that Article 5(3)'s "explicitly requested" relies on.
3. *Clause d (i) is aimed at something else.* It speaks of data "you receive from Garmin", beside a
   ban on selling or transferring it: the developer holding users' data. Here the copy sits beside
   Garmin's own copy on the same watch, in the wearer's hands, and the developer holds nothing. Reading
   (i) onto that is possible, as said above, but it is the less natural reading.
4. *Guideline 3.c's "steps outside of the Connect IQ framework" is tied to "legal obligations to obtain
   consent".* On conclusions 3 and 4 there is no such GDPR obligation for the developer. The ePrivacy
   one (5b) is the open flank, at medium confidence.
5. *The cost of being wrong is small and recoverable.* If Garmin reads its terms strictly, the outcome
   is a rejected or suspended listing with reasons ("we endeavor to provide an opportunity for the
   developer to resubmit with feedback", guideline 5.b), not a penalty. If the *Record history* switch
   exists, moving to opt-in is then a change of default plus the notice.

What would change this recommendation:

- procedure 1 showing that the face installs without the wearer accepting anything, or that the
  permissions are only listed and not asked for: then C gives no act of agreement, and the
  recommendation becomes D at least (the switch), with E as the answer to the strict reading;
- #1 ending in a design that declares no permission: the same, since nothing else gives an act of
  agreement;
- the owner wanting no reliance on reading the terms at all: then E. Even with the measurement passed,
  C leaves consent to *keeping* resting on the description (reasons 2 and 3), and only E gives an
  express act for it;
- advice from a lawyer on 5b.

Because the first two are open, the *Record history* switch should be designed and mocked now as the
fallback, even if it does not ship: it is what turns C into D or E without a redesign.

### Options for the owner

Each option includes the ones above it, except F.

| Option | What | For | Against |
| --- | --- | --- | --- |
| A | Statement opening the store description, and in the README; *Clear history*; a week's cap | Meets "or other notice" and "complete description"; least effort | Notice only; no URL to give on the upload form, so the answer there must be "no" |
| B | A, plus `docs/privacy.md`, given as the privacy-policy URL on the upload form | Covers both readings of "collect"; ready for Premium | One more page to keep true |
| **C (recommended, conditionally)** | B, plus the install prompt as a deliberate part of the design: the manifest declares the sensor permission the face uses, and the statement explains each declared permission | If procedure 1 confirms that installing requires accepting the prompt: an express, prior act of acceptance for *access*, at no cost with the design #2 recommends | Does not satisfy the strict reading by itself: consent to *keeping* still rests on the description. Falls back to D or E if the measurement fails, or if #1 ends without a sensor permission |
| D | C, plus a *Record history* switch, on by default | Revocation without uninstalling; opt-in becomes a one-line change later | A second mode to design, mock and test |
| E | D with the switch off by default, and a first-run notice on the face | Express consent to keeping; answers the strict reading of clause d, guideline 3.c and Article 5(3) | Empty first screen, lost first impression, wearers who never find the switch; the largest addition |
| F | Nothing, as the sibling faces and most comparable faces | No effort | Leaves the description incomplete under section 4.a; no answer to clause d; the wearer is not told |

## What must be checked by the owner

On the epix Pro 47 mm (`epix2pro47mm`) or in the owner's accounts. Procedure 1 decides whether option C
stands; the others each confirm a sentence of the proposed wording.

1. **The install-time permission prompt.** Build a throwaway face that declares `SensorHistory`,
   `UserProfile` and `Background`, upload it as a beta app, and install it from the Connect IQ Store
   app on the phone. Record, by screenshot, the exact text of the prompt, whether installing requires
   accepting it, and the listing's permissions section; compare with the texts quoted above. Repeat
   with no permissions declared and confirm that nothing is shown. **Option C depends on the
   outcome**: it stands only if the wearer must accept the prompt to install. If the permissions are
   merely listed, or the face installs without any acceptance, take D or E. Whatever the outcome, the
   documented texts show that the prompt says nothing about keeping data, so this check cannot make C
   cover retention. It can ride on the first beta upload of the face, and should come before the
   design is fixed.
2. **The upload form.** On the next upload (or by opening the edit page of Matrix Time in the developer
   dashboard), confirm the *Privacy Policy* section as quoted above: the question, whether a URL is
   mandatory on yes, whether any help text defines "collect", and how a listing shows the URL. This
   decides how the owner answers for this face.
3. **Whether uninstalling erases the record.** Side-load a build that writes a recognisable value to
   `Application.Storage` and shows it. Confirm that it shows, uninstall the face through the Connect IQ
   Store app (not by deleting the `.prg` over USB), reinstall, and check that the value is gone. Then
   the same for an update over an installed version (the value should survive), and for switching to
   another face and back (it should survive). The description may say "or uninstall the face" only if
   the first check passes. Shared with #5 and with the measurements of #2.
4. **Whether the record is reachable from outside the face.** The SDK says storage "is only available
   to the application and is not accessible by the end user" (documented,
   `docs/Core_Topics/Persisting_Data.html`). Connect the watch over USB and look under `GARMIN/Apps/`
   for the face's data file after it has stored the value of procedure 3; note whether it is visible
   and readable. If it is, "stays on your watch" is still true, but the README should not claim that
   nobody else can read it.

## Open decisions for the owner

1. **How far to go on consent**: notice and the install prompt (C, recommended on condition that
   procedure 1 confirms the prompt is an act of acceptance), a *Record history* switch on by default
   (D, the fallback), or recording only after the wearer turns it on (E, the only option that meets the
   strict reading for keeping the data). This is the decision
   the strict reading of clause d and guideline 3.c turns on; the argument for C, and what would change
   it, is in [Consent](#5-consent-the-options-and-why-the-recommendation-stops-where-it-does).
2. **If #1 ends in a design that declares no sensor permission**: add a `SensorHistory` read so that
   an install prompt exists, or take D or E instead.
3. **The answer to "Does your app collect user data?"** on the upload form: yes, with the privacy page
   as the URL (recommended), or no, on the reading that nothing is sent anywhere.
4. Whether the privacy page lives in `README.md` or in `docs/privacy.md`.
5. The contact route named in the statement: repository issues (no personal data reaches the
   developer), or an e-mail address (the developer then handles that correspondence as a controller).
6. Whether the manifests get a CI check that no network permission is declared, so that the
   statement cannot go stale unnoticed.
7. Whether this is worth an hour of a lawyer's time before Premium is sold. The points to put to one:
   the reading of clause d, and whether Article 5(3)'s exemption covers the record (5b). On the
   evidence here it is not needed for Lite.

# Store listing — COU Youth App

Copy for Google Play Console and App Store Connect. Character counts are checked
against each store's limit. Facts in the privacy answers match the privacy policy at
https://couyp.kemmytech.com/privacy and what the app actually sends; if the app
changes, update both.

---

## Store policy choices (already made in the app and platform)

1. **Donations on iPhone open the website.** Apple only lets approved nonprofits take
   donations inside an app, with Apple Pay. On iOS, Donate opens
   https://couyp.kemmytech.com/donate in the browser; Android keeps the in-app mobile
   money checkout. Google Play: check the current Payments policy on donations before
   publishing.
2. **Minimum age 13.** Registration (app and platform) accepts ages 13–35; 13–17 need a
   parent or guardian's consent. In Play's *Target audience*, choose **13–15, 16–17 and
   18+** only, so the Families policy does not apply. Members who registered at 12
   before this change keep their accounts.
3. **Reporting AI answers.** Every Youth Assistant answer has a **Report** button
   (reasons: offensive, unsafe, wrong, other). Reports appear in the admin under
   **AI → Reports** for review. Mention this in Play's AI-generated content
   declaration.
4. **iPhone only.** The iOS app no longer runs as an iPad app, so only iPhone
   screenshots are needed.

---

## Listing text (both stores)

| Field | Text | Length |
|---|---|---|
| App name | COU Youth App | 13 / 30 |
| Apple subtitle | Faith, community, opportunity | 29 / 30 |
| Play short description | Events, courses, life groups, prayer, opportunities for Church of Uganda youth | 78 / 80 |
| Apple promotional text | Find youth events near you, grow through discipleship courses, join a life group, share prayer requests and discover opportunities, all in one place. | 149 / 170 |
| Apple keywords | church,uganda,youth,christian,bible,devotion,prayer,events,discipleship,courses,anglican,fellowship | 99 / 100 |

### Full description (Play "Full description", App Store "Description")

```
The official app for young people in the Church of Uganda. Connect with your church, grow in faith and find ways to serve, wherever you are.

GROW IN FAITH
• A daily Bible verse on your home screen
• Discipleship courses with lessons, quizzes and certificates
• Devotions, news and resources from the Youth Ministry
• This year's Annual Theme, with the ministry's mission and vision

CONNECT
• Find and register for youth events
• Join a life group near you
• Find Church of Uganda congregations with the church locator
• Share prayer requests privately or with your pastoral team

SERVE AND THRIVE
• Opportunities: jobs, training, scholarships and ways to serve
• Missions, the Talent Hub and youth-led businesses
• Support youth ministry with a donation

SAFE AND ACCESSIBLE
• Safety Centre to report a concern safely
• Parent or guardian consent for members under 18
• Larger text, high contrast, greyscale and reduced motion
• Fingerprint or Face ID sign-in
• Recently viewed content stays available offline

Browse as a guest, or create a free account to register for events, take courses and save your progress.

Privacy policy: https://couyp.kemmytech.com/privacy
```

### What's new (first release)

```
Welcome to the COU Youth App: events, courses, life groups, prayer and opportunities for Church of Uganda youth.
```

### Category and contact

| | Google Play | App Store |
|---|---|---|
| Category | Lifestyle | Primary: Lifestyle · Secondary: Education |
| Website | https://couyp.kemmytech.com | Support URL: https://couyp.kemmytech.com |
| Privacy policy | https://couyp.kemmytech.com/privacy | same |
| Account deletion | https://couyp.kemmytech.com/account/delete | (in-app: Profile → Delete account) |
| Contact email | the ministry's support email | same |

---

## Google Play — Data safety

**Does the app collect or share user data?** Yes. **Encrypted in transit?** Yes (HTTPS only).
**Can users request deletion?** Yes — in the app (Profile → Delete account) and at the
account deletion URL above.

Data collected (none of it is sold or used for advertising):

| Data type | Collected | Shared¹ | Optional? | Purposes |
|---|---|---|---|---|
| Personal info → Name | Yes | No | Required for an account | App functionality, Account management |
| Personal info → Email address | Yes | No | Required for an account | App functionality, Account management, Developer communications |
| Personal info → Phone number | Yes | Yes (mobile money provider, for donations) | Optional | Account management, App functionality |
| Personal info → Other info (date of birth, school, church unit; guardian name, phone, email for under-18s) | Yes | No | Required for an account | App functionality, Account management |
| Personal info → Religious beliefs (prayer requests, church membership) | Yes | No | Optional | App functionality |
| Financial info → Purchase history (donation amount and status) | Yes | Yes (mobile money provider) | Optional | App functionality |
| Photos and videos → Photos (profile photo) | Yes | No | Optional | App functionality |
| Messages → Other in-app messages (prayer requests, safety reports, Youth Assistant questions and reports) | Yes | Yes (AI provider, Assistant questions only) | Optional | App functionality |
| App activity → Other actions (event registrations, course progress, quiz results) | Yes | No | Optional | App functionality |
| Device or other IDs (push notification token) | Yes | No | Optional | App functionality (notifications) |

¹ "Shared" in Play's sense excludes service providers processing data on the
ministry's behalf (hosting, SMS/email delivery, Firebase). Mobile money providers and
the AI provider are listed to be cautious; confirm with the ministry.

Not collected: location, contacts, calendar, health, web browsing, audio, files,
advertising ID. Fingerprint/Face ID data never leaves the device.

---

## App Store — App Privacy

**Data used to track you:** none. **Data linked to you:**

| Category | Data | Purpose |
|---|---|---|
| Contact Info | Name, Email Address, Phone Number | App Functionality |
| Contact Info | Other contact info (guardian details for under-18s) | App Functionality |
| Sensitive Info | Religious beliefs (prayer requests, church membership) | App Functionality |
| Financial Info | Other financial info (donation records) | App Functionality |
| User Content | Photos (profile photo), Other user content (prayer requests, safety reports, Assistant questions) | App Functionality |
| Identifiers | User ID, Device ID (push token) | App Functionality |
| Usage Data | Product interaction (event registrations, course progress) | App Functionality |

Export compliance is already declared in `Info.plist` (no non-exempt encryption).

---

## Content rating (Play IARC questionnaire / Apple age rating)

Answer from what the app contains:

- Violence, sexual content, profanity, drugs, gambling: **none**.
- Users can interact or exchange content: **No** — prayer requests in the app are seen
  only by the member and, if they choose, their pastoral team; the app has no chat
  between users.
- Shares user location: **No**.
- Digital purchases: **No** (donations are not purchases of content).
- Generative AI: **Yes** — the Youth Assistant answers questions.
- Web access: links open the ministry's own website pages.

Expected result: rated for everyone / 4+ on content. Target audience: 13 and over
(choice 2 above).

---

## Notes for reviewers (both stores)

```
COU Youth App is the official app of the Church of Uganda Youth Ministry.

Demo account (member, over 18, phone verified):
  Email: <demo email>
  Password: <demo password>

You can also tap "Continue as guest" on the sign-in screen to browse events, courses and resources without an account.

Account deletion: Profile → Delete account (asks for the password), or https://couyp.kemmytech.com/account/delete
Privacy policy: Profile → Privacy Policy, or https://couyp.kemmytech.com/privacy

Members under 18 need a parent or guardian's consent before joining events and groups; the demo account is an adult so all features are available.
```

Create the demo account on the live platform before submitting, with a verified phone
number so prayer requests and registrations work.

---

## Screenshots

| Store | Required | Size |
|---|---|---|
| Google Play | 2–8 phone screenshots | 9:16 to 1:2 portrait, 320–3840 px (e.g. 1080×1920 or 720×1440) |
| Google Play | Feature graphic | 1024×500 (draft: `build/store/play_feature_graphic.png`) |
| Google Play | App icon | 512×512 PNG (`build/store/play_icon_512.png`, made from `assets/branding/app_icon.png`) |
| App Store | iPhone 6.9" | 1320×2868 (or 6.7": 1290×2796), 1–10 |

Suggested screens, in order: Home (daily verse and quick access), Events, Discipleship
courses, Life Groups, Prayer, Profile. iPhone screenshots must come from an iPhone or
the iOS simulator (e.g. the TestFlight build).

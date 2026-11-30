# CampusMarket: Presentation and Demo Script

Suggested length: 10 minutes presentation plus 5 minutes demo. Adjust to the time you are given.

## 1. Slide outline

| # | Slide | Key points |
|---|---|---|
| 1 | Title | CampusMarket, your name, course, date |
| 2 | Problem | Students buy and sell textbooks, electronics and furniture through scattered social-media groups: no campus trust, no categories, chat separate from the listing |
| 3 | Solution | A campus marketplace: accounts tied to a university, category feed, in-app chat attached to each listing |
| 4 | Features | Sign up with university, browse and filter, sell with photos, real-time chat with photos and unread counts, profile and saved items |
| 5 | Architecture | Flutter app, Firebase Authentication, Cloud Firestore (diagram from the project report, section 5.1) |
| 6 | Data model | `users`, `products`, `chats` with `messages` (ER diagram, report section 5.3). Mention the sorted-id trick that keeps one chat per buyer, seller and product |
| 7 | Live demo | See section 2 |
| 8 | Testing | Test plan with 38 cases in six groups; code review found issues, listed in the report |
| 9 | Limitations and lessons learned | Sign-in not on Firebase Auth, plain-text password, no Firestore rules, Base64 photos (be upfront; see section 4) |
| 10 | Future work | Fix auth and rules, Firebase Storage for photos, search and saved items, notifications, university-email verification |
| 11 | Questions | |

## 2. Live demo (about 5 minutes)

### Setup the day before

- Use **Android** (iOS is not configured; the web version does not support photos).
- Prepare **two devices or emulators**: Device A is the seller, Device B is the buyer. Both online.
- Create both accounts **ahead of time**, on their own device, and leave them **signed in** (see the warning below).
- On A, create two or three realistic listings with small photos (under 200 KB each): for example a textbook, a lamp and a bike light, in different categories.
- Charge the phones, turn off notifications, enable screen mirroring or have a screen recording as backup.
- Clear your clipboard and close other apps.

> **Warning: do not log out and sign in again during the demo.** In the current version an account created in the app cannot sign in again (sign-in checks a field the app never writes). A session created at sign-up keeps working. Either avoid that step, or fix it first (developer guide, section 9, step 1). If you do fix it, add "log out and sign in again" to the demo.

### Script

| Step | Device | Say and do | Expected |
|---|---|---|---|
| 1 | B | "Here is a new student creating an account." Open Sign Up, show the university search by typing a few letters, pick one. (Use a third email, or show it filled in but do not submit, to save time.) | University list narrows as you type |
| 2 | A | Open **Sell**, tap **+**, add a photo, fill in name, price, description, category and condition, tap **Publish Product** | "Product listed successfully!" and the item appears in **Sell** with an AVAILABLE label |
| 3 | B | Open **Home** | The new listing appears in the feed (the seller's own screen does not show it) |
| 4 | B | Tap a category chip, then **All** | The feed filters by category |
| 5 | B | Open the product, swipe the photos, point out seller name and university, tap **Message Seller** | A chat opens |
| 6 | B | Send "Hi, is this still available?" | Message appears immediately |
| 7 | A | Open **Messages**, **Selling** tab | Chat is there with a green unread badge of 1 |
| 8 | A | Open it and reply with a text and then a small photo | Both appear on B's screen in real time |
| 9 | B | Back to **Messages**, **Buying** tab | The same conversation is under Buying |
| 10 | A | **Profile**: show statistics, **Edit Profile**, change the bio | Profile updates |
| 11 | A | Back to **Sell**, tap the pencil on a listing, change the price, **Update Product** | "Product updated successfully!" |

### Do not demonstrate

- The search bar on Home (not connected yet).
- The heart on the product page (does not save).
- Forgot Password on the Sign In screen (no action).
- Sending a large photo or a listing with many large photos (will fail; or show the error deliberately as an example of the Firestore size limit).

### If something fails

- No internet: switch to the screen recording.
- A save fails: say the app uses Firestore and shows the error; use a smaller photo and retry.
- Do not leave the app in the middle of a flow. Use a prepared listing instead of creating a new one.

## 3. Likely questions and honest answers

| Question | Answer |
|---|---|
| Why Flutter and Firebase? | One code base and no server to run; Firestore listeners give real-time chat with little code. |
| How do you keep one chat per buyer and seller? | The chat id is the product id plus the two user ids sorted alphabetically, so both sides compute the same id. |
| How are unread counts kept? | Each chat has an `unread` map per user; sending a message increments the receiver's counter with `FieldValue.increment`, and opening the chat resets the reader's counter. |
| Where are the images stored? | Base64 inside Firestore documents. That is simple but limited to 1 MiB per document; the plan is Firebase Storage. |
| Is it secure? | Not yet. Sign-in is not on Firebase Auth, a password is stored in Firestore, and there are no security rules. All of this is documented in the report with a step-by-step fix. |
| How did you test it? | A test plan with 38 test cases (Test_Plan.docx) written from the requirements and a code review. [State honestly how many you actually ran and the results.] |
| What would you do next? | Fix authentication and rules first, then photos in Storage, then search, saved items and notifications. |
| How would it scale? | Paginate the feed, filter by university, move images to Storage, add indexes. |
| How do you know users are really students? | Not yet. The university list includes email domains, so sign-up can require an email from the chosen university's domain. |

## 4. Presenting the limitations

Instructors respond well to a clear, calm summary. Suggested wording:

> "During testing and code review I found that sign-in is not yet connected to Firebase Authentication and that passwords were being written to the database. I documented both in the report with the exact files and a fix plan, and I would make that my first change before releasing the app to real users."

## 5. Checklist before the presentation

- [ ] Repository URL submitted on Blackboard (public, or shared with y.fu@csuohio.edu)
- [ ] `docs/project_report.md` placeholders filled in (course, contributions, actual test results)
- [ ] Two devices or emulators ready, accounts created, signed in, listings prepared
- [ ] Backup screen recording of the full demo
- [ ] Slides exported to PDF
- [ ] Charger, Wi-Fi checked, notifications off

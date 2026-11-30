# CampusMarket: Project Report

| | |
|---|---|
| **Project** | CampusMarket, a student-to-student campus marketplace |
| **Author** | Aadesh Kaklotar (GitHub: Aad1803) |
| **Course** | [course number and name] |
| **Instructor** | Prof. Y. Fu |
| **Date** | November 2026 |
| **Repository** | https://github.com/Aad1803/CampusMarket |
| **Version** | 1.0.0 (prototype) |

> Items in square brackets are placeholders to complete before submission.

---

## 1. Abstract

CampusMarket is a mobile application that lets university students buy and sell items to each other. Existing general marketplaces are crowded, anonymous and unsuited to a campus where students want to deal with other students nearby. CampusMarket ties every account to a university, shows listings in a simple category-based feed, and lets a buyer start a conversation with a seller from any listing. The application is written in Flutter and uses Firebase Authentication and Cloud Firestore as its backend, so a single code base can be extended to Android, iOS and the web (the prototype is configured and intended for Android). This report describes the problem, requirements, design, implementation, testing approach and the known limitations of the current prototype, and proposes the work needed to turn it into a production service.

## 2. Introduction and motivation

Students regularly need to buy and sell textbooks, electronics, furniture and tickets, especially at the start and end of a term. They currently rely on social-media groups, flyers and large public marketplaces. These channels have three problems:

1. **No trust signal.** Listings come from strangers with no link to the buyer's campus.
2. **Poor discoverability.** Items are buried in unstructured group posts rather than browsable by category.
3. **Scattered communication.** Negotiation happens in separate chat apps, detached from the listing.

CampusMarket addresses these by tying each user to a university, organizing items by category and condition, and keeping the buyer-seller conversation attached to the listing it is about.

## 3. Objectives

1. Let a student create an account, sign in, stay signed in, and sign out.
2. Let a seller publish, edit and view their own listings with photos.
3. Let students browse listings from other students and filter them by category.
4. Let a buyer and seller exchange text and photo messages about a listing in real time.
5. Provide a profile with basic statistics, editing, saved items and password reset.
6. Deliver one Flutter code base, running on Android in this prototype and structured so that iOS and the web can be added.

## 4. Requirements

### 4.1 Functional requirements

| ID | Requirement |
|---|---|
| FR-1 | The system shall let a user register with name, email, password and university. |
| FR-2 | The system shall validate registration input (all fields present, valid email, password of at least 6 characters, matching confirmation) and prevent duplicate accounts for the same email. |
| FR-3 | The system shall let a registered user sign in and shall remember the session between launches. |
| FR-4 | The system shall let a user log out, clearing the stored session. |
| FR-5 | The system shall let a user create a listing with at least one photo, name, price, description, category and condition. |
| FR-6 | The system shall let a user edit a listing they own. |
| FR-7 | The system shall list the signed-in user's own listings with their status. |
| FR-8 | The system shall show other users' listings in a feed and filter them by category. |
| FR-9 | The system shall show a listing's details, photos and seller information. |
| FR-10 | The system shall let a buyer open a chat with a seller from a listing, creating exactly one chat per buyer, seller and product. |
| FR-11 | The system shall deliver text and photo messages in real time and keep per-user unread counts. |
| FR-12 | The system shall separate a user's chats into Buying and Selling lists. |
| FR-13 | The system shall show a profile with listing statistics, let the user edit it, show saved items, and send a password-reset email. |
| FR-14 | The system shall let the user search for their university by typing part of its name. |

### 4.2 Non-functional requirements

| ID | Requirement |
|---|---|
| NFR-1 | Usability: the main flows (browse, list an item, message a seller) shall be reachable from the bottom navigation bar in at most three taps. |
| NFR-2 | Portability: one code base for mobile platforms. *(Android is working; iOS and web need further configuration, see 8.6.)* |
| NFR-3 | Responsiveness: lists and chats update without manual refresh where Firestore streams are used. |
| NFR-4 | Security: credentials shall not be stored in plain text, and users shall only be able to modify their own data. *(Not yet met; see section 8.)* |
| NFR-5 | Maintainability: code organized by feature, documented in the developer guide. |

## 5. System design

### 5.1 Architecture

The app is a client-heavy design. The Flutter client talks directly to Firebase services; there is no custom server.

```mermaid
flowchart LR
  subgraph Device["Flutter app (Android / iOS / Web)"]
    UI["Screens in lib/"]
    State["Global user state and SharedPreferences session"]
    UI --- State
  end
  UI -->|"sign up, password reset"| Auth["Firebase Authentication"]
  UI -->|"read and write"| FS[("Cloud Firestore")]
  FS --- U["users"]
  FS --- P["products"]
  FS --- C["chats and messages"]
```

### 5.2 Navigation

After launch the app shows the Sign In screen, or the main screen if a saved session exists. The main screen has four tabs.

```mermaid
flowchart TD
  Start(["Launch"]) --> Saved{"Saved session?"}
  Saved -- no --> SignIn["Sign In"]
  SignIn <--> SignUp["Sign Up and University search"]
  SignIn --> Main
  SignUp --> Main
  Saved -- yes --> Main["Main screen with bottom navigation"]
  Main --> Home["Home: feed and categories"]
  Main --> Sell["Sell: my listings"]
  Main --> Msg["Messages: Buying and Selling"]
  Main --> Prof["Profile"]
  Home --> Detail["Product detail"]
  Detail --> Chat["Chat screen"]
  Msg --> Chat
  Sell --> Create["Create or edit listing"]
  Prof --> Saved2["Saved items"]
  Prof --> Edit["Edit profile"]
```

### 5.3 Data model

Cloud Firestore stores three collections. Photos are stored as Base64 text inside the documents (see section 8 for the consequences).

```mermaid
erDiagram
  USERS ||--o{ PRODUCTS : sells
  USERS ||--o{ CHATS : takes_part_in
  PRODUCTS ||--o{ CHATS : is_discussed_in
  CHATS ||--o{ MESSAGES : contains
  USERS {
    string userId
    string name
    string email
    string university
    string bio
    string createdAt
  }
  PRODUCTS {
    string productId
    string name
    double price
    string description
    string category
    string condition
    list images
    string status
    string userId
    timestamp createdAt
  }
  CHATS {
    string chatId
    string productId
    string buyerId
    string sellerId
    list participants
    string lastMessage
    map unread
  }
  MESSAGES {
    string messageId
    string senderId
    string type
    string text
    string imageBase64
    timestamp createdAt
  }
```

The chat identifier is built as `{productId}_{uidA}_{uidB}` with the two user ids sorted, so the same two users discussing the same product always resolve to the same chat, whichever of them opens it first. A complete field-by-field description is in the [developer guide](developer_guide.md#5-data-model).

### 5.4 Technology choices

| Choice | Reason |
|---|---|
| Flutter (Dart 3) | One code base for several platforms; fast UI development. |
| Firebase Authentication | Managed account creation and password reset. |
| Cloud Firestore | Real-time listeners (`snapshots()`) give live chats and unread counts with no server code. |
| `shared_preferences` | Persist the signed-in user between launches. |
| `image_picker` | Pick photos from the gallery or camera. |
| `intl` | Date and time formatting in chats. |

## 6. Implementation summary

The source is about 6,100 lines of Dart (excluding a generated list of universities) organized by feature in `lib/`:

| Module | Main files | Responsibility |
|---|---|---|
| Authentication | `sign_in.dart`, `sign_up_screen.dart`, `uni_seach_screen.dart` | Registration, login, university picker |
| Home | `home_screen.dart`, `product_detail_screen.dart` | Feed, category filter, product detail, start chat |
| Sell | `sell_screen.dart`, `create_product_screen.dart`, `product_model.dart` | My listings, create and edit listing |
| Messages | `chat_list_screen.dart`, `chat_screen.dart` | Inboxes, chat service, text and image messages |
| Profile | `profile_screen.dart` | Profile, edit profile, saved items, settings dialogs |
| Shared | `const.dart`, `uni_list.dart`, `nav_bar_screen.dart`, `main.dart` | Theme, categories, global user, university data, navigation, entry point |

Notable implementation points:

- **Session handling.** After a successful login the user's data is stored in a global `user` map and serialized to `SharedPreferences`; `main()` restores it before the first screen is shown.
- **Chat service.** `ChatService` creates chats with deterministic ids, writes messages in the `messages` subcollection, and increments the receiver's `unread` counter with `FieldValue.increment`. Opening a chat resets the reader's counter to zero.
- **Images.** The product form compresses photos only to 80% JPEG quality on selection. Chat images are limited to 700 KB so that, after Base64 expansion, the document stays under Firestore's 1 MiB limit.
- **University search.** A bundled list of universities is filtered locally as the user types.

## 7. Testing

A test plan following the course template is provided in [`Test_Plan.docx`](Test_Plan.docx). It defines goals, scope, tools and environment, schedule, and 38 test cases in six groups:

| Group | Cases | Covers |
|---|---|---|
| 3.1 Sign up, sign in, session | TC-AUTH-01 to 12, TC-UNI-01 | Validation, duplicate accounts, persistence, log out, university search |
| 3.2 Selling | TC-SELL-01 to 05 | Create and edit listing, validation, image size, My Listings |
| 3.3 Browsing | TC-HOME-01 to 05 | Feed, category filter, search, product detail, empty feed |
| 3.4 Messages | TC-MSG-01 to 07 | Chat creation and de-duplication, text and image messages, unread counts, Buying and Selling lists |
| 3.5 Profile | TC-PRF-01 to 05 | Statistics, edit profile, saved items, password reset, menu |
| 3.6 Security and reliability | TC-SEC-01, 02, TC-NET-01 | Authorization rules, credential storage, offline behavior |

Test cases were derived from a review of the source code. Where the review showed that a case would currently fail, the plan marks it with a "Known issue" note. The table below summarizes the expected outcome from code review; the right-hand column is to be completed after the cases are run on a device.

| Test | Expected outcome on current code | Actual result |
|---|---|---|
| TC-AUTH-01 Register | Account created; plain-text password is also written to Firestore (fails the "no password stored" check) | [fill in] |
| TC-AUTH-02 to 06 Registration validation | Pass | [fill in] |
| TC-AUTH-07 Sign in with a newly registered account | Fails (see 8.1) | [fill in] |
| TC-AUTH-08, 10 Unknown account, empty fields | Pass | [fill in] |
| TC-AUTH-11, 12 Session persistence, log out | Pass for a session that exists | [fill in] |
| TC-SELL-01, 02, 05 Create listing, validation, My Listings | Pass | [fill in] |
| TC-SELL-03 Large photos | Fails (no size check) | [fill in] |
| TC-HOME-01, 02, 04, 05 Feed, filter, detail, empty | Pass | [fill in] |
| TC-HOME-03 Search | Fails (search bar not connected) | [fill in] |
| TC-MSG-01, 03, 05, 06, 07 | Pass | [fill in] |
| TC-PRF-03 Save a product | Fails (heart does not write to Firestore) | [fill in] |
| TC-SEC-01, 02 Rules, credential storage | Fail (see 8.2 and 8.3) | [fill in] |

The code could not be built or run in the environment where this report was prepared, so no pass/fail results are claimed here beyond the code-review expectations above.

## 8. Known limitations

These were found during code review. They are listed honestly because they determine what must be fixed before real users rely on the app.

### 8.1 Sign-in is not connected to Firebase Authentication

Registration creates a Firebase Authentication account, but the Sign In screen does not use Firebase Authentication. It looks up the user document in Firestore by email and compares the typed password with a field named `passport`, which registration never writes. The screen text also asks for a "passport number". As a result, an account created through the app cannot sign in again after logging out. A user stays signed in after registering only because the session is cached locally. The "Forgot Password?" button on the Sign In screen has no action. The password-reset email in Profile, Settings reads the address from the Firebase Authentication session, so it only works in a session that Firebase Authentication knows about (for example right after registering); otherwise it reports "No email address is available."

### 8.2 Passwords are stored in plain text

Registration writes the typed password to the user's Firestore document, directly beneath a code comment saying not to. Creating a listing also copies the whole cached `user` object, including the password, into the product document, and product documents are readable by every user of the feed. Edit Profile likewise re-saves the password into the local cache.

### 8.3 No Firestore security rules in the repository

Without rules that restrict reads and writes, the effective security of the database depends entirely on whatever is configured in the Firebase console. A recommended rule set and the migration it requires are given in the developer guide.

### 8.4 Base64 images in Firestore

Photos are stored as Base64 strings inside Firestore documents, which are limited to 1 MiB. The listing form has no size check, so several large photos will make the save fail, and every feed load downloads all photos of all listings. Firebase Storage (already a declared dependency) is the intended replacement.

### 8.5 Features not yet functional

- The **Search products** bar on Home does not filter anything.
- The **heart** button on the product page only changes its colour on screen and does not save the product. Saved Items can therefore only show products whose ids are already in the user's `favoriteProductIds`, and it can only remove them.
- **Long-press, Delete** on a chat message hides it on the current screen only; it is not deleted from the database.
- **Settings, Help & Support and About** in the Profile menu are simple information dialogs (Settings offers only the password-reset email), and **My University** opens Edit Profile. They are functional but minimal.

### 8.6 Other issues

- **Platform support.** `DefaultFirebaseOptions.currentPlatform` throws an `UnsupportedError` on iOS because no iOS Firebase app was configured (there is no `GoogleService-Info.plist`), so the app cannot start on iOS. The listing form, the Sell screen and the chat screen import `dart:io`, which is unavailable in browsers, so photo features are not expected to work on the web. Android is the only fully supported platform.
- The product detail screen builds its own chat document, without the `unread` and `participantsMap` fields that `ChatService` sets, so chats started from there are shaped differently.
- Editing a listing resets its `createdAt` and `status`.
- The Home feed loads every other user's listings in one query with no pagination.
- Home inserts "All" into the shared categories list each time it is created.
- The Edit Profile username-uniqueness check queries by `userId`, so duplicate usernames are not detected.
- A debug "log out" floating button remains on the Home screen, a counter demo (`MyHomePage`) remains in `main.dart`, `lib/homescreen/chat_list_screen.dart` is empty, and the app title is still "Flutter Stateful Clicker Counter".
- `firebase_core` and `http` are imported by code but are not listed in `pubspec.yaml`; `firebase_core` is resolved transitively. Several declared Firebase packages (`firebase_storage`, `cloud_functions`, `firebase_messaging`, `firebase_remote_config`, `firebase_database`) are unused.
- There are no automated tests.

## 9. Future work

In order of priority:

1. **Authentication and security.** Sign in with `FirebaseAuth.signInWithEmailAndPassword`, stop storing passwords, remove the embedded `user` copy from products, and deploy Firestore security rules.
2. **Image storage.** Upload photos to Firebase Storage, store only URLs in Firestore, and compress on the client.
3. **Complete the unfinished features.** Product search, saving products from the detail page, delete and mark-as-sold for listings, forgot-password on the Sign In screen.
4. **Scalability.** Paginate the feed, add Firestore indexes for category and university queries, and filter the feed by the user's university.
5. **Quality.** Unit and widget tests, an `integration_test` suite from the test plan, a CI workflow running `flutter analyze` and `flutter test`.
6. **Product features.** Push notifications for new messages, ratings and reviews, report/block, and email verification with university domains to confirm student status.

## 10. Conclusion

CampusMarket demonstrates the complete core loop of a campus marketplace: create an account, list an item with photos, browse other students' listings, and negotiate with the seller in a real-time chat, on top of a serverless Firebase backend and a single Flutter code base. The prototype's weaknesses are concentrated in authentication, data security and a few unfinished screens, all of which are identified above with a concrete path to fix them.

## 11. Contributions

[Describe each team member's contributions here, or state that the project was completed individually by Aadesh Kaklotar.]

## 12. References

- Flutter documentation, https://docs.flutter.dev
- Firebase documentation for Authentication and Cloud Firestore, https://firebase.google.com/docs
- Cloud Firestore quotas and limits (1 MiB maximum document size), https://firebase.google.com/docs/firestore/quotas
- Firebase Security Rules for Cloud Firestore, https://firebase.google.com/docs/firestore/security/get-started

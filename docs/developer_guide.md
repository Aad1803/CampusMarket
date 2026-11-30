# CampusMarket Developer Guide

This guide is for people who will maintain or extend CampusMarket. It explains how to build and run the app, how the code is organized, how data is stored, how the main features work, what is known to be broken, and the recommended order in which to fix things.

**Contents**

1. [Overview](#1-overview)
2. [Getting started](#2-getting-started)
3. [Platforms and Firebase setup](#3-platforms-and-firebase-setup)
4. [Code structure and architecture](#4-code-structure-and-architecture)
5. [Data model](#5-data-model)
6. [Key flows](#6-key-flows)
7. [Common maintenance tasks](#7-common-maintenance-tasks)
8. [Testing](#8-testing)
9. [Security hardening plan](#9-security-hardening-plan)
10. [Known issues and technical debt](#10-known-issues-and-technical-debt)
11. [Building a release](#11-building-a-release)

---

## 1. Overview

| | |
|---|---|
| Language / framework | Dart 3 (`sdk: ^3.0.0`), Flutter (Material) |
| Backend | Firebase Authentication, Cloud Firestore (no custom server, no Cloud Functions in use) |
| Firebase project | `campusmarket-742ab` |
| Android application id | `com.example.campusmarket` |
| State management | None beyond `StatefulWidget` and `setState`, plus one global `user` map |
| Navigation | Imperative `Navigator.push` / `pushReplacement`, bottom navigation bar |
| Lints | `flutter_lints` (`analysis_options.yaml`) |
| Version | `1.0.0+1` |

The project was started in FlutLab (an online Flutter IDE), which explains the generated `README`, the placeholder app title, and the comments in `firebase_options.dart`.

---

## 2. Getting started

### Prerequisites

- Flutter SDK, stable channel, with Dart 3 or newer: https://docs.flutter.dev/get-started/install
- Android Studio (or just the Android SDK command-line tools) and an Android emulator or a phone with USB debugging
- An editor with the Flutter/Dart plugin (VS Code or Android Studio)

Check your setup with `flutter doctor`.

### Run

```bash
git clone https://github.com/Aad1803/CampusMarket.git
cd CampusMarket
flutter pub get
flutter run            # pick the Android device when asked
```

The repository includes the Firebase client configuration of the project's Firebase app, so the app talks to that backend immediately. If you do not control that Firebase project, create your own (next section) before you start testing, so you do not write test data into it.

### Useful commands

```bash
flutter analyze        # static analysis with flutter_lints
dart format lib        # format the code
flutter test           # there are currently no tests (see section 8)
flutter build apk      # build an Android APK (see section 11)
```

> The documents in this repository were prepared without a Flutter SDK available, so the build and analyzer output has not been recorded here. Run `flutter analyze` first and fix anything it reports on your Flutter version.

---

## 3. Platforms and Firebase setup

### 3.1 What works where

| Platform | Status |
|---|---|
| Android | Supported. Config in `android/app/google-services.json` and `lib/firebase_options.dart` (`android`). |
| iOS | **Not working.** `DefaultFirebaseOptions.currentPlatform` throws `UnsupportedError` for iOS because no iOS Firebase app was registered. Needs `GoogleService-Info.plist` and iOS options (below). |
| Web | Firebase options exist (`web`), but `sell_screen.dart`, `create_product_screen.dart` and `chat_screen.dart` import `dart:io` and use `File`, which is unavailable in browsers. Photo features would need to use `XFile.readAsBytes()` and `Image.memory` only. |
| macOS / Windows / Linux | Not configured. |

### 3.2 Using your own Firebase project

1. Create a project in the [Firebase console](https://console.firebase.google.com).
2. **Authentication**, Sign-in method: enable **Email/Password**.
3. **Firestore Database**: create a database (start in production mode, then add the rules in [section 9](#9-security-hardening-plan)).
4. Install the tools and regenerate the configuration from the repository root:

   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure        # choose your project and the platforms (android, ios, web)
   ```

   This overwrites `lib/firebase_options.dart` and creates `android/app/google-services.json` (and `ios/Runner/GoogleService-Info.plist` if you select iOS).
5. If you change `applicationId` (recommended, it is still `com.example.campusmarket`), register the Android app in Firebase with the new id and download a new `google-services.json`.
6. Run `flutter run`.

### 3.3 About the committed Firebase files

`google-services.json` and `firebase_options.dart` contain client identifiers, not secrets. They are meant to ship inside the app. They do mean that **anyone can talk to the Firebase project**, so the only protection for the data is Firebase Authentication plus Firestore Security Rules. This repository currently has no rules file; see section 9.

---

## 4. Code structure and architecture

```
lib/
├── main.dart                         Entry point
├── firebase_options.dart             Generated Firebase config (android, web)
├── constant/
│   ├── const.dart                    Colors, category list, global `user`, session helpers
│   └── uni_list.dart                 Generated list of universities (~18,800 lines, data only)
├── authentication/
│   ├── sign_in.dart                  SignInScreen
│   ├── sign_up_screen.dart           SignUpScreen
│   └── uni_seach_screen.dart         UniversitySearchField (autocomplete over uni_list)
├── navbar_screen/
│   └── nav_bar_screen.dart           NavbarScreen: bottom bar with 4 tabs
├── homescreen/
│   ├── home_screen.dart              HomeScreen: feed, category chips, search field
│   ├── product_detail_screen.dart    Product detail, "Message Seller"
│   └── chat_list_screen.dart         EMPTY file (delete it)
├── sellscreen/
│   ├── sell_screen.dart              SellScreen: current user's listings
│   ├── create_product_screen.dart    Create and edit listing form
│   └── product_model.dart            ProductModel (not referenced by any screen; screens use raw maps)
├── messages/
│   ├── chat_list_screen.dart         MessagesScreen: Buying / Selling tabs
│   └── chat_screen.dart              ImageService, ChatService, ChatScreen, MessageOwnerButton (unused)
└── profile/
    └── profile_screen.dart           ProfileScreen, edit profile, settings, saved items
```

### 4.1 App start

`main()` initializes Firebase with `DefaultFirebaseOptions.currentPlatform`, calls `loadUser()` to restore the cached user from `SharedPreferences`, then runs `MyApp`. `MyApp` shows `NavbarScreen` if `isLoggedIn` is true and `SignInScreen` otherwise.

### 4.2 Global state

`lib/constant/const.dart` holds the only shared state:

- `Map<String, dynamic> user`: the signed-in user's data (fields in section 5.1).
- `bool isLoggedIn`.
- `saveUser(map)`: sets `user`, sets `isLoggedIn`, and writes both to `SharedPreferences` (`isLoggedIn`, `user` as JSON).
- `loadUser()` and `logoutUser()`.
- `categories`: the 15 category names (a mutable global list, see section 10).

Screens read `user['userId']`, `user['name']` and so on directly. Everything else is local `State` and Firestore streams. Screens use raw `Map<String, dynamic>` instead of model classes (`ProductModel` exists but nothing uses it). If the app grows, introduce typed models and a state-management solution (Provider or Riverpod) rather than extending the global map.

### 4.3 Screens and data access

| Screen | Reads | Writes |
|---|---|---|
| `SignUpScreen` | Firebase Auth | Auth user; `users/{uid}` |
| `SignInScreen` | `users` where `email ==` | local session only |
| `HomeScreen` | `products` where `userId !=` current user (one-time `get()`) | none |
| `ProductDetailScreen` | passed-in product map | `chats/{chatId}` (creates if missing) |
| `SellScreen` | `products` where `userId ==` current user (`get()`) | none |
| `CreateProductScreen` | `products` where `productId ==` (edit mode) | `products/{id}` create or update |
| `MessagesScreen` | `chats` where `participants` array-contains uid (`snapshots()`, sorted on the client) | none |
| `ChatScreen` | `chats/{id}` and `chats/{id}/messages` (`snapshots()`) | messages, chat summary, unread counters |
| `ProfileScreen` | `users/{uid}` (`snapshots()`), own `products` | `users/{uid}`; Firebase Auth password reset |

The chat list sorts in memory, so no composite Firestore index is needed for any current query.

---

## 5. Data model

Cloud Firestore, three top-level collections.

### 5.1 `users/{uid}`

The document id is the Firebase Authentication uid.

| Field | Type | Notes |
|---|---|---|
| `userId` | string | Same as the document id. |
| `name` | string | Full name at sign-up; overwritten by the username in Edit Profile. |
| `email` | string | Lower-cased at sign-up. |
| `university` | string | Chosen from `uni_list.dart`. |
| `createdAt` | string | ISO-8601 string (not a Timestamp). |
| `password` | string | **Defect: plain-text password.** Remove (section 9). |
| `bio` | string | Optional, set in Edit Profile. |
| `usernameLower` | string | Optional, set in Edit Profile. |
| `favoriteProductIds` | array of string | Saved Items; the app can currently only remove entries. |

### 5.2 `products/{productId}`

| Field | Type | Notes |
|---|---|---|
| `productId` | string | Same as the document id (auto-generated). |
| `name`, `description` | string | |
| `price` | number | Double. |
| `category` | string | One of `categories`. |
| `condition` | string | `New`, `Like New`, `Good`, `Fair`. |
| `images` | array of string | **Base64-encoded image bytes**, not URLs. |
| `sellerName`, `sellerUniversity` | string | Denormalized from the user. |
| `userId` | string | Seller's uid. |
| `status` | string | `available` on creation; no other value is set yet. |
| `createdAt` | timestamp | Server timestamp. Reset on edit (defect). |
| `user` | map | **Defect:** full copy of the seller's `user` map, including the password. `ChatService.openChat` reads `product['user']['userId']` and falls back to `product['userId']`. |

Firestore documents are limited to 1 MiB, so the total size of `images` is the main limit on a listing.

### 5.3 `chats/{chatId}`

`chatId = {productId}_{uidA}_{uidB}` where the two uids are sorted alphabetically. See `ChatService.buildChatId`.

| Field | Type | Notes |
|---|---|---|
| `chatId`, `productId`, `productTitle`, `productImage` | string | `productImage` is the first product image (Base64). |
| `buyerId`, `sellerId` | string | |
| `buyerName`, `sellerName` | string | Only set by `ChatService`. |
| `participants` | array of string | `[buyer, seller]`; used for access and the chat-list query. |
| `participantsMap` | map | `{uid: true}`; only set by `ChatService`. |
| `buyerTag`, `sellerTag` | string | `buy` and `sell`; the Buying/Selling tab filter. |
| `lastMessage`, `lastMessageType`, `lastMessageAt`, `lastSenderId` | | Summary for the chat list. Photos set `lastMessage` to a camera-emoji "Photo" label. |
| `unread` | map | `{uid: count}`; only set by `ChatService`. Incremented for the receiver on each message, reset to 0 when the receiver opens the chat. |
| `createdAt`, `updatedAt` | timestamp | |

### 5.4 `chats/{chatId}/messages/{messageId}`

| Field | Type | Notes |
|---|---|---|
| `messageId`, `clientId` | string | |
| `senderId` | string | |
| `type` | string | `text` or `image`. |
| `text` | string or null | |
| `imageBase64` | string | Present when `type == 'image'`; raw bytes limited to 700 KB. |
| `createdAt` | timestamp | |
| `readBy` | map | `{senderId: true}`. |

---

## 6. Key flows

### 6.1 Sign up (`sign_up_screen.dart`)

1. Validate: all fields non-empty, email contains `@` and a dot, password at least 6 characters, confirmation equal.
2. `FirebaseAuth.createUserWithEmailAndPassword`.
3. Write `users/{uid}` with `university`, `userId`, `name`, `email`, `password` (defect), `createdAt`.
4. `saveUser(userData)`, then `Navigator.pushReplacement` to `NavbarScreen`.
5. `FirebaseAuthException` codes are mapped to readable messages (`email-already-in-use`, `invalid-email`, `weak-password`, `operation-not-allowed`, `network-request-failed`).

### 6.2 Sign in (`sign_in.dart`)

1. Query `users` where `email == typed email`.
2. Compare `userData['passport']` with the typed password. **Registration never writes `passport`**, so accounts created in the app cannot pass this check.
3. On success `saveUser(userData)` and navigate to `NavbarScreen`.

Firebase Authentication is not used here, so `FirebaseAuth.instance.currentUser` is null after a Firestore-only sign-in. `ProfileScreen`'s password reset depends on `currentUser`. The fix is in section 9.

### 6.3 Create or edit a listing (`create_product_screen.dart`)

- Pick photos with `ImagePicker.pickMultiImage(imageQuality: 80)`.
- Validate (photo present, name, price greater than 0, description, category, condition).
- **Create:** `collection('products').doc()` to get an id, Base64-encode each image, then `set` the document with `status: 'available'` and `createdAt: serverTimestamp`.
- **Edit** (`isFromEdit: true`): query by `productId`, Base64-encode again, and `update` the first match.

### 6.4 Start a chat (`product_detail_screen.dart`, `messages/chat_screen.dart`)

"Message Seller" calls `_openChat()` in `product_detail_screen.dart`, which builds the id the same way as `ChatService.buildChatId`, creates the chat document if it does not exist, and navigates to `ChatScreen`. The newer `ChatService.openChat` does the same with more fields and a check against messaging yourself, but is currently used only by the unused `MessageOwnerButton`. **Consolidate on `ChatService.openChat`.**

### 6.5 Messaging (`ChatService`, `ChatScreen`)

- Text: write the message in the `messages` subcollection and update the chat summary and the receiver's counter with `FieldValue.increment(1)`.
- Image: `ImageService.toBase64` throws if the file is larger than 700 KB, otherwise stores the Base64 string in the message.
- Opening a chat calls `markRead` to set `unread.{myUid}` to 0.
- Messages are shown from a `snapshots()` listener; long-press then Delete only removes the message from the in-memory list.

---

## 7. Common maintenance tasks

**Add or rename a category.** Edit `categories` in `lib/constant/const.dart`. `HomeScreen` currently inserts `"All"` at index 0 of that same list (`newCategories = categories`), so index 0 means "All" at runtime. Existing products keep the old category string.

**Add a field to listings.** Add the form control and validation in `create_product_screen.dart`, include the field in both the create `set` and the edit `update`, display it in `product_detail_screen.dart`, and update `ProductModel` if you start using it.

**Change the theme.** Colors are constants at the top of `const.dart` (`themeColor` is `0xFF2F69EC`). `ThemeData` in `main.dart` still uses `primarySwatch: Colors.blue`.

**Update the university list.** `lib/constant/uni_list.dart` is plain data: a `List<Map<String, dynamic>> uni` whose entries have the keys `name`, `country`, `alpha_two_code`, `domains`, `web_pages` and `state-province` (the layout of a public worldwide university dataset). `uni_seach_screen.dart` filters on `name`. To restrict the app to some universities, filter `uni` before use. The `domains` field (for example `marywood.edu`) can be used later to check that a sign-up email belongs to the chosen university.

**Rename the app.** Change `_title` in `main.dart` (currently "Flutter Stateful Clicker Counter"), `name`/`description` in `pubspec.yaml`, the Android label in `AndroidManifest.xml` (currently `campusmarket`), and the web title and manifest name in `web/index.html` and `web/manifest.json` (currently `click_counter`).

**Remove dead code.** `MyHomePage` in `main.dart`, `lib/homescreen/chat_list_screen.dart` (empty), the debug logout floating button in `home_screen.dart`, and unused packages in `pubspec.yaml`.

---

## 8. Testing

There are no automated tests in the repository. The manual test plan is in [`Test_Plan.docx`](Test_Plan.docx) (38 test cases with IDs such as `TC-AUTH-01`). Use it as the regression checklist.

Recommended next steps:

1. Run `flutter analyze` and clear the warnings.
2. Use the **Firebase Local Emulator Suite** (Auth and Firestore) or a separate Firebase project for testing, never the production project.
3. Add unit tests for pure logic: `ChatService.buildChatId` (order independence), the validation rules in sign-up and the listing form (extract them into functions first), and `ImageService` size limits.
4. Add widget tests for sign-in/sign-up validation messages and the empty states.
5. Automate the happy paths from the test plan with the `integration_test` package (sign up, publish listing, message seller from a second account).

---

## 9. Security hardening plan

Do these in order; later steps depend on earlier ones.

### Step 1. Make sign-in use Firebase Authentication

Replace the Firestore lookup in `sign_in.dart` with:

```dart
final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
  email: email, password: password);
final doc = await FirebaseFirestore.instance
    .collection('users').doc(cred.user!.uid).get();
await saveUser(doc.data()!);
```

Change the UI text from "passport number" to "password", wire the "Forgot Password?" button to `sendPasswordResetEmail`, and use `FirebaseAuth.instance.authStateChanges()` (or `currentUser`) instead of the `isLoggedIn` flag in `main.dart`. On log out call `FirebaseAuth.instance.signOut()` as well as `logoutUser()`.

### Step 2. Stop storing and spreading the password

- Remove `'password': ...` from the user document in `sign_up_screen.dart` and from `userData` in `profile_screen.dart` (Edit Profile).
- Remove `'user': user` from the product document in `create_product_screen.dart`. Store only what is needed (`userId`, `sellerName`, `sellerUniversity` already exist) and change `ChatService.openChat` to read `product['userId']` only.
- **Existing data:** delete the `password` field from every document in `users`, and the `user` field from every document in `products`, in the Firebase console or with a one-off admin script. Because passwords were readable, consider the passwords of existing accounts compromised: ask those users to reset them.

### Step 3. Deploy Firestore security rules

Add a `firestore.rules` file and deploy it with the Firebase CLI. A reasonable starting point (**untested; verify in the emulator before deploying**):

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    match /users/{uid} {
      allow read, write: if request.auth != null && request.auth.uid == uid;
    }

    match /products/{id} {
      allow read: if request.auth != null;
      allow create: if request.auth != null
                    && request.resource.data.userId == request.auth.uid;
      allow update, delete: if request.auth != null
                            && resource.data.userId == request.auth.uid;
    }

    match /chats/{chatId} {
      allow read, update: if request.auth != null
                          && request.auth.uid in resource.data.participants;
      allow create: if request.auth != null
                    && request.auth.uid in request.resource.data.participants;

      match /messages/{messageId} {
        allow read, create: if request.auth != null
          && request.auth.uid in
             get(/databases/$(database)/documents/chats/$(chatId)).data.participants;
      }
    }
  }
}
```

These rules require Step 1, because the app's current Firestore-only sign-in has no `request.auth`. The username-uniqueness check in Edit Profile queries other users' documents and will be blocked by the `users` rule; implement uniqueness with a separate `usernames/{usernameLower}` collection instead.

### Step 4. Move photos to Firebase Storage

`firebase_storage` is already a dependency. Upload each image to `products/{productId}/{n}.jpg` (and `chats/{chatId}/{messageId}.jpg`), store the download URL in Firestore, display with `Image.network`, and add Storage rules restricting writes to the owner. This removes the 1 MiB limit and makes the feed load much faster. Existing Base64 listings need a migration or can be shown with a fallback.

### Step 5. Smaller hardening

- Validate input server-side with rules where practical (price greater than 0, string lengths).
- Require email verification (`sendEmailVerification`) and consider restricting sign-up to university email domains.
- Add Firebase App Check.

---

## 10. Known issues and technical debt

| # | Issue | Where | Suggested fix |
|---|---|---|---|
| 1 | Sign-in compares a nonexistent `passport` field and does not use Firebase Auth; UI says "passport number" | `authentication/sign_in.dart` (~lines 198-240) | Section 9, step 1 |
| 2 | Plain-text password written to Firestore and cached locally | `sign_up_screen.dart` (~line 410), `profile_screen.dart` (~line 569) | Section 9, step 2 |
| 3 | Seller's whole `user` map (with password) stored in every product | `create_product_screen.dart` (`'user': user`) | Section 9, step 2 |
| 4 | No Firestore rules in repo | n/a | Section 9, step 3 |
| 5 | Photos stored as Base64 in Firestore; no size check in listing form; feed downloads all photos | `create_product_screen.dart`, `home_screen.dart` | Section 9, step 4 |
| 6 | Search field has a controller but no filtering | `home_screen.dart` (`searchController`) | Filter `filteredProducts` by name/description on change |
| 7 | Heart on product detail toggles a local boolean only; nothing is written to `favoriteProductIds` | `product_detail_screen.dart` (`isFavorite`) | `FieldValue.arrayUnion` / `arrayRemove` on `users/{uid}`; initialize from the user document |
| 8 | "Forgot Password?" has an empty `onPressed` | `sign_in.dart` (~line 181) | `sendPasswordResetEmail` |
| 9 | Product detail creates chats itself, without `unread`, `participantsMap`, names, or the self-message check; `ChatService.openChat` and `MessageOwnerButton` unused | `product_detail_screen.dart` (~lines 55-100), `chat_screen.dart` | Call `ChatService.openChat` |
| 10 | Editing a listing resets `createdAt` and `status` | `create_product_screen.dart` (~line 325, update) | Do not write those fields on update |
| 11 | Home inserts `"All"` into the shared `categories` list in every `initState` | `home_screen.dart` (`newCategories.insert`) | Copy the list (`[...categories]`) once, or keep "All" separate |
| 12 | Username-uniqueness query uses `userId`, not the username | `profile_screen.dart` (~line 540) | Query `usernameLower`, or use a `usernames` collection |
| 13 | Edit Profile writes the username into `name` (and the username field mixes with full name) | `profile_screen.dart` | Separate `username` and `name` fields |
| 14 | Delete on a chat message only removes it from memory | `chat_screen.dart` (~line 640) | Delete the Firestore document, or remove the option |
| 15 | Home loads all listings from all other users, unpaginated | `home_screen.dart` | `limit()` plus pagination; filter by university |
| 16 | No way to delete a listing or mark it as sold; `status` is always `available` | `sell_screen.dart` ("Edit / Delete menu later" comment) | Add actions that update `status` or delete the document |
| 17 | iOS Firebase options missing; `dart:io` used in three screens (breaks web) | `firebase_options.dart`, `sell_screen.dart`, `create_product_screen.dart`, `chat_screen.dart` | Section 3 |
| 18 | `firebase_core` and `http` imported but not in `pubspec.yaml`; `http` unused; `firebase_storage`, `cloud_functions`, `firebase_messaging`, `firebase_remote_config`, `firebase_database` unused | `pubspec.yaml` | Add `firebase_core`; remove unused packages (or start using Storage) |
| 19 | Demo leftovers: `MyHomePage` counter, empty `homescreen/chat_list_screen.dart`, debug logout FAB on Home, app title "Flutter Stateful Clicker Counter", FlutLab README (replaced) | `main.dart`, `home_screen.dart` | Delete / rename |
| 20 | Raw `print` calls and exception text (`'$e'`) shown to users | various | Use `debugPrint` and friendly messages |
| 21 | `createdAt` for users stored as an ISO string, for products as a Timestamp | `sign_up_screen.dart` | Use `FieldValue.serverTimestamp()` consistently |
| 22 | `ProductModel` unused; screens use raw maps | `sellscreen/product_model.dart` | Introduce typed models |
| 23 | No tests, no CI | n/a | Section 8 |

---

## 11. Building a release

1. **Change the application id** from `com.example.campusmarket` in `android/app/build.gradle.kts` (`namespace` and `applicationId`) and register the new id in Firebase (section 3.2).
2. **Create a signing key** and a `android/key.properties` file (listed in `.gitignore`; never commit keystores or this file), and configure `signingConfigs` in `android/app/build.gradle.kts`.
3. **Build:**

   ```bash
   flutter build apk --release          # for installing directly
   flutter build appbundle --release    # for Google Play
   ```
4. Set the app name and icon (`android/app/src/main/AndroidManifest.xml`, `assets/logo.png`), and bump `version:` in `pubspec.yaml` for each release.
5. Before publishing, complete at least steps 1 to 3 of section 9.

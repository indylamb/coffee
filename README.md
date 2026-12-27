# Coffee

Long letters for a small circle. A calm, closed-circle iPhone app for long-form life updates with photos, video and voice notes. No counts, no likes, no timestamps.

Design source of truth: the Coffee app design canvas (App page). The tokens there live in `Coffee/Theme/Theme.swift`.

## Run it

You need a Mac with Xcode 15.3 or newer.

```sh
brew install xcodegen      # once
xcodegen                   # makes Coffee.xcodeproj from project.yml
open Coffee.xcodeproj
```

Pick an iPhone simulator and press Run. To try it on your own phone, select your phone as the run destination and pick your Apple ID team under Signing & Capabilities.

The `.xcodeproj` is generated, so it isn't checked in. Add files under `Coffee/` and run `xcodegen` again.

## What's here

- **Theme**: Paper white `#FEFDFA`, ink `#241911`, primary pill `#4A3324`, secondary `#EFEBE2`. Newsreader for titles, writing and buttons. Josefin Sans SemiBold only for the COFFEE logo and the small spaced-caps labels. Type scale: 32 / 28 / 22 / 19 / 17, labels 11.5. Four button styles: primary, secondary, quiet, icon.
- **Loading**: the mug and French press. Grounds drift, the plunger presses itself, the press tips and pours, then crema and steam.
- **Feed**: friends' posts as cards (name, title, a few lines, up to three photos). Tap to read.
- **Reader**: the post laid out exactly as its author arranged it.
- **Journal**: your posts, Published by default, with Drafts one tap away. Settings sit behind the gear.
- **Friends**: search, requests with Accept, your friends, and invite by link.
- **Composer**: a free-placement board with 6 columns and 16pt rows. Drag a block to move it, or drag the corner dot to resize it. Anything you drop onto gets pushed down and springs back if you move away, and everything floats up to fill gaps when you let go (`BoardLayout.swift`, unit tested). One + button adds a block: tap it to open the list, or hold and slide to a block and let go. Save, at the top right, opens Ready to share. Drafts save on their own.

Photos and videos come from your library (pick several at once). They're saved in the app's own folder, sized to their shape on the board, and videos play full screen from the reader. Your posts, drafts, friends and requests are saved on the phone between launches. On the share step, "Just a few" lets you tick which friends see a post.

## Backend

Accounts, friends and posts live in Supabase (project "Coffee"). The tables and privacy rules are in `supabase/migrations/`: you see your own posts and drafts, and a friend's published post only if it's for all their friends or you're one of the few they picked. Photos and videos sit in a private `media` bucket at `<author id>/<file>`, readable only by people who can read a post that uses them.

- **Sign in**: Sign in with Apple, or type your email and then the six-digit code it sends. The first time, the app asks what friends call you.
- **Friends**: everyone gets a short code (like `maple-4821`, in Settings and on the Friends tab). Search by code or name to Add someone; they see a request and Accept. If two people ask each other, they're simply friends.
- **Posts**: drafts and shared posts save on the phone first and upload in the background, with their photos and videos. If you're offline they wait and go up on the next refresh (on launch, when you come back to the app, or pull down on Feed or Friends).
- The app's connection details are in `Coffee/Backend/SupabaseBackend.swift`. The publishable key is meant to ship in apps; the rules decide what it can do.

To check the privacy rules on the real database, paste `supabase/tests/privacy_check.sql` into the Supabase SQL editor and run it. It makes three pretend people, tries the rules, and undoes everything; every row should say ok.

Tests use a pretend server (`CoffeeTests/SyncTests.swift`), so they run without the network. Without a backend the store falls back to the sample posts.

Every push runs the build and tests on a GitHub Mac runner (`.github/workflows/build.yml`).

## Not built yet

- Notifications when a friend shares something.
- The web companion (it will use the same Supabase tables).
- Recording voice notes (audio blocks are placeholders).
- An app icon.

## Fonts

Newsreader and Josefin Sans come from Google Fonts under the SIL Open Font License (see `Coffee/Fonts/OFL-*.txt`). They're bundled as static instances: Newsreader Regular and Medium at a 16pt optical size, and Josefin Sans SemiBold.

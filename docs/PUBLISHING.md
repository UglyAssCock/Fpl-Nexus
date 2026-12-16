# Publishing on Google Play

## 1. Prepare the build
1. Create your upload keystore and `android/key.properties` ([BUILD.md](BUILD.md#signing-your-upload-key)).
2. Create your AdMob app and ad units ([ADMOB.md](ADMOB.md)).
3. Host the privacy policy (template: [privacy-policy.md](privacy-policy.md)) at a
   public URL.
4. Bump `version:` in `pubspec.yaml` for every upload, e.g. `1.0.1+2`. The number
   after `+` is the versionCode and must increase each time.
5. Build:
   ```bash
   flutter build appbundle --release \
     --dart-define-from-file=config/prod.json \
     -PadmobAppId=ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY
   ```
   Upload `build/app/outputs/bundle/release/app-release.aab`.

## 2. Play Console setup
1. **Create app.** Name it "Fantasy Football League (FPL)" (or your own name — see the naming note below), choose *App* and *Free*.
2. **App signing:** keep **Play App Signing** on (the default). Your keystore is
   then only the upload key.
3. **Store listing:**
   * Short description, for example: "Independent fantasy football companion: team,
     transfers, live points, fixtures & stats."
   * Full description: start with the disclaimer, "This is an independent
     third-party application and is not affiliated with, endorsed by, or associated
     with the Premier League or Fantasy Premier League."
   * App icon (512×512): `docs/store/play_store_icon_512.png`
   * Feature graphic (1024×500): create one from the brand mark. Do not use
     Premier League marks.
   * Phone screenshots: take them on a device, or use `docs/screenshots` (1080-wide
     captures from a phone look best).
4. **Policy declarations (App content):**
   * Privacy policy: your hosted URL.
   * Ads: **Yes, my app contains ads**.
   * App access: explain that every feature works with a public Manager ID (for
     example, any ID from the official site) and that sign-in is optional. Reviewers
     cannot use your account.
   * Content rating: complete the questionnaire. There is no gambling, and the app
     is a reference/utility for a free game.
   * Target audience: 13+ or 18+. **Not** designed for children, because of ads.
   * Data safety:
     * Data collected by the app's developer: **none** (there is no backend).
     * Google Mobile Ads collects device or other IDs and diagnostics for advertising,
       declared as *Collected* and *Shared* for *Advertising*.
     * Data is encrypted in transit, and users can delete it (clear cache or
       uninstall).
     * The account tokens never leave the device except to the official Premier
       League servers.
   * Advertising ID: declare use for advertising (the app includes
     `com.google.android.gms.permission.AD_ID`).
   * News app: No. Government app: No.
5. **Intellectual property.** By default the app shows club badges, current kits
   and player photos, loaded at run time from the same official image servers the
   FPL website uses (nothing is bundled in the APK). These images belong to the
   Premier League, the clubs and their photographers, and Google Play can remove
   apps for unlicensed use of trademarks or copyrighted images, even when a
   disclaimer is shown. Before publishing, either get permission, or build with
   `--dart-define=OFFICIAL_IMAGES=false` so the drawn badges and shirts are the
   default (users can still turn the images on in Settings). Do **not** put
   official logos, kits or photos in the store listing or screenshots. The
   disclaimer is shown in the app, in About and in the listing. Do not use
   "Fantasy Premier League" or "FPL" as the app's name; descriptive use in the
   listing text is safer.
6. **Testing tracks.** New personal developer accounts must run a **closed test with
   at least 12 testers for 14 days** before production access. Upload the AAB to
   Internal testing first, then Closed testing.
7. **Production.** Roll out gradually, for example to 20% first.

## 3. After launch
* Set the real listing URL if you changed the package: `--dart-define=PLAY_STORE_URL=…`.
  "Rate the app" defaults to `market://details?id=com.nexusxi.fantasy` with a web
  fallback.
* Link AdMob to the Play listing, and publish `app-ads.txt` on your developer
  website.
* Watch Android vitals and AdMob policy center.
* Before each new FPL season, check that the endpoints still respond
  (`/bootstrap-static/`) and re-test sign-in.


## Naming note

The app is called **Fantasy Football League (FPL)**. "FPL" and "Fantasy Premier
League" are associated with the Premier League. Google Play rejects apps whose
name or icon suggests an official connection with another brand, so keep the
disclaimer in the store description and in the app, do not use Premier League
logos, and be ready to rename (for example to "Fantasy Football League") if Google
Play or the rights holder objects.

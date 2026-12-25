# Releasing to Google Play

    scripts/release.sh --dry-run                     # build only
    scripts/release.sh --internal                    # testers
    scripts/release.sh --production --rollout 0.2    # 20% of people
    scripts/release.sh --production                  # everyone
    scripts/release.sh --production --force          # everyone, and they must update to go on

It picks the next version code from Play, writes the release notes from `scripts/release_notes.txt` (500 characters at most), builds, signs and uploads. Commit the version bump it leaves behind. The store listing is never touched.

If the app needs something new from the server, put the server live first.

**The store listing** is separate. `tool/store/make.sh` draws the pictures from the real screens; look at them, then run `cd android && fastlane android upload_listing`.

**Once per machine**

- `android/key.properties` and `android/upload-keystore.jks`. They're in OneDrive, under Playstore-keystores/Sync Music. Never commit them.
- `~/.sync-music-secrets/play-service-account.json`, a key for `play-publisher@sync-music-9f1f3.iam.gserviceaccount.com`. Make a new one in Google Cloud if it's lost.

**Once ever**

In Play Console, open Users and permissions, invite that address, and give it Sync Music with "View app information", "Release apps to testing tracks" and "Release to production".

**"This release includes the AD_ID permission"** can be about an old build still active on another track, because Play checks them all. Move the old tracks to the new build, or end those tests in Play Console.

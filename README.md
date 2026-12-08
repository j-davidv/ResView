# ResView

ResView is an Android app for Philippine board exam takers. Choose your exam to read official result announcements and follow updates from the Professional Regulation Commission (PRC).

[Download ResView 1.0 for Android](https://github.com/j-davidv/ResView/releases/download/v1.0/ResView-1.0.apk). Requires Android 7.0 or newer.

## Choose your exam

1. Open ResView. On first use, tap Get started, then Choose exam.
2. Open the liquid exam dropdown and search or browse for your exam. Choosing it reveals the sitting dropdown. Domestic, special and overseas sittings are listed separately; choose a category or teaching level when required.
3. Tap View results (or Apply selection when changing your choice). Kiko introduces the publication status. If a verified release is available, the confetti popup offers View list of passers and PRC announcement. If more than one list is available, choose the appropriate list. A missing direct list link is explained instead of opening an unrelated document.

Your selection is saved on your device. Tap Change to choose another exam or sitting.

Kiko welcomes you on fresh launches. After first use, the welcome continues automatically after 1.6 seconds. Returning from recent apps keeps your current screen.

If the phone has no validated internet connection, the exam picker shows crying Kiko and “You’re offline,” with instructions to connect and Retry. A catalog service failure has a separate message.

Use the sun/moon button in the header to switch between the original light and dark palettes. Settings → Appearance also offers System. Your choice is saved on the phone. Theme changes use a circular reveal and the bottom tab indicator stretches between destinations; Android’s reduced-motion preference makes these changes immediate.

## Read results and official lists

The app opens on Results, where you can see PRC publications for your selected sitting and category. Open an announcement to read the release, or tap View list of passers to open its successful-examinee list. Earlier publications and their lists stay accessible when PRC issues another release for the same sitting.

Flying Kiko appears while loading the exam catalog, result information, and source viewer. Choosing an exam reveals the sitting control immediately. In the source viewer, the loader floats over the page while it loads, so the document keeps its position when loading finishes. Reduced motion shows a static loading state. Bookmark popup actions stay centered when they wrap onto separate lines.

Before a verified release is available, Results shows whether your exam is upcoming, in progress, or awaiting its PRC target release date. Target dates can change and do not confirm that results have been published. The screen links to the official schedule and shows the last successful PRC results check. If a refresh fails, previously loaded information stays visible with a notice.

On supported Google Drive documents, use Find text in document to look for a name. Check the official entry carefully: a text match alone does not confirm someone's identity, and a missing match does not establish exam failure.

## Follow exam updates

Updates shows the latest verified PRC post associated with your exam across its sittings. Each post includes its PRC posting date and a link to the original notice.

While checking or refreshing updates, Kiko flies from left to right above an indeterminate progress bar. Successfully saving a bookmark shows a one-time confetti burst with applauding Kiko and a View bookmarks button. Removals and failed saves do not celebrate.

Tap View all updates to read the available history, newest first, with posts dated January 1, 2026 onward. The screen shows the archive dates checked and warns when its information may be outdated.

## Exam alerts

The Alerts bell opens saved alerts for your selected exam. When push alerts are off, the bell offers a shortcut to Push alerts in Settings and access to any saved alerts. Enable Push alerts to receive phone notifications for new results, official exam updates, and verified schedule changes. This shares a notification token and your exam preference with Firebase. You can turn push alerts off in Settings.

A new result push for your selected exam shows applauding Kiko and confetti once the app is open and ready. View results opens the official source. Result receipts are saved locally so duplicate pushes and reopening the app do not replay a dismissed celebration. Routine catalog checks and other alert types remain quiet. Android notifications themselves keep the system notification layout.

## Updating

Version 1.0 uses the original release signing certificate from versions 1.0.1 and 1.0.2. The APK published as version 1.0.3 used a different debug certificate. If Android refuses to update that build, uninstall it before installing 1.0; uninstalling clears local exam choices, bookmarks, history, and alerts.

## Your data

You can browse results and updates without creating an account. Refreshing information and opening official sources require an internet connection.

ResView saves your exam selection, bookmarks, viewing history, and saved alerts on your device. You can delete local data in Settings. Google Drive handles searches made in its document viewer; ResView does not save that search text.

ResView is an independent app and is not affiliated with PRC.

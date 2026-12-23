# Changelog

<!--ENTER CHANGELOG HERE-->

## 5.3.0 (2026-12-23)

* Nytt, modernt färgtema med mörka gråblå ytor och starka accentfärger
* Kalender, händelser, prov och mat har fått nytt utseende
* Varje ämne får en egen färg i schemat

## 5.0.1 (2026-12-17)

* Bort två överlappande skapa-knappar: skalet ritade en egen bredvid knappen varje sida redan hade
* Bottenfältet följer nu Brite-färgerna: kortbakgrund i mörkt läge och etiketter på en rad
* Rätt appikon på Android: den runda ikonen hade inte uppdaterats tillsammans med den adaptiva

## 5.0.0 (2026-12-17)

* Ny startsida: Dagens hubb, en modulär kontrollpanel över dagens uppgifter, händelser, anteckningar och kontakter
* Nytt utseende: mjuka pastellfärger, runda kort med hårfin kantlinje och tydlig typografi i ljust och mörkt läge
* Snabbskapa: skapa en uppgift, en händelse eller en anteckning från ett enda fält
* Navigering: sidospår på bred skärm och bottenfält på smal, med en knapp för snabbskapa
* Anpassa hubben: välj vilka moduler som visas och i vilken ordning
* Inspektörspanel: anteckningar, deluppgifter, återkommande regel, CalDAV-källa, platser och personer
* All befintlig data, synkronisering och återkommande regel är oförändrad

## 3.2.0 (2026-12-10)

* Remove Tasks and Resources from the navigation: they were reachable from the lessons and events that use them, so the drawer offered two doors into the same rooms
* Say "Only this lesson" out loud when lessons overlap, so the choice is a sentence rather than a guess about what a preference does
* Shorten the explanations under the lesson buttons; the actions were explained in more words than they take to use
* Fix a blank screen on Android when anything still navigated to the removed Tasks page; the overview now opens a task's editor directly instead

Read more here: https://flux.dev/flow/3.2.0

## 3.2.0 (2026-12-09)

* Remove Tasks and Resources from the navigation: they were reachable from the lessons and events that use them, so the drawer offered two doors into the same rooms
* Say "Only this lesson" out loud when lessons overlap, so the choice is a sentence rather than a guess about what a preference does
* Shorten the explanations under the lesson buttons; the actions were explained in more words than they take to use

Read more here: https://flux.dev/flow/3.2.0

## 3.1.0 (2026-12-09)

* Ask about notifications during the first-run guide, on Android, and ask the system for permission at the same moment you say yes rather than waiting for the first lesson to remind you about
* Keep the reminders honoured: turning notifications off cancels what is scheduled instead of quietly forgetting it, so turning them back on finds everything where it was
* Add a custom design: pick a main colour and an accent, and blend the two into a gradient if you would rather they ran into each other
* Fix the welcome screen drawing the logo with its hour dots missing and its bars running off the edge

Read more here: https://flux.dev/flow/3.1.0

## 3.0.6 (2026-12-03)

* Check the first-run guide: a new install still opens on it, and a returning user lands straight on the overview
* Say in Settings what the setup guide is for, so it can be found again without hunting

Read more here: https://linwood.dev/flow/3.0.6

## 3.0.5 (2026-12-02)

* Scroll issues should be fixed

Read more here: https://linwood.dev/flow/3.0.5

## 3.0.4 (2026-12-02)

* Read the tests only on their own tab, so a test has one place to be seen; turning the tab on takes them out of the calendar, and a separate switch puts them back in both if you want that
* Turn "Also add tests to the calendar" on or off and have the change take effect straight away
* Choose the time of day a test reminder arrives, per weekday, so a school morning can differ from a weekend one
* Fix test reminders landing at twenty to midnight the evening before the test
* Open on an overview of today's lessons and times, and the day's tests if there are any
* Take the sources, notes and alarms pages out of the navigation
* New app logo
* Fix the schedule status naming the wrong import as disabled

Read more here: https://linwood.dev/flow/3.0.4

## 3.0.3 (2026-12-02)

* Read the tests only on their own tab, so a test has one place to be seen; turning the tab on takes them out of the calendar, and a separate switch puts them back in both if you want that
* Turn "Also add tests to the calendar" on or off and have the change take effect straight away
* Fix the schedule status naming the wrong import as disabled
* Remind you about a lesson out of the box, so there is something for the per-lesson reminder choice to switch on and off

Read more here: https://linwood.dev/flow/3.0.3

## 3.0.2 (2026-12-02)

* Choose the lessons you want to be reminded about, and only those raise a reminder afterwards
* Turn "Also add lessons to the calendar" on or off and have the change take effect straight away, instead of waiting for the next scheduled update
* Keep tests that already happened out of the separate tests tab unless you ask to see them
* Stop cancelled and draft events from reappearing on the home-screen widgets
* Finish the date label work, so standalone dates, week ranges and sync stamps read with a capital letter

Read more here: https://linwood.dev/flow/3.0.2

## 2.0.0 (2026-11-29)

* Add home-screen widgets, so the timetable can be read without opening the app
* Choose what each widget shows when it is placed: the next event, the next lesson, today's events, today's lessons, the next test, the coming tests, the next alarm, or a button that opens the app
* Widgets are drawn by Android from a snapshot the app writes, so they work whether the app is running or not

Read more here: https://linwood.dev/flow/2.0.0

## 1.3.0 (2026-11-28)

* Keep the schedule tab scrolled where it was when a lesson is hidden, instead of jumping back to the top
* Add "Show only this lesson when it overlaps", which takes the lessons that run at the same time out of the day it shares with them
* Exclude a hidden lesson from the calendar import and from its reminders, so a lesson the user does not follow is out of their way everywhere
* Read the Widget diagnostics docs and use the dark mode base colour obsidian black
* Move the description of the schedule tab to the bottom of the tab, below the timetable
* Rename the GTC schedule to the prov schedule in Swedish and the test schedule in English
* Remove the sources tab from the navigation; the sources page itself is still reachable

Read more here: https://linwood.dev/flow/1.3.0

## 1.2.2 (2026-11-28)

* Draw overlapping lessons side by side in the schedule tab instead of on top of each other, so every lesson that runs at the same time is readable
* Add a way to choose which lessons are shown: tap a lesson to hide it or show it again, and restore them all from the schedule tab's menu
* Remember the hidden lessons, so a lesson the user hid stays hidden after a re-fetch or a restart
* Stop reminders for a hidden lesson, so a lesson the user took off their timetable no longer rings

Read more here: https://linwood.dev/flow/1.2.2

## 1.2.1 (2026-11-28)

* Translate the Windows installation into Swedish, so it offers the same languages as the application instead of English, French and German
* Add Swedish translations for the installer's own text, such as the desktop shortcut task and the website and documentation entries
* Read more here: https://linwood.dev/flow/1.2.1

## 1.2.0 (2026-11-28)

* Add a separate schedule tab for the Skola24 timetable, so the lessons no longer have to be added to the main calendar
* Add a setting for whether lessons are also added to the calendar
* Add reminders for lessons, which work whether or not the lessons are added to the calendar

Read more here: https://linwood.dev/flow/1.2.0

## 1.1.3 (2026-11-27)

* Fix imported events being shown without a category
* Remove the category "no category" from the category picker and the category filters

Read more here: https://linwood.dev/flow/1.1.3

## 1.1.2 (2026-11-27)

* Rename the application to Flux
* Sign Android builds with the project's own release key instead of the debug certificate

Read more here: https://linwood.dev/flow/1.1.2

## 1.1.1 (2026-11-27)

* Fix the Windows installation so the application can always be opened again from the Start Menu after it has been closed
* Install to one predictable place instead of sometimes ending up installed twice, which left Windows unable to upgrade or uninstall the application

Read more here: https://linwood.dev/flow/1.1.1

## 1.1.0 (2026-11-26)

* Add the categories Exam and Lesson, so imported events are grouped and can be filtered
* Import the Skola24 timetable under Lesson and the GTC examination schedule under Exam
* Show the colour of each subject from the Skola24 timetable, with a setting for a single lesson colour instead
* Change the month by dragging two fingers up or down
* Read the number of events on a calendar day together with the date it belongs to

Read more here: https://linwood.dev/flow/1.1.0

## 1.0.0 (2026-11-26)

* Add the official Skola24 timetable to the "GTC & GTG" settings page
* Import either a class timetable or a single person's timetable by personal ID
* Let the user pick how many weeks of the timetable are imported, both ahead of and behind the current week
* Apply alarm offsets to imported Skola24 lessons
* Skip non-teaching days such as "Ledig" and "Röd Dag" during the import
* Keep local edits of imported lessons when the upstream value did not change
* Add a Skola24 class picker to the first-run onboarding
* Add Skola24 routes to the GTC proxy so the web build can use the timetable
* Translate the Skola24 settings and onboarding to Swedish and English

Read more here: https://linwood.dev/flow/1.0.0

## 0.9.0 (2026-11-25)

* Add multiple alarms per event with selectable offsets
* Add an alarm setting for events imported from GTC, applied to future imports and existing entries
* Add a first-run onboarding for language, class import, and appearance
* Show the number of events on each calendar day dot
* Delete the groups and users views
* Make the month calendar fill the view without scrolling
* Improve the layout for phones
* Set the dark theme base colour to #0B1215
* Translate the app to Swedish and make it the default language; keep only Swedish and English
* Remove the license agreement page from the Windows installer
* Show only the class name in the GTC class picker

Read more here: https://linwood.dev/flow/0.9.0

## 0.7.1 (2026-11-12)

* Migrate to settings framework
* Revert modern navigation items
* Improve the sources page with source details, item counts, and delete buttons
* Add custom names for calendar sources
* Automatically extract usernames and passwords from source URLs
* Prevent changes to read-only sources while keeping calendar item details visible
* Align CI and desktop packaging with Butterfly's stable and nightly builds
* Add offline and reproducible builds with deterministic release archives
* Reduce bundled font size with variable fonts
* Include release notes in Linux app store metadata
* Fix icons

Read more here: https://linwood.dev/flow/0.7.1

## 0.7.0 (2026-08-22)

* Add device calendar support ([#34](https://github.com/LinwoodDev/Flow/issues/34))
* Remove the clear button from date and time fields
* Prevent calendar items from ending before they start
* Prevent active alarms from being scheduled in the past or re-enabled after they expire
* Show an error and disable alarms when notification scheduling fails
* Show save and delete errors without closing the editor
* Ask for confirmation before deleting alarms, calendar items, or sources
* Keep sources visible when they cannot be removed
* Show synchronization errors and the time of the last successful sync
* Reject invalid source URLs and show connection progress and failures
* Sort dashboard items, add refresh controls, and show friendly loading errors
* Fix pending items appearing in dated calendar views
* Allow public CalDAV and iCalendar sources without login credentials
* Keep remote synchronization working after a failed import
* Upgrade to flutter 3.44 and 3.47
* upgrade to agp 9

Read more here: https://linwood.dev/flow/0.7.0

## 0.6.0 (2026-05-28)

* Add gestures in day and week view ([#32](https://github.com/LinwoodDev/Flow/issues/32))
* Add repeated calendar items and iCal RRULE/EXDATE handling
* Fix snap build
* Improve CalDAV synchronization and offline editing support
* Fix web build not loading ([#135](https://github.com/LinwoodDev/Flow/issues/135))
* Upgrade to flutter 3.41
* Fix stale filter and list refresh behavior in events, users, calendar, notes, and dashboard views
* Fix source selection, paging, remote sync error handling, calendar boundary matching, and controller cleanup issues

Read more here: https://linwood.dev/flow/0.6.0

## 0.5.2 (2026-01-07)

* Improve ical parser
  * Support for more ical properties (status, location)
  * Better handling of malformed ical data
* Improve dashboard layout
* Add legacy android binaries
* Fix markdown field does not exit edit mode on tap outside
* Fix note description not updated when note changes
* Fix setup not running on mobile platforms
* Fix clearing remote sources
* Fix iCal dialog title
* Fix search to groups and resources
* Fix note filtering by parent
* Fix select tile not updating
* Fix notebook dialog showing wrong users/groups
* Upgrade to flutter 3.38

Read more here: https://linwood.dev/flow/0.5.2

## 0.5.1 (2025-10-15)

* Fix app cannot be started on android ([#111](https://github.com/LinwoodDev/Flow/issues/111))
* Fix remotes won't be parsed correctly ([#111](https://github.com/LinwoodDev/Flow/issues/111))

Read more here: https://linwood.dev/flow/0.5.1

## 0.5.0 (2025-10-13)

* Start adding alarm functionality with notifications
* Use fill icon variant for selected navigation item
* Improve dashboard notes and events display
* Fix linux appdata
* Add unlink button
* Add all day toggle for calendar items
* Migrate away from flutter_markdown
* Save current calendar view ([#97](https://github.com/LinwoodDev/Flow/issues/97))
* Fix divider in appbar if native titlebar is enabled
* Fix layout of dialogs
* Fix icons for name text fields
* Update to agb 8.10
* Upgrade to flutter 3.32 and 3.35
* Use minSdkVersion 24 instead of 23 (The minimum version of android is 7.0 (Nougat))
* Add legacy android build

Read more here: https://linwood.dev/flow/0.5.0

## 0.4.2 (2025-04-28)

* Add linking to users and groups tab view
* Add import and exporting settings
* Add more density options to settings
* Reworking paging system to a built in solution
* Fix user page alignment
* Fix safe area of navigation drawer
* Fix ical importer doesn't import calendar items ([#89](https://github.com/LinwoodDev/Flow/issues/89))
* Fix event user connecting not working correctly
* Fix dismissing removes items instead of disconnecting them
* Fix butterfly is referenced instead of flow
* Fix linux appdata

Read more here: https://linwood.dev/flow/0.4.2

## 0.4.1 (2025-04-07)

* Unify settings dialog with other linwood apps
* Improve dashboard design
* Use linking instead of creating inside details tab views
* Fix calendar fetching not working correctly ([#86](https://github.com/LinwoodDev/Flow/issues/86))
* Fix group list view not working correctly
* Fix user list view not working correctly
* Fix note list view not working correctly

Read more here: https://linwood.dev/flow/0.4.1

## 0.4.0 (2025-03-24)

* Add color wheel
* Add event notes
* Add owner for notes, labels and notebooks
* Change events and calendar items to have multiple users and groups
* Change users to have multiple groups
* Refactor places to resources
  * Allow many-to-many relationship
  * Add owner for resources
* Fix color picker not using current color
  * Rename places to resources and allow for multiple resources
  * Add resources to events
* Fix docker file
* Users can now be added to events and calendar items
* Convert data classes to dart_mappable
* Upgrade to flutter 3.29
* Use minSdkVersion 23 instead of 21 (The minimum version of android is 6.0 (Marshmallow))
* Fix labels not filtering correctly
* Update to agb 8.9
* Update theme

Read more here: https://linwood.dev/flow/0.4.0

## 0.3.1 (2024-11-18)

* Add right click menus
* Add new icons ([#22](https://github.com/LinwoodDev/Flow/issues/22))
* Update app color to match the new icons
* Make icon bigger
* Fix month view start of the week
* Upgrade project layout
* Upgrade to flutter 3.24

Read more here: https://linwood.dev/flow/0.3.1

## 0.3.0 (2024-05-27)

* Add clock to dashboard
* Add density setting
* Add high contrast mode
* Add classic theme
* Add notebooks
* Allow changing group and place in event creation dialog
* Make dashboard the back page
* Improve icon style for different calendar item types
* Improve custom title bar window buttons
* Improve material 3 colors of chips
* Improve child notes layout
* Improve dialogs to go full screen on mobile
* Use default page transition instead of fade
* Unify select dialogs
* Fix locale translations
* Fix week system in calendar week view
* Fix switching from moment to appointment doesn't update the dialog
* Fix list view has duplicated items
* Upgrade to flutter 3.19 and 3.22

Read more here: https://linwood.dev/flow/0.3

## 0.2.1 (2023-11-10)

* Add macos and rpm builds
* Make calendar views switcher smaller
* Simplify notes view
* Allow editing in date time field
* Disable PrivilegesRequired in windows setup ([#23](https://github.com/LinwoodDev/Flow/issues/23))
* Upgrade dropdowns to material 3
* Fix notes dashboard links
* Fix showing wrong month in month view ([#28](https://github.com/LinwoodDev/Flow/issues/28))
* Fix portable build
  * Fix file name in start.sh
  * Add executable permission on linux
  * Fix start.sh
* Upgrade to flutter 3.16
* Upgrade to agb 8

View all changes in the blog: https://linwood.dev/flow/0.2

## 0.2.0 (2023-07-28)

* Add virtual window frame
* Add links to dashboard
* Add ical remote storage
* Add weekdays in list view
* Add setting to set start of week
* Add large layout for calendar
* Use phosphor icons
* Improve title bar
* Fix dashboard scrolling and spacing issues
* Fix primary card in notes
* Fix end drawer
* Fix collideswith
* Fix month view
* Fix ical importer for start date time
* Fix internet permission on android
* Upgrade to flutter 3.10

View all changes in the blog: https://linwood.dev/flow/0.2

## 0.1.3 (2023-05-01)

* Add weekday to week view
* Improve date colors in month view
* Fix dialog results
* Fix markdown in lists
* Fix calendar week display
* Fix week view not starting on Monday

## 0.1.2 (2023-04-29)

* Add version to settings
* Add place to event filter
* Improve list views
* Fix windows setup again
* Fix missing translation

## 0.1.1 (2023-04-27)

* Fixing database directory

## 0.1.0 (2023-04-27)

First release 🎉

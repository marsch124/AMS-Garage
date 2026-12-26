# AMS Garage — specification

Version 0.1 (1), 26 December 2026. One app for iPhone, iPad and Mac. Every example in this repository is invented.

## 1. What it is for
The upkeep of the owner's vehicles in one place: what is due next, what was done, what a year cost.
Not in the app: fuel, trips, places, a look-up by registration number, reading an invoice by itself, any link to another app.

## 2. What is stored
One file, `garage.json`, in the Documents folder of the app's iCloud container (shown in iCloud Drive and Files as "AMS Garage"), plus the folders `Safety copies` and `Papers` beside it. Four kinds of record, each with created, changed and (when removed) removed moments:

- **Vehicle**: name, kind (car or motorhome), colour (one of six: blue, violet, plum, brown, indigo, grey-blue), plate, note, order.
- **Item** (something that comes round again): vehicle, kind (service, inspection, winter tyres on, summer tyres on, insurance, vehicle tax, gas check, damp check, other), own name (other only), due day or none, every N months (1–120), due at N km or none, every N km or none, note.
- **Visit**: vehicle, day, kind (service, repair, tyres, inspection, insurance, vehicle tax, gas check, damp check, other), what was done, cost in kronor or none, km reading or none, workshop, note, papers (file name + title), the item it ticked off or none.
- **Tyre set**: vehicle, season (winter, summer, all year), make and model, studded, bought day or none, tread in mm with the day measured or none, on the vehicle now or not, kept at home or at a tyre hotel, the hotel's name, the hotel's cost a year or none.

Format number 1. A newer format is shown but never written by an older app.

## 3. The first screen ("Garage")
- One box per vehicle, in the vehicle's colour: its sign, its name, "Cost <this year>" with the sum, and its three most urgent items that have a date or a km mark. With none: "Nothing has a date yet. Open it to set the dates." A tap opens the vehicle. On a wide screen the boxes stand side by side.
- "Add a visit" (main button), "Cost per year", "Add a vehicle"; the gear opens Settings.
- An empty garage shows one card and "Add a vehicle"; while the device is still waiting for iCloud's first answer it shows "Looking for your garage in iCloud …" instead.
- On an iPhone, once any item has a date and notices are off: one offer to switch notices on ("Not now" / "Switch on"); answered once, never shown again.
- Lines about saving and iCloud show on top when there is something to say.

## 4. A vehicle
- Head: sign, name, kind and plate, the newest km reading with its day, the cost this year.
- **Due next**: every item, most urgent first (late, soon, later by date; items without a date last, in the usual order). A tap on a row opens the item; "Done" opens a new visit for it.
- "Add something else to keep track of" adds an item.
- **Tyres**: one row that says which set is on, or the most serious thing the tyres say; opens the tyres page.
- **Visits**: every visit, newest first: sign, what, day · workshop · km, a paper clip when a paper is kept, the cost ("no cost" when none). A tap opens it.
- "Add a visit" (main button); "Edit" opens the vehicle's form.

## 5. How an item reads
- Days to its date: below 0 "N days late" (1: "1 day late"); 0 "today"; 1 "tomorrow"; 2–13 "in N days"; 14–56 "in N weeks" (whole weeks, rounded down); later the date, "31 May", with the year when it is not this year, and "by" in front for an inspection.
- With a km mark and a km reading known: "about N km left", or "N km over". With a km mark but no reading yet: "at N km".
- No date and no km: "No date yet".
- **Late** (red): the date has passed, or the km mark is reached. **Soon** (amber): 30 days or less, or 1 500 km or less. The more urgent of date and km counts.
- The km reading the app knows is the newest one typed with a visit of that vehicle.

## 6. Done: the next date
"Done" on an item opens a new visit with the item's kind and name, today's day, and "Next … due" filled by the rule; the owner may change that date before saving. Saving writes the visit and gives the item its next date.
- **Inspection**: the last day of the month that lies N months (14 at the start) after the day it was done. (Swedish rule for a car or a motorhome up to 3.5 tonnes that has had its first inspections: within 14 months of the month of the last one.)
- **Winter tyres on, summer tyres on, insurance, vehicle tax**: the item keeps its day. The next date is the old due date moved on by N months as often as needed to lie at least half a rhythm (N × 15 days) after the day it was done — so done early or late, the day stays. Without an earlier date: N months after the day it was done.
- **Everything else** (service, gas check, damp check, other): N months after the day it was done. A day the month does not have becomes its last day.
- **Km**: an item with "every N km" gets "due at" = the visit's km reading + N. Done without a reading clears the km mark.
- **Tyre change**: when the vehicle has a set of that season, that set is marked on and every other set of the vehicle off; with two sets of that season, the one bought last (else added last) goes on. The form then also asks for the tread of the set coming off (optional, 0–20 mm), stored on that set with the visit's day.

## 7. A new vehicle
A car starts with service, inspection, winter tyres on, summer tyres on, insurance, vehicle tax; a motorhome also with gas check and damp check. Every one every 12 months, except inspection 14 and gas check 24. None has a date. The vehicle takes the first colour no other vehicle uses. Removing a vehicle removes its items, visits and tyre sets (after a question that says how many visits go).

## 8. A visit
Needs a vehicle and a day (today or earlier). Kind: every kind; gas and damp check only for a motorhome. Cost: a number such as "1 250" or "1249,50" ("1.250" and "1,250" are read as 1 250: three digits after the mark are thousands); empty = no cost; anything else is refused with a line. Km: a whole number; empty = none. Papers: see 9. "Remove this visit" asks first.

## 9. Papers
A visit can hold photos and PDFs: "Scan" (iPhone and iPad: the system's document scanner, saved as one PDF), "Photo" (the photo library), "File" (a picture or a PDF, at most 25 MB for a PDF). Photos are made smaller (2 400 points on the long side, JPEG). The files live in `Papers` in the app's iCloud folder; the visit holds their names. A tap opens the paper; when it is not on the device yet the app asks iCloud for it and waits up to 20 seconds, then says so. A paper added on a form that is cancelled is taken away again. A paper taken off a visit, and the papers of a removed visit or vehicle, keep their files in the folder (another device, or a safety copy put back later, may still show them). Papers kept while iCloud was off move into the iCloud folder at the next start with iCloud. When neither the device nor iCloud knows a paper's file, the form says so. A file picked with "File" is checked for its size before it is read.

## 10. Tyres
One card per set: season sign, "Winter tyres · make", "On now" or where it is ("At home", "Tyre hotel · name · cost a year"), studded, bought day with its age in whole years, tread with the day measured, and one line when there is something to say:
- tread below the law (winter 3 mm, others 1.6 mm): red, "Tread below the legal N mm";
- 10 years or older: amber, "N years old: time for a new set";
- tread below 4 mm (winter) or 3 mm (others): amber, "Tread is getting low";
- 6 years or older: amber, "N years old: have them looked at".
A set saved as "on" takes the vehicle's other sets off. The tyre hotel's yearly cost is for the owner's eyes; it counts in a year only when added as a visit.

## 11. Cost per year
A visit's cost counts in the year of its day, for its vehicle. The page shows one stacked bar per year (slices: service, repair, tyres, inspection, insurance, vehicle tax, gas check, damp check, other) for all vehicles or one, then each year with its total and its slices. Visits without a cost count as nothing. Visits of a removed vehicle do not count.

## 12. Reminders
Switched on per device in Settings (off at the start).
- **Notices**: for every item with a date, one notice 30 days before and one 7 days before, at 09:00, "<vehicle>: <item>" / "Due in 30 days, on|by <date>." Only notices still ahead are set, the nearest 60. They are set again whenever the data changes and when the app comes to the front.
- **Calendar**: one all-day entry on every due date, "<vehicle>: <item> due", in the device's usual calendar, marked with a link of the app's own. When a date moves the entry moves; when an item goes, or the switch is turned off, the entry is removed. Only entries the app wrote are touched. The app looks one year back and three years ahead.
Nothing is set before the device has read the shared file. When the permission for notices or the calendar is taken away later in the device's Settings, the switch goes off and says why; calendar entries already written then stay in the calendar. Removing the visit that a Done wrote leaves the item's next date as it is; the question says so.

## 13. Saving and safety (as in AMS Golf Companion and AMS Health Mgt)
- Every change is written at once to the device's own copy, then merged into the shared file: the newest change of each record wins; removed records stay as markers so a removal reaches every device.
- A device with nothing on it never writes an empty file; a file not yet downloaded is waited for; a damaged file is set aside and the owner decides; a file from a newer version is never written; iCloud's conflict copies are merged in; a change of Apple account never mixes data.
- One safety copy per day of use (60 kept), each read back before it counts; Settings can make one and put one back (after keeping a copy of now).
- A record the app cannot read is kept untouched in the file.
- A form whose save is refused stays open and says "Not saved".

## 14. Settings
Reminders on this device (notices, calendar), iCloud (state, "Sync now"), Safety copies, How it works (parts in a few lines each, and "Signs in this app"), What's new, the version.

## 15. Signs
Red = late (and the red triangle = something could not be saved or read). Amber = soon. Each vehicle its own colour (blue first, violet second); the Done tick wears it. Green = cost. Brown = tyres (snowflake winter, sun summer). Paper clip (indigo) = a paper is kept. Bell (plum) = reminders. Grey cloud = iCloud and saving. The kinds: wrench and screwdriver service, hammer repair, tyre tyres, seal with a tick inspection, umbrella insurance, banknote vehicle tax, flame gas check, drop damp check.

## 16. Known limits in 0.1
- The inspection rule is the 14-month one; a new vehicle's first inspections (after 3 years, then 2) and a motorhome over 3.5 tonnes (every 12 months) are set by changing the months and the date by hand.
- Vehicle tax is one item with one date a year; tax paid in several parts is written as several visits.
- The whole file is written at every save.
- Two devices changing the same record at the same time: the newer change wins as a whole.
- Paper files of removed visits and vehicles stay in the Papers folder.
- With the calendar switch on on two devices at the same moment an entry can be written twice; the next change clears the double.
- Notices are set per device; a device that is never opened keeps the notices it last set.
- The six vehicle colours are also used for kinds in the cost bars (blue is also service, violet also repair): on a vehicle's page the colour is the vehicle, in the cost bars it is the kind.
- Two devices pressing Done on the same item before they have synced write two visits.
- How it works has words and signs only; pictures follow after 31 December 2026.

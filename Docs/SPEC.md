# AMS Garage — specification

Version 0.4.1 (5), 31 December 2026. One app for iPhone, iPad and Mac. Every example in this repository is invented.

## 1. What it is for
The upkeep of the owner's vehicles in one place: what is due next, what was done, what a year cost.
Not in the app: fuel, trips, places, a look-up by registration number, any link to another app.

## 2. What is stored
One file, `garage.json`, in the Documents folder of the app's iCloud container (shown in iCloud Drive and Files as "AMS Garage"), plus the folders `Safety copies` and `Papers` beside it. Four kinds of record, each with created, changed and (when removed) removed moments:

- **Vehicle**: name, kind (car or motorhome), colour (one of 40 car paints, see 23), its own icon if chosen, plate, note, order.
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
A car starts with service, inspection, winter tyres on, summer tyres on, insurance, vehicle tax; a motorhome also with gas check and damp check. Every one every 12 months, except inspection 14 and gas check 24. None has a date. The vehicle takes the first free paint of eight (see 24). Removing a vehicle removes its items, visits and tyre sets (after a question that says how many visits go).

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
(Since 0.3 the Done button wears the due thing's own colour, not the vehicle's.) Red = late (and the red triangle = something could not be saved or read). Amber = soon. Each vehicle its own colour (blue first, silver second); the Done tick wears it. Green = cost. Brown = tyres (snowflake winter, sun summer). Paper clip (royal blue) = a paper is kept. Bell (gold) = reminders. Light blue cloud = iCloud and saving. The kinds: wrench and screwdriver service, hammer repair, tyre tyres, seal with a tick inspection, umbrella insurance, banknote vehicle tax, flame gas check, drop damp check.

## 17. Workshops (0.2)
- A record **Workshop**: name, phone, note. Page "Workshops" (light blue), opened from the first screen beside "Cost per year".
- The page lists every kept workshop and every other name written in a visit (compared without regard to capitals and outer spaces), by name. Each row: name, phone or "No phone number yet", "N visits · last <day>" or "No visits yet", the note.
- "Call" (full green) shows when the phone has at least 3 digits; it opens `tel:` with the digits and a leading +.
- Tap a row: the workshop's form (Cancel, Save, Remove). A name that only stands in visits opens "New workshop" with that name filled in.
- Renaming a workshop renames it in every visit written with the old name. Removing one removes its phone and note; visits keep the name, so it stays on the page as a name without a number.
- Two workshops cannot have the same name.
- In a visit the workshop is picked from a menu of these names, with "Another workshop …" (a text field) and "None". With no workshop anywhere the field is a text field as in 0.1. Saving a visit with a name that has no record adds the record.

## 18. Vehicle card (0.2)
- Lines on the Vehicle record (`facts`: id, label, value), shown on the vehicle's page under Tyres, label left, value right (selectable).
- The form offers: Tyre size, Tyre pressure front, Tyre pressure rear, Engine oil, Wiper blades, Bulbs, Fuel, First in traffic, Chassis number; a motorhome also Height, Length, Weight, Gas bottles; and "Add a line of your own" (label and value). Only lines with a value are kept; an own line with a value needs a label.
- With no line the page shows the row "Fill in the vehicle card".

## 19. To mention at the next visit (0.2)
- A record **Mention**: vehicle, text. Listed on the vehicle's page under Due next (amber, speech bubble), oldest first; "Add something to mention"; tap a line to change or remove it.
- A NEW visit for the vehicle (also from Done) lists them under "To mention at this visit" with a circle each; a ticked one is removed when the visit is saved. Changing an old visit does not show them.
- Removing a vehicle removes its mentions.

## 20. Read the invoice (0.2)
- Every paper added to a visit (Scan, Photo, File) is read on the device right after it is kept: a PDF's own text of its first two pages, else Apple's text recognition (Swedish and English where the system has them) on the picture or on a picture of the page. Pieces at the same height are joined into one line, left to right.
- From the lines (`Invoice.read`):
  - **Amount**: the last amount on the lowest line holding, in this order of trust, "att betala", "belopp att betala", "to pay", "amount due", "total due", "totalt", "total", "summa", "sum" (the last four not on a line that says exkl/excl/netto/moms/vat/rabatt/discount without inkl/incl); else the amount on the next line when that line has no words; else the biggest amount written with öre. Days and percentages are never amounts. "1 249,50", "1249.50", "1.249,50", "3 450" all read.
  - **Day**: on a line with "fakturadatum", "invoice date", "orderdatum", "datum" or "date" (or the line after), but not on a line about when to pay or deliver; else the earliest day on the paper. Never a day after today or more than 5 years back. Reads 2027-03-14, 14.03.2027, 14/3/27, 14 mars 2027, 14 March 2027.
  - **Workshop**: a known workshop's name found anywhere in the text (the longest wins); else the first of the top six lines that reads like a name.
- What was found shows in a card "Read from the paper" with "Not right" and "Fill in". Nothing is filled in by itself. Fill in sets the day, the cost and the workshop that were found and leaves the rest.
- When nothing is found: "The paper is kept. Nothing on it could be read, so type the visit yourself."
- Papers already kept are not read again.

## 21. A copy to read (0.2)
- Settings › For someone else › "Send a copy to read" hands a file `Garage <day>.garagecopy` (type com.schabbauer.amsgarage.copy) to the share sheet: the whole garage file as it is, with the moment it was made. Papers' files are not in it.
- Opened with the app on a device whose own garage has no vehicle, the copy is kept on that device (`reading-copy.json`, outside iCloud) and shown at every start. A newer copy replaces it.
- A device showing a copy: the first screen says "A copy to read — as it was on <moment>"; no Add, Done, Edit or Remove anywhere, no page with Save, no notices about saving or iCloud, no offer of reminders; rows that would open a form do nothing. Cost per year, Tyres, Workshops (with Call), the vehicle card and the things to mention can be read. Visits show as lines; their papers cannot be opened.
- Nothing of a copy is ever saved into the reader's own iCloud garage.
- Settings on such a device: the copy's moment, "Put this copy away" (asks once; the app is then empty), How it works, What's new, the version.
- The moment the device's own garage gets a vehicle from iCloud, the copy is put away by itself and the own garage shows.
- The copy holds only what is there now: nothing removed, no paper names. An older copy never replaces a newer one; a file with no vehicle is refused.
- A device showing a copy sets no notices and writes no calendar entries from it.
- Opened on a device that has vehicles of its own: "This file is a copy to read. This device has its own garage, which stays as it is."

## 22. File format
`format` is written as 2 only once a workshop, something to mention or a vehicle card exists; until then the file stays format 1. A device on 0.1 that reads a format-2 file shows it and writes nothing.
Two workshop records with the same name (two devices typed it at the same moment) show as one, the one with a phone number or note first; saving or removing it removes the twin.

## 23. Icon and colour (0.3)
- Every vehicle, due item, visit, set of tyres, workshop, thing to mention and vehicle-card line has a look: an SF Symbol and a colour number. Without a choice it is found from what the thing is (kind, season, the words of a card line such as "oil" or "key"); workshops, things to mention and own items get a steady colour of their own that stays when they are renamed.
- Stored as `icon` (symbol name) and `hue` (number in `Paint.pots`, never reordered); a vehicle's colour stays in `colour`. Only a choice that differs from the usual look is stored, the icon and the colour each for itself. The file is format 3 once an icon or colour was chosen, or a vehicle has a colour beyond the first six (0.2 would show another one and write that back).
- The chooser: the car paints (see part 24), then the icons: 48 suggested ones, then all of Apple's SF Symbols in Apple's order except the 605 names Apple keeps for its own products (`App/Resources/SFSymbols.txt`, 7 697 names).
- Search: every word typed must be in the symbol's name, or fit through an everyday word (`SymbolSearch.words`: tyre → tire, petrol → fuelpump, camper → bus, tent …). Names that start with the word come first.
- "Usual" puts the usual look back. Cancel leaves everything; Done takes it into the form, Save stores it.
- A visit made with Done takes over a look he chose for the item; without a choice it has the look of its kind. Amber is used by the app for "soon" only. An icon chosen on a newer device that this one cannot draw shows as the usual icon.
- White or nearly black marks are chosen by how light the colour is.

## 24. Car paints (0.4)
- 40 colours cars are painted in, most taken from or near RAL Classic values; name and value in `Paint.pots`, order in the chooser in `Paint.shelf` (by family: white and silver, grey and black, blue, green, red, orange and yellow, beige and brown).
- The numbers 0 to 27 kept their place and got a paint instead of the 0.3 colour (1 violet is silver, 2 plum bronze, 12 pink champagne, 13 magenta ocean blue, 10 lime sage green …); 28 to 39 are new. The file format is unchanged: a device on 0.3 shows a number from 28 as another colour. For a vehicle it writes that back only when the colour is changed there; for another thing also when its icon chooser is closed with Done there.
- Red, bright red, dark red and burgundy are offered for vehicles only (36 paints elsewhere); red anywhere else is late or an alarm. No violet, pink, lime or teal.
- A new vehicle takes the first free one of blue, silver, anthracite, racing green, brown, beige, ocean blue, graphite.
- The form's "Icon and colour" button names the paint.
- On the pages of a white, grey, black or greyish vehicle the buttons Cancel, Save and Edit are blue, never grey.
- A light paint by day and a very dark one at night get a thin line round them; their wash is taken towards grey, so buttons and boxes never melt into the page.
- The app's own parts wear the same paints: visits ocean blue, cost green, workshops and iCloud light blue, due copper, card and copy steel blue, insurance sage green, reminders gold, things to mention orange, tyres brown.
- iCloud: a device holding records that goes on after 45 seconds without an answer from iCloud waits with writing until iCloud has listed its folder.

## 16. Known limits
- The inspection rule is the 14-month one; a new vehicle's first inspections (after 3 years, then 2) and a motorhome over 3.5 tonnes (every 12 months) are set by changing the months and the date by hand.
- Vehicle tax is one item with one date a year; tax paid in several parts is written as several visits.
- The whole file is written at every save.
- Two devices changing the same record at the same time: the newer change wins as a whole.
- Paper files of removed visits and vehicles stay in the Papers folder.
- With the calendar switch on on two devices at the same moment an entry can be written twice; the next change clears the double.
- Notices are set per device; a device that is never opened keeps the notices it last set.
- Colours repeat between a vehicle, a kind and a part of the app: colour only tells things apart; the icon and the word say what a thing is. Red (late, alarms) is offered for vehicles only; amber as a pill is "soon".
- Two devices pressing Done on the same item before they have synced write two visits.
- How it works has words and signs only; pictures follow after 31 December 2026.
- (0.2) Reading an invoice is a best guess: handwriting, a crumpled photo or an unusual layout give nothing or a wrong value, which is why nothing is filled in without a tap.
- (0.2) A copy to read is a snapshot: it does not follow later changes by itself, and its visits cannot be opened (note, km and papers stay with the owner).
- (0.2) The vehicle card is part of the vehicle record: two devices changing the card and the vehicle's name at the same moment keep the newer change as a whole.

## Its own address (new in 0.4.1, 31 Dec 2026)
- `amsgarage://` opens the app on iPhone, iPad and Mac (CFBundleURLTypes). AMS Walk Through uses it for its step.
- The app comes up as it was left: no page is opened or closed, no data changes. Anything unknown after the address is ignored.
- On the Mac the address comes to the main window; no second window opens.

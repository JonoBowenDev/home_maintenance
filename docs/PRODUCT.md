# Product: Home Maintenance

What the app is, who it is for, and how it should behave. `CLAUDE.md` holds the short version plus the technical rules.

Items marked **(proposed)** are suggestions Jonathan has not confirmed yet. Everything else is decided.

## Why it exists

Jonathan tracks home maintenance in Todoist today. Two things don't work:

- Home jobs are mixed in with every other task.
- Photos and attachments can't be kept with a job, whether it is done or still to do.

The app is a dedicated place for home jobs that says when each one is due again and keeps its photos and paperwork with it.

## Who it is for

Jonathan only, for now. A simple single-user sign-in (email and password) is in the first version, because email reminders need the jobs saved online, and a sign-in keeps them private. The one account is created in the Supabase dashboard; the app has no sign-up.

The first version is a web app. It must work well at phone size, because Jonathan uses an iPhone, as well as on a computer. A native iPhone app may come later.

## Kinds of job

| Kind | Example | Due date | Reminder |
| --- | --- | --- | --- |
| Repeating | Mow lawn, every 2 weeks | Counted from the day it was last done | On the day |
| Seasonal | Clean gutters, every April and October | The 1st of the next listed month; overdue once that month ends | On the 1st |
| One-off with a date | Fix water tank overflow leak | Set by hand | On the day |
| One-off, no date ("Anytime") | Rebuild stairs | None | None |

A job can change kind. Giving "Rebuild stairs" a date makes it a dated job.

Each job also has:

- A **kind of work**: Maintenance, Repair or Project. History and Anytime can be filtered by it.
- A **priority**: Urgent, Soon or Normal. An urgent job with no date is listed at the top of Upcoming and in the daily email.
- Optionally, the **appliance** it belongs to.

## How it behaves

### Categories

- Every job belongs to one category. Categories are the main way jobs are organised.
- New categories can be added at any time and named anything. There is no fixed list, in the code or the database.
- Categories are **places** (Bathroom, Exterior, Garden), plus **Systems & appliances** for things that run through the house (hot water, air conditioning, smoke alarms, solar, pool). Whether a job is a repair or a project is its kind of work, not its category.
- A new account starts with Exterior, Interior, Garden, Renovation and Systems & appliances. They can be renamed or removed like any other (added by a database trigger when the account is created).
- Each category has an icon. It is guessed from words in the name (Renovation gets a hard hat and tools, Bathroom a shower), and can be changed by picking from a list. "Automatic" goes back to the guess. The guess uses a built-in word list, not AI: AI would need a paid service.
- Categories can be renamed. A job can be moved to another category by tapping its category on the Job screen. A category that still has jobs (finished and archived ones included, since history is kept) can't be removed until they are moved.
- A new category can be created while adding a job, without leaving the form.
- The Categories screen shows, for each category, how many jobs are to do, how many are overdue, and the next one due.

### Finishing a job

- Finishing a job records the date it was done. The date defaults to today and can be changed, for jobs logged late. It can't be in the future.
- It can also record who did it (a tradesperson, or "Me"), what it cost, and notes.
- A repeating job is next due one interval after the day it was **done**, not the day it was scheduled. Gutters due 1 March but cleaned 1 May are next due 1 May the following year.
- A seasonal job moves to its next listed month after both the day it was done and the month it was due, so doing October's job in late September doesn't bring it back a week later.
- A one-off job leaves the to-do lists and stays in the history.
- From a list, a job can be ticked off with the round button or a swipe to the right. It disappears at once and a message offers **Undo** for 5 seconds; it is only saved once that message closes, so undoing never leaves a record behind.

### Pushing a job back

- A job can be pushed back by 1 week, 2 weeks or 1 month, or to a picked date, without marking it done ("Push back" on the Job screen, or a swipe to the left in a list, which pushes back a week with Undo).
- It counts from the due date, or from today if the job is already overdue.

### History

- Every completion is kept for good, with its date, notes, photos, who did it and what it cost.
- Each job has a timeline of what has been done, newest first, with the number of times and the total spent.
- A History screen shows the same timeline across all jobs (archived ones included), grouped by month with each month's spending, and can be filtered by category and kind of work.
- Jobs are archived rather than deleted, so removing one from the lists never loses its history. An archived job can be restored.

### Photos and files

- Can be attached to a job before it is done (the broken part, a quote).
- Can be attached to a finished job (the result, the receipt).
- Can be attached to an appliance (the manual, the receipt, the warranty).

### Records

- **Appliances and warranties**: name, make, model, serial number, where it is, purchase date, warranty end date, notes, files, and the jobs linked to it. The daily email warns once when a warranty ends within 30 days.
- **Tradespeople**: name, trade, phone, email, notes, and the work they have done. Phone and email open the phone's dialler or mail app.
- **Export maintenance record**: a PDF of everything done, by category, with dates, who did it, costs, notes and (optionally) photos, plus the appliance list. For selling the house, insurance or warranty claims.
- **Add common jobs**: a starter list of about 25 jobs with timing for south-east Queensland, to tick and add. Repeating ones start a week from the day they're added, so they don't all land on one day.

### Reminders

- Reminders are emails. No browser or phone notifications.
- One email at 8:00 am Brisbane time, listing every job due that day. No email on days with nothing due. Jobs are grouped by category, with a link to each.
- An overdue job stays at the top of Upcoming, marked overdue, and isn't emailed again.
- If the service was down on the due date, the next email includes the jobs it missed, marked overdue.
- Jobs with no date never send a reminder of their own; urgent ones are listed under "Also urgent" when an email is sent.
- A weekly summary email on Sunday mornings can be turned on in Settings: everything overdue or due in the next 7 days, plus urgent jobs with no date.
- A calendar feed link (in Settings) lets a phone's calendar show due jobs. It is off until turned on, is read-only, and can be replaced with a new link or turned off at any time. It shows names, dates, categories and priorities, never notes.

### Tidying names

Job names should use sentence case ("Clean range hood filter"). The Add job form offers a tidied version of a name typed in title case, and Settings has a tool to tidy existing names, picking which ones to change.

## Screens

1. **Upcoming**, the first screen: four numbers (overdue, due this week, done this year, spent this year), a small two-week calendar (dots on days with jobs due, today filled in; tap a day to see its jobs), then urgent jobs, overdue, today and coming up. The tab shows a badge with the number overdue. With fewer than 5 jobs it offers the starter list.
2. **Anytime** (was "Someday"): one-off jobs with no date, by priority (Urgent, Soon, Whenever) or by category, and filtered by kind of work.
3. **Categories**: each category with its counts and next job; pick one to see all its jobs, or add a new one.
4. **History**: everything that has been done, newest first, by month.
5. **Records**: appliances and warranties, tradespeople, export, and the starter list.
6. **Job**: details, a full-width "Mark as done" button under the due date, then Push back, Edit and Archive; photos and files; and its own timeline. Tapping the category chip moves the job to another category.
7. **Add or edit job**: name, category, kind of job, kind of work, priority, and appliance. Name and category are enough to save.
8. **Search** (magnifier): jobs, notes in the history, appliances and tradespeople.
9. **Settings** (gear icon): light, dark or device theme; reminders and the calendar feed; tools (add common jobs, tidy names); what belongs in the app; add a sample job; sign out, on this device or everywhere.

On a computer, the tabs are a rail down the left with Add job at the top and Search and Settings at the bottom, page titles line up with the content, and on a wide screen a job opens in a panel beside the list. Photos and files can be dragged from a folder onto a job, an appliance or the Done panel.

## Not in the first version

- A full calendar view. Decided against: the list of upcoming dates does the job, with only the small two-week strip above it.
- Sharing with other people.
- Native phone and desktop apps.
- **(proposed)** Multiple homes and importing from Todoist.

## What belongs in the app

Maintenance, repairs and projects for the home, not chores. A job belongs if skipping it would lead to damage, a repair bill, a safety risk or a voided warranty, or if it fixes or improves the house. Cleaning that protects something counts (gutters, fridge coils, dryer vent, range hood filter, air-conditioner filters); everyday cleaning doesn't (vacuuming, mopping, wiping benches). The rule is shown in Settings and hinted at when adding a job.

## Test jobs

Real jobs from Jonathan's Todoist. Use them as sample data and to check that a design works. The categories are only examples. Vacuum and Mop are chores, so they no longer belong in the app; they stay here only as examples of what to leave out.

| Job | Kind | Example category |
| --- | --- | --- |
| Mow lawn | Every 2 weeks | Outside |
| Clean gutters | Every year | Outside |
| Clean windows | Every year | Outside |
| Fix water tank overflow leak | One-off with a date | Outside |
| Rebuild stairs | One-off, no date | Outside |
| Sort solar panels | One-off, no date | Outside |
| Add shower door handle | One-off, no date | Bathroom |
| Attach hang board | One-off, no date | Garage |
| Install new ceiling fans | One-off, no date | Bedroom |
| Clean ceiling fans | Repeating, interval set in the app | Inside |

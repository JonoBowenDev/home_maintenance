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

## The three kinds of job

| Kind | Example | Due date | Reminder |
| --- | --- | --- | --- |
| Repeating | Mow lawn, every 2 weeks | Counted from the day it was last done | On the day |
| One-off with a date | Fix water tank overflow leak | Set by hand | On the day |
| One-off, no date | Rebuild stairs | None | None |

A job can change kind. Giving "Rebuild stairs" a date makes it a dated job.

## How it behaves

### Categories

- Every job belongs to one category. Categories are the main way jobs are organised.
- New categories can be added at any time and named anything. There is no fixed list, in the code or the database.
- Categories are usually places, such as Bathroom or Exterior.
- A new account starts with four categories: Exterior, Interior, Garden and Renovation. They can be renamed or removed like any other (added by a database trigger when the account is created).
- Each category has an icon. It is guessed from words in the name (Renovation gets a hard hat and tools, Bathroom a shower), and can be changed by picking from a list. "Automatic" goes back to the guess. The guess uses a built-in word list, not AI: AI would need a paid service.
- Categories can be renamed. A job can be moved to another category by tapping its category on the Job screen. A category that still has jobs (finished and archived ones included, since history is kept) can't be removed until they are moved.
- A new category can be created while adding a job, without leaving the form.

### Finishing a job

- Finishing a job records the date it was done. The date defaults to today and can be changed, for jobs logged late. It can't be in the future.
- A repeating job is next due one interval after the day it was **done**, not the day it was scheduled. Gutters due 1 March but cleaned 1 May are next due 1 May the following year.
- Any job can repeat, including chores such as vacuuming. The interval is set on each job.
- A one-off job leaves the to-do lists and stays in the history.

### History

- Every completion is kept for good, with its date, notes and photos.
- Each job has a timeline of what has been done, newest first.
- A History screen shows the same timeline across all jobs (archived ones included), and can be filtered by category.
- **(proposed)** A completion can also hold a cost. Left out of the first version.
- Jobs are archived rather than deleted, so removing one from the lists never loses its history. An archived job can be restored.

### Photos and files

- Can be attached to a job before it is done (the broken part, a quote).
- Can be attached to a finished job (the result, the receipt).

### Reminders

- Reminders are emails, sent on the day a job is due. No browser or phone notifications.
- One email at 8:00 am Brisbane time, listing every job due that day. No email on days with nothing due. Jobs are grouped by category, with a link to each.
- An overdue job stays at the top of Upcoming, marked overdue, and isn't emailed again.
- If the service was down on the due date, the next email includes the jobs it missed, marked overdue.
- Jobs with no date never send a reminder.

## Screens

1. **Upcoming**, the first screen: a small two-week calendar (dots on days with jobs due; tap a day to see its jobs), then dated jobs with the soonest first and overdue ones at the top.
2. **Anytime** (was "Someday"): one-off jobs with no date. A line at the top says so once, instead of labelling every job.
3. **Categories**: pick a category to see all its jobs, or add a new one.
4. **History**: everything that has been done, newest first.
5. **Job**: details, a full-width "Mark as done" button under the due date, Edit and Archive, photos and files, and its own timeline. Tapping the category chip moves the job to another category.
6. **Add or edit job**: name, category, and kind of job. Name and category are enough to save.
7. **Settings** (gear icon): light, dark or device theme; what belongs in the app; add a sample job; sign out.

On a computer, photos and files can be dragged from a folder onto a job or onto the Done panel. Each category shows an icon guessed from its name, which can be changed on the category's screen.

## Not in the first version

- A full calendar view. Decided against: the list of upcoming dates does the job, with only the small two-week strip above it.
- Sharing with other people.
- Native phone and desktop apps.
- **(proposed)** Multiple homes, an appliance register, suggested maintenance schedules, and importing from Todoist.

## What belongs in the app (proposed)

Maintenance, not chores. A job belongs if skipping it would lead to damage, a repair bill, a safety risk or a voided warranty. Cleaning that protects something counts (gutters, fridge coils, dryer vent, range hood filter, air-conditioner filters); everyday cleaning doesn't (vacuuming, mopping, wiping benches). The rule is shown in Settings and hinted at when adding a job.

If confirmed, the Vacuum and Mop sample jobs below should go, and "Any job can repeat, including chores such as vacuuming" above should change.

## Categories (proposed)

Organise by **where** a job is, not by trade. Suggested set: Kitchen, Bathroom, Laundry, Living and bedrooms, Exterior (roof, gutters, walls, windows), Garden and yard, Garage and shed, and **Whole house** for systems that run through the home (electrical, plumbing, hot water, air conditioning, smoke alarms, solar, pest control). "Electrical" would become part of Whole house.

## Test jobs

Real jobs from Jonathan's Todoist. Use them as sample data and to check that a design works. The categories are only examples.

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
| Vacuum | Repeating, interval set in the app | Inside |
| Mop | Repeating, interval set in the app | Inside |
| Clean ceiling fans | Repeating, interval set in the app | Inside |

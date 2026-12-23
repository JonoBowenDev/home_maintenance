# Product: Home Maintenance

What the app is, who it is for, and how it should behave. `CLAUDE.md` holds the short version plus the technical rules.

Items marked **(proposed)** are suggestions Jonathan has not confirmed yet. Everything else is decided.

## Why it exists

Jonathan tracks home maintenance in Todoist today. Two things don't work:

- Home jobs are mixed in with every other task.
- Photos and attachments can't be kept with a job, whether it is done or still to do.

The app is a dedicated place for home jobs that says when each one is due again and keeps its photos and paperwork with it.

## Who it is for

Jonathan only, for now. Jonathan wants sign-in later. **(proposed)** Bring a simple single-user sign-in forward, because saving online needs one to keep the data private.

The first version is a web app. It must work well at phone size, because Jonathan uses an iPhone, as well as on a computer. A native iPhone app may come later.

## The three kinds of job

| Kind | Example | Due date | Reminder |
| --- | --- | --- | --- |
| Repeating | Mow lawn, every 2 weeks | Counted from the day it was last done | On the day |
| One-off with a date | Fix water tank overflow leak | Set by hand | On the day |
| One-off, no date | Rebuild stairs | None | None |

A job can change kind. Giving "Rebuild stairs" a date makes it a dated job.

## How it behaves

### Rooms

- Every job belongs to one room. Rooms are the main way jobs are organised.
- Rooms can be added, renamed and removed.
- **(proposed)** Start with "Outside" and "Whole house" alongside the normal rooms, because many real jobs (gutters, vacuuming, solar panels) don't belong to one room.
- **(proposed)** A room that still has jobs can't be removed until they are moved.

### Finishing a job

- Finishing a job records the date it was done. **(proposed)** The date defaults to today and can be changed, for jobs logged late.
- A repeating job is next due one interval after the day it was **done**, not the day it was scheduled. Gutters due 1 March but cleaned 1 May are next due 1 May the following year.
- A one-off job leaves the to-do lists and stays in the history.
- **(proposed)** Each completion can hold a note, a cost, photos and files.

### Photos and files

- Can be attached to a job before it is done (the broken part, a quote).
- Can be attached to a finished job (the result, the receipt).

### Reminders

- One notification on the day a job is due.
- **(proposed)** The first version shows what is due when the app is opened. Notifications come after it, because a web app needs a server to send them while it is closed, and an iPhone only shows them once the site is added to the Home Screen.
- **(proposed)** Sent at 8:00 am local time, with one time setting for the whole app.
- **(proposed)** An overdue job stays at the top of Upcoming, marked overdue, and does not notify again.
- Jobs with no date never notify.

## Screens (proposed)

1. **Upcoming**, the first screen: dated jobs with the soonest first and overdue ones at the top.
2. **Someday**: jobs with no date.
3. **Rooms**: pick a room to see all its jobs.
4. **Job**: details, photos and files, history, and a "Done" button.
5. **Add or edit job**: name, room, and kind of job. Name and room are enough to save.

## Not in the first version

- A calendar view. Decided against: the list of upcoming dates does the job.
- Sharing with other people.
- Native phone and desktop apps.
- **(proposed)** Multiple homes, an appliance register, suggested maintenance schedules, and importing from Todoist.

## Test jobs

Real jobs from Jonathan's Todoist. Use them as sample data and to check that a design works.

| Job | Kind | Room **(proposed)** |
| --- | --- | --- |
| Mow lawn | Every 2 weeks | Outside |
| Clean gutters | Every year | Outside |
| Clean windows | Every year | Whole house |
| Fix water tank overflow leak | One-off with a date | Outside |
| Rebuild stairs | One-off, no date | Outside |
| Add shower door handle | One-off, no date | Bathroom |
| Attach hang board | One-off, no date | To be decided |
| Install new ceiling fans | One-off, no date | To be decided |
| Sort solar panels | One-off, no date | Outside |
| Vacuum | To be decided | Whole house |
| Mop | To be decided | Whole house |
| Clean ceiling fans | To be decided | Whole house |

## Open questions

- Are jobs and photos saved online with a sign-in (proposed), or only in the browser?
- Do regular chores (vacuum, mop) repeat on a schedule, or sit in the list without a date?

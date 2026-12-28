# Trip reminders and prep — travel specifics of the operator's GTD system

The operator's work-life system (GTD on Tasks + Calendar, no alarms, employer as an adapter) is
the operator's own write-up in Drive, not in this repo (`no-data-here.md`). Its tools are the
Kattakath Workspace connector's Tasks and Calendar tools (the `kattakath-workspace` skill owns
their names). This rule keeps only what is specific to trips.

- **One Tasks list per trip** (e.g. "<Trip name> 2027"), subtasks for each paperwork step.
  The trip's actions never go into the general lists.
- **Paperwork deadlines** (arrival forms, visa windows): one Calendar event each, per
  `book-trip` step 9.
- **Travel day:** route steps and the fallback route in the Calendar event's description;
  popups on that real event, never a separate "alarm" event.
- **Documents:** the trip kit lives in Drive. The API cannot mark a file offline — never claim
  it is offline on the phone; the operator (or adb) marks the kit folder offline.

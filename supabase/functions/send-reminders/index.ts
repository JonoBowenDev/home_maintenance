// Home Maintenance: reminder emails.
//
// Called once a day by Supabase Cron (see supabase/cron.sql). For each
// owner it may send:
//
// 1. The daily email: active jobs due today or earlier that haven't been
//    emailed for their current due date, plus warranties ending within 30
//    days that haven't been warned about. Urgent jobs with no date are
//    listed at the bottom when an email is going anyway. Then it records
//    what was emailed, so:
//      * an overdue job is emailed once, not every day;
//      * a rerun on the same day sends nothing new;
//      * if a day was missed, the next run catches up.
//
// 2. The weekly email, on Sundays, for owners who switched it on in
//    Settings: what's due in the next 7 days, anything overdue, and urgent
//    jobs with no date. Sent once per Sunday.
//
// Secrets (Supabase dashboard -> Edge Functions -> Secrets):
//   RESEND_API_KEY      required. From resend.com -> API Keys.
//   CRON_SECRET         required. Any long random string; also stored in
//                       the database Vault by supabase/cron.sql.
//   APP_URL             optional. The web app's address, for links to jobs.
//   REMINDER_FROM       optional. Defaults to Resend's test sender.
//   REMINDER_TIME_ZONE  optional. Defaults to Australia/Brisbane.
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided automatically.
//
// Add ?dry_run=1 to see the emails it would send without sending them, and
// &weekly=1 to build the weekly email even if today isn't Sunday.

import { createClient, SupabaseClient } from "npm:@supabase/supabase-js@2.121.0";

type Job = {
  id: string;
  owner_id: string;
  name: string;
  kind: string;
  priority: string;
  due_date: string | null; // YYYY-MM-DD
  last_reminded_for: string | null;
  categories: { name: string } | null;
};

type Asset = {
  id: string;
  owner_id: string;
  name: string;
  warranty_until: string;
  warranty_reminded_for: string | null;
};

type Email = { subject: string; html: string; text: string };

const timeZone = Deno.env.get("REMINDER_TIME_ZONE") ?? "Australia/Brisbane";
const appUrl = (Deno.env.get("APP_URL") ?? "").replace(/\/+$/, "");
const fromAddress = Deno.env.get("REMINDER_FROM") ??
  "Home Maintenance <onboarding@resend.dev>";

/** Today's calendar date in the reminder time zone, as YYYY-MM-DD. */
function todayIn(zone: string, now = new Date()): string {
  // The en-CA locale formats dates as YYYY-MM-DD.
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: zone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(now);
}

function toUtcDate(iso: string): Date {
  const [y, m, d] = iso.split("-").map(Number);
  return new Date(Date.UTC(y, m - 1, d));
}

function addDays(iso: string, days: number): string {
  const date = toUtcDate(iso);
  date.setUTCDate(date.getUTCDate() + days);
  return date.toISOString().slice(0, 10);
}

/** 0 = Sunday. */
function weekday(iso: string): number {
  return toUtcDate(iso).getUTCDay();
}

/** "Fri 1 May" from YYYY-MM-DD. */
function shortDate(iso: string): string {
  return new Intl.DateTimeFormat("en-AU", {
    weekday: "short",
    day: "numeric",
    month: "short",
    timeZone: "UTC",
  }).format(toUtcDate(iso));
}

/** "October" from YYYY-MM-DD. */
function monthName(iso: string): string {
  return new Intl.DateTimeFormat("en-AU", { month: "long", timeZone: "UTC" })
    .format(toUtcDate(iso));
}

function escapeHtml(text: string): string {
  return text.replace(/[&<>"']/g, (c) =>
    ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[
      c
    ]!
  );
}

/** A seasonal job is due for its whole month; others on their date. */
function lastDayDue(job: Job): string {
  const due = job.due_date!;
  if (job.kind !== "seasonal") return due;
  const d = toUtcDate(due);
  return new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth() + 1, 0))
    .toISOString().slice(0, 10);
}

function whenText(job: Job, today: string): string {
  if (!job.due_date) return "";
  if (lastDayDue(job) < today) {
    return job.kind === "seasonal"
      ? ` (overdue since ${monthName(job.due_date)})`
      : ` (overdue, was due ${shortDate(job.due_date)})`;
  }
  if (job.kind === "seasonal" && job.due_date <= today) {
    return " (due this month)";
  }
  if (job.due_date === today) return " (today)";
  if (job.due_date > today) return ` (${shortDate(job.due_date)})`;
  return "";
}

type Section = { title: string; lines: { text: string; link?: string; note?: string; warn?: boolean }[] };

function jobSections(jobs: Job[], today: string): Section[] {
  const byCategory = new Map<string, Job[]>();
  for (const job of jobs) {
    const name = job.categories?.name ?? "Other";
    byCategory.set(name, [...(byCategory.get(name) ?? []), job]);
  }
  return [...byCategory.keys()].sort((a, b) => a.localeCompare(b)).map(
    (title) => ({
      title,
      lines: byCategory.get(title)!.sort((a, b) =>
        (a.due_date ?? "").localeCompare(b.due_date ?? "") ||
        a.name.localeCompare(b.name)
      ).map((job) => ({
        text: job.name,
        link: appUrl ? `${appUrl}/jobs/${job.id}` : undefined,
        note: whenText(job, today),
        warn: !!job.due_date && lastDayDue(job) < today,
      })),
    }),
  );
}

function render(intro: string, sections: Section[]): { html: string; text: string } {
  const htmlParts = sections.map((s) =>
    `<h3 style="margin:16px 0 4px">${escapeHtml(s.title)}</h3>` +
    `<ul style="margin:0;padding-left:20px">${
      s.lines.map((l) =>
        `<li>${
          l.link
            ? `<a href="${escapeHtml(l.link)}">${escapeHtml(l.text)}</a>`
            : escapeHtml(l.text)
        }${
          l.note
            ? `<span style="color:${l.warn ? "#b3261e" : "#555"}">${escapeHtml(l.note)}</span>`
            : ""
        }</li>`
      ).join("")
    }</ul>`
  );
  const textParts = sections.map((s) =>
    `${s.title}\n${
      s.lines.map((l) =>
        `  - ${l.text}${l.note ?? ""}${l.link ? `\n    ${l.link}` : ""}`
      ).join("\n")
    }`
  );
  const html =
    `<div style="font-family:system-ui,-apple-system,sans-serif;font-size:16px;line-height:1.5">` +
    `<p>${escapeHtml(intro)}</p>` + htmlParts.join("") +
    (appUrl
      ? `<p style="margin-top:24px"><a href="${escapeHtml(appUrl)}">Open Home Maintenance</a></p>`
      : "") +
    `</div>`;
  return { html, text: `${intro}\n\n${textParts.join("\n\n")}\n` };
}

function buildDailyEmail(
  due: Job[],
  warranties: Asset[],
  urgent: Job[],
  today: string,
): Email {
  const overdueCount = due.filter((j) => lastDayDue(j) < today).length;
  const todayCount = due.length - overdueCount;
  const parts = [];
  if (todayCount > 0) parts.push(`${todayCount} due`);
  if (overdueCount > 0) parts.push(`${overdueCount} overdue`);
  if (warranties.length > 0) {
    parts.push(
      `${warranties.length} ${warranties.length === 1 ? "warranty" : "warranties"} ending`,
    );
  }
  const sections = jobSections(due, today);
  if (warranties.length > 0) {
    sections.push({
      title: "Warranties ending soon",
      lines: warranties.map((a) => ({
        text: a.name,
        link: appUrl ? `${appUrl}/records/appliances/${a.id}` : undefined,
        note: ` (ends ${shortDate(a.warranty_until)})`,
      })),
    });
  }
  if (urgent.length > 0) {
    sections.push({
      title: "Also urgent (no date)",
      lines: urgent.map((j) => ({
        text: j.name,
        link: appUrl ? `${appUrl}/jobs/${j.id}` : undefined,
      })),
    });
  }
  return {
    subject: `Home jobs: ${parts.join(", ")}`,
    ...render(
      `Here's what needs doing around the house, ${shortDate(today)}.`,
      sections,
    ),
  };
}

function buildWeeklyEmail(
  week: Job[],
  urgent: Job[],
  today: string,
): Email {
  const sections = jobSections(week, today);
  if (urgent.length > 0) {
    sections.push({
      title: "Urgent (no date)",
      lines: urgent.map((j) => ({
        text: j.name,
        link: appUrl ? `${appUrl}/jobs/${j.id}` : undefined,
      })),
    });
  }
  const count = week.length + urgent.length;
  return {
    subject: count === 0
      ? "Home jobs this week: nothing due"
      : `Home jobs this week: ${count} to do`,
    ...render(
      count === 0
        ? `Nothing is due this week (${shortDate(today)} to ${shortDate(addDays(today, 6))}).`
        : `Coming up this week, ${shortDate(today)} to ${shortDate(addDays(today, 6))}.`,
      sections,
    ),
  };
}

async function send(resendKey: string, to: string, email: Email) {
  const response = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${resendKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ from: fromAddress, to: [to], ...email }),
  });
  if (response.ok) return null;
  // Resend's message can quote the email address, and the database keeps
  // this function's replies for a few hours, so only report the number.
  await response.body?.cancel();
  return `Resend answered ${response.status}. Its dashboard, under Logs, says why.`;
}

function groupBy<T extends { owner_id: string }>(rows: T[]) {
  const map = new Map<string, T[]>();
  for (const row of rows) {
    map.set(row.owner_id, [...(map.get(row.owner_id) ?? []), row]);
  }
  return map;
}

async function emailFor(supabase: SupabaseClient, ownerId: string) {
  const { data, error } = await supabase.auth.admin.getUserById(ownerId);
  return error ? null : data?.user?.email ?? null;
}

/** Compares secrets in the same time however much of the guess is right. */
async function sameSecret(given: string, expected: string): Promise<boolean> {
  const digest = async (text: string) =>
    new Uint8Array(
      await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text)),
    );
  const [a, b] = await Promise.all([digest(given), digest(expected)]);
  let difference = 0;
  for (let i = 0; i < a.length; i++) difference |= a[i] ^ b[i];
  return difference === 0;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }
  const cronSecret = Deno.env.get("CRON_SECRET");
  if (
    !cronSecret ||
    !(await sameSecret(req.headers.get("x-cron-secret") ?? "", cronSecret))
  ) {
    return new Response("Unauthorized", { status: 401 });
  }
  const params = new URL(req.url).searchParams;
  const dryRun = params.get("dry_run") === "1";
  const resendKey = Deno.env.get("RESEND_API_KEY") ?? "";
  if (!resendKey && !dryRun) {
    return new Response("RESEND_API_KEY is not set", { status: 500 });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceKey) {
    return new Response(
      "SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY is not available",
      { status: 500 },
    );
  }
  // The service role key can read every user's jobs, which the daily job
  // needs. It only exists on the server, never in the app.
  const supabase = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false },
  });

  const today = todayIn(timeZone);
  const weekEnd = addDays(today, 6);
  const isWeeklyDay = weekday(today) === 0 || params.get("weekly") === "1";

  const { data: jobRows, error: jobError } = await supabase
    .from("jobs")
    .select(
      "id, owner_id, name, kind, priority, due_date, last_reminded_for, categories(name)",
    )
    .is("archived_at", null)
    .is("finished_on", null);
  if (jobError) {
    return Response.json({ error: jobError.message }, { status: 500 });
  }
  const jobs = jobRows as unknown as Job[];

  const warnFrom = addDays(today, 30);
  const { data: assetRows, error: assetError } = await supabase
    .from("assets")
    .select("id, owner_id, name, warranty_until, warranty_reminded_for")
    .is("archived_at", null)
    .not("warranty_until", "is", null)
    .gte("warranty_until", today)
    .lte("warranty_until", warnFrom);
  if (assetError) {
    return Response.json({ error: assetError.message }, { status: 500 });
  }
  const warranties = (assetRows as Asset[]).filter((a) =>
    a.warranty_reminded_for !== a.warranty_until
  );

  // Daily: dated jobs due by today, not yet emailed for this due date.
  const due = jobs.filter((j) =>
    j.due_date !== null && j.due_date <= today &&
    j.last_reminded_for !== j.due_date
  );
  const urgentUndated = jobs.filter((j) =>
    j.due_date === null && j.priority === "urgent"
  );

  const dueByOwner = groupBy(due);
  const warrantiesByOwner = groupBy(warranties);
  const urgentByOwner = groupBy(urgentUndated);
  const owners = new Set([...dueByOwner.keys(), ...warrantiesByOwner.keys()]);

  const results: unknown[] = [];
  for (const ownerId of owners) {
    const to = await emailFor(supabase, ownerId);
    if (!to) {
      results.push({ kind: "daily", error: "No email" });
      continue;
    }
    const ownerDue = dueByOwner.get(ownerId) ?? [];
    const ownerWarranties = warrantiesByOwner.get(ownerId) ?? [];
    const email = buildDailyEmail(
      ownerDue,
      ownerWarranties,
      urgentByOwner.get(ownerId) ?? [],
      today,
    );
    if (dryRun) {
      results.push({ kind: "daily", to, ...email });
      continue;
    }
    const problem = await send(resendKey, to, email);
    if (problem) {
      // Not marked as reminded, so the next run tries again.
      results.push({ kind: "daily", error: problem });
      continue;
    }
    for (const job of ownerDue) {
      await supabase.from("jobs").update({ last_reminded_for: job.due_date })
        .eq("id", job.id);
    }
    for (const asset of ownerWarranties) {
      await supabase.from("assets")
        .update({ warranty_reminded_for: asset.warranty_until })
        .eq("id", asset.id);
    }
    results.push({
      kind: "daily",
      jobs: ownerDue.length,
      warranties: ownerWarranties.length,
    });
  }

  // Weekly, on Sundays, for owners who asked for it.
  if (isWeeklyDay) {
    const { data: settingsRows, error: settingsError } = await supabase
      .from("user_settings")
      .select("owner_id, weekly_sent_for")
      .eq("weekly_email", true);
    if (settingsError) {
      results.push({ kind: "weekly", error: settingsError.message });
    } else {
      for (const row of settingsRows as { owner_id: string; weekly_sent_for: string | null }[]) {
        if (row.weekly_sent_for === today && !dryRun) continue;
        const to = await emailFor(supabase, row.owner_id);
        if (!to) continue;
        const week = jobs.filter((j) =>
          j.owner_id === row.owner_id && j.due_date !== null &&
          j.due_date <= weekEnd
        );
        const email = buildWeeklyEmail(
          week,
          urgentByOwner.get(row.owner_id) ?? [],
          today,
        );
        if (dryRun) {
          results.push({ kind: "weekly", to, ...email });
          continue;
        }
        const problem = await send(resendKey, to, email);
        if (problem) {
          results.push({ kind: "weekly", error: problem });
          continue;
        }
        await supabase.from("user_settings")
          .update({ weekly_sent_for: today })
          .eq("owner_id", row.owner_id);
        results.push({ kind: "weekly", jobs: week.length });
      }
    }
  }

  return Response.json({ today, timeZone, dryRun, results });
});

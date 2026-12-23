// Home Maintenance: daily reminder email.
//
// Called once a day by Supabase Cron (see supabase/cron.sql). Finds active
// jobs due today or earlier that haven't been emailed for their current due
// date, sends each owner one email through Resend, then records which due
// date each job was emailed for. So:
//   * an overdue job is emailed once, not every day;
//   * a rerun on the same day sends nothing new;
//   * if a day was missed, the next run catches up.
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
// Add ?dry_run=1 to see the emails it would send without sending them.

import { createClient } from "npm:@supabase/supabase-js@2";

type DueJob = {
  id: string;
  owner_id: string;
  name: string;
  due_date: string; // YYYY-MM-DD
  last_reminded_for: string | null;
  categories: { name: string } | null;
};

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

/** "Fri 1 May" from YYYY-MM-DD. */
function shortDate(iso: string): string {
  const [y, m, d] = iso.split("-").map(Number);
  return new Intl.DateTimeFormat("en-AU", {
    weekday: "short",
    day: "numeric",
    month: "short",
    timeZone: "UTC",
  }).format(new Date(Date.UTC(y, m - 1, d)));
}

function escapeHtml(text: string): string {
  return text.replace(/[&<>"']/g, (c) =>
    ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[
      c
    ]!
  );
}

function buildEmail(jobs: DueJob[], today: string) {
  const overdueCount = jobs.filter((j) => j.due_date < today).length;
  const todayCount = jobs.length - overdueCount;
  const parts = [];
  if (todayCount > 0) parts.push(`${todayCount} due today`);
  if (overdueCount > 0) parts.push(`${overdueCount} overdue`);
  const subject = `Home jobs: ${parts.join(", ")}`;

  // Group by category, categories in name order, overdue jobs first.
  const byCategory = new Map<string, DueJob[]>();
  for (const job of jobs) {
    const name = job.categories?.name ?? "Other";
    byCategory.set(name, [...(byCategory.get(name) ?? []), job]);
  }
  const categories = [...byCategory.keys()].sort((a, b) =>
    a.localeCompare(b)
  );

  const htmlSections: string[] = [];
  const textSections: string[] = [];
  for (const category of categories) {
    const list = byCategory.get(category)!.sort((a, b) =>
      a.due_date.localeCompare(b.due_date) || a.name.localeCompare(b.name)
    );
    const items = list.map((job) => {
      const late = job.due_date < today
        ? ` (overdue, was due ${shortDate(job.due_date)})`
        : "";
      const link = appUrl ? `${appUrl}/jobs/${job.id}` : "";
      return {
        html: `<li>${
          link
            ? `<a href="${escapeHtml(link)}">${escapeHtml(job.name)}</a>`
            : escapeHtml(job.name)
        }${late ? `<span style="color:#b3261e">${escapeHtml(late)}</span>` : ""}</li>`,
        text: `  - ${job.name}${late}${link ? `\n    ${link}` : ""}`,
      };
    });
    htmlSections.push(
      `<h3 style="margin:16px 0 4px">${escapeHtml(category)}</h3>` +
        `<ul style="margin:0;padding-left:20px">${
          items.map((i) => i.html).join("")
        }</ul>`,
    );
    textSections.push(`${category}\n${items.map((i) => i.text).join("\n")}`);
  }

  const html =
    `<div style="font-family:system-ui,-apple-system,sans-serif;font-size:16px;line-height:1.5">` +
    `<p>Here's what needs doing around the house today, ${
      shortDate(today)
    }.</p>` +
    htmlSections.join("") +
    (appUrl
      ? `<p style="margin-top:24px"><a href="${escapeHtml(appUrl)}">Open Home Maintenance</a></p>`
      : "") +
    `</div>`;
  const text = `Here's what needs doing around the house today, ${
    shortDate(today)
  }.\n\n${textSections.join("\n\n")}\n`;
  return { subject, html, text };
}

Deno.serve(async (req) => {
  const cronSecret = Deno.env.get("CRON_SECRET");
  if (!cronSecret || req.headers.get("x-cron-secret") !== cronSecret) {
    return new Response("Unauthorized", { status: 401 });
  }
  const dryRun = new URL(req.url).searchParams.get("dry_run") === "1";
  const resendKey = Deno.env.get("RESEND_API_KEY");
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
  const { data, error } = await supabase
    .from("jobs")
    .select("id, owner_id, name, due_date, last_reminded_for, categories(name)")
    .is("archived_at", null)
    .is("finished_on", null)
    .neq("kind", "someday")
    .lte("due_date", today);
  if (error) {
    return Response.json({ error: error.message }, { status: 500 });
  }

  // Only jobs not already emailed for their current due date.
  const due = (data as unknown as DueJob[]).filter((job) =>
    job.last_reminded_for !== job.due_date
  );

  const byOwner = new Map<string, DueJob[]>();
  for (const job of due) {
    byOwner.set(job.owner_id, [...(byOwner.get(job.owner_id) ?? []), job]);
  }

  const results = [];
  for (const [ownerId, jobs] of byOwner) {
    const { data: userData, error: userError } = await supabase.auth.admin
      .getUserById(ownerId);
    const to = userData?.user?.email;
    if (userError || !to) {
      results.push({ ownerId, error: userError?.message ?? "No email" });
      continue;
    }

    const email = buildEmail(jobs, today);
    if (dryRun) {
      results.push({ to, jobs: jobs.length, ...email });
      continue;
    }

    const response = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${resendKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ from: fromAddress, to: [to], ...email }),
    });
    if (!response.ok) {
      // Not marked as reminded, so the next run tries again.
      results.push({ to, error: await response.text() });
      continue;
    }

    for (const job of jobs) {
      const { error: updateError } = await supabase
        .from("jobs")
        .update({ last_reminded_for: job.due_date })
        .eq("id", job.id);
      if (updateError) {
        results.push({ jobId: job.id, error: updateError.message });
      }
    }
    results.push({ to, sent: jobs.length });
  }

  return Response.json({ today, timeZone, dryRun, results });
});

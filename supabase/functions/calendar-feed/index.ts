// Home Maintenance: private calendar feed.
//
// Serves the owner's active dated jobs as an iCalendar (.ics) feed that a
// phone's calendar app can subscribe to. Each job is an all-day event on its
// due date (a seasonal job spans its month). Calendar apps refresh it
// themselves, usually every few hours.
//
// The link holds a secret token from user_settings.calendar_token. There is
// none until the owner turns the feed on in Settings, where they can also
// replace it or turn it off to stop an old link working. Calendar
// apps can't sign in, so the gateway's token check is off for this function
// (supabase/config.toml) and the secret token is the only key.
//
// Anyone holding the link can read the feed, and calendar services keep a
// copy of it, so it holds only names, dates, categories and priorities.
// Never add notes, costs, tradespeople or files to it.
//
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided automatically.
// APP_URL (optional) adds a link to each job.

import { createClient } from "npm:@supabase/supabase-js@2.121.0";

const appUrl = (Deno.env.get("APP_URL") ?? "").replace(/\/+$/, "");

type Job = {
  id: string;
  name: string;
  kind: string;
  priority: string;
  due_date: string;
  updated_at: string;
  categories: { name: string } | null;
};

/** iCalendar text values escape backslashes, commas, semicolons, newlines. */
function escapeText(text: string): string {
  return text.replace(/\\/g, "\\\\").replace(/;/g, "\\;").replace(/,/g, "\\,")
    .replace(/\r\n|\r|\n/g, "\\n");
}

/** Lines over 75 octets are folded with a leading space. */
function fold(line: string): string {
  const out: string[] = [];
  let rest = line;
  while (rest.length > 74) {
    out.push(rest.slice(0, 74));
    rest = " " + rest.slice(74);
  }
  out.push(rest);
  return out.join("\r\n");
}

function compact(iso: string): string {
  return iso.replaceAll("-", "");
}

function nextDay(iso: string, monthEnd = false): string {
  const [y, m, d] = iso.split("-").map(Number);
  const date = monthEnd
    ? new Date(Date.UTC(y, m, 1)) // 1st of the following month
    : new Date(Date.UTC(y, m - 1, d + 1));
  return date.toISOString().slice(0, 10);
}

function stamp(timestamp: string): string {
  return new Date(timestamp).toISOString().replace(/[-:]/g, "").replace(
    /\.\d{3}/,
    "",
  );
}

Deno.serve(async (req) => {
  if (req.method !== "GET" && req.method !== "HEAD") {
    return new Response("Method not allowed", { status: 405 });
  }
  const token = new URL(req.url).searchParams.get("token") ?? "";
  if (!/^[0-9a-f-]{36}$/i.test(token)) {
    return new Response("Not found", { status: 404 });
  }
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false } },
  );

  const { data: settings } = await supabase
    .from("user_settings")
    .select("owner_id")
    .eq("calendar_token", token)
    .maybeSingle();
  if (!settings) return new Response("Not found", { status: 404 });

  const { data, error } = await supabase
    .from("jobs")
    .select("id, name, kind, priority, due_date, updated_at, categories(name)")
    .eq("owner_id", settings.owner_id)
    .is("archived_at", null)
    .is("finished_on", null)
    .not("due_date", "is", null);
  if (error) return new Response("Error", { status: 500 });

  const lines = [
    "BEGIN:VCALENDAR",
    "VERSION:2.0",
    "PRODID:-//Home Maintenance//Calendar feed//EN",
    "CALSCALE:GREGORIAN",
    "METHOD:PUBLISH",
    "X-WR-CALNAME:Home jobs",
    "REFRESH-INTERVAL;VALUE=DURATION:PT6H",
    "X-PUBLISHED-TTL:PT6H",
  ];
  for (const job of data as unknown as Job[]) {
    const seasonal = job.kind === "seasonal";
    const category = job.categories?.name;
    const description = [
      category ? `Category: ${category}` : "",
      job.priority !== "normal" ? `Priority: ${job.priority}` : "",
      appUrl ? `${appUrl}/jobs/${job.id}` : "",
    ].filter(Boolean).join("\n");
    lines.push(
      "BEGIN:VEVENT",
      `UID:${job.id}@home-maintenance`,
      `DTSTAMP:${stamp(job.updated_at)}`,
      `DTSTART;VALUE=DATE:${compact(job.due_date)}`,
      `DTEND;VALUE=DATE:${compact(nextDay(job.due_date, seasonal))}`,
      fold(`SUMMARY:${escapeText(job.name)}`),
      fold(`DESCRIPTION:${escapeText(description)}`),
      "TRANSP:TRANSPARENT",
    );
    if (appUrl) lines.push(fold(`URL:${appUrl}/jobs/${job.id}`));
    lines.push("END:VEVENT");
  }
  lines.push("END:VCALENDAR");

  return new Response(lines.join("\r\n") + "\r\n", {
    headers: {
      "Content-Type": "text/calendar; charset=utf-8",
      "Content-Disposition": 'inline; filename="home-jobs.ics"',
      "Cache-Control": "private, no-store",
      "X-Content-Type-Options": "nosniff",
      "X-Robots-Tag": "noindex",
    },
  });
});

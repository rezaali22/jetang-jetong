// Jetang Jetong: delete the calling player's account (Google Play and the
// App Store require in-app account deletion).
//
// The game calls POST /functions/v1/delete-account with the player's own
// access token. The token is checked here, their feedback screenshots are
// removed from Storage, then the auth user is deleted; their profiles and
// feedback rows go with it (on delete cascade), and their donation records
// stay without a name (on delete set null).
//
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided to Edge Functions
// by Supabase itself. The service-role key never leaves the server.
import { createClient } from "npm:@supabase/supabase-js@2";

function json(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }
  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!token) {
    return json({ error: "no_token" }, 401);
  }

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false, autoRefreshToken: false } },
  );

  // Who is asking: only a valid, current access token gets through.
  const { data, error } = await admin.auth.getUser(token);
  if (error || !data.user) {
    return json({ error: "bad_token" }, 401);
  }

  // Screenshots attached to their feedback (Storage is not covered by the
  // database's on delete cascade). Best effort: a leftover file must not
  // stop the account from being deleted.
  const bucket = admin.storage.from("feedback-screenshots");
  const { data: files } = await bucket.list(data.user.id, { limit: 1000 });
  if (files && files.length > 0) {
    const { error: removeError } = await bucket.remove(files.map((f) => `${data.user.id}/${f.name}`));
    if (removeError) {
      console.error("delete-account: screenshots left", data.user.id, removeError.message);
    }
  }

  const { error: deleteError } = await admin.auth.admin.deleteUser(data.user.id);
  if (deleteError) {
    console.error("delete-account failed", data.user.id, deleteError.message);
    return json({ error: "delete_failed" }, 500);
  }
  return json({ ok: true }, 200);
});

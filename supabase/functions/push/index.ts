// 반응·친구 요청이 생기면 DB 트리거가 이 함수를 호출하고,
// 함수는 대상 사용자의 FCM 토큰으로 푸시를 보낸다.
//
// 필요한 시크릿 (supabase secrets set):
// - FCM_SERVICE_ACCOUNT : Firebase 서비스 계정 JSON 전체
// - PUSH_WEBHOOK_SECRET : DB 트리거와 공유하는 호출 검증용 시크릿
import { createClient } from "npm:@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const SA = JSON.parse(Deno.env.get("FCM_SERVICE_ACCOUNT")!);
const SECRET = Deno.env.get("PUSH_WEBHOOK_SECRET")!;

function b64url(data: string | Uint8Array): string {
  const bin = typeof data === "string"
    ? data
    : String.fromCharCode(...data);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function pemToDer(pem: string): ArrayBuffer {
  const b64 = pem.replace(/-----[^-]+-----/g, "").replace(/\s/g, "");
  const bin = atob(b64);
  const buf = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) buf[i] = bin.charCodeAt(i);
  return buf.buffer;
}

/// 서비스 계정으로 FCM v1 API용 OAuth 액세스 토큰 발급
async function accessToken(): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const unsigned = `${b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }))}.${
    b64url(JSON.stringify({
      iss: SA.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    }))
  }`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(SA.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign(
      "RSASSA-PKCS1-v1_5",
      key,
      new TextEncoder().encode(unsigned),
    ),
  );
  const jwt = `${unsigned}.${b64url(sig)}`;
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body:
      `grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion=${jwt}`,
  });
  const json = await res.json();
  return json.access_token;
}

Deno.serve(async (req) => {
  if (req.headers.get("x-push-secret") !== SECRET) {
    return new Response("forbidden", { status: 403 });
  }

  const { type, record } = await req.json();
  const db = createClient(SUPABASE_URL, SERVICE_ROLE);

  let toUser = "";
  let title = "";
  let body = "";

  if (type === "reaction") {
    toUser = record.to_user;
    const { data: p } = await db.from("profiles").select("nickname")
      .eq("id", record.from_user).single();
    const nick = p?.nickname ?? "친구";
    const emoji = record.emoji ?? "❤️";
    title = `${emoji} ${nick}님의 반응`;
    body = record.track_title
      ? `${nick}님이 "${record.track_title}" 듣는 걸 좋아해요!`
      : `${nick}님이 반응을 보냈어요!`;
  } else if (type === "friend_request") {
    toUser = record.friend_id;
    const { data: p } = await db.from("profiles").select("nickname")
      .eq("id", record.user_id).single();
    const nick = p?.nickname ?? "누군가";
    title = "🤝 새 친구 요청";
    body = `${nick}님이 친구 요청을 보냈어요. 수락하면 서로의 음악이 공유돼요!`;
  } else {
    return new Response("ignored");
  }

  const { data: tokens } = await db.from("device_tokens").select("token")
    .eq("user_id", toUser);
  if (!tokens || tokens.length === 0) return new Response("no tokens");

  const at = await accessToken();
  const results = await Promise.all(tokens.map((t) =>
    fetch(
      `https://fcm.googleapis.com/v1/projects/${SA.project_id}/messages:send`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${at}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token: t.token,
            notification: { title, body },
            android: {
              notification: { channel_id: "reactions" },
              priority: "HIGH",
            },
          },
        }),
      },
    )
  ));

  // 만료·무효 토큰 정리
  for (let i = 0; i < results.length; i++) {
    if (results[i].status === 404 || results[i].status === 400) {
      await db.from("device_tokens").delete().eq("token", tokens[i].token);
    }
  }
  return new Response("ok");
});

// 곡 검색. Apple Music API 한국 스토어(kr)에서 곡을 찾는다.
//
// 왜 서버에서 하나:
// - iTunes Search API 는 한국 스토어(country=KR)에서 곡(entity=song)을
//   돌려주지 않는다. 미국 스토어는 되지만 한국 곡 제목이 영어로 나온다.
// - Apple Music API 는 MusicKit 개인 키로 서명한 개발자 토큰이 필요하고,
//   그 키는 앱에 넣으면 안 된다.
//
// 응답은 iTunes Search API 와 같은 모양({ resultCount, results: [...] })으로
// 맞춰서, 앱의 Song.fromItunes 를 그대로 쓴다.
//
// 필요한 시크릿 (supabase secrets set):
// - APPLE_MUSIC_TEAM_ID     : 개발자 팀 ID
// - APPLE_MUSIC_KEY_ID      : MusicKit 키 ID
// - APPLE_MUSIC_PRIVATE_KEY : MusicKit .p8 파일 내용 전체

import { createClient } from "npm:@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const TEAM_ID = Deno.env.get("APPLE_MUSIC_TEAM_ID")!;
const KEY_ID = Deno.env.get("APPLE_MUSIC_KEY_ID")!;
const PRIVATE_KEY = Deno.env.get("APPLE_MUSIC_PRIVATE_KEY")!;
const STOREFRONT = "kr";

function b64url(data: string | Uint8Array): string {
  const bin = typeof data === "string" ? data : String.fromCharCode(...data);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function pemToDer(pem: string): ArrayBuffer {
  const b64 = pem.replace(/-----[^-]+-----/g, "").replace(/\s/g, "");
  const bin = atob(b64);
  const buf = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) buf[i] = bin.charCodeAt(i);
  return buf.buffer;
}

// 개발자 토큰은 최대 6개월까지 유효하지만, 함수 인스턴스가 살아 있는
// 동안만 재사용하고 12시간마다 새로 만든다.
let cached: { token: string; exp: number } | null = null;

async function developerToken(): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cached && cached.exp - 300 > now) return cached.token;
  const exp = now + 12 * 3600;
  const unsigned = `${b64url(JSON.stringify({ alg: "ES256", kid: KEY_ID }))}.${
    b64url(JSON.stringify({ iss: TEAM_ID, iat: now, exp }))
  }`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(PRIVATE_KEY),
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["sign"],
  );
  // WebCrypto 의 ECDSA 서명은 JWT 가 요구하는 r||s (IEEE P1363) 형식이다.
  const sig = new Uint8Array(
    await crypto.subtle.sign(
      { name: "ECDSA", hash: "SHA-256" },
      key,
      new TextEncoder().encode(unsigned),
    ),
  );
  const token = `${unsigned}.${b64url(sig)}`;
  cached = { token, exp };
  return token;
}

type AppleSong = {
  id: string;
  attributes?: {
    name?: string;
    artistName?: string;
    albumName?: string;
    url?: string;
    artwork?: { url?: string };
    previews?: { url?: string }[];
  };
};

/// iTunes Search API 결과 한 줄과 같은 모양으로 바꾼다.
/// Apple Music 카탈로그 ID 는 iTunes trackId 와 같은 숫자다.
function toItunesShape(s: AppleSong) {
  const a = s.attributes ?? {};
  return {
    wrapperType: "track",
    kind: "song",
    trackId: Number(s.id),
    trackName: a.name,
    artistName: a.artistName,
    collectionName: a.albumName,
    artworkUrl100: a.artwork?.url?.replace("{w}", "100").replace("{h}", "100"),
    previewUrl: a.previews?.[0]?.url,
    trackViewUrl: a.url,
  };
}

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8" },
  });

/// 로그인한 사용자만 쓰게 한다. 공개 키(publishable key)만으로는 Edge
/// Function 게이트웨이를 통과하므로, 앱 바깥에서 Apple Music 호출 한도를
/// 써 버리지 못하게 사용자 토큰을 직접 확인한다.
async function isSignedIn(req: Request): Promise<boolean> {
  const auth = req.headers.get("Authorization") ?? "";
  const token = auth.replace(/^Bearer\s+/i, "");
  if (!token || token.startsWith("sb_")) return false;
  const sb = createClient(SUPABASE_URL, ANON_KEY);
  const { data, error } = await sb.auth.getUser(token);
  return !error && !!data.user;
}

Deno.serve(async (req) => {
  if (!(await isSignedIn(req))) return json({ error: "unauthorized" }, 401);
  let term = "";
  let limit = 25;
  try {
    const body = await req.json();
    term = String(body?.term ?? "").trim();
    limit = Math.min(Math.max(Number(body?.limit) || 25, 1), 25);
  } catch {
    return json({ error: "invalid body" }, 400);
  }
  if (!term) return json({ resultCount: 0, results: [] });

  const url = new URL(
    `https://api.music.apple.com/v1/catalog/${STOREFRONT}/search`,
  );
  url.searchParams.set("term", term);
  url.searchParams.set("types", "songs");
  url.searchParams.set("limit", String(limit));

  const res = await fetch(url, {
    headers: { Authorization: `Bearer ${await developerToken()}` },
  });
  if (!res.ok) {
    console.error("Apple Music API", res.status, await res.text());
    return json({ error: `apple music ${res.status}` }, 502);
  }
  const data = await res.json();
  const songs: AppleSong[] = data?.results?.songs?.data ?? [];
  const results = songs.filter((s) => s.attributes?.name).map(toItunesShape);
  return json({ resultCount: results.length, results });
});

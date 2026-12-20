// Checks the Firebase sign-in token the app sends, the same way the
// Firebase Admin SDK does: signed by Google, for this Firebase project,
// not expired. Then the server knows which SmartShop user is asking.

const GOOGLE_KEYS =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';

export class AuthError extends Error {}

let cachedKeys = null; // { keys, until }

async function googleKeys(now) {
  if (cachedKeys && cachedKeys.until > now) return cachedKeys.keys;
  const res = await fetch(GOOGLE_KEYS);
  if (!res.ok) throw new Error(`Google sign-in keys: HTTP ${res.status}`);
  const { keys } = await res.json();
  const maxAge = /max-age=(\d+)/.exec(res.headers.get('cache-control') ?? '');
  cachedKeys = { keys, until: now + (maxAge ? Number(maxAge[1]) : 3600) };
  return keys;
}

/** Forgets the cached Google keys (for tests). */
export function forgetGoogleKeys() {
  cachedKeys = null;
}

function base64UrlBytes(s) {
  const b64 =
    s.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((s.length + 3) % 4);
  return Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
}

function decodeJson(part) {
  return JSON.parse(new TextDecoder().decode(base64UrlBytes(part)));
}

/**
 * Returns { uid, email, name } for a valid Firebase ID token of
 * [projectId], or throws AuthError.
 */
export async function verifyFirebaseToken(
  token,
  projectId,
  now = Math.floor(Date.now() / 1000),
) {
  const parts = (token ?? '').split('.');
  if (parts.length !== 3) throw new AuthError('Sign in to pay by card.');
  const [h, p, s] = parts;
  let header, claims;
  try {
    header = decodeJson(h);
    claims = decodeJson(p);
  } catch {
    throw new AuthError('Sign in to pay by card.');
  }
  if (header.alg !== 'RS256' || !header.kid) {
    throw new AuthError('Sign in to pay by card.');
  }

  const jwk = (await googleKeys(now)).find((k) => k.kid === header.kid);
  if (!jwk) throw new AuthError('Your sign-in has expired. Sign in again.');
  const key = await crypto.subtle.importKey(
    'jwk',
    jwk,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['verify'],
  );
  const signed = await crypto.subtle.verify(
    'RSASSA-PKCS1-v1_5',
    key,
    base64UrlBytes(s),
    new TextEncoder().encode(`${h}.${p}`),
  );
  if (!signed) throw new AuthError('Sign in to pay by card.');

  if (
    claims.aud !== projectId ||
    claims.iss !== `https://securetoken.google.com/${projectId}`
  ) {
    throw new AuthError('This sign-in is for another app.');
  }
  if (typeof claims.exp !== 'number' || claims.exp <= now) {
    throw new AuthError('Your sign-in has expired. Sign in again.');
  }
  // A little room for a phone clock that is a few minutes fast.
  if (typeof claims.iat !== 'number' || claims.iat > now + 300) {
    throw new AuthError('Sign in to pay by card.');
  }
  if (typeof claims.sub !== 'string' || !claims.sub || claims.sub.length > 128) {
    throw new AuthError('Sign in to pay by card.');
  }
  return { uid: claims.sub, email: claims.email ?? null, name: claims.name ?? null };
}

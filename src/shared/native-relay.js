import { isLocalRelayRunning, markRelayLive, relayPort } from "./local-relay.js";

const NATIVE_HOST = "com.joyproxy.relay";

function sleep(ms) {
  return new Promise((r) => setTimeout(r, ms));
}

let nativePort = null;
let waiter = null;
let callChain = Promise.resolve();

function failWaiter(err) {
  const w = waiter;
  waiter = null;
  if (w) w.reject(err);
}

function attachPort() {
  if (nativePort) return nativePort;
  if (!chrome.runtime?.connectNative) return null;
  try {
    nativePort = chrome.runtime.connectNative(NATIVE_HOST);
  } catch {
    nativePort = null;
    return null;
  }
  nativePort.onMessage.addListener((msg) => {
    const w = waiter;
    waiter = null;
    if (w) w.resolve(msg);
  });
  nativePort.onDisconnect.addListener(() => {
    nativePort = null;
    markRelayLive(false);
    const err = new Error(chrome.runtime.lastError?.message || "native relay disconnected");
    failWaiter(err);
  });
  return nativePort;
}

function nativeCall(payload, timeoutMs = 8000) {
  const run = () =>
    new Promise((resolve, reject) => {
      const port = attachPort();
      if (!port) {
        reject(new Error("native relay unavailable"));
        return;
      }
      const timer = setTimeout(() => {
        failWaiter(new Error("native relay timeout"));
      }, timeoutMs);
      waiter = {
        resolve: (msg) => {
          clearTimeout(timer);
          resolve(msg);
        },
        reject: (err) => {
          clearTimeout(timer);
          reject(err);
        },
      };
      try {
        port.postMessage(payload);
      } catch (err) {
        nativePort = null;
        failWaiter(err instanceof Error ? err : new Error(String(err)));
      }
    });
  const next = callChain.then(run, run);
  callChain = next.then(
    () => undefined,
    () => undefined
  );
  return next;
}

export async function probeViaNative(proxy, url, timeoutMs = 15000) {
  const res = await nativeCall(
    {
      action: "probe",
      upstream: proxy.host,
      upstreamPort: Number(proxy.port),
      user: String(proxy.username || ""),
      pass: String(proxy.password || ""),
      url,
    },
    timeoutMs + 3000
  );
  if (!res?.ok) throw new Error(res?.error || "native probe failed");
  return { status: Number(res.status) || 0, text: String(res.text || "") };
}

export async function stopLocalRelay() {
  markRelayLive(false);
  if (!chrome.runtime?.connectNative) return;
  try {
    await nativeCall({ action: "stop" });
  } catch {
    /* ignore */
  }
}

export async function ensureLocalRelay(proxy, settings, opts = {}) {
  if (!chrome.runtime?.connectNative) {
    markRelayLive(false);
    return false;
  }
  try {
    const res = await nativeCall({
      action: "ensure",
      force: Boolean(opts.force),
      listen: relayPort(settings),
      upstream: proxy.host,
      upstreamPort: Number(proxy.port),
      user: String(proxy.username || ""),
      pass: String(proxy.password || ""),
    });
    if (!res?.ok) {
      markRelayLive(false);
      return false;
    }
    await sleep(200);
    const up = await isLocalRelayRunning(settings);
    markRelayLive(up);
    return up;
  } catch {
    markRelayLive(false);
    return false;
  }
}

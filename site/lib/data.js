"use client";

import { useEffect, useState } from "react";

const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";
const saved = new Map(); // each file is downloaded once per visit

export function loadData(file) {
  if (!saved.has(file)) {
    const request = fetch(`${BASE}/data/${file}`).then((reply) => {
      if (!reply.ok) throw new Error(`HTTP ${reply.status}`);
      return reply.json();
    });
    request.catch(() => saved.delete(file)); // let a retry ask again
    saved.set(file, request);
  }
  return saved.get(file);
}

// Load one or more files. Returns { data, failed, retry }; data is null while loading.
export function useData(files) {
  const key = files.join("|");
  const [state, setState] = useState({ key: null, data: null, failed: false });
  const [attempt, setAttempt] = useState(0);

  useEffect(() => {
    let current = true;
    if (!key) return;
    Promise.all(key.split("|").map(loadData)).then(
      (data) => current && setState({ key, data, failed: false }),
      () => current && setState({ key, data: null, failed: true }),
    );
    return () => { current = false; };
  }, [key, attempt]);

  const ready = state.key === key;
  return {
    data: ready ? state.data : null,
    failed: ready && state.failed,
    retry: () => { setState({ key: null, data: null, failed: false }); setAttempt(attempt + 1); },
  };
}

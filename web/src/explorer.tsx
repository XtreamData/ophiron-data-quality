import { useCallback, useEffect, useRef, useState, type ReactNode } from "react";

// The Explorer's folders open and close, and its width can be dragged; the browser remembers both (per viewer, so it
// may forget them: then everything is open, at the default width).

const read = (key: string): string | null => {
  try {
    return window.localStorage.getItem(key);
  } catch {
    return null;
  }
};
const write = (key: string, value: string | null) => {
  try {
    if (value === null) window.localStorage.removeItem(key);
    else window.localStorage.setItem(key, value);
  } catch {
    // not kept: fine
  }
};

/** The folders closed in a project's Explorer (everything else is open). */
export function useClosedFolders(project: number | undefined) {
  const key = `dq.explorer.closed.${project ?? 0}`;
  const load = useCallback((): Set<string> => {
    try {
      const v = JSON.parse(read(key) ?? "[]");
      return new Set(Array.isArray(v) ? v.filter((x) => typeof x === "string") : []);
    } catch {
      return new Set();
    }
  }, [key]);
  const [closed, setClosed] = useState<Set<string>>(load);
  useEffect(() => setClosed(load()), [load]);
  const toggle = useCallback(
    (folder: string) =>
      setClosed((c) => {
        const n = new Set(c);
        if (n.has(folder)) n.delete(folder);
        else n.add(folder);
        write(key, n.size ? JSON.stringify([...n]) : null);
        return n;
      }),
    [key],
  );
  return { isOpen: (folder: string) => !closed.has(folder), toggle };
}

/** ▸ or ▾ before a folder's name. */
export const Caret = ({ open }: { open: boolean }) => (
  <span className="caret" aria-hidden="true">
    {open ? "▾" : "▸"}
  </span>
);

/** A folder that only opens and closes. */
export function FolderToggle({ open, onToggle, depth, icon, label, count }: {
  open: boolean;
  onToggle: () => void;
  depth: number;
  icon?: ReactNode;
  label: ReactNode;
  count?: number | null;
}) {
  return (
    <button type="button" className="tree-folder toggle" style={{ paddingLeft: 4 + depth * 16 }} aria-expanded={open} onClick={onToggle}>
      <Caret open={open} />
      {icon}
      <span className="ellipsis">{label}</span>
      {count !== undefined && count !== null && <span className="count">{count}</span>}
    </button>
  );
}

export const EXPLORER_WIDTH = 272;
const MIN = 200;
const max = () => Math.max(MIN, Math.round(window.innerWidth / 2));
const clamp = (w: number) => Math.min(max(), Math.max(MIN, Math.round(w)));

/** The Explorer's width: dragged at its right edge, reset by a double click, kept by the browser. */
export function useExplorerWidth() {
  const [width, setWidth] = useState(() => {
    const kept = Number(read("dq.explorer.width"));
    return kept ? clamp(kept) : EXPLORER_WIDTH;
  });
  const set = useCallback((w: number) => {
    if (!Number.isFinite(w)) return;
    const c = clamp(w);
    setWidth(c);
    write("dq.explorer.width", c === EXPLORER_WIDTH ? null : String(c));
  }, []);
  useEffect(() => {
    const fit = () => setWidth((w) => clamp(w));
    window.addEventListener("resize", fit);
    return () => window.removeEventListener("resize", fit);
  }, []);
  return [width, set] as const;
}

/** The Explorer's right edge: drag it (or use the arrow keys) to change the width; a double click resets it. */
export function Resizer({ width, onWidth }: { width: number; onWidth: (w: number) => void }) {
  const start = useRef<{ x: number; w: number } | null>(null);
  return (
    <div
      className="resizer"
      role="separator"
      aria-orientation="vertical"
      aria-label="Explorer width"
      aria-valuenow={width}
      aria-valuemin={MIN}
      tabIndex={0}
      title="Drag to change the width; double click for the default"
      onPointerDown={(e) => {
        if (!Number.isFinite(e.clientX)) return;
        start.current = { x: e.clientX, w: width };
        e.currentTarget.setPointerCapture?.(e.pointerId);
        document.body.classList.add("resizing");
      }}
      onPointerMove={(e) => {
        if (start.current && Number.isFinite(e.clientX)) onWidth(start.current.w + e.clientX - start.current.x);
      }}
      onPointerUp={(e) => {
        start.current = null;
        e.currentTarget.releasePointerCapture?.(e.pointerId);
        document.body.classList.remove("resizing");
      }}
      onDoubleClick={() => onWidth(EXPLORER_WIDTH)}
      onKeyDown={(e) => {
        if (e.key === "ArrowLeft") onWidth(width - 16);
        else if (e.key === "ArrowRight") onWidth(width + 16);
        else return;
        e.preventDefault();
      }}
    />
  );
}

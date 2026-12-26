import { ChevronLeft, ChevronRight, Ellipsis } from "lucide-react";
import { useEffect, useRef, useState, type ReactNode } from "react";
import { Link, useLocation, useNavigate } from "react-router";
import { photoURL, type Person } from "./api";
import { useStore } from "./store";

/// A round profile picture, or initials for people without one.
export function Avatar({ name, src, size = 36 }: { name: string; src?: string | null; size?: number }) {
  const style = { width: size, height: size, fontSize: size * 0.38 };
  if (src) return <img className="avatar" src={src} alt="" style={style} />;
  const initials = name.trim().split(/\s+/).slice(0, 2).map((word) => [...word][0]).join("").toUpperCase();
  return <span className="avatar" style={style} aria-hidden>{initials}</span>;
}

export function PersonAvatar({ person, size }: { person?: Person; size?: number }) {
  return <Avatar name={person?.name ?? "?"} src={person?.photo_path && photoURL(person.photo_path)} size={size} />;
}

export function PersonLabel({ person }: { person: Person }) {
  return (
    <span className="person">
      <PersonAvatar person={person} />
      <span>
        {person.name}
        <small>@{person.username}</small>
      </span>
    </span>
  );
}

export function Page({ title, back, left, right, children }: {
  title: string; back?: boolean; left?: ReactNode; right?: ReactNode; children: ReactNode;
}) {
  const navigate = useNavigate();
  const isFirstPage = useLocation().key === "default";
  useEffect(() => { document.title = `${title} · Friend Rec`; }, [title]);
  return (
    <>
      <header className="bar">
        <div>
          {back && (
            <button onClick={() => isFirstPage ? navigate("/") : navigate(-1)}>
              <ChevronLeft aria-hidden /> Back
            </button>
          )}
          {left}
        </div>
        <h1>{title}</h1>
        <div>{right}</div>
      </header>
      <main>{children}</main>
    </>
  );
}

export function Section({ title, footer, children }: { title?: string; footer?: ReactNode; children: ReactNode }) {
  return (
    <section>
      {title && <h2>{title}</h2>}
      <div className="group">{children}</div>
      {footer && <p className="footer">{footer}</p>}
    </section>
  );
}

export function LinkRow({ to, children }: { to: string; children: ReactNode }) {
  return <Link className="row" to={to}>{children}<ChevronRight className="chevron" aria-hidden /></Link>;
}

export function Empty({ title, action, children }: { title: string; action?: ReactNode; children?: ReactNode }) {
  return <div className="empty"><strong>{title}</strong>{children && <p>{children}</p>}{action}</div>;
}

export type MenuItem = { label: string; action: () => void; destructive?: boolean };

/// A ••• button that opens a short list of actions.
export function Menu({ label, items }: { label: string; items: MenuItem[] }) {
  const [isOpen, setOpen] = useState(false);
  const box = useRef<HTMLDivElement>(null);
  const button = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    if (!isOpen) return;
    box.current?.querySelector<HTMLElement>("[role=menuitem]")?.focus();
    const onPress = (e: PointerEvent) => { if (!box.current?.contains(e.target as Node)) setOpen(false); };
    document.addEventListener("pointerdown", onPress);
    return () => document.removeEventListener("pointerdown", onPress);
  }, [isOpen]);

  return (
    <div className="menu" ref={box} onKeyDown={(e) => {
      if (!isOpen) return;
      if (e.key === "Escape") { setOpen(false); button.current?.focus(); }
      if (e.key === "Tab") setOpen(false);
      if (e.key === "ArrowDown" || e.key === "ArrowUp") {
        e.preventDefault();
        const all = [...box.current!.querySelectorAll<HTMLElement>("[role=menuitem]")];
        const step = e.key === "ArrowDown" ? 1 : -1;
        all.at((all.indexOf(document.activeElement as HTMLElement) + step) % all.length)?.focus();
      }
    }}>
      <button ref={button} className="dots" aria-label={label} aria-haspopup="menu" aria-expanded={isOpen}
        onClick={() => setOpen(!isOpen)}><Ellipsis aria-hidden /></button>
      {isOpen && (
        <div role="menu">
          {items.map((item) => (
            <button key={item.label} role="menuitem" className={item.destructive ? "destructive" : ""}
              onClick={() => { setOpen(false); item.action(); }}>{item.label}</button>
          ))}
        </div>
      )}
    </div>
  );
}

/// Says when something failed. Sheets show it too, since they cover the page.
export function Problem() {
  const store = useStore();
  return store.problem && (
    <p className="problem" role="alert">{store.problem} <button onClick={() => {
      store.clearProblem();
      store.load();
    }}>OK</button></p>
  );
}

/// Browsers focus the first button when a dialog opens, which outlines it. This goes to the search box, or the sheet itself.
function show(dialog: HTMLDialogElement) {
  dialog.showModal();
  (dialog.querySelector<HTMLElement>("[type=search]") ?? dialog).focus();
}

/// A form or list over the current page. With `keepOpen`, Escape doesn't throw away what was typed.
export function Sheet({ title, onClose, left, right, keepOpen, children }: {
  title: string; onClose: () => void; left?: ReactNode; right?: ReactNode; keepOpen?: boolean; children: ReactNode;
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const element = dialog.current!;
    show(element);
    return () => element.close();
  }, []);
  return (
    <dialog ref={dialog} aria-label={title} tabIndex={-1}
      onCancel={(e) => {
        if (e.target !== e.currentTarget) return; // From the file picker inside.
        e.preventDefault();
        if (!keepOpen) onClose();
      }}
      onClose={() => {
        // Browsers close it anyway when Escape is pressed twice.
        if (dialog.current?.open) return;
        if (keepOpen) show(dialog.current!); else onClose();
      }}>
      <header className="bar"><div>{left}</div><h1>{title}</h1><div>{right}</div></header>
      <div className="sheet">{children}</div>
      <Problem />
    </dialog>
  );
}

const units: [Intl.RelativeTimeFormatUnit, number][] =
  [["year", 31536000], ["month", 2592000], ["week", 604800], ["day", 86400], ["hour", 3600], ["minute", 60]];

export function Time({ date, short }: { date: string; short?: boolean }) {
  const seconds = Math.max(0, (Date.now() - new Date(date).getTime()) / 1000);
  const [unit, size] = units.find(([, s]) => seconds >= s) ?? ["second", 1];
  const text = seconds < 60 ? "now" : new Intl.RelativeTimeFormat("en", { numeric: "auto", style: short ? "narrow" : "long" })
    .format(-Math.floor(seconds / size), unit);
  return <time dateTime={date} title={new Date(date).toLocaleString()}>{text}</time>;
}

export const listNames = (names: string[]) => new Intl.ListFormat("en").format(names);

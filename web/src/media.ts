import {
  AppWindow, BookOpen, Clapperboard, FileText, Gamepad2, Mic, Music, SquarePlay, Tv, type LucideIcon,
} from "lucide-react";

export const mediaTypes = {
  article: { label: "Article", icon: FileText },
  video: { label: "Video", icon: SquarePlay },
  podcast: { label: "Podcast", icon: Mic },
  movie: { label: "Movie", icon: Clapperboard },
  show: { label: "TV Show", icon: Tv },
  book: { label: "Book", icon: BookOpen },
  music: { label: "Music", icon: Music },
  game: { label: "Game", icon: Gamepad2 },
  other: { label: "Other", icon: AppWindow },
} satisfies Record<string, { label: string; icon: LucideIcon }>;

export type MediaType = keyof typeof mediaTypes;

/// Best guess from the address alone. Unknown sites count as articles.
/// Keep in step with MediaType.swift in the iOS app.
export function guessType(url: URL): MediaType {
  const host = url.hostname.toLowerCase();
  const path = safeDecode(url.pathname).toLowerCase();
  const on = (...domains: string[]) => domains.some((d) => host === d || host.endsWith("." + d));

  if (on("music.youtube.com", "music.apple.com", "soundcloud.com", "bandcamp.com", "tidal.com")) return "music";
  if (on("youtube.com", "youtu.be", "vimeo.com", "tiktok.com", "twitch.tv")) return "video";
  if (on("spotify.com")) return path.includes("/episode/") || path.includes("/show/") ? "podcast" : "music";
  if (on("podcasts.apple.com", "overcast.fm", "pca.st", "pocketcasts.com", "castro.fm")) return "podcast";
  if (on("letterboxd.com", "imdb.com", "rottentomatoes.com", "themoviedb.org")) {
    return path.startsWith("/tv/") ? "show" : "movie";
  }
  if (on("tv.apple.com")) return path.includes("/movie/") ? "movie" : "show";
  if (on("goodreads.com", "books.apple.com", "bookshop.org", "audible.com", "thestorygraph.com",
    "openlibrary.org", "books.google.com")) return "book";
  if (on("store.steampowered.com", "itch.io", "gog.com", "store.playstation.com")) return "game";
  if (on("wikipedia.org")) return guessFromWikipedia(path);
  return "article";
}

/// Wikipedia often puts the kind of work in the title, as in "Arrival_(film)".
function guessFromWikipedia(path: string): MediaType {
  const hint = /\(([^(]*)\)$/.exec(path)?.[1] ?? "";
  if (hint.includes("film")) return "movie";
  if (hint.includes("tv_series")) return "show";
  if (hint.includes("novel") || hint.includes("book")) return "book";
  if (hint.includes("video_game")) return "game";
  if (hint.includes("album") || hint.includes("song")) return "music";
  return "article";
}

function safeDecode(text: string) {
  try { return decodeURIComponent(text); } catch { return text; }
}

/// Accepts "example.com/x" as well as full web addresses. Returns null for anything else, including
/// email addresses and links too long for the database.
export function parseLink(text: string): URL | null {
  const trimmed = text.trim();
  if (!trimmed || /\s/.test(trimmed)) return null;
  try {
    const url = new URL(/^[a-z][a-z\d+.-]*:\/\//i.test(trimmed) ? trimmed : "https://" + trimmed);
    const host = url.hostname;
    const valid = ["http:", "https:"].includes(url.protocol) && host.includes(".") && !host.startsWith(".") && !host.endsWith(".")
      && !url.username && !url.password && url.href.length <= 2000;
    return valid ? url : null;
  } catch {
    return null;
  }
}

export const siteName = (url: string) => parseLink(url)?.hostname.replace(/^www\./, "") ?? url;

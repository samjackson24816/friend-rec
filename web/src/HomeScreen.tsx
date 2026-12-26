import { Ellipsis, Share } from "lucide-react";
import { Section, Sheet } from "./ui";

/// True on an iPhone or iPad, unless the site was already opened from the Home Screen.
export const canAddToHomeScreen = () =>
  // iPads say they're Macs, but no Mac has a touchscreen.
  (/iPhone|iPad|iPod/.test(navigator.userAgent) || (/Macintosh/.test(navigator.userAgent) && navigator.maxTouchPoints > 1))
  && !window.matchMedia("(display-mode: standalone)").matches;

/// The three lines at the left of Safari's address bar.
const PageMenu = () => (
  <svg role="img" aria-label="the Page Menu button" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeLinecap="round">
    <path d="M3 6h18M3 12h18M3 18h12" />
  </svg>
);

/// Websites can't add themselves on iOS, so this explains how.
export function HomeScreenSteps({ onClose }: { onClose: () => void }) {
  return (
    <Sheet title="Add to Home Screen" onClose={onClose} right={<button className="strong" onClick={onClose}>Done</button>}>
      <p className="footer steps-intro">On iPhone and iPad, you can open Friend Rec from its own icon, full screen, like an app.</p>
      <Section footer="If Add to Home Screen isn't in the list, scroll to the bottom and tap Edit Actions to add it. The first time you open Friend Rec from its icon, you may need to sign in again.">
        <ol className="steps">
          <li className="row"><span>Open this site in <strong>Safari</strong>, if you aren't already.</span></li>
          <li className="row"><span>Tap <PageMenu /> next to the address, then <strong>Share</strong>. If you don't have that button, tap <Ellipsis role="img" aria-label="the More button" /> or <Share role="img" aria-label="the Share button" /> instead.</span></li>
          <li className="row"><span>Tap <strong>View More</strong>, then <strong>Add to Home Screen</strong>. If you don't see View More, scroll down.</span></li>
          <li className="row"><span>Leave <strong>Open as Web App</strong> on, if you see it, and tap <strong>Add</strong>.</span></li>
        </ol>
      </Section>
    </Sheet>
  );
}

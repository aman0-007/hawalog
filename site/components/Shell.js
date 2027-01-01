"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import Icon from "./Icon";
import Logo from "./Logo";

const PAGES = [
  { href: "/", name: "Home", icon: "home" },
  { href: "/compare/", name: "Compare", icon: "columns" },
  { href: "/stations/", name: "Station health", short: "Stations", icon: "tower" },
];

// Set by the Website workflow, which runs again after every new app release.
const APP_VERSION = process.env.NEXT_PUBLIC_APP_VERSION;
const APK = "https://github.com/aman0-007/wheezel/releases/latest/download/Wheezel.apk";

function switchTheme() {
  const root = document.documentElement;
  root.dataset.theme = root.dataset.theme === "dark" ? "light" : "dark";
  try { localStorage.setItem("theme", root.dataset.theme); } catch {}
}

export default function Shell({ children }) {
  const path = usePathname();
  const isCurrent = (page) =>
    page.href === "/" ? path === "/" || path.startsWith("/city") : path.startsWith(page.href.slice(0, -1));
  const link = (page, content) => (
    <Link key={page.href} href={page.href} aria-current={isCurrent(page) ? "page" : undefined}>{content}</Link>
  );

  return (
    <>
      <a className="skip" href="#content">Skip to content</a>
      <header className="top">
        <div className="wrap">
          <Link href="/" className="brand" aria-label="Wheezel home"><Logo /></Link>
          <nav className="links" aria-label="Main">{PAGES.map((page) => link(page, page.name))}</nav>
          <button className="icon-button" onClick={switchTheme} aria-label="Switch between light and dark">
            <span className="when-light"><Icon name="moon" /></span>
            <span className="when-dark"><Icon name="sun" /></span>
          </button>
        </div>
      </header>
      <main id="content" className="wrap">{children}</main>
      <footer className="wrap">
        {APP_VERSION && (
          <div className="get-app">
            <a className="button solid" href={APK}><Icon name="download" size={20} />Download the Android app</a>
            <span>Version {APP_VERSION}, for Android 8 or newer. Includes a home-screen widget.</span>
          </div>
        )}
        <p>
          Data: <a href="https://www.data.gov.in/resource/real-time-air-quality-index-various-locations">CPCB via data.gov.in</a>,
          the hours in between from <a href="https://openaq.org">OpenAQ</a>.
          AQI: <a href="https://smartnet.niua.org/sites/default/files/resources/Air%20Quality%20Index.pdf">CPCB method</a>.
          City AQI is the average of its stations.
        </p>
        <p>
          Map: <a href="https://github.com/datameet/maps">DataMeet</a>, CC BY 4.0, simplified.
          Code: <a href="https://github.com/aman0-007/wheezel">GitHub</a>, MIT licence.
        </p>
      </footer>
      <nav className="tabs" aria-label="Main">
        {PAGES.map((page) => link(page, <><Icon name={page.icon} /><span>{page.short || page.name}</span></>))}
      </nav>
    </>
  );
}

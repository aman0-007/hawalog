import "@fontsource/poppins/400.css";
import "@fontsource/poppins/500.css";
import "@fontsource/poppins/600.css";
import Shell from "@/components/Shell";
import "./globals.css";

export const metadata = {
  title: { default: "HawaLog: air quality in India", template: "%s | HawaLog" },
  description: "Current AQI, trends and station reliability for Indian cities, from official CPCB data.",
  metadataBase: new URL("https://aman0-007.github.io"),
  openGraph: { siteName: "HawaLog", type: "website", locale: "en_IN" },
  twitter: { card: "summary_large_image" },
};

export const viewport = {
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#ffffff" },
    { media: "(prefers-color-scheme: dark)", color: "#17202a" },
  ],
};

// Runs before the page is drawn, so a dark-mode visitor never sees a white flash.
const setTheme = `try{var t=localStorage.getItem("theme")}catch(e){}
document.documentElement.dataset.theme=t||(matchMedia("(prefers-color-scheme: dark)").matches?"dark":"light")`;

export default function Layout({ children }) {
  return (
    <html lang="en" data-theme="light" suppressHydrationWarning>
      <head><script dangerouslySetInnerHTML={{ __html: setTheme }} /></head>
      <body><Shell>{children}</Shell></body>
    </html>
  );
}

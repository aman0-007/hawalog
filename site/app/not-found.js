import Link from "next/link";

export default function NotFound() {
  return (
    <div className="card empty">
      <h1>Page not found</h1>
      <p>This page does not exist, or the city has no station in the data.</p>
      <Link className="button solid" href="/">Go to Home</Link>
    </div>
  );
}

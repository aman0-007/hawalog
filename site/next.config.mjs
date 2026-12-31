// The site is plain files: "next build" writes them to out/. GitHub Pages serves
// it from /hawalog, so every link needs that prefix there but not on your PC.
const nextConfig = {
  output: "export",
  basePath: process.env.NEXT_PUBLIC_BASE_PATH || "",
  trailingSlash: true,
};

export default nextConfig;

import { spawnSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dirname, "..");
process.chdir(root);

function run(command, args, opts = {}) {
  console.log(`$ ${command} ${args.join(" ")}`);
  const result = spawnSync(command, args, {
    stdio: "inherit",
    env: process.env,
    shell: false,
    ...opts,
  });
  if (result.status !== 0) {
    process.exit(result.status ?? 1);
  }
}

console.log("Vercel Flutter build root:", root);
console.log("apps/mobile exists:", fs.existsSync(path.join(root, "apps/mobile")));

if (!process.env.SUPABASE_ANON_KEY) {
  console.error(
    "ERROR: SUPABASE_ANON_KEY must be set in Vercel Project Environment Variables.",
  );
  process.exit(1);
}

const flutterChannel = process.env.FLUTTER_CHANNEL || "stable";
const flutterDir = process.env.FLUTTER_DIR || path.join(root, ".vercel-flutter");
const flutterBin = path.join(flutterDir, "bin", "flutter");

if (!fs.existsSync(flutterBin)) {
  console.log(`Cloning Flutter (${flutterChannel})...`);
  fs.rmSync(flutterDir, { recursive: true, force: true });
  run("git", [
    "clone",
    "https://github.com/flutter/flutter.git",
    "--depth",
    "1",
    "-b",
    flutterChannel,
    flutterDir,
  ]);
}

process.env.PATH = `${path.join(flutterDir, "bin")}${path.delimiter}${process.env.PATH || ""}`;

run(flutterBin, ["--version"]);
run(flutterBin, ["config", "--no-analytics", "--enable-web"]);
run(flutterBin, ["precache", "--web"]);

const mobileDir = path.join(root, "apps", "mobile");
process.chdir(mobileDir);
run(flutterBin, ["pub", "get"]);

const supabaseUrl =
  process.env.SUPABASE_URL || "https://tkbgiirndrzozjyhszmg.supabase.co";
run(flutterBin, [
  "build",
  "web",
  "--release",
  `--dart-define=SUPABASE_URL=${supabaseUrl}`,
  `--dart-define=SUPABASE_ANON_KEY=${process.env.SUPABASE_ANON_KEY}`,
]);

console.log("Flutter web build ready at apps/mobile/build/web");
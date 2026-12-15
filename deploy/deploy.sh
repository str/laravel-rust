#!/usr/bin/env bash
set -euo pipefail

# Run this script from the server checkout.
cd "$(dirname "$0")/.."

# Stop the timer so a scheduled run does not start during the deploy.
systemctl --user stop laravel-rust-schedule.timer

# Restart the services when this script exits, including on errors.
restart_services() {
    systemctl --user restart laravel-rust.service laravel-rust-queue.service
    systemctl --user start laravel-rust-schedule.timer
}
trap restart_services EXIT

git pull --ff-only
npm ci
npm run build
cargo build --release
./target/release/laravel-rust migrate --force

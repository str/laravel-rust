# Deployment

This guide deploys the application on one server from a Git checkout.
The templates assume the checkout is at `/srv/laravel-rust`.
Replace that path and the domain names in each template.

## Requirements

- Rust 1.99 or newer.
- Node 22.18 or newer, or 24.11 or newer, or 26 or newer.
- Apache with `mod_proxy`, `mod_proxy_http`, `mod_ssl`, and `mod_headers`.
- A systemd user session with lingering enabled.

## First deploy

1. Clone the repository and create the environment file.

    ```bash
    git clone <repository-url> /srv/laravel-rust
    cd /srv/laravel-rust
    cp .env.example .env
    ```

2. Edit `.env` for production. Set at least these values:

    ```ini
    APP_ENV=production
    APP_DEBUG=false
    APP_KEY=base64:...
    APP_URL=https://example.com
    DB_CONNECTION=sqlite
    DATABASE_URL=sqlite://storage/app/database.sqlite?mode=rwc
    ```

    Generate a new key with `./target/release/laravel-rust key:generate --show` after the build.

3. Build the application and run the migrations.

    ```bash
    npm ci
    npm run build
    cargo build --release
    ./target/release/laravel-rust migrate --force
    ```

4. Install the systemd user units.

    ```bash
    mkdir -p ~/.config/systemd/user
    cp deploy/systemd/*.service deploy/systemd/*.timer ~/.config/systemd/user/
    ```

    Edit the unit files and replace `/srv/laravel-rust` with your path.

5. Enable lingering so the services start at boot.

    ```bash
    loginctl enable-linger "$USER"
    ```

6. Enable and start the services.

    ```bash
    systemctl --user daemon-reload
    systemctl --user enable --now laravel-rust.service
    systemctl --user enable --now laravel-rust-queue.service
    systemctl --user enable --now laravel-rust-schedule.timer
    ```

7. Install the Apache virtual host.

    ```bash
    sudo cp deploy/apache/laravel-rust.conf /etc/apache2/sites-available/laravel-rust.conf
    sudo a2enmod proxy proxy_http ssl headers
    sudo a2ensite laravel-rust
    sudo apachectl configtest
    sudo systemctl reload apache2
    ```

    Edit the file first. Replace `example.com` and the certificate paths.
    For other distributions, use the correct site directory and service name.

8. If Apache terminates HTTPS, add the proxy trust setting in `src/app.rs`.
   Apache connects to the application from `127.0.0.1`.

    ```rust
    .with_middleware(|middleware, _| {
        middleware.trust_proxies(["127.0.0.1"]);
    })
    ```

## Updates

Run the deploy script from the server checkout:

```bash
deploy/deploy.sh
```

The script pulls the current branch, builds the frontend, builds the release binary, and runs the migrations.
It restarts the web server and queue worker on exit.
It stops the scheduler timer during the deploy.

Make the script executable once:

```bash
chmod +x deploy/deploy.sh
```

## Operations

- Check the web service logs: `journalctl --user -u laravel-rust.service -f`.
- Check the queue worker logs: `journalctl --user -u laravel-rust-queue.service -f`.
- Check the scheduler logs: `journalctl --user -u laravel-rust-schedule.service`.
- Check the health endpoint: `curl http://127.0.0.1:8000/up`.
- The server listens on `127.0.0.1:8000` by default.
- Set `SERVER_HOST` and `SERVER_PORT` in `.env` to change the listener.
- Keep `.env` and `storage/` on the server. Git ignores both.

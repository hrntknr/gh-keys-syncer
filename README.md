# gh-keys-syncer

```sh
curl -fsSL https://raw.githubusercontent.com/hrntknr/gh-keys-syncer/main/setup.sh | GITHUB_USER=hrntknr bash
```

Fetches the GitHub user's public keys (`https://github.com/<user>.keys`) and keeps
them in the `# begin gh-keys-syncer` / `# end gh-keys-syncer` block of
`~/.ssh/authorized_keys`. Keys outside the block are left untouched.

The sync runs hourly on the OS-native scheduler:

- macOS: launchd agent `gh-keys-syncer` (`~/Library/LaunchAgents/gh-keys-syncer.plist`)
- Linux: systemd user timer `gh-keys-syncer.timer` (requires a systemd user session)
- Fallback: cron entry tagged `# gh-keys-syncer`

To run a sync right away instead of waiting for the next hourly run:

- macOS: `launchctl kickstart gui/$(id -u)/gh-keys-syncer`
- Linux: `systemctl --user start gh-keys-syncer.service`
- Anywhere: `~/.local/share/gh-keys-syncer/syncer.sh` (pass `GITHUB_USER` if it was set at install time)

On Linux, the systemd user timer only runs while a user session exists. To keep
the sync running after a reboot without anyone logging in, enable lingering:

```sh
sudo loginctl enable-linger <user>
```

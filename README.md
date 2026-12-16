# Pritunl Manager for Noctalia

A Noctalia 5 bar widget based on [Omarchy Pritunl Manager](https://github.com/carcuevas/omarchy-pritunl-manager). Tested against the plugin tools in Noctalia 5.7.0. Requires `pritunl-client` on the desktop session's PATH and its service running. Browser sign-on uses `xdg-open`.

On NixOS, install the CLI and daemon with [GetApps](../get_apps/README.md#pritunl-client-on-nixos).

## Install

From the VibeCoded directory on the machine running Noctalia:

```sh
plugin_dir="${XDG_DATA_HOME:-$HOME/.local/share}/noctalia/plugins/pritunl-manager"
mkdir -p "$plugin_dir"
cp -R noctalia-pritunl-manager/. "$plugin_dir/"
noctalia msg config-reload
noctalia msg plugins enable carcuevas/pritunl-manager
```

Open **Settings → Bar** and add **Pritunl Manager**. The widget type in `config.toml` is `carcuevas/pritunl-manager:bar`.

Click the **P** to manage profiles. A filled circle around the **P** indicates an active connection. Paste a `pritunl://` URL to add a profile, then choose WireGuard or OpenVPN from its row. When switching, the plugin asks the client to stop other active Pritunl profiles before starting the selected one. If the client requests single sign-on, the widget opens the browser and offers an **Open sign-on link** button. Device approval prompts offer to copy the registration key for your VPN administrator. Middle-click the widget to refresh. Set the default protocol and refresh interval under **Settings → Plugins → Pritunl Manager**.

## The other Omarchy widgets

| Omarchy add-on | Noctalia 5 equivalent |
| --- | --- |
| Public IP | Enable [IP Monitor](https://github.com/noctalia-dev/community-plugins/tree/main/ip-monitor), add its bar widget, and set **Mode** to **Custom Command**. |
| WireGuard Selector | Open **Control Center → Network → VPNs** for existing NetworkManager WireGuard profiles. For a dedicated bar button, enable [VPN Manager](https://github.com/noctalia-dev/community-plugins/tree/main/vpn-manager) and add its widget. Disconnect the current WireGuard profile before selecting another if you want to keep a single tunnel active. |

Enable the community plugins from **Settings → Plugins** or with:

```sh
noctalia msg plugins enable 3ri4ng0ld/ip-monitor
noctalia msg plugins enable andrewdems/vpn-manager
```

IP Monitor needs `curl` for public addresses. For IPv4 first with an IPv6 fallback, set **Custom Command** to the following and **Refresh Interval** to 300 seconds.

```sh
if ip=$(curl -4fsS --max-time 5 https://api.ipify.org) && [ -n "$ip" ]; then printf '%s\n' "$ip"; else curl -6fsS --max-time 5 https://api64.ipify.org; fi
```

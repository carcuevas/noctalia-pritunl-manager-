# Pritunl Manager for Noctalia

A Noctalia 5 bar widget based on [Omarchy Pritunl Manager](https://github.com/carcuevas/omarchy-pritunl-manager). Tested against the plugin tools in Noctalia 5.7.0. Requires `pritunl-client` on the desktop session's PATH and its service running. Browser sign-on uses `xdg-open`.

On NixOS, install the CLI and daemon with [GetApps](../get_apps/README.md#pritunl-client-on-nixos).

## Install

From the VibeCoded directory on the machine running Noctalia:

```sh
plugin_dir="${XDG_DATA_HOME:-$HOME/.local/share}/noctalia/plugins/pritunl-manager"
mkdir -p "$plugin_dir"
cp -R noctalia-pritunl-manager/plugin.toml noctalia-pritunl-manager/*.luau \
  noctalia-pritunl-manager/translations "$plugin_dir/"
noctalia msg config-reload
noctalia msg plugins enable carcuevas/pritunl-manager
```

Open **Settings → Bar** and add **Pritunl Manager**. The widget type in `config.toml` is `carcuevas/pritunl-manager:bar`.

Click the **P** to manage profiles. A red filled circle around the **P** indicates an active connection. Paste a `pritunl://` URL to add a profile, then choose WireGuard or OpenVPN from its row. When switching, the plugin asks the client to stop other active Pritunl profiles before starting the selected one. If the client requests single sign-on, the widget opens the browser and offers an **Open sign-on link** button. Middle-click the widget to refresh. Set the default protocol and refresh interval under **Settings → Plugins → Pritunl Manager**.

If the server requires device approval, the profile displays the code under **Device registration key**, above the connection controls. Use **Copy registration key** to enter it on the server or send it to your VPN administrator. Click **Connect** again after approval. You can also see pending codes in the **Registration Key** column of `pritunl-client list`.


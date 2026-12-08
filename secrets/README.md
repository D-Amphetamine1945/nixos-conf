# Secrets (sops-nix)

Geheimnisse (z. B. WireGuard-Schlüssel) liegen verschlüsselt in `secrets/secrets.yaml`
und werden beim Booten nach `/run/secrets/` entschlüsselt. Ins Repo kommt nur die
verschlüsselte Datei.

## Einrichten (einmalig, auf dem NixOS-Rechner)

```sh
# 1. Schlüssel erzeugen (bleibt NUR auf dem Rechner – sicher sichern, z. B. in KeePassXC!)
sudo mkdir -p /var/lib/sops-nix
sudo age-keygen -o /var/lib/sops-nix/key.txt

# 2. Öffentlichen Schlüssel anzeigen und in .sops.yaml eintragen
sudo age-keygen -y /var/lib/sops-nix/key.txt

# 3. Secrets-Datei anlegen/bearbeiten
cd ~/nixos-conf
sudo SOPS_AGE_KEY_FILE=/var/lib/sops-nix/key.txt sops secrets/secrets.yaml
```

Beispielinhalt (vor dem Verschlüsseln):

```yaml
wireguard:
  wg0: <privater WireGuard-Schlüssel>
```

## Verwenden

1. In `modules/secrets.nix`: `secrets."wireguard/wg0" = { };` einkommentieren
2. In `modules/network.nix`: das WireGuard-Beispiel einkommentieren und anpassen
3. `git add secrets/secrets.yaml && rebuild`

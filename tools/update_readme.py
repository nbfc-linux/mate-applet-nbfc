#!/usr/bin/env python3

import sys
import requests

OWNER = "nbfc-linux"
REPO  = "mate-applet-nbfc"
URL   = f"https://api.github.com/repos/{OWNER}/{REPO}/releases/latest"

with open(sys.argv[1]) as fh:
    content = fh.read()

response = requests.get(URL)
response.raise_for_status()
release = response.json()

TAG = release['tag_name']

# (asset name prefix, operating system label, install command)
FAMILIES = [
    ('arch-linux-',      'Arch Linux',              'sudo pacman -U ./%s'),
    ('debian-trixie-',   'Debian Trixie',           'sudo apt install ./%s'),
    ('debian-bookworm-', 'Debian Bookworm',         'sudo apt install ./%s'),
    ('ubuntu-resolute-', 'Ubuntu Resolute',         'sudo apt install ./%s'),
    ('ubuntu-noble-',    'Ubuntu Noble',            'sudo apt install ./%s'),
    ('ubuntu-jammy-',    'Ubuntu Jammy',            'sudo apt install ./%s'),
    ('linux-mint-22-',   'Linux Mint 22 (Wilma)',   'sudo apt install ./%s'),
    ('linux-mint-21-',   'Linux Mint 21 (Vanessa)', 'sudo apt install ./%s'),
    ('fedora-45-',        'Fedora 45',              'sudo dnf install ./%s'),
    ('fedora-44-',        'Fedora 44',              'sudo dnf install ./%s'),
    ('fedora-43-',        'Fedora 43',              'sudo dnf install ./%s'),
    ('opensuse-',          'OpenSuse (Tumbleweed)',  'sudo zypper install ./%s'),
    ('void-',             'Void Linux',              'sudo xbps-rindex -a ./%s && sudo xbps-install -y -R . %s'),
    ('alpine-',           'Alpine Linux',            'sudo apk add --allow-untrusted ./%s'),
]

rows = []
for prefix, label, command in FAMILIES:
    for asset in release['assets']:
        if asset['name'].startswith(prefix):
            rows.append('| %s | [%s](%s) | `%s` |' % (
                label, TAG, asset['browser_download_url'], command % ((asset['name'],) * command.count('%s'))))
            break

content = content.replace('%TAG%', TAG)
content = content.replace('%PACKAGES_TABLE%', '\n'.join(rows))

print(content)
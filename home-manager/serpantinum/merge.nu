# Writes the settings from ./default.nix into Serpantinum's settings.json,
# keeping everything else in it (what the shell's settings page wrote). Runs on
# every home-manager switch, after the upstream module has created the file
# if it didn't exist; the argument is the JSON default.nix generates.

def main [settings: path] {
  let config_home = $env.XDG_CONFIG_HOME? | default ($env.HOME | path join ".config")
  let path = $config_home | path join "serpantinum" "settings.json"
  let current = if ($path | path exists) { open --raw $path | from json } else { {} }
  # Lists (the dock's apps) are replaced, not merged item by item.
  let merged = $current | merge deep --strategy overwrite (open --raw $settings | from json)
  if $merged != $current {
    mkdir ($path | path dirname)
    # Through a temporary file and a rename, so the shell never reads a
    # half-written file.
    let tmp = $"($path).hm-tmp"
    $merged | to json --indent 2 | save --force $tmp
    mv --force $tmp $path
  }
}

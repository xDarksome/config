# Writes the settings and shortcuts from ./default.nix into Denial's own files,
# keeping everything else in them (what Denial or its Settings app wrote).
# Runs on every home-manager switch; the argument is the JSON default.nix
# generates. Denial reloads the files when they change.

# Writes through a temporary file and a rename, as Denial does, so it never
# reads a half-written file.
def write-json [path: path, value: any] {
  let tmp = $"($path).hm-tmp"
  $value | to json --indent 2 | save --force $tmp
  mv --force $tmp $path
}

# A shortcut's keys, independent of their order and case: "Super+Ctrl+H" and
# "ctrl+super+h" are the same shortcut.
def keys-of [shortcut: string] {
  $shortcut | split row "+" | each { str lowercase } | sort | str join "+"
}

def merge-settings [path: path, config: record] {
  let doc = if ($path | path exists) { open --raw $path | from json } else {
    { version: $config.settingsVersion, revision: 0 }
  }
  if $doc.version != $config.settingsVersion {
    print $"denial: ($path) is version ($doc.version), not ($config.settingsVersion); left alone"
    return
  }
  let merged = $config.settings | items {|section, values|
    { section: $section, values: (($doc | get -o $section | default {}) | merge $values) }
  } | reduce --fold $doc {|it, acc| $acc | upsert $it.section $it.values }
  if $merged != $doc {
    write-json $path ($merged | upsert revision (($doc.revision? | default 0) + 1))
  }
}

def merge-shortcuts [path: path, config: record] {
  let doc = if ($path | path exists) { open --raw $path | from json } else {
    { version: $config.shortcutsVersion, revision: 0, shortcuts: $config.defaultShortcuts }
  }
  if $doc.version != $config.shortcutsVersion {
    print $"denial: ($path) is version ($doc.version), not ($config.shortcutsVersion); left alone"
    return
  }
  let ours = $config.shortcuts | get shortcut | append $config.replaced | each {|s| keys-of $s }
  let kept = $doc.shortcuts | where {|b| (keys-of $b.shortcut) not-in $ours }
  let shortcuts = $kept | append $config.shortcuts
  if $shortcuts != $doc.shortcuts {
    write-json $path ($doc | upsert shortcuts $shortcuts | upsert revision (($doc.revision? | default 0) + 1))
  }
}

# ~/.local/state/denial/wallpaper: either the image as "file:<path>", or JSON
# with it under "all" (and per-output choices).
def set-wallpaper [path: path, wallpaper: string] {
  let current = if ($path | path exists) { open --raw $path | str trim } else { "" }
  let new = if ($current | str starts-with "{") {
    $current | from json | upsert all $wallpaper | to json --indent 2
  } else {
    $wallpaper
  }
  if $new != $current {
    mkdir ($path | path dirname)
    $new | save --force $path
  }
}

def main [config: path] {
  let config = open --raw $config | from json
  let config_home = $env.XDG_CONFIG_HOME? | default ($env.HOME | path join ".config")
  let state_home = $env.XDG_STATE_HOME? | default ($env.HOME | path join ".local" "state")
  let dir = $config_home | path join "denial"
  mkdir $dir
  merge-settings ($dir | path join "settings.json") $config
  merge-shortcuts ($dir | path join "shortcuts.json") $config
  set-wallpaper ($state_home | path join "denial" "wallpaper") $config.wallpaper
}

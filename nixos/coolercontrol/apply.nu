# Writes the Modes and settings from ./default.nix into CoolerControl's files
# in /etc/coolercontrol, before its daemon starts (coolercontrold's preStart).
#
# config.toml: its [power_profile_modes] table is replaced, the rest kept as
# written, line by line: the daemon requires some values as inline tables,
# which a TOML round trip would rewrite. modes.json: the Modes and their
# order are replaced; the active Mode the daemon recorded is kept if it still
# exists.

def write [path: string, content: string] {
  if ($path | path exists) and (open --raw $path) == $content { return }
  mkdir ($path | path dirname)
  let tmp = $"($path).nix-tmp"
  $content | save --force $tmp
  mv --force $tmp $path
}

# The lines of a TOML file without the given table: its header and the
# key = value lines right after it.
def drop-table [table: string]: list<string> -> list<string> {
  $in | reduce --fold {lines: [], inside: false} {|line, acc|
    let trimmed = $line | str trim
    if $trimmed == $"[($table)]" {
      $acc | update inside true
    } else if $acc.inside and ($trimmed =~ '^[A-Za-z0-9_-]+\s*=') {
      $acc
    } else {
      {lines: ($acc.lines | append $line), inside: false}
    }
  } | get lines
}

def main [config: path, modes: path, --dir: string = "/etc/coolercontrol"] {
  let config_path = $dir | path join "config.toml"
  let current_lines = if ($config_path | path exists) { open --raw $config_path | lines } else { [] }
  let mapping = open --raw $config | from json | get power_profile_modes
  let table = ["[power_profile_modes]"] ++ ($mapping | transpose profile mode | each {|m| $"($m.profile) = ($m.mode | to json)" })
  let config_lines = ($current_lines | drop-table power_profile_modes | str join "\n" | str trim --right | lines) ++ ["" ...$table]
  write $config_path (($config_lines | str join "\n") + "\n")

  let modes_path = $dir | path join "modes.json"
  let managed = open --raw $modes | from json
  let current = if ($modes_path | path exists) { open --raw $modes_path | from json } else { {} }
  let uids = $managed.modes | get uid
  let keep = {|uid| if $uid in $uids { $uid } else { null } }
  let merged = $managed | merge {
    current_active_mode: (do $keep ($current.current_active_mode? | default null))
    previous_active_mode: (do $keep ($current.previous_active_mode? | default null))
  }
  write $modes_path ($merged | to json --raw)
}

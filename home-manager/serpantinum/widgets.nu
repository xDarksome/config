# Puts the desktop widgets from ./default.nix into Serpantinum's layout for a
# monitor (its state dir: widgets/<monitor>/layout.json), keeping the ones
# placed from the shell's widget editor. Widgets are matched by wId, so these
# replace their earlier copies; the shell reloads the file when it changes.

def main [monitor: string, widgets: path] {
  let state_home = $env.XDG_STATE_HOME? | default ($env.HOME | path join ".local" "state")
  let path = $state_home | path join "serpantinum" "widgets" $monitor "layout.json"

  let managed = open --raw $widgets | from json
  let ids = $managed | get wId
  let current = if ($path | path exists) { open --raw $path | from json | default [] } else { [] }
  let merged = ($current | where {|w| ($w.wId? | default "") not-in $ids }) ++ $managed

  if $merged != $current {
    mkdir ($path | path dirname)
    # Through a temporary file and a rename, so the shell never reads a
    # half-written file.
    let tmp = $"($path).hm-tmp"
    $merged | to json --indent 2 | save --force $tmp
    mv --force $tmp $path
  }
}
